#!/usr/bin/env python3
"""Secret-safe Supabase CLI and Docker startup diagnostics; raw logs never leave runner temp."""
# Artifact contract: service identity is allowlisted; IDs, images, env, and raw log text are never serialized.
import argparse, json, re, subprocess
from pathlib import Path

ALLOW={"auth","db","edge_runtime","functions","imgproxy","inbucket","kong","logflare","meta","pooler","realtime","rest","storage","studio","supavisor","vector"}
PATTERNS={
"docker_daemon_unavailable":[r"cannot connect to the docker daemon",r"docker daemon.*not running",r"error during connect",r"is the docker daemon running"],
"image_pull_or_registry":[r"pull access denied",r"manifest unknown",r"failed to pull",r"error pulling",r"failed to resolve reference",r"unauthorized: authentication required",r"toomanyrequests",r"no matching manifest"],
"network_or_dns":[r"context deadline exceeded",r"i/o timeout",r"tls handshake timeout",r"connection reset",r"temporary failure in name resolution",r"network is unreachable",r"no such host"],
"container_healthcheck":[r"unhealthy",r"health.?check",r"health status"],
"port_binding_conflict":[r"address already in use",r"port is already allocated",r"bind: address",r"failed to bind"],
"resource_exhaustion":[r"no space left",r"out of memory",r"cannot allocate memory",r"too many open files",r"disk quota exceeded"],
"permission_or_exec":[r"permission denied",r"operation not permitted",r"exec format error"],
"postgres_startup":[r"could not connect to server",r"database system is starting up",r"postgres.*(?:failed|error)",r"database files are incompatible",r"database system was interrupted"],
"configuration_or_migration":[r"invalid configuration",r"failed to parse",r"unknown field",r"migration.*failed",r"config.*(?:invalid|error)"],
"service_startup":[r"container .* exited",r"container .* is not running",r"failed to start",r"service .* failed",r"startup failed"]}
COMPILED={k:[re.compile(p,re.I) for p in v] for k,v in PATTERNS.items()}
ERR=re.compile(r"\b(error|failed|failure|fatal|panic|timeout|denied|unhealthy|exception)\b",re.I)
UUID=re.compile(r"\b[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\b",re.I)
SECRET=re.compile(r"https?://|[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}|\b(?:bearer\s+|eyJ[A-Za-z0-9_.-]+|sb_(?:secret|publishable)_[A-Za-z0-9_-]+)",re.I)

SIGNATURES={
"docker_daemon_connect":r"cannot connect to the docker daemon",
"pull_access_denied":r"pull access denied",
"manifest_unknown":r"manifest unknown",
"failed_to_pull":r"failed to pull",
"error_pulling":r"error pulling",
"failed_to_resolve_reference":r"failed to resolve reference",
"registry_unauthorized":r"unauthorized: authentication required",
"registry_rate_limited":r"toomanyrequests",
"no_matching_manifest":r"no matching manifest",
"context_deadline_exceeded":r"context deadline exceeded",
"io_timeout":r"i/o timeout",
"tls_handshake_timeout":r"tls handshake timeout",
"connection_reset":r"connection reset",
"temporary_dns_failure":r"temporary failure in name resolution",
"network_unreachable":r"network is unreachable",
"no_such_host":r"no such host",
"healthcheck_unhealthy":r"unhealthy",
"port_address_in_use":r"address already in use",
"port_already_allocated":r"port is already allocated",
"no_space_left":r"no space left",
"out_of_memory":r"out of memory",
"permission_denied":r"permission denied",
"exec_format_error":r"exec format error",
"postgres_connection_failure":r"could not connect to server",
"invalid_configuration":r"invalid configuration",
"migration_failure":r"migration.*failed"}
SIGNATURE_RE={k:re.compile(v,re.I) for k,v in SIGNATURES.items()}

def counts(text):
    lines=text.splitlines()
    errors=[x for x in lines if ERR.search(x) or any(p.search(x) for group in COMPILED.values() for p in group)]
    matched=set(); result={}
    for name,patterns in COMPILED.items():
        hits={i for i,line in enumerate(errors) if any(p.search(line) for p in patterns)}
        result[name]=len(hits); matched.update(hits)
    signature_counts={name:sum(bool(pattern.search(line)) for line in lines) for name,pattern in SIGNATURE_RE.items()}
    service_counts={}
    service_signature_counts={}
    for signature,pattern in SIGNATURE_RE.items():
        for i,line in enumerate(lines):
            if not pattern.search(line):
                continue
            context=" ".join(lines[max(0,i-2):min(len(lines),i+3)])
            for service in ALLOW:
                if re.search(r"\b"+re.escape(service)+r"\b",context,re.I):
                    service_counts[service]=service_counts.get(service,0)+1
                    bucket=service_signature_counts.setdefault(signature,{})
                    bucket[service]=bucket.get(service,0)+1
    return {"error_line_count":len(errors),"category_counts":result,
      "signature_counts":signature_counts,"startup_service_mentions":service_counts,
      "service_signature_counts":service_signature_counts,
      "unclassified_error_line_count":len(errors)-len(matched)}

def docker(args):
    # Docker can stall while the daemon is unhealthy; diagnostics must remain bounded.
    try:
        return subprocess.run(args,capture_output=True,text=True,encoding="utf-8",errors="replace",check=False,timeout=4)
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args,124,"","diagnostic docker command timed out")
    except OSError:
        return subprocess.CompletedProcess(args,127,"","docker command unavailable")

def service_name(labels):
    v=labels.get("com.docker.compose.service","")
    if v in ALLOW: return v
    for k,v in labels.items():
        if k.startswith("com.supabase") and v in ALLOW: return v
    return "unknown_service"

def snapshot():
    listing=docker(["docker","ps","--all","--quiet"])
    if listing.returncode:
        return {"docker_ps_succeeded":False,"container_count":0,"inspected_count":0,"failure_state_count":0,"services":[],"docker_error_categories":counts(listing.stderr)}
    ids=[x.strip() for x in listing.stdout.splitlines() if x.strip()]
    services=[]; inspected=failed=0
    for cid in ids:
        r=docker(["docker","inspect",cid])
        if r.returncode: continue
        try: item=json.loads(r.stdout)[0]
        except (ValueError,IndexError,TypeError): continue
        inspected+=1; state=item.get("State") or {}; health=state.get("Health") or {}
        status=state.get("Status","unknown"); hs=health.get("Status","not_configured")
        bad=status in ("exited","dead") or hs=="unhealthy" or bool(state.get("Error"))
        failed+=int(bad)
        logs=docker(["docker","logs","--tail","250",cid])
        services.append({"service":service_name(item.get("Config",{}).get("Labels") or {}),
          "state":status if status in ("created","restarting","running","paused","exited","dead") else "unknown",
          "health":hs if hs in ("healthy","unhealthy","starting") else "not_configured",
          "exit_code":state.get("ExitCode") if isinstance(state.get("ExitCode"),int) else None,
          "oom_killed":bool(state.get("OOMKilled")),"restart_count":item.get("RestartCount",0) if isinstance(item.get("RestartCount"),int) else 0,
          "state_error_present":bool(state.get("Error")),"container_log_categories":counts((logs.stdout or "")+"\n"+(logs.stderr or ""))})
    services.sort(key=lambda x:(x["service"],x["state"]))
    return {"docker_ps_succeeded":True,"container_count":len(ids),"inspected_count":inspected,"failure_state_count":failed,"services":services}

def main():
    p=argparse.ArgumentParser(); p.add_argument("startup_log",type=Path); p.add_argument("destination",type=Path); p.add_argument("--attempt",type=int,required=True); a=p.parse_args()
    raw=a.startup_log.read_text(encoding="utf-8",errors="replace") if a.startup_log.is_file() else ""
    report={"schema_version":2,"diagnostic_type":"supabase_local_startup_failure","attempt":a.attempt,
      "startup_log_present":a.startup_log.is_file(),"startup_log_bytes":a.startup_log.stat().st_size if a.startup_log.is_file() else 0,
      "startup":counts(raw),"docker":snapshot(),"raw_logs_included":False,"container_ids_included":False,
      "image_names_included":False,"environment_variables_included":False,"sensitive_values_included":False}
    rendered=json.dumps(report,sort_keys=True,indent=2)+"\n"
    if UUID.search(rendered) or SECRET.search(rendered): raise SystemExit("Sanitized diagnostics failed sensitive-value validation")
    a.destination.parent.mkdir(parents=True,exist_ok=True); a.destination.write_text(rendered,encoding="utf-8")
    print(f"Sanitized startup/container diagnostics generated: attempt={a.attempt}, containers={report['docker']['container_count']}, inspected={report['docker']['inspected_count']}, failed_states={report['docker']['failure_state_count']}")
if __name__=="__main__": main()

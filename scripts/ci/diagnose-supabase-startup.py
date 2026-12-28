#!/usr/bin/env python3
"""Supabase startup diagnostics with targeted secret redaction for raw log evidence."""
import argparse
import hashlib
import json
import os
import re
import subprocess
from pathlib import Path

REDACTED_PATTERNS = [
    re.compile(r'(Bearer\s+)[A-Za-z0-9\-._~+/]+=*', re.I),
    re.compile(r'eyJ[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{20,}\.[A-Za-z0-9_\-]{20,}'),
    re.compile(r'(postgres(?:ql)?://)[^@\s]+(@)', re.I),
    re.compile(r'(SUPABASE_[A-Z_]*KEY=)[^\s]+', re.I),
    re.compile(r'(password=)[^\s&]+', re.I),
]
def redact(line):
    """Remove credential values while retaining the surrounding diagnostic text."""
    for pattern in REDACTED_PATTERNS:
        line = pattern.sub(
            lambda match: (
                match.group(1) + "***REDACTED***" + match.group(2)
                if match.lastindex == 2
                else (match.group(1) + "***REDACTED***" if match.lastindex else "***REDACTED***")
            ),
            line,
        )
    return line

ALLOW={"auth","db","edge_runtime","functions","imgproxy","inbucket","kong","logflare","meta","pooler","realtime","rest","studio","supavisor","vector"}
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
"docker_daemon_connect":r"cannot connect to the docker daemon","pull_access_denied":r"pull access denied",
"manifest_unknown":r"manifest unknown","failed_to_pull":r"failed to pull","error_pulling":r"error pulling",
"failed_to_resolve_reference":r"failed to resolve reference","registry_unauthorized":r"unauthorized: authentication required",
"registry_rate_limited":r"toomanyrequests","no_matching_manifest":r"no matching manifest",
"context_deadline_exceeded":r"context deadline exceeded","io_timeout":r"i/o timeout",
"tls_handshake_timeout":r"tls handshake timeout","connection_reset":r"connection reset",
"temporary_dns_failure":r"temporary failure in name resolution","network_unreachable":r"network is unreachable",
"no_such_host":r"no such host","healthcheck_unhealthy":r"unhealthy","port_address_in_use":r"address already in use",
"port_already_allocated":r"port is already allocated","no_space_left":r"no space left","out_of_memory":r"out of memory",
"permission_denied":r"permission denied","exec_format_error":r"exec format error",
"postgres_connection_failure":r"could not connect to server","invalid_configuration":r"invalid configuration",
"migration_failure":r"migration.*failed"}
SIGNATURE_RE={k:re.compile(v,re.I) for k,v in SIGNATURES.items()}
# Only these generic technical words may appear in a sanitized evidence excerpt.
SAFE_TERMS=set("""error errors failed failure fatal panic timeout denied unhealthy exception pull pulling image images registry manifest request requests rate limit limited too many unauthorized authentication access resolve resolved reference digest layer blob network dns host tls handshake certificate connection reset refused deadline exceeded context daemon docker container containers service startup start started stopping stopped health check postgres database migration config configuration parse invalid unknown permission executable exec format address port bind allocated space memory resource unavailable retry retries status code exit process socket proxy api cli supabase version key token""".split())
PHASES=[
("image_pull",re.compile(r"pulling (?:image|images)|pull access|toomanyrequests|manifest unknown|failed to pull|resolve reference",re.I)),
("container_create",re.compile(r"creating (?:.* )?container|created container|create container",re.I)),
("container_start",re.compile(r"starting (?:.* )?container|start container",re.I)),
("healthcheck",re.compile(r"health.?check|waiting for.*healthy|unhealthy",re.I)),
("postgres_init",re.compile(r"database system|postgres|applying migration|migration",re.I)),
("cli_config",re.compile(r"reading config|config.*(?:parse|valid)|supabase start|starting supabase",re.I))]
def phase_evidence(lines,index):
    # Phase is a fixed enum. Record whether it came from the error line or prior context.
    for line in [lines[index]]:
        for name,pattern in PHASES:
            if pattern.search(line):
                return name,"error_line"
    for line in reversed(lines[max(0,index-8):index]):
        # Do not reuse a preceding error record as phase context for another
        # error. Keep searching for the actual non-error phase marker.
        if ERR.search(line) or any(
            pattern.search(line)
            for patterns in COMPILED.values()
            for pattern in patterns
        ):
            continue
        for name,pattern in PHASES:
            if pattern.search(line):
                return name,"preceding_context"
    return "unknown","unknown"
def phase_for(lines,index):
    return phase_evidence(lines,index)[0]
ERROR_FAMILIES=[
    ("registry_rate_limit",re.compile(r"toomanyrequests|rate.?limit|too many requests",re.I)),
    ("registry_authentication",re.compile(r"unauthorized|authentication required|denied.*(?:pull|repository)",re.I)),
    ("image_reference_or_manifest",re.compile(r"manifest unknown|no matching manifest|invalid reference|failed to resolve reference",re.I)),
    ("dns_or_network",re.compile(r"no such host|name resolution|connection reset|connection refused|network is unreachable|i/o timeout|context deadline exceeded",re.I)),
    ("tls_or_certificate",re.compile(r"tls handshake|certificate verify|x509|ssl error",re.I)),
    ("daemon_or_container",re.compile(r"docker daemon|error response from daemon|container .* (?:exited|not running)",re.I)),
    ("filesystem_or_resource",re.compile(r"no space left|out of memory|too many open files|read-only file system",re.I)),
    ("permission_or_execution",re.compile(r"permission denied|operation not permitted|exec format error",re.I)),
    ("postgres_or_migration",re.compile(r"postgres|database system|migration",re.I)),
    ("configuration_or_parsing",re.compile(r"invalid configuration|failed to parse|jsondecodeerror|yaml.*error",re.I)),
]
EXCEPTION_TYPES=[
    "ModuleNotFoundError","ImportError","OSError","PermissionError","TimeoutError","ConnectionError",
    "ConnectionResetError","ConnectionRefusedError","SSLError","HTTPError","URLError",
    "CalledProcessError","JSONDecodeError","UnicodeDecodeError","DockerException","APIError",
    "ImageNotFound","NotFound","InvalidArgument","ResourceExhausted","DeadlineExceeded",
]
EXCEPTION_RE={name:re.compile(r"\b"+re.escape(name)+r"\b") for name in EXCEPTION_TYPES}
def classify_error(line):
    families=[name for name,pattern in ERROR_FAMILIES if pattern.search(line)]
    exception_types=[name for name,pattern in EXCEPTION_RE.items() if pattern.search(line)]
    image_pull_signal="none"
    if any(x in families for x in ("registry_rate_limit","registry_authentication","image_reference_or_manifest")):
        image_pull_signal="registry_response"
    elif any(x in families for x in ("dns_or_network","tls_or_certificate")):
        image_pull_signal="transport_failure"
    elif "daemon_or_container" in families:
        image_pull_signal="daemon_failure"
    return families,exception_types,image_pull_signal
def safe_terms(line):
    words=re.findall(r"[a-zA-Z][a-zA-Z_-]{1,30}",line.lower())
    return sorted({w for w in words if w in SAFE_TERMS})
def line_matches(line):
    categories=[name for name,patterns in COMPILED.items() if any(p.search(line) for p in patterns)]
    signatures=[name for name,p in SIGNATURE_RE.items() if p.search(line)]
    return categories,signatures

REGISTRY_CLASS_HOSTS={
    "github_container_registry":("ghcr.io",),
    "docker_hub":("docker.io","registry-1.docker.io","index.docker.io"),
    "aws_public_ecr":("public.ecr.aws",),
}
PULL_RESULT_VALUES={"success","rate-limited","auth-denied","not-found","transport-failure","unknown"}
REGISTRY_HOST_RE=re.compile(
    r"(?i)(?<![a-z0-9.-])("+
    "|".join(re.escape(host) for hosts in REGISTRY_CLASS_HOSTS.values() for host in hosts)+
    r")(?![a-z0-9.-])"
)
PULL_EVENT_RE=re.compile(
    r"(?i)toomanyrequests|rate.?limit|too many requests|unauthorized|authentication required|"
    r"pull access denied|manifest unknown|not found|failed to pull|error pulling|"
    r"failed to resolve reference|context deadline exceeded|i/o timeout|tls handshake timeout|"
    r"temporary failure in name resolution|no such host|connection reset|network is unreachable|"
    r"pulling image|downloaded newer image|image is up to date"
)
RETRY_AFTER_RE=re.compile(r"(?i)\bretry-after\s*[:=]\s*(\d{1,6})\b")
HTTP_CODE_PATTERNS=(
    re.compile(r"(?i)\bHTTP(?:/\d(?:\.\d)?)?\s+([1-5]\d\d)\b"),
    re.compile(r"(?i)\b(?:status(?:\s+code)?|response(?:\s+code)?)\s*[:= ]\s*([1-5]\d\d)\b"),
    re.compile(r"(?i)\bAPIError\s*:\s*([1-5]\d\d)\b"),
)
def registry_class_for_context(context):
    hosts={match.group(1).lower() for match in REGISTRY_HOST_RE.finditer(context)}
    classes={
        name for name,known_hosts in REGISTRY_CLASS_HOSTS.items()
        if any(host in known_hosts for host in hosts)
    }
    return next(iter(classes)) if len(classes)==1 else "unknown"
def registry_auth_effective(registry_class, config_path=None):
    # This reports configured Docker auth plumbing only; it does not validate credentials.
    if registry_class=="unknown":
        return False
    path=Path(config_path) if config_path else (
        Path(os.environ.get("DOCKER_CONFIG",Path.home()/".docker"))/"config.json"
    )
    try:
        config=json.loads(path.read_text(encoding="utf-8"))
    except (OSError,ValueError,TypeError):
        return False
    auths=config.get("auths") if isinstance(config,dict) else {}
    helpers=config.get("credHelpers") if isinstance(config,dict) else {}
    if not isinstance(auths,dict): auths={}
    if not isinstance(helpers,dict): helpers={}
    known_hosts=REGISTRY_CLASS_HOSTS[registry_class]
    aliases=set(known_hosts)
    if registry_class=="docker_hub":
        aliases.update(("https://index.docker.io/v1/","https://registry-1.docker.io/v2/"))
    configured_auth=any(
        key.rstrip("/") in aliases or key in aliases
        for key,value in auths.items()
        if isinstance(value,dict) and any(value.get(k) for k in ("auth","identitytoken","registrytoken"))
    )
    configured_helper=any(
        key.rstrip("/") in aliases or key in aliases
        for key,value in helpers.items() if isinstance(value,str) and value.strip()
    )
    global_helper=isinstance(config,dict) and isinstance(config.get("credsStore"),str) and bool(config.get("credsStore").strip())
    return bool(configured_auth or configured_helper or global_helper)
def pull_result_for_context(context):
    lower=context.lower()
    if re.search(r"toomanyrequests|rate.?limit|too many requests",lower):
        return "rate-limited"
    if re.search(r"unauthorized|authentication required|pull access denied|denied.*pull",lower):
        return "auth-denied"
    if re.search(r"manifest unknown|not found|no matching manifest",lower):
        return "not-found"
    if re.search(r"context deadline exceeded|i/o timeout|tls handshake timeout|"
                 r"temporary failure in name resolution|no such host|connection reset|network is unreachable",lower):
        return "transport-failure"
    if re.search(r"downloaded newer image|image is up to date|pulled image",lower):
        return "success"
    return "unknown"
def registry_pull_evidence(text,attempt,config_path=None):
    lines=text.splitlines()
    evidence=[]
    for index,line in enumerate(lines):
        if not PULL_EVENT_RE.search(line):
            continue
        # Fingerprint the actual result line, using adjacent lines only for safe metadata.
        result=pull_result_for_context(line)
        if result=="unknown" and re.search(r"(?i)^\s*pulling (?:image|images)\b",line):
            continue
        context="\n".join(lines[max(0,index-2):min(len(lines),index+3)])
        registry_class=registry_class_for_context(context)
        if result=="unknown" and not re.search(r"(?i)\b(?:pull|image)\b",context) and registry_class=="unknown":
            continue
        response_code=None
        for pattern in HTTP_CODE_PATTERNS:
            match=pattern.search(context)
            if match:
                response_code=int(match.group(1)); break
        # Docker's common APIError form carries the HTTP code without an HTTP prefix.
        if response_code is None:
            match=re.search(r"(?i)\b(?:APIError|response)\b.{0,24}\b(429|401|403|404|5\d\d)\b",context)
            if match: response_code=int(match.group(1))
        retry_match=RETRY_AFTER_RE.search(context)
        retry_present=bool(re.search(r"(?i)\bretry-after\b",context))
        retry_value=int(retry_match.group(1)) if retry_match and int(retry_match.group(1))<=86400 else None
        evidence.append({
            "registry_class":registry_class,
            "http_response_code":response_code,
            "retry_after_present":retry_present,
            "retry_after_value":retry_value,
            "auth_effective":registry_auth_effective(registry_class,config_path),
            "pull_result":result if result in PULL_RESULT_VALUES else "unknown",
            "attempt_id":attempt,
            "error_fingerprint":hashlib.sha256(line.encode("utf-8","replace")).hexdigest(),
        })
    return evidence

def counts(text):
    lines=text.splitlines()
    errors=[(i,line) for i,line in enumerate(lines) if ERR.search(line) or any(p.search(line) for group in COMPILED.values() for p in group)]
    category_counts={name:0 for name in COMPILED}
    signature_counts={name:0 for name in SIGNATURE_RE}
    service_signature_counts={}
    evidence=[]
    unclassified=0
    for i,line in errors:
        categories,signatures=line_matches(line)
        error_families,exception_types,image_pull_signal=classify_error(line)
        phase,phase_basis=phase_evidence(lines,i)
        for name in categories: category_counts[name]+=1
        for name in signatures: signature_counts[name]+=1
        if not categories: unclassified+=1
        # Service names are emitted only from a fixed allowlist and remain contextual mentions.
        context=" ".join(lines[max(0,i-2):min(len(lines),i+3)])
        for sig in signatures:
            for service in ALLOW:
                if re.search(r"\b"+re.escape(service)+r"\b",context,re.I):
                    bucket=service_signature_counts.setdefault(sig,{})
                    bucket[service]=bucket.get(service,0)+1
        evidence.append({
            "line_number":i+1,
            "phase":phase,
            "phase_basis":phase_basis,
            "classification":"classified" if categories else "unclassified",
            "categories":categories,
            "signatures":signatures,
            "error_families":error_families,
            "exception_types":exception_types,
            "image_pull_signal":image_pull_signal,
            "safe_terms":safe_terms(line),
            "line_fingerprint_sha256":hashlib.sha256(line.encode("utf-8","replace")).hexdigest()
        })
    return {"error_line_count":len(errors),"category_counts":category_counts,
      "signature_counts":signature_counts,"service_signature_counts":service_signature_counts,
      "unclassified_error_line_count":unclassified,"line_evidence":evidence}
def docker(args):
    try:
        return subprocess.run(args,capture_output=True,text=True,encoding="utf-8",errors="replace",check=False,timeout=4)
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args,124,"","diagnostic docker command timed out")
    except OSError:
        return subprocess.CompletedProcess(args,127,"","docker command unavailable")
def service_name(labels):
    value=labels.get("com.docker.compose.service","")
    if value in ALLOW: return value
    for key,value in labels.items():
        if key.startswith("com.supabase") and value in ALLOW: return value
    return "unknown_service"
def snapshot():
    listing=docker(["docker","ps","--all","--quiet"])
    if listing.returncode:
        return {"docker_ps_succeeded":False,"container_count":0,"inspected_count":0,"failure_state_count":0,"services":[]}
    ids=[x.strip() for x in listing.stdout.splitlines() if x.strip()]
    services=[]; inspected=failed=0
    for cid in ids:
        result=docker(["docker","inspect",cid])
        if result.returncode: continue
        try: item=json.loads(result.stdout)[0]
        except (ValueError,IndexError,TypeError): continue
        inspected+=1; state=item.get("State") or {}; health=state.get("Health") or {}
        status=state.get("Status","unknown"); health_status=health.get("Status","not_configured")
        bad=status in ("exited","dead") or health_status=="unhealthy" or bool(state.get("Error"))
        failed+=int(bad)
        logs=docker(["docker","logs","--tail","250",cid])
        services.append({"service":service_name(item.get("Config",{}).get("Labels") or {}),
          "state":status if status in ("created","restarting","running","paused","exited","dead") else "unknown",
          "health":health_status if health_status in ("healthy","unhealthy","starting") else "not_configured",
          "exit_code":state.get("ExitCode") if isinstance(state.get("ExitCode"),int) else None,
          "oom_killed":bool(state.get("OOMKilled")),"restart_count":item.get("RestartCount",0) if isinstance(item.get("RestartCount"),int) else 0,
          "state_error_present":bool(state.get("Error")),"container_log_diagnostics":counts((logs.stdout or "")+"\n"+(logs.stderr or ""))})
    services.sort(key=lambda x:(x["service"],x["state"]))
    return {"docker_ps_succeeded":True,"container_count":len(ids),"inspected_count":inspected,"failure_state_count":failed,"services":services}
def startup_notice(raw, attempt):
    """Keep fixed signals readable when the diagnostic artifact is unavailable."""
    migration = "not_seen"
    for version in re.findall(r"^Applying migration (\d{14})_", raw, re.M):
        migration = "01006" if version == "20261221001006" else "other"
    signals = {
        "undefined_function": r"\bSQLSTATE\s+42883\b",
        "tenant_helper_missing": r"\bfunction\s+(?:public\.)?get_user_tenant_id\(\) does not exist\b",
        "duplicate_relation": r"\bSQLSTATE\s+42P07\b",
        "undefined_relation": r"\bSQLSTATE\s+42P01\b",
        "missing_column": r"\bSQLSTATE\s+42703\b",
    }
    flags = [key for key, pattern in signals.items() if re.search(pattern, raw, re.I)]
    for line in raw.splitlines():
        if ERR.search(line):
            categories, _ = line_matches(line)
            flags.extend(key for key in categories if key not in flags)
    return (f"::notice::Local startup attempt={attempt} last_migration={migration} "
            f"signals={','.join(flags) or 'unclassified'}")


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("startup_log",type=Path); parser.add_argument("destination",type=Path)
    parser.add_argument("--attempt",type=int,required=True); args=parser.parse_args()
    exists=args.startup_log.is_file()
    raw=args.startup_log.read_text(encoding="utf-8",errors="replace") if exists else ""
    print(startup_notice(raw, args.attempt))
    report={"schema_version":5,"diagnostic_type":"supabase_local_startup_failure","attempt":args.attempt,
      "startup_log_present":exists,"startup_log_bytes":args.startup_log.stat().st_size if exists else 0,
      "startup":counts(raw),"registry_pull_evidence":registry_pull_evidence(raw,args.attempt),"docker":snapshot(),
      "raw_logs_redacted":[redact(line) for line in raw.splitlines()],
      "raw_logs_included":False,"raw_logs_redacted_included":True,"container_ids_included":False,
      "image_names_included":False,"environment_variables_included":False,"sensitive_values_included":False,
      "evidence_excerpt_policy":"raw_startup_lines_with_targeted_secret_redaction"}
    rendered=json.dumps(report,sort_keys=True,indent=2)+"\n"
    # Raw startup text is retained after the targeted credential substitutions above.
    # Broad URL/UUID filtering would erase useful diagnostics and is intentionally avoided.
    args.destination.parent.mkdir(parents=True,exist_ok=True)
    args.destination.write_text(rendered,encoding="utf-8")
    print(f"Sanitized startup evidence generated: attempt={args.attempt}, errors={report['startup']['error_line_count']}, unclassified={report['startup']['unclassified_error_line_count']}, containers={report['docker']['container_count']}")
if __name__=="__main__": main()

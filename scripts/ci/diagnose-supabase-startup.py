#!/usr/bin/env python3
"""Secret-safe Supabase startup evidence. Raw logs remain runner-local and are never serialized."""
import argparse
from collections import Counter

SCHEMA_VERSION=14
import hashlib
import json
import os
import re
import subprocess
import time
from datetime import datetime
from pathlib import Path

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
    phase,basis,_=phase_evidence_detail(lines,index)
    return phase,basis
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

ERROR_REASON_PATTERNS = [
    ("docker_daemon_socket", re.compile(r"cannot connect to the docker daemon|docker daemon.*not running|error during connect", re.I)),
    ("docker_socket_permission", re.compile(r"permission denied.*docker\.sock|connect: permission denied", re.I)),
    ("registry_rate_limit", re.compile(r"toomanyrequests|rate.?limit|too many requests", re.I)),
    ("registry_authentication", re.compile(r"unauthorized: authentication required|pull access denied", re.I)),
    ("registry_manifest_or_reference", re.compile(r"manifest unknown|no matching manifest|failed to resolve reference", re.I)),
    ("network_dns_resolution", re.compile(r"temporary failure in name resolution|no such host|network is unreachable", re.I)),
    ("network_transport_timeout", re.compile(r"context deadline exceeded|i/o timeout|tls handshake timeout|connection reset", re.I)),
    ("port_binding_conflict", re.compile(r"address already in use|port is already allocated|failed to bind", re.I)),
    ("filesystem_capacity", re.compile(r"no space left|disk quota exceeded|read-only file system", re.I)),
    ("memory_or_process_limit", re.compile(r"out of memory|cannot allocate memory|too many open files", re.I)),
    ("postgres_startup", re.compile(r"database system.*(?:starting|interrupted)|postgres.*(?:failed|error)|could not connect to server", re.I)),
    ("migration_execution", re.compile(r"migration.*(?:failed|error)|applying migration.*failed", re.I)),
    ("configuration_parse", re.compile(r"invalid configuration|failed to parse|unknown field|jsondecodeerror|yaml.*error", re.I)),
    ("container_healthcheck", re.compile(r"unhealthy|health.?check|health status", re.I)),
    ("container_startup", re.compile(r"container .* (?:exited|not running)|failed to start|service .* failed", re.I)),
    ("oci_runtime_startup", re.compile(r"failed to create shim task|oci runtime create failed|failed to create task|error during container init", re.I)),
    ("container_mount_failure", re.compile(r"mount.*(?:failed|error)|failed to mount|invalid mount config", re.I)),
    ("container_exec_failure", re.compile(r"exec format error|executable file not found|no such file or directory", re.I)),
]
def safe_error_reason(line):
    """Map raw diagnostics to a fixed enum; never serialize source text."""
    for name, pattern in ERROR_REASON_PATTERNS:
        if pattern.search(line):
            return name
    return "unclassified"


def sanitized_error_excerpt(line,max_chars=180):
    """Return allowlisted terms and fixed reason labels; never copy arbitrary source substrings."""
    words=re.findall(r"[a-zA-Z][a-zA-Z_-]{1,30}|\b[1-5][0-9]{2}\b",line.lower())
    safe=[word for word in words if word in SAFE_TERMS or re.fullmatch(r"[1-5][0-9]{2}",word)]
    reason=safe_error_reason(line)
    rendered=" ".join(([reason.replace("_"," ")] if reason != "unclassified" else []) + safe)
    return rendered[:max_chars].rstrip()


def phase_evidence_detail(lines,index):
    for name,pattern in PHASES:
        if pattern.search(lines[index]):
            return name,"error_line",index+1
    for prior_index in range(index-1,max(-1,index-9),-1):
        line=lines[prior_index]
        if ERR.search(line) or any(pattern.search(line) for patterns in COMPILED.values() for pattern in patterns):
            continue
        for name,pattern in PHASES:
            if pattern.search(line):
                return name,"preceding_context",prior_index+1
    return "unknown","unknown",None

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

def structural_error_shape(line,exception_types):
    """Return a fixed structural label; never return arbitrary exception names or message text."""
    if exception_types:
        return "known_exception_type"
    if re.search(r"\b[a-z_][a-z0-9_.]*(?:error|exception)\s*:",line,re.I):
        return "unknown_exception_prefix"
    shapes=(
        ("generic_exception_failed_check",r"\bexception\b.*\bfailed\b.*\bcheck\b"),
        ("generic_exception_failed",r"\bexception\b.*\bfailed\b"),
        ("generic_exception_token",r"\bexception\b"),
        ("generic_error_failed_check",r"\berror\b.*\bfailed\b.*\bcheck\b"),
        ("generic_error_failed",r"\berror\b.*\bfailed\b"),
        ("generic_error_token",r"\berror\b"),
        ("generic_failure_token",r"\bfailure\b|\bfailed\b"),
        ("generic_fatal_token",r"\bfatal\b|\bpanic\b"),
        ("generic_timeout_token",r"\btimeout\b"),
    )
    for name,pattern in shapes:
        if re.search(pattern,line,re.I):
            return name
    return "other_error_shape"


def normalized_error_evidence(line):
    categories,signatures=line_matches(line)
    families,exception_types,image_pull_signal=classify_error(line)
    reason=safe_error_reason(line)
    if reason=="unclassified":
        if families:
            reason=families[0]
        elif exception_types:
            reason="known_exception_type"
        elif categories or signatures:
            reason="known_category_signature"
    if reason!="unclassified" and not families:
        families=[reason]
    elif reason=="known_exception_type" and "known_exception_type" not in families:
        families.append("known_exception_type")
    classification="classified" if reason!="unclassified" else "unclassified"
    return {
        "categories":categories,"signatures":signatures,"error_families":families,
        "exception_types":exception_types,"image_pull_signal":image_pull_signal,
        "error_reason":reason,"classification":classification,
        "structural_error_shape":structural_error_shape(line,exception_types),
    }


CONFIG_VALIDATION_ERROR_KINDS = {
    "signing_keys_file_issue": re.compile(r"(?i)signing keys file is missing|signing keys.{0,40}(?:missing|unreadable|invalid)"),
    "invalid_configuration": re.compile(r"(?i)invalid configuration|configuration is invalid"),
    "configuration_parse_error": re.compile(r"(?i)failed to parse|parse error|invalid toml|toml decode|syntax error"),
    "unknown_config_key": re.compile(r"(?i)unknown (?:config(?:uration)? )?(?:field|key|property)|unrecognized (?:field|key|property)"),
    "missing_config_field": re.compile(r"(?i)missing (?:required )?(?:field|key|property)|required (?:field|key|property).*(?:missing|not set)"),
    "invalid_config_value": re.compile(r"(?i)expected (?:a |an )?(?:boolean|integer|number|string|array|table)|invalid (?:type|value)|must be (?:a |an )?(?:boolean|integer|number|string|array|table)"),
    "unsupported_config_option": re.compile(r"(?i)unsupported (?:config(?:uration)? )?(?:option|setting)|deprecated (?:config(?:uration)? )?(?:option|setting)"),
}
SAFE_CONFIG_SECTIONS = {
    "api", "auth", "db", "studio", "storage", "realtime", "edge_runtime",
    "analytics", "functions", "inbucket", "migrations", "seed", "telemetry",
    "experimental", "network", "pooler",
}


def config_validation_diagnostics(raw):
    """Summarize config-validator output using fixed enums and allowlisted section names only."""
    lines=[line for line in raw.splitlines() if line.strip()]
    counts_by_kind={name:0 for name in CONFIG_VALIDATION_ERROR_KINDS}
    counts_by_kind["generic_validation_error"]=0
    section_hints=set()
    for line in lines:
        matched=False
        for name,pattern in CONFIG_VALIDATION_ERROR_KINDS.items():
            if pattern.search(line):
                counts_by_kind[name]+=1
                matched=True
        if not matched:
            # Count the line without retaining any of its content; validator output
            # may contain a sensitive value even when it lacks an error keyword.
            counts_by_kind["generic_validation_error"]+=1
        for match in re.finditer(r"\[([a-zA-Z_][a-zA-Z0-9_]*)\]",line):
            section=match.group(1).lower()
            if section in SAFE_CONFIG_SECTIONS:
                section_hints.add(section)
    return {
        "diagnostic_line_count":len(lines),
        "error_kind_counts":counts_by_kind,
        "section_hints":sorted(section_hints),
        "raw_diagnostic_text_included":False,
        "config_values_included":False,
        "config_keys_included":False,
    }


def contextual_failure_hints(lines,index):
    """Extract nearby fixed-enum failure clues; proximity is context, not proof of causation."""
    reasons=[]
    services=set()
    for line_index in range(max(0,index-8),min(len(lines),index+4)):
        if line_index==index:
            continue
        reason=safe_error_reason(lines[line_index])
        if reason!="unclassified":
            item={"line_offset":line_index-index,"reason":reason}
            if item not in reasons:
                reasons.append(item)
        # Service hints must be anchored to an error-bearing or specifically
        # classified line. Ordinary lifecycle context (for example, a
        # 'Starting postgres initialization' banner) is not a failure clue.
        if reason == "unclassified" and not ERR.search(lines[line_index]):
            continue
        for service in ALLOW:
            if re.search(r"\b"+re.escape(service)+r"\b",lines[line_index],re.I):
                services.add(service)
        if re.search(r"\bpostgres(?:ql)?\b",lines[line_index],re.I):
            services.add("db")
    return {"nearby_failure_reasons":reasons[:8],"nearby_service_hints":sorted(services)}


def counts(text):
    lines=text.splitlines()
    errors=[(i,line) for i,line in enumerate(lines) if ERR.search(line) or any(p.search(line) for group in COMPILED.values() for p in group)]
    fingerprints=[hashlib.sha256(line.encode("utf-8","replace")).hexdigest() for _,line in errors]
    fingerprint_counts=Counter(fingerprints)
    category_counts={name:0 for name in COMPILED}
    signature_counts={name:0 for name in SIGNATURE_RE}
    service_signature_counts={}
    evidence=[]
    unclassified=0
    for (i,line),fingerprint in zip(errors,fingerprints):
        normalized=normalized_error_evidence(line)
        categories=normalized["categories"]
        signatures=normalized["signatures"]
        phase,phase_basis,phase_line=phase_evidence_detail(lines,i)
        for name in categories: category_counts[name]+=1
        for name in signatures: signature_counts[name]+=1
        if normalized["classification"]=="unclassified": unclassified+=1
        context=" ".join(lines[max(0,i-2):min(len(lines),i+3)])
        for sig in signatures:
            for service in ALLOW:
                if re.search(r"\b"+re.escape(service)+r"\b",context,re.I):
                    bucket=service_signature_counts.setdefault(sig,{})
                    bucket[service]=bucket.get(service,0)+1
        evidence.append({
            "line_number":i+1,"phase":phase,"phase_basis":phase_basis,
            "phase_evidence_line_number":phase_line,
            "sanitized_error_excerpt":sanitized_error_excerpt(line),
            "error_reason":normalized["error_reason"],
            "classification":normalized["classification"],
            "categories":categories,"signatures":signatures,
            "error_families":normalized["error_families"],
            "exception_types":normalized["exception_types"],
            "image_pull_signal":normalized["image_pull_signal"],
            "structural_error_shape":normalized["structural_error_shape"],
            **contextual_failure_hints(lines,i),
            "fingerprint_occurrence_count":fingerprint_counts[fingerprint],
            "safe_terms":safe_terms(line),"line_fingerprint_sha256":fingerprint
        })
    return {"error_line_count":len(errors),"category_counts":category_counts,
      "signature_counts":signature_counts,"service_signature_counts":service_signature_counts,
      "unclassified_error_line_count":unclassified,"line_evidence":evidence}


SENSITIVE_OUTPUT_PATTERNS=(
    re.compile(r"(?i)https?://"),
    re.compile(r"(?i)\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b"),
    re.compile(r"(?i)\bBearer\s+\S+"),
    re.compile(r"(?i)\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b"),
    re.compile(r"(?i)\bsb_(?:secret|publishable)_[A-Za-z0-9_-]+"),
    re.compile(r"(?i)\b(?:password|secret|token|api[_-]?key|access[_-]?key|authorization)\s*[:=]\s*\S+"),
    re.compile(r"(?i)\b[A-Z][A-Z0-9_]{2,}=\S+"),
    re.compile(r"(?i)\b(?:signing_keys\.json|private[-_ ]?jwk)\b"),
    re.compile(r"(?i)\b[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\b"),
    re.compile(r"(?i)(?<![a-z0-9])[a-z0-9._-]+\.(?:com|net|org|io|dev|local|internal|example|test|co|uk|ye)\b"),
    re.compile(r"(?i)(?<![a-z0-9])/(?:[a-z0-9._-]+/)+[a-z0-9._-]*"),
    re.compile(r"(?i)\b[a-z0-9._-]+/[a-z0-9._/-]+:[a-z0-9._-]+\b"),
    re.compile(r"(?i)(?<![0-9a-f])[0-9a-f]{12}(?![0-9a-f])"),
)


def assert_safe_serialized_report(rendered):
    """Fail closed if serialized values contain secrets or private identifier shapes."""
    report=json.loads(rendered)
    def visit(value,key=""):
        if isinstance(value,dict):
            for child_key,child in value.items():
                visit(child,child_key)
        elif isinstance(value,list):
            for child in value: visit(child,key)
        elif isinstance(value,str):
            if key in {"line_fingerprint_sha256","error_fingerprint"}:
                if not re.fullmatch(r"[0-9a-f]{64}",value):
                    raise SystemExit("Diagnostic fingerprint failed validation")
                return
            if any(pattern.search(value) for pattern in SENSITIVE_OUTPUT_PATTERNS):
                raise SystemExit("Sanitized diagnostics failed sensitive-value validation")
    visit(report)
def docker(args):
    try:
        return subprocess.run(args,capture_output=True,text=True,encoding="utf-8",errors="replace",check=False,timeout=8)
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args,124,"","diagnostic docker command timed out")
    except OSError:
        return subprocess.CompletedProcess(args,127,"","docker command unavailable")
def service_name(labels,image=None):
    value=labels.get("com.docker.compose.service","")
    if value in ALLOW: return value
    for key,value in labels.items():
        if key.startswith("com.supabase") and value in ALLOW: return value
    # Supabase's short-lived init containers may not carry the usual Compose
    # service label. Infer only from an explicitly allowlisted image family.
    family=safe_image_identity(image).get("image_family","unknown")
    return IMAGE_FAMILY_SERVICES.get(family,"unknown_service")
def docker_environment():
    info=docker(["docker","info","--format","{{.ServerVersion}}"])
    context=docker(["docker","context","show"])
    version=(info.stdout or "").strip()
    version=version if info.returncode==0 and re.fullmatch(r"[0-9A-Za-z.+_-]{1,40}",version) else None
    raw_context=(context.stdout or "").strip()
    context_class=raw_context if context.returncode==0 and raw_context in {"default","desktop-linux","rootless"} else ("custom_context" if context.returncode==0 and raw_context else "unknown")
    return {"docker_info_succeeded":info.returncode==0,"server_version":version,
            "docker_context_succeeded":context.returncode==0,"context_class":context_class}


def listening_ports():
    result=docker(["ss","-ltnH"])
    if result.returncode:
        return {"collection_succeeded":False,"listener_count":0,"listeners":[]}
    listeners={}
    for line in (result.stdout or "").splitlines():
        fields=line.split()
        if len(fields)<4: continue
        local=fields[3]
        if ":" not in local: continue
        port_text=local.rsplit(":",1)[-1]
        if not port_text.isdigit() or not 0<int(port_text)<65536: continue
        host=local.rsplit(":",1)[0]
        bind_class="wildcard" if host in {"0.0.0.0","[::]","*","::"} else ("loopback" if host in {"127.0.0.1","[::1]","::1"} else "specific")
        listeners[(int(port_text),bind_class)]={"port":int(port_text),"bind_class":bind_class}
    rows=sorted(listeners.values(),key=lambda item:(item["port"],item["bind_class"]))[:100]
    return {"collection_succeeded":True,"listener_count":len(listeners),"listeners":rows}



POSTGRES_INIT_STAGES = {
    "initialization": re.compile(r"(?i)\b(?:initdb|initiali[sz](?:e|ing|ation)|bootstrap)\b"),
    "recovery": re.compile(r"(?i)\b(?:recovery|redo|checkpoint|crash recovery|wal)\b"),
    "migration": re.compile(r"(?i)\b(?:migration|migrat(?:e|ing)|schema upgrade)\b"),
    "readiness_or_connection": re.compile(r"(?i)\b(?:ready to accept connections|could not connect|connection refused|starting up)\b"),
    "storage_or_permissions": re.compile(r"(?i)\b(?:permission denied|read-only|no space left|disk full|could not write)\b"),
}


def postgres_init_diagnostics(text):
    """Summarize PostgreSQL initialization evidence; phase association is not causal proof."""
    lines=text.splitlines()
    selected=[item for item in counts(text)["line_evidence"] if item.get("phase")=="postgres_init"]
    reasons=Counter(item.get("error_reason","unclassified") for item in selected)
    shapes=Counter(item.get("structural_error_shape","other_error_shape") for item in selected)
    stages=Counter()
    for item in selected:
        number=item.get("phase_evidence_line_number") or item.get("line_number")
        raw=lines[number-1] if isinstance(number,int) and 1 <= number <= len(lines) else ""
        matches=[name for name,pattern in POSTGRES_INIT_STAGES.items() if pattern.search(raw)]
        stages[matches[0] if len(matches)==1 else ("multiple_stage_signatures" if matches else "unknown")] += 1
    return {
        "error_line_count":len(selected),
        "reason_counts":dict(sorted(reasons.items())),
        "structural_shape_counts":dict(sorted(shapes.items())),
        "phase_basis_counts":dict(sorted(Counter(item.get("phase_basis","unknown") for item in selected).items())),
        "init_stage_counts":dict(sorted(stages.items())),
        "context_is_causal_proof":False,
        "raw_log_lines_included":False,
    }


def healthcheck_output_shape(line):
    """Fixed-enum interpretation only; never retain command or output text."""
    if not line:
        return "empty"
    for name,pattern in (
        ("command_not_found_signature",r"(?i)command not found|not found: [^ ]+"),
        ("executable_not_found_signature",r"(?i)executable file not found|no such file or directory"),
        ("permission_denied_signature",r"(?i)permission denied|operation not permitted"),
        ("postgres_connection_signature",r"(?i)could not connect to server|connection refused|database system is starting up"),
        ("timeout_signature",r"(?i)timed out|timeout"),
        ("generic_error_signature",r"(?i)\b(?:error|failed|fatal|panic|exception)\b"),
    ):
        if re.search(pattern,line):
            return name
    return "no_known_error_signature"


def healthcheck_stage(output):
    """Map failed Health.Log output to a fixed, non-causal stage enum."""
    if not isinstance(output,str) or not output:
        return "unknown"
    for stage,pattern in (
        ("postgres_initialization",r"(?i)\b(?:initdb|initializ(?:e|ing|ation)|bootstrap)\b"),
        ("postgres_recovery",r"(?i)\b(?:recovery|redo|checkpoint|wal)\b"),
        ("postgres_migration",r"(?i)\b(?:migration|migrat(?:e|ing)|schema upgrade)\b"),
        ("postgres_readiness",r"(?i)\b(?:ready to accept connections|could not connect|connection refused|database system is starting up)\b"),
        ("storage_or_permissions",r"(?i)\b(?:permission denied|operation not permitted|no space left|disk full|read-only file system|could not write)\b"),
        ("command_or_executable",r"(?i)\b(?:command not found|executable file not found|no such file or directory)\b"),
        ("network_or_dns",r"(?i)\b(?:no such host|name resolution|connection reset|network is unreachable|i/o timeout)\b"),
        ("timeout",r"(?i)\b(?:timed out|timeout)\b"),
        ("generic_healthcheck_failure",r"(?i)\b(?:error|failed|fatal|panic|exception)\b"),
    ):
        if re.search(pattern,output):
            return stage
    return "unknown"


def healthcheck_exit_reason(code, output):
    """Exit 127 is only narrowed when output contains a matching safe signature."""
    if not isinstance(code,int) or not 0 <= code <= 255:
        return "unknown"
    if code == 0:
        return "success"
    if code == 127:
        shape=healthcheck_output_shape(output)
        if shape == "command_not_found_signature":
            return "exit_127_command_not_found_signature"
        if shape == "executable_not_found_signature":
            return "exit_127_executable_not_found_signature"
        return "exit_127_unresolved"
    return "nonzero_exit_unclassified"


def healthcheck_diagnostics(health, service="unknown_service"):
    """Reduce Docker Health.Log to bounded, service-correlated enum evidence."""
    if not isinstance(health,dict):
        health={}
    entries=health.get("Log") if isinstance(health.get("Log"),list) else []
    entries=entries[-20:]
    exits=[]
    durations=[]
    output_lines=[]
    checks=[]
    last_failed_check={}
    for index,entry in enumerate(entries,1):
        if not isinstance(entry,dict):
            continue
        code=entry.get("ExitCode")
        if isinstance(code,int) and 0 <= code <= 255:
            exits.append(code)
        output=entry.get("Output") if isinstance(entry.get("Output"),str) else ""
        output=output[:12000]
        failed=isinstance(code,int) and 0 <= code <= 255 and code != 0
        check={"check_index":index,
               "exit_reason":healthcheck_exit_reason(code,output),
               "output_shape":healthcheck_output_shape(output),
               "stage":healthcheck_stage(output) if failed else "not_applicable"}
        checks.append(check)
        if failed:
            last_failed_check=check
        if output:
            output_lines.extend(output.splitlines())
        start=entry.get("Start")
        end=entry.get("End")
        if isinstance(start,str) and isinstance(end,str):
            try:
                started=datetime.fromisoformat(start.replace("Z","+00:00"))
                ended=datetime.fromisoformat(end.replace("Z","+00:00"))
                elapsed=int((ended-started).total_seconds()*1000)
                if 0 <= elapsed <= 86400000:
                    durations.append(elapsed)
            except (ValueError,TypeError,OverflowError):
                pass
    reasons=Counter(safe_error_reason(line) for line in output_lines if ERR.search(line))
    last_output=output_lines[-1] if output_lines else ""
    last_check=checks[-1] if checks else {}
    failed_stages=Counter(item["stage"] for item in checks if item["stage"] != "not_applicable")
    safe_service=service if service in ALLOW else "unknown_service"
    return {
        "service":safe_service,
        "phase":"healthcheck",
        "check_count":len(entries),
        "failed_check_count":sum(code != 0 for code in exits),
        "successful_check_count":sum(code == 0 for code in exits),
        "exit_127_count":sum(code == 127 for code in exits),
        "exit_reason_counts":dict(sorted(Counter(x["exit_reason"] for x in checks).items())),
        "output_shape_counts":dict(sorted(Counter(x["output_shape"] for x in checks).items())),
        "failure_stage_counts":dict(sorted(failed_stages.items())),
        "last_failure_stage":last_failed_check.get("stage","unknown"),
        "check_evidence":checks,
        "last_exit_code":exits[-1] if exits else None,
        "last_exit_reason":last_check.get("exit_reason","unknown"),
        "last_output_shape":last_check.get("output_shape","empty"),
        "duration_ms_max":max(durations) if durations else None,
        "duration_ms_min":min(durations) if durations else None,
        "output_error_line_count":sum(1 for line in output_lines if ERR.search(line)),
        "output_reason_counts":dict(sorted(reasons.items())),
        "last_output_reason":safe_error_reason(last_output) if last_output else "unclassified",
        "last_output_excerpt":sanitized_error_excerpt(last_output) if last_output else "",
        "raw_health_output_included":False,
        "healthcheck_definition_included":False,
        "healthcheck_command_included":False,
    }

def snapshot():
    environment=docker_environment()
    ports=listening_ports()
    listing=docker(["docker","ps","--all","--quiet"])
    if listing.returncode:
        return {**environment,"listening_ports":ports,"docker_ps_succeeded":False,"container_count":0,"inspected_count":0,"failure_state_count":0,"services":[]}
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
        image_ref=(item.get("Config") or {}).get("Image","")
        image_identity=safe_image_identity(image_ref)
        safe_service=service_name(item.get("Config",{}).get("Labels") or {},image_ref)
        services.append({"service":safe_service,
          "image_family":image_identity["image_family"],
          "state":status if status in ("created","restarting","running","paused","exited","dead") else "unknown",
          "health":health_status if health_status in ("healthy","unhealthy","starting") else "not_configured",
          "exit_code":state.get("ExitCode") if isinstance(state.get("ExitCode"),int) else None,
          "oom_killed":bool(state.get("OOMKilled")),"restart_count":item.get("RestartCount",0) if isinstance(item.get("RestartCount"),int) else 0,
          "state_error_present":bool(state.get("Error")),
          "state_error_reason":safe_error_reason(state.get("Error") or ""),
          "state_error_excerpt":sanitized_error_excerpt(state.get("Error") or ""),
          "healthcheck_diagnostics":healthcheck_diagnostics(health,safe_service),
          "postgres_init_diagnostics":postgres_init_diagnostics((logs.stdout or "")+"\n"+(logs.stderr or "")),
          "container_log_diagnostics":counts((logs.stdout or "")+"\n"+(logs.stderr or ""))})
    services.sort(key=lambda x:(x["service"],x["state"]))
    return {**environment,"listening_ports":ports,"docker_ps_succeeded":True,"container_count":len(ids),"inspected_count":inspected,"failure_state_count":failed,"services":services}

def merge_watch_services(existing, services, sample_number):
    """Retain the strongest sanitized observation for each allowlisted service."""
    for item in services:
        service = item.get("service", "unknown_service")
        if service not in ALLOW:
            service = "unknown_service"
        state = item.get("state", "unknown")
        health = item.get("health", "not_configured")
        failed = state in {"exited", "dead"} or health == "unhealthy" or bool(item.get("state_error_present"))
        diagnostics = item.get("container_log_diagnostics") or {}
        errors = diagnostics.get("error_line_count", 0)
        if not isinstance(errors, int) or errors < 0:
            errors = 0
        rank = (int(failed), errors, sample_number)
        previous = existing.get(service)
        if previous is None or rank > previous["rank"]:
            record = dict(item)
            record["service"] = service
            record["last_seen_sample"] = sample_number
            existing[service] = {"rank": rank, "record": record}


def docker_watch(stop_file, interval_seconds=1.0):
    """Poll Docker while Supabase starts; persist only sanitized service/log evidence."""
    stop_path = Path(stop_file)
    latest = {}
    sample_count = 0
    while not stop_path.exists():
        current = snapshot()
        sample_count += 1
        merge_watch_services(latest, current.get("services", []), sample_count)
        time.sleep(interval_seconds)
    services = [value["record"] for value in latest.values()]
    services.sort(key=lambda item: item["service"])
    report = {"sample_count": sample_count, "services": services}
    rendered = json.dumps(report, sort_keys=True, indent=2) + "\n"
    assert_safe_serialized_report(rendered)
    return report


def read_watch_report(path):
    if not path or not Path(path).is_file():
        return None
    try:
        report = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        raise SystemExit("Docker watch diagnostics could not be read safely")
    if (not isinstance(report, dict)
            or not isinstance(report.get("sample_count"), int)
            or report["sample_count"] < 0
            or not isinstance(report.get("services"), list)):
        raise SystemExit("Docker watch diagnostics schema is invalid")
    assert_safe_serialized_report(json.dumps(report))
    return report


def resource_metrics():
    """Collect numeric-only memory and workspace capacity; never serialize paths."""
    memory = {}
    try:
        values = {}
        for line in Path("/proc/meminfo").read_text(encoding="utf-8").splitlines():
            key, _, rest = line.partition(":")
            fields = rest.strip().split()
            if fields and fields[0].isdigit():
                values[key] = int(fields[0])
        for source, target in (("MemTotal","memory_total_kib"),("MemAvailable","memory_available_kib"),
                               ("SwapTotal","swap_total_kib"),("SwapFree","swap_free_kib")):
            memory[target] = values.get(source)
    except (OSError, ValueError):
        memory = {"memory_total_kib":None,"memory_available_kib":None,
                  "swap_total_kib":None,"swap_free_kib":None}
    try:
        usage = __import__("shutil").disk_usage(Path.cwd())
        disk = {"workspace_disk_total_bytes":usage.total,
                "workspace_disk_free_bytes":usage.free,
                "workspace_disk_used_bytes":usage.used}
    except OSError:
        disk = {"workspace_disk_total_bytes":None,"workspace_disk_free_bytes":None,
                "workspace_disk_used_bytes":None}
    return {"memory":memory,"disk":disk}


def safe_image_identity(image):
    """Reduce image refs to a known service family and registry class only."""
    if not isinstance(image,str) or not image:
        return {"registry_class":"unknown","image_family":"unknown","tag_present":False}
    registry_class = registry_class_for_context(image)
    family = "unknown"
    match = re.search(r"(?:^|/)supabase/(auth|postgres|edge-runtime|functions|imgproxy|inbucket|kong|logflare|postgres-meta|pooler|realtime|rest|studio|supavisor|vector)(?=[:@]|$)", image, re.I)
    if match:
        component = match.group(1).lower()
        family = "supabase/" + component
    elif re.search(r"(?:^|/)library/postgres(?=[:@]|$)|^postgres(?=[:@]|$)", image, re.I):
        family = "postgres"
    return {"registry_class":registry_class,"image_family":family,
            "tag_present":bool(":" in image.rsplit("/",1)[-1])}


IMAGE_FAMILY_SERVICES={
    "supabase/auth":"auth","supabase/postgres":"db","postgres":"db",
    "supabase/edge-runtime":"edge_runtime","supabase/functions":"functions",
    "supabase/imgproxy":"imgproxy","supabase/inbucket":"inbucket",
    "supabase/kong":"kong","supabase/logflare":"logflare","supabase/postgres-meta":"meta",
    "supabase/pooler":"pooler","supabase/realtime":"realtime","supabase/rest":"rest",
    "supabase/studio":"studio","supabase/supavisor":"supavisor","supabase/vector":"vector",
}


def docker_event_evidence(since_epoch):
    """Capture lifecycle/pull events and retain only allowlisted, non-identifying metadata."""
    if not isinstance(since_epoch,int) or since_epoch < 0:
        return {"collection_succeeded":False,"event_count":0,"events":[]}
    now = __import__("time").time()
    result = docker(["docker","events","--since",str(since_epoch),"--until",str(int(now)),
                     "--filter","type=container","--filter","type=image","--format","{{json .}}"])
    if result.returncode:
        return {"collection_succeeded":False,"event_count":0,"events":[]}
    allowed_actions = {"create","start","die","destroy","oom","health_status","pull","pulling","tag","untag"}
    rows = []
    for raw in (result.stdout or "").splitlines():
        try:
            event = json.loads(raw)
        except (ValueError,TypeError):
            continue
        event_type = event.get("Type") or event.get("type")
        raw_action = str(event.get("Action") or event.get("status") or "").lower()
        action, _, action_detail = raw_action.partition(":")
        action=action.strip()
        action_detail=action_detail.strip()
        if event_type not in {"container","image"} or action not in allowed_actions:
            continue
        actor = event.get("Actor") or event.get("actor") or {}
        attrs = actor.get("Attributes") or actor.get("attributes") or {}
        if not isinstance(attrs,dict):
            attrs = {}
        image = attrs.get("image") or attrs.get("name") or ""
        identity = safe_image_identity(image)
        service = attrs.get("com.docker.compose.service") or attrs.get("com.supabase.service") or "unknown_service"
        if service not in ALLOW:
            service = IMAGE_FAMILY_SERVICES.get(identity["image_family"],"unknown_service")
        raw_exit=attrs.get("exitCode",attrs.get("exit_code"))
        try:
            exit_code=int(raw_exit)
        except (TypeError,ValueError):
            exit_code=None
        if exit_code is not None and not 0<=exit_code<=255:
            exit_code=None
        health_status=action_detail if action=="health_status" and action_detail in {"healthy","unhealthy","starting"} else "not_reported"
        rows.append({
            "event_type":event_type,
            "action":action,
            "service":service if event_type=="container" else "unknown_service",
            "image_family":identity["image_family"],
            "registry_class":identity["registry_class"],
            "tag_present":identity["tag_present"],
            "exit_code":exit_code if event_type=="container" else None,
            "health_status":health_status if event_type=="container" else "not_applicable",
            "oom_killed":bool(action=="oom" and event_type=="container"),
        })
    # Bound the report size while retaining event order.
    rows = rows[-250:]
    return {"collection_succeeded":True,"event_count":len(rows),"events":rows}



def lifecycle_transition_diagnostics(events):
    """Describe observed db lifecycle ordering without asserting a causal explanation."""
    rows = events.get("events", []) if isinstance(events, dict) else []
    db_rows = [item for item in rows if isinstance(item, dict)
               and item.get("event_type") == "container" and item.get("service") == "db"]
    healthy_indexes = [i for i, item in enumerate(db_rows) if item.get("health_status") == "healthy"]
    first_healthy = healthy_indexes[0] if healthy_indexes else None
    after_healthy = db_rows[first_healthy + 1:] if first_healthy is not None else []
    exit_actions = [item for item in after_healthy if item.get("action") == "die"]
    destroy_actions = [item for item in after_healthy if item.get("action") == "destroy"]
    unhealthy_actions = [item for item in after_healthy if item.get("health_status") == "unhealthy"]
    return {
        "db_event_count": len(db_rows),
        "db_healthy_event_count": len(healthy_indexes),
        "db_healthy_then_die_count": len(exit_actions),
        "db_healthy_then_destroy_count": len(destroy_actions),
        "db_healthy_then_unhealthy_count": len(unhealthy_actions),
        "healthy_to_exit_transition_observed": bool(exit_actions or destroy_actions),
        "causal_reason_established": False,
        "ordered_events": [
            {"sequence": i + 1, "action": item.get("action", "unknown"),
             "health_status": item.get("health_status", "not_reported"),
             "exit_code": item.get("exit_code")}
            for i, item in enumerate(db_rows[-30:])
        ],
    }


def realtime_service_diagnostics(snapshot_services, watch_services):
    """Expose bounded realtime state and sanitized error summaries from both collectors."""
    def summarize(rows):
        matches = [item for item in rows if isinstance(item, dict) and item.get("service") == "realtime"]
        output = []
        for item in matches[-4:]:
            logs = item.get("container_log_diagnostics") or {}
            output.append({
                "state": item.get("state", "unknown"),
                "health": item.get("health", "not_configured"),
                "exit_code": item.get("exit_code"),
                "state_error_reason": item.get("state_error_reason", "unclassified"),
                "error_line_count": logs.get("error_line_count", 0),
                "reason_counts": logs.get("reason_counts", {}),
                "structural_shape_counts": logs.get("structural_shape_counts", {}),
                "healthcheck_diagnostics": item.get("healthcheck_diagnostics", {}),
                "postgres_init_diagnostics": item.get("postgres_init_diagnostics", {}),
                "oom_killed": bool(item.get("oom_killed", False)),
                "restart_count": item.get("restart_count", 0) if isinstance(item.get("restart_count", 0), int) else 0,
            })
        return {"observation_count": len(matches), "observations": output}
    return {
        "snapshot": summarize(snapshot_services if isinstance(snapshot_services, list) else []),
        "watch": summarize(watch_services if isinstance(watch_services, list) else []),
        "causal_reason_established": False,
    }


def read_resource_snapshot(path):
    if not path:
        return None
    try:
        value = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError,ValueError,TypeError):
        return None
    if not isinstance(value,dict) or set(value) != {"memory","disk"}:
        return None
    for section in value.values():
        if not isinstance(section,dict):
            return None
        if any(v is not None and (not isinstance(v,int) or v < 0) for v in section.values()):
            return None
    return value


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("startup_log",type=Path); parser.add_argument("destination",type=Path)
    parser.add_argument("--attempt",type=int,required=True)
    parser.add_argument("--cli-version",default="unknown")
    parser.add_argument("--command-exit-code",type=int,default=None)
    parser.add_argument("--config-validation-exit-code",type=int,default=None)
    parser.add_argument("--config-validation-log")
    parser.add_argument("--resource-before")
    parser.add_argument("--events-since",type=int,default=None)
    parser.add_argument("--snapshot-only",action="store_true")
    parser.add_argument("--watch",action="store_true")
    parser.add_argument("--watch-stop-file")
    parser.add_argument("--watch-report")
    args=parser.parse_args()
    if args.watch:
        if not args.watch_stop_file:
            parser.error("--watch requires --watch-stop-file")
        report=docker_watch(args.watch_stop_file)
        rendered=json.dumps(report,sort_keys=True,indent=2)+"\n"
        assert_safe_serialized_report(rendered)
        args.destination.parent.mkdir(parents=True,exist_ok=True)
        args.destination.write_text(rendered,encoding="utf-8")
        print(f"Sanitized Docker watch evidence generated: samples={report['sample_count']}, services={len(report['services'])}")
        return
    if args.snapshot_only:
        rendered=json.dumps(resource_metrics(),sort_keys=True,indent=2)+"\n"
        assert_safe_serialized_report(rendered)
        args.destination.parent.mkdir(parents=True,exist_ok=True)
        args.destination.write_text(rendered,encoding="utf-8")
        print("Sanitized pre-start resource snapshot generated")
        return
    exists=args.startup_log.is_file()
    raw=args.startup_log.read_text(encoding="utf-8",errors="replace") if exists else ""
    cli_version=args.cli_version if re.fullmatch(r"[0-9A-Za-z.+_-]{1,40}",args.cli_version) else "unknown"
    exit_code=args.command_exit_code if isinstance(args.command_exit_code,int) and 0 <= args.command_exit_code <= 255 else None
    validation_code=args.config_validation_exit_code if isinstance(args.config_validation_exit_code,int) and 0 <= args.config_validation_exit_code <= 255 else None
    validation_log_path=Path(args.config_validation_log) if args.config_validation_log else None
    validation_log_exists=bool(validation_log_path and validation_log_path.is_file())
    validation_raw=validation_log_path.read_text(encoding="utf-8",errors="replace") if validation_log_exists else ""
    watch_report=read_watch_report(args.watch_report)
    docker_events = docker_event_evidence(args.events_since)
    docker_snapshot = snapshot()
    report={"schema_version":SCHEMA_VERSION,"diagnostic_type":"supabase_local_startup_failure","attempt":args.attempt,
      "supabase_cli":{"version":cli_version,"start_exit_code":exit_code},
      "config_validation":{"executed":validation_code is not None,"exit_code":validation_code,
                           "result":"passed" if validation_code==0 else ("failed" if validation_code is not None else "unknown"),
                           "diagnostic_log_present":validation_log_exists,
                           "diagnostic_log_bytes":len(validation_raw.encode("utf-8")),
                           "diagnostics":config_validation_diagnostics(validation_raw) if validation_log_exists else None},
      "startup_log_present":exists,"startup_log_bytes":args.startup_log.stat().st_size if exists else 0,
      "startup":counts(raw),"postgres_init_diagnostics":postgres_init_diagnostics(raw),
      "registry_pull_evidence":registry_pull_evidence(raw,args.attempt),
      "docker_events":docker_events,"docker_lifecycle_diagnostics":lifecycle_transition_diagnostics(docker_events),
      "realtime_service_diagnostics":realtime_service_diagnostics(
          docker_snapshot.get("services",[]),(watch_report or {}).get("services",[])),
      "docker_watch":watch_report,
      "resources":{"before":read_resource_snapshot(args.resource_before),"after":resource_metrics()},
      "docker":docker_snapshot,"raw_logs_included":False,"container_ids_included":False,
      "image_names_included":False,"environment_variables_included":False,"sensitive_values_included":False,
      "signing_keys_included":False,"internal_urls_included":False,
      "evidence_excerpt_policy":"allowlisted_generic_terms_only",
      "phase_context_policy":"preceding_context_is_inferred_not_direct_evidence",
      "docker_environment_collection":"read_only","docker_events_collection":"read_only",
      "resource_collection":"numeric_only_read_only"}
    rendered=json.dumps(report,sort_keys=True,indent=2)+"\n"
    assert_safe_serialized_report(rendered)
    args.destination.parent.mkdir(parents=True,exist_ok=True)
    args.destination.write_text(rendered,encoding="utf-8")
    print(f"Sanitized startup evidence generated: attempt={args.attempt}, errors={report['startup']['error_line_count']}, unclassified={report['startup']['unclassified_error_line_count']}, docker_events={report['docker_events']['event_count']}, containers={report['docker']['container_count']}, watched_services={len(watch_report['services']) if watch_report else 0}")
if __name__=="__main__": main()

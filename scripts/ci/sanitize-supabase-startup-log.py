#!/usr/bin/env python3
"""Emit category-only, secret-safe diagnostics for an isolated Supabase startup failure."""
import json
import re
import sys
from pathlib import Path

source = Path(sys.argv[1])
destination = Path(sys.argv[2])
raw = source.read_text(encoding="utf-8", errors="replace") if source.is_file() else ""
lines = raw.splitlines()

patterns = {
    "docker_daemon_unavailable": [
        r"cannot connect to the docker daemon",
        r"docker daemon.*not running",
    ],
    "image_pull_or_registry": [
        r"pull access denied",
        r"manifest unknown",
        r"failed to pull",
        r"error pulling",
        r"failed to resolve reference",
        r"unauthorized: authentication required",
        r"toomanyrequests",
    ],
    "network_or_dns": [
        r"context deadline exceeded",
        r"i/o timeout",
        r"tls handshake timeout",
        r"connection reset",
        r"temporary failure in name resolution",
        r"network is unreachable",
        r"no such host",
    ],
    "container_healthcheck": [
        r"unhealthy",
        r"health.?check",
        r"health status",
    ],
    "port_binding_conflict": [
        r"address already in use",
        r"port is already allocated",
        r"bind: address",
    ],
    "resource_exhaustion": [
        r"no space left",
        r"out of memory",
        r"cannot allocate memory",
        r"too many open files",
    ],
    "permission_or_exec": [
        r"permission denied",
        r"operation not permitted",
        r"exec format error",
    ],
    "postgres_startup": [
        r"could not connect to server",
        r"database system is starting up",
        r"postgres.*(?:failed|error)",
    ],
    "configuration_or_migration": [
        r"invalid configuration",
        r"failed to parse",
        r"unknown field",
        r"migration.*failed",
    ],
}
compiled = {
    name: [re.compile(pattern, re.IGNORECASE) for pattern in group]
    for name, group in patterns.items()
}
error_lines = [
    line for line in lines
    if re.search(r"\b(error|failed|failure|fatal|panic|timeout|denied|unhealthy|exception)\b", line, re.I)
]
counts = {
    name: sum(1 for line in error_lines if any(pattern.search(line) for pattern in group))
    for name, group in compiled.items()
}
classified_lines = set()
for name, group in compiled.items():
    if counts[name]:
        for index, line in enumerate(error_lines):
            if any(pattern.search(line) for pattern in group):
                classified_lines.add(index)

unknown_count = max(0, len(error_lines) - len(classified_lines))
classification = [name for name, count in counts.items() if count]
if unknown_count:
    classification.append("unclassified_error_lines")
if not classification:
    classification = ["no_recognized_error_signature"]

report = {
    "schema_version": 1,
    "diagnostic_type": "supabase_local_startup_failure",
    "startup_log_present": source.is_file(),
    "startup_log_bytes": source.stat().st_size if source.is_file() else 0,
    "error_line_count": len(error_lines),
    "category_counts": counts,
    "unclassified_error_line_count": unknown_count,
    "classification": classification,
    "raw_log_included": False,
    "sensitive_values_included": False,
}
destination.write_text(json.dumps(report, sort_keys=True, indent=2) + "\n", encoding="utf-8")
print("Sanitized Supabase startup diagnostics generated; raw log, URLs, UUIDs, tenant identifiers and credentials were not emitted.")

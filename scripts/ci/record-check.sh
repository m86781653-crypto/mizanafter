#!/usr/bin/env bash
# Only wrap commands with non-sensitive test output. Never upload the runner temp root.
set -euo pipefail
umask 077
dir="${RUNNER_TEMP:?RUNNER_TEMP is required}/mizan-evidence"
mkdir -p "$dir"
kind=${1:?missing check name}
shift
[[ $kind =~ ^[a-z0-9-]+$ ]] || exit 2
log="$dir/$kind.log"

if [[ $kind == supabase-start ]]; then
  # CLI success output includes keys and connection URLs. Keep it outside the artifact.
  raw=${STARTUP_LOG:?missing runner-local startup path}
  rc=0
  supabase start "$@" >"$raw" 2>&1 || rc=$?
  printf 'attempt=%s exit_code=%s\n' "${ATTEMPT:-1}" "$rc" >>"$log"
  python3 - "$raw" >>"$log" <<'PY'
from pathlib import Path
import re
import sys

text = Path(sys.argv[1]).read_text(errors="replace")
for name in re.findall(r"^Applying migration ([0-9]{8,14}_[A-Za-z0-9_-]+\.sql)", text, re.M):
    print("Applying migration", name)
for code in re.findall(r"SQLSTATE [A-Z0-9]{5}\b|HTTP/1\.[01] [45][0-9]{2}\b", text):
    print(code)
PY
  if (( rc )); then
    python3 "$(dirname "$0")/sanitize-supabase-startup-log.py" "$raw" "$dir/start-failure-${ATTEMPT:-1}.json"
  fi
  exit "$rc"
fi

if [[ $kind == playwright-* ]]; then
  export PLAYWRIGHT_JUNIT_OUTPUT_FILE="$dir/$kind.xml"
fi
# Keep individual contract names and exit codes even on a failing pipeline.
printf '\ncheck=%s\n' "$kind" >>"$log"
if [[ $kind == pgtap ]]; then
  printf 'contract=%s\n' "${!#}" >>"$log"
fi
set +e
"$@" 2>&1 | tee -a "$log"
status=("${PIPESTATUS[@]}")
set -e
printf 'exit_code=%s tee_exit_code=%s\n' "${status[@]}" >>"$log"
if (( status[0] )); then exit "${status[0]}"; fi
exit "${status[1]}"

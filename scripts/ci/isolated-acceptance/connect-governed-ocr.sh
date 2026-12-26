#!/usr/bin/env bash
set -euo pipefail
set +x
[[ "${GITHUB_ACTIONS:-}" == true && "${GITHUB_REF:-}" == refs/heads/remediation/mizan-integrity ]]
root="$RUNNER_TEMP/mizan-governed-ocr"
eval "$(supabase status -o env)"
python3 - "$DB_URL" "$API_URL" <<'PY'
import sys, urllib.parse
for url in sys.argv[1:]:
 assert urllib.parse.urlsplit(url).hostname in ('127.0.0.1','localhost')
PY
test ! -e supabase/.temp/project-ref
mapfile -t edge < <(docker ps --filter name=supabase_edge_runtime_ --format '{{.ID}}')
[[ "${#edge[@]}" == 1 ]]
docker network connect "mizan-ocr-$GITHUB_RUN_ID" "${edge[0]}"
# Local-only fixture values passed through stdin (not command-line args).
{
  printf "SELECT vault.create_secret('%s','mizan_meter_identity_ci_ephemeral');\n" "$(cat "$root/attestation-key")"
  printf "SELECT vault.create_secret('%s','mizan_subscriber_evidence_hmac');\n" "$(cat "$root/receipt-key")"
} | psql "$DB_URL" -X -v ON_ERROR_STOP=1 > "$root/vault.log" 2>&1
printf 'OCR private worker connected; isolated Vault configured\n' >> "$RUNNER_TEMP/mizan-evidence/commands.txt"

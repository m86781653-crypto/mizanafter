#!/usr/bin/env bash
set -euo pipefail

# Run only after booting a clean Supabase CLI project with generated test
# credentials and applying this branch's migrations.
stack=mizan-r001-isolated
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
database="supabase_db_${stack}"
network="supabase_network_${stack}"
for service in db auth storage; do
  container="supabase_${service}_${stack}"
  if [[ "$(docker inspect --format "{{with index .NetworkSettings.Networks \"$network\"}}{{.NetworkID}}{{end}}" "$container")" == "" ]]; then
    printf 'Missing isolated %s service on %s\n' "$service" "$network" >&2
    exit 1
  fi
done
docker exec -i "$database" psql -X -U postgres -d postgres -v ON_ERROR_STOP=1 < "$root/inventory.sql"
for fixture in "$root/receipts.sql" "$root/production-identity.sql" "$root/interruption-conflict-isolation.sql" "$root/interruption-numeric-conflict-isolation.sql" "$root/../../tests/076_tenant_email_uniqueness.test.sql"; do
  output="$(docker exec -i "$database" psql -X -qAt -U postgres -d postgres -v ON_ERROR_STOP=1 < "$fixture")"
  printf '%s\n' "$output"
  printf '%s\n' "$output" | python3 "$root/check-tap.py"
done

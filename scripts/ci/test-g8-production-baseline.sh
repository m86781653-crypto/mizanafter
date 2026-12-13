#!/usr/bin/env bash
set -euo pipefail

# Run only after building the isolated baseline without the dependencies listed
# by the production audit. The fixture verifies this before touching the DB.
: "${DB_URL:?An isolated PostgreSQL URL is required}"
python3 - <<'PY'
import os
from urllib.parse import urlsplit

url = urlsplit(os.environ["DB_URL"])
if url.scheme not in {"postgres", "postgresql"} or url.hostname not in {"localhost", "127.0.0.1", "::1"}:
    raise SystemExit("G8 baseline rehearsal requires loopback PostgreSQL")
PY

repository="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repository"
artifact_dir="$(mktemp -d)"
trap 'rm -r "$artifact_dir"' EXIT
sql() { psql "$DB_URL" -X -v ON_ERROR_STOP=1 -Atq "$@"; }

sql <<'SQL'
do $baseline$
begin
  if to_regclass('public.interruption_evidence_upload_intents') is not null
     or to_regprocedure('private.mizan_interruption_evidence_upload_allowed(text)') is not null
     or to_regprocedure('private.mizan_current_receivables(uuid)') is not null
     or (select count(*) from pg_attribute
         where attrelid='public.mizan_water_balance'::regclass and attnum>0 and not attisdropped) <> 5
     or to_regclass('private.mizan_project_period_closures') is null
     or not has_function_privilege('supabase_auth_admin','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
     or has_function_privilege('anon','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
     or not exists (select 1 from pg_policies
                    where schemaname='public' and tablename='water_production_meters'
                      and policyname='water_production_meters_select')
  then raise exception 'UNEXPECTED_G8_BASELINE'; end if;
end
$baseline$;
SQL

snapshot() {
  sql <<'SQL'
select jsonb_build_object(
  'public_policies', (select jsonb_agg(to_jsonb(p) order by tablename,policyname)
    from pg_policies p where schemaname='public'),
  'default_acl', (select jsonb_agg(to_jsonb(a) order by defaclrole,defaclnamespace,defaclobjtype)
    from pg_default_acl a),
  'protected_functions', (select jsonb_agg(jsonb_build_array(p.oid::regprocedure::text,
      pg_get_functiondef(p.oid),p.proacl) order by p.oid)
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname in ('public','private') and (p.proname in (
      'mizan_close_project_period','mizan_get_project_period_closure',
      'mizan_before_auth_user_created','mizan_reject_period_closure_mutation','mizan_review_payment')
      or (p.proname='mizan_provision_subtenant' and p.pronargs=9))),
  'period_triggers', (select jsonb_agg(pg_get_triggerdef(oid) order by tgname)
    from pg_trigger where tgrelid='private.mizan_project_period_closures'::regclass),
  'period_acl', (select jsonb_build_array(relacl,relrowsecurity,relforcerowsecurity)
    from pg_class where oid='private.mizan_project_period_closures'::regclass)
);
SQL
}

snapshot > "$artifact_dir/before"
migration=supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql
for attempt in 1 2; do
  sql -f "$migration"
  snapshot > "$artifact_dir/after"
  cmp "$artifact_dir/before" "$artifact_dir/after"
  printf 'G8 replay %s preserved public policies, global default ACL, period closure, payment review and G7 ACL.\n' "$attempt"
done

sql -f supabase/migrations/20261208180000_g8_contract_gap_closure.sql
sql -f supabase/migrations/20261208200000_g8_reliability_and_accuracy.sql
sql -f supabase/migrations/20261208213000_g8_tanks_iwa_invoice_pdf.sql
snapshot > "$artifact_dir/after-gap-closure"
cmp "$artifact_dir/before" "$artifact_dir/after-gap-closure"
printf '%s\n' 'G8 closure preserved the complete public policy catalog, default ACL, period closure, payment review and G7 ACL.'

# The current contracts (including 081) exercise later report authorization.
# Replay successors only after the historical upgrade invariants have passed.
closure=20261217030000_wp_closure_and_baseline_governance.sql
metrics=20261217040000_wp_metrics_offline_and_final_acceptance.sql
previous=''
test -f "supabase/migrations/$closure"
test -f "supabase/migrations/$metrics"
for next in supabase/migrations/*.sql; do
  version="${next##*/}"
  if [[ "${version%%_*}" > 20261208213000 ]]; then
    if [[ "$version" == "$metrics" && "$previous" != "$closure" ]]; then
      echo 'Expected WP-CLOSURE-01 immediately before WP-METRICS-01' >&2
      exit 1
    fi
    previous="$version"
    echo "Replay $version"
    sql -f "$next"
  fi
done

sql -c 'create extension if not exists pgtap with schema extensions'
# Contract 032 also checks a historical default-ACL change. The full-chain
# job still runs it. This baseline preserves its original defaults and
# tests the ten explicit lifecycle grants in 080.
contracts=(
  059_payment_idempotency_payload_scope
  068_a3_rls_compatibility_contract
  077_project_period_closure_contract
  078_g7_security_hardening_contract
  079_g8_root_cause_remediation_contract
  080_g8_production_baseline_upgrade_contract
  081_g8_contract_gap_closure_contract
  082_g8_reliability_and_accuracy_contract
  083_g8_tank_storage_invoice_contract
)
for contract in "${contracts[@]}"; do
  echo "G8 baseline contract: $contract"
  sql -f "supabase/tests/$contract.test.sql" | tee "$artifact_dir/$contract.tap"
  if grep -Eq '^(not ok|# Looks like)' "$artifact_dir/$contract.tap" ||
     ! grep -Eq '^1\.\.[1-9][0-9]*$' "$artifact_dir/$contract.tap"; then
    exit 1
  fi
done

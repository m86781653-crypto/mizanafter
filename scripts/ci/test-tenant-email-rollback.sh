#!/usr/bin/env bash
# Runs only against the existing isolated development database. All DDL and
# fixtures are rolled back, including the rehearsed rollback and reinstallation.
set -euo pipefail
cd "$(dirname "$0")/../.."
migration=supabase/migrations/20261206190000_tenant_email_reservations.sql
rollback=docs/evidence/rollback_reference_tenant_email_uniqueness_01.sql
without_transaction() {
  sed '/^BEGIN;$/d; /^COMMIT;$/d' "$1"
}

{
  printf 'BEGIN;\n'
  without_transaction "$rollback"
  cat <<'SQL'
INSERT INTO public.tenants(id,name_ar,tenant_type,status)
VALUES ('00000000-0000-4000-8000-000000007681','Email Drift','main_tenant','active');
INSERT INTO public.projects(id,name_ar,tenant_id,status)
VALUES ('00000000-0000-4000-8000-000000007682','Email Drift','00000000-0000-4000-8000-000000007681','active');
INSERT INTO private.subtenant_user_slots(tenant_id,project_id,role,full_name,email,token_hash)
VALUES
  ('00000000-0000-4000-8000-000000007681','00000000-0000-4000-8000-000000007682','meter_reader','Test A','drift@test.invalid','drift-a'),
  ('00000000-0000-4000-8000-000000007681','00000000-0000-4000-8000-000000007682','collection_officer','Test B',' DRIFT@test.invalid ','drift-b');
SQL
  without_transaction "$migration"
  cat <<'SQL'
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM private.mizan_email_reservations WHERE email_normalized='drift@test.invalid' AND needs_reconciliation)
     OR (SELECT count(*) FROM private.subtenant_user_slots WHERE token_hash IN ('drift-a','drift-b') AND status='quarantined') <> 2 THEN
    RAISE EXCEPTION 'EMAIL-T06: preexisting conflict was not quarantined';
  END IF;
  BEGIN
    INSERT INTO auth.users(id,aud,role,email)
    VALUES ('00000000-0000-4000-8000-000000007683','authenticated','authenticated','drift@test.invalid');
    RAISE EXCEPTION 'EMAIL-T06: unresolved ownership unexpectedly allowed a new identity';
  EXCEPTION WHEN unique_violation THEN
    IF SQLERRM <> 'EMAIL_NOT_AVAILABLE' THEN RAISE; END IF;
  END;
END $$;
SELECT 'EMAIL-T06: historical conflict preserved and blocked';
SQL
  without_transaction "$rollback"
  cat <<'SQL'
DO $$
BEGIN
  IF to_regclass('private.mizan_email_reservations') IS NOT NULL
     OR (SELECT count(*) FROM private.subtenant_user_slots WHERE token_hash IN ('drift-a','drift-b') AND status='pending') <> 2
     OR position('extensions.digest' IN pg_get_functiondef('public.mizan_claim_subtenant_user_slot(text)'::regprocedure)) = 0 THEN
    RAISE EXCEPTION 'EMAIL-T20: rollback did not restore the baseline';
  END IF;
END $$;
SELECT 'EMAIL-T20: baseline constraints and statuses restored; Claim stayed qualified';
ROLLBACK;
SQL
} | docker exec -i supabase_db_mizanafter-supabase psql -XqAt -v ON_ERROR_STOP=1 -U postgres -d postgres

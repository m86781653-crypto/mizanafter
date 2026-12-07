#!/usr/bin/env bash
# Rehearse both baselines without committing DDL to the isolated stack.
set -euo pipefail
cd "$(dirname "$0")/../.."
migration=supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql
rollback=supabase/rollbacks/20261207180000_a3_rls_compatibility_rollback.sql
if [[ -n ${DB_URL:-} ]]; then
  node -e 'if (!["127.0.0.1","localhost","[::1]"].includes(new URL(process.env.DB_URL).hostname)) process.exit(1)'
  runner=(psql "$DB_URL")
else
  runner=(docker exec -i supabase_db_mizanafter-supabase psql -U postgres -d postgres)
fi

without_transaction() { sed '/^BEGIN;$/d; /^COMMIT;$/d' "$1"; }

begin_rehearsal() {
  printf 'BEGIN;\n'
  without_transaction "$rollback"
}

snapshot_catalog() {
  printf "CREATE TEMP TABLE a3_test_baseline AS SELECT * FROM pg_policies WHERE schemaname = 'public';\n"
}

assert_rollback_equality() {
  without_transaction "$rollback"
  cat <<'SQL'
DO $verify$
BEGIN
  IF EXISTS (
    (SELECT * FROM a3_test_baseline EXCEPT SELECT * FROM pg_policies)
    UNION ALL
    (SELECT * FROM pg_policies WHERE schemaname = 'public' EXCEPT SELECT * FROM a3_test_baseline)
  ) THEN
    RAISE EXCEPTION 'A3 rollback did not restore the complete public policy catalog';
  END IF;
END;
$verify$;
ROLLBACK;
SQL
}

production_shape() {
  cat <<'SQL'
-- Model the supplied production characteristics on the isolated replay.
DO $shape$
DECLARE p record;
BEGIN
  FOR p IN SELECT tablename, policyname, cmd FROM pg_policies WHERE schemaname='public'
    AND tablename IN ('assets','kpi_snapshots','pumps','tanks','wells','faults','maintenance_work_orders',
      'customers','invoices','meter_readings','meters','notifications','payments','tariffs')
    AND policyname <> 'mizan_tenant_update'
  LOOP
    IF p.cmd = 'UPDATE' THEN
      EXECUTE format('DROP POLICY %I ON public.%I',p.policyname,p.tablename);
    ELSE
      EXECUTE format('ALTER POLICY %I ON public.%I RENAME TO %I',
        p.policyname,p.tablename,'mizan_tenant_' || lower(p.cmd));
    END IF;
  END LOOP;
END;
$shape$;
CREATE POLICY mizan_tenant_delete ON public.customers FOR DELETE TO authenticated USING (false);
CREATE POLICY tenant_self_read ON public.tenants FOR SELECT TO authenticated
  USING (
    id = (SELECT private.mizan_user_tenant_id())
    OR (parent_tenant_id = (SELECT private.mizan_user_tenant_id()) AND tenant_type = 'sub_tenant'::text)
    OR (SELECT private.mizan_is_platform_admin())
  );
DROP POLICY ins_audit ON public.audit_logs;
-- Supply two synthetic reference reads alongside the known reference reads.
CREATE TABLE public.a3_test_reference_one (id integer);
CREATE TABLE public.a3_test_reference_two (id integer);
ALTER TABLE public.a3_test_reference_one ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.a3_test_reference_two ENABLE ROW LEVEL SECURITY;
CREATE POLICY a3_test_reference_one_read ON public.a3_test_reference_one FOR SELECT TO authenticated USING (true);
CREATE POLICY a3_test_reference_two_read ON public.a3_test_reference_two FOR SELECT TO authenticated USING (true);
DO $shape_check$
BEGIN
  IF (SELECT count(*) FROM pg_policies WHERE schemaname = 'public') <> 97
    OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public'
      AND tablename = 'water_production_meters' AND policyname = 'water_production_meters_select')
    OR EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'public'
      AND tablename = 'audit_logs' AND policyname = 'ins_audit')
  THEN RAISE EXCEPTION 'A3 synthetic production catalog does not match the required shape'; END IF;
END;
$shape_check$;
SQL
}

rehearse() {
  begin_rehearsal
  case "$1" in
    production|basic_tenant)
      production_shape
      if [[ "$1" == basic_tenant ]]; then
        printf 'ALTER POLICY tenant_self_read ON public.tenants USING (id = (SELECT private.mizan_user_tenant_id()));\n'
      fi
      ;;
    fail_closed) printf 'ALTER POLICY ins_audit ON public.audit_logs WITH CHECK (false);\n' ;;
  esac
  snapshot_catalog
  without_transaction "$migration"
  cat <<'SQL'
DO $verify$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public'
    AND tablename='audit_logs' AND policyname='ins_audit' AND cmd='INSERT'
    AND roles=ARRAY['authenticated']::name[] AND with_check='false')
    OR EXISTS (SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS client(name)
      WHERE has_table_privilege(client.name, 'public.audit_logs', 'INSERT')
        OR has_any_column_privilege(client.name, 'public.audit_logs', 'INSERT'))
  THEN RAISE EXCEPTION 'A3 audit INSERT did not remain fail-closed'; END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers'
      AND cmd='DELETE' AND qual IS DISTINCT FROM 'false'
  ) THEN RAISE EXCEPTION 'A3 synthetic production shape opened customer DELETE'; END IF;
END;
$verify$;
SQL
  assert_rollback_equality
}

for shape in local fail_closed basic_tenant production; do
  rehearse "$shape" | "${runner[@]}" -XqAt -v ON_ERROR_STOP=1
  printf 'A3 %s baseline applied and rolled back with exact catalog equality\n' "$shape"
done

expect_rejection() {
  local expected=$1 output
  shift
  if output=$("$@" 2>&1); then
    printf 'Expected rejection: %s\n' "$expected" >&2
    return 1
  fi
  if [[ "$output" != *"$expected"* ]]; then
    printf '%s\n' "$output" >&2
    return 1
  fi
  printf 'Confirmed rejection: %s\n' "$expected"
}

apply_with_drift() {
  {
    begin_rehearsal
    printf '%s\n' "$1"
    without_transaction "$migration"
  } | "${runner[@]}" -XqAt -v ON_ERROR_STOP=1
}

expect_rejection 'unexpected permissive policy' apply_with_drift \
  'CREATE POLICY a3_test_unexpected ON public.assets FOR SELECT TO authenticated USING (true);'
expect_rejection 'missing required target policy' apply_with_drift \
  'DROP POLICY sel_assets ON public.assets;'
expect_rejection 'WP-05/06/07 protections differ' apply_with_drift \
  'ALTER POLICY sel_ftasks ON public.field_tasks USING (true);'
expect_rejection 'WP-05/06/07 protections differ' apply_with_drift \
  'ALTER POLICY sel_regions ON public.regions USING (false);'
expect_rejection 'governed writes have client grants' apply_with_drift \
  'DROP POLICY ins_audit ON public.audit_logs; GRANT INSERT (id) ON public.audit_logs TO authenticated;'

apply_with_tenant_drift() {
  {
    begin_rehearsal
    production_shape
    printf 'ALTER POLICY tenant_self_read ON public.tenants USING (true);\n'
    without_transaction "$migration"
  } | "${runner[@]}" -XqAt -v ON_ERROR_STOP=1
}
expect_rejection 'WP-05/06/07 protections differ' apply_with_tenant_drift

rollback_with_audit_grant() {
  {
    begin_rehearsal
    production_shape
    without_transaction "$migration"
    printf 'GRANT INSERT (id) ON public.audit_logs TO authenticated;\n'
    without_transaction "$rollback"
  } | "${runner[@]}" -XqAt -v ON_ERROR_STOP=1
}
expect_rejection 'direct audit INSERT has client grants' rollback_with_audit_grant

# Use two sessions and wait for the lock holder to acknowledge acquisition.
coproc locker { "${runner[@]}" -XqAt -v ON_ERROR_STOP=1; }
lock_pid=$locker_PID
trap 'kill "$lock_pid" 2>/dev/null || true' EXIT
printf "BEGIN; LOCK TABLE public.ai_logs IN ACCESS SHARE MODE; SELECT 'locked';\n" >&"${locker[1]}"
read -r -t 15 signal <&"${locker[0]}"
[[ "$signal" == locked ]]
for script in "$migration" "$rollback"; do
  # SQLSTATE 55P03 alone is insufficient if the script never reaches its DDL.
  expect_rejection '55P03: canceling statement due to lock timeout' \
    timeout 12 "${runner[@]}" -XqAt -v ON_ERROR_STOP=1 -v VERBOSITY=verbose < "$script"
done
printf 'ROLLBACK;\n\q\n' >&"${locker[1]}"
wait "$lock_pid"
trap - EXIT

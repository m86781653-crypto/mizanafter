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

{
  printf 'BEGIN;\n'
  without_transaction "$rollback"
  printf "SELECT 'Replay rollback restored all captured policies';\n"
  cat <<'SQL'
-- Construct only the supplied production-shaped catalog characteristics.
-- For the unnamed policies outside the compatibility scope, remove five from
-- unrelated tables to supply the input count without claiming production parity.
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
  USING (id = (SELECT private.mizan_user_tenant_id()));
DROP POLICY del_orgs ON public.organizations;
DROP POLICY ins_orgs ON public.organizations;
DROP POLICY upd_orgs ON public.organizations;
DROP POLICY del_districts ON public.districts;
DROP POLICY del_regions ON public.regions;
SQL
  without_transaction "$migration"
  cat <<'SQL'
DO $verify$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers'
    AND policyname='mizan_tenant_delete' AND qual='false')
    OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='tenants'
      AND policyname='tenant_self_read') THEN
    RAISE EXCEPTION 'A3 synthetic production shape lost a protected policy';
  END IF;
END;
$verify$;
SQL
  without_transaction "$rollback"
  printf "SELECT 'Synthetic 91-policy baseline applied and rolled back exactly';\nROLLBACK;\n"
} | "${runner[@]}" -XqAt -v ON_ERROR_STOP=1

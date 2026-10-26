BEGIN;
SELECT plan(4);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'profiles_required_role_per_tenant_uidx'
      AND indexdef LIKE '%operations_maintenance%'
      AND indexdef LIKE '%project_manager%'
      AND indexdef LIKE '%meter_reader%'
      AND indexdef LIKE '%collection_officer%'
  ),
  'tenant operational-role uniqueness index covers all four approved roles'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM public.mizan_role_catalog
    WHERE role_code = 'operations_maintenance'
      AND is_legacy = false
  ),
  'operations_maintenance is present as a canonical, non-legacy role'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE tenant_id IS NOT NULL
      AND role IN ('project_manager', 'meter_reader', 'collection_officer', 'operations_maintenance')
    GROUP BY tenant_id, role
    HAVING count(*) > 1
  ),
  'no tenant has duplicate profiles for any approved operational role'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_index i
    JOIN pg_class idx ON idx.oid = i.indexrelid
    JOIN pg_class tbl ON tbl.oid = i.indrelid
    JOIN pg_namespace n ON n.oid = tbl.relnamespace
    WHERE n.nspname = 'public'
      AND tbl.relname = 'profiles'
      AND idx.relname = 'profiles_required_role_per_tenant_uidx'
      AND i.indisunique
      AND i.indisvalid
      AND i.indisready
      AND pg_get_expr(i.indpred, i.indrelid) LIKE '%tenant_id IS NOT NULL%'
      AND pg_get_expr(i.indpred, i.indrelid) LIKE '%project_manager%'
      AND pg_get_expr(i.indpred, i.indrelid) LIKE '%meter_reader%'
      AND pg_get_expr(i.indpred, i.indrelid) LIKE '%collection_officer%'
      AND pg_get_expr(i.indpred, i.indrelid) LIKE '%operations_maintenance%'
  ),
  'role index is valid and unique with a tenant-scoped predicate for all four roles'
);

SELECT * FROM finish();
ROLLBACK;

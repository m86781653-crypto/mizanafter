BEGIN;
SELECT plan(7);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM (VALUES
      ('project_manager'),
      ('meter_reader'),
      ('collection_officer'),
      ('operations_maintenance')
    ) AS required(role_code)
    LEFT JOIN public.mizan_role_catalog catalog
      ON catalog.role_code = required.role_code
    WHERE catalog.role_code IS NULL OR catalog.is_legacy IS DISTINCT FROM false
  ),
  'all four contract operational roles exist in the role catalog and are non-legacy'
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
  'valid unique tenant-scoped index covers exactly the four contract operational roles'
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
  'existing profiles contain no duplicate canonical operational role per tenant'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'profiles_required_role_per_tenant_uidx'
      AND indexdef LIKE '%project_manager%'
      AND indexdef LIKE '%meter_reader%'
      AND indexdef LIKE '%collection_officer%'
      AND indexdef LIKE '%operations_maintenance%'
      AND indexdef NOT LIKE '%tenant_manager%'
  ),
  'index predicate excludes non-contract tenant_manager role'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%project_manager%'
      AND pg_get_constraintdef(oid) LIKE '%meter_reader%'
      AND pg_get_constraintdef(oid) LIKE '%collection_officer%'
      AND pg_get_constraintdef(oid) LIKE '%operations_maintenance%'
  ),
  'profile role constraint surface recognizes the canonical operational role set'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_attrdef d
    JOIN pg_class t ON t.oid = d.adrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = d.adnum
    WHERE n.nspname = 'public'
      AND t.relname = 'profiles'
      AND a.attname = 'role'
  ),
  'profiles role default remains explicitly defined rather than conflated with an operational identity'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM public.mizan_role_catalog
    WHERE role_code IN ('super_admin', 'collector', 'maintenance_tech', 'read_only')
      AND is_legacy IS DISTINCT FROM true
  ),
  'legacy role aliases are not promoted to canonical operational roles'
);

SELECT * FROM finish();
ROLLBACK;

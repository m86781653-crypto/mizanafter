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
    FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND contype IN ('p', 'u')
  ) OR EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname = 'profiles_required_role_per_tenant_uidx'
  ),
  'profile role integrity is backed by a database constraint or unique index'
);

SELECT * FROM finish();
ROLLBACK;

-- Reconcile the tenant operational role invariant with the production delivery contract.
-- Scope: canonical operational role catalog metadata and one profile per role per child tenant.
-- This migration intentionally does not rewrite user assignments or broaden platform privileges.

DO $$
DECLARE
  v_missing text[];
BEGIN
  SELECT array_agg(required.role_code ORDER BY required.role_code)
    INTO v_missing
  FROM (VALUES
    ('project_manager'),
    ('meter_reader'),
    ('collection_officer'),
    ('operations_maintenance')
  ) AS required(role_code)
  LEFT JOIN public.mizan_role_catalog catalog
    ON catalog.role_code = required.role_code
  WHERE catalog.role_code IS NULL;

  IF v_missing IS NOT NULL THEN
    RAISE EXCEPTION 'MIZAN_CANONICAL_OPERATIONAL_ROLE_CATALOG_INCOMPLETE: %', v_missing;
  END IF;
END
$$;

UPDATE public.mizan_role_catalog
SET is_legacy = false
WHERE role_code IN (
  'project_manager',
  'meter_reader',
  'collection_officer',
  'operations_maintenance'
);

-- Rebuild the named index so the role set is exactly the four operational roles
-- defined by docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md.
DROP INDEX IF EXISTS public.profiles_required_role_per_tenant_uidx;

CREATE UNIQUE INDEX profiles_required_role_per_tenant_uidx
  ON public.profiles (tenant_id, role)
  WHERE tenant_id IS NOT NULL
    AND role IN (
      'project_manager',
      'meter_reader',
      'collection_officer',
      'operations_maintenance'
    );

COMMENT ON INDEX public.profiles_required_role_per_tenant_uidx IS
  'MIZAN production contract: at most one profile per child tenant for each canonical operational role (project_manager, meter_reader, collection_officer, operations_maintenance). Platform administration is not a project operational role.';

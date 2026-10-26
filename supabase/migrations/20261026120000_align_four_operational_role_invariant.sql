-- Align the tenant-level role invariant with the product owner's approved
-- four-role model (docs/mizanbaseline/decisions/2026-10-15-four-operational-roles.md).
-- This migration changes schema/catalog metadata only; it does not provision users
-- or mutate operational records.
BEGIN;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE tenant_id IS NOT NULL
      AND role IN (
        'project_manager',
        'meter_reader',
        'collection_officer',
        'operations_maintenance'
      )
    GROUP BY tenant_id, role
    HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION
      'FOUR_OPERATIONAL_ROLE_DUPLICATES_EXIST; reconcile duplicate profiles before applying this migration';
  END IF;
END
$$;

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
  'MIZAN sub-tenant invariant: at most one project manager, meter reader, collection officer, and operations/maintenance officer per tenant.';

INSERT INTO public.mizan_role_catalog (role_code, name_ar, description_ar, is_legacy)
VALUES (
  'operations_maintenance',
  'مسؤول التشغيل والصيانة',
  'دور تشغيلي معتمد لمشاريع المياه الفرعية',
  false
)
ON CONFLICT (role_code) DO UPDATE
SET name_ar = EXCLUDED.name_ar,
    description_ar = EXCLUDED.description_ar,
    is_legacy = false;

COMMIT;

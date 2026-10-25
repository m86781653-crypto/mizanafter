-- The approved child-project role contract includes operations_maintenance.
-- The onboarding slot constraint and secondary profile constraint already allow it,
-- but profiles_role_allowed_chk in the live schema does not. Keep all profile
-- role checks aligned so the fourth role can be claimed without a check violation.
BEGIN;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_role_allowed_chk;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_role_allowed_chk
  CHECK (
    role = ANY (
      ARRAY[
        'platform_admin'::text,
        'central_governance'::text,
        'project_manager'::text,
        'meter_reader'::text,
        'collection_officer'::text,
        'operations_maintenance'::text,
        'operations_officer'::text,
        'maintenance_officer'::text,
        'technician'::text,
        'data_exception_officer'::text,
        'viewer'::text,
        'tenant_manager'::text,
        'collector'::text,
        'maintenance_tech'::text,
        'read_only'::text,
        'super_admin'::text
      ]
    )
  );

COMMIT;

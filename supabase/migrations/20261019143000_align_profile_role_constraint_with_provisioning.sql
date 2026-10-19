-- The central-governance provisioning RPC creates four slots, including operations_maintenance.
-- The onboarding claim RPC inserts the slot role into public.profiles; every active profile
-- role check must therefore permit the same canonical fourth role.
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

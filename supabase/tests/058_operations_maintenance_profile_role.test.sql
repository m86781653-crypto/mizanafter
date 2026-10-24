BEGIN;
SELECT plan(2);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND conname = 'profiles_role_allowed_chk'
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%operations_maintenance%'
  ),
  'profile role allowlist includes the fourth approved operational role'
);

INSERT INTO public.tenants (id, name_ar, name_en, tenant_type, status, parent_tenant_id)
VALUES
  ('00000000-0000-4000-8000-000000000581', 'Role Contract Main', 'Role Contract Main', 'main_tenant', 'active', NULL),
  ('00000000-0000-4000-8000-000000000582', 'Role Contract Sub', 'Role Contract Sub', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000000581');

INSERT INTO auth.users (id, aud, role, email, email_confirmed_at, created_at, updated_at, raw_user_meta_data)
VALUES (
  '00000000-0000-4000-8000-000000000583',
  'authenticated',
  'authenticated',
  'operations-maintenance-role-contract@test.invalid',
  now(), now(), now(), '{}'::jsonb
);

INSERT INTO public.profiles (id, email, full_name, role, must_change_password, tenant_id)
VALUES (
  '00000000-0000-4000-8000-000000000583',
  'operations-maintenance-role-contract@test.invalid',
  'Operations Maintenance Contract',
  'operations_maintenance',
  true,
  '00000000-0000-4000-8000-000000000582'
);

SELECT is(
  (SELECT role FROM public.profiles WHERE id = '00000000-0000-4000-8000-000000000583'),
  'operations_maintenance',
  'fourth operational role can be persisted to a profile'
);

SELECT * FROM finish();
ROLLBACK;

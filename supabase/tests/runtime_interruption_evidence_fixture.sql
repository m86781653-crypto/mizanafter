-- Isolated DBV-FIX-03B runtime fixture. Applied only to ephemeral local Supabase in CI.
-- No production credentials or remote database are used.
insert into public.tenants(id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000901','DBV Runtime Main','DBV Runtime Main','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000902','DBV Runtime Sub','DBV Runtime Sub','sub_tenant','active','00000000-0000-4000-8000-000000000901');

insert into public.projects(id,name_ar,tenant_id,status)
values ('00000000-0000-4000-8000-000000000903','DBV Runtime Project','00000000-0000-4000-8000-000000000902','active');

-- GoTrue password lookup scopes users to uuid.Nil; auth.users.instance_id is nullable
-- and has no default, so this isolated user must explicitly use the default instance.
-- GoTrue's current password implementation uses bcrypt.DefaultCost (10).
-- Generate the bcrypt hash with pgcrypto crypt/gen_salt at the same cost and verify
-- it before inserting so a non-compatible hash fails the fixture immediately.
DO $fixture$
DECLARE
  v_password CONSTANT text := 'MizanRuntimeTest#2026';
  v_password_hash text;
BEGIN
  v_password_hash := extensions.crypt(v_password, extensions.gen_salt('bf', 10));

  IF v_password_hash IS NULL
     OR v_password_hash <> extensions.crypt(v_password, v_password_hash) THEN
    RAISE EXCEPTION 'DBV runtime fixture bcrypt hash self-verification failed';
  END IF;

  INSERT INTO auth.users(
    id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
    confirmation_token,recovery_token,email_change,email_change_token_new,
    email_change_token_current,phone_change,phone_change_token,reauthentication_token,
    raw_app_meta_data,raw_user_meta_data,created_at,updated_at
  ) VALUES (
    '00000000-0000-4000-8000-000000000904',
    '00000000-0000-0000-0000-000000000000',
    'authenticated','authenticated','dbv-runtime-user@test.invalid',
    v_password_hash,
    now(),
    '','','','','','','','',
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"full_name":"DBV Runtime User","role":"operations_maintenance","must_change_password":false}'::jsonb,
    now(),now()
  );
END
$fixture$;

-- A direct auth.users insert bypasses GoTrue's identity creation path.
-- Email identity provider_id is the auth.users UUID string; identity_data.sub
-- carries the same value, and email_verified reflects the confirmed fixture email.
-- auth.identities.id is a separate UUID primary key with a database default.
INSERT INTO auth.identities(
  id,provider_id,user_id,identity_data,provider,created_at,updated_at
) VALUES (
  '00000000-0000-4000-8000-000000000909',
  '00000000-0000-4000-8000-000000000904',
  '00000000-0000-4000-8000-000000000904',
  jsonb_build_object(
    'sub','00000000-0000-4000-8000-000000000904',
    'email','dbv-runtime-user@test.invalid',
    'email_verified',true
  ),
  'email',
  now(),now()
);

-- Fail at fixture setup if GoTrue-compatible credentials or email identity
-- were not persisted exactly as required by the runtime integration.
DO $fixture_assert$
DECLARE
  v_user_id CONSTANT uuid := '00000000-0000-4000-8000-000000000904';
  v_password CONSTANT text := 'MizanRuntimeTest#2026';
  v_password_hash text;
  v_identity_count integer;
  v_null_auth_string_columns integer;
BEGIN
  SELECT count(*)::integer
    INTO v_null_auth_string_columns
  FROM auth.users
  WHERE id = v_user_id
    AND (
      confirmation_token IS NULL
      OR recovery_token IS NULL
      OR email_change IS NULL
      OR email_change_token_new IS NULL
      OR email_change_token_current IS NULL
      OR phone_change IS NULL
      OR phone_change_token IS NULL
      OR reauthentication_token IS NULL
      OR aud IS NULL
      OR role IS NULL
    );

  IF v_null_auth_string_columns <> 0 THEN
    RAISE EXCEPTION 'DBV runtime fixture auth.users contains NULL GoTrue string fields';
  END IF;

  SELECT encrypted_password
    INTO v_password_hash
  FROM auth.users
  WHERE id = v_user_id
    AND email = 'dbv-runtime-user@test.invalid';

  IF v_password_hash IS NULL
     OR v_password_hash <> extensions.crypt(v_password, v_password_hash) THEN
    RAISE EXCEPTION 'DBV runtime fixture stored bcrypt hash does not match test password';
  END IF;

  SELECT count(*)::integer
    INTO v_identity_count
  FROM auth.identities
  WHERE user_id = v_user_id
    AND provider = 'email'
    AND provider_id = v_user_id::text
    AND identity_data ->> 'sub' = v_user_id::text
    AND identity_data ->> 'email' = 'dbv-runtime-user@test.invalid'
    AND identity_data ->> 'email_verified' = 'true';

  IF v_identity_count <> 1 THEN
    RAISE EXCEPTION 'DBV runtime fixture expected exactly one matching email identity; found %', v_identity_count;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM auth.identities
    WHERE id = '00000000-0000-4000-8000-000000000909'
      AND id IS NOT NULL
      AND provider_id = v_user_id::text
      AND provider_id IS NOT NULL
      AND user_id = v_user_id
      AND provider = 'email'
      AND identity_data IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'DBV runtime fixture email identity primary/provider linkage is incomplete';
  END IF;
END
$fixture_assert$;

-- Seed the operational profile required by this isolated runtime fixture.
-- The prior clean-chain CI run inserted auth.users successfully but found no
-- matching profile row (the former UPDATE affected zero rows). Keep all table
-- constraints and triggers enabled; ON CONFLICT also supports environments where
-- an auth-user provisioning trigger has already created the profile.
insert into public.profiles(
 id,email,full_name,role,tenant_id,project_id,must_change_password
) values (
 '00000000-0000-4000-8000-000000000904',
 'dbv-runtime-user@test.invalid',
 'DBV Runtime User',
 'operations_maintenance',
 '00000000-0000-4000-8000-000000000902',
 '00000000-0000-4000-8000-000000000903',
 false
)
on conflict (id) do update set
 email=excluded.email,
 full_name=excluded.full_name,
 role=excluded.role,
 tenant_id=excluded.tenant_id,
 project_id=excluded.project_id,
 must_change_password=excluded.must_change_password;

insert into public.wells(id,project_id,code,name_ar,status)
values ('00000000-0000-4000-8000-000000000905','00000000-0000-4000-8000-000000000903','DBV-WELL-01','DBV Runtime Well','operational');

insert into public.pumps(id,project_id,well_id,code,status)
values ('00000000-0000-4000-8000-000000000906','00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000905','DBV-PUMP-01','operational');

insert into public.water_production_meters(
 id,project_id,well_id,pump_id,meter_number,serial_number,status,initial_reading
) values (
 '00000000-0000-4000-8000-000000000907',
 '00000000-0000-4000-8000-000000000903',
 '00000000-0000-4000-8000-000000000905',
 '00000000-0000-4000-8000-000000000906',
 'DBV-METER-01','DBV-SERIAL-01','active',0
);

insert into public.service_interruptions(
 id,project_id,interruption_number,interruption_type,severity,status,
 description,started_at,reported_by,well_id,pump_id,production_meter_id,
 interruption_class,reported_at,started_at_source
) values (
 '00000000-0000-4000-8000-000000000908',
 '00000000-0000-4000-8000-000000000903',
 'DBV-INT-01','production_stop','medium','open',
 'Isolated DBV runtime lifecycle fixture',now(),
 '00000000-0000-4000-8000-000000000904',
 '00000000-0000-4000-8000-000000000905',
 '00000000-0000-4000-8000-000000000906',
 '00000000-0000-4000-8000-000000000907',
 'unplanned',now(),'reported'
);

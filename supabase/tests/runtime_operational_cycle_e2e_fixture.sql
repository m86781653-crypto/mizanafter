-- A.3 isolated operational-cycle fixture. Applied only to ephemeral local Supabase in CI.
-- Synthetic identities and records; no remote project, production data, or service-role authorization proof.
-- The fixture password is intentionally test-only and is never emitted to CI logs.

insert into public.tenants(id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000921','A3 Central Tenant','A3 Central Tenant','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000922','A3 Subtenant Alpha','A3 Subtenant Alpha','sub_tenant','active','00000000-0000-4000-8000-000000000921'),
 ('00000000-0000-4000-8000-000000000923','A3 Subtenant Beta','A3 Subtenant Beta','sub_tenant','active','00000000-0000-4000-8000-000000000921'),
 ('00000000-0000-4000-8000-000000000939','A3 Unrelated Tenant','A3 Unrelated Tenant','main_tenant','active',null);

insert into public.projects(id,name_ar,tenant_id,status)
values
 ('00000000-0000-4000-8000-000000000924','A3 Project Alpha','00000000-0000-4000-8000-000000000922','active'),
 ('00000000-0000-4000-8000-000000000925','A3 Project Beta','00000000-0000-4000-8000-000000000923','active'),
 ('00000000-0000-4000-8000-000000000938','A3 Out Of Scope','00000000-0000-4000-8000-000000000939','active');

-- GoTrue password grant uses the default instance UUID and bcrypt cost 10.
-- Only real Auth password-grant sessions from these users are used for authorization assertions.
DO $fixture$
DECLARE
  v_password CONSTANT text := 'A3IsolatedOnly#Run463165#2026';
  v_user record;
  v_password_hash text;
BEGIN
  FOR v_user IN
    SELECT * FROM (VALUES
      ('00000000-0000-4000-8000-000000000926'::uuid,'a3-alpha@test.invalid','operations_maintenance','00000000-0000-4000-8000-000000000922'::uuid,'00000000-0000-4000-8000-000000000924'::uuid,'A3 Alpha Operator'),
      ('00000000-0000-4000-8000-000000000927'::uuid,'a3-beta@test.invalid','operations_maintenance','00000000-0000-4000-8000-000000000923'::uuid,'00000000-0000-4000-8000-000000000925'::uuid,'A3 Beta Operator'),
      ('00000000-0000-4000-8000-000000000931'::uuid,'a3-beta-manager@test.invalid','project_manager','00000000-0000-4000-8000-000000000923'::uuid,'00000000-0000-4000-8000-000000000925'::uuid,'A3 Beta Manager'),
      ('00000000-0000-4000-8000-000000000928'::uuid,'a3-central@test.invalid','central_governance','00000000-0000-4000-8000-000000000921'::uuid,null::uuid,'A3 Central Governor')
    ) AS seed(id,email,role,tenant_id,project_id,full_name)
  LOOP
    v_password_hash := extensions.crypt(v_password, extensions.gen_salt('bf', 10));
    IF v_password_hash IS NULL OR v_password_hash <> extensions.crypt(v_password, v_password_hash) THEN
      RAISE EXCEPTION 'A3 fixture password hash self-verification failed';
    END IF;

    INSERT INTO auth.users(
      id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
      confirmation_token,recovery_token,email_change,email_change_token_new,
      email_change_token_current,phone_change,phone_change_token,reauthentication_token,
      raw_app_meta_data,raw_user_meta_data,created_at,updated_at
    ) VALUES (
      v_user.id,'00000000-0000-0000-0000-000000000000',
      'authenticated','authenticated',v_user.email,v_password_hash,now(),
      '','','','','','','','',
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('full_name',v_user.full_name,'must_change_password',false),
      now(),now()
    );

    INSERT INTO auth.identities(provider_id,user_id,identity_data,provider,created_at,updated_at)
    VALUES (
      v_user.id::text,v_user.id,
      jsonb_build_object('sub',v_user.id::text,'email',v_user.email,'email_verified',true),
      'email',now(),now()
    );
  END LOOP;
END
$fixture$;

INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password)
VALUES
 ('00000000-0000-4000-8000-000000000926','a3-alpha@test.invalid','A3 Alpha Operator','operations_maintenance','00000000-0000-4000-8000-000000000922','00000000-0000-4000-8000-000000000924',false),
 ('00000000-0000-4000-8000-000000000927','a3-beta@test.invalid','A3 Beta Operator','operations_maintenance','00000000-0000-4000-8000-000000000923','00000000-0000-4000-8000-000000000925',false),
 ('00000000-0000-4000-8000-000000000931','a3-beta-manager@test.invalid','A3 Beta Manager','project_manager','00000000-0000-4000-8000-000000000923','00000000-0000-4000-8000-000000000925',false),
 ('00000000-0000-4000-8000-000000000928','a3-central@test.invalid','A3 Central Governor','central_governance','00000000-0000-4000-8000-000000000921',null,false)
ON CONFLICT (id) DO UPDATE SET email=excluded.email, full_name=excluded.full_name, role=excluded.role, tenant_id=excluded.tenant_id, project_id=excluded.project_id, must_change_password=excluded.must_change_password;

INSERT INTO public.wells(id,project_id,code,name_ar,status,daily_output_m3)
VALUES
 ('00000000-0000-4000-8000-000000000932','00000000-0000-4000-8000-000000000924','A3-WELL-A','A3 Alpha Well','operational',500),
 ('00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000925','A3-WELL-B','A3 Beta Well','operational',500);

INSERT INTO public.pumps(id,project_id,well_id,code,status)
VALUES
 ('00000000-0000-4000-8000-000000000934','00000000-0000-4000-8000-000000000924','00000000-0000-4000-8000-000000000932','A3-PUMP-A','operational'),
 ('00000000-0000-4000-8000-000000000935','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000933','A3-PUMP-B','operational');

INSERT INTO public.water_production_meters(
 id,project_id,well_id,pump_id,meter_number,serial_number,status,initial_reading
)
VALUES
 ('00000000-0000-4000-8000-000000000936','00000000-0000-4000-8000-000000000924','00000000-0000-4000-8000-000000000932','00000000-0000-4000-8000-000000000934','A3-METER-A','MIZANPRODXX','active',0),
 ('00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935','A3-METER-B','MIZANPRODXX','active',0);

DO $fixture_assert$
DECLARE
  v_user_count integer;
  v_identity_count integer;
  v_profile_count integer;
BEGIN
  SELECT count(*)::integer INTO v_user_count
  FROM auth.users
  WHERE id IN (
    '00000000-0000-4000-8000-000000000926',
    '00000000-0000-4000-8000-000000000927',
    '00000000-0000-4000-8000-000000000928'
  ) AND email_confirmed_at IS NOT NULL;

  SELECT count(*)::integer INTO v_identity_count
  FROM auth.identities
  WHERE user_id IN (
    '00000000-0000-4000-8000-000000000926',
    '00000000-0000-4000-8000-000000000927',
    '00000000-0000-4000-8000-000000000928'
  ) AND provider='email';

  SELECT count(*)::integer INTO v_profile_count
  FROM public.profiles
  WHERE id IN (
    '00000000-0000-4000-8000-000000000926',
    '00000000-0000-4000-8000-000000000927',
    '00000000-0000-4000-8000-000000000928'
  );

  IF v_user_count <> 3 OR v_identity_count <> 3 OR v_profile_count <> 3 THEN
    RAISE EXCEPTION 'A3 isolated Auth/profile fixture cardinality mismatch';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id='00000000-0000-4000-8000-000000000924'
      AND tenant_id='00000000-0000-4000-8000-000000000922'
      AND status='active'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.projects
    WHERE id='00000000-0000-4000-8000-000000000925'
      AND tenant_id='00000000-0000-4000-8000-000000000923'
      AND status='active'
  ) THEN
    RAISE EXCEPTION 'A3 subtenant project fixture relationship is incomplete';
  END IF;
END
$fixture_assert$;

-- Recorded before the run so server-time-only captures are never backdated by a client.
INSERT INTO public.water_production_readings
 (id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by,status)
VALUES
 ('00000000-0000-4000-8000-000000000938','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935',1000,'2025-01-01T20:57:00Z','start','00000000-0000-4000-8000-000000000927','accepted'),
 ('00000000-0000-4000-8000-000000000939','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935',1007,'2025-01-01T20:59:59Z','stop','00000000-0000-4000-8000-000000000927','accepted'),
 ('00000000-0000-4000-8000-000000000940','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935',1007,'2025-01-01T20:59:59Z','start','00000000-0000-4000-8000-000000000927','accepted'),
 ('00000000-0000-4000-8000-000000000941','00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935',1018,'2025-01-01T21:00:00Z','stop','00000000-0000-4000-8000-000000000927','accepted');
INSERT INTO public.pump_operation_cycles
 (project_id,production_meter_id,well_id,pump_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by)
VALUES
 ('00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935','2025-01-01T20:57:00Z','2025-01-01T20:59:59Z','00000000-0000-4000-8000-000000000938','00000000-0000-4000-8000-000000000939',7,'completed','00000000-0000-4000-8000-000000000927','00000000-0000-4000-8000-000000000927'),
 ('00000000-0000-4000-8000-000000000925','00000000-0000-4000-8000-000000000937','00000000-0000-4000-8000-000000000933','00000000-0000-4000-8000-000000000935','2025-01-01T20:59:59Z','2025-01-01T21:00:00Z','00000000-0000-4000-8000-000000000940','00000000-0000-4000-8000-000000000941',11,'completed','00000000-0000-4000-8000-000000000927','00000000-0000-4000-8000-000000000927');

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
insert into auth.users(
 id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
 raw_app_meta_data,raw_user_meta_data,created_at,updated_at
) values (
'00000000-0000-4000-8000-000000000904',
 '00000000-0000-0000-0000-000000000000',
 'authenticated','authenticated','dbv-runtime-user@test.invalid',
 extensions.crypt('MizanRuntimeTest#2026',extensions.gen_salt('bf')),
 now(),
 '{"provider":"email","providers":["email"]}'::jsonb,
 '{"full_name":"DBV Runtime User","role":"operations_maintenance","must_change_password":false}'::jsonb,
 now(),now()
);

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

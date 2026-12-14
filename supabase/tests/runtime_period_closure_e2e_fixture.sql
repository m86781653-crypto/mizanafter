-- Synthetic, disposable local Supabase fixture.
BEGIN;
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('00000000-0000-4000-8000-000000007801','Closure parent','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000007802','Closure tenant','sub_tenant','active','00000000-0000-4000-8000-000000007801');
INSERT INTO public.projects(id,name_ar,tenant_id,status)
VALUES ('00000000-0000-4000-8000-000000007803','Closure Water Project','00000000-0000-4000-8000-000000007802','active');

DO $fixture$
DECLARE
  u record;
  project_id constant uuid := '00000000-0000-4000-8000-000000007803';
  tenant_id constant uuid := '00000000-0000-4000-8000-000000007802';
BEGIN
  FOR u IN SELECT * FROM (VALUES
    ('00000000-0000-4000-8000-000000007804'::uuid,'section6-manager@test.invalid','project_manager'),
    ('00000000-0000-4000-8000-000000007805'::uuid,'section6-reader@test.invalid','meter_reader'),
    ('00000000-0000-4000-8000-000000007806'::uuid,'section6-collector@test.invalid','collection_officer'),
    ('00000000-0000-4000-8000-000000007807'::uuid,'section6-operator@test.invalid','operations_maintenance')
  ) seed(id,email,role)
  LOOP
    INSERT INTO auth.users (id,instance_id,aud,role,email,encrypted_password,email_confirmed_at,
      confirmation_token,recovery_token,email_change,email_change_token_new,email_change_token_current,
      phone_change,phone_change_token,reauthentication_token,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
    VALUES (u.id,'00000000-0000-0000-0000-000000000000','authenticated','authenticated',u.email,
      extensions.crypt('Section6IsolatedOnly#2026',extensions.gen_salt('bf',10)),now(),
      '','','','','','','','','{"provider":"email","providers":["email"]}','{}',now(),now());
    INSERT INTO auth.identities(provider_id,user_id,identity_data,provider,created_at,updated_at)
    VALUES (u.id::text,u.id,jsonb_build_object('sub',u.id::text,'email',u.email,'email_verified',true),'email',now(),now());
    INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password)
    VALUES (u.id,u.email,u.role,u.role,tenant_id,project_id,false)
    ON CONFLICT (id) DO UPDATE SET role=excluded.role,tenant_id=excluded.tenant_id,
      project_id=excluded.project_id,must_change_password=false;
  END LOOP;
END;
$fixture$;

INSERT INTO public.wells(id,project_id,code,name_ar,daily_output_m3)
VALUES ('00000000-0000-4000-8000-000000007808','00000000-0000-4000-8000-000000007803','SEC6-WELL','Closure Well',500);
INSERT INTO public.pumps(id,project_id,well_id,code,flow_rate_m3_h)
VALUES ('00000000-0000-4000-8000-000000007809','00000000-0000-4000-8000-000000007803','00000000-0000-4000-8000-000000007808','SEC6-PUMP',10);
INSERT INTO public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
VALUES ('00000000-0000-4000-8000-000000007816','00000000-0000-4000-8000-000000007803',
 '00000000-0000-4000-8000-000000007808','00000000-0000-4000-8000-000000007809','SEC6-PROD','SEC6PROD');
INSERT INTO public.customers(id,project_id,name_ar,connection_date,household_members)
VALUES ('00000000-0000-4000-8000-000000007810','00000000-0000-4000-8000-000000007803','Closure customer','2024-01-01',1);
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date)
VALUES ('00000000-0000-4000-8000-000000007811','00000000-0000-4000-8000-000000007803','00000000-0000-4000-8000-000000007810','SEC6-METER','SEC6SERIAL','2024-01-01');
INSERT INTO public.tariffs(id,project_id,name_ar,customer_type,fixed_fee,base_liters_per_person_per_day,base_price_per_m3,
  reference_period_days,effective_from,is_active,version)
VALUES ('00000000-0000-4000-8000-000000007812','00000000-0000-4000-8000-000000007803','Closure tariff','residential',0,50,10,30,'2024-01-01',true,1);
INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3)
VALUES ('00000000-0000-4000-8000-000000007812',0,NULL,10);
COMMIT;

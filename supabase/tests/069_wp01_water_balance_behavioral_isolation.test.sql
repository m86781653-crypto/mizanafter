-- WP-01 behavioral acceptance: real rows in the balance view under two authenticated project identities.
-- All fixtures are synthetic and rolled back. Setup runs as the local test owner; reads run as authenticated.
begin;
select plan(9);

insert into public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000601','WP01 Tenant A','WP01 Tenant A','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000602','WP01 Tenant B','WP01 Tenant B','main_tenant','active',null);

insert into public.projects (id,name_ar,tenant_id,status)
values
 ('00000000-0000-4000-8000-000000000611','WP01 Project A','00000000-0000-4000-8000-000000000601','active'),
 ('00000000-0000-4000-8000-000000000612','WP01 Project B','00000000-0000-4000-8000-000000000602','active');

-- The auth trigger creates each profile. Authorization scope is then assigned through
-- the database-owned project_id/tenant_id columns; no client JWT claims grant access.
insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values
 ('00000000-0000-4000-8000-000000000621','authenticated','authenticated','wp01-project-a@test.invalid',now(),now(),now(),
  '{"full_name":"WP01 Project A User","role":"project_manager","must_change_password":false}'::jsonb),
 ('00000000-0000-4000-8000-000000000622','authenticated','authenticated','wp01-project-b@test.invalid',now(),now(),now(),
  '{"full_name":"WP01 Project B User","role":"project_manager","must_change_password":false}'::jsonb);

update public.profiles set project_id='00000000-0000-4000-8000-000000000611',tenant_id='00000000-0000-4000-8000-000000000601'
where id='00000000-0000-4000-8000-000000000621';
update public.profiles set project_id='00000000-0000-4000-8000-000000000612',tenant_id='00000000-0000-4000-8000-000000000602'
where id='00000000-0000-4000-8000-000000000622';

insert into public.wells (id,project_id,code,name_ar,status)
values
 ('00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000611','WP01-W-A','WP01 Well A','operational'),
 ('00000000-0000-4000-8000-000000000632','00000000-0000-4000-8000-000000000612','WP01-W-B','WP01 Well B','operational');

insert into public.pumps (id,project_id,well_id,code,status)
values
 ('00000000-0000-4000-8000-000000000641','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000631','WP01-P-A','operational'),
 ('00000000-0000-4000-8000-000000000642','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000632','WP01-P-B','operational');

insert into public.water_production_meters (id,project_id,well_id,pump_id,meter_number,serial_number)
values
 ('00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641','WP01-M-A','WP01-S-A'),
 ('00000000-0000-4000-8000-000000000652','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000632','00000000-0000-4000-8000-000000000642','WP01-M-B','WP01-S-B');

-- Project A: a measured zero on Dec 1 and production-only coverage on Dec 2.
-- Project B: an independent, fully covered day on Dec 1.
insert into public.water_production_readings
 (id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by)
values
 ('00000000-0000-4000-8000-000000000661','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641',100,'2026-12-01 09:00:00+03','start','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000662','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641',100,'2026-12-01 10:00:00+03','stop','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000663','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641',100,'2026-12-02 09:00:00+03','start','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000664','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641',107,'2026-12-02 10:00:00+03','stop','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000665','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000652','00000000-0000-4000-8000-000000000632','00000000-0000-4000-8000-000000000642',200,'2026-12-01 09:00:00+03','start','00000000-0000-4000-8000-000000000622'),
 ('00000000-0000-4000-8000-000000000666','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000652','00000000-0000-4000-8000-000000000632','00000000-0000-4000-8000-000000000642',210,'2026-12-01 10:00:00+03','stop','00000000-0000-4000-8000-000000000622');

insert into public.pump_operation_cycles
 (id,project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by)
values
 ('00000000-0000-4000-8000-000000000671','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641','00000000-0000-4000-8000-000000000651','2026-12-01 09:00:00+03','2026-12-01 10:00:00+03','00000000-0000-4000-8000-000000000661','00000000-0000-4000-8000-000000000662',0,'completed','00000000-0000-4000-8000-000000000621','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000672','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000641','00000000-0000-4000-8000-000000000651','2026-12-02 09:00:00+03','2026-12-02 10:00:00+03','00000000-0000-4000-8000-000000000663','00000000-0000-4000-8000-000000000664',7,'completed','00000000-0000-4000-8000-000000000621','00000000-0000-4000-8000-000000000621'),
 ('00000000-0000-4000-8000-000000000673','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000632','00000000-0000-4000-8000-000000000642','00000000-0000-4000-8000-000000000652','2026-12-01 09:00:00+03','2026-12-01 10:00:00+03','00000000-0000-4000-8000-000000000665','00000000-0000-4000-8000-000000000666',10,'completed','00000000-0000-4000-8000-000000000622','00000000-0000-4000-8000-000000000622');

insert into public.customers (id,project_id,customer_number,name_ar,customer_type,status,connection_date)
values
 ('00000000-0000-4000-8000-000000000681','00000000-0000-4000-8000-000000000611','WP01-C-A','WP01 Customer A','residential','active','2026-01-01'),
 ('00000000-0000-4000-8000-000000000682','00000000-0000-4000-8000-000000000612','WP01-C-B','WP01 Customer B','residential','active','2026-01-01');

insert into public.meters (id,project_id,customer_id,meter_number,serial_number,meter_type,status,installation_date,last_reading)
values
 ('00000000-0000-4000-8000-000000000691','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000681','WP01-SUB-A','WP01-SUB-S-A','mechanical','active','2026-01-01',0),
 ('00000000-0000-4000-8000-000000000692','00000000-0000-4000-8000-000000000612','00000000-0000-4000-8000-000000000682','WP01-SUB-B','WP01-SUB-S-B','mechanical','active','2026-01-01',0);

insert into public.meter_readings
 (id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,reading_method,status,quality_review_status)
values
 ('00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000691','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000681',0,0,0,'2026-12-01 10:30:00+03','manual','approved','accepted'),
 ('00000000-0000-4000-8000-000000000702','00000000-0000-4000-8000-000000000691','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000681',5,0,5,'2026-12-03 10:30:00+03','manual','approved','accepted'),
 ('00000000-0000-4000-8000-000000000703','00000000-0000-4000-8000-000000000692','00000000-0000-4000-8000-000000000682',8,0,8,'2026-12-01 10:30:00+03','manual','approved','accepted');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);

select is((select count(*)::integer from public.mizan_water_balance),3,
  'project A identity sees only its three actual daily balance rows');
select is((select count(*)::integer from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000612'),0,
  'project A identity cannot see project B balance rows');
select ok((select has_production and has_consumption and production_m3=0 and recorded_consumption_m3=0
  from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000611' and period_date='2026-12-01'),
  'actual zero-valued production and consumption are present, not missing');
select ok((select has_production and not has_consumption and production_m3=7
  from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000611' and period_date='2026-12-02'),
  'production-only day reports production present and consumption unavailable');
select ok((select not has_production and has_consumption and recorded_consumption_m3=5
  from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000611' and period_date='2026-12-03'),
  'consumption-only day reports consumption present and production unavailable');
select is((public.mizan_operational_report(
  '00000000-0000-4000-8000-000000000611','2026-12-01','2026-12-04'
)->'data_quality'->>'water_balance_is_comparable')::boolean,false,
  'different production and consumption date sets are non-comparable');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000622',true);
select is((select count(*)::integer from public.mizan_water_balance),1,
  'project B identity sees only its one actual daily balance row');
select is((select count(*)::integer from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000611'),0,
  'project B identity cannot see project A balance rows');
select ok((select has_production and has_consumption and production_m3=10 and recorded_consumption_m3=8
  from public.mizan_water_balance where project_id='00000000-0000-4000-8000-000000000612' and period_date='2026-12-01'),
  'project B identity reads its own covered day');

select * from finish();
rollback;

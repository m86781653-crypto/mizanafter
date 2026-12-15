BEGIN;
SELECT plan(13);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009201','Deep reporting central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000009202','Deep reporting child','sub_tenant','active','00000000-0000-4000-8000-000000009201'),
 ('00000000-0000-4000-8000-000000009206','Deep reporting outside','main_tenant','active',null);
insert into public.projects(id,name_ar,status,tenant_id) values
 ('00000000-0000-4000-8000-000000009203','Deep reporting child project','active','00000000-0000-4000-8000-000000009202'),
 ('00000000-0000-4000-8000-000000009207','Deep reporting outside project','active','00000000-0000-4000-8000-000000009206');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009204','authenticated','authenticated','deep92-central@test.invalid','{}'),
 ('00000000-0000-4000-8000-000000009205','authenticated','authenticated','deep92-operator@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000009204','deep92-central@test.invalid','Central','central_governance','00000000-0000-4000-8000-000000009201',null),
 ('00000000-0000-4000-8000-000000009205','deep92-operator@test.invalid','Operations','operations_maintenance','00000000-0000-4000-8000-000000009202','00000000-0000-4000-8000-000000009203');

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000009208','authenticated','authenticated','deep92-manager@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000009208','deep92-manager@test.invalid','Manager','project_manager','00000000-0000-4000-8000-000000009202','00000000-0000-4000-8000-000000009203');
INSERT INTO public.maintenance_work_orders(project_id,work_order_number,type,status,created_at,completed_date,cost,downtime_hours) VALUES
 ('00000000-0000-4000-8000-000000009203','DEEP92-1','corrective','completed','2025-01-01 01:00Z','2025-01-01 03:00Z',12,1),
 ('00000000-0000-4000-8000-000000009203','DEEP92-2','corrective','completed','2025-01-02 01:00Z','2025-01-02 05:00Z',0,2),
 ('00000000-0000-4000-8000-000000009203','DEEP92-3','corrective','completed','2025-01-03 01:00Z','2025-01-03 03:00Z',NULL,1);
INSERT INTO public.service_interruptions(project_id,interruption_number,interruption_class,status,started_at,restored_at) VALUES
 ('00000000-0000-4000-8000-000000009203','DEEP92-I1','unplanned','restored','2024-12-31 18:00Z','2025-01-02 00:00Z'),
 ('00000000-0000-4000-8000-000000009203','DEEP92-I2','unplanned','open','2025-01-02 19:00Z',NULL);
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009208',true);
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-02')->>'total_maintenance_cost')::numeric,12::numeric,'DEEP-T01 recorded nonzero cost');
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-02')->>'maintenance_cost')::numeric,12::numeric,'DEEP-T01 same canonical cost in operational report');
SELECT is(public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-04')->'total_maintenance_cost','null'::jsonb,'DEEP-T02 incomplete cost is unknown');
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-04')#>>'{data_quality,maintenance_cost_missing_orders}')::bigint,1::bigint,'DEEP-T02 missing cost count preserved');
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-02','2025-01-03')->>'total_maintenance_cost')::numeric,0::numeric,'DEEP-T03 recorded zero is zero');
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-03')->>'average_resolution_hours')::numeric,3::numeric,'DEEP-T04 resolution is independent of downtime');
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-02')->>'in_period_interruption_hours')::numeric,24::numeric,'DEEP-T05 clip both ends to Aden day');
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-01','2025-01-02')->>'total_downtime_hours')::numeric,30::numeric,'DEEP-T05 preserve full-event duration key');
SELECT is((public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-01-03','2025-01-04')->>'in_period_interruption_hours')::numeric,24::numeric,'DEEP-T06 open event clipped at period end');
SELECT is(public.mizan_maintenance_report('00000000-0000-4000-8000-000000009203','2025-02-01','2025-02-02')->'total_maintenance_cost','null'::jsonb,'no completed orders does not assert zero cost');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009204',true);
SELECT is((SELECT (r#>>'{operation,maintenance_cost}')::numeric FROM public.mizan_central_supervisory_report('2025-01-01','2025-01-02') r),12::numeric,'DEEP-T01 central reuses the canonical cost');
SELECT ok(NOT has_function_privilege('anon','private.mizan_reporting_maintenance_metrics(uuid,date,date)','EXECUTE'),'DEEP-T17 no anonymous helper execution');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009208',true);
SELECT throws_ok($q$SELECT private.mizan_reporting_maintenance_metrics('00000000-0000-4000-8000-000000009207','2025-01-01','2025-01-02')$q$,'P0001','REPORT_PROJECT_FORBIDDEN','DEEP-T17 foreign project denied');
SELECT * FROM finish();
ROLLBACK;

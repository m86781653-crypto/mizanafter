BEGIN;
SELECT plan(35);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009301','Deep reporting central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000009302','Deep reporting child','sub_tenant','active','00000000-0000-4000-8000-000000009301'),
 ('00000000-0000-4000-8000-000000009306','Deep reporting outside','main_tenant','active',null);
insert into public.projects(id,name_ar,status,tenant_id) values
 ('00000000-0000-4000-8000-000000009303','Deep reporting child project','active','00000000-0000-4000-8000-000000009302'),
 ('00000000-0000-4000-8000-000000009307','Deep reporting outside project','active','00000000-0000-4000-8000-000000009306');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009304','authenticated','authenticated','deep93-central@test.invalid','{}'),
 ('00000000-0000-4000-8000-000000009305','authenticated','authenticated','deep93-operator@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000009304','deep93-central@test.invalid','Central','central_governance','00000000-0000-4000-8000-000000009301',null),
 ('00000000-0000-4000-8000-000000009305','deep93-operator@test.invalid','Operations','operations_maintenance','00000000-0000-4000-8000-000000009302','00000000-0000-4000-8000-000000009303');

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000009308','authenticated','authenticated','deep93-manager@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000009308','deep93-manager@test.invalid','Manager','project_manager','00000000-0000-4000-8000-000000009302','00000000-0000-4000-8000-000000009303');
INSERT INTO public.maintenance_work_orders(project_id,work_order_number,type,status,created_at,completed_date,cost,downtime_hours) VALUES
 ('00000000-0000-4000-8000-000000009303','DEEP93-1','corrective','completed','2025-01-02 01:00Z','2025-01-02 20:59:59.999999Z',12,1),
 ('00000000-0000-4000-8000-000000009303','DEEP93-2','corrective','completed','2025-01-02 01:00Z','2025-01-02 21:00Z',5,1);
INSERT INTO private.mizan_project_period_closures(project_id,period_start,period_end,closed_at,closed_by,snapshot_version,opening_source,closing_result,carry_forward)
VALUES ('00000000-0000-4000-8000-000000009303','2025-01-01','2025-01-02','2025-01-02 10:00Z','00000000-0000-4000-8000-000000009308',1,'{"kind":"initial_project_period"}','{"production_m3":17}','{"work_orders":[],"interruptions":[],"pump_cycles":[],"receivables":[]}');
INSERT INTO public.customers(id,project_id,name_ar,connection_date) VALUES
 ('00000000-0000-4000-8000-000000009311','00000000-0000-4000-8000-000000009303','Coverage A','2025-04-01'),
 ('00000000-0000-4000-8000-000000009312','00000000-0000-4000-8000-000000009303','Coverage B','2025-04-01');
INSERT INTO public.meters(id,project_id,customer_id,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000009313','00000000-0000-4000-8000-000000009303','00000000-0000-4000-8000-000000009311','DEEP93-A','2025-04-01'),
 ('00000000-0000-4000-8000-000000009314','00000000-0000-4000-8000-000000009303','00000000-0000-4000-8000-000000009312','DEEP93-B','2025-04-01');
INSERT INTO public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) VALUES
 ('00000000-0000-4000-8000-000000009315','00000000-0000-4000-8000-000000009303','00000000-0000-4000-8000-000000009311','00000000-0000-4000-8000-000000009313','2025-04-02 08:00Z',0,0,'recorded'),
 ('00000000-0000-4000-8000-000000009316','00000000-0000-4000-8000-000000009303','00000000-0000-4000-8000-000000009311','00000000-0000-4000-8000-000000009313','2025-04-04 08:00Z',3,3,'recorded');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009308',true);
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-01','2025-01-02')->>'report_source','closed_legacy','DEEP-T13 v1 has explicit legacy provenance');
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-01','2025-01-02')#>'{report_snapshot,details}','null'::jsonb,'DEEP-T13 no fabricated v1 detail');
SELECT is((public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-01','2025-01-02')#>>'{report_snapshot,operation,production_m3}')::numeric,17::numeric,'DEEP-T13 preserved v1 metric');
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->>'report_source','live','DEEP-T12 exact period match required');
SELECT set_config('deep93.one',public.mizan_close_project_period('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')::text,true);
SELECT is((current_setting('deep93.one')::jsonb->>'snapshot_version')::int,2,'DEEP-T08 one-day closure v2');
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->>'closure_id',current_setting('deep93.one')::jsonb->>'id','DEEP-T08 exact closure identity');
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->'report_snapshot',current_setting('deep93.one')::jsonb#>'{closing_result,report_snapshot}','DEEP-T11 certified report equals saved snapshot');
SELECT is((current_setting('deep93.one')::jsonb#>>'{closing_result,report_snapshot,operation,maintenance_cost}')::numeric,12::numeric,'DEEP-T07 exclusive Aden boundary in frozen cost');
RESET ROLE;
UPDATE public.maintenance_work_orders SET cost=29 WHERE project_id='00000000-0000-4000-8000-000000009303' AND work_order_number='DEEP93-1';
SET LOCAL ROLE authenticated;
SELECT is((public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')#>>'{report_snapshot,operation,maintenance_cost}')::numeric,12::numeric,'DEEP-T11 immutable historical cost survives live edit');
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->>'maintenance_cost')::numeric,29::numeric,'DEEP-T11 existing live operational consumer stays live');
SELECT is(public.mizan_close_project_period('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03'),current_setting('deep93.one')::jsonb,'DEEP-T24 idempotent retry returns identical closure');
SELECT is((public.mizan_close_project_period('00000000-0000-4000-8000-000000009303','2025-01-03','2025-01-10')->>'snapshot_version')::int,2,'DEEP-T09 shorter-than-month closure');
SELECT is((public.mizan_close_project_period('00000000-0000-4000-8000-000000009303','2025-01-10','2025-03-01')->>'snapshot_version')::int,2,'DEEP-T10 longer-than-month closure');
SELECT is(jsonb_array_length(public.mizan_list_reporting_cycles('00000000-0000-4000-8000-000000009303')),4,'DEEP-T16 catalogue includes all variable-length closures');
SELECT is(public.mizan_list_reporting_cycles('00000000-0000-4000-8000-000000009303')->0->>'period_end_exclusive','2025-03-01','DEEP-T16 canonical cycle boundaries');
SELECT is(public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-04')->>'report_source','live','DEEP-T12 mismatch not labelled closed');
SELECT is(public.mizan_reporting_meter_coverage('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->'reading_coverage_percent','null'::jsonb,'DEEP-T15 no eligible meters in period is unavailable');
SELECT is((public.mizan_reporting_meter_coverage('00000000-0000-4000-8000-000000009303','2025-04-01','2025-04-08')->>'eligible_meter_count')::int,2,'DEEP-T14 active eligible roster');
SELECT is((public.mizan_reporting_meter_coverage('00000000-0000-4000-8000-000000009303','2025-04-01','2025-04-08')->>'covered_meter_count')::int,1,'DEEP-T14 repeat readings counted once');
SELECT is((public.mizan_reporting_meter_coverage('00000000-0000-4000-8000-000000009303','2025-04-01','2025-04-08')->>'reading_coverage_percent')::numeric,50::numeric,'DEEP-T14 coverage uses distinct meter denominator');
SELECT is((public.mizan_close_project_period('00000000-0000-4000-8000-000000009303','2025-03-01','2025-04-08')#>>'{closing_result,report_snapshot,coverage_cohort,reading_coverage_percent}')::numeric,50::numeric,'DEEP-T14 cohort is saved in v2');
SELECT is(jsonb_array_length(public.mizan_get_certified_report('00000000-0000-4000-8000-000000009303','2025-03-01','2025-04-08')#>'{report_snapshot,coverage_cohort,eligible_meter_ids}'),2,'DEEP-T14 exact denominator identities retained');
SELECT is(jsonb_array_length(public.mizan_get_certified_report('00000000-0000-4000-8000-000000009303','2025-03-01','2025-04-08')#>'{report_snapshot,coverage_cohort,covered_meter_ids}'),1,'DEEP-T14 exact numerator identities retained');
SELECT throws_ok($q$SELECT public.mizan_get_certified_report('00000000-0000-4000-8000-000000009307','2025-01-01','2025-01-02')$q$,'42501','REPORT_ACCESS_FORBIDDEN','DEEP-T17 cross-project denial');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009304',true);
SELECT ok(NOT ((public.mizan_get_certified_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->'report_snapshot') ?| ARRAY['details','coverage_cohort','maintenance']),'DEEP-T17 central projection excludes detailed/cohort records');
SELECT is((SELECT (v#>>'{operation,maintenance_cost}')::numeric FROM public.mizan_central_supervisory_report('2025-01-02','2025-01-03','00000000-0000-4000-8000-000000009303') v),12::numeric,'DEEP-T11 central uses frozen cost');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009305',true);
SELECT throws_ok($q$SELECT public.mizan_governed_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')$q$,'42501','REPORT_ACCESS_FORBIDDEN','DEEP-T18 technical role denied detailed report');
SELECT throws_ok($q$SELECT public.mizan_get_certified_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')$q$,'42501','REPORT_ACCESS_FORBIDDEN','DEEP-T18 technical role denied frozen financial report');
SELECT is(public.mizan_maintenance_report('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03')->'total_maintenance_cost','null'::jsonb,'DEEP-T18 maintenance RPC does not add financial totals for technical role');
SELECT ok(NOT (public.mizan_operations_dashboard('00000000-0000-4000-8000-000000009303','2025-01-02','2025-01-03') ?| ARRAY['invoiced_amount','approved_collected_amount','current_outstanding_amount','report_snapshot']),'DEEP-T18 technical dashboard excludes financial fields');
RESET ROLE;
SELECT ok(NOT has_table_privilege('authenticated','private.mizan_project_period_closures','SELECT'),'DEEP-T17 private table stays hidden');
SELECT ok(NOT has_function_privilege('anon','public.mizan_governed_report(uuid,date,date)','EXECUTE'),'DEEP-T17 no anonymous report access');
SELECT throws_ok($q$UPDATE private.mizan_project_period_closures SET snapshot_version=1 WHERE project_id='00000000-0000-4000-8000-000000009303' AND snapshot_version=2$q$,'55000','PERIOD_CLOSURE_IMMUTABLE','DEEP-T25 v2 cannot be rewritten as v1');
SELECT is((SELECT count(*) FROM private.mizan_project_period_closures WHERE project_id='00000000-0000-4000-8000-000000009303' AND snapshot_version=1),1::bigint,'DEEP-T25 legacy record preserved');
SELECT ok(position('pg_advisory_xact_lock' in pg_get_functiondef('public.mizan_close_project_period(uuid,date,date)'::regprocedure))>0,'DEEP-T24 existing project serialization retained (static contract)');
SELECT * FROM finish();
ROLLBACK;

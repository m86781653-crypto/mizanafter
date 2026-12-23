-- Run on a disposable Supabase database that already has the prerequisite schema.
-- This fixture does not replay migrations or access real Storage objects.
begin;
select plan(14);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('b0700000-0000-4000-8000-000000000001','CM root','main_tenant','active',null),
 ('b0700000-0000-4000-8000-000000000002','CM site','sub_tenant','active','b0700000-0000-4000-8000-000000000001'),
 ('b0700000-0000-4000-8000-000000000003','CM external','sub_tenant','active','b0700000-0000-4000-8000-000000000001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('b0700000-0000-4000-8000-000000000010','CM production','b0700000-0000-4000-8000-000000000002','active'),
 ('b0700000-0000-4000-8000-000000000011','CM other project','b0700000-0000-4000-8000-000000000003','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('b0700000-0000-4000-8000-000000000020','authenticated','authenticated','cm-prod-local@example.test','{}'),
 ('b0700000-0000-4000-8000-000000000021','authenticated','authenticated','cm-prod-other@example.test','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('b0700000-0000-4000-8000-000000000020','cm-prod-local@example.test','CM operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000002','b0700000-0000-4000-8000-000000000010'),
 ('b0700000-0000-4000-8000-000000000021','cm-prod-other@example.test','CM other operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000003','b0700000-0000-4000-8000-000000000011');
insert into public.wells(id,project_id,code,name_ar,status) values
 ('b0700000-0000-4000-8000-000000000030','b0700000-0000-4000-8000-000000000010','CM-W','CM well','operational');
insert into public.pumps(id,project_id,well_id,code,status) values
 ('b0700000-0000-4000-8000-000000000031','b0700000-0000-4000-8000-000000000010',
  'b0700000-0000-4000-8000-000000000030','CM-P','operational');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('b0700000-0000-4000-8000-000000000032','b0700000-0000-4000-8000-000000000010',
  'b0700000-0000-4000-8000-000000000030','b0700000-0000-4000-8000-000000000031','CM-M','CMSERIAL');

insert into storage.objects(bucket_id,name,owner_id,metadata)
select 'meter-readings', 'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/' || id || '.jpg',
 'b0700000-0000-4000-8000-000000000020', '{"size":3,"mimetype":"image/jpeg"}'::jsonb
from (values ('b0700000-0000-4000-8000-000000000040'), ('b0700000-0000-4000-8000-000000000041')) v(id);

create temporary table cm_results (kind text primary key, payload jsonb);
grant select, insert on cm_results to authenticated;

create function pg_temp.submit_test_capture(
  capture_id uuid, phase text, reading numeric, hash text default repeat('a',64), cycle uuid default null
) returns jsonb language sql as $fn$
  select public.mizan_submit_production_capture_v2(
    capture_id,'b0700000-0000-4000-8000-000000000010','b0700000-0000-4000-8000-000000000032',
    'b0700000-0000-4000-8000-000000000031',cycle,phase,reading,'2025-01-01 06:00Z',
    'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/' || capture_id || '.jpg',
    hash,'CMSERIAL',95,'test'
  );
$fn$;

select ok(not has_function_privilege('anon',
 'public.mizan_submit_production_capture_v2(uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),
 'anonymous callers have no execute grant');
select ok(not has_table_privilege('authenticated','private.production_capture_idempotency','SELECT,INSERT,UPDATE,DELETE'),
 'the authenticated role cannot access the registry');
set local role authenticated;
select set_config('request.jwt.claim.sub','',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100)$$,
 '42501','AUTH_REQUIRED','execute grant still requires an authenticated user');
select set_config('request.jwt.claim.sub','b0700000-0000-4000-8000-000000000021',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100)$$,
 '42501','PROJECT_ACCESS_DENIED','another tenant cannot submit the same scope');
select set_config('request.jwt.claim.sub','b0700000-0000-4000-8000-000000000020',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000042','start',100)$$,
 '22023','PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND','storage object is required before commit');
insert into cm_results values ('start', pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100));
select ok((select payload->>'reading_id' is not null and payload->>'cycle_id' is not null from cm_results where kind='start'),
 'start returns both IDs with optional GPS omitted');
select is(pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100),
 (select payload from cm_results where kind='start'),'exact start replay returns the original result');
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',101)$$,
 '22023','PRODUCTION_CAPTURE_IDEMPOTENCY_MISMATCH','a reused capture ID with a different value is rejected');
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100,repeat('b',64))$$,
 '22023','PRODUCTION_CAPTURE_IDEMPOTENCY_MISMATCH','a reused capture ID with a different evidence hash is rejected');
insert into cm_results
select 'stop', pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000041','stop',125,repeat('a',64),(payload->>'cycle_id')::uuid)
from cm_results where kind='start';
select is((select (payload->>'production_m3')::numeric from cm_results where kind='stop'),25::numeric,'stop preserves cycle production calculation');
select is(pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000041','stop',125,repeat('a',64),
 (select (payload->>'cycle_id')::uuid from cm_results where kind='start')),
 (select payload from cm_results where kind='stop'),'stop replay works after the cycle has closed');
reset role;
select is((select count(*) from public.water_production_readings r join cm_results x on r.id=(x.payload->>'reading_id')::uuid
  where r.captured_at=now() and r.device_captured_at='2025-01-01 06:00Z'
    and r.gps_lat is null and r.gps_lng is null and r.gps_accuracy is null),
 2::bigint,'Option A preserves server time, device time and absent GPS on both readings');
select is((select count(*) from private.production_capture_idempotency where owner_user_id='b0700000-0000-4000-8000-000000000020'),
 2::bigint,'exact replays and rejected requests do not add registry rows');

-- Exercise the existing interruption caller through its own scoped upload intent.
insert into public.service_interruptions(id,project_id,interruption_number,interruption_type,severity,status,
 started_at,reported_at,reported_by,well_id,pump_id,production_meter_id,interruption_class,started_at_source)
values ('b0700000-0000-4000-8000-000000000050','b0700000-0000-4000-8000-000000000010','CM-INT','production_stop','medium','open',
 '2025-01-01 00:00Z','2025-01-01 00:00Z','b0700000-0000-4000-8000-000000000020','b0700000-0000-4000-8000-000000000030',
 'b0700000-0000-4000-8000-000000000031','b0700000-0000-4000-8000-000000000032','unplanned','reported');
set local role authenticated;
select set_config('cm_prod.intent',public.mizan_create_interruption_evidence_upload_intent(
 'b0700000-0000-4000-8000-000000000050','stop','b0700000-0000-4000-8000-000000000051',
 3,'image/jpeg',125,'CMSERIAL',95,'test')::text,true);
select public.mizan_mark_interruption_evidence_upload_started((current_setting('cm_prod.intent')::jsonb->>'id')::uuid);
reset role;
insert into storage.objects(bucket_id,name,owner_id,metadata)
values ('meter-readings',current_setting('cm_prod.intent')::jsonb->>'object_path',
 'b0700000-0000-4000-8000-000000000020','{"size":3,"mimetype":"image/jpeg"}');
set local role authenticated;
select ok(public.mizan_capture_interruption_meter_reading(
 'b0700000-0000-4000-8000-000000000050',125,'2025-01-01 06:00Z',current_setting('cm_prod.intent')::jsonb->>'object_path',
 null,null,null,null,'stop','CMSERIAL',95,'test')->'reading'->>'capture_phase' = 'check',
 'the existing interruption RPC still creates a check reading');
reset role;
select * from finish();
rollback;

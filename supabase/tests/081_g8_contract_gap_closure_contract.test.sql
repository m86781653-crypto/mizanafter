-- CHANGED IN G7: M3 closes OM access to operational_report.
-- Previous: expected success. Now: expected REPORT_ACCESS_FORBIDDEN.
begin;
select plan(11);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008101','G8 closure central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008102','G8 closure child','sub_tenant','active','00000000-0000-4000-8000-000000008101');

insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008103','G8 closure project','00000000-0000-4000-8000-000000008102','active');

select throws_ok(
 $$insert into public.projects(name_ar,tenant_id,status)
   values ('Second project','00000000-0000-4000-8000-000000008102','archived')$$,
 '23505','duplicate key value violates unique constraint "projects_one_per_tenant"',
 'a second project is rejected even when archived');

insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008104','authenticated','authenticated','g8-081-operator@test.invalid','{}'),
 ('00000000-0000-4000-8000-000000008110','authenticated','authenticated','g8-081-manager@test.invalid','{}');

insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000008104','g8-081-operator@test.invalid','G8 closure operator','operations_maintenance',
  '00000000-0000-4000-8000-000000008102','00000000-0000-4000-8000-000000008103'),
 ('00000000-0000-4000-8000-000000008110','g8-081-manager@test.invalid','G8 closure manager','project_manager',
  '00000000-0000-4000-8000-000000008102','00000000-0000-4000-8000-000000008103');

insert into public.wells(id,project_id,code,name_ar,status) values
 ('00000000-0000-4000-8000-000000008105','00000000-0000-4000-8000-000000008103','G8-081-W','G8 closure well','operational');
insert into public.pumps(id,project_id,well_id,code,status) values
 ('00000000-0000-4000-8000-000000008106','00000000-0000-4000-8000-000000008103','00000000-0000-4000-8000-000000008105','G8-081-P','operational');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('00000000-0000-4000-8000-000000008107','00000000-0000-4000-8000-000000008103','00000000-0000-4000-8000-000000008105','00000000-0000-4000-8000-000000008106','G8-081-M','G8SERIAL');

insert into public.service_interruptions(id,project_id,interruption_number,interruption_type,severity,status,
  started_at,reported_at,reported_by,well_id,pump_id,production_meter_id,interruption_class,started_at_source,coverage_equivalent_person_days)
values ('00000000-0000-4000-8000-000000008108','00000000-0000-4000-8000-000000008103','G8-081-INT','production_stop','medium','open',
  '2025-01-01 00:00Z','2025-01-01 00:00Z','00000000-0000-4000-8000-000000008104','00000000-0000-4000-8000-000000008105',
  '00000000-0000-4000-8000-000000008106','00000000-0000-4000-8000-000000008107','unplanned','reported',42);

insert into storage.objects(bucket_id,name)
values ('meter-readings','00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/measure.jpg');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008104',true);
select throws_ok($q$
  select public.mizan_capture_water_production_reading(
    '00000000-0000-4000-8000-000000008107',100,null,'start',
    '00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/missing.jpg',
    null,null,null,null,'G8SERIAL',95,'test')
$q$,'22023','PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND','correctly scoped but missing production photo is rejected');
select lives_ok($q$
  select public.mizan_capture_water_production_reading(
    '00000000-0000-4000-8000-000000008107',100,null,'start',
    '00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/measure.jpg',
    null,null,null,null,'G8SERIAL',95,'test')
$q$,'existing production photo is accepted');

select throws_ok($q$
  select public.mizan_capture_interruption_meter_reading(
    '00000000-0000-4000-8000-000000008108',101,null,
    '00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/interruption/00000000-0000-4000-8000-000000008108/legacy.jpg')
$q$,'22023','EVIDENCE_INTENT_REQUIRED','legacy interruption path is rejected');

select set_config('g8_081.intent',public.mizan_create_interruption_evidence_upload_intent(
  '00000000-0000-4000-8000-000000008108','stop','00000000-0000-4000-8000-000000008109',
  3,'image/jpeg',101,'G8SERIAL',95,'test')::text,true);
select public.mizan_mark_interruption_evidence_upload_started((current_setting('g8_081.intent')::jsonb->>'id')::uuid);
select throws_ok($q$
  select public.mizan_capture_interruption_meter_reading(
    '00000000-0000-4000-8000-000000008108',101,null,current_setting('g8_081.intent')::jsonb->>'object_path',
    null,null,null,null,'stop','G8SERIAL',95,'test')
$q$,'P0001','EVIDENCE_OBJECT_NOT_FOUND','uploading intent without its object cannot be committed');
reset role;

insert into storage.objects(bucket_id,name,owner_id,metadata)
values ('meter-readings',current_setting('g8_081.intent')::jsonb->>'object_path',
 '00000000-0000-4000-8000-000000008104','{"size":3,"mimetype":"image/jpeg"}');
set local role authenticated;
select is(public.mizan_finalize_interruption_evidence_upload_intent(
 (current_setting('g8_081.intent')::jsonb->>'id')::uuid)->>'status','committed',
 'authenticated operator can finalize the intended object');
select throws_ok($q$
  select public.mizan_operational_report('00000000-0000-4000-8000-000000008103','2025-01-01','2025-01-02')
$q$,'42501','REPORT_ACCESS_FORBIDDEN','operations maintenance cannot access the full operational report');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008110',true);
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008103','2025-01-01','2025-01-02')
 ->>'coverage_equivalent_person_days')::numeric,42::numeric,'report exposes theoretical coverage for interruptions starting in range');
select is(public.mizan_operational_report('00000000-0000-4000-8000-000000008103','2025-01-02','2025-01-03')
 ->>'coverage_equivalent_person_days',null,'absent coverage stays null rather than zero');
reset role;

select is((select count(*) from public.tenants where tenant_type='main_tenant' and name_ar='هيئة مياه الريف'),
 0::bigint,'the legacy central-tenant name is absent after the migration');
-- The rehearsal compares all definitions before and after the migration.
-- Local Supabase has fewer reference policies than the approved production catalog.
select ok((select count(*) from pg_policies where schemaname='public') in (94,98),
 'only the established local or production public policy count is present');

select * from finish();
rollback;

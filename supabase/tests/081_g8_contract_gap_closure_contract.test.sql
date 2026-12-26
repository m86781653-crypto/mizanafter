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

insert into storage.objects(bucket_id,name,owner_id,metadata)
values ('meter-readings','00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/00000000-0000-4000-8000-000000008111.jpg','00000000-0000-4000-8000-000000008104','{"size":3,"mimetype":"image/jpeg"}');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008104',true);
RESET ROLE;
SELECT case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as fixture_key \gset
WITH e AS (SELECT jsonb_build_object('version',2,'kind','production','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008104',
 'object_id','00000000-0000-4000-8000-000000008113','serial','G8SERIAL','observed_reading','100','evidence_sha256',repeat('a',64),
 'capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000008112','project_id','00000000-0000-4000-8000-000000008103','meter_id','00000000-0000-4000-8000-000000008107',
 'pump_id','00000000-0000-4000-8000-000000008106','cycle_id',null::uuid,'phase','start','reading_value',100,
 'captured_at','2025-01-01 00:00Z','extension','jpg','detected_serial','G8SERIAL','ai_confidence',95,'ai_model','fixture'))::text AS body)
SELECT set_config('g8_081.missing.body',body,true) is not null,
 set_config('g8_081.missing.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
FROM e CROSS JOIN vault.decrypted_secrets v WHERE v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;
select throws_ok($q$select public.mizan_submit_verified_production_capture(current_setting('g8_081.missing.body'),current_setting('g8_081.missing.mac'))$q$,'42501','PRODUCTION_EVIDENCE_OBJECT_CHANGED','correctly scoped but missing production photo is rejected');
RESET ROLE;
SELECT case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as fixture_key \gset
WITH e AS (SELECT jsonb_build_object('version',2,'kind','production','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008104',
 'object_id',(select id from storage.objects where bucket_id='meter-readings' and name='00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/00000000-0000-4000-8000-000000008111.jpg'),'serial','G8SERIAL','observed_reading','100','evidence_sha256',repeat('a',64),
 'capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000008111','project_id','00000000-0000-4000-8000-000000008103','meter_id','00000000-0000-4000-8000-000000008107',
 'pump_id','00000000-0000-4000-8000-000000008106','cycle_id',null::uuid,'phase','start','reading_value',100,
 'captured_at','2025-01-01 00:00Z','extension','jpg','detected_serial','G8SERIAL','ai_confidence',95,'ai_model','fixture'))::text AS body)
SELECT set_config('g8_081.good.body',body,true) is not null,
 set_config('g8_081.good.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
FROM e CROSS JOIN vault.decrypted_secrets v WHERE v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;
select lives_ok($q$select public.mizan_submit_verified_production_capture(current_setting('g8_081.good.body'),current_setting('g8_081.good.mac'))$q$,'existing production photo is accepted');
select throws_ok($q$
  select public.mizan_capture_interruption_meter_reading(
    '00000000-0000-4000-8000-000000008108',101,null,
    '00000000-0000-4000-8000-000000008103/production/00000000-0000-4000-8000-000000008107/interruption/00000000-0000-4000-8000-000000008108/legacy.jpg')
$q$,'42501',null,'legacy interruption path is rejected');

select set_config('g8_081.intent',public.mizan_create_interruption_evidence_upload_intent(
  '00000000-0000-4000-8000-000000008108','stop','00000000-0000-4000-8000-000000008109',
  3,'image/jpeg',101,'G8SERIAL',95,'test')::text,true);
select public.mizan_mark_interruption_evidence_upload_started((current_setting('g8_081.intent')::jsonb->>'id')::uuid);
reset role;
with e as (select jsonb_build_object('version',2,'kind','interruption','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008104',
 'object_id','00000000-0000-4000-8000-000000008114','serial','G8SERIAL','observed_reading','101','evidence_sha256',repeat('b',64),
 'capture',jsonb_build_object('intent_id',current_setting('g8_081.intent')::jsonb->>'id'))::text as body)
select set_config('g8_081.intmissing.body',body,true) is not null,
 set_config('g8_081.intmissing.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from e cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';
set local role authenticated;
select throws_ok($q$select public.mizan_finalize_verified_interruption_evidence(current_setting('g8_081.intmissing.body'),current_setting('g8_081.intmissing.mac'))$q$,
 '42501','INTERRUPTION_EVIDENCE_OBJECT_CHANGED','uploading intent without its object cannot be committed');
reset role;

insert into storage.objects(bucket_id,name,owner_id,metadata)
values ('meter-readings',current_setting('g8_081.intent')::jsonb->>'object_path',
 '00000000-0000-4000-8000-000000008104','{"size":3,"mimetype":"image/jpeg"}');
reset role;
with e as (select jsonb_build_object('version',2,'kind','interruption','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008104',
 'object_id',(select id from storage.objects where bucket_id='meter-readings' and name=current_setting('g8_081.intent')::jsonb->>'object_path'),'serial','G8SERIAL','observed_reading','101','evidence_sha256',repeat('b',64),
 'capture',jsonb_build_object('intent_id',current_setting('g8_081.intent')::jsonb->>'id'))::text as body)
select set_config('g8_081.intgood.body',body,true) is not null,
 set_config('g8_081.intgood.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from e cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';
set local role authenticated;
select is(public.mizan_finalize_verified_interruption_evidence(
 current_setting('g8_081.intgood.body'),current_setting('g8_081.intgood.mac'))->>'status','committed',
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

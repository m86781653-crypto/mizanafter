-- Disposable local rollback-only production identity contract.
begin;
select plan(15);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('b0700000-0000-4000-8000-000000000001','CM root','main_tenant','active',null),
 ('b0700000-0000-4000-8000-000000000002','CM site','sub_tenant','active','b0700000-0000-4000-8000-000000000001'),
 ('b0700000-0000-4000-8000-000000000003','CM external','sub_tenant','active','b0700000-0000-4000-8000-000000000001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('b0700000-0000-4000-8000-000000000010','CM production','b0700000-0000-4000-8000-000000000002','active'),
 ('b0700000-0000-4000-8000-000000000011','CM other project','b0700000-0000-4000-8000-000000000003','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('b0700000-0000-4000-8000-000000000020','authenticated','authenticated','cm-prod-local@example.test','{}'),
 ('b0700000-0000-4000-8000-000000000021','authenticated','authenticated','cm-prod-other@example.test','{}'),
 ('b0700000-0000-4000-8000-000000000022','authenticated','authenticated','cm-prod-admin@example.test','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('b0700000-0000-4000-8000-000000000020','cm-prod-local@example.test','CM operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000002','b0700000-0000-4000-8000-000000000010'),
 ('b0700000-0000-4000-8000-000000000021','cm-prod-other@example.test','CM other operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000003','b0700000-0000-4000-8000-000000000011'),
 ('b0700000-0000-4000-8000-000000000022','cm-prod-admin@example.test','CM administrator','platform_admin',
  'b0700000-0000-4000-8000-000000000001',null);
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
from (values ('b0700000-0000-4000-8000-000000000040'), ('b0700000-0000-4000-8000-000000000041'),
 ('b0700000-0000-4000-8000-000000000043'), ('b0700000-0000-4000-8000-000000000044')) v(id);
insert into storage.objects(bucket_id,name,owner_id,metadata) values
 ('meter-readings','b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/b0700000-0000-4000-8000-000000000045.jpg',
 'b0700000-0000-4000-8000-000000000022','{"size":3,"mimetype":"image/jpeg"}'::jsonb);
select ok(not has_function_privilege('authenticated',
 'public.mizan_submit_production_capture_v2(uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),
 'Production client cannot invoke the unsigned start and stop entry point');
select ok(not has_function_privilege('authenticated',
 'public.mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text)','EXECUTE'),
 'Production client cannot invoke the legacy capture RPC directly');

select ok(not has_function_privilege('authenticated',
 'public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE'),
 'Old staged finalizer cannot bypass the independent observation');
select ok(not has_function_privilege('authenticated',
 'public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text)','EXECUTE'),
 'Raw interruption capture cannot bypass the independent observation');

select case when exists (select from vault.decrypted_secrets where name = 'mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null
 end as fixture_key \gset
with cases(name, suffix, phase, serial, reading, cycle) as (values
 ('wrong','040','start','OTHER',100,null::uuid),
 ('empty','040','start',null,100,null::uuid),
 ('numeric_mismatch','040','start','CMSERIAL',100,null::uuid),
 ('numeric_missing','040','start','CMSERIAL',100,null::uuid),
 ('good','040','start','CMSERIAL',100,null::uuid),
 ('admin_start','045','start','CMSERIAL',100,null::uuid),
 ('admin_stop','045','stop','CMSERIAL',110,'b0700000-0000-4000-8000-000000000046'::uuid)
), envelopes as (
 select cases.name, jsonb_build_object(
   'version',2,'kind','production','key_id','fixture','issued_at',floor(extract(epoch from clock_timestamp())),
   'actor_id',o.owner_id,'object_id',o.id,'serial',serial,'observed_reading',case when cases.name='numeric_mismatch' then '99' when cases.name='numeric_missing' then null else reading::text end,'evidence_sha256',repeat('a',64),
   'capture',jsonb_build_object('capture_id','b0700000-0000-4000-8000-000000000'||suffix,
    'project_id','b0700000-0000-4000-8000-000000000010','meter_id','b0700000-0000-4000-8000-000000000032',
    'pump_id','b0700000-0000-4000-8000-000000000031','cycle_id',cycle,'phase',phase,'reading_value',reading,
    'captured_at','2025-01-01T06:00:00Z','extension','jpg','detected_serial','CMSERIAL','ai_confidence',95,'ai_model','fixture')
 )::text envelope
 from cases join storage.objects o on o.name =
  'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/b0700000-0000-4000-8000-000000000'||suffix||'.jpg'
 where o.bucket_id='meter-readings'
)
select set_config('mizan_test.prod_body_'||envelopes.name,envelope,true) is not null,
  set_config('mizan_test.prod_mac_'||envelopes.name,encode(extensions.hmac(
  convert_to('mizan-meter-identity-v2|'||envelope,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelopes cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';

set local role authenticated;
set local request.jwt.claim.sub = 'b0700000-0000-4000-8000-000000000022';
select throws_ok($$select public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_admin_start'),current_setting('mizan_test.prod_mac_admin_start'))$$,
 '42501','PRODUCTION_CAPTURE_FORBIDDEN','Platform Admin cannot submit verified start evidence');
select throws_ok($$select public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_admin_stop'),current_setting('mizan_test.prod_mac_admin_stop'))$$,
 '42501','PRODUCTION_CAPTURE_FORBIDDEN','Platform Admin cannot submit verified stop evidence');
set local request.jwt.claim.sub = 'b0700000-0000-4000-8000-000000000021';
select throws_ok($$select public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_good'),current_setting('mizan_test.prod_mac_good'))$$,
 '42501','SUBSCRIBER_IDENTITY_ATTESTATION_INVALID','Foreign actor cannot replay production evidence');
set local request.jwt.claim.sub = 'b0700000-0000-4000-8000-000000000020';
select is(public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_wrong'),current_setting('mizan_test.prod_mac_wrong'))->>'status',
 'conflict_requires_review','Matching client claim cannot override independently read wrong identity');
select is(public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_empty'),current_setting('mizan_test.prod_mac_empty'))->>'status',
 'conflict_requires_review','Unreadable production image cannot start a pump cycle');
select is(public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_numeric_mismatch'),current_setting('mizan_test.prod_mac_numeric_mismatch'))->>'status',
 'conflict_requires_review','Matching serial cannot attest a different production reading');
select is(public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_numeric_missing'),current_setting('mizan_test.prod_mac_numeric_missing'))->>'status',
 'conflict_requires_review','Missing independent numeric observation cannot start a cycle');
reset role;
select is((select count(*) from public.pump_operation_cycles where production_meter_id='b0700000-0000-4000-8000-000000000032'),
 0::bigint,'Rejected identity produces no production cycle');

set local role authenticated;
select set_config('mizan_test.prod_result',public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_good'),current_setting('mizan_test.prod_mac_good'))::text,true) is not null as fixture_start \gset
select ok(current_setting('mizan_test.prod_result')::jsonb->>'cycle_id' is not null, 'Matching serial starts the governed cycle');
select is(public.mizan_submit_verified_production_capture(
 current_setting('mizan_test.prod_body_good'),current_setting('mizan_test.prod_mac_good')),
 current_setting('mizan_test.prod_result')::jsonb,'Exact replay returns the original bound receipt');
reset role;
select is((select device_captured_at from public.water_production_readings where id=(current_setting('mizan_test.prod_result')::jsonb->>'reading_id')::uuid),
 '2025-01-01T06:00:00Z'::timestamptz,'Device timestamp remains distinct from authoritative server capture');
select * from finish();
rollback;

-- Rollback-only fixture for the isolated Supabase acceptance runner.
begin;
select plan(20);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009001','Central 090','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000009002','Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000009001'),
 ('00000000-0000-4000-8000-000000009003','Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000009001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000009004','Project A','00000000-0000-4000-8000-000000009002','active'), ('00000000-0000-4000-8000-000000009005','Project B','00000000-0000-4000-8000-000000009003','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data)
select id,'authenticated','authenticated',id::text||'@example.invalid','{}'
from unnest(array['00000000-0000-4000-8000-000000009006','00000000-0000-4000-8000-000000009007','00000000-0000-4000-8000-000000009008','00000000-0000-4000-8000-000000009009','00000000-0000-4000-8000-000000009030','00000000-0000-4000-8000-000000009031']::uuid[]) as u(id);
insert into public.profiles(id,email,full_name,role,tenant_id,project_id)
select id,id::text||'@example.invalid',name,role_name,tenant_id,project_id
from (values
 ('00000000-0000-4000-8000-000000009006'::uuid,'Reader','meter_reader','00000000-0000-4000-8000-000000009002'::uuid,'00000000-0000-4000-8000-000000009004'::uuid),
 ('00000000-0000-4000-8000-000000009007','Manager A','project_manager','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004'),
 ('00000000-0000-4000-8000-000000009008','Manager B','project_manager','00000000-0000-4000-8000-000000009003','00000000-0000-4000-8000-000000009005'),
 ('00000000-0000-4000-8000-000000009009','Collector','collection_officer','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004')
,('00000000-0000-4000-8000-000000009030','Admin','platform_admin','00000000-0000-4000-8000-000000009001',null)
,('00000000-0000-4000-8000-000000009031','Operator','operations_maintenance','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004')
) as p(id,name,role_name,tenant_id,project_id);

insert into public.customers(id,project_id,name_ar,connection_date,household_members)
values ('00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009004','Customer 090','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date)
values ('00000000-0000-4000-8000-000000009011','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','BILL090','2026-01-01');
insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version)
values ('00000000-0000-4000-8000-000000009012','00000000-0000-4000-8000-000000009004','Rate 090','residential',30,17,0,'2026-01-01',null,true,1);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3)
values ('00000000-0000-4000-8000-000000009012',0,null,2.5);

-- Five observations with identical consumption establish a real IQR baseline.
insert into public.meter_readings(project_id,customer_id,meter_id,reading_date,reading_value,
  previous_reading,consumption,status,reading_method)
select '00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009011',timestamptz '2026-01-01 08:00Z' + n*interval '1 day',
  n*10,(n-1)*10,10,'recorded','manual'
from generate_series(1,5) n;


select ok(not has_function_privilege('authenticated',
  'public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)', 'EXECUTE'),
  'Authenticated cannot invoke legacy capture directly');
select ok(not has_table_privilege('authenticated', 'public.meter_readings', 'INSERT'),
  'Authenticated cannot insert a reading directly');

-- Simulated verifier attestation for the SQL transaction fixture. The Edge
-- handler tests independently fetch bytes and assert the signed material.
select case when exists (select from vault.decrypted_secrets where name = 'mizan_subscriber_evidence_hmac') then true
  else vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'mizan_subscriber_evidence_hmac') is not null
  end as fixture_key \gset
insert into storage.objects (id, bucket_id, name, owner_id)
values
 ('00000000-0000-4000-8000-000000009040', 'meter-readings',
  '00000000-0000-4000-8000-000000009004/00000000-0000-4000-8000-000000009011/00000000-0000-4000-8000-000000009013.png',
  '00000000-0000-4000-8000-000000009006'),
 ('00000000-0000-4000-8000-000000009041', 'meter-readings',
  '00000000-0000-4000-8000-000000009004/00000000-0000-4000-8000-000000009011/00000000-0000-4000-8000-000000009014.png',
  '00000000-0000-4000-8000-000000009006');
select set_config('mizan_test.digest', encode(extensions.digest('fixture-image-bytes', 'sha256'), 'hex'), true) is not null as fixture_digest \gset
select set_config('mizan_test.capture', jsonb_build_object(
  'capture_id','00000000-0000-4000-8000-000000009013', 'project_id',m.project_id,
  'meter_id',m.id,'customer_id',c.id,'meter_revision',m.subscriber_capture_revision,
  'customer_revision',c.subscriber_capture_revision,'extension','png','reading_value',60,
  'reading_date','2026-01-07 08:00Z','reading_method','photo','ai_extracted_value',60,
  'ai_confidence',95,'ai_model','fixture','detected_serial','BILL090')::text, true) is not null as capture_fixture
from public.meters m join public.customers c on c.id=m.customer_id where m.id='00000000-0000-4000-8000-000000009011' \gset
select case when exists (select from vault.decrypted_secrets where name = 'mizan_meter_identity_fixture')
  then true else vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'mizan_meter_identity_fixture') is not null
  end as fixture_key \gset
with cases(name, object_id, serial, age, extra) as (values
  ('base','00000000-0000-4000-8000-000000009040'::uuid,'BILL090',0,'{}'::jsonb),
  ('numeric_mismatch','00000000-0000-4000-8000-000000009040','BILL090',0,'{}'),
  ('numeric_missing','00000000-0000-4000-8000-000000009040','BILL090',0,'{}'),
  ('equivalent','00000000-0000-4000-8000-000000009040','BILL090',0,
    '{"reading_date":"2026-01-07T11:00:00+03:00","reading_value":60.00}'),
  ('changed','00000000-0000-4000-8000-000000009040','BILL090',0,'{"reading_value":61}'),
  ('wrong','00000000-0000-4000-8000-000000009040','OTHER090',0,'{}'),
  ('unclear','00000000-0000-4000-8000-000000009040',null,0,'{}'),
  ('expired','00000000-0000-4000-8000-000000009040','BILL090',180,'{}'),
  ('association','00000000-0000-4000-8000-000000009041',null,0,
    '{"capture_id":"00000000-0000-4000-8000-000000009014","meter_revision":null}')
), envelopes as (
  select name, jsonb_build_object('version',2,'kind','subscriber','key_id','fixture',
    'issued_at',floor(extract(epoch from clock_timestamp()))-age,'actor_id','00000000-0000-4000-8000-000000009006',
    'object_id',object_id,'evidence_sha256',current_setting('mizan_test.digest'),'serial',serial,
    'observed_reading',case when name='numeric_mismatch' then '59' when name='numeric_missing' then null else '60' end,
    'capture',current_setting('mizan_test.capture')::jsonb || extra)::text as envelope
  from cases
)
select
  set_config('mizan_test.body_' || envelopes.name, envelope, true) is not null,
  set_config('mizan_test.mac_' || envelopes.name, encode(extensions.hmac(
    convert_to('mizan-meter-identity-v2|' || envelope, 'UTF8'),
    decode(v.decrypted_secret, 'hex'), 'sha256'), 'hex'), true) is not null
from envelopes cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';

select ok(not has_function_privilege('authenticated',
  'public.mizan_accept_subscriber_capture(jsonb,uuid,text,text)', 'EXECUTE'),
  'Digest-only wrapper cannot be called directly');
select ok(not has_function_privilege('authenticated',
  'public.mizan_submit_production_capture_v2(uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric)',
  'EXECUTE'), 'Production capture cannot bypass independent OCR through v2');

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009008';
select throws_ok($$select public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_base'), current_setting('mizan_test.mac_base'))$$,
  '42501', 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID', 'Foreign actor cannot replay an attestation');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009006';
select throws_ok($$select public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_base'), repeat('0',64))$$,
  '42501', 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID', 'Client cannot attest its own image');
select throws_ok($$select public.mizan_accept_verified_subscriber_capture(
  replace(current_setting('mizan_test.body_base'),'00000000-0000-4000-8000-000000009040',
    '00000000-0000-4000-8000-000000009041'), current_setting('mizan_test.mac_base'))$$,
  '42501', 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID', 'A different object cannot reuse an attestation');
select throws_ok($$select public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_expired'), current_setting('mizan_test.mac_expired'))$$,
  '42501','SUBSCRIBER_IDENTITY_ATTESTATION_EXPIRED','Expired signed envelopes are rejected');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_wrong'), current_setting('mizan_test.mac_wrong'))->>'reason',
  'PHYSICAL_IDENTITY_MISMATCH','Client serial cannot override a different trusted serial');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_unclear'), current_setting('mizan_test.mac_unclear'))->>'reason',
  'PHYSICAL_IDENTITY_UNREADABLE','Unreadable trusted serial never produces acceptance');
select is((select count(*) from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000009013'),
  0::bigint,'Rejected identity attempts have no operational reading');

select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_numeric_mismatch'), current_setting('mizan_test.mac_numeric_mismatch'))->>'status',
  'conflict_requires_review','Correct serial cannot attest a different numeric reading');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_numeric_missing'), current_setting('mizan_test.mac_numeric_missing'))->>'status',
  'conflict_requires_review','Missing independent numeric observation cannot authorize a photo reading');

select set_config('mizan_test.receipt', public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_base'), current_setting('mizan_test.mac_base'))::text, true)
  is not null as accepted_fixture \gset
select is(current_setting('mizan_test.receipt')::jsonb->>'status','accepted','Matching trusted serial receives an authoritative receipt');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_equivalent'), current_setting('mizan_test.mac_equivalent')),
  current_setting('mizan_test.receipt')::jsonb, 'Equivalent typed replay returns exactly the original receipt');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_changed'), current_setting('mizan_test.mac_changed'))->>'status',
  'conflict_requires_review', 'Changed content cannot replay');
select is(public.mizan_accept_verified_subscriber_capture(
  current_setting('mizan_test.body_association'), current_setting('mizan_test.mac_association'))->>'status',
  'conflict_requires_review', 'Missing historical association proof cannot become billable');
reset role;
select is((select count(*) from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000009013'),
  1::bigint, 'Replay creates exactly one reading');
select is((select count(*) from public.invoices i join public.meter_readings r on r.id=i.source_reading_id
  where r.client_capture_id='00000000-0000-4000-8000-000000009013'),
  1::bigint, 'Replay creates exactly one source-bound invoice');
select is((select count(*) from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000009014'),
  0::bigint, 'Reconciliation has no operational reading');
select * from finish();
rollback;

BEGIN;
SELECT plan(15);

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000008001','G8 central','main_tenant','active',NULL),
  ('00000000-0000-4000-8000-000000008002','G8 tenant','sub_tenant','active','00000000-0000-4000-8000-000000008001');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
  ('00000000-0000-4000-8000-000000008003','G8 project','00000000-0000-4000-8000-000000008002','active'), ('00000000-0000-4000-8000-000000008007','G8 other','00000000-0000-4000-8000-000000008001','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
  ('00000000-0000-4000-8000-000000008004','authenticated','authenticated','g8-prod-pm-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000008006','authenticated','authenticated','g8-prod-central-sql@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
  ('00000000-0000-4000-8000-000000008004','g8-prod-pm-sql@test.invalid','Closure manager','project_manager','00000000-0000-4000-8000-000000008002','00000000-0000-4000-8000-000000008003',false),
  ('00000000-0000-4000-8000-000000008006','g8-prod-central-sql@test.invalid','Closure governance','central_governance','00000000-0000-4000-8000-000000008001',NULL,false);
INSERT INTO public.customers(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000008005','00000000-0000-4000-8000-000000008003','Closure customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000008010','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008005','G8-PROD-METER','G8-PROD-SERIAL','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000008011','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008010','00000000-0000-4000-8000-000000008005',10,'2024-12-31T10:00:00Z','recorded'),
 ('00000000-0000-4000-8000-000000008012','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008010','00000000-0000-4000-8000-000000008005',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,previous_balance,grand_total,balance,status,meter_id,source_reading_id,current_reading) VALUES
  ('00000000-0000-4000-8000-000000008008','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008005','G8-PROD-I-1','2024-12-01','2024-12-31','2024-12-31T10:00:00Z',0,30,30,'unpaid','00000000-0000-4000-8000-000000008010','00000000-0000-4000-8000-000000008011',10),
  ('00000000-0000-4000-8000-000000008009','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008005','G8-PROD-I-2','2025-01-01','2025-01-02','2025-01-01T10:00:00Z',30,100,100,'unpaid','00000000-0000-4000-8000-000000008010','00000000-0000-4000-8000-000000008012',20);

INSERT INTO public.wells(id,project_id,code,name_ar,status)
VALUES ('00000000-0000-4000-8000-000000008020','00000000-0000-4000-8000-000000008003','G8-PROD-W','G8 well','operational');
INSERT INTO public.pumps(id,project_id,well_id,code,status)
VALUES ('00000000-0000-4000-8000-000000008021','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008020','G8-PROD-P','operational');
INSERT INTO public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
VALUES ('00000000-0000-4000-8000-000000008022','00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008020','00000000-0000-4000-8000-000000008021','G8-PROD-M','G8SERIAL');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000008023','authenticated','authenticated','g8-prod-reader@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000008023','g8-prod-reader@test.invalid','Reader','meter_reader','00000000-0000-4000-8000-000000008002','00000000-0000-4000-8000-000000008003');


INSERT INTO public.service_interruptions(
  id, project_id, interruption_number, interruption_type, severity, status,
  started_at, reported_by, well_id, pump_id, production_meter_id, interruption_class, reported_at, started_at_source
) VALUES (
  '00000000-0000-4000-8000-000000008024','00000000-0000-4000-8000-000000008003',
  'G8-PROD-INT','production_stop','medium','open',now(),'00000000-0000-4000-8000-000000008023',
  '00000000-0000-4000-8000-000000008020','00000000-0000-4000-8000-000000008021',
  '00000000-0000-4000-8000-000000008022','unplanned',now(),'reported'
);
UPDATE public.profiles SET role='operations_maintenance' WHERE id='00000000-0000-4000-8000-000000008023';

select vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null as key_ready \gset
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008023',true) is not null as actor_ready \gset
SELECT set_config('g8prod.intent',public.mizan_create_interruption_evidence_upload_intent(
  '00000000-0000-4000-8000-000000008024','stop','00000000-0000-4000-8000-000000008030',
  128,'image/png',500,'G8SERIAL',95,'baseline-test')::text,true);
SELECT public.mizan_mark_interruption_evidence_upload_started((current_setting('g8prod.intent')::jsonb->>'id')::uuid);
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES
 ('meter-readings', current_setting('g8prod.intent')::jsonb->>'object_path',auth.uid()::text,'{"size":128,"mimetype":"image/png"}');

RESET ROLE;
WITH cases(serial) AS (VALUES ('G8SERIAL'),('WRONGSERIAL')), envelopes AS (
 SELECT cases.serial, jsonb_build_object('version',2,'kind','interruption','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id',o.owner_id,
 'object_id',o.id,'evidence_sha256',repeat('a',64),'serial','G8SERIAL','observed_reading',case when cases.serial='WRONGSERIAL' then '499' else '500' end,
 'capture',jsonb_build_object('intent_id',current_setting('g8prod.intent')::jsonb->>'id'))::text envelope
 FROM cases CROSS JOIN storage.objects o WHERE o.name=current_setting('g8prod.intent')::jsonb->>'object_path'
)
SELECT set_config('mizan_test.int_body_'||envelopes.serial,envelope,true) is not null,
set_config('mizan_test.int_mac_'||envelopes.serial,encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||envelope,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
FROM envelopes CROSS JOIN vault.decrypted_secrets v WHERE v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;

select is(public.mizan_finalize_verified_interruption_evidence(current_setting('mizan_test.int_body_WRONGSERIAL'),current_setting('mizan_test.int_mac_WRONGSERIAL'))->>'status','conflict_requires_review','Correct serial but wrong numeric observation creates conflict');
select is(public.mizan_finalize_verified_interruption_evidence(current_setting('mizan_test.int_body_G8SERIAL'),current_setting('mizan_test.int_mac_G8SERIAL'))->>'status','conflict_requires_review','Conflict cannot silently become accepted');
reset role;
select ok(private.mizan_interruption_identity_conflict_exists(current_setting('g8prod.intent')::jsonb->>'object_path'),'Conflicting evidence remains recorded');
select ok(not has_function_privilege('authenticated','private.mizan_interruption_identity_conflict_exists(text)','EXECUTE'),'Authenticated cannot probe conflict existence');
select ok(not has_function_privilege('anon','private.mizan_interruption_identity_conflict_exists(text)','EXECUTE'),'Anonymous cannot probe conflict existence');
select ok(not has_function_privilege('service_role','private.mizan_interruption_identity_conflict_exists(text)','EXECUTE'),'Service role cannot probe conflict existence');
-- Model a valid cleanup lease in the fixture without enabling the disabled
-- cleanup service. No other data change is needed for the retention decision.
update public.interruption_evidence_upload_intents set status='cleanup_claimed',
 cleanup_claimed_by=actor_user_id,cleanup_claim_token=gen_random_uuid(),
 cleanup_lease_expires_at=now()+interval '5 minutes'
 where id=(current_setting('g8prod.intent')::jsonb->>'id')::uuid;
-- Independent sibling tenant, same operational role.
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008051','Foreign child','sub_tenant','active','00000000-0000-4000-8000-000000008001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008052','Foreign project','00000000-0000-4000-8000-000000008051','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008053','authenticated','authenticated','foreign-operator@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) values
 ('00000000-0000-4000-8000-000000008053','foreign-operator@test.invalid','Foreign operator','operations_maintenance','00000000-0000-4000-8000-000000008051','00000000-0000-4000-8000-000000008052',false);
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008053',true) is not null as actor_ready \gset
select throws_ok($$select private.mizan_interruption_identity_conflict_exists(current_setting('g8prod.intent')::jsonb->>'object_path')$$,'42501',NULL,'Foreign actor cannot probe conflict helper');
select ok(not private.mizan_interruption_evidence_cleanup_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),'Foreign actor cannot use cleanup predicate');
set local storage.allow_delete_query = 'true';
with removed as (delete from storage.objects where name=current_setting('g8prod.intent')::jsonb->>'object_path' returning id)
select is((select count(*) from removed),0::bigint,'Foreign actor cannot delete evidence');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008023',true) is not null as actor_ready \gset
select ok(not private.mizan_interruption_evidence_cleanup_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),'Owner with a valid lease cannot delete conflicted evidence');
-- Mimic the local storage API's transaction flag (official Storage migration 0055); isolate RLS from statement-level direct-delete guard.
set local storage.allow_delete_query = 'true';
with removed as (delete from storage.objects where name=current_setting('g8prod.intent')::jsonb->>'object_path' returning id)
select is((select count(*) from removed),0::bigint,'Conflicting object cannot be deleted by authenticated actor');
reset role;
select is((select count(*) from public.water_production_readings where project_id='00000000-0000-4000-8000-000000008003'),0::bigint,'No reading from mismatched interruption');
-- Positive control is rollback-only: remove the synthetic conflict as the
-- fixture owner, then verify the otherwise valid lease authorizes cleanup.
delete from private.mizan_interruption_identity_conflicts where intent_id=(current_setting('g8prod.intent')::jsonb->>'id')::uuid;
set local role authenticated;
select ok(private.mizan_interruption_evidence_cleanup_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),'Without a conflict the valid owner lease remains eligible');
with removed as (delete from storage.objects where name=current_setting('g8prod.intent')::jsonb->>'object_path' returning id)
select is((select count(*) from removed),1::bigint,'Non-conflicted eligible object remains deletable');
reset role;
select is((select reading_id from public.interruption_evidence_upload_intents where id=(current_setting('g8prod.intent')::jsonb->>'id')::uuid),null::uuid,'Conflict has no committed reading');

reset role;
select * from finish();
rollback;

BEGIN;
SELECT plan(29);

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

SELECT is(
  (SELECT array_agg(attname::text ORDER BY attnum) FROM pg_attribute
   WHERE attrelid='public.mizan_water_balance'::regclass AND attnum>0 AND NOT attisdropped),
  ARRAY['project_id','period_date','production_m3','recorded_consumption_m3','unaccounted_gap_m3','has_production','has_consumption','tank_storage_delta_m3','tank_storage_adjusted','water_balance_adjusted_gap_m3'],
  'legacy water balance columns preserve position and availability flags are appended'
);
SELECT ok(
  pg_get_indexdef('public.ux_payments_client_payment_id'::regclass) LIKE '%(project_id, client_payment_id)%',
  'payment idempotency keys are unique within each project'
);
SELECT is(
  (SELECT count(*) FROM regexp_matches(
    pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure),
    'where project_id=inv.project_id[[:space:]]+and client_payment_id=p_client_payment_id','g')),
  2::bigint, 'both normal replay and race recovery scope the lookup before reading a row'
);
SELECT ok(
  NOT has_table_privilege('authenticated','public.interruption_evidence_upload_intents','SELECT,INSERT,UPDATE,DELETE,TRUNCATE')
    AND NOT has_table_privilege('anon','public.interruption_evidence_upload_intents','SELECT,INSERT,UPDATE,DELETE,TRUNCATE'),
  'the intent table has no direct API permissions'
);
SELECT ok(
  NOT has_function_privilege('authenticated','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE')
    AND NOT has_function_privilege('authenticated','public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text)','EXECUTE')
    AND has_function_privilege('authenticated','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
    AND NOT has_function_privilege('anon','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
    AND NOT has_function_privilege('service_role','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
    AND NOT has_function_privilege('anon','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE')
    AND NOT has_function_privilege('service_role','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  'staged finalization is available only to governed clients'
);
SELECT is((
  SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public'
    AND p.proname IN (
      'mizan_create_interruption_evidence_upload_intent',
      'mizan_mark_interruption_evidence_upload_started',
      'mizan_get_pending_interruption_evidence_upload',
      'mizan_get_interruption_evidence_upload_intent',
      'mizan_cancel_interruption_evidence_upload_intent',
      'mizan_finalize_verified_interruption_evidence',
      'mizan_interruption_identity_object',
      'mizan_claim_interruption_evidence_upload_cleanup',
      'mizan_complete_interruption_evidence_upload_cleanup',
      'mizan_fail_interruption_evidence_upload_cleanup'
    )
    AND has_function_privilege('authenticated',p.oid,'EXECUTE')
    AND NOT has_function_privilege('anon',p.oid,'EXECUTE')
    AND NOT has_function_privilege('service_role',p.oid,'EXECUTE')
),10::bigint,'all ten lifecycle entry points grant execution to authenticated clients only');
SELECT ok(
  has_function_privilege('supabase_auth_admin','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
    AND NOT has_function_privilege('authenticated','public.mizan_before_auth_user_created(jsonb)','EXECUTE'),
  'G7 Auth Hook permissions are preserved'
);
SELECT ok(
  NOT has_table_privilege('authenticated','private.mizan_project_period_closures','UPDATE,DELETE,TRUNCATE'),
  'period snapshots still have no client write grants'
);
SELECT is(
  (SELECT count(*) FROM pg_policies WHERE schemaname='public' AND tablename='interruption_evidence_upload_intents'),
  0::bigint, 'new lifecycle table introduces no public RLS policy'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008023',true);
SELECT throws_ok($q$SELECT public.mizan_create_interruption_evidence_upload_intent(
  '00000000-0000-4000-8000-000000008024','stop','00000000-0000-4000-8000-000000008030',
  10485761,'image/png',500,'G8SERIAL',95,'baseline-test')$q$,
  'P0001','EVIDENCE_FILE_SIZE_INVALID','intent rejects payloads larger than the storage bucket limit');
SELECT set_config('g8prod.intent',public.mizan_create_interruption_evidence_upload_intent(
  '00000000-0000-4000-8000-000000008024','stop','00000000-0000-4000-8000-000000008030',
  128,'image/png',500,'G8SERIAL',95,'baseline-test')::text,true);
SELECT is(current_setting('g8prod.intent')::jsonb->>'status','prepared','governed intent was created');
SELECT ok(NOT private.mizan_interruption_evidence_upload_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),
  'staged upload is blocked before the start transition');
SELECT public.mizan_mark_interruption_evidence_upload_started((current_setting('g8prod.intent')::jsonb->>'id')::uuid);
SELECT ok(private.mizan_interruption_evidence_upload_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),
  'the active assigned operator can upload to the exact staged path');
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES
 ('meter-readings', current_setting('g8prod.intent')::jsonb->>'object_path',auth.uid()::text,'{"size":128,"mimetype":"image/png"}');
RESET ROLE;
select case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as identity_key \gset
with envelope as (
 select jsonb_build_object('version',2,'kind','interruption','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id',o.owner_id,
 'object_id',o.id,'evidence_sha256',repeat('a',64),'serial','G8SERIAL','observed_reading','500',
 'capture',jsonb_build_object('intent_id',current_setting('g8prod.intent')::jsonb->>'id'))::text body from storage.objects o where o.name=current_setting('g8prod.intent')::jsonb->>'object_path' and o.bucket_id='meter-readings'
)
select set_config('g8prod.signed.body',body,true) is not null,set_config('g8prod.signed.mac',encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||body,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelope cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;
SELECT set_config('g8prod.result',public.mizan_finalize_verified_interruption_evidence(current_setting('g8prod.signed.body'),current_setting('g8prod.signed.mac'))::text,true);
SELECT is(current_setting('g8prod.result')::jsonb->>'status','committed','staged evidence finalizes successfully');
SELECT is((current_setting('g8prod.result')::jsonb#>>'{capture,captured_at}')::timestamptz,
  now(),'the finalized RPC returns the authoritative server capture time');
SELECT is(public.mizan_finalize_verified_interruption_evidence(current_setting('g8prod.signed.body'),current_setting('g8prod.signed.mac'))->>'reading_id',
  current_setting('g8prod.result')::jsonb->>'reading_id','retry after lost response returns the original evidence');
SELECT ok(NOT private.mizan_interruption_evidence_cleanup_allowed(current_setting('g8prod.intent')::jsonb->>'object_path'),
  'committed staged evidence cannot be cleaned up');
WITH changed AS (
  UPDATE storage.objects SET metadata='{}' WHERE name=current_setting('g8prod.intent')::jsonb->>'object_path' RETURNING id
) SELECT is((SELECT count(*) FROM changed),0::bigint,'committed storage metadata cannot be overwritten');
SELECT ok(EXISTS (
  SELECT 1 FROM pg_policies
  WHERE schemaname='storage' AND tablename='objects'
    AND policyname='mizan_interruption_evidence_staged_delete_guard'
    AND permissive='RESTRICTIVE' AND cmd='DELETE' AND 'authenticated'=ANY(roles)
    AND qual LIKE '%mizan_interruption_evidence_cleanup_allowed%'
), 'storage deletion must pass the restrictive cleanup predicate even if a permissive policy matches');
RESET ROLE;
SELECT throws_ok($q$UPDATE public.interruption_evidence_upload_intents SET status='cancelled'
  WHERE id=(current_setting('g8prod.intent')::jsonb->>'id')::uuid$q$,
  '55000','COMMITTED_EVIDENCE_IMMUTABLE','committed intent status is immutable even for an administrative session');
SELECT throws_ok($q$DELETE FROM public.interruption_evidence_upload_intents
  WHERE id=(current_setting('g8prod.intent')::jsonb->>'id')::uuid$q$,
  '55000','COMMITTED_EVIDENCE_IMMUTABLE','committed intent cannot be deleted');
SELECT throws_ok($q$UPDATE public.water_production_readings SET reading_value=900
  WHERE id=(current_setting('g8prod.result')::jsonb->>'reading_id')::uuid$q$,
  '55000','COMMITTED_EVIDENCE_IMMUTABLE','committed evidence measurement cannot be changed');
SELECT throws_ok($q$DELETE FROM public.water_production_readings
  WHERE id=(current_setting('g8prod.result')::jsonb->>'reading_id')::uuid$q$,
  '55000','COMMITTED_EVIDENCE_IMMUTABLE','committed reading cannot be deleted');

SELECT throws_ok($q$TRUNCATE public.interruption_evidence_upload_intents$q$,
  '55000','COMMITTED_EVIDENCE_IMMUTABLE','TRUNCATE cannot bypass the per-row protection');
-- A separate, expired orphan can still be claimed under the normal retention path.
INSERT INTO public.interruption_evidence_upload_intents(
  project_id,interruption_id,production_meter_id,evidence_phase,actor_user_id,idempotency_key,
  object_path,expected_size,expected_content_type,reading_value,detected_serial_number,ai_confidence,ai_model,status,expires_at
) VALUES (
  '00000000-0000-4000-8000-000000008003','00000000-0000-4000-8000-000000008024',
  '00000000-0000-4000-8000-000000008022','restart','00000000-0000-4000-8000-000000008023',
  '00000000-0000-4000-8000-000000008031',
  '00000000-0000-4000-8000-000000008003/production/00000000-0000-4000-8000-000000008022/interruption/00000000-0000-4000-8000-000000008024/_staged/orphan.png',
  128,'image/png',501,'G8SERIAL',95,'baseline-test','cancelled',now()-interval '1 hour'
);
SELECT set_config('g8prod.orphan',(SELECT id::text FROM public.interruption_evidence_upload_intents WHERE idempotency_key='00000000-0000-4000-8000-000000008031'),true);
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata)
SELECT 'meter-readings',object_path,actor_user_id::text,'{"size":128,"mimetype":"image/png"}'
FROM public.interruption_evidence_upload_intents WHERE id=current_setting('g8prod.orphan')::uuid;
SET LOCAL ROLE authenticated;
SELECT is(public.mizan_claim_interruption_evidence_upload_cleanup(current_setting('g8prod.orphan')::uuid)->>'status','claimed',
  'an expired unreferenced staged object can still be leased for cleanup');
SELECT ok(private.mizan_interruption_evidence_cleanup_allowed(
  '00000000-0000-4000-8000-000000008003/production/00000000-0000-4000-8000-000000008022/interruption/00000000-0000-4000-8000-000000008024/_staged/orphan.png'),
  'the valid cleanup lease authorizes only the orphan');
RESET ROLE;

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000008040','authenticated','authenticated','g8-prod-other@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000008040','g8-prod-other@test.invalid','Other collector','collection_officer',
  '00000000-0000-4000-8000-000000008001','00000000-0000-4000-8000-000000008007');
UPDATE public.profiles SET role='collection_officer' WHERE id='00000000-0000-4000-8000-000000008023';
INSERT INTO public.customers(id,project_id,name_ar) VALUES
 ('00000000-0000-4000-8000-000000008041','00000000-0000-4000-8000-000000008007','Other customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000008044','00000000-0000-4000-8000-000000008007','00000000-0000-4000-8000-000000008041',
  'G8-PROD-OTHER-M','G8-PROD-OTHER-S','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000008045','00000000-0000-4000-8000-000000008007','00000000-0000-4000-8000-000000008044',
  '00000000-0000-4000-8000-000000008041',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,
  grand_total,balance,status,meter_id,source_reading_id,current_reading)
VALUES ('00000000-0000-4000-8000-000000008042','00000000-0000-4000-8000-000000008007','00000000-0000-4000-8000-000000008041',
 'G8-PROD-OTHER-I','2025-01-01','2025-01-02','2025-01-02',100,100,'unpaid',
 '00000000-0000-4000-8000-000000008044','00000000-0000-4000-8000-000000008045',20);

SET LOCAL ROLE authenticated;
SELECT set_config('g8prod.payment',(public.mizan_record_payment('00000000-0000-4000-8000-000000008009',10,'cash',null,null,'00000000-0000-4000-8000-000000008043')).id::text,true);
SELECT is((public.mizan_record_payment('00000000-0000-4000-8000-000000008009',10,'cash',null,null,'00000000-0000-4000-8000-000000008043')).id::text,
  current_setting('g8prod.payment'),'same project and payload replay returns the same payment');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008040',true);
SELECT isnt((public.mizan_record_payment('00000000-0000-4000-8000-000000008042',10,'cash',null,null,'00000000-0000-4000-8000-000000008043')).id::text,
  current_setting('g8prod.payment'),'the same opaque key in a separate project creates an independent payment');
RESET ROLE;
UPDATE public.profiles SET role='meter_reader' WHERE id='00000000-0000-4000-8000-000000008004';
UPDATE public.profiles SET role='project_manager' WHERE id='00000000-0000-4000-8000-000000008023';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008023',true);
SELECT throws_ok($q$SELECT public.mizan_review_payment(current_setting('g8prod.payment')::uuid,'approved')$q$,
  'P0001','PAYMENT_SELF_APPROVAL_FORBIDDEN','a former collector cannot self-approve after acquiring approval permission');
RESET ROLE;

SELECT * FROM finish();
ROLLBACK;

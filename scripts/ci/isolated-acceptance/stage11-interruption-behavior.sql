-- Local synthetic lifecycle fixture; rollback-only.
BEGIN;
SELECT plan(16);
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000008901','G8 central','main_tenant','active',NULL),
  ('00000000-0000-4000-8000-000000008902','G8 tenant','sub_tenant','active','00000000-0000-4000-8000-000000008901');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
  ('00000000-0000-4000-8000-000000008903','G8 project','00000000-0000-4000-8000-000000008902','active'), ('00000000-0000-4000-8000-000000008907','G8 other','00000000-0000-4000-8000-000000008901','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
  ('00000000-0000-4000-8000-000000008904','authenticated','authenticated','g8-prod-pm-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000008906','authenticated','authenticated','g8-prod-central-sql@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
  ('00000000-0000-4000-8000-000000008904','g8-prod-pm-sql@test.invalid','Closure manager','project_manager','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903',false),
  ('00000000-0000-4000-8000-000000008906','g8-prod-central-sql@test.invalid','Closure governance','central_governance','00000000-0000-4000-8000-000000008901',NULL,false);
INSERT INTO public.customers(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000008905','00000000-0000-4000-8000-000000008903','Closure customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-METER','G8-PROD-SERIAL','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000008911','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',10,'2024-12-31T10:00:00Z','recorded'),
 ('00000000-0000-4000-8000-000000008912','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,previous_balance,grand_total,balance,status,meter_id,source_reading_id,current_reading) VALUES
  ('00000000-0000-4000-8000-000000008908','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-I-1','2024-12-01','2024-12-31','2024-12-31T10:00:00Z',0,30,30,'unpaid','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008911',10),
  ('00000000-0000-4000-8000-000000008909','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-I-2','2025-01-01','2025-01-02','2025-01-01T10:00:00Z',30,100,100,'unpaid','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008912',20);

INSERT INTO public.wells(id,project_id,code,name_ar,status)
VALUES ('00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008903','G8-PROD-W','G8 well','operational');
INSERT INTO public.pumps(id,project_id,well_id,code,status)
VALUES ('00000000-0000-4000-8000-000000008921','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008920','G8-PROD-P','operational');
INSERT INTO public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
VALUES ('00000000-0000-4000-8000-000000008922','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921','G8-PROD-M','G8SERIAL');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000008923','authenticated','authenticated','g8-prod-reader@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000008923','g8-prod-reader@test.invalid','Reader','meter_reader','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903');


INSERT INTO public.service_interruptions(
  id, project_id, interruption_number, interruption_type, severity, status,
  started_at, reported_by, well_id, pump_id, production_meter_id, interruption_class, reported_at, started_at_source
) VALUES (
  '00000000-0000-4000-8000-000000008924','00000000-0000-4000-8000-000000008903',
  'G8-PROD-INT','production_stop','medium','open',now(),'00000000-0000-4000-8000-000000008923',
  '00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921',
  '00000000-0000-4000-8000-000000008922','unplanned',now(),'reported'
);
UPDATE public.profiles SET role='operations_maintenance' WHERE id='00000000-0000-4000-8000-000000008923';
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id)
VALUES ('00000000-0000-4000-8000-000000008940','B','sub_tenant','active','00000000-0000-4000-8000-000000008901');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES ('00000000-0000-4000-8000-000000008941','B','00000000-0000-4000-8000-000000008940','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id::uuid,'authenticated','authenticated',id||'@example.invalid','{}'
FROM (values ('00000000-0000-4000-8000-000000008942'),('00000000-0000-4000-8000-000000008943'),('00000000-0000-4000-8000-000000008944'),('00000000-0000-4000-8000-000000008945')) s(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,t::uuid,p::uuid,id||'@example.invalid',false
FROM (values
  ('00000000-0000-4000-8000-000000008942','project_manager','00000000-0000-4000-8000-000000008940','00000000-0000-4000-8000-000000008941'),
  ('00000000-0000-4000-8000-000000008943','collection_officer','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903'),
  ('00000000-0000-4000-8000-000000008944','meter_reader','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903'),
  ('00000000-0000-4000-8000-000000008945','platform_admin','00000000-0000-4000-8000-000000008901',null)
) s(id,r,t,p);
INSERT INTO public.interruption_evidence_upload_intents(
  project_id,interruption_id,production_meter_id,evidence_phase,actor_user_id,idempotency_key,
  object_path,expected_size,expected_content_type,reading_value,detected_serial_number,ai_confidence,ai_model,status,expires_at
) VALUES (
  '00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008924',
  '00000000-0000-4000-8000-000000008922','restart','00000000-0000-4000-8000-000000008923',
  '00000000-0000-4000-8000-000000008931',
  '00000000-0000-4000-8000-000000008903/production/00000000-0000-4000-8000-000000008922/interruption/00000000-0000-4000-8000-000000008924/_staged/orphan.png',
  128,'image/png',501,'G8SERIAL',95,'baseline-test','uploading',now()+interval '1 hour'
);
SELECT set_config('sec.intent',(SELECT id::text FROM public.interruption_evidence_upload_intents WHERE idempotency_key='00000000-0000-4000-8000-000000008931'),true);
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata)
SELECT 'meter-readings',object_path,actor_user_id::text,'{"size":128,"mimetype":"image/png"}'
FROM public.interruption_evidence_upload_intents WHERE id=current_setting('sec.intent')::uuid;

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT set_config('sec.wo',(public.mizan_create_work_order('00000000-0000-4000-8000-000000008903','Stage11 memo')).id::text,true) IS NOT NULL AS work_order_ready \gset
SELECT ok((public.mizan_mark_work_order_memo_issued(current_setting('sec.wo')::uuid)).memo_issued_at IS NOT NULL,'own manager issues work order memo');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008942';
SELECT throws_ok($$SELECT public.mizan_mark_work_order_memo_issued(current_setting('sec.wo')::uuid)$$,'P0001','WORK_ORDER_UPDATE_FORBIDDEN','foreign manager cannot issue memo');
SELECT throws_ok($$SELECT public.mizan_get_pending_interruption_evidence_upload('00000000-0000-4000-8000-000000008924','restart')$$,'P0001','INTERRUPTION_EVIDENCE_FORBIDDEN','foreign manager has no capture permission');
SELECT throws_ok($$SELECT public.mizan_complete_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid,'00000000-0000-4000-8000-000000008950')$$,'P0001','EVIDENCE_INTENT_NOT_FOUND','foreign completion denied');
SELECT throws_ok($$SELECT public.mizan_fail_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid,'00000000-0000-4000-8000-000000008950','STORAGE_DELETE_FAILED')$$,'P0001','EVIDENCE_INTENT_NOT_FOUND','foreign failure denied');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008923';
SELECT is(public.mizan_get_pending_interruption_evidence_upload('00000000-0000-4000-8000-000000008924','restart')#>>'{intent,id}',current_setting('sec.intent'),'assigned operator resumes own intent');
SELECT ok((public.mizan_get_pending_interruption_evidence_upload('00000000-0000-4000-8000-000000008924','restart')->>'object_valid')::boolean,'own staged metadata valid');
SELECT is(public.mizan_cancel_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid)->>'status','cancelled','owner cancels own unresolved intent explicitly');
SELECT is(public.mizan_get_pending_interruption_evidence_upload('00000000-0000-4000-8000-000000008924','restart'),null::jsonb,'cancelled intent not offered for resume');
SELECT is(public.mizan_claim_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid)->>'status','not_eligible','unexpired evidence must not be eligible for cleanup');
-- Test-only fixture reaches the server-defined expiry; no device-clock bypass.
RESET ROLE;
UPDATE public.interruption_evidence_upload_intents SET expires_at=now()-interval '1 hour' WHERE id=current_setting('sec.intent')::uuid;
SET LOCAL ROLE authenticated;
SELECT set_config('sec.claim',public.mizan_claim_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid)::text,true) IS NOT NULL AS claim_ready \gset
SELECT is(current_setting('sec.claim')::jsonb->>'status','claimed','owner acquires cleanup lease in isolated fixture');
SELECT throws_ok($$SELECT public.mizan_complete_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid,(current_setting('sec.claim')::jsonb->>'claim_token')::uuid)$$,'P0001','EVIDENCE_OBJECT_STILL_PRESENT','completion cannot claim deletion while metadata remains');
SELECT is(public.mizan_fail_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid,(current_setting('sec.claim')::jsonb->>'claim_token')::uuid,'STORAGE_DELETE_FAILED')->>'status','cleanup_failed','canonical failure records recoverable cleanup failure');
SELECT throws_ok($$SELECT public.mizan_complete_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid,(current_setting('sec.claim')::jsonb->>'claim_token')::uuid)$$,'P0001','EVIDENCE_CLEANUP_CLAIM_INVALID','released lease cannot complete cleanup');
RESET ROLE;
SELECT is((SELECT count(*) FROM storage.objects WHERE name=(SELECT object_path FROM public.interruption_evidence_upload_intents WHERE id=current_setting('sec.intent')::uuid)),1::bigint,'failed cleanup preserves evidence object');
SELECT is((SELECT memo_issued_by FROM public.maintenance_work_orders WHERE id=current_setting('sec.wo')::uuid),'00000000-0000-4000-8000-000000008904'::uuid,'foreign rejection leaves memo attribution unchanged');
SELECT * FROM finish();
ROLLBACK;

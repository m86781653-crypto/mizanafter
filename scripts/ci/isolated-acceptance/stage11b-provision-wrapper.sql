-- Local synthetic lifecycle fixture; rollback-only.
BEGIN;
SELECT plan(7);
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


SELECT set_config('stage11b.users','[{"role":"project_manager","full_name":"A","email":"stage11b-pm@example.invalid"},{"role":"meter_reader","full_name":"B","email":"stage11b-reader@example.invalid"},{"role":"collection_officer","full_name":"C","email":"stage11b-collector@example.invalid"},{"role":"operations_maintenance","full_name":"D","email":"stage11b-operator@example.invalid"}]',true) IS NOT NULL AS ready \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008906';
-- Ninth positional jsonb distinguishes this wrapper from the longer signature.
SELECT set_config('stage11b.provision',public.mizan_provision_subtenant('Stage11B wrapper'::text,NULL::text,'Stage11B project'::text,NULL::text,'Asia/Aden'::text,NULL::text,NULL::numeric,NULL::text,current_setting('stage11b.users')::jsonb)::text,true) IS NOT NULL AS provisioned \gset
SELECT is(jsonb_array_length(current_setting('stage11b.provision')::jsonb->'user_slots'),4,'exact historical provisioning wrapper produces four assigned invitations');
SELECT throws_ok($$SELECT public.mizan_provision_subtenant('Stage11B wrapper'::text,NULL::text,'Duplicate project'::text,NULL::text,'Asia/Aden'::text,NULL::text,NULL::numeric,NULL::text,current_setting('stage11b.users')::jsonb)$$,'23505','TENANT_NAME_EXISTS','wrapper preserves sibling uniqueness');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT throws_ok($$SELECT public.mizan_provision_subtenant('Other project'::text,NULL::text,'Other project'::text,NULL::text,'Asia/Aden'::text,NULL::text,NULL::numeric,NULL::text,current_setting('stage11b.users')::jsonb)$$,'42501','SUBTENANT_PROVISION_FORBIDDEN','wrapper denies subtenant manager');
RESET ROLE;
SELECT is((SELECT parent_tenant_id FROM public.tenants WHERE id=(current_setting('stage11b.provision')::jsonb->>'tenant_id')::uuid),'00000000-0000-4000-8000-000000008901'::uuid,'wrapper only provisions within caller central tenant');
SELECT is((SELECT count(*) FROM private.mizan_email_reservations WHERE email_normalized LIKE 'stage11b-%@example.invalid' AND slot_id IS NOT NULL),4::bigint,'slot email trigger establishes four reservations');
SELECT throws_ok($$UPDATE private.subtenant_user_slots SET email='stage11b-changed@example.invalid' WHERE email='stage11b-reader@example.invalid'$$,'42501','SLOT_EMAIL_IMMUTABLE','slot trigger rejects change');
SELECT is((SELECT count(*) FROM private.mizan_email_reservations WHERE email_normalized='stage11b-changed@example.invalid'),0::bigint,'rejected slot mutation leaves no reservation');
SELECT * FROM finish();
ROLLBACK;

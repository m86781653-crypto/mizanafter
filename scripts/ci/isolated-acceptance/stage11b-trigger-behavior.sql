-- Local synthetic lifecycle fixture; rollback-only.
BEGIN;
SELECT plan(12);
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


-- Actual table trigger execution on a rollback-only fixture, not client permission evidence.
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000008910'),20::numeric,'invoice trigger advances meter to latest source observation');
SELECT is((SELECT business_date FROM public.meter_readings WHERE id='00000000-0000-4000-8000-000000008912'),'2025-01-01'::date,'business date trigger stamps reading');
SELECT is((SELECT count(*) FROM private.customer_household_history WHERE customer_id='00000000-0000-4000-8000-000000008905'),1::bigint,'customer insert establishes history');
UPDATE public.customers SET household_members=7 WHERE id='00000000-0000-4000-8000-000000008905';
SELECT is((SELECT household_members FROM private.customer_household_history WHERE customer_id='00000000-0000-4000-8000-000000008905' ORDER BY effective_from DESC LIMIT 1),7,'household update persists effective history');
INSERT INTO public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by,status)
VALUES ('00000000-0000-4000-8000-000000008960','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008922','00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921',100,now()-interval '1 hour','start','00000000-0000-4000-8000-000000008923','accepted');
SELECT throws_ok($$UPDATE public.water_production_readings SET project_id='00000000-0000-4000-8000-000000008907' WHERE id='00000000-0000-4000-8000-000000008960'$$,'P0001','PRODUCTION_SCOPE_MISMATCH','production scope trigger rejects other project');
SELECT throws_ok($$UPDATE public.water_production_readings SET captured_at=now()+interval '1 day' WHERE id='00000000-0000-4000-8000-000000008960'$$,'22023','PRODUCTION_CAPTURE_TIME_IN_FUTURE','production observation trigger rejects future time');
INSERT INTO public.pump_operation_cycles(id,project_id,production_meter_id,well_id,pump_id,started_at,start_reading_id,status,started_by)
VALUES ('00000000-0000-4000-8000-000000008961','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008922','00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921',now()-interval '1 hour','00000000-0000-4000-8000-000000008960','running','00000000-0000-4000-8000-000000008923');
SELECT throws_ok($$UPDATE public.pump_operation_cycles SET started_at=now()-interval '2 hours' WHERE id='00000000-0000-4000-8000-000000008961'$$,'22023','PRODUCTION_START_TIME_PRECEDES_OBSERVATION','cycle observation order rejects earlier start');
SELECT is((SELECT status FROM public.pump_operation_cycles WHERE id='00000000-0000-4000-8000-000000008961'),'running','invalid trigger updates preserve running cycle');
INSERT INTO public.tanks(id,project_id,code,capacity_m3,full_water_height_m) VALUES ('00000000-0000-4000-8000-000000008962','00000000-0000-4000-8000-000000008903','T-STAGE11B',100,5);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT is((public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008962',now(),'00000000-0000-4000-8000-000000008963',35)->>'volume_m3')::numeric,35::numeric,'authorized tank measurement updates level');
RESET ROLE;
SELECT throws_ok($$UPDATE public.tanks SET current_level_m3=90 WHERE id='00000000-0000-4000-8000-000000008962'$$,'55000','TANK_LEVEL_MUST_USE_MEASUREMENT','tank trigger rejects direct conflicting level');
SELECT is((SELECT current_level_m3 FROM public.tanks WHERE id='00000000-0000-4000-8000-000000008962'),35::numeric,'tank measurement remains unchanged');
SELECT is((SELECT project_id FROM public.water_production_readings WHERE id='00000000-0000-4000-8000-000000008960'),'00000000-0000-4000-8000-000000008903'::uuid,'invalid scope change preserves project');
SELECT * FROM finish();
ROLLBACK;

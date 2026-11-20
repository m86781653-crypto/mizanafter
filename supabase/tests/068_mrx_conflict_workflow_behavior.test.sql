-- Durable conflict intake and two-stage review must never mutate reading/billing state.
BEGIN;
SELECT plan(16);

INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id,timezone)
VALUES
 ('00000000-0000-4000-8000-000000000701','Conflict Main','Conflict Main','main_tenant','active',NULL,'Asia/Aden'),
 ('00000000-0000-4000-8000-000000000702','Conflict Sub','Conflict Sub','sub_tenant','active','00000000-0000-4000-8000-000000000701','Asia/Aden');

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES ('00000000-0000-4000-8000-000000000711','Conflict Project','00000000-0000-4000-8000-000000000702','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000721','authenticated','authenticated','conflict-reader@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000722','authenticated','authenticated','conflict-operations@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000723','authenticated','authenticated','conflict-manager@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000721','conflict-reader@test.invalid','Conflict Meter Reader','meter_reader',false,'00000000-0000-4000-8000-000000000702'),
 ('00000000-0000-4000-8000-000000000722','conflict-operations@test.invalid','Conflict Operations Maintenance','operations_maintenance',false,'00000000-0000-4000-8000-000000000702'),
 ('00000000-0000-4000-8000-000000000723','conflict-manager@test.invalid','Conflict Project Manager','project_manager',false,'00000000-0000-4000-8000-000000000702');

INSERT INTO public.customers (id,project_id,customer_number,name_ar,customer_type,status,connection_date,household_members)
VALUES ('00000000-0000-4000-8000-000000000731','00000000-0000-4000-8000-000000000711','CONFLICT-731','Conflict Customer','residential','active','2026-01-01',4);

INSERT INTO public.meters (id,project_id,customer_id,meter_number,serial_number,meter_type,status,installation_date,last_reading,last_reading_date)
VALUES ('00000000-0000-4000-8000-000000000741','00000000-0000-4000-8000-000000000711','00000000-0000-4000-8000-000000000731','CONFLICT-M-741','CONFLICT-S-741','mechanical','active','2026-01-01',100,'2026-10-01T06:00:00Z');

INSERT INTO public.meter_readings(
  id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,
  reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,status,anomaly_flag,
  gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,client_capture_id
)
VALUES (
 '00000000-0000-4000-8000-000000000751',
 '00000000-0000-4000-8000-000000000741',
 '00000000-0000-4000-8000-000000000711',
 '00000000-0000-4000-8000-000000000731',
 100,0,100,'2026-10-01T06:00:00Z','photo',
 '00000000-0000-4000-8000-000000000711/00000000-0000-4000-8000-000000000741/00000000-0000-4000-8000-000000000751.jpg',
 100,99,'test','recorded',false,NULL,NULL,NULL,'synced','Previous Reader',NULL
);

INSERT INTO storage.objects(bucket_id,name,owner,owner_id,metadata)
VALUES (
 'meter-readings',
 '00000000-0000-4000-8000-000000000711/00000000-0000-4000-8000-000000000741/00000000-0000-4000-8000-000000000761.jpg',
 '00000000-0000-4000-8000-000000000721',
 '00000000-0000-4000-8000-000000000721',
 jsonb_build_object('mimetype','image/jpeg','size',128)
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000721',true);
SELECT lives_ok($$SELECT public.mrx_register_meter_reading_conflict(
 '00000000-0000-4000-8000-000000000741',
 90,
 '2026-10-19T06:00:00Z',
 'photo',
 '00000000-0000-4000-8000-000000000711/00000000-0000-4000-8000-000000000741/00000000-0000-4000-8000-000000000761.jpg',
 'Server detected a decreasing reading; preserve for operational investigation.',
 '00000000-0000-4000-8000-000000000761',
 '00000000-0000-4000-8000-000000000721'
)$$,'meter_reader can register an evidenced decreasing-reading conflict');

SELECT is((SELECT count(*)::integer FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),1,'client capture idempotency key creates exactly one conflict case');
SELECT is((SELECT status FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'pending_operations_review'::text,'conflict starts pending operations review');
SELECT is((SELECT submitted_by_user_id FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'00000000-0000-4000-8000-000000000721'::uuid,'conflict preserves submitting reader identity');
SELECT is((SELECT count(*)::integer FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),0,'conflict intake does not create a meter reading');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id='00000000-0000-4000-8000-000000000751'),0,'conflict intake does not create an invoice');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000741'),100::numeric,'conflict intake does not change meter baseline');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000722',true);
SELECT lives_ok($$SELECT public.mrx_review_meter_reading_conflict(
 (SELECT id FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),
 'Investigate physical meter reset/replacement and submit a documented recommendation; do not alter the baseline or billing.'
)$$,'operations_maintenance records an investigation recommendation');

SELECT is((SELECT status FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'pending_project_manager_decision'::text,'operations review forwards the case to project manager');
SELECT is((SELECT operations_reviewed_by FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'00000000-0000-4000-8000-000000000722'::uuid,'operations review records the operations_maintenance identity');

DO $$
DECLARE v_rejected boolean := false;
BEGIN
  BEGIN
    PERFORM public.mrx_decide_meter_reading_conflict(
      (SELECT id FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),
      'approved','Operations cannot approve its own recommendation.'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='METER_REVIEW_FORBIDDEN' THEN v_rejected:=true; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'OPERATIONS_MAINTENANCE_APPROVED_OWN_CONFLICT'; END IF;
END $$;
SELECT ok(true,'operations_maintenance cannot approve its own conflict recommendation');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000723',true);
SELECT lives_ok($$SELECT public.mrx_decide_meter_reading_conflict(
 (SELECT id FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),
 'approved',
 'Approved for documented follow-up only. No baseline reset, reading acceptance, or financial adjustment is authorized by this decision.'
)$$,'project_manager approves the operations recommendation with an explicit no-financial-effect decision');

SELECT is((SELECT status FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'decision_approved'::text,'manager approval is persisted as a decision, not an applied reading');
SELECT is((SELECT manager_reviewed_by FROM public.meter_reading_conflicts WHERE client_capture_id='00000000-0000-4000-8000-000000000761'),'00000000-0000-4000-8000-000000000723'::uuid,'manager decision records project manager identity');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000741'),100::numeric,'manager decision does not change meter baseline');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id='00000000-0000-4000-8000-000000000751'),0,'manager decision does not create or alter invoices');

SELECT * FROM finish();
ROLLBACK;

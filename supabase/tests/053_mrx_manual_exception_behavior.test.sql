-- Manual exceptions and anomalous readings are evidence-first workflows.
-- Operations/maintenance submits; project_manager reviews. No invoice or meter baseline
-- update occurs until the project_manager confirms or waives the review.
BEGIN;
SELECT plan(38);

INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id,timezone)
VALUES
 ('00000000-0000-4000-8000-000000000601','MRX Manual Main','MRX Manual Main','main_tenant','active',NULL,'Asia/Aden'),
 ('00000000-0000-4000-8000-000000000602','MRX Manual Sub','MRX Manual Sub','sub_tenant','active','00000000-0000-4000-8000-000000000601','America/Los_Angeles');

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES ('00000000-0000-4000-8000-000000000611','MRX Manual Project','00000000-0000-4000-8000-000000000602','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000621','authenticated','authenticated','mrx-manual-operations@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000622','authenticated','authenticated','mrx-manual-reader@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000623','authenticated','authenticated','mrx-manual-manager@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000621','mrx-manual-operations@test.invalid','MRX Operations Maintenance','operations_maintenance',false,'00000000-0000-4000-8000-000000000602'),
 ('00000000-0000-4000-8000-000000000622','mrx-manual-reader@test.invalid','MRX Meter Reader','meter_reader',false,'00000000-0000-4000-8000-000000000602'),
 ('00000000-0000-4000-8000-000000000623','mrx-manual-manager@test.invalid','MRX Project Manager','project_manager',false,'00000000-0000-4000-8000-000000000602');

INSERT INTO public.customers (id,project_id,customer_number,name_ar,customer_type,status,connection_date,household_members)
VALUES ('00000000-0000-4000-8000-000000000631','00000000-0000-4000-8000-000000000611','MRX-MC-631','MRX Manual Customer','residential','active','2026-01-01',4);

INSERT INTO public.meters (id,project_id,customer_id,meter_number,serial_number,meter_type,status,installation_date,last_reading)
VALUES ('00000000-0000-4000-8000-000000000641','00000000-0000-4000-8000-000000000611','00000000-0000-4000-8000-000000000631','MRX-MM-641','SERIAL-MRX-MM-641','mechanical','active','2026-01-01',100);

INSERT INTO public.tariffs (id,project_id,name_ar,customer_type,fixed_fee,effective_from,effective_to,is_active,version,reference_period_days,base_liters_per_person_per_day,base_price_per_m3)
VALUES ('00000000-0000-4000-8000-000000000651','00000000-0000-4000-8000-000000000611','MRX Manual Test Tariff','residential',0,'2026-01-01',NULL,true,1,30,50,0);

INSERT INTO public.tariff_tiers (id,tariff_id,from_m3,to_m3,price_per_m3)
VALUES ('00000000-0000-4000-8000-000000000652','00000000-0000-4000-8000-000000000651',0,NULL,1);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);
SELECT is(private.mizan_user_role(),'operations_maintenance'::text,'manual exception author is the approved operations_maintenance role');
SELECT is(private.mizan_has_permission('meter.capture'),false,'operations_maintenance does not receive routine meter.capture');
SELECT is(private.mizan_has_permission('meter.exception'),true,'operations_maintenance has explicit meter.exception authority');
SELECT is(private.mizan_has_permission('meter.quality.review'),false,'operations_maintenance cannot approve its own exception');
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000611'),true,'operations maintenance remains scoped to its active project');

SELECT is((
  public.mrx_capture_meter_reading(
    '00000000-0000-4000-8000-000000000641',123,'00000000-0000-4000-8000-000000000621','2026-10-19T06:30:00Z',
    'manual_exception',
    '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000661.jpg',
    NULL,NULL,NULL,NULL,NULL,NULL,
    'OCR unavailable; operator visually verified meter serial and display.',
    '00000000-0000-4000-8000-000000000661',NULL
  )
).client_capture_id,'00000000-0000-4000-8000-000000000661'::uuid,'authorized exception capture persists its stable client ID');

SELECT is((SELECT status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'exception'::text,'manual exception remains in exception state pending review');
SELECT is((SELECT quality_review_status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'pending'::text,'manual exception is automatically marked pending review');
SELECT is((SELECT business_date FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'2026-10-18'::date,'MRX uses configured tenant business date');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661')),0,'pending manual exception does not issue an invoice');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000641'),100::numeric,'pending manual exception does not advance meter baseline');
SELECT ok(EXISTS(
  SELECT 1 FROM public.meter_readings
  WHERE client_capture_id='00000000-0000-4000-8000-000000000661'
    AND reading_method='manual_exception'
    AND ai_extracted_value IS NULL AND ai_confidence IS NULL AND ai_model IS NULL
    AND image_url='00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000661.jpg'
    AND notes='OCR unavailable; operator visually verified meter serial and display.'
),'manual exception preserves evidence and reason without fabricated OCR metadata');
SELECT ok(EXISTS(
  SELECT 1 FROM public.audit_logs
  WHERE record_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661')
    AND action='MRX_CAPTURE' AND result='pending_quality_review'
),'manual exception audit records its pending-review state');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000623',true);
SELECT is(private.mizan_user_role(),'project_manager'::text,'reviewer is project_manager');
SELECT is(private.mizan_has_permission('meter.quality.review'),true,'project_manager has the dedicated quality review permission');
SELECT is(private.mizan_has_permission('meter.exception'),false,'project_manager does not receive exception-intake permission');

SELECT lives_ok($SELECT public.mrx_review_meter_reading(
  (SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),
  'confirmed',
  'Approved after evidence and meter identity review.'
)$,'project_manager confirms an exception after reviewing evidence');

SELECT is((SELECT status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'recorded'::text,'approved exception transitions to recorded');
SELECT is((SELECT quality_review_status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'confirmed'::text,'review decision remains confirmed after status transition');
SELECT is((SELECT quality_reviewed_by FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661'),'00000000-0000-4000-8000-000000000623'::uuid,'review records the actual project manager identity');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661')),1,'approval creates exactly one invoice tied to the reading');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000641'),123::numeric,'approval advances the meter baseline atomically');
SELECT ok(EXISTS(
  SELECT 1 FROM public.audit_logs
  WHERE record_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000661')
    AND action='MRX_QUALITY_REVIEW' AND user_id='00000000-0000-4000-8000-000000000623'
),'quality review audit records project manager identity');

SELECT ok(EXISTS(
  SELECT 1 FROM pg_policies
  WHERE schemaname='storage' AND tablename='objects'
    AND policyname='mizan_meter_readings_evidence_insert'
    AND with_check LIKE '%meter.exception%'
    AND with_check LIKE '%exceptions%'
),'Storage exception evidence upload is separately authorized by meter.exception and its dedicated path');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);
SELECT lives_ok($SELECT public.mrx_capture_meter_reading(
  '00000000-0000-4000-8000-000000000641',124,'00000000-0000-4000-8000-000000000621','2026-10-20T06:30:00Z',
  'manual_exception',
  '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000667.jpg',
  NULL,NULL,NULL,NULL,NULL,NULL,
  'Second exception submitted for manager rejection test.',
  '00000000-0000-4000-8000-000000000667',NULL
)$,'operations_maintenance can submit a second evidenced exception');
SELECT is((SELECT quality_review_status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667'),'pending'::text,'second exception awaits review');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667')),0,'second pending exception has no invoice');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000641'),123::numeric,'second pending exception does not alter approved meter baseline');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000623',true);
SELECT lives_ok($SELECT public.mrx_review_meter_reading(
  (SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667'),
  'rejected',
  'Rejected: evidence does not establish a valid meter exception.'
)$,'project_manager rejects an exception with a documented reason');
SELECT is((SELECT status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667'),'void'::text,'rejected exception is excluded from future consumption calculations');
SELECT is((SELECT quality_review_status FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667'),'rejected'::text,'rejection decision remains recorded');
SELECT is((SELECT count(*)::integer FROM public.invoices WHERE source_reading_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667')),0,'rejected exception never generates an invoice');
SELECT is((SELECT last_reading FROM public.meters WHERE id='00000000-0000-4000-8000-000000000641'),123::numeric,'rejection preserves the last approved meter baseline');
SELECT ok(EXISTS(
  SELECT 1 FROM public.audit_logs
  WHERE record_id=(SELECT id FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000000667')
    AND action='MRX_QUALITY_REVIEW' AND result='rejected'
),'rejection is written to the audit trail');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);
DO $$
DECLARE v_rejected boolean := false;
BEGIN
  BEGIN
    PERFORM public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000641',124,'00000000-0000-4000-8000-000000000621','2026-10-20T11:00:00Z',
      'manual_exception',NULL,NULL,NULL,NULL,NULL,NULL,NULL,
      'Evidence must not be omitted.','00000000-0000-4000-8000-000000000662',NULL
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='EXCEPTION_EVIDENCE_REQUIRED' THEN v_rejected:=true; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'MANUAL_EXCEPTION_WITHOUT_EVIDENCE_ACCEPTED'; END IF;
END $$;
SELECT ok(true,'server rejects manual exception captures without evidence');

DO $$
DECLARE v_rejected boolean := false;
BEGIN
  BEGIN
    PERFORM public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000641',125,'00000000-0000-4000-8000-000000000621','2026-10-20T12:00:00Z',
      'manual_exception',
      '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000664.jpg',
      NULL,NULL,NULL,125,99,'unverified-model',
      'Manual exception cannot carry fabricated OCR metadata.',
      '00000000-0000-4000-8000-000000000664','SERIAL-MRX-MM-641'
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='MANUAL_EXCEPTION_OCR_METADATA_FORBIDDEN' THEN v_rejected:=true; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'MANUAL_EXCEPTION_ACCEPTED_UNVERIFIED_OCR_METADATA'; END IF;
END $$;
SELECT ok(true,'server rejects fabricated OCR metadata on manual exception captures');

DO $$
DECLARE v_rejected boolean := false;
BEGIN
  BEGIN
    PERFORM public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000641',90,'00000000-0000-4000-8000-000000000621','2026-10-21T11:00:00Z',
      'manual_exception',
      '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000665.jpg',
      NULL,NULL,NULL,NULL,NULL,NULL,
      'A lower reading requires a separately approved meter conflict procedure.',
      '00000000-0000-4000-8000-000000000665',NULL
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='READING_DECREASE_REQUIRES_EXCEPTION' THEN v_rejected:=true; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'LOWER_READING_BYPASSED_CONFLICT_GUARD'; END IF;
END $$;
SELECT ok(true,'manual exception cannot bypass the decreasing-reading conflict guard');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000622',true);
DO $$
DECLARE v_rejected boolean := false;
BEGIN
  BEGIN
    PERFORM public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000641',124,'00000000-0000-4000-8000-000000000622','2026-10-21T12:00:00Z',
      'manual_exception',
      '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/exceptions/00000000-0000-4000-8000-000000000666.jpg',
      NULL,NULL,NULL,NULL,NULL,NULL,
      'Meter reader cannot submit an exception.','00000000-0000-4000-8000-000000000666',NULL
    );
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM='METER_EXCEPTION_FORBIDDEN' THEN v_rejected:=true; ELSE RAISE; END IF;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'METER_READER_BYPASSED_EXCEPTION_AUTHORITY'; END IF;
END $$;
SELECT ok(true,'meter_reader cannot submit manual exceptions');

SELECT * FROM finish();
ROLLBACK;

-- FIX-03: separate ordinary capture, exception intake, and manager review.
-- Pending quality/exception readings do not advance meter state or issue invoices.
-- All changes are transactional; production execution requires separate approval.
BEGIN;

INSERT INTO public.mizan_permissions(permission_code,name_ar,description_ar)
VALUES (
  'meter.quality.review',
  'مراجعة جودة قراءة العداد',
  'مراجعة واعتماد أو رفض قراءات العدادات التي تتطلب قراراً بشرياً موثقاً'
)
ON CONFLICT (permission_code) DO UPDATE
SET name_ar = EXCLUDED.name_ar,
    description_ar = EXCLUDED.description_ar;

INSERT INTO public.mizan_role_permissions(role_code,permission_code)
VALUES ('project_manager','meter.quality.review')
ON CONFLICT DO NOTHING;

DO $permission_guard$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.mizan_role_permissions
    WHERE permission_code = 'meter.quality.review'
      AND role_code <> 'project_manager'
  ) THEN
    RAISE EXCEPTION 'meter.quality.review is assigned outside the approved project_manager role';
  END IF;
END
$permission_guard$;

CREATE OR REPLACE FUNCTION private.mizan_assess_meter_reading_quality()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_history_count integer := 0;
  v_q1 numeric;
  v_q3 numeric;
  v_iqr numeric;
  v_upper_fence numeric;
  v_lower_fence numeric;
  v_flatline_count integer := 0;
  v_reasons text[] := array[]::text[];
  v_anomaly boolean := false;
BEGIN
  IF new.reading_method = 'photo' THEN
    IF new.ai_extracted_value IS NULL
       OR abs(new.reading_value - new.ai_extracted_value) > 0.01 THEN
      v_reasons := array_append(v_reasons, 'OCR_READING_MISMATCH');
    END IF;

    IF new.ai_confidence IS NULL OR new.ai_confidence < 70 THEN
      v_reasons := array_append(v_reasons, 'OCR_CONFIDENCE_LOW');
    END IF;
  ELSIF new.reading_method = 'manual_exception' THEN
    v_reasons := array_append(v_reasons, 'MANUAL_EXCEPTION_REQUIRES_REVIEW');
  END IF;

  IF coalesce(new.consumption, 0) < 0 THEN
    v_reasons := array_append(v_reasons, 'NEGATIVE_CONSUMPTION');
  END IF;

  SELECT
    count(*),
    percentile_cont(0.25) within group (order by x.consumption)::numeric,
    percentile_cont(0.75) within group (order by x.consumption)::numeric
  INTO v_history_count, v_q1, v_q3
  FROM (
    SELECT mr.consumption
    FROM public.meter_readings mr
    WHERE mr.meter_id = new.meter_id
      AND mr.project_id = new.project_id
      AND (tg_op = 'INSERT' OR mr.id <> new.id)
      AND mr.status NOT IN ('void','exception')
      AND mr.consumption IS NOT NULL
      AND mr.consumption >= 0
    ORDER BY mr.reading_date DESC, mr.created_at DESC, mr.id DESC
    LIMIT 24
  ) x;

  IF v_history_count >= 5 AND v_q1 IS NOT NULL AND v_q3 IS NOT NULL THEN
    v_iqr := greatest(v_q3 - v_q1, 0);
    v_upper_fence := v_q3 + (1.5 * v_iqr);
    v_lower_fence := greatest(v_q1 - (1.5 * v_iqr), 0);

    IF new.consumption > v_upper_fence THEN
      v_reasons := array_append(v_reasons, 'CONSUMPTION_HIGH_OUTLIER');
    ELSIF new.consumption < v_lower_fence THEN
      v_reasons := array_append(v_reasons, 'CONSUMPTION_LOW_OUTLIER');
    END IF;
  END IF;

  SELECT count(*)
    INTO v_flatline_count
  FROM (
    SELECT mr.consumption
    FROM public.meter_readings mr
    WHERE mr.meter_id = new.meter_id
      AND mr.project_id = new.project_id
      AND mr.status NOT IN ('void','exception')
      AND mr.reading_date < new.reading_date
    ORDER BY mr.reading_date DESC, mr.created_at DESC, mr.id DESC
    LIMIT 3
  ) x
  WHERE coalesce(x.consumption, 0) = 0;

  IF coalesce(new.consumption, 0) = 0 AND v_flatline_count = 3 THEN
    v_reasons := array_append(v_reasons, 'CONSUMPTION_FLATLINE');
  END IF;

  v_anomaly := cardinality(v_reasons) > 0;
  new.anomaly_flag := v_anomaly;
  new.anomaly_reason := CASE WHEN v_anomaly THEN array_to_string(v_reasons, ',') ELSE NULL END;

  new.reading_quality := jsonb_build_object(
    'engine_version', 'meter-reading-quality-v1',
    'evaluated_at', now(),
    'reading_method', new.reading_method,
    'ocr_confidence', new.ai_confidence,
    'ocr_value_matches_reading', CASE
      WHEN new.ai_extracted_value IS NULL THEN NULL
      ELSE abs(new.reading_value - new.ai_extracted_value) <= 0.01
    END,
    'previous_reading', new.previous_reading,
    'current_reading', new.reading_value,
    'consumption_m3', new.consumption,
    'history_count', v_history_count,
    'q1_consumption_m3', v_q1,
    'q3_consumption_m3', v_q3,
    'iqr_consumption_m3', v_iqr,
    'upper_fence_m3', v_upper_fence,
    'lower_fence_m3', v_lower_fence,
    'flatline_previous_zero_count', v_flatline_count,
    'anomaly', v_anomaly,
    'anomaly_reasons', to_jsonb(v_reasons)
  );

  RETURN new;
END;
$function$;

REVOKE ALL ON FUNCTION private.mizan_assess_meter_reading_quality() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.mizan_sync_meter_reading_quality_review_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    new.quality_review_status := CASE WHEN new.anomaly_flag THEN 'pending' ELSE 'not_required' END;
    new.quality_reviewed_by := NULL;
    new.quality_reviewed_at := NULL;
    new.quality_review_note := NULL;
    RETURN new;
  END IF;

  IF new.anomaly_flag THEN
    new.quality_review_status := 'pending';
    new.quality_reviewed_by := NULL;
    new.quality_reviewed_at := NULL;
    new.quality_review_note := NULL;
  ELSE
    new.quality_review_status := 'not_required';
    new.quality_reviewed_by := NULL;
    new.quality_reviewed_at := NULL;
    new.quality_review_note := NULL;
  END IF;

  RETURN new;
END;
$function$;

REVOKE ALL ON FUNCTION private.mizan_sync_meter_reading_quality_review_status() FROM PUBLIC, anon, authenticated;

-- Status transitions are workflow outcomes, not changes to source evidence.
-- They must not erase the review decision that authorized the transition.
DROP TRIGGER IF EXISTS trg_meter_reading_quality_review_status ON public.meter_readings;
CREATE TRIGGER trg_meter_reading_quality_review_status
BEFORE INSERT OR UPDATE OF anomaly_flag, reading_value, previous_reading, consumption,
  reading_method, ai_extracted_value, ai_confidence
ON public.meter_readings
FOR EACH ROW
EXECUTE FUNCTION private.mizan_sync_meter_reading_quality_review_status();

CREATE OR REPLACE FUNCTION public.mrx_capture_meter_reading(
  p_meter_id uuid,
  p_reading_value numeric,
  p_reading_date timestamptz DEFAULT NULL,
  p_reading_method text DEFAULT 'photo',
  p_image_url text DEFAULT NULL,
  p_gps_lat numeric DEFAULT NULL,
  p_gps_lng numeric DEFAULT NULL,
  p_gps_accuracy numeric DEFAULT NULL,
  p_ai_extracted_value numeric DEFAULT NULL,
  p_ai_confidence numeric DEFAULT NULL,
  p_ai_model text DEFAULT NULL,
  p_notes text DEFAULT NULL,
  p_client_capture_id uuid DEFAULT NULL,
  p_detected_meter_number text DEFAULT NULL
)
RETURNS public.meter_readings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_meter public.meters%rowtype;
  v_previous numeric;
  v_previous_date timestamptz;
  v_reading_date timestamptz;
  v_project_id uuid;
  v_customer_id uuid;
  v_reading public.meter_readings%rowtype;
  v_expected_serial text;
  v_detected_serial text;
  v_business_date date;
  v_timezone text;
  v_method text;
  v_path_parts text[];
  v_file_name text;
  v_pending_review boolean := false;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;
  IF p_reading_value IS NULL OR p_reading_value < 0 THEN
    RAISE EXCEPTION 'INVALID_READING_VALUE';
  END IF;
  IF p_client_capture_id IS NULL THEN
    RAISE EXCEPTION 'CAPTURE_ID_REQUIRED';
  END IF;

  v_method := lower(coalesce(p_reading_method,''));
  IF v_method NOT IN ('photo','manual_exception') THEN
    RAISE EXCEPTION 'INVALID_READING_METHOD';
  END IF;

  SELECT * INTO v_meter
  FROM public.meters
  WHERE id = p_meter_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_NOT_FOUND'; END IF;

  v_project_id := v_meter.project_id;
  v_customer_id := v_meter.customer_id;

  IF NOT private.mizan_can_access_project(v_project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;

  IF v_method = 'photo' AND NOT private.mizan_has_permission('meter.capture') THEN
    RAISE EXCEPTION 'METER_CAPTURE_FORBIDDEN' USING ERRCODE='42501';
  ELSIF v_method = 'manual_exception' AND NOT private.mizan_has_permission('meter.exception') THEN
    RAISE EXCEPTION 'METER_EXCEPTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  -- Resolve an already committed capture before mutable meter-state checks.
  IF p_client_capture_id IS NOT NULL THEN
    SELECT * INTO v_reading
    FROM public.meter_readings
    WHERE client_capture_id = p_client_capture_id
      AND meter_id = p_meter_id
    LIMIT 1;
    IF FOUND THEN RETURN v_reading; END IF;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.meter_readings mr
    WHERE mr.meter_id = p_meter_id
      AND mr.project_id = v_project_id
      AND mr.quality_review_status = 'pending'
      AND mr.status = 'exception'
  ) THEN
    RAISE EXCEPTION 'METER_QUALITY_REVIEW_PENDING';
  END IF;

  IF v_meter.status <> 'active' THEN RAISE EXCEPTION 'METER_NOT_ACTIVE'; END IF;
  IF v_customer_id IS NULL THEN RAISE EXCEPTION 'METER_CUSTOMER_REQUIRED'; END IF;

  SELECT coalesce(t.timezone, 'Asia/Aden')
    INTO v_timezone
  FROM public.projects p
  JOIN public.tenants t ON t.id = p.tenant_id
  WHERE p.id = v_project_id;
  v_timezone := coalesce(v_timezone, 'Asia/Aden');

  v_expected_serial := lower(regexp_replace(coalesce(v_meter.serial_number,''),'[^a-zA-Z0-9]+','','g'));
  v_detected_serial := lower(regexp_replace(coalesce(p_detected_meter_number,''),'[^a-zA-Z0-9]+','','g'));

  IF v_expected_serial = '' THEN RAISE EXCEPTION 'METER_SERIAL_REQUIRED'; END IF;

  v_reading_date := coalesce(p_reading_date, now());
  v_business_date := (v_reading_date AT TIME ZONE v_timezone)::date;

  IF EXISTS (
    SELECT 1 FROM public.meter_readings mr
    WHERE mr.meter_id = p_meter_id
      AND mr.business_date = v_business_date
      AND mr.status NOT IN ('void','exception')
  ) THEN
    RAISE EXCEPTION 'READING_ALREADY_EXISTS_FOR_DATE';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.customers c
    WHERE c.id = v_customer_id
      AND c.connection_date IS NOT NULL
      AND v_business_date < c.connection_date
  ) THEN
    RAISE EXCEPTION 'READING_BEFORE_SERVICE_START';
  END IF;

  IF v_meter.installation_date IS NOT NULL AND v_business_date < v_meter.installation_date THEN
    RAISE EXCEPTION 'READING_BEFORE_METER_INSTALLATION';
  END IF;

  SELECT mr.reading_value, mr.reading_date
    INTO v_previous, v_previous_date
  FROM public.meter_readings mr
  WHERE mr.meter_id = p_meter_id
    AND mr.reading_date <= v_reading_date
    AND mr.status NOT IN ('void','exception')
  ORDER BY mr.reading_date DESC, mr.created_at DESC
  LIMIT 1;

  v_previous := coalesce(v_previous, v_meter.last_reading, 0);

  -- A decreasing reading remains a hard conflict. manual_exception is not a
  -- bypass for meter reset, rollover, replacement, or financial correction.
  IF p_reading_value < v_previous THEN
    RAISE EXCEPTION 'READING_DECREASE_REQUIRES_EXCEPTION';
  END IF;

  IF p_ai_confidence IS NOT NULL AND (p_ai_confidence < 0 OR p_ai_confidence > 100) THEN
    RAISE EXCEPTION 'INVALID_AI_CONFIDENCE';
  END IF;

  IF v_method = 'photo' THEN
    IF p_image_url IS NULL OR p_ai_extracted_value IS NULL OR p_ai_confidence IS NULL OR p_ai_model IS NULL THEN
      RAISE EXCEPTION 'PHOTO_OCR_REQUIRED';
    END IF;
    IF p_ai_confidence < 70 THEN RAISE EXCEPTION 'OCR_CONFIDENCE_TOO_LOW'; END IF;
    IF abs(p_reading_value - p_ai_extracted_value) > 0.01 THEN
      RAISE EXCEPTION 'READING_MUST_MATCH_OCR';
    END IF;
    IF v_expected_serial <> v_detected_serial THEN
      RAISE EXCEPTION 'METER_IDENTITY_MISMATCH';
    END IF;
  ELSE
    IF nullif(trim(coalesce(p_notes,'')),'') IS NULL THEN
      RAISE EXCEPTION 'EXCEPTION_REASON_REQUIRED';
    END IF;
    IF nullif(trim(coalesce(p_image_url,'')),'') IS NULL THEN
      RAISE EXCEPTION 'EXCEPTION_EVIDENCE_REQUIRED';
    END IF;
    IF p_ai_extracted_value IS NOT NULL OR p_ai_confidence IS NOT NULL
       OR p_ai_model IS NOT NULL OR nullif(trim(coalesce(p_detected_meter_number,'')),'') IS NOT NULL THEN
      RAISE EXCEPTION 'MANUAL_EXCEPTION_OCR_METADATA_FORBIDDEN';
    END IF;
  END IF;

  v_path_parts := storage.foldername(p_image_url);
  v_file_name := split_part(p_image_url,'/',array_length(string_to_array(p_image_url,'/'),1));
  IF v_path_parts IS NULL
     OR v_path_parts[1] IS DISTINCT FROM v_project_id::text
     OR v_path_parts[2] IS DISTINCT FROM p_meter_id::text
     OR v_file_name !~ ('^' || p_client_capture_id::text || '[.](jpg|jpeg|png|webp)
  IF v_method = 'manual_exception' AND v_path_parts[3] IS DISTINCT FROM 'exceptions' THEN
    RAISE EXCEPTION 'MANUAL_EXCEPTION_EVIDENCE_PATH_INVALID';
  END IF;
  IF v_method = 'photo' AND v_path_parts[3] IS NOT NULL THEN
    RAISE EXCEPTION 'PHOTO_EVIDENCE_PATH_INVALID';
  END IF;

  INSERT INTO public.meter_readings(
    meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id
  )
  VALUES(
    p_meter_id,v_project_id,v_customer_id,p_reading_value,v_previous,p_reading_value-v_previous,
    v_reading_date,v_method,p_image_url,p_ai_extracted_value,p_ai_confidence,p_ai_model,p_detected_meter_number,
    'recorded',false,NULL,p_gps_lat,p_gps_lng,p_gps_accuracy,'synced',
    (SELECT p.full_name FROM public.profiles p WHERE p.id=(SELECT auth.uid())),
    p_notes,p_client_capture_id
  )
  RETURNING * INTO v_reading;

  v_pending_review := coalesce(v_reading.anomaly_flag,false);

  IF v_pending_review THEN
    UPDATE public.meter_readings
    SET status = 'exception'
    WHERE id = v_reading.id
    RETURNING * INTO v_reading;
  ELSE
    UPDATE public.meters
    SET last_reading = p_reading_value,
        last_reading_date = v_reading_date,
        updated_at = now()
    WHERE id = p_meter_id;

    PERFORM private.mizan_issue_invoice_for_reading(
      v_reading.id,
      CASE WHEN v_previous_date IS NOT NULL
        THEN (v_previous_date AT TIME ZONE v_timezone)::date
        ELSE NULL
      END,
      (v_reading_date AT TIME ZONE v_timezone)::date
    );
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,entity_type,entity_id,
    reason,result,before_data,after_data
  )
  VALUES(
    'meter_readings',v_reading.id,'MRX_CAPTURE',(SELECT auth.uid()),(SELECT auth.uid()),v_project_id,
    'meter_reading',v_reading.id,
    CASE WHEN v_method='manual_exception' THEN p_notes ELSE NULL END,
    CASE WHEN v_pending_review THEN 'pending_quality_review' ELSE 'recorded' END,
    jsonb_build_object('previous_reading',v_previous,'client_capture_id',p_client_capture_id),
    jsonb_build_object(
      'reading_value',p_reading_value,'reading_method',v_method,'reading_date',v_reading_date,
      'status',v_reading.status,'quality_review_status',v_reading.quality_review_status,
      'ai_confidence',p_ai_confidence,'ai_model',p_ai_model,
      'detected_serial_number',p_detected_meter_number,
      'gps_lat',p_gps_lat,'gps_lng',p_gps_lng,'gps_accuracy',p_gps_accuracy,
      'client_capture_id',p_client_capture_id
    )
  );

  RETURN v_reading;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading(
  p_reading_id uuid,
  p_decision text,
  p_note text DEFAULT NULL
)
RETURNS public.meter_readings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_reading public.meter_readings%rowtype;
  v_meter public.meters%rowtype;
  v_status text;
  v_uid uuid := (SELECT auth.uid());
  v_previous_review_status text;
  v_previous_reading_status text;
  v_existing_invoice boolean := false;
  v_timezone text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;

  v_status := lower(trim(coalesce(p_decision,'')));
  IF v_status NOT IN ('confirmed','rejected','waived') THEN
    RAISE EXCEPTION 'INVALID_QUALITY_REVIEW_DECISION';
  END IF;

  SELECT * INTO v_reading
  FROM public.meter_readings
  WHERE id = p_reading_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'READING_NOT_FOUND'; END IF;

  IF NOT private.mizan_can_access_project(v_reading.project_id)
     OR (NOT private.mizan_is_platform_admin()
         AND NOT private.mizan_has_permission('meter.quality.review')) THEN
    RAISE EXCEPTION 'METER_REVIEW_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF NOT v_reading.anomaly_flag OR v_reading.quality_review_status <> 'pending' THEN
    RAISE EXCEPTION 'READING_REVIEW_NOT_REQUIRED';
  END IF;

  IF nullif(trim(coalesce(p_note,'')),'') IS NULL THEN
    RAISE EXCEPTION 'QUALITY_REVIEW_NOTE_REQUIRED';
  END IF;

  SELECT EXISTS(
    SELECT 1 FROM public.invoices i WHERE i.source_reading_id = v_reading.id
  ) INTO v_existing_invoice;

  IF v_status = 'rejected' AND v_existing_invoice THEN
    RAISE EXCEPTION 'QUALITY_REVIEW_REJECTION_REQUIRES_FINANCIAL_ADJUSTMENT';
  END IF;

  v_previous_review_status := v_reading.quality_review_status;
  v_previous_reading_status := v_reading.status;

  IF v_status = 'rejected' THEN
    UPDATE public.meter_readings
    SET status = 'void',
        quality_review_status = 'rejected',
        quality_reviewed_by = v_uid,
        quality_reviewed_at = now(),
        quality_review_note = trim(p_note)
    WHERE id = v_reading.id
    RETURNING * INTO v_reading;
  ELSE
    IF NOT v_existing_invoice THEN
      SELECT * INTO v_meter
      FROM public.meters
      WHERE id = v_reading.meter_id
        AND project_id = v_reading.project_id
      FOR UPDATE;
      IF NOT FOUND OR v_meter.status <> 'active' THEN
        RAISE EXCEPTION 'METER_NOT_ACTIVE';
      END IF;

      IF v_meter.last_reading_date IS NOT NULL
         AND v_meter.last_reading_date > v_reading.reading_date THEN
        RAISE EXCEPTION 'METER_QUALITY_REVIEW_STALE_BASELINE';
      END IF;

      IF v_reading.reading_value < coalesce(v_meter.last_reading,0) THEN
        RAISE EXCEPTION 'READING_DECREASE_REQUIRES_SEPARATE_CONFLICT_RESOLUTION';
      END IF;

      SELECT coalesce(t.timezone,'Asia/Aden') INTO v_timezone
      FROM public.projects p
      JOIN public.tenants t ON t.id=p.tenant_id
      WHERE p.id=v_reading.project_id;
      v_timezone := coalesce(v_timezone,'Asia/Aden');

      UPDATE public.meter_readings
      SET status = 'recorded',
          quality_review_status = v_status,
          quality_reviewed_by = v_uid,
          quality_reviewed_at = now(),
          quality_review_note = trim(p_note)
      WHERE id = v_reading.id
      RETURNING * INTO v_reading;

      UPDATE public.meters
      SET last_reading = v_reading.reading_value,
          last_reading_date = v_reading.reading_date,
          updated_at = now()
      WHERE id = v_reading.meter_id;

      PERFORM private.mizan_issue_invoice_for_reading(
        v_reading.id,
        NULL,
        coalesce(v_reading.business_date,(v_reading.reading_date AT TIME ZONE v_timezone)::date)
      );
    ELSE
      -- Historical readings already billed before this workflow remain financially
      -- unchanged; this review records the decision but never creates a second invoice.
      UPDATE public.meter_readings
      SET quality_review_status = v_status,
          quality_reviewed_by = v_uid,
          quality_reviewed_at = now(),
          quality_review_note = trim(p_note)
      WHERE id = v_reading.id
      RETURNING * INTO v_reading;
    END IF;
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_readings',v_reading.id,'MRX_QUALITY_REVIEW',v_uid,v_uid,v_reading.project_id,
    'meter_reading',v_reading.id,trim(p_note),v_status,
    jsonb_build_object(
      'status',v_previous_reading_status,
      'quality_review_status',v_previous_review_status,
      'anomaly_flag',v_reading.anomaly_flag,
      'anomaly_reason',v_reading.anomaly_reason,
      'invoice_already_existed',v_existing_invoice
    ),
    jsonb_build_object(
      'status',v_reading.status,
      'quality_review_status',v_reading.quality_review_status,
      'quality_reviewed_by',v_uid,
      'quality_reviewed_at',v_reading.quality_reviewed_at,
      'quality_review_note',v_reading.quality_review_note
    )
  );

  RETURN v_reading;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.mrx_review_meter_reading(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_review_meter_reading(uuid,text,text) TO authenticated;

DROP POLICY IF EXISTS mizan_meter_readings_evidence_insert ON storage.objects;
CREATE POLICY mizan_meter_readings_evidence_insert
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'meter-readings'
  AND private.mizan_can_access_project(((storage.foldername(name))[1])::uuid)
  AND EXISTS (
    SELECT 1 FROM public.meters m
    WHERE m.id = ((storage.foldername(name))[2])::uuid
      AND m.project_id = ((storage.foldername(name))[1])::uuid
  )
  AND (
    (
      array_length(storage.foldername(name),1) = 3
      AND (storage.foldername(name))[3] = 'exceptions'
      AND private.mizan_has_permission('meter.exception')
    )
    OR (
      array_length(storage.foldername(name),1) = 2
      AND private.mizan_has_permission('meter.capture')
    )
  )
);

DO $verify$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.mizan_role_permissions
    WHERE role_code='project_manager' AND permission_code='meter.quality.review'
  ) THEN
    RAISE EXCEPTION 'project_manager quality review permission is missing';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.mizan_role_permissions
    WHERE permission_code='meter.quality.review' AND role_code<>'project_manager'
  ) THEN
    RAISE EXCEPTION 'quality review permission escaped project_manager role boundary';
  END IF;

  IF NOT has_function_privilege('authenticated','public.mrx_review_meter_reading(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_review_meter_reading(uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'quality review RPC execution boundary is invalid';
  END IF;
END
$verify$;

COMMIT;
) THEN
    RAISE EXCEPTION 'METER_EVIDENCE_PATH_INVALID';
  END IF;
  IF v_method = 'manual_exception' AND v_path_parts[3] IS DISTINCT FROM 'exceptions' THEN
    RAISE EXCEPTION 'MANUAL_EXCEPTION_EVIDENCE_PATH_INVALID';
  END IF;
  IF v_method = 'photo' AND v_path_parts[3] IS NOT NULL THEN
    RAISE EXCEPTION 'PHOTO_EVIDENCE_PATH_INVALID';
  END IF;

  INSERT INTO public.meter_readings(
    meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id
  )
  VALUES(
    p_meter_id,v_project_id,v_customer_id,p_reading_value,v_previous,p_reading_value-v_previous,
    v_reading_date,v_method,p_image_url,p_ai_extracted_value,p_ai_confidence,p_ai_model,p_detected_meter_number,
    'recorded',false,NULL,p_gps_lat,p_gps_lng,p_gps_accuracy,'synced',
    (SELECT p.full_name FROM public.profiles p WHERE p.id=(SELECT auth.uid())),
    p_notes,p_client_capture_id
  )
  RETURNING * INTO v_reading;

  v_pending_review := coalesce(v_reading.anomaly_flag,false);

  IF v_pending_review THEN
    UPDATE public.meter_readings
    SET status = 'exception'
    WHERE id = v_reading.id
    RETURNING * INTO v_reading;
  ELSE
    UPDATE public.meters
    SET last_reading = p_reading_value,
        last_reading_date = v_reading_date,
        updated_at = now()
    WHERE id = p_meter_id;

    PERFORM private.mizan_issue_invoice_for_reading(
      v_reading.id,
      CASE WHEN v_previous_date IS NOT NULL
        THEN (v_previous_date AT TIME ZONE v_timezone)::date
        ELSE NULL
      END,
      (v_reading_date AT TIME ZONE v_timezone)::date
    );
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,entity_type,entity_id,
    reason,result,before_data,after_data
  )
  VALUES(
    'meter_readings',v_reading.id,'MRX_CAPTURE',(SELECT auth.uid()),(SELECT auth.uid()),v_project_id,
    'meter_reading',v_reading.id,
    CASE WHEN v_method='manual_exception' THEN p_notes ELSE NULL END,
    CASE WHEN v_pending_review THEN 'pending_quality_review' ELSE 'recorded' END,
    jsonb_build_object('previous_reading',v_previous,'client_capture_id',p_client_capture_id),
    jsonb_build_object(
      'reading_value',p_reading_value,'reading_method',v_method,'reading_date',v_reading_date,
      'status',v_reading.status,'quality_review_status',v_reading.quality_review_status,
      'ai_confidence',p_ai_confidence,'ai_model',p_ai_model,
      'detected_serial_number',p_detected_meter_number,
      'gps_lat',p_gps_lat,'gps_lng',p_gps_lng,'gps_accuracy',p_gps_accuracy,
      'client_capture_id',p_client_capture_id
    )
  );

  RETURN v_reading;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading(
  p_reading_id uuid,
  p_decision text,
  p_note text DEFAULT NULL
)
RETURNS public.meter_readings
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_reading public.meter_readings%rowtype;
  v_meter public.meters%rowtype;
  v_status text;
  v_uid uuid := (SELECT auth.uid());
  v_previous_review_status text;
  v_previous_reading_status text;
  v_existing_invoice boolean := false;
  v_timezone text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;

  v_status := lower(trim(coalesce(p_decision,'')));
  IF v_status NOT IN ('confirmed','rejected','waived') THEN
    RAISE EXCEPTION 'INVALID_QUALITY_REVIEW_DECISION';
  END IF;

  SELECT * INTO v_reading
  FROM public.meter_readings
  WHERE id = p_reading_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'READING_NOT_FOUND'; END IF;

  IF NOT private.mizan_can_access_project(v_reading.project_id)
     OR (NOT private.mizan_is_platform_admin()
         AND NOT private.mizan_has_permission('meter.quality.review')) THEN
    RAISE EXCEPTION 'METER_REVIEW_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF NOT v_reading.anomaly_flag OR v_reading.quality_review_status <> 'pending' THEN
    RAISE EXCEPTION 'READING_REVIEW_NOT_REQUIRED';
  END IF;

  IF nullif(trim(coalesce(p_note,'')),'') IS NULL THEN
    RAISE EXCEPTION 'QUALITY_REVIEW_NOTE_REQUIRED';
  END IF;

  SELECT EXISTS(
    SELECT 1 FROM public.invoices i WHERE i.source_reading_id = v_reading.id
  ) INTO v_existing_invoice;

  IF v_status = 'rejected' AND v_existing_invoice THEN
    RAISE EXCEPTION 'QUALITY_REVIEW_REJECTION_REQUIRES_FINANCIAL_ADJUSTMENT';
  END IF;

  v_previous_review_status := v_reading.quality_review_status;
  v_previous_reading_status := v_reading.status;

  IF v_status = 'rejected' THEN
    UPDATE public.meter_readings
    SET status = 'void',
        quality_review_status = 'rejected',
        quality_reviewed_by = v_uid,
        quality_reviewed_at = now(),
        quality_review_note = trim(p_note)
    WHERE id = v_reading.id
    RETURNING * INTO v_reading;
  ELSE
    IF NOT v_existing_invoice THEN
      SELECT * INTO v_meter
      FROM public.meters
      WHERE id = v_reading.meter_id
        AND project_id = v_reading.project_id
      FOR UPDATE;
      IF NOT FOUND OR v_meter.status <> 'active' THEN
        RAISE EXCEPTION 'METER_NOT_ACTIVE';
      END IF;

      IF v_meter.last_reading_date IS NOT NULL
         AND v_meter.last_reading_date > v_reading.reading_date THEN
        RAISE EXCEPTION 'METER_QUALITY_REVIEW_STALE_BASELINE';
      END IF;

      IF v_reading.reading_value < coalesce(v_meter.last_reading,0) THEN
        RAISE EXCEPTION 'READING_DECREASE_REQUIRES_SEPARATE_CONFLICT_RESOLUTION';
      END IF;

      SELECT coalesce(t.timezone,'Asia/Aden') INTO v_timezone
      FROM public.projects p
      JOIN public.tenants t ON t.id=p.tenant_id
      WHERE p.id=v_reading.project_id;
      v_timezone := coalesce(v_timezone,'Asia/Aden');

      UPDATE public.meter_readings
      SET status = 'recorded',
          quality_review_status = v_status,
          quality_reviewed_by = v_uid,
          quality_reviewed_at = now(),
          quality_review_note = trim(p_note)
      WHERE id = v_reading.id
      RETURNING * INTO v_reading;

      UPDATE public.meters
      SET last_reading = v_reading.reading_value,
          last_reading_date = v_reading.reading_date,
          updated_at = now()
      WHERE id = v_reading.meter_id;

      PERFORM private.mizan_issue_invoice_for_reading(
        v_reading.id,
        NULL,
        coalesce(v_reading.business_date,(v_reading.reading_date AT TIME ZONE v_timezone)::date)
      );
    ELSE
      -- Historical readings already billed before this workflow remain financially
      -- unchanged; this review records the decision but never creates a second invoice.
      UPDATE public.meter_readings
      SET quality_review_status = v_status,
          quality_reviewed_by = v_uid,
          quality_reviewed_at = now(),
          quality_review_note = trim(p_note)
      WHERE id = v_reading.id
      RETURNING * INTO v_reading;
    END IF;
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_readings',v_reading.id,'MRX_QUALITY_REVIEW',v_uid,v_uid,v_reading.project_id,
    'meter_reading',v_reading.id,trim(p_note),v_status,
    jsonb_build_object(
      'status',v_previous_reading_status,
      'quality_review_status',v_previous_review_status,
      'anomaly_flag',v_reading.anomaly_flag,
      'anomaly_reason',v_reading.anomaly_reason,
      'invoice_already_existed',v_existing_invoice
    ),
    jsonb_build_object(
      'status',v_reading.status,
      'quality_review_status',v_reading.quality_review_status,
      'quality_reviewed_by',v_uid,
      'quality_reviewed_at',v_reading.quality_reviewed_at,
      'quality_review_note',v_reading.quality_review_note
    )
  );

  RETURN v_reading;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.mrx_review_meter_reading(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_review_meter_reading(uuid,text,text) TO authenticated;

DROP POLICY IF EXISTS mizan_meter_readings_evidence_insert ON storage.objects;
CREATE POLICY mizan_meter_readings_evidence_insert
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'meter-readings'
  AND private.mizan_can_access_project(((storage.foldername(name))[1])::uuid)
  AND (
    (
      (storage.foldername(name))[3] = 'exceptions'
      AND private.mizan_has_permission('meter.exception')
    )
    OR (
      (storage.foldername(name))[3] IS NULL
      AND private.mizan_has_permission('meter.capture')
    )
  )
);

DO $verify$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.mizan_role_permissions
    WHERE role_code='project_manager' AND permission_code='meter.quality.review'
  ) THEN
    RAISE EXCEPTION 'project_manager quality review permission is missing';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.mizan_role_permissions
    WHERE permission_code='meter.quality.review' AND role_code<>'project_manager'
  ) THEN
    RAISE EXCEPTION 'quality review permission escaped project_manager role boundary';
  END IF;

  IF NOT has_function_privilege('authenticated','public.mrx_review_meter_reading(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_review_meter_reading(uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'quality review RPC execution boundary is invalid';
  END IF;
END
$verify$;

COMMIT;

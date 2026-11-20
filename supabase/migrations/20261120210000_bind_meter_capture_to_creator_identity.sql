-- FIX-04: bind every queued meter capture to the authenticated creator.
-- Legacy RPC calls without creator identity fail closed; local legacy queue records
-- remain intact and are quarantined client-side rather than attributed to another user.
BEGIN;

ALTER TABLE public.meter_readings
  ADD COLUMN IF NOT EXISTS captured_by_user_id uuid REFERENCES auth.users(id);

CREATE INDEX IF NOT EXISTS idx_meter_readings_captured_by_user_id
  ON public.meter_readings(captured_by_user_id)
  WHERE captured_by_user_id IS NOT NULL;

COMMENT ON COLUMN public.meter_readings.captured_by_user_id IS
  'Authenticated user who originally captured the meter reading; NULL on legacy rows whose creator cannot be proven.';

CREATE OR REPLACE FUNCTION public.mrx_capture_meter_reading(
  p_meter_id uuid,
  p_reading_value numeric,
  p_capture_user_id uuid,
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
  v_uid uuid := (SELECT auth.uid());
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;
  IF p_capture_user_id IS NULL OR p_capture_user_id <> v_uid THEN
    RAISE EXCEPTION 'CAPTURE_CREATOR_MISMATCH' USING ERRCODE='42501';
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
    meter_id,project_id,customer_id,captured_by_user_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id
  )
  VALUES(
    p_meter_id,v_project_id,v_customer_id,v_uid,p_reading_value,v_previous,p_reading_value-v_previous,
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
      'client_capture_id',p_client_capture_id,'captured_by_user_id',v_uid
    )
  );

  RETURN v_reading;
END;
$function$;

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
AS $legacy$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;
  RAISE EXCEPTION 'CAPTURE_CREATOR_REQUIRED' USING ERRCODE='42501';
END;
$legacy$;

REVOKE ALL ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) TO authenticated;

REVOKE ALL ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) TO authenticated;

DO $verify$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='meter_readings'
      AND column_name='captured_by_user_id'
  ) THEN
    RAISE EXCEPTION 'captured_by_user_id column is missing';
  END IF;

  IF NOT has_function_privilege('authenticated',
      'public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)',
      'EXECUTE')
     OR has_function_privilege('anon',
      'public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)',
      'EXECUTE') THEN
    RAISE EXCEPTION 'identity-bound capture RPC execution boundary is invalid';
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
    meter_id,project_id,customer_id,captured_by_user_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id
  )
  VALUES(
    p_meter_id,v_project_id,v_customer_id,v_uid,p_reading_value,v_previous,p_reading_value-v_previous,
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
      'client_capture_id',p_client_capture_id,'captured_by_user_id',v_uid
    )
  );

  RETURN v_reading;
END;
$function$;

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
AS $legacy$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;
  RAISE EXCEPTION 'CAPTURE_CREATOR_REQUIRED' USING ERRCODE='42501';
END;
$legacy$;

REVOKE ALL ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) TO authenticated;

REVOKE ALL ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) TO authenticated;

DO $verify$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='meter_readings'
      AND column_name='captured_by_user_id'
  ) THEN
    RAISE EXCEPTION 'captured_by_user_id column is missing';
  END IF;

  IF NOT has_function_privilege('authenticated',
      'public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)',
      'EXECUTE')
     OR has_function_privilege('anon',
      'public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)',
      'EXECUTE') THEN
    RAISE EXCEPTION 'identity-bound capture RPC execution boundary is invalid';
  END IF;
END
$verify$;

COMMIT;

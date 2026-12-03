-- Server-authoritative capture time and explicit OCR/manual reading provenance.
-- Historical rows remain explicitly unclassified; no provenance is inferred retroactively.

ALTER TABLE public.water_production_readings
  ADD COLUMN IF NOT EXISTS client_captured_at timestamptz,
  ADD COLUMN IF NOT EXISTS ocr_reading_value numeric,
  ADD COLUMN IF NOT EXISTS reading_source text NOT NULL DEFAULT 'legacy_unclassified',
  ADD COLUMN IF NOT EXISTS manual_override boolean NOT NULL DEFAULT false;

ALTER TABLE public.water_production_readings
  ADD CONSTRAINT water_production_readings_reading_source_chk
  CHECK (reading_source IN ('ocr', 'manual', 'legacy_unclassified'));

ALTER TABLE public.water_production_readings
  ADD CONSTRAINT water_production_readings_provenance_consistency_chk
  CHECK (
    (reading_source = 'ocr' AND ocr_reading_value IS NOT NULL AND reading_value = ocr_reading_value AND manual_override = false)
    OR
    (reading_source = 'manual' AND ocr_reading_value IS NOT NULL AND reading_value IS DISTINCT FROM ocr_reading_value AND manual_override = true)
    OR
    (reading_source = 'legacy_unclassified' AND ocr_reading_value IS NULL AND manual_override = false)
  );

COMMENT ON COLUMN public.water_production_readings.captured_at IS
  'Authoritative server-side transaction timestamp for this capture; client timestamps are diagnostic only.';
COMMENT ON COLUMN public.water_production_readings.client_captured_at IS
  'Optional client device timestamp retained for diagnostics; never used as the authoritative capture time.';
COMMENT ON COLUMN public.water_production_readings.ocr_reading_value IS
  'Original numeric value extracted by OCR before any operator correction.';
COMMENT ON COLUMN public.water_production_readings.reading_source IS
  'ocr, manual, or legacy_unclassified; legacy rows are not retroactively assumed to be OCR.';
COMMENT ON COLUMN public.water_production_readings.manual_override IS
  'True only when the persisted reading differs from the original OCR value.';

DROP FUNCTION IF EXISTS public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text
);

CREATE FUNCTION public.mizan_capture_water_production_reading(
  p_production_meter_id uuid,
  p_reading_value numeric,
  p_captured_at timestamptz DEFAULT now(),
  p_capture_phase text DEFAULT 'check',
  p_image_url text DEFAULT NULL,
  p_gps_lat numeric DEFAULT NULL,
  p_gps_lng numeric DEFAULT NULL,
  p_gps_accuracy numeric DEFAULT NULL,
  p_notes text DEFAULT NULL,
  p_detected_serial_number text DEFAULT NULL,
  p_ai_confidence numeric DEFAULT NULL,
  p_ai_model text DEFAULT NULL,
  p_ocr_reading_value numeric
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_meter public.water_production_meters%ROWTYPE;
  v_id uuid;
  v_prefix text;
  v_expected_serial text;
  v_detected_serial text;
  v_reading_source text;
  v_manual_override boolean;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode = '42501'; END IF;
  IF NOT private.mizan_has_permission('water.production.capture') THEN
    RAISE EXCEPTION 'PRODUCTION_CAPTURE_FORBIDDEN' USING errcode = '42501';
  END IF;
  IF p_reading_value IS NULL OR p_reading_value < 0 THEN RAISE EXCEPTION 'READING_VALUE_INVALID' USING errcode = '22023'; END IF;
  IF p_ocr_reading_value IS NOT NULL AND p_ocr_reading_value < 0 THEN RAISE EXCEPTION 'PRODUCTION_OCR_READING_INVALID' USING errcode = '22023'; END IF;
  IF p_capture_phase NOT IN ('start', 'stop', 'check') THEN RAISE EXCEPTION 'CAPTURE_PHASE_INVALID' USING errcode = '22023'; END IF;

  SELECT * INTO v_meter FROM public.water_production_meters
  WHERE id = p_production_meter_id AND status = 'active';
  IF NOT FOUND THEN RAISE EXCEPTION 'PRODUCTION_METER_NOT_FOUND' USING errcode = '22023'; END IF;
  IF NOT private.mizan_can_access_project(v_meter.project_id) THEN RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING errcode = '42501'; END IF;
  IF nullif(trim(coalesce(p_image_url, '')), '') IS NULL THEN RAISE EXCEPTION 'PRODUCTION_EVIDENCE_IMAGE_REQUIRED' USING errcode = '22023'; END IF;
  IF nullif(trim(coalesce(v_meter.serial_number, '')), '') IS NULL THEN RAISE EXCEPTION 'PRODUCTION_METER_SERIAL_REQUIRED' USING errcode = '22023'; END IF;
  IF p_ai_confidence IS NULL OR p_ai_confidence < 70 OR p_ai_confidence > 100 THEN RAISE EXCEPTION 'PRODUCTION_OCR_CONFIDENCE_INVALID' USING errcode = '22023'; END IF;
  IF nullif(trim(coalesce(p_ai_model, '')), '') IS NULL THEN RAISE EXCEPTION 'PRODUCTION_OCR_MODEL_REQUIRED' USING errcode = '22023'; END IF;

  v_expected_serial := upper(regexp_replace(trim(v_meter.serial_number), '[^a-zA-Z0-9]+', '', 'g'));
  v_detected_serial := upper(regexp_replace(trim(coalesce(p_detected_serial_number, '')), '[^a-zA-Z0-9]+', '', 'g'));
  IF v_detected_serial = '' OR v_expected_serial <> v_detected_serial THEN
    RAISE EXCEPTION 'PRODUCTION_METER_IDENTITY_MISMATCH' USING errcode = '22023';
  END IF;

  v_prefix := v_meter.project_id::text || '/production/' || v_meter.id::text || '/';
  IF left(p_image_url, length(v_prefix)) <> v_prefix THEN RAISE EXCEPTION 'PRODUCTION_EVIDENCE_PATH_INVALID' USING errcode = '22023'; END IF;

  IF p_ocr_reading_value IS NULL THEN
    -- Compatibility path for pre-upgrade clients: retain an unknown provenance instead of falsely asserting OCR.
    v_manual_override := false;
    v_reading_source := 'legacy_unclassified';
  ELSE
    v_manual_override := p_reading_value IS DISTINCT FROM p_ocr_reading_value;
    v_reading_source := CASE WHEN v_manual_override THEN 'manual' ELSE 'ocr' END;
  END IF;

  INSERT INTO public.water_production_readings (
    project_id, production_meter_id, well_id, pump_id, reading_value,
    captured_at, client_captured_at, capture_phase, image_url,
    gps_lat, gps_lng, gps_accuracy, captured_by, notes,
    ai_detected_serial_number, ai_confidence, ai_model,
    ocr_reading_value, reading_source, manual_override
  )
  VALUES (
    v_meter.project_id, v_meter.id, v_meter.well_id, v_meter.pump_id, p_reading_value,
    transaction_timestamp(), p_captured_at, p_capture_phase, nullif(trim(p_image_url), ''),
    p_gps_lat, p_gps_lng, p_gps_accuracy, v_uid, nullif(trim(coalesce(p_notes, '')), ''),
    nullif(trim(coalesce(p_detected_serial_number, '')), ''), p_ai_confidence,
    nullif(trim(coalesce(p_ai_model, '')), ''),
    p_ocr_reading_value, v_reading_source, v_manual_override
  )
  RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text,numeric
) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text,numeric
) TO authenticated;


-- Preserve the exact 12-argument RPC identity for pre-upgrade clients.
-- NULL OCR is intentionally classified by the canonical routine as legacy_unclassified.
CREATE FUNCTION public.mizan_capture_water_production_reading(
  p_production_meter_id uuid,
  p_reading_value numeric,
  p_captured_at timestamptz DEFAULT now(),
  p_capture_phase text DEFAULT 'check',
  p_image_url text DEFAULT NULL,
  p_gps_lat numeric DEFAULT NULL,
  p_gps_lng numeric DEFAULT NULL,
  p_gps_accuracy numeric DEFAULT NULL,
  p_notes text DEFAULT NULL,
  p_detected_serial_number text DEFAULT NULL,
  p_ai_confidence numeric DEFAULT NULL,
  p_ai_model text DEFAULT NULL
)
RETURNS uuid
LANGUAGE sql
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT public.mizan_capture_water_production_reading(
    p_production_meter_id, p_reading_value, p_captured_at, p_capture_phase,
    p_image_url, p_gps_lat, p_gps_lng, p_gps_accuracy, p_notes,
    p_detected_serial_number, p_ai_confidence, p_ai_model, NULL::numeric
  );
$function$;

REVOKE EXECUTE ON FUNCTION public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text
) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text
) TO authenticated;

-- Keep the legacy timestamp arguments for RPC compatibility, but derive cycle times from server-stamped evidence.
CREATE OR REPLACE FUNCTION public.mizan_start_pump_operation_cycle(
  p_production_meter_id uuid, p_reading_id uuid,
  p_started_at timestamptz DEFAULT now(), p_notes text DEFAULT NULL
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_reading public.water_production_readings%ROWTYPE;
  v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode = '42501'; END IF;
  IF NOT private.mizan_has_permission('water.production.capture') THEN RAISE EXCEPTION 'PRODUCTION_CAPTURE_FORBIDDEN' USING errcode = '42501'; END IF;
  SELECT * INTO v_reading FROM public.water_production_readings
  WHERE id = p_reading_id AND production_meter_id = p_production_meter_id
    AND capture_phase = 'start' AND captured_by = v_uid AND status = 'pending';
  IF NOT FOUND THEN RAISE EXCEPTION 'START_READING_INVALID' USING errcode = '22023'; END IF;
  IF NOT private.mizan_can_access_project(v_reading.project_id) THEN RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING errcode = '42501'; END IF;
  IF EXISTS (SELECT 1 FROM public.pump_operation_cycles
    WHERE project_id = v_reading.project_id AND pump_id = v_reading.pump_id AND status = 'running') THEN
    RAISE EXCEPTION 'PUMP_ALREADY_RUNNING' USING errcode = '23505';
  END IF;
  INSERT INTO public.pump_operation_cycles (
    project_id, well_id, pump_id, production_meter_id, started_at, start_reading_id, started_by, notes
  ) VALUES (
    v_reading.project_id, v_reading.well_id, v_reading.pump_id,
    v_reading.production_meter_id, v_reading.captured_at, v_reading.id, v_uid, nullif(trim(p_notes), '')
  ) RETURNING id INTO v_id;
  RETURN v_id;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.mizan_start_pump_operation_cycle(uuid,uuid,timestamptz,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mizan_start_pump_operation_cycle(uuid,uuid,timestamptz,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_stop_pump_operation_cycle(
  p_cycle_id uuid, p_reading_id uuid,
  p_stopped_at timestamptz DEFAULT now(), p_notes text DEFAULT NULL
)
RETURNS numeric LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_cycle public.pump_operation_cycles%ROWTYPE;
  v_stop public.water_production_readings%ROWTYPE;
  v_start public.water_production_readings%ROWTYPE;
  v_production numeric;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode = '42501'; END IF;
  IF NOT private.mizan_has_permission('water.production.capture') THEN RAISE EXCEPTION 'PRODUCTION_CAPTURE_FORBIDDEN' USING errcode = '42501'; END IF;
  SELECT * INTO v_cycle FROM public.pump_operation_cycles WHERE id = p_cycle_id AND status = 'running' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'RUNNING_CYCLE_NOT_FOUND' USING errcode = '22023'; END IF;
  IF NOT private.mizan_can_access_project(v_cycle.project_id) THEN RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING errcode = '42501'; END IF;
  SELECT * INTO v_stop FROM public.water_production_readings
  WHERE id = p_reading_id AND production_meter_id = v_cycle.production_meter_id
    AND pump_id = v_cycle.pump_id AND capture_phase = 'stop'
    AND captured_by = v_uid AND status = 'pending';
  IF NOT FOUND THEN RAISE EXCEPTION 'STOP_READING_INVALID' USING errcode = '22023'; END IF;
  SELECT * INTO v_start FROM public.water_production_readings WHERE id = v_cycle.start_reading_id;
  IF v_stop.reading_value < v_start.reading_value THEN RAISE EXCEPTION 'METER_ROLLOVER_OR_INVALID_READING' USING errcode = '22023'; END IF;
  IF v_stop.captured_at < v_cycle.started_at THEN RAISE EXCEPTION 'STOP_TIME_INVALID' USING errcode = '22023'; END IF;
  v_production := v_stop.reading_value - v_start.reading_value;
  UPDATE public.pump_operation_cycles
  SET stopped_at = v_stop.captured_at, stop_reading_id = v_stop.id,
      production_m3 = v_production, status = 'completed', stopped_by = v_uid,
      notes = coalesce(nullif(trim(p_notes), ''), notes),
      updated_at = transaction_timestamp()
  WHERE id = v_cycle.id;
  UPDATE public.water_production_readings SET status = 'accepted' WHERE id IN (v_start.id, v_stop.id);
  RETURN v_production;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.mizan_stop_pump_operation_cycle(uuid,uuid,timestamptz,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mizan_stop_pump_operation_cycle(uuid,uuid,timestamptz,text) TO authenticated;

NOTIFY pgrst, 'reload schema';

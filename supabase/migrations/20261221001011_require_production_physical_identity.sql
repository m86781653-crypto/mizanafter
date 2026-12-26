-- Apply §5 identity verification to the unified production start/stop entry
-- point. Keep the existing receipt, locking, timestamp and accounting logic.
CREATE OR REPLACE FUNCTION public.mizan_production_evidence_identity(p_path text)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT o.id FROM storage.objects o
  WHERE o.bucket_id = 'meter-readings' AND o.name = p_path AND o.owner_id = auth.uid()::text
    AND cardinality(storage.foldername(o.name)) = 3
    AND (storage.foldername(o.name))[2] = 'production'
    AND private.mizan_can_access_project(private.mizan_evidence_project_id(o.name)) IS TRUE
    AND private.mizan_has_permission('water.production.capture') IS TRUE
$$;
REVOKE ALL ON FUNCTION public.mizan_production_evidence_identity(text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_production_evidence_identity(text) TO authenticated;

DROP POLICY IF EXISTS mizan_production_capture_immutable_update ON storage.objects;
CREATE POLICY mizan_production_capture_immutable_update ON storage.objects AS RESTRICTIVE
  FOR UPDATE TO authenticated USING (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 3
    OR (storage.foldername(name))[2] <> 'production'
  ) WITH CHECK (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 3
    OR (storage.foldername(name))[2] <> 'production'
  );
DROP POLICY IF EXISTS mizan_production_capture_immutable_delete ON storage.objects;
CREATE POLICY mizan_production_capture_immutable_delete ON storage.objects AS RESTRICTIVE
  FOR DELETE TO authenticated USING (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 3
    OR (storage.foldername(name))[2] <> 'production'
  );

CREATE OR REPLACE FUNCTION public.mizan_submit_verified_production_capture(
  p_envelope text, p_signature text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_envelope jsonb;
  r record;
  v_path text;
  v_serial text;
  v_observed text;
  v_receipt jsonb;
BEGIN
  v_envelope := private.mizan_verified_meter_envelope(p_envelope, p_signature, 'production');
  SELECT * INTO r FROM jsonb_to_record(v_envelope->'capture') AS req(
    capture_id uuid, project_id uuid, meter_id uuid, pump_id uuid, cycle_id uuid, phase text,
    reading_value numeric, captured_at timestamptz, extension text, detected_serial text,
    ai_confidence numeric, ai_model text, gps_lat numeric, gps_lng numeric, gps_accuracy numeric
  );
  IF private.mizan_has_permission('water.production.capture') IS NOT TRUE OR
    private.mizan_can_access_project(r.project_id) IS NOT TRUE
  THEN RAISE EXCEPTION 'PRODUCTION_CAPTURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  v_path := r.project_id || '/production/' || r.meter_id || '/' || r.capture_id || '.' || r.extension;
  PERFORM 1 FROM storage.objects o WHERE o.id = (v_envelope->>'object_id')::uuid
    AND o.bucket_id = 'meter-readings' AND o.name = v_path AND o.owner_id = v_actor::text FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'PRODUCTION_EVIDENCE_OBJECT_CHANGED' USING ERRCODE = '42501'; END IF;

  SELECT upper(regexp_replace(m.serial_number, '[^A-Za-z0-9]+', '', 'g')) INTO v_serial
  FROM public.water_production_meters m
  WHERE m.id = r.meter_id AND m.project_id = r.project_id AND m.pump_id = r.pump_id
  FOR SHARE;
  v_observed := v_envelope->>'serial';
  IF v_serial IS NULL OR v_serial = '' OR v_observed IS DISTINCT FROM v_serial OR
    upper(regexp_replace(coalesce(r.detected_serial, ''), '[^A-Za-z0-9]+', '', 'g')) <> v_serial
  THEN RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', r.capture_id); END IF;

  v_receipt := public.mizan_submit_production_capture_v2(
    r.capture_id, r.project_id, r.meter_id, r.pump_id, r.cycle_id, r.phase, r.reading_value, r.captured_at,
    v_path, v_envelope->>'evidence_sha256', r.detected_serial, r.ai_confidence, r.ai_model,
    r.gps_lat, r.gps_lng, r.gps_accuracy);
  RETURN v_receipt || jsonb_build_object('capture_id', r.capture_id, 'project_id', r.project_id,
    'meter_id', r.meter_id, 'evidence_sha256', v_envelope->>'evidence_sha256');
END $$;
REVOKE ALL ON FUNCTION public.mizan_submit_verified_production_capture(text,text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_submit_verified_production_capture(text,text) TO authenticated;

REVOKE ALL ON FUNCTION public.mizan_submit_production_capture_v2(
  uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric
) FROM PUBLIC, anon, authenticated, service_role;
-- Interruption routines still call the preserved internal capture definition.
-- Their verified entry point is installed by the following migration.
DO $$
DECLARE f record;
BEGIN
  FOR f IN SELECT p.oid::regprocedure AS signature
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prokind = 'f' AND p.proname IN (
      'mizan_capture_water_production_reading', 'mizan_start_pump_operation_cycle', 'mizan_stop_pump_operation_cycle'
    )
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f.signature);
  END LOOP;
END $$;
REVOKE INSERT ON public.water_production_readings, public.pump_operation_cycles FROM PUBLIC, anon, authenticated;

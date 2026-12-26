-- §5 Delivery Contract: OCR-derived reading; product reference lines 118,137,417.
-- Signed observation originates only in the worker reading the evidence bytes.
-- No new exposed RPC, no legacy acceptance definition changed.
CREATE OR REPLACE FUNCTION private.mizan_verified_numeric_matches(p_envelope jsonb, p_reading numeric)
RETURNS boolean LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
DECLARE observed text := p_envelope->>'observed_reading';
BEGIN
  IF jsonb_typeof(p_envelope->'observed_reading') IS DISTINCT FROM 'string'
    OR observed IS NULL OR observed !~ '^[0-9]{1,15}([.][0-9]{1,6})?$'
    OR p_reading IS NULL
  THEN RETURN false; END IF;
  RETURN observed::numeric = p_reading;
END $$;
REVOKE ALL ON FUNCTION private.mizan_verified_numeric_matches(jsonb,numeric) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.mizan_accept_verified_subscriber_capture(
  p_envelope text, p_signature text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_envelope jsonb;
  v_capture jsonb;
  v_receipt_key text;
  v_object_id uuid;
  v_digest text;
  v_observed text;
  v_serial text;
  v_meter public.meters%ROWTYPE;
  v_customer public.customers%ROWTYPE;
  v_project uuid;
  v_meter_id uuid;
  v_customer_id uuid;
  v_capture_id uuid;
  v_path text;
  v_requires_reconciliation boolean;
BEGIN
  v_envelope := private.mizan_verified_meter_envelope(p_envelope, p_signature, 'subscriber');
  v_capture := v_envelope->'capture';
  v_project := (v_capture->>'project_id')::uuid;
  v_meter_id := (v_capture->>'meter_id')::uuid;
  v_customer_id := (v_capture->>'customer_id')::uuid;
  v_capture_id := (v_capture->>'capture_id')::uuid;
  v_object_id := (v_envelope->>'object_id')::uuid;
  v_digest := v_envelope->>'evidence_sha256';
  v_observed := v_envelope->>'serial';

  IF private.mizan_has_permission('meter.capture') IS NOT TRUE
    OR private.mizan_can_write_project(v_project, 'meter_readings', 'insert') IS NOT TRUE
    OR (v_capture->>'reading_method' = 'manual_exception' AND private.mizan_has_permission('meter.exception') IS NOT TRUE)
  THEN RAISE EXCEPTION 'METER_CAPTURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  -- Serialize with the previous implementation in the same order: object,
  -- project, capture, meter, customer. Hold these locks until acceptance.
  v_path := v_project || '/' || v_meter_id || '/' || v_capture_id || '.' || (v_capture->>'extension');
  PERFORM 1 FROM storage.objects o WHERE o.id = v_object_id AND o.bucket_id = 'meter-readings'
    AND o.name = v_path AND o.owner_id = v_actor::text FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SUBSCRIBER_EVIDENCE_CHANGED' USING ERRCODE = '42501'; END IF;
  PERFORM 1 FROM public.projects WHERE id = v_project FOR SHARE;
  PERFORM pg_advisory_xact_lock(hashtextextended('mizan-subscriber:' || v_capture_id, 0));
  SELECT * INTO v_meter FROM public.meters WHERE id = v_meter_id AND project_id = v_project FOR UPDATE;
  SELECT * INTO v_customer FROM public.customers WHERE id = v_customer_id AND project_id = v_project FOR SHARE;

  v_requires_reconciliation := v_meter.id IS NULL OR v_customer.id IS NULL
    OR v_meter.customer_id IS DISTINCT FROM v_customer_id
    OR v_meter.status IS DISTINCT FROM 'active' OR v_customer.status IS DISTINCT FROM 'active'
    OR v_meter.subscriber_capture_revision IS DISTINCT FROM (v_capture->>'meter_revision')::uuid
    OR v_customer.subscriber_capture_revision IS DISTINCT FROM (v_capture->>'customer_revision')::uuid;
  v_serial := upper(regexp_replace(coalesce(v_meter.serial_number, ''), '[^A-Za-z0-9]+', '', 'g'));
  -- NULL statuses are indeterminate and the internal legacy comparison can
  -- treat them differently from a known non-active state.
  IF (v_meter.id IS NOT NULL AND v_meter.status IS NULL)
    OR (v_customer.id IS NOT NULL AND v_customer.status IS NULL)
  THEN RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', v_capture_id,
    'reason', 'ASSOCIATION_STATUS_UNVERIFIED'); END IF;

  -- A historical accepted receipt never permits acknowledgement of unverified
  -- physical identity. Only newly discovered association conflicts may skip OCR.
  IF (NOT v_requires_reconciliation OR EXISTS (
    SELECT 1 FROM private.mizan_subscriber_capture_receipts r
    WHERE r.capture_id = v_capture_id AND r.receipt->>'status' = 'accepted'
  )) AND (
    v_serial = '' OR v_observed IS DISTINCT FROM v_serial OR
    (v_capture->>'reading_method' = 'photo' AND
      upper(regexp_replace(coalesce(v_capture->>'detected_serial', ''), '[^A-Za-z0-9]+', '', 'g')) <> v_serial)
  ) THEN
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', v_capture_id,
      'reason', CASE WHEN v_observed IS NULL THEN 'PHYSICAL_IDENTITY_UNREADABLE' ELSE 'PHYSICAL_IDENTITY_MISMATCH' END);
  END IF;

  -- Photo values must match an independent observation of the immutable bytes.
  -- Existing authorized manual exceptions and association review remain governed.
  IF (NOT v_requires_reconciliation OR EXISTS (
    SELECT 1 FROM private.mizan_subscriber_capture_receipts r
    WHERE r.capture_id = v_capture_id AND r.receipt->>'status' = 'accepted'
  )) AND v_capture->>'reading_method' = 'photo'
    AND (NOT private.mizan_verified_numeric_matches(v_envelope, (v_capture->>'reading_value')::numeric)
      OR NOT private.mizan_verified_numeric_matches(v_envelope, (v_capture->>'ai_extracted_value')::numeric))
  THEN RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', v_capture_id,
    'reason', 'NUMERIC_READING_UNVERIFIED'); END IF;

  SELECT decrypted_secret INTO v_receipt_key FROM vault.decrypted_secrets WHERE name = 'mizan_subscriber_evidence_hmac';
  IF v_receipt_key IS NULL OR v_receipt_key !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'SUBSCRIBER_VERIFIER_UNAVAILABLE' USING ERRCODE = '55000'; END IF;
  RETURN public.mizan_accept_subscriber_capture(v_capture, v_object_id, v_digest, encode(extensions.hmac(
    convert_to('mizan-subscriber-v1|' || v_actor || '|' || v_object_id || '|' || v_path || '|' || v_digest, 'UTF8'),
    decode(v_receipt_key, 'hex'), 'sha256'), 'hex'));
END $$;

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

  IF NOT private.mizan_verified_numeric_matches(v_envelope, r.reading_value) THEN
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', r.capture_id,
      'reason', 'NUMERIC_READING_UNVERIFIED');
  END IF;

  v_receipt := public.mizan_submit_production_capture_v2(
    r.capture_id, r.project_id, r.meter_id, r.pump_id, r.cycle_id, r.phase, r.reading_value, r.captured_at,
    v_path, v_envelope->>'evidence_sha256', r.detected_serial, r.ai_confidence, r.ai_model,
    r.gps_lat, r.gps_lng, r.gps_accuracy);
  RETURN v_receipt || jsonb_build_object('capture_id', r.capture_id, 'project_id', r.project_id,
    'meter_id', r.meter_id, 'evidence_sha256', v_envelope->>'evidence_sha256');
END $$;

CREATE OR REPLACE FUNCTION public.mizan_finalize_verified_interruption_evidence(
  p_envelope text, p_signature text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_envelope jsonb;
  v_intent_id uuid;
  v_interruption_id uuid;
  v_intent public.interruption_evidence_upload_intents%ROWTYPE;
  v_serial text;
  v_observed text;
  v_digest text;
  v_receipt jsonb;
BEGIN
  v_envelope := private.mizan_verified_meter_envelope(p_envelope, p_signature, 'interruption');
  v_intent_id := (v_envelope->'capture'->>'intent_id')::uuid;
  v_digest := v_envelope->>'evidence_sha256';
  IF v_digest IS NULL OR v_digest !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'INTERRUPTION_EVIDENCE_UNVERIFIED' USING ERRCODE = '42501'; END IF;

  SELECT interruption_id INTO v_interruption_id FROM public.interruption_evidence_upload_intents
    WHERE id = v_intent_id AND actor_user_id = v_actor;
  IF NOT FOUND THEN RAISE EXCEPTION 'INTERRUPTION_EVIDENCE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  -- Match the internal finalizer and cleanup lock order.
  PERFORM 1 FROM public.service_interruptions WHERE id = v_interruption_id FOR UPDATE;
  SELECT * INTO v_intent FROM public.interruption_evidence_upload_intents WHERE id = v_intent_id FOR UPDATE;
  IF NOT FOUND OR v_intent.actor_user_id IS DISTINCT FROM v_actor OR
    private.mizan_can_access_project(v_intent.project_id) IS NOT TRUE OR
    private.mizan_has_permission('maintenance.execute') IS NOT TRUE OR
    private.mizan_has_permission('water.production.capture') IS NOT TRUE
  THEN RAISE EXCEPTION 'INTERRUPTION_EVIDENCE_FORBIDDEN' USING ERRCODE = '42501'; END IF;
  PERFORM 1 FROM storage.objects o WHERE o.id = (v_envelope->>'object_id')::uuid
    AND o.bucket_id = 'meter-readings' AND o.name = v_intent.object_path
    AND o.owner_id = v_actor::text FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'INTERRUPTION_EVIDENCE_OBJECT_CHANGED' USING ERRCODE = '42501'; END IF;

  SELECT upper(regexp_replace(m.serial_number, '[^A-Za-z0-9]+', '', 'g')) INTO v_serial
    FROM public.water_production_meters m
    WHERE m.id = v_intent.production_meter_id AND m.project_id = v_intent.project_id FOR SHARE;
  v_observed := v_envelope->>'serial';
  IF v_serial IS NULL OR v_serial = '' OR v_observed IS DISTINCT FROM v_serial OR
    upper(regexp_replace(coalesce(v_intent.detected_serial_number, ''), '[^A-Za-z0-9]+', '', 'g')) <> v_serial
  THEN
    INSERT INTO private.mizan_interruption_identity_conflicts (intent_id, object_path, evidence_sha256)
    VALUES (v_intent_id, v_intent.object_path, v_digest)
    ON CONFLICT (intent_id) DO NOTHING;
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'intent_id', v_intent_id);
  END IF;

  IF NOT private.mizan_verified_numeric_matches(v_envelope, v_intent.reading_value) THEN
    INSERT INTO private.mizan_interruption_identity_conflicts (intent_id, object_path, evidence_sha256)
    VALUES (v_intent_id, v_intent.object_path, v_digest)
    ON CONFLICT (intent_id) DO NOTHING;
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'intent_id', v_intent_id,
      'reason', 'NUMERIC_READING_UNVERIFIED');
  END IF;

  IF private.mizan_interruption_identity_conflict_exists(v_intent.object_path) THEN
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'intent_id', v_intent_id);
  END IF;
  v_receipt := public.mizan_finalize_interruption_evidence_upload_intent(v_intent_id);
  RETURN v_receipt || jsonb_build_object('evidence_sha256', v_digest);
END $$;

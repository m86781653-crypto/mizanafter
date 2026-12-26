-- Delivery Contract §5. The original acceptance function is an internal
-- transaction implementation. Only the full, short-lived OCR envelope may
-- enter it from the API. Neither legacy function definition is changed.
CREATE OR REPLACE FUNCTION private.mizan_verified_meter_envelope(
  p_envelope text, p_signature text, p_kind text
) RETURNS jsonb LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_envelope jsonb;
  v_key_id text;
  v_key text;
  v_expected bytea;
  v_compare_key bytea := extensions.gen_random_bytes(32);
  v_issued numeric;
  v_now numeric;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501'; END IF;
  IF p_envelope IS NULL OR octet_length(p_envelope) > 20000 OR
    p_signature IS NULL OR p_signature !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID' USING ERRCODE = '42501'; END IF;

  v_envelope := p_envelope::jsonb;
  v_key_id := v_envelope->>'key_id';
  IF v_envelope->>'version' IS DISTINCT FROM '2' OR
    v_envelope->>'actor_id' IS DISTINCT FROM v_actor::text OR
    v_envelope->>'kind' IS DISTINCT FROM p_kind OR
    v_key_id IS NULL OR v_key_id !~ '^[a-z0-9_]{1,24}$'
  THEN RAISE EXCEPTION 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID' USING ERRCODE = '42501'; END IF;
  SELECT decrypted_secret INTO v_key FROM vault.decrypted_secrets
    WHERE name = 'mizan_meter_identity_' || v_key_id;
  IF v_key IS NULL OR v_key !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID' USING ERRCODE = '42501'; END IF;
  v_expected := extensions.hmac(
    convert_to('mizan-meter-identity-v2|' || p_envelope, 'UTF8'), decode(v_key, 'hex'), 'sha256');
  IF extensions.hmac(v_expected, v_compare_key, 'sha256') <>
    extensions.hmac(decode(p_signature, 'hex'), v_compare_key, 'sha256')
  THEN RAISE EXCEPTION 'SUBSCRIBER_IDENTITY_ATTESTATION_INVALID' USING ERRCODE = '42501'; END IF;

  v_issued := (v_envelope->>'issued_at')::numeric;
  v_now := extract(epoch FROM clock_timestamp());
  IF v_issued IS NULL OR v_issued < v_now - 120 OR v_issued > v_now + 15
  THEN RAISE EXCEPTION 'SUBSCRIBER_IDENTITY_ATTESTATION_EXPIRED' USING ERRCODE = '42501'; END IF;

  RETURN v_envelope;
END $$;
REVOKE ALL ON FUNCTION private.mizan_verified_meter_envelope(text,text,text) FROM PUBLIC, anon, authenticated, service_role;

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

  SELECT decrypted_secret INTO v_receipt_key FROM vault.decrypted_secrets WHERE name = 'mizan_subscriber_evidence_hmac';
  IF v_receipt_key IS NULL OR v_receipt_key !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'SUBSCRIBER_VERIFIER_UNAVAILABLE' USING ERRCODE = '55000'; END IF;
  RETURN public.mizan_accept_subscriber_capture(v_capture, v_object_id, v_digest, encode(extensions.hmac(
    convert_to('mizan-subscriber-v1|' || v_actor || '|' || v_object_id || '|' || v_path || '|' || v_digest, 'UTF8'),
    decode(v_receipt_key, 'hex'), 'sha256'), 'hex'));
END $$;

REVOKE ALL ON FUNCTION public.mizan_accept_subscriber_capture(jsonb,uuid,text,text)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.mizan_accept_verified_subscriber_capture(text,text)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_accept_verified_subscriber_capture(text,text) TO authenticated;

-- OD-01 and OD-02. New captures carry server-issued association revisions.
-- Existing queue entries without these revisions enter reconciliation.
ALTER TABLE public.meters ADD COLUMN IF NOT EXISTS subscriber_capture_revision uuid
  NOT NULL DEFAULT '00000000-0000-0000-0000-000000000000';
ALTER TABLE public.customers ADD COLUMN IF NOT EXISTS subscriber_capture_revision uuid
  NOT NULL DEFAULT '00000000-0000-0000-0000-000000000000';

CREATE OR REPLACE FUNCTION private.mizan_meter_capture_revision()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.subscriber_capture_revision := gen_random_uuid();
  ELSIF ROW(NEW.project_id, NEW.customer_id, NEW.status, NEW.serial_number, NEW.installation_date)
    IS DISTINCT FROM ROW(OLD.project_id, OLD.customer_id, OLD.status, OLD.serial_number, OLD.installation_date) THEN
    NEW.subscriber_capture_revision := gen_random_uuid();
  ELSE
    NEW.subscriber_capture_revision := OLD.subscriber_capture_revision;
  END IF;
  RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION private.mizan_customer_capture_revision()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.subscriber_capture_revision := gen_random_uuid();
  ELSIF ROW(NEW.project_id, NEW.status, NEW.connection_date)
    IS DISTINCT FROM ROW(OLD.project_id, OLD.status, OLD.connection_date) THEN
    NEW.subscriber_capture_revision := gen_random_uuid();
  ELSE
    NEW.subscriber_capture_revision := OLD.subscriber_capture_revision;
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.mizan_meter_capture_revision(), private.mizan_customer_capture_revision()
  FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS mizan_meter_capture_revision ON public.meters;
CREATE TRIGGER mizan_meter_capture_revision BEFORE INSERT OR UPDATE ON public.meters
  FOR EACH ROW EXECUTE FUNCTION private.mizan_meter_capture_revision();
DROP TRIGGER IF EXISTS mizan_customer_capture_revision ON public.customers;
CREATE TRIGGER mizan_customer_capture_revision BEFORE INSERT OR UPDATE ON public.customers
  FOR EACH ROW EXECUTE FUNCTION private.mizan_customer_capture_revision();

-- A subscriber object may be created once. The separate production and
-- interruption namespaces retain their existing lifecycle controls.
DROP POLICY IF EXISTS mizan_subscriber_evidence_immutable_update ON storage.objects;
CREATE POLICY mizan_subscriber_evidence_immutable_update ON storage.objects AS RESTRICTIVE
  FOR UPDATE TO authenticated USING (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 2
    OR (storage.foldername(name))[2] !~* '^[0-9a-f-]{36}$'
  ) WITH CHECK (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 2
    OR (storage.foldername(name))[2] !~* '^[0-9a-f-]{36}$'
  );
DROP POLICY IF EXISTS mizan_subscriber_evidence_immutable_delete ON storage.objects;
CREATE POLICY mizan_subscriber_evidence_immutable_delete ON storage.objects AS RESTRICTIVE
  FOR DELETE TO authenticated USING (
    bucket_id <> 'meter-readings' OR cardinality(storage.foldername(name)) <> 2
    OR (storage.foldername(name))[2] !~* '^[0-9a-f-]{36}$'
  );

CREATE TABLE IF NOT EXISTS private.mizan_subscriber_capture_receipts (
  capture_id uuid PRIMARY KEY,
  actor_id uuid NOT NULL,
  tenant_id uuid NOT NULL,
  project_id uuid NOT NULL,
  meter_id uuid NOT NULL,
  evidence_object_id uuid NOT NULL,
  request jsonb NOT NULL,
  receipt jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE private.mizan_subscriber_capture_receipts ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS mizan_subscriber_conflicts_project_idx
  ON private.mizan_subscriber_capture_receipts (project_id, capture_id)
  WHERE receipt->>'status' = 'conflict_requires_review';
REVOKE ALL ON private.mizan_subscriber_capture_receipts FROM PUBLIC, anon, authenticated;

-- The verifier takes the object identity before downloading. Only the
-- uploading actor can obtain this identity through this function.
CREATE OR REPLACE FUNCTION public.mizan_subscriber_evidence_identity(p_path text)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT o.id FROM storage.objects o
  WHERE o.bucket_id = 'meter-readings' AND o.name = p_path AND o.owner_id = auth.uid()::text
    AND cardinality(storage.foldername(o.name)) = 2
    AND (storage.foldername(o.name))[2] ~* '^[0-9a-f-]{36}$'
    AND private.mizan_can_write_project(private.mizan_evidence_project_id(o.name), 'meter_readings', 'insert')
    AND private.mizan_has_permission('meter.capture')
$$;
REVOKE ALL ON FUNCTION public.mizan_subscriber_evidence_identity(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mizan_subscriber_evidence_identity(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_accept_subscriber_capture(
  p_capture jsonb, p_object_id uuid, p_digest text, p_signature text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_request record;
  v_meter public.meters%ROWTYPE;
  v_customer public.customers%ROWTYPE;
  v_tenant uuid;
  v_secret text;
  v_path text;
  v_semantic jsonb;
  v_result jsonb;
  v_previous private.mizan_subscriber_capture_receipts%ROWTYPE;
  v_reading public.meter_readings%ROWTYPE;
  v_expected bytea;
  v_compare_key bytea := extensions.gen_random_bytes(32);
  v_reason text;
BEGIN
  IF v_actor IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501'; END IF;
  SELECT * INTO v_request FROM jsonb_to_record(p_capture) AS req(
    capture_id uuid, project_id uuid, meter_id uuid, customer_id uuid,
    meter_revision uuid, customer_revision uuid, extension text,
    reading_value numeric, reading_date timestamptz, reading_method text,
    gps_lat numeric, gps_lng numeric, gps_accuracy numeric,
    ai_extracted_value numeric, ai_confidence numeric, ai_model text,
    notes text, detected_serial text
  );

  IF v_request.capture_id IS NULL OR v_request.meter_id IS NULL OR v_request.project_id IS NULL
    OR v_request.reading_date IS NULL OR NOT isfinite(v_request.reading_date)
    OR v_request.reading_value IS NULL OR v_request.reading_value < 0 OR v_request.reading_value >= 'Infinity'::numeric
    OR v_request.extension IS NULL OR v_request.extension NOT IN ('jpg', 'png', 'webp')
    OR v_request.reading_method IS NULL OR v_request.reading_method NOT IN ('photo', 'manual_exception')
    OR p_object_id IS NULL OR p_digest IS NULL OR p_digest !~ '^[0-9a-f]{64}$'
    OR p_signature IS NULL OR p_signature !~ '^[0-9a-f]{64}$'
  THEN RAISE EXCEPTION 'INVALID_SUBSCRIBER_CAPTURE' USING ERRCODE = '22023'; END IF;

  IF private.mizan_has_permission('meter.capture') IS NOT TRUE
    OR private.mizan_can_write_project(v_request.project_id, 'meter_readings', 'insert') IS NOT TRUE
    OR (v_request.reading_method = 'manual_exception' AND private.mizan_has_permission('meter.exception') IS NOT TRUE)
  THEN RAISE EXCEPTION 'METER_CAPTURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  v_path := v_request.project_id || '/' || v_request.meter_id || '/' || v_request.capture_id || '.' || v_request.extension;
  SELECT decrypted_secret INTO v_secret FROM vault.decrypted_secrets WHERE name = 'mizan_subscriber_evidence_hmac';
  IF v_secret IS NULL OR v_secret !~ '^[0-9a-f]{64}$' THEN
    RAISE EXCEPTION 'SUBSCRIBER_VERIFIER_UNAVAILABLE' USING ERRCODE = '55000';
  END IF;
  v_expected := extensions.hmac(
    convert_to('mizan-subscriber-v1|' || v_actor || '|' || p_object_id || '|' || v_path || '|' || p_digest, 'UTF8'),
    decode(v_secret, 'hex'), 'sha256');
  IF extensions.hmac(v_expected, v_compare_key, 'sha256')
    <> extensions.hmac(decode(p_signature, 'hex'), v_compare_key, 'sha256')
  THEN RAISE EXCEPTION 'SUBSCRIBER_EVIDENCE_UNVERIFIED' USING ERRCODE = '42501'; END IF;

  PERFORM 1 FROM storage.objects o WHERE o.id = p_object_id AND o.bucket_id = 'meter-readings'
    AND o.name = v_path AND o.owner_id = v_actor::text FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SUBSCRIBER_EVIDENCE_CHANGED' USING ERRCODE = '42501'; END IF;

  SELECT p.tenant_id INTO v_tenant FROM public.projects p WHERE p.id = v_request.project_id FOR SHARE;
  IF v_tenant IS NULL THEN RAISE EXCEPTION 'METER_CAPTURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  -- JSONB comparison uses typed numbers and a time-zone-independent instant.
  v_semantic := to_jsonb(v_request) - 'reading_date' ||
    jsonb_build_object('reading_instant', extract(epoch FROM v_request.reading_date), 'evidence_sha256', p_digest);

  PERFORM pg_advisory_xact_lock(hashtextextended('mizan-subscriber:' || v_request.capture_id, 0));
  SELECT * INTO v_previous FROM private.mizan_subscriber_capture_receipts WHERE capture_id = v_request.capture_id;
  IF FOUND THEN
    IF v_previous.actor_id = v_actor AND v_previous.tenant_id = v_tenant
      AND v_previous.evidence_object_id = p_object_id AND v_previous.request = v_semantic
    THEN RETURN v_previous.receipt; END IF;
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'capture_id', v_request.capture_id);
  END IF;

  SELECT * INTO v_meter FROM public.meters WHERE id = v_request.meter_id AND project_id = v_request.project_id FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.meter_readings WHERE client_capture_id = v_request.capture_id) THEN
    v_reason := 'HISTORICAL_EQUIVALENCE_UNPROVEN';
  ELSIF v_meter.id IS NULL OR v_request.customer_id IS NULL OR v_meter.customer_id IS DISTINCT FROM v_request.customer_id
    OR v_meter.subscriber_capture_revision IS DISTINCT FROM v_request.meter_revision OR v_meter.status <> 'active'
  THEN
    v_reason := 'METER_ASSOCIATION_UNVERIFIED';
  ELSE
    SELECT * INTO v_customer FROM public.customers
      WHERE id = v_request.customer_id AND project_id = v_request.project_id FOR SHARE;
    IF v_customer.id IS NULL OR v_customer.status <> 'active'
      OR v_customer.subscriber_capture_revision IS DISTINCT FROM v_request.customer_revision
    THEN v_reason := 'CUSTOMER_ELIGIBILITY_UNVERIFIED'; END IF;
  END IF;

  IF v_reason IS NULL THEN
    -- Existing validation, reading creation and financial/audit triggers execute
    -- in the same transaction as the receipt. The legacy definition is untouched.
    v_reading := public.mrx_capture_meter_reading(
      v_request.meter_id, v_request.reading_value, v_request.reading_date, v_request.reading_method, v_path,
      v_request.gps_lat, v_request.gps_lng, v_request.gps_accuracy, v_request.ai_extracted_value,
      v_request.ai_confidence, v_request.ai_model, v_request.notes, v_request.capture_id, v_request.detected_serial);
  END IF;

  v_result := jsonb_build_object(
    'status', CASE WHEN v_reason IS NULL THEN 'accepted' ELSE 'conflict_requires_review' END,
    'capture_id', v_request.capture_id, 'project_id', v_request.project_id,
    'meter_id', v_request.meter_id, 'customer_id', v_request.customer_id,
    'evidence_sha256', p_digest, 'reading_id', v_reading.id, 'reason', v_reason
  );
  INSERT INTO private.mizan_subscriber_capture_receipts
    (capture_id, actor_id, tenant_id, project_id, meter_id, evidence_object_id, request, receipt)
  VALUES (v_request.capture_id, v_actor, v_tenant, v_request.project_id, v_request.meter_id, p_object_id, v_semantic, v_result);
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION public.mizan_accept_subscriber_capture(jsonb,uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mizan_accept_subscriber_capture(jsonb,uuid,text,text) TO authenticated;

-- The deployment sequence requires the verifier and vault key before client
-- traffic is accepted. Pending offline rows survive a failed request.
REVOKE EXECUTE ON FUNCTION public.mrx_capture_meter_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text
) FROM PUBLIC, anon, authenticated;
REVOKE INSERT ON public.meter_readings FROM PUBLIC, anon, authenticated;

-- Reconciliation can inspect scoped evidence. This endpoint has no power
-- to change the original association, create a reading or initiate billing.
CREATE OR REPLACE FUNCTION public.mizan_list_subscriber_capture_conflicts(
  p_after uuid DEFAULT NULL
) RETURNS TABLE(capture_id uuid, meter_id uuid, recorded_at timestamptz, reason text, evidence_path text)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_project uuid := private.mizan_require_project_manager('REVIEW_FORBIDDEN');
BEGIN
  RETURN QUERY SELECT r.capture_id, r.meter_id, r.created_at, r.receipt->>'reason', o.name
  FROM private.mizan_subscriber_capture_receipts r
  LEFT JOIN storage.objects o ON o.id = r.evidence_object_id AND o.bucket_id = 'meter-readings'
  WHERE r.project_id = v_project AND private.mizan_can_access_project(v_project) IS TRUE
    AND r.receipt->>'status' = 'conflict_requires_review'
    AND (p_after IS NULL OR r.capture_id > p_after)
  ORDER BY r.capture_id LIMIT 100;
END $$;
REVOKE ALL ON FUNCTION public.mizan_list_subscriber_capture_conflicts(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mizan_list_subscriber_capture_conflicts(uuid) TO authenticated;

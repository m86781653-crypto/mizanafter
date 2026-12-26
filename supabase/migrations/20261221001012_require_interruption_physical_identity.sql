-- Delivery Contract §§5 and 7. Keep the staged upload and commit functions
-- as internal implementation. Resolve the object from the authorized intent.
CREATE OR REPLACE FUNCTION public.mizan_interruption_identity_object(p_intent_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object('path', i.object_path, 'id', o.id)
  FROM public.interruption_evidence_upload_intents i
  JOIN storage.objects o ON o.bucket_id = 'meter-readings' AND o.name = i.object_path
  WHERE i.id = p_intent_id
    AND i.actor_user_id = auth.uid()
    AND o.owner_id = auth.uid()::text
    AND i.status IN ('uploading','committed')
    AND private.mizan_can_access_project(i.project_id) IS TRUE
    AND private.mizan_has_permission('maintenance.execute') IS TRUE
    AND private.mizan_has_permission('water.production.capture') IS TRUE
$$;
REVOKE ALL ON FUNCTION public.mizan_interruption_identity_object(uuid) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_interruption_identity_object(uuid) TO authenticated;

CREATE TABLE IF NOT EXISTS private.mizan_interruption_identity_conflicts (
  intent_id uuid PRIMARY KEY,
  object_path text NOT NULL UNIQUE,
  evidence_sha256 text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE private.mizan_interruption_identity_conflicts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.mizan_interruption_identity_conflicts FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.mizan_interruption_identity_conflict_exists(p_path text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM private.mizan_interruption_identity_conflicts WHERE object_path = p_path)
$$;
REVOKE ALL ON FUNCTION private.mizan_interruption_identity_conflict_exists(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.mizan_interruption_identity_conflict_exists(text) TO authenticated;
DROP POLICY IF EXISTS mizan_interruption_identity_conflict_retention ON storage.objects;
CREATE POLICY mizan_interruption_identity_conflict_retention ON storage.objects AS RESTRICTIVE
  FOR DELETE TO authenticated USING (
    bucket_id <> 'meter-readings' OR NOT private.mizan_interruption_identity_conflict_exists(name)
  );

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

  IF private.mizan_interruption_identity_conflict_exists(v_intent.object_path) THEN
    RETURN jsonb_build_object('status', 'conflict_requires_review', 'intent_id', v_intent_id);
  END IF;
  v_receipt := public.mizan_finalize_interruption_evidence_upload_intent(v_intent_id);
  RETURN v_receipt || jsonb_build_object('evidence_sha256', v_digest);
END $$;
REVOKE ALL ON FUNCTION public.mizan_finalize_verified_interruption_evidence(text,text) FROM PUBLIC, anon, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_finalize_verified_interruption_evidence(text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.mizan_finalize_interruption_evidence_upload_intent(uuid)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.mizan_capture_interruption_meter_reading(
  uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text
) FROM PUBLIC, anon, authenticated, service_role;

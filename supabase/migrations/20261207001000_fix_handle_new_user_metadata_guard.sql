BEGIN;

-- Keep GoTrue preflight and the atomic INSERT guard on the same role list.
CREATE FUNCTION private.mizan_restricted_signup_role(p_user_metadata jsonb, p_app_metadata jsonb)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT 1 FROM (VALUES (p_user_metadata->>'role'), (p_app_metadata->>'role')) AS metadata(role_name)
    WHERE lower(trim(role_name)) IN (
    'central_governance','project_manager','meter_reader','collection_officer','operations_maintenance',
    'tenant_manager','operations_officer','maintenance_officer','technician','data_exception_officer',
    'platform_admin','super_admin','collector','maintenance_tech'
  )
  );
$$;
REVOKE ALL ON FUNCTION private.mizan_restricted_signup_role(jsonb, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_slot uuid;
BEGIN
  IF NEW.raw_app_meta_data ? 'onboarding_token' OR private.mizan_restricted_signup_role(
    NEW.raw_user_meta_data, NEW.raw_app_meta_data
  ) THEN
    RAISE EXCEPTION 'CONTROLLED_ROLE_PROVISIONING_REQUIRED' USING ERRCODE = '42501';
  END IF;
  PERFORM private.mizan_refresh_email(NEW.email);
  SELECT slot_id INTO v_slot FROM private.mizan_email_reservations
    WHERE email_normalized = lower(trim(NEW.email));
  IF (NEW.raw_user_meta_data ? 'onboarding_token' OR v_slot IS NOT NULL) AND NOT EXISTS (
    SELECT 1 FROM private.subtenant_user_slots
    WHERE id = v_slot AND status = 'pending' AND expires_at > now()
      AND token_hash = encode(extensions.digest(trim(NEW.raw_user_meta_data->>'onboarding_token'), 'sha256'), 'hex')
  ) THEN
    RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.mizan_before_auth_user_created(event jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_email text := nullif(lower(trim(event #>> '{user,email}')), '');
  v_metadata jsonb := coalesce(event #> '{user,user_metadata}', '{}'::jsonb);
  v_reservation private.mizan_email_reservations;
BEGIN
  IF (event #> '{user,app_metadata}') ? 'onboarding_token'
    OR private.mizan_restricted_signup_role(v_metadata, event #> '{user,app_metadata}')
  THEN
    RETURN jsonb_build_object('error', jsonb_build_object('http_code', 422, 'message', 'Unable to register account'));
  END IF;
  IF v_email IS NULL THEN RETURN '{}'::jsonb; END IF;
  SELECT * INTO v_reservation FROM private.mizan_email_reservations WHERE email_normalized = v_email;
  IF coalesce(v_reservation.needs_reconciliation, false)
    OR ((v_metadata ? 'onboarding_token' OR v_reservation.slot_id IS NOT NULL) AND NOT EXISTS (
      SELECT 1 FROM private.subtenant_user_slots s
      WHERE s.id = v_reservation.slot_id AND s.status = 'pending' AND s.expires_at > now()
        AND s.token_hash = encode(extensions.digest(trim(v_metadata->>'onboarding_token'), 'sha256'), 'hex')
    ))
  THEN
    RETURN jsonb_build_object('error', jsonb_build_object('http_code', 422, 'message', 'Unable to register account'));
  END IF;
  RETURN '{}'::jsonb;
END;
$$;

COMMIT;

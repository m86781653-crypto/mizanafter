BEGIN;

-- GoTrue translates exceptions from auth.users INSERT triggers to HTTP 500.
-- Reject predictable invitation failures in its before-user-created hook.
-- Keep the write-time trigger as the final atomic check.
CREATE FUNCTION public.mizan_before_auth_user_created(event jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_email text := nullif(lower(trim(event #>> '{user,email}')), '');
  v_metadata jsonb := coalesce(event #> '{user,user_metadata}', '{}'::jsonb);
  v_reservation private.mizan_email_reservations;
BEGIN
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
REVOKE ALL ON FUNCTION public.mizan_before_auth_user_created(jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mizan_before_auth_user_created(jsonb) TO supabase_auth_admin;

CREATE OR REPLACE FUNCTION private.mizan_auth_email_changed()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_old text := nullif(lower(trim(OLD.email)), '');
  v_new text;
  v_key text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.mizan_refresh_email(OLD.email, true);
    RETURN OLD;
  END IF;
  IF NEW.email IS NOT DISTINCT FROM OLD.email THEN RETURN NEW; END IF;
  v_new := nullif(lower(trim(NEW.email)), '');

  -- Lock both keys in a stable order before testing whether the identity is managed.
  FOR v_key IN SELECT DISTINCT email FROM unnest(ARRAY[v_old, v_new]) AS keys(email)
      WHERE email IS NOT NULL ORDER BY email
  LOOP
    INSERT INTO private.mizan_email_reservations(email_normalized) VALUES (v_key)
    ON CONFLICT (email_normalized) DO UPDATE SET email_normalized = EXCLUDED.email_normalized;
  END LOOP;

  IF EXISTS (SELECT 1 FROM public.profiles WHERE id = OLD.id) OR EXISTS (
    SELECT 1 FROM private.subtenant_user_slots
    WHERE claimed_user_id = OLD.id OR (lower(trim(email)) = v_old AND status IN ('pending','claimed','quarantined'))
  ) THEN
    RAISE EXCEPTION 'AUTH_EMAIL_IMMUTABLE' USING ERRCODE = '42501';
  END IF;

  IF v_old IS DISTINCT FROM v_new THEN
    PERFORM private.mizan_refresh_email(v_old, true);
    PERFORM private.mizan_refresh_email(v_new);
    IF EXISTS (SELECT 1 FROM private.mizan_email_reservations r
      JOIN private.subtenant_user_slots s ON s.id = r.slot_id
      WHERE r.email_normalized = v_new AND NOT (
        s.status = 'pending' AND s.expires_at > now()
        AND s.token_hash IS NOT DISTINCT FROM encode(extensions.digest(trim(NEW.raw_user_meta_data->>'onboarding_token'), 'sha256'), 'hex')
      )) THEN
      RAISE EXCEPTION 'EMAIL_NOT_AVAILABLE' USING ERRCODE = '23505';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER mizan_auth_email_changed ON auth.users;
CREATE TRIGGER mizan_auth_email_changed AFTER UPDATE OF email OR DELETE ON auth.users
FOR EACH ROW EXECUTE FUNCTION private.mizan_auth_email_changed();

CREATE OR REPLACE FUNCTION public.mizan_list_subtenant_user_slots(p_project_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_tenant uuid := private.mizan_slot_project_scope(p_project_id);
  v_slot uuid;
BEGIN
  -- As in Claim, acquire Slot locks before refreshing the email reservation.
  FOR v_slot IN
    SELECT id FROM private.subtenant_user_slots
    WHERE project_id = p_project_id AND tenant_id = v_tenant
      AND status = 'pending' AND expires_at <= now()
    ORDER BY id FOR UPDATE
  LOOP
    UPDATE private.subtenant_user_slots SET status = 'expired' WHERE id = v_slot;
  END LOOP;

  RETURN coalesce((
    SELECT jsonb_agg(to_jsonb(slot) ORDER BY slot.role)
    FROM (
      SELECT DISTINCT ON (s.role) s.id, s.role, s.full_name, s.email, s.expires_at, s.status
      FROM private.subtenant_user_slots s
      WHERE s.project_id = p_project_id AND s.tenant_id = v_tenant
      ORDER BY s.role, (s.status IN ('pending','claimed','quarantined')) DESC, s.created_at DESC, s.id
    ) slot
  ), '[]'::jsonb);
END;
$$;

COMMIT;

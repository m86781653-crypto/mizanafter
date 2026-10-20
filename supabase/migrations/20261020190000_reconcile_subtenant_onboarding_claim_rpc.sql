-- Reconcile the clean migration chain with the verified live onboarding-claim RPC.
-- The four-role provisioning contract requires the role persisted in the user slot
-- to be the role written to profiles and returned to the caller.
-- This function body is aligned with the read-only production definition observed
-- on 2026-10-20. No production database was modified by authoring this migration.

CREATE OR REPLACE FUNCTION public.mizan_claim_subtenant_user_slot(p_onboarding_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_slot record;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING errcode = '42501';
  END IF;

  IF nullif(trim(p_onboarding_token), '') IS NULL THEN
    RAISE EXCEPTION 'ONBOARDING_TOKEN_REQUIRED' USING errcode = '22023';
  END IF;

  SELECT s.*
  INTO v_slot
  FROM private.subtenant_user_slots s
  WHERE s.token_hash = encode(digest(trim(p_onboarding_token), 'sha256'), 'hex')
    AND s.status = 'pending'
    AND s.expires_at > now()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ONBOARDING_TOKEN_INVALID' USING errcode = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM auth.users u
    WHERE u.id = v_uid
      AND lower(u.email) = lower(v_slot.email)
  ) THEN
    RAISE EXCEPTION 'ONBOARDING_EMAIL_MISMATCH' USING errcode = '42501';
  END IF;

  INSERT INTO public.profiles (
    id, email, full_name, role, project_id, tenant_id, must_change_password
  )
  VALUES (
    v_uid, v_slot.email, v_slot.full_name, v_slot.role,
    v_slot.project_id, v_slot.tenant_id, true
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    full_name = EXCLUDED.full_name,
    role = EXCLUDED.role,
    project_id = EXCLUDED.project_id,
    tenant_id = EXCLUDED.tenant_id,
    must_change_password = true,
    updated_at = now();

  UPDATE private.subtenant_user_slots
  SET status = 'claimed',
      claimed_user_id = v_uid,
      claimed_at = now()
  WHERE id = v_slot.id;

  INSERT INTO public.audit_logs (
    table_name, record_id, action, user_id, actor_user_id, entity_type,
    entity_id, new_values, result, reason
  )
  VALUES (
    'profiles', v_uid, 'CREATE', v_uid, v_uid, 'user', v_uid,
    jsonb_build_object(
      'tenant_id', v_slot.tenant_id,
      'project_id', v_slot.project_id,
      'role', v_slot.role
    ),
    'accepted', 'subtenant_onboarding_claimed'
  );

  RETURN jsonb_build_object(
    'tenant_id', v_slot.tenant_id,
    'project_id', v_slot.project_id,
    'role', v_slot.role,
    'must_change_password', true
  );
END
$function$;

-- The onboarding claim is an authenticated application API. Explicitly set its
-- ACL in the migration chain rather than relying on historical/default ACL state.
REVOKE ALL ON FUNCTION public.mizan_claim_subtenant_user_slot(text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mizan_claim_subtenant_user_slot(text)
  TO authenticated;

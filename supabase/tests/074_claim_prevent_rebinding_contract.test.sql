BEGIN;
SELECT plan(5);

DO $$
DECLARE
  v_definition text;
BEGIN
  SELECT pg_get_functiondef('public.mizan_claim_subtenant_user_slot(text)'::regprocedure)
  INTO v_definition;

  IF v_definition NOT LIKE '%USER_ALREADY_PROVISIONED%'
     OR v_definition NOT LIKE '%P0001%'
     OR v_definition NOT LIKE '%FOR UPDATE%'
     OR v_definition NOT LIKE '%s.status = ''pending''%'
     OR v_definition NOT LIKE '%s.expires_at > now()%' THEN
    RAISE EXCEPTION 'claim RPC guard/locking/token contract is incomplete';
  END IF;
END
$$;

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'mizan_claim_subtenant_user_slot'
      AND pg_get_functiondef(p.oid) LIKE '%USER_ALREADY_PROVISIONED%'
  ),
  'claim rejects an identity with an existing profile'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'mizan_claim_subtenant_user_slot'
      AND pg_get_functiondef(p.oid) LIKE '%ON CONFLICT (id) DO UPDATE%'
  ),
  'claim cannot update/rebind an existing profile'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'mizan_claim_subtenant_user_slot'
      AND pg_get_functiondef(p.oid) LIKE '%INSERT INTO public.profiles%'
      AND pg_get_functiondef(p.oid) LIKE '%v_slot.tenant_id%'
      AND pg_get_functiondef(p.oid) LIKE '%v_slot.project_id%'
  ),
  'claim retains the new-user profile insert path'
);

SELECT ok(
  has_function_privilege('authenticated', 'public.mizan_claim_subtenant_user_slot(text)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.mizan_claim_subtenant_user_slot(text)', 'EXECUTE'),
  'claim remains executable only by authenticated clients'
);

SELECT ok(
  (SELECT prosecdef FROM pg_proc WHERE oid='public.mizan_claim_subtenant_user_slot(text)'::regprocedure)
  AND (SELECT proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid='public.mizan_claim_subtenant_user_slot(text)'::regprocedure),
  'claim retains SECURITY DEFINER and empty search_path'
);

SELECT * FROM finish();
ROLLBACK;

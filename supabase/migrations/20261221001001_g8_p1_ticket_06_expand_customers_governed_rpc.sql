-- G8-P1-TICKET-06 / §4.6: Expand only.
-- Apply before the compatible UI rollout. Preserve all existing table/column ACLs.
-- Production application requires separate owner approval.
BEGIN;

ALTER TABLE public.customers
  ADD CONSTRAINT customers_status_valid CHECK (status IN ('active', 'inactive', 'suspended'));

-- Recheck the approved data precondition under the ALTER TABLE lock.
DO $status_precondition$
BEGIN
  IF EXISTS (SELECT 1 FROM public.customers WHERE status IS NULL
    OR status NOT IN ('active', 'inactive', 'suspended')) THEN
    RAISE EXCEPTION 'CUSTOMERS_STATUS_PRECONDITION_FAILED';
  END IF;
END;
$status_precondition$;

-- If a customer update audit already exists, reuse that binding
-- without replacing it or emitting a second event. Reserve a separate name
-- for the status-only trigger so rollback never drops an existing audit.
DO $customer_audit$
DECLARE
  v_unconditional boolean;
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger
    WHERE tgrelid = 'public.customers'::regclass
      AND tgname = 'trg_ticket06_customer_status_audit'
  ) THEN
    RAISE EXCEPTION 'TICKET06_AUDIT_TRIGGER_NAME_IN_USE';
  END IF;

  SELECT pg_catalog.bool_or(t.tgqual IS NULL) INTO v_unconditional
    FROM pg_catalog.pg_trigger t
    JOIN pg_catalog.pg_attribute a ON a.attrelid = t.tgrelid AND a.attname = 'status'
    WHERE t.tgrelid = 'public.customers'::regclass
      AND t.tgfoid = 'private.mizan_audit_row_change()'::regprocedure
      AND t.tgenabled IN ('O', 'A')
      AND (t.tgtype & 17) = 17  -- FOR EACH ROW (1) + UPDATE (16)
      AND (t.tgtype & 2) = 0    -- AFTER, not BEFORE
      AND (pg_catalog.cardinality(t.tgattr) = 0 OR a.attnum = ANY(t.tgattr));

  IF EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger
    WHERE tgrelid = 'public.customers'::regclass
      AND tgname = 'trg_audit_customers'
  ) THEN
    IF NOT EXISTS (
      SELECT 1 FROM pg_catalog.pg_trigger t
      JOIN pg_catalog.pg_attribute a ON a.attrelid = t.tgrelid AND a.attname = 'status'
      WHERE t.tgrelid = 'public.customers'::regclass
        AND t.tgname = 'trg_audit_customers'
        AND t.tgfoid = 'private.mizan_audit_row_change()'::regprocedure
        AND t.tgenabled IN ('O', 'A')
        AND (t.tgtype & 17) = 17
        AND (t.tgtype & 66) = 0 -- not BEFORE or INSTEAD OF
        AND t.tgqual IS NULL
        AND (pg_catalog.cardinality(t.tgattr) = 0 OR a.attnum = ANY(t.tgattr))
    ) THEN
      RAISE EXCEPTION 'CUSTOMER_STATUS_AUDIT_BINDING_REQUIRES_REVIEW';
    END IF;
    RETURN;
  END IF;

  IF v_unconditional IS FALSE THEN
    -- A filtered trigger needs review before adding overlapping coverage.
    RAISE EXCEPTION 'CUSTOMER_STATUS_AUDIT_FILTER_REQUIRES_REVIEW';
  ELSIF v_unconditional IS NULL THEN
    CREATE TRIGGER trg_ticket06_customer_status_audit
      AFTER UPDATE OF status ON public.customers
      FOR EACH ROW WHEN (OLD.status IS DISTINCT FROM NEW.status)
      EXECUTE FUNCTION private.mizan_audit_row_change();
  END IF;
END;
$customer_audit$;

CREATE FUNCTION public.mizan_toggle_customer_status(
  p_project_id uuid, p_customer_id uuid, p_status text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_customer public.customers;
  v_status text := nullif(trim(coalesce(p_status,'')),'');
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED';
  END IF;
  IF p_project_id IS NULL OR p_customer_id IS NULL THEN
    RAISE EXCEPTION 'INVALID_CUSTOMER_TARGET';
  END IF;
  IF v_status IS NULL OR v_status NOT IN ('active','inactive','suspended') THEN
    RAISE EXCEPTION 'INVALID_CUSTOMER_STATUS';
  END IF;
  IF private.mizan_can_write_project(p_project_id, 'customers', 'update') IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'CUSTOMER_WRITE_FORBIDDEN';
  END IF;

  UPDATE public.customers
  SET status = trim(p_status), updated_at = now()
  WHERE id = p_customer_id AND project_id = p_project_id
  RETURNING * INTO v_customer;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'CUSTOMER_NOT_FOUND';
  END IF;
  RETURN jsonb_build_object('customer', to_jsonb(v_customer));
END;
$function$;

REVOKE ALL ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) FROM PUBLIC;
-- Remove possible explicit default grants as in the preceding governed RPCs.
REVOKE ALL ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) FROM anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) TO authenticated;

DO $rpc_acl$
BEGIN
  IF NOT has_function_privilege('authenticated','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE')
     OR has_function_privilege('service_role','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
       CROSS JOIN LATERAL pg_catalog.aclexplode(coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))) a
       WHERE p.oid='public.mizan_toggle_customer_status(uuid,uuid,text)'::regprocedure
         AND a.grantee=0 AND a.privilege_type='EXECUTE'
     ) THEN
    RAISE EXCEPTION 'CUSTOMERS_GOVERNED_RPC_ACL_MISMATCH';
  END IF;
END;
$rpc_acl$;

COMMIT;

-- ROLLBACK SQL (static inverse; execution rehearsal still required).
-- If Contract was applied, reverse it first. Revert the dependent client before
-- dropping the RPC. Pre-existing trg_audit_customers and all table ACLs are untouched.
-- BEGIN;
-- DROP TRIGGER IF EXISTS trg_ticket06_customer_status_audit ON public.customers;
-- REVOKE ALL ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) FROM PUBLIC, anon, authenticated, service_role;
-- DROP FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text);
-- ALTER TABLE public.customers DROP CONSTRAINT customers_status_valid;
-- COMMIT;

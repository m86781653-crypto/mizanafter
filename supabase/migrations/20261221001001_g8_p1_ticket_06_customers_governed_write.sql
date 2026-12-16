-- G8-P1-TICKET-06 / §4.6. Repository-only until separately approved.
-- Deployment gate: do not revoke production writes before compatible RPC + UI
-- cutover. This combined migration must not be applied to the live old client.
-- Pre-apply: capture exact table/column ACLs and confirm this signature is absent.
-- No RLS, trigger, private helper, or existing RPC changes.
BEGIN;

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

REVOKE INSERT, UPDATE, DELETE ON TABLE public.customers FROM authenticated;
GRANT SELECT ON TABLE public.customers TO authenticated;

-- Fail closed if independent column or inherited grants survive the table REVOKE.
-- Do not broaden this migration to undocumented ACL changes.
DO $acl$
BEGIN
  IF NOT has_table_privilege('authenticated','public.customers','SELECT')
     OR has_table_privilege('authenticated','public.customers','INSERT')
     OR has_table_privilege('authenticated','public.customers','UPDATE')
     OR has_table_privilege('authenticated','public.customers','DELETE')
     OR has_any_column_privilege('authenticated','public.customers','INSERT')
     OR has_any_column_privilege('authenticated','public.customers','UPDATE')
     OR NOT has_function_privilege('authenticated','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.mizan_toggle_customer_status(uuid,uuid,text)','EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_catalog.pg_proc p
       CROSS JOIN LATERAL pg_catalog.aclexplode(coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))) a
       WHERE p.oid='public.mizan_toggle_customer_status(uuid,uuid,text)'::regprocedure
         AND a.grantee=0 AND a.privilege_type='EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'CUSTOMERS_GOVERNED_WRITE_ACL_MISMATCH';
  END IF;
END;
$acl$;

COMMIT;

-- ROLLBACK SQL (manual reverse migration; NOT executed or rehearsed in Phase 2).
-- Static inverse for the observed pre-change authenticated table ACL
-- (SELECT/INSERT/UPDATE/DELETE). No column ACL was modified. Before approval,
-- compare a fresh explicit/effective ACL snapshot and function absence, and
-- rehearse both forward and reverse on an isolated production-shaped database.
-- Coordinate client rollback: a new client requires the RPC; an old client
-- requires direct UPDATE. Revert client in a controlled release before dropping
-- the RPC; do not remove a live dependency. No business-data reversal is implied.
-- BEGIN;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.customers TO authenticated;
-- REVOKE ALL ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) FROM PUBLIC, anon, authenticated, service_role;
-- DROP FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text);
-- COMMIT;
-- Verify restored ACL against the captured pre-apply ACL and prior UI behavior.

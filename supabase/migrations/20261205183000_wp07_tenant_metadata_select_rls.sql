-- WP-07: allow Copilot's authenticated tenant-scope checks without
-- exposing the tenant registry across unrelated tenants.
-- Local roles may read only their own tenant row. Central governance may
-- read its own main-tenant row and its directly related sub-tenants.
BEGIN;

CREATE POLICY sel_tenants_copilot_scope
ON public.tenants
FOR SELECT
TO authenticated
USING (
  id = (SELECT private.mizan_user_tenant_id())
  OR (
    (SELECT private.mizan_user_role()) = 'central_governance'
    AND parent_tenant_id = (SELECT private.mizan_user_tenant_id())
  )
);

COMMIT;

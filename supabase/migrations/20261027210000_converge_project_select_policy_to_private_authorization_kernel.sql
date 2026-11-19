-- Forward-only convergence for environments whose migration history does not
-- contain 20261017170000_require_active_project_tenant_for_access.
-- The projects SELECT policy already delegates to this private helper; replace
-- the stale helper body rather than dropping/recreating an already-canonical RLS policy.
BEGIN;

DO $preflight$
BEGIN
  IF to_regprocedure('private.mizan_can_access_project(uuid)') IS NULL THEN
    RAISE EXCEPTION 'Required authorization helper private.mizan_can_access_project(uuid) is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'projects'
      AND policyname = 'sel_projects'
      AND cmd = 'SELECT'
      AND roles::text[] @> ARRAY['authenticated']
      AND qual LIKE '%private.mizan_can_access_project%'
  ) THEN
    RAISE EXCEPTION 'Expected canonical projects SELECT policy is missing or has diverged';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION private.mizan_can_access_project(target_project_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
SELECT coalesce(
  private.mizan_is_platform_admin()
  OR EXISTS (
    SELECT 1
    FROM public.projects p
    JOIN public.tenants t ON t.id = p.tenant_id
    WHERE p.id = target_project_id
      AND p.tenant_id = private.mizan_user_tenant_id()
      AND p.status = 'active'
      AND t.status = 'active'
  )
  OR EXISTS (
    SELECT 1
    FROM public.projects p
    JOIN public.tenants t ON t.id = p.tenant_id
    JOIN public.tenants parent ON parent.id = t.parent_tenant_id
    WHERE p.id = target_project_id
      AND p.status = 'active'
      AND t.tenant_type = 'sub_tenant'
      AND t.status = 'active'
      AND parent.tenant_type = 'main_tenant'
      AND parent.status = 'active'
      AND parent.id = private.mizan_user_tenant_id()
  ),
  false
)
$function$;

DO $verify$
DECLARE
  function_definition text;
  function_is_definer boolean;
  function_config text[];
BEGIN
  SELECT pg_get_functiondef(p.oid), p.prosecdef, p.proconfig
    INTO function_definition, function_is_definer, function_config
  FROM pg_proc p
  WHERE p.oid = 'private.mizan_can_access_project(uuid)'::regprocedure;

  IF NOT function_is_definer
     OR NOT coalesce(function_config @> ARRAY['search_path=""'], false)
     OR position('p.status = ''active''' in function_definition) = 0
     OR position('t.status = ''active''' in function_definition) = 0
     OR position('parent.status = ''active''' in function_definition) = 0 THEN
    RAISE EXCEPTION 'Project authorization helper failed post-migration security/lifecycle verification';
  END IF;
END
$verify$;

COMMIT;

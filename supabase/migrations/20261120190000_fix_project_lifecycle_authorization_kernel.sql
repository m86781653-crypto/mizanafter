-- FIX-02: converge project lifecycle authorization at the shared kernel.
-- Forward-only, transactional, and fail-closed when the live policy topology
-- differs from the reviewed baseline. Production execution is a separate approval.
BEGIN;

DO $preflight$
BEGIN
  IF to_regprocedure('private.mizan_can_access_project(uuid)') IS NULL THEN
    RAISE EXCEPTION 'Required authorization helper private.mizan_can_access_project(uuid) is missing';
  END IF;

  IF NOT has_schema_privilege('authenticated', 'private', 'USAGE')
     OR NOT has_function_privilege('authenticated', 'private.mizan_can_access_project(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated lacks required access to the private project authorization helper';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'projects'
      AND cmd = 'SELECT'
      AND (roles::text[] @> ARRAY['authenticated'] OR roles::text[] @> ARRAY['public'])
  ) THEN
    RAISE EXCEPTION 'No SELECT policy applicable to authenticated exists; refusing policy replacement';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'projects'
      AND cmd = 'SELECT'
      AND policyname <> 'sel_projects'
      AND (roles::text[] @> ARRAY['authenticated'] OR roles::text[] @> ARRAY['public'])
  ) THEN
    RAISE EXCEPTION 'Additional SELECT policy applicable to authenticated exists; reconcile policy intent before migration';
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

DROP POLICY IF EXISTS sel_projects ON public.projects;
CREATE POLICY sel_projects
ON public.projects
FOR SELECT
TO authenticated
USING (private.mizan_can_access_project(id));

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
    RAISE EXCEPTION 'Project authorization helper failed security/lifecycle verification';
  END IF;

  IF NOT has_schema_privilege('authenticated', 'private', 'USAGE')
     OR NOT has_function_privilege('authenticated', 'private.mizan_can_access_project(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'authenticated cannot execute the project authorization helper';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'projects'
      AND policyname = 'sel_projects'
      AND cmd = 'SELECT'
      AND roles::text[] @> ARRAY['authenticated']
      AND NOT (roles::text[] @> ARRAY['public'])
      AND qual LIKE '%private.mizan_can_access_project%'
  ) THEN
    RAISE EXCEPTION 'Canonical projects SELECT policy verification failed';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'projects'
      AND cmd = 'SELECT'
      AND policyname <> 'sel_projects'
      AND (roles::text[] @> ARRAY['authenticated'] OR roles::text[] @> ARRAY['public'])
  ) THEN
    RAISE EXCEPTION 'Additional SELECT policy applicable to authenticated remains and may OR-bypass lifecycle enforcement';
  END IF;
END
$verify$;

COMMIT;

-- LEGACY ACL-ONLY ALTERNATIVE; NOT THE APPROVED ROOT FIX FOR THIS PROJECT.
-- Current Supabase guidance says projects with PostGIS-typed columns should ask
-- Support to move PostGIS to the non-exposed "extensions" schema without
-- dropping/recreating the extension. This script does not move the extension,
-- does not change supabase_admin default ACLs, and does not clear the
-- "Extension in Public" condition. Do not execute it as a substitute for the
-- support-operated relocation path.
--
-- Retain only as an operator-reviewed contingency if Supabase explicitly
-- directs an owner-authorized ACL operation after the schema plan is confirmed.
-- It is NOT a normal application migration. Never run as postgres, never use
-- SET ROLE to bypass the managed ownership boundary, and never run in production
-- without explicit written approval and a tested rollback.
--
-- Intended result:
--   * anon/authenticated/PUBLIC cannot execute public.st_estimatedextent overloads
--   * anon/authenticated/PUBLIC cannot SELECT public.spatial_ref_sys
--   * service_role and the owner retain their existing privileges
--
-- First run is intentionally guarded. If the current role is not the object
-- owner, it aborts before changing any privilege.

DO $guard$
BEGIN
  IF current_user <> 'supabase_admin' THEN
    RAISE EXCEPTION
      'ABORTED: expected current_user=supabase_admin, got %; no privilege changes made',
      current_user;
  END IF;
END
$guard$;

BEGIN;

REVOKE ALL PRIVILEGES ON TABLE public.spatial_ref_sys
  FROM PUBLIC, anon, authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text)
  FROM PUBLIC, anon, authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text,text)
  FROM PUBLIC, anon, authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text,text,boolean)
  FROM PUBLIC, anon, authenticated;

DO $verify$
BEGIN
  IF has_table_privilege('anon', 'public.spatial_ref_sys', 'SELECT')
     OR has_table_privilege('authenticated', 'public.spatial_ref_sys', 'SELECT')
     OR EXISTS (
       SELECT 1
       FROM pg_class c
       CROSS JOIN LATERAL aclexplode(
         coalesce(c.relacl, acldefault('r', c.relowner))
       ) a
       WHERE c.oid = 'public.spatial_ref_sys'::regclass
         AND a.grantee = 0
         AND a.privilege_type = 'SELECT'
     )
  THEN
    RAISE EXCEPTION 'Verification failed: browser/PUBLIC SELECT remains on public.spatial_ref_sys';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text)', 'EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(
         coalesce(p.proacl, acldefault('f', p.proowner))
       ) a
       WHERE p.oid = 'public.st_estimatedextent(text,text)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'Verification failed: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text)';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text,text)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text,text)', 'EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(
         coalesce(p.proacl, acldefault('f', p.proowner))
       ) a
       WHERE p.oid = 'public.st_estimatedextent(text,text,text)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'Verification failed: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text,text)';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text,text,boolean)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text,text,boolean)', 'EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(
         coalesce(p.proacl, acldefault('f', p.proowner))
       ) a
       WHERE p.oid = 'public.st_estimatedextent(text,text,text,boolean)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'Verification failed: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text,text,boolean)';
  END IF;
END
$verify$;

COMMIT;

-- Post-run read-only evidence. All checks must return false for anon/authenticated.
SELECT
  p.oid::regprocedure::text AS function_name,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'st_estimatedextent'
ORDER BY p.oid::regprocedure::text;

SELECT
  c.oid::regclass::text AS table_name,
  has_table_privilege('anon', c.oid, 'SELECT') AS anon_can_select,
  has_table_privilege('authenticated', c.oid, 'SELECT') AS authenticated_can_select,
  EXISTS (
    SELECT 1 FROM aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
    WHERE a.grantee = 0 AND a.privilege_type = 'SELECT'
  ) AS public_can_select
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relname = 'spatial_ref_sys';

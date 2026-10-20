-- READ-ONLY VERIFICATION: PostGIS client privilege boundary.
-- Run after an authorized administrator executes POSTGIS_PRIVILEGE_REMEDIATION.sql.
-- This file performs no GRANT, REVOKE, ALTER, CREATE, or DROP operations.
-- Expected: every boolean column below is false; the DO block raises if any unsafe
-- browser/PUBLIC access remains. It does not substitute for the migration/CI contract.

SELECT
  p.oid::regprocedure::text AS function_name,
  pg_get_userbyid(p.proowner) AS owner,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  EXISTS (
    SELECT 1
    FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
    WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
  ) AS public_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname = 'st_estimatedextent'
  AND p.oid IN (
    'public.st_estimatedextent(text,text)'::regprocedure,
    'public.st_estimatedextent(text,text,text)'::regprocedure,
    'public.st_estimatedextent(text,text,text,boolean)'::regprocedure
  )
ORDER BY p.oid::regprocedure::text;

SELECT
  c.oid::regclass::text AS object_name,
  pg_get_userbyid(c.relowner) AS owner,
  has_table_privilege('anon', c.oid, 'SELECT') AS anon_can_select,
  has_table_privilege('authenticated', c.oid, 'SELECT') AS authenticated_can_select,
  EXISTS (
    SELECT 1
    FROM aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
    WHERE a.grantee = 0 AND a.privilege_type = 'SELECT'
  ) AS public_can_select
FROM pg_class c
WHERE c.oid = 'public.spatial_ref_sys'::regclass;

DO $verify$
BEGIN
  IF has_table_privilege('anon', 'public.spatial_ref_sys', 'SELECT')
     OR has_table_privilege('authenticated', 'public.spatial_ref_sys', 'SELECT')
     OR EXISTS (
       SELECT 1
       FROM pg_class c
       CROSS JOIN LATERAL aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
       WHERE c.oid = 'public.spatial_ref_sys'::regclass
         AND a.grantee = 0 AND a.privilege_type = 'SELECT'
     )
  THEN
    RAISE EXCEPTION 'POSTGIS_ACL_VERIFICATION_FAILED: browser/PUBLIC SELECT remains on public.spatial_ref_sys';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text)', 'EXECUTE')
     OR EXISTS (
       SELECT 1
       FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
       WHERE p.oid = 'public.st_estimatedextent(text,text)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'POSTGIS_ACL_VERIFICATION_FAILED: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text)';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text,text)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text,text)', 'EXECUTE')
     OR EXISTS (
       SELECT 1
       FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
       WHERE p.oid = 'public.st_estimatedextent(text,text,text)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'POSTGIS_ACL_VERIFICATION_FAILED: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text,text)';
  END IF;

  IF has_function_privilege('anon', 'public.st_estimatedextent(text,text,text,boolean)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.st_estimatedextent(text,text,text,boolean)', 'EXECUTE')
     OR EXISTS (
       SELECT 1
       FROM pg_proc p
       CROSS JOIN LATERAL aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
       WHERE p.oid = 'public.st_estimatedextent(text,text,text,boolean)'::regprocedure
         AND a.grantee = 0 AND a.privilege_type = 'EXECUTE'
     )
  THEN
    RAISE EXCEPTION 'POSTGIS_ACL_VERIFICATION_FAILED: browser/PUBLIC EXECUTE remains on st_estimatedextent(text,text,text,boolean)';
  END IF;
END
$verify$;

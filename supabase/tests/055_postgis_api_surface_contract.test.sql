BEGIN;
SELECT plan(4);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.st_estimatedextent(text,text)'::regprocedure
      AND a.grantee=0
      AND a.privilege_type='EXECUTE'
  ),
  'two-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text,text)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text,text)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.st_estimatedextent(text,text,text)'::regprocedure
      AND a.grantee=0
      AND a.privilege_type='EXECUTE'
  ),
  'three-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text,text,boolean)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text,text,boolean)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
    WHERE p.oid='public.st_estimatedextent(text,text,text,boolean)'::regprocedure
      AND a.grantee=0
      AND a.privilege_type='EXECUTE'
  ),
  'four-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_table_privilege('anon','public.spatial_ref_sys','SELECT')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','SELECT')
  AND NOT EXISTS (
    SELECT 1
    FROM pg_class c
    CROSS JOIN LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) a
    WHERE c.oid='public.spatial_ref_sys'::regclass
      AND a.grantee=0
      AND a.privilege_type='SELECT'
  ),
  'PostGIS spatial_ref_sys catalog is not directly readable by browser roles or PUBLIC'
);

SELECT * FROM finish();
ROLLBACK;

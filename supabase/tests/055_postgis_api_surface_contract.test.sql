BEGIN;
SELECT plan(4);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text)','EXECUTE')
  AND NOT has_function_privilege('public','public.st_estimatedextent(text,text)','EXECUTE'),
  'two-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text,text)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text,text)','EXECUTE')
  AND NOT has_function_privilege('public','public.st_estimatedextent(text,text,text)','EXECUTE'),
  'three-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_function_privilege('anon','public.st_estimatedextent(text,text,text,boolean)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.st_estimatedextent(text,text,text,boolean)','EXECUTE')
  AND NOT has_function_privilege('public','public.st_estimatedextent(text,text,text,boolean)','EXECUTE'),
  'four-argument estimated extent RPC is not executable by browser roles or PUBLIC'
);

SELECT ok(
  NOT has_table_privilege('anon','public.spatial_ref_sys','SELECT')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','SELECT')
  AND NOT has_table_privilege('public','public.spatial_ref_sys','SELECT'),
  'PostGIS spatial_ref_sys catalog is not directly readable by browser roles or PUBLIC'
);

SELECT * FROM finish();
ROLLBACK;

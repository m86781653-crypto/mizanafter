BEGIN;
SELECT plan(4);

SELECT ok(
  NOT has_table_privilege('anon','public.spatial_ref_sys','SELECT')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','INSERT')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','UPDATE')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','DELETE')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','TRUNCATE')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','REFERENCES')
  AND NOT has_table_privilege('anon','public.spatial_ref_sys','TRIGGER')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','SELECT')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','INSERT')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','UPDATE')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','DELETE')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','TRUNCATE')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','REFERENCES')
  AND NOT has_table_privilege('authenticated','public.spatial_ref_sys','TRIGGER'),
  'client roles have no direct privileges on spatial_ref_sys'
);

SELECT ok(
  NOT has_table_privilege('anon','public.geography_columns','SELECT')
  AND NOT has_table_privilege('anon','public.geography_columns','INSERT')
  AND NOT has_table_privilege('anon','public.geography_columns','UPDATE')
  AND NOT has_table_privilege('anon','public.geography_columns','DELETE')
  AND NOT has_table_privilege('authenticated','public.geography_columns','SELECT')
  AND NOT has_table_privilege('authenticated','public.geography_columns','INSERT')
  AND NOT has_table_privilege('authenticated','public.geography_columns','UPDATE')
  AND NOT has_table_privilege('authenticated','public.geography_columns','DELETE')
  AND NOT has_table_privilege('anon','public.geometry_columns','SELECT')
  AND NOT has_table_privilege('anon','public.geometry_columns','INSERT')
  AND NOT has_table_privilege('anon','public.geometry_columns','UPDATE')
  AND NOT has_table_privilege('anon','public.geometry_columns','DELETE')
  AND NOT has_table_privilege('authenticated','public.geometry_columns','SELECT')
  AND NOT has_table_privilege('authenticated','public.geometry_columns','INSERT')
  AND NOT has_table_privilege('authenticated','public.geometry_columns','UPDATE')
  AND NOT has_table_privilege('authenticated','public.geometry_columns','DELETE'),
  'client roles have no direct read/write privileges on PostGIS view catalogs'
);

SELECT is(
  (SELECT count(*)::integer
   FROM pg_proc p
   JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname='public' AND p.proname='st_estimatedextent'),
  3,
  'all three expected st_estimatedextent overloads exist'
);

SELECT is(
  (SELECT count(*)::integer
   FROM pg_proc p
   JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname='public'
     AND p.proname='st_estimatedextent'
     AND (
       has_function_privilege('anon',p.oid,'EXECUTE')
       OR has_function_privilege('authenticated',p.oid,'EXECUTE')
     )),
  0,
  'client roles cannot execute any st_estimatedextent overload'
);

SELECT * FROM finish();
ROLLBACK;

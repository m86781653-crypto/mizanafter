BEGIN;
SELECT plan(5);

SELECT is(
  (SELECT n.nspname FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis'),
  'extensions',
  'PostGIS is installed in the non-exposed extensions schema'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='st_estimatedextent'),
  0,
  'no estimated extent PostGIS overload is exposed in public'
);

SELECT ok(
  to_regprocedure('public.st_estimatedextent(text,text)') IS NULL
  AND to_regprocedure('public.st_estimatedextent(text,text,text)') IS NULL
  AND to_regprocedure('public.st_estimatedextent(text,text,text,boolean)') IS NULL,
  'estimated extent RPC overloads are absent from the public API schema'
);

SELECT ok(
  to_regclass('public.spatial_ref_sys') IS NULL,
  'PostGIS spatial reference catalog is absent from the public API schema'
);

SELECT ok(
  to_regclass('extensions.spatial_ref_sys') IS NOT NULL,
  'PostGIS spatial reference catalog remains available in extensions'
);

SELECT * FROM finish();
ROLLBACK;

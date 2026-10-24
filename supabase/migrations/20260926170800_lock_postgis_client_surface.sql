-- If PostGIS is outside public, schema isolation is the client boundary; avoid changing
-- extension-owned grants from a role that does not own the extension objects.
DO $$
DECLARE postgis_schema name; r record;
BEGIN
  SELECT n.nspname INTO postgis_schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis';
  IF postgis_schema IS NULL THEN RAISE EXCEPTION 'PostGIS extension is not installed'; END IF;
  IF postgis_schema = 'public' THEN
    REVOKE ALL ON TABLE public.spatial_ref_sys FROM PUBLIC, anon, authenticated;
    FOR r IN SELECT p.oid::regprocedure AS f FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
             WHERE n.nspname='public' AND p.proname='st_estimatedextent'
    LOOP EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', r.f); END LOOP;
  END IF;
END $$;

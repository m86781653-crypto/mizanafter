-- Lock down PostGIS API surfaces in whichever schema owns the extension.
DO $$
DECLARE postgis_schema name; r record;
BEGIN
  SELECT n.nspname INTO postgis_schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis';
  IF postgis_schema IS NULL THEN RAISE EXCEPTION 'PostGIS extension is not installed'; END IF;
  IF to_regclass(format('%I.spatial_ref_sys', postgis_schema)) IS NOT NULL THEN
    EXECUTE format('REVOKE ALL ON TABLE %I.spatial_ref_sys FROM anon, authenticated', postgis_schema);
  END IF;
  FOR r IN SELECT p.oid::regprocedure AS f FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
           WHERE n.nspname=postgis_schema AND p.proname='st_estimatedextent'
  LOOP EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', r.f); END LOOP;
END $$;

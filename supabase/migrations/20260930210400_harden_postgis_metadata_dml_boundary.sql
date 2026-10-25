-- PostGIS metadata is not part of the MIZAN browser API.
-- When the extension is outside public, rely on schema isolation and leave extension
-- owned grants unchanged. This avoids ineffective owner-dependent REVOKE operations.
DO $$
DECLARE postgis_schema name; rel name; r record;
BEGIN
  SELECT n.nspname INTO postgis_schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis';
  IF postgis_schema IS NULL THEN RAISE EXCEPTION 'PostGIS extension is not installed'; END IF;
  IF postgis_schema = 'public' THEN
    FOREACH rel IN ARRAY ARRAY['spatial_ref_sys','geography_columns','geometry_columns']::name[]
    LOOP
      IF to_regclass(format('%I.%I', postgis_schema, rel)) IS NOT NULL THEN
        EXECUTE format('REVOKE ALL PRIVILEGES ON TABLE %I.%I FROM PUBLIC, anon, authenticated', postgis_schema, rel);
      END IF;
    END LOOP;
    FOR r IN SELECT p.oid::regprocedure AS f FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
             WHERE n.nspname='public' AND p.proname='st_estimatedextent'
    LOOP EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', r.f); END LOOP;
  END IF;
END $$;

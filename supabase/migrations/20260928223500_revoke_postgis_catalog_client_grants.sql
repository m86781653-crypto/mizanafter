-- Revoke direct browser-role grants only when PostGIS catalogs are in public.
-- If installed in extensions, keep the extension-owned objects untouched.
DO $$
DECLARE postgis_schema name; rel name;
BEGIN
  SELECT n.nspname INTO postgis_schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis';
  IF postgis_schema IS NULL THEN RAISE EXCEPTION 'PostGIS extension is not installed'; END IF;
  IF postgis_schema = 'public' THEN
    FOREACH rel IN ARRAY ARRAY['spatial_ref_sys','geography_columns','geometry_columns']::name[]
    LOOP
      IF to_regclass(format('%I.%I', postgis_schema, rel)) IS NOT NULL THEN
        EXECUTE format('REVOKE ALL PRIVILEGES ON TABLE %I.%I FROM anon, authenticated', postgis_schema, rel);
      END IF;
    END LOOP;
  END IF;
END $$;

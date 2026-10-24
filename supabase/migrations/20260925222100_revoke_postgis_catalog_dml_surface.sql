-- PostGIS owns spatial_ref_sys. The catalog is protected by schema isolation when PostGIS
-- lives outside public; only alter its grants when the extension is in public and the
-- migration role is authorized to do so.
DO $$
DECLARE postgis_schema name;
BEGIN
  SELECT n.nspname INTO postgis_schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname='postgis';
  IF postgis_schema IS NULL THEN RAISE EXCEPTION 'PostGIS extension is not installed'; END IF;
  IF postgis_schema = 'public' THEN
    IF to_regclass('public.spatial_ref_sys') IS NULL THEN RAISE EXCEPTION 'PostGIS public.spatial_ref_sys is missing'; END IF;
    REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.spatial_ref_sys FROM anon, authenticated;
  END IF;
END $$;

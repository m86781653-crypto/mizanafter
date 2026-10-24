-- PostGIS owns spatial_ref_sys. Remove direct mutation privileges from API roles
-- regardless of the schema where the extension is installed. When PostGIS is moved
-- to the non-exposed extensions schema, do not assume the relation still exists in public.
DO $$
DECLARE
  postgis_schema name;
BEGIN
  SELECT n.nspname
    INTO postgis_schema
  FROM pg_extension e
  JOIN pg_namespace n ON n.oid = e.extnamespace
  WHERE e.extname = 'postgis';

  IF postgis_schema IS NULL THEN
    RAISE EXCEPTION 'PostGIS extension is not installed; cannot apply spatial_ref_sys privilege contract';
  END IF;

  IF to_regclass(format('%I.spatial_ref_sys', postgis_schema)) IS NULL THEN
    RAISE EXCEPTION 'Expected spatial_ref_sys relation missing from PostGIS schema %', postgis_schema;
  END IF;

  EXECUTE format(
    'REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE %I.spatial_ref_sys FROM anon, authenticated',
    postgis_schema
  );
END
$$;

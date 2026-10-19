-- Reassert the PostGIS client privilege boundary after extension objects are created.
-- Production inspection on 2026-10-19 found client grants on these objects despite earlier
-- revocation migrations. Keep extension ownership and internal privileges unchanged.
REVOKE ALL PRIVILEGES ON TABLE
  public.spatial_ref_sys,
  public.geography_columns,
  public.geometry_columns
FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'st_estimatedextent'
  LOOP
    EXECUTE format(
      'REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated',
      r.signature
    );
  END LOOP;
END
$$;

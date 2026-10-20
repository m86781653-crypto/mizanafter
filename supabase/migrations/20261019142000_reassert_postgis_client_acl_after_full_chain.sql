-- Reassert the intended PostGIS API boundary after the complete migration chain.
-- Contract test 055 verifies the resulting effective privileges for browser roles and PUBLIC.
-- Do not allow a non-owner, non-superuser migration role to silently miss REVOKE.
-- Local CI may use a PostgreSQL superuser; hosted Supabase postgres is not one and must
-- use the separately documented, authorized supabase_admin operator path.
BEGIN;

DO $owner_guard$
DECLARE
  v_current_user text := current_user;
  v_is_superuser boolean;
  v_object text;
  v_owner text;
BEGIN
  SELECT r.rolsuper
    INTO v_is_superuser
  FROM pg_roles r
  WHERE r.rolname = v_current_user;

  FOR v_object, v_owner IN
    SELECT 'public.spatial_ref_sys'::text, pg_get_userbyid(c.relowner)
    FROM pg_class c
    WHERE c.oid = 'public.spatial_ref_sys'::regclass

    UNION ALL

    SELECT p.oid::regprocedure::text, pg_get_userbyid(p.proowner)
    FROM pg_proc p
    WHERE p.oid IN (
      'public.st_estimatedextent(text,text)'::regprocedure,
      'public.st_estimatedextent(text,text,text)'::regprocedure,
      'public.st_estimatedextent(text,text,text,boolean)'::regprocedure
    )
  LOOP
    IF v_current_user <> v_owner AND coalesce(v_is_superuser, false) = false THEN
      RAISE EXCEPTION
        'POSTGIS_PRIVILEGE_REMEDIATION_BLOCKED: current_user=% is neither owner nor superuser for object % (owner=%). Use the authorized object-owner remediation path.',
        v_current_user, v_object, v_owner
        USING ERRCODE = '42501';
    END IF;
  END LOOP;
END
$owner_guard$;

REVOKE ALL PRIVILEGES ON TABLE public.spatial_ref_sys FROM PUBLIC, anon, authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL PRIVILEGES ON FUNCTION public.st_estimatedextent(text,text,text,boolean) FROM PUBLIC, anon, authenticated;

COMMIT;

-- Reassert the intended PostGIS API boundary after the complete migration chain.
-- Contract test 055 verifies the resulting effective privileges for browser roles and PUBLIC.
-- Fail closed if the migration role cannot alter every target object. PostgreSQL REVOKE
-- can otherwise emit "no privileges could be revoked" while leaving the security gap open.
BEGIN;

DO $owner_guard$
DECLARE
  v_current_user text := current_user;
  v_object text;
  v_owner text;
BEGIN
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
    IF v_current_user <> v_owner THEN
      RAISE EXCEPTION
        'POSTGIS_PRIVILEGE_REMEDIATION_BLOCKED: current_user=% does not own object % (owner=%). No privilege changes should be considered successful; run through an authorized object-owner session.',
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

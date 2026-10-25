-- READ-ONLY POSTGIS RELOCATION VERIFICATION.
-- This verifies schema placement after the Supabase Support-operated relocation.
-- It intentionally does NOT require ACLs on extension objects to be revoked:
-- Supabase's supported fix is to move PostGIS out of the Data API-exposed public
-- schema. Grants may remain on objects in extensions and must not be mistaken
-- for API exposure when extensions is not exposed.
-- Run only after Support confirms the relocation is complete.
-- API schema exposure must also be verified in project configuration and with
-- an API-level negative test; SQL catalog checks alone cannot prove that setting.

SELECT
  e.extname,
  e.extversion,
  n.nspname AS installed_schema,
  e.extrelocatable,
  pg_get_userbyid(e.extowner) AS extension_owner
FROM pg_extension e
JOIN pg_namespace n ON n.oid = e.extnamespace
WHERE e.extname = 'postgis';

SELECT
  table_schema,
  table_name,
  column_name,
  udt_schema,
  udt_name
FROM information_schema.columns
WHERE udt_name IN ('geometry', 'geography')
ORDER BY table_schema, table_name, column_name;

SELECT
  to_regclass('extensions.spatial_ref_sys') IS NOT NULL AS extensions_spatial_ref_sys_exists,
  to_regclass('public.spatial_ref_sys') IS NOT NULL AS public_spatial_ref_sys_exists,
  to_regprocedure('extensions.st_estimatedextent(text,text)') IS NOT NULL AS extensions_two_arg_overload_exists,
  to_regprocedure('extensions.st_estimatedextent(text,text,text)') IS NOT NULL AS extensions_three_arg_overload_exists,
  to_regprocedure('extensions.st_estimatedextent(text,text,text,boolean)') IS NOT NULL AS extensions_four_arg_overload_exists,
  to_regprocedure('public.st_estimatedextent(text,text)') IS NOT NULL AS public_two_arg_overload_exists,
  to_regprocedure('public.st_estimatedextent(text,text,text)') IS NOT NULL AS public_three_arg_overload_exists,
  to_regprocedure('public.st_estimatedextent(text,text,text,boolean)') IS NOT NULL AS public_four_arg_overload_exists;

DO $verify$
DECLARE
  v_schema text;
  v_public_spatial_columns integer;
  v_public_estimatedextent integer;
BEGIN
  SELECT n.nspname INTO v_schema
  FROM pg_extension e
  JOIN pg_namespace n ON n.oid = e.extnamespace
  WHERE e.extname = 'postgis';

  IF v_schema IS DISTINCT FROM 'extensions' THEN
    RAISE EXCEPTION 'POSTGIS_SCHEMA_VERIFICATION_FAILED: expected extensions, got %', v_schema;
  END IF;

  IF to_regclass('extensions.spatial_ref_sys') IS NULL
     OR to_regclass('public.spatial_ref_sys') IS NOT NULL THEN
    RAISE EXCEPTION 'POSTGIS_SCHEMA_VERIFICATION_FAILED: spatial_ref_sys is not isolated in extensions';
  END IF;

  SELECT count(*) INTO v_public_spatial_columns
  FROM information_schema.columns
  WHERE udt_name IN ('geometry', 'geography')
    AND udt_schema = 'public';

  IF v_public_spatial_columns <> 0 THEN
    RAISE EXCEPTION 'POSTGIS_SCHEMA_VERIFICATION_FAILED: % columns still resolve geometry/geography from public', v_public_spatial_columns;
  END IF;

  SELECT count(*) INTO v_public_estimatedextent
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public'
    AND p.proname = 'st_estimatedextent';

  IF v_public_estimatedextent <> 0 THEN
    RAISE EXCEPTION 'POSTGIS_SCHEMA_VERIFICATION_FAILED: % st_estimatedextent overloads remain in public', v_public_estimatedextent;
  END IF;
END
$verify$;

-- REQUIRED OUT-OF-BAND ACCEPTANCE:
-- 1. Confirm "extensions" is not included in the Data API exposed-schema list.
-- 2. Through the supported API endpoint, confirm clients cannot resolve
--    extensions.spatial_ref_sys or call extensions.st_estimatedextent.
-- 3. Run the approved MIZAN end-to-end spatial/operational smoke tests.
-- 4. Capture the before/after catalogs and the support operation reference.

-- Align legacy reference-table admin policies with MIZAN's canonical
-- role normalizer. The canonical helper maps legacy super_admin profiles to
-- platform_admin and uses an empty search_path; the legacy public helper is
-- not executable by authenticated and uses a non-empty search_path.
BEGIN;

DO $guard$
DECLARE
  required_policy record;
BEGIN
  IF to_regprocedure('private.mizan_is_platform_admin()') IS NULL THEN
    RAISE EXCEPTION 'Canonical private.mizan_is_platform_admin() helper is missing';
  END IF;

  FOR required_policy IN
    SELECT * FROM (VALUES
      ('districts', 'del_districts', 'DELETE'),
      ('districts', 'ins_districts', 'INSERT'),
      ('districts', 'upd_districts', 'UPDATE'),
      ('organizations', 'del_orgs', 'DELETE'),
      ('organizations', 'ins_orgs', 'INSERT'),
      ('organizations', 'upd_orgs', 'UPDATE'),
      ('regions', 'del_regions', 'DELETE'),
      ('regions', 'ins_regions', 'INSERT'),
      ('regions', 'upd_regions', 'UPDATE')
    ) AS required(table_name, policy_name, command_name)
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = required_policy.table_name
        AND p.policyname = required_policy.policy_name
        AND p.cmd = required_policy.command_name
        AND p.roles::text[] && ARRAY['authenticated']
    ) THEN
      RAISE EXCEPTION 'Expected authenticated policy %.% (%) is missing or has changed', required_policy.table_name, required_policy.policy_name, required_policy.command_name;
    END IF;
  END LOOP;
END
$guard$;

ALTER POLICY del_districts ON public.districts
  USING (private.mizan_is_platform_admin());
ALTER POLICY ins_districts ON public.districts
  WITH CHECK (private.mizan_is_platform_admin());
ALTER POLICY upd_districts ON public.districts
  USING (private.mizan_is_platform_admin())
  WITH CHECK (private.mizan_is_platform_admin());

ALTER POLICY del_orgs ON public.organizations
  USING (private.mizan_is_platform_admin());
ALTER POLICY ins_orgs ON public.organizations
  WITH CHECK (private.mizan_is_platform_admin());
ALTER POLICY upd_orgs ON public.organizations
  USING (private.mizan_is_platform_admin())
  WITH CHECK (private.mizan_is_platform_admin());

ALTER POLICY del_regions ON public.regions
  USING (private.mizan_is_platform_admin());
ALTER POLICY ins_regions ON public.regions
  WITH CHECK (private.mizan_is_platform_admin());
ALTER POLICY upd_regions ON public.regions
  USING (private.mizan_is_platform_admin())
  WITH CHECK (private.mizan_is_platform_admin());

DO $verify$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_policies p
    WHERE p.schemaname = 'public'
      AND p.tablename IN ('districts', 'organizations', 'regions')
      AND p.policyname IN (
        'del_districts', 'ins_districts', 'upd_districts',
        'del_orgs', 'ins_orgs', 'upd_orgs',
        'del_regions', 'ins_regions', 'upd_regions'
      )
      AND concat_ws(' ', p.qual, p.with_check) LIKE '%is_super_admin%'
  ) THEN
    RAISE EXCEPTION 'Legacy is_super_admin() reference remains in an admin policy';
  END IF;

  IF (SELECT count(*) FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename IN ('districts', 'organizations', 'regions')
        AND p.policyname IN (
          'del_districts', 'ins_districts', 'upd_districts',
          'del_orgs', 'ins_orgs', 'upd_orgs',
          'del_regions', 'ins_regions', 'upd_regions'
        )
        AND concat_ws(' ', p.qual, p.with_check) LIKE '%private.mizan_is_platform_admin%') <> 9 THEN
    RAISE EXCEPTION 'Canonical admin helper was not applied to all nine expected policies';
  END IF;
END
$verify$;

COMMIT;

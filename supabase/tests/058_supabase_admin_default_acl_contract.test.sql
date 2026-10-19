BEGIN;
SELECT plan(3);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole='supabase_admin'::regrole
      AND d.defaclnamespace='public'::regnamespace
      AND d.defaclobjtype='f'
      AND a.grantee IN (
        0,
        (SELECT oid FROM pg_roles WHERE rolname='anon'),
        (SELECT oid FROM pg_roles WHERE rolname='authenticated'),
        (SELECT oid FROM pg_roles WHERE rolname='service_role')
      )
      AND a.privilege_type='EXECUTE'
  ),
  'supabase_admin public-schema function defaults do not grant browser execution'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole='supabase_admin'::regrole
      AND d.defaclnamespace='public'::regnamespace
      AND d.defaclobjtype='r'
      AND a.grantee IN (
        0,
        (SELECT oid FROM pg_roles WHERE rolname='anon'),
        (SELECT oid FROM pg_roles WHERE rolname='authenticated'),
        (SELECT oid FROM pg_roles WHERE rolname='service_role')
      )
  ),
  'supabase_admin public-schema table defaults do not grant browser access'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole='supabase_admin'::regrole
      AND d.defaclnamespace='public'::regnamespace
      AND d.defaclobjtype='S'
      AND a.grantee IN (
        0,
        (SELECT oid FROM pg_roles WHERE rolname='anon'),
        (SELECT oid FROM pg_roles WHERE rolname='authenticated'),
        (SELECT oid FROM pg_roles WHERE rolname='service_role')
      )
  ),
  'supabase_admin public-schema sequence defaults do not grant browser access'
);

SELECT * FROM finish();
ROLLBACK;

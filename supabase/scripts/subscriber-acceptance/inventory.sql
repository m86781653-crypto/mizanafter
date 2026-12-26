-- Catalogue snapshot of effective privileges. Internal call graphs and role
-- impersonation tests are separate acceptance evidence.
SELECT n.nspname AS schema_name, p.oid::regprocedure AS function_identity,
  owner.rolname AS owner, owner.rolsuper AS owner_superuser, owner.rolbypassrls AS owner_bypasses_rls,
  p.proconfig AS function_settings, p.proacl AS explicit_acl,
  EXISTS (
    SELECT FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
    WHERE acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
  ) AS public_execute,
  has_schema_privilege('anon', n.oid, 'USAGE') AND has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_reachable,
  has_schema_privilege('authenticated', n.oid, 'USAGE') AND has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_reachable
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
JOIN pg_roles owner ON owner.oid = p.proowner
WHERE p.prosecdef AND n.nspname !~ '^pg_' AND n.nspname <> 'information_schema'
ORDER BY n.nspname, p.oid::regprocedure::text;

SELECT declaring.rolname AS member_role, inherited.rolname AS granted_role,
  m.admin_option, m.inherit_option, m.set_option
FROM pg_auth_members m JOIN pg_roles declaring ON declaring.oid = m.member
JOIN pg_roles inherited ON inherited.oid = m.roleid
ORDER BY 1, 2;

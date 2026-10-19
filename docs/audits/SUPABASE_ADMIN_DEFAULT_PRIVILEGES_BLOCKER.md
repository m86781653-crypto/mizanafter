# Supabase `supabase_admin` default-privilege blocker

**Status:** unresolved; no production change performed.  
**Observed:** 2026-10-19, against Supabase project `dofteozulbjwnzofcfmo`.

## Evidence

Direct catalog queries against the live project returned:

- `postgres.rolsuper = false`
- `supabase_admin.rolsuper = true`
- No membership edge granting `supabase_admin` to `postgres` was returned by the queried role-membership catalog.
- `pg_default_acl` contains entries for creator role `supabase_admin`, schema `public`, object types table (`r`), sequence (`S`), and function (`f`). These default ACLs include grants for `anon`, `authenticated`, and `service_role`.
- The attempted migration `20261019144000_lock_supabase_admin_public_default_privileges.sql` failed in the clean local Supabase contract run with PostgreSQL SQLSTATE `42501`: `permission denied to change default privileges`.

The failed migration attempted `ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public REVOKE ...`. The migration execution role lacks authority to change another role's default privileges. A migration that simply skips this operation or changes its test to pass would falsely report the security requirement as satisfied.

## Safe disposition

- Removed the unexecutable migration and its test from the unmerged code branch so the clean-room migration chain can be validated again.
- Existing-object privilege hardening remains covered separately by migration `20261019142000_reassert_postgis_client_acl_after_full_chain.sql` and contract `supabase/tests/055_postgis_api_surface_contract.test.sql`.
- This does **not** resolve the live `supabase_admin` default-ACL exposure for future objects. That gap remains an explicit release/security blocker.
- Resolution requires an authorized Supabase project/platform administrator to apply the default-privilege change as `supabase_admin` (or establish an approved role/migration execution mechanism), then verify the resulting `pg_default_acl` rows and rerun the contract tests. No role membership, privilege, or live database change is made by this repository change.

## Verification queries

Read-only queries for an authorized operator:

```sql
select rolname, rolsuper, rolcreaterole
from pg_roles
where rolname in ('postgres', 'supabase_admin');

select member.rolname as member_role, granted.rolname as granted_role
from pg_auth_members m
join pg_roles granted on granted.oid = m.roleid
join pg_roles member on member.oid = m.member
where member.rolname = 'postgres'
  and granted.rolname = 'supabase_admin';

select pg_get_userbyid(d.defaclrole) as creator_role,
       n.nspname as schema_name,
       d.defaclobjtype,
       d.defaclacl
from pg_default_acl d
left join pg_namespace n on n.oid = d.defaclnamespace
where d.defaclrole = 'supabase_admin'::regrole
  and n.nspname = 'public'
order by d.defaclobjtype;
```

Do not mark this item resolved until the catalog evidence shows the intended defaults and the clean migration-chain contract passes.

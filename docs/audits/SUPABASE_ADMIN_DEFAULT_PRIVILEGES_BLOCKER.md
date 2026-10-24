# Supabase PostGIS extension-owned ACL blocker

**Status: OPEN — release/security blocker. No production change performed.**

## Verified evidence

On project `dofteozulbjwnzofcfmo`, read-only catalog checks show:

- PostGIS `3.3.7` is installed in `public` and is not relocatable.
- `supabase_admin` owns all three `public.st_estimatedextent` overloads and `public.spatial_ref_sys`.
- The live privilege checks return `true` for `anon`, `authenticated`, `service_role`, and PUBLIC execution on the three overloads; SELECT on `spatial_ref_sys` is also available to browser roles/PUBLIC.
- The current SQL session is `postgres`, not a superuser, and is not a member of `supabase_admin`.
- CI run 837 for PR #101 reached `055_postgis_api_surface_contract.test.sql`; all four assertions failed. The general MIZAN CI workflow passed, but the database contract did not.

## Official platform constraint

Supabase's official guidance states that extension-owned grants made by `supabase_admin` cannot be revoked by `postgres`; a revoke may appear to complete while leaving the original grant in place. It also states that the `postgres` role cannot join or `SET ROLE` to `supabase_admin`, and that PostGIS cannot be moved with ordinary `ALTER EXTENSION ... SET SCHEMA` because it is not relocatable.

References:

- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema

Consequently, a customer-run SQL script guarded by `current_user = 'supabase_admin'` is not an executable remediation path for the normal project SQL Editor/session. Do not claim it can be run by the project owner unless Supabase explicitly provides a supported privileged operation.

## Safe disposition

1. Keep PR #101 in draft; do not merge or deploy.
2. Keep test 055 strict. Do not suppress, skip, or weaken its four assertions to obtain a green pipeline.
3. Do not run owner-dependent `REVOKE`, `ALTER OWNER`, `GRANT supabase_admin TO postgres`, or `SET ROLE supabase_admin` attempts from the ordinary project session.
4. The supported next remediation path is a Supabase Support/platform-admin request for a supported way to isolate or relocate this non-relocatable PostGIS installation and its extension-owned objects. A schema move or extension recreation can affect dependent columns, indexes, operators, functions, and application references; therefore no such change may be made without a project-specific dependency inventory, a vendor-supported procedure, a rollback plan, and explicit production approval.
5. Before any approved change, inventory SQL and application references to `public` PostGIS types/functions/operators, extension dependencies, Data API exposed schemas, and application search paths. After the vendor-supported change, verify catalog ownership/ACLs and rerun test 055 against the target environment.
6. Keep the production blocker open until there is a documented, vendor-supported resolution and read-only evidence proves the intended access boundary. No support response or successful remediation is claimed here.

## Important distinction

The `supabase_admin` default-privilege ACLs for future objects and the grants on the existing PostGIS objects are related but distinct. Changing default privileges for `postgres` does not remove grants already made on extension-owned objects by `supabase_admin`; it does not satisfy test 055.

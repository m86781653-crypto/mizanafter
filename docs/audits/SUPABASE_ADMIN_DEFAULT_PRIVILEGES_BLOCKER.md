# Supabase PostGIS extension-owned ACL and schema-exposure blocker

**Status: OPEN — release/security blocker. No production change performed.**

## Latest verified evidence (2026-10-24)

On project `dofteozulbjwnzofcfmo`, read-only catalog checks show:

- PostGIS `3.3.7` is installed in `public`; owner is `supabase_admin`.
- The SQL session is `postgres`, not a superuser, and not a member of `supabase_admin`.
- `supabase_admin` owns all three `public.st_estimatedextent` overloads and `public.spatial_ref_sys`.
- The live privilege checks return `true` for `anon`, `authenticated`, and PUBLIC execution on all three overloads; SELECT on `public.spatial_ref_sys` is also available to `anon`, `authenticated`, and PUBLIC.
- Nine ordinary tables have PostGIS-typed columns: `public.assets.location`, `public.customers.location`, `public.faults.location`, `public.meters.location`, `public.projects.location`, `public.service_interruptions.location`, `public.tanks.location`, `public.water_production_meters.location`, and `public.wells.location`.
- Two composite types also contain geometry-typed attributes: `public.geometry_dump` and `public.valid_detail`.
- See [POSTGIS_SCHEMA_MIGRATION_INVENTORY.md](./POSTGIS_SCHEMA_MIGRATION_INVENTORY.md) for the exact read-only inventory, query scope, and safe release gate.

## CI evidence

- Database-contract run 838 for PR #101 completed with failure. It started the local Supabase database, ran test 055, and all four PostGIS API-surface assertions failed. The other listed SQL contract steps passed.
- MIZAN CI run 807 passed.
- These results are for the previous tested code head before the latest documentation-only commits. No workflow run was returned for the latest documentation-only commit, so it must not be represented as a newly passing test run.

## Official platform guidance and root cause

Supabase's current official guidance confirms that grants made by `supabase_admin` on PostGIS objects in `public` cannot be removed by `postgres`; a `REVOKE` may print a warning that the SQL Editor does not show. It also says that the Data API exposure of `public` is the underlying issue and recommends moving PostGIS into the non-exposed `extensions` schema. Since this project has live tables with PostGIS columns, Supabase directs users to contact Support to move the extension rather than dropping and recreating it.

Supabase states that the supported Support move preserves PostGIS columns, data, and indexes, runs in a transaction, and does not restart the database. The documentation says to reconnect application connection pools afterward, check custom login-role search paths and webhook dependencies, keep `extensions` out of exposed Data API schemas, and verify the extension's schema and Security Advisor results.

Official references:

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema
- https://www.postgresql.org/docs/18/sql-revoke.html

## Safe disposition

1. Keep PR #101 in draft; do not merge or deploy.
2. Do not execute owner-dependent `REVOKE`, `ALTER OWNER`, `GRANT supabase_admin TO postgres`, or `SET ROLE supabase_admin` attempts from the ordinary project session.
3. Do not drop/recreate PostGIS in this project. The live tables above depend on geometry/geography types, so that procedure risks dropping columns and dependent indexes/functions/views.
4. The supported next path is a Supabase Support request to move PostGIS to `extensions` while preserving live dependencies. No support request was submitted by this work, and no vendor response is claimed.
5. Do not weaken or skip test 055. Its current assertions check grants on existing objects while PostGIS remains in `public`; after the supported move, the contract must instead verify the intended security boundary (PostGIS not installed in `public`, no PostGIS API objects exposed through `public`, and `extensions` absent from the Data API exposed-schema configuration). Establish a reproducible local test setup with PostGIS in `extensions` before changing this contract.
6. After Support confirms/completes the move, verify the project’s Data API exposed schemas, application search paths and connection pools, webhook dependencies, catalog state, and Security Advisor findings. Run the revised contract suite against the target state.
7. Keep the production blocker open until the supported move and post-change evidence are complete, the contract suite passes, a rollback/recovery plan exists, and explicit production approval has been granted.

## Important distinction

Default privileges for future objects created by `postgres` are separate from grants on existing PostGIS extension objects owned by `supabase_admin`. Changing `postgres` default privileges does not resolve the existing PostGIS exposure and does not satisfy the current release gate.

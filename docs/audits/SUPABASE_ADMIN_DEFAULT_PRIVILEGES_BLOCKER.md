# Supabase PostGIS ACL and schema-migration blocker

**Status: OPEN — release/security blocker. Production was not modified.**

## Latest verified live evidence (2026-10-24)

Project `dofteozulbjwnzofcfmo`:

- PostGIS `3.3.7` is installed in `public`, owned by `supabase_admin`.
- The SQL session is `postgres`, not a superuser and not a member of `supabase_admin`.
- All three `public.st_estimatedextent` overloads remain executable by `anon`, `authenticated`, and PUBLIC.
- `public.spatial_ref_sys` remains selectable by `anon`, `authenticated`, and PUBLIC.
- Nine live tables have geometry/geography columns, and two composite types have geometry attributes. See `POSTGIS_SCHEMA_MIGRATION_INVENTORY.md`.
- Database-contract run 838 failed all four assertions in test 055; MIZAN CI run 807 passed on the earlier tested head. Later docs-only runs 810/841 were in progress at the last verified poll; do not infer success without a final result.

## Supabase Support response — received, not pending

The user reports that Supabase Support has already replied. The substance recorded from that response is:

- PostGIS in `public` leads to grants/access for `anon` and `authenticated`; the relevant objects are owned by `supabase_admin`.
- Do not try to alter those grants from the normal project role.
- Move PostGIS to `extensions`.
- The support response's proposed procedure describes taking a backup, dropping/recreating the extension in the target schema, and restoring data.
- Verify `search_path` and references to `geometry`, `geography`, and PostGIS functions, including schema-qualified references.

This support-specific instruction differs from the current general Supabase public guidance, which describes a Support-assisted move for projects with existing PostGIS columns. Treat the response as project-specific advice, but do not execute destructive steps until the exact operation sequence, dependency preservation, and recovery path have been validated. The full verbatim email text is not reproduced in this repository record; do not represent this summary as a verbatim quote.

## Why no destructive SQL is being run

Nine live application tables use PostGIS types. Dropping/recreating PostGIS can affect extension-owned types, functions, operators, casts, indexes, views, composite types, and application dependencies. A logical data backup alone is not evidence that all extension objects and dependencies can be restored in a valid order.

Therefore:
- Do not run `DROP EXTENSION postgis`, `CREATE EXTENSION postgis SCHEMA extensions`, or restore scripts against production as an exploratory attempt.
- Do not run owner-dependent `REVOKE`, `ALTER OWNER`, `GRANT supabase_admin TO postgres`, or `SET ROLE supabase_admin` attempts from the ordinary project session.
- Do not weaken or skip test 055 merely to make CI green.
- Do not merge or deploy PR #101.

## Required engineering sequence before any production operation

1. Preserve the full Supabase Support response and confirm the precise supported procedure, including whether Support must perform the extension removal/recreation and what exactly “restore data” means for extension-owned objects.
2. Create and verify a recoverable backup using the platform's documented backup/export mechanisms. Record the backup timestamp, scope, retention, and a successful restore test into an isolated non-production database. A backup existing is not enough; restore must be demonstrated.
3. Rehearse the proposed operation in an isolated database with the same PostGIS version, extension schema, migration chain, relevant roles, and representative spatial data. Record pre/post object inventories and validate all spatial columns, indexes, functions, operators, views, composite types, triggers, constraints, and application workflows.
4. Inventory SQL/application references to unqualified PostGIS types/functions, explicit `public.geometry`/`public.geography`, `public.st_*`, role `search_path`, Supabase Data API exposed schemas, and database webhooks.
5. Prepare a versioned, deterministic runbook with prechecks, exact ordered operations, postchecks, a tested rollback/recovery procedure, and an outage/connection-pool plan. Do not improvise commands during the production change.
6. Run test 055 against a reproducible local setup matching the intended schema placement. The final contract should test the actual API exposure boundary, not assume that direct ACL revocation on extension-owned objects is possible.
7. Only after the above evidence exists may a production change be considered, and it still requires the user's explicit written approval. This branch has no authorization to change production.

## Official references

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema

## Current disposition

The root cause is evidenced; the remediation is not complete. No support request is being prepared or requested again. The remaining work is to validate and rehearse the support-recommended migration path safely, then prove the post-change security boundary and application compatibility before any approved production action.

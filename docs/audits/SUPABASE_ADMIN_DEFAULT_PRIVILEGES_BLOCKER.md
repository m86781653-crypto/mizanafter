# Supabase PostGIS ACL and schema-migration blocker

**Status: OPEN — release/security blocker. Production was not modified.**

## Latest verified live evidence (2026-10-24)

Project `dofteozulbjwnzofcfmo`:

- PostGIS `3.3.7` is installed in `public`, owned by `supabase_admin`.
- The SQL session is `postgres`, not a superuser and not a member of `supabase_admin`.
- Direct ACL inspection shows the EXECUTE and SELECT grants were made by `supabase_admin`, including grants to PUBLIC, `anon`, and `authenticated`. The current `postgres` session cannot revoke these owner-granted privileges; adding another ordinary migration REVOKE is not a root fix.
- Nine live tables have geometry/geography columns, and two composite types have geometry attributes.
- Database-contract run **867** on head `5b140c0978a91bab5b348ae6c936163e37391a9a` passed: [run 40113130865](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130865).
- MIZAN CI run **836** on the same head passed: [run 40113130917](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130917).
- `docs/audits/POSTGIS_RELOCATION_PREFLIGHT.sql` was executed as eight separate read-only queries against production; all eight returned successfully. This is inventory evidence only, not proof of safe relocation.
- Passing CI does not override the current production finding. Read-only live checks on 2026-10-24 still confirmed PostGIS in `public`, all three `st_estimatedextent` overloads callable by client roles, and client SELECT on `public.spatial_ref_sys`.

## Supabase Support response — recorded summary

The technical response is recorded under Supabase Support ticket `SU-520440`. Ticket `SU-516461` had only an automated receipt/linking notice. The `SU-520440` response summary says to move PostGIS to `extensions`, not to alter extension-owned grants from the ordinary project role, and describes a backup/drop-recreate/restore procedure plus checks of `search_path` and references to `geometry`, `geography`, and PostGIS functions. This is a summary, not a verbatim transcript.

## Safety gate

Nine production tables use PostGIS types. Dropping/recreating PostGIS can affect extension-owned types, functions, operators, casts, indexes, views, composite types, triggers, constraints, and application dependencies. A backup job is not proof of recoverability until restore succeeds in an isolated non-production database.

- Do not run `DROP EXTENSION postgis`, recreate PostGIS, or restore scripts against production as an exploratory attempt.
- Do not attempt owner-dependent `REVOKE`, `ALTER OWNER`, `GRANT supabase_admin TO postgres`, or `SET ROLE supabase_admin` as `postgres`.
- Do not weaken or skip test 055.
- Do not merge or deploy PR #101.

## Required engineering sequence

1. Preserve the full support response and confirm the exact ordered procedure, including what “restore data” means and whether Supabase must perform privileged extension operations.
2. Create a documented backup and prove restoration into an isolated non-production database.
3. Rehearse the exact operation in isolation with PostGIS 3.3.7 and representative schema/data; validate spatial columns, indexes, functions, operators, views, composite types, triggers, constraints, and application workflows.
4. Inventory SQL/application references to unqualified PostGIS names, `public.geometry`, `public.geography`, `public.st_*`, role/function `search_path`, Data API exposed schemas, and database webhooks.
5. Prepare deterministic prechecks, ordered operations, postchecks, connection-pool handling, and a tested rollback/recovery path.
6. Test the intended API exposure boundary using a reproducible local setup with PostGIS in `extensions`; do not bypass test 055.
7. Production work requires all evidence above, passing tests, and the user's explicit written approval.

## Official references

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema

# Supabase PostGIS ACL and schema-migration blocker

**Status: OPEN — release/security blocker. Production was not modified.**

## Latest verified live evidence (2026-10-25)

Project `dofteozulbjwnzofcfmo`:

- PostGIS `3.3.7` is installed in `public`, owned by `supabase_admin`.
- The SQL session is `postgres`, not a superuser and not a member of `supabase_admin`.
- `pg_extension.extrelocatable` is `false`; the extension cannot be moved by an ordinary `ALTER EXTENSION ... SET SCHEMA` under the current owner/session. No extension metadata, ownership, or grants were changed.
- Fresh extension-membership inventory counted 876 PostGIS objects: 744 functions, 24 types, 3 relations, 26 casts, 51 operators, 14 operator classes, and 14 operator families. Nine production tables have `geography` columns; the two extension composite types `geometry_dump` and `valid_detail` each contain a geometry attribute.
- Fresh `pg_default_acl` inspection found `supabase_admin` defaults in `public` grant all table privileges (`arwdDxtm`), sequence privileges (`rwU`), and function EXECUTE (`X`) to `anon`, `authenticated`, `service_role`, and `postgres`. `postgres` defaults differ: future tables grant only `MAINTAIN` (`m`) to the three API roles, while its sequence/function defaults are limited to `postgres`. This is a separate future-object exposure that ordinary role-level defaults do not fix.
- Direct ACL inspection shows the EXECUTE and SELECT grants were made by `supabase_admin`, including grants to PUBLIC, `anon`, and `authenticated`. The current `postgres` session cannot revoke these owner-granted privileges; adding another ordinary migration REVOKE is not a root fix.
- Nine live tables have geometry/geography columns, and two composite types have geometry attributes.
- Database-contract run **867** on head `5b140c0978a91bab5b348ae6c936163e37391a9a` passed: [run 40113130865](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130865).
- MIZAN CI run **836** on the same head passed: [run 40113130917](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130917).
- `docs/audits/POSTGIS_RELOCATION_PREFLIGHT.sql` was executed as eight separate read-only queries against production; all eight returned successfully. This is inventory evidence only, not proof of safe relocation.
- Passing CI does not override the current production finding. Read-only live checks on 2026-10-24 still confirmed PostGIS in `public`, all three `st_estimatedextent` overloads callable by client roles, and client SELECT on `public.spatial_ref_sys`.

## Supported remediation paths

The current official Supabase PostGIS guide documents two paths for a PostGIS installation that must move schemas:

1. **Preferred candidate: Supabase Support performs the privileged relocation procedure.** The official guide describes a support-run transaction that temporarily sets `pg_extension.extrelocatable`, runs `ALTER EXTENSION postgis SET SCHEMA extensions`, performs the documented extension update sequence, restores `extrelocatable = false`, and commits. This is materially less destructive than dropping and recreating PostGIS because it avoids the documented `DROP EXTENSION ... CASCADE` procedure. It is only a candidate until Supabase confirms that the procedure is applicable to this exact managed instance, extension version, and dependency graph. Do not execute these catalog updates as the project `postgres` role.
2. **Fallback: backup, drop/recreate, and restore.** The official guide documents backing up the database, dropping dependencies and PostGIS, creating PostGIS in `extensions`, then restoring affected data/schema. This path is destructive and must not be attempted on production without a proven isolated rehearsal and a tested recovery path.

Official guide: https://supabase.com/docs/guides/database/extensions/postgis

The recorded technical response under Supabase Support ticket `SU-520440` recommends moving PostGIS to `extensions` and describes backup/drop-recreate/restore plus `search_path` and schema-qualified reference checks. Ticket `SU-516461` had only an automated receipt/linking notice. The `SU-520440` response available in this project record is a summary, not a verbatim transcript. Therefore, confirm with Support whether their privileged relocation path above is suitable before selecting the destructive fallback.

## Safety gate

Nine production tables use PostGIS types. Dropping/recreating PostGIS can affect extension-owned types, functions, operators, casts, indexes, views, composite types, triggers, constraints, and application dependencies. A backup job is not proof of recoverability until restore succeeds in an isolated non-production database.

- Do not run `DROP EXTENSION postgis`, recreate PostGIS, or restore scripts against production as an exploratory attempt.
- Do not attempt owner-dependent `REVOKE`, `ALTER OWNER`, `GRANT supabase_admin TO postgres`, or `SET ROLE supabase_admin` as `postgres`.
- Do not perform direct writes to `pg_extension` or attempt the support-only relocation transaction through the ordinary project SQL role.
- Do not weaken or skip test 055.
- Do not merge or deploy PR #101.

## Required engineering sequence

1. Preserve the full support response and have Supabase confirm whether its documented privileged relocation procedure can be run on this exact project/version. The available support-response summary is not sufficient to assert that confirmation has happened.
2. Establish an isolated rehearsal environment without creating paid resources absent explicit cost approval. The previously attempted Supabase branch creation was blocked by cost confirmation; no branch was created.
3. If Support confirms the privileged relocation path, rehearse it against an isolated representative database or obtain a documented provider-operated rehearsal/rollback plan. If not, rehearse the documented backup/drop/recreate/restore path in isolation.
4. Inventory SQL/application references to unqualified PostGIS names, `public.geometry`, `public.geography`, `public.st_*`, role/function `search_path`, Data API exposed schemas, and database webhooks.
5. Prepare deterministic prechecks, ordered operations, postchecks, connection-pool handling, and a tested rollback/recovery path.
6. Verify spatial values and row counts, indexes, constraints, routines, composite types, and critical MIZAN workflows. Test the intended API exposure boundary with PostGIS in `extensions`; do not bypass test 055.
7. Production work requires all evidence above, passing tests, and the user's explicit written approval. No merge or deployment is authorized by this PR.

## Official references

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema

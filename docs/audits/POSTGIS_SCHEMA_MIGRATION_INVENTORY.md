# PostGIS schema migration dependency inventory

**Evidence date:** 2026-10-25  
**Project:** `dofteozulbjwnzofcfmo`  
**Method:** read-only catalog queries; no production writes.

## Confirmed live extension state

- PostGIS `3.3.7` is installed in `public`, owned by `supabase_admin`.
- Extension dependency membership query returned **876 objects** belonging to PostGIS. This is an extension object inventory signal, not a count of application dependencies. A fresh breakdown returned 744 functions, 24 types, 3 relations, 26 casts, 51 operators, 14 operator classes, and 14 operator families, all extension members in `public` for the functions/types/relations; the membership count is not a full application dependency inventory.
- The SQL session is `postgres`, not a superuser and not a member of `supabase_admin`.
- Direct ACL expansion confirms the EXECUTE grants on all three `public.st_estimatedextent` overloads were granted by `supabase_admin`; the ACLs include PUBLIC, `anon`, `authenticated`, `service_role`, `postgres`, and the owner. `postgres` cannot revoke the owner-granted ACLs.
- Direct ACL expansion confirms SELECT on `public.spatial_ref_sys` was granted by `supabase_admin` to PUBLIC, `anon`, `authenticated`, `service_role`, and `postgres`; `postgres` cannot revoke the owner-granted ACLs.
- Fresh `pg_default_acl` inspection confirmed the documented managed-role defaults: objects that `supabase_admin` creates in `public`, principally extension-owned objects, receive table, sequence, and function grants to API roles. The `postgres` creator defaults differ: future tables grant `MAINTAIN` (`m`) to the three API roles, while its future sequence/function defaults are restricted to `postgres`. Supabase states the `supabase_admin` defaults cannot be changed by project `postgres`; do not treat this as a separate revoke task. Move PostGIS out of exposed `public` through Support. No default-ACL changes were made.
- The SELECT grant on `spatial_ref_sys` is not itself evidence of a leak of MIZAN data: it is the extension's built-in coordinate-system lookup table. The security boundary to prove is that PostGIS objects are no longer in the Data API-exposed `public` schema.
- Live catalog shows `public.geometry_columns` and `public.geography_columns` views, plus `public.geometry_dump` and `public.valid_detail` composite types, all owned by `supabase_admin`.

## Confirmed live geometry/geography columns

| Table | Column | Type |
|---|---|---|
| `public.assets` | `location` | `geography(Point,4326)` |
| `public.customers` | `location` | `geography(Point,4326)` |
| `public.faults` | `location` | `geography(Point,4326)` |
| `public.meters` | `location` | `geography(Point,4326)` |
| `public.projects` | `location` | `geography(Point,4326)` |
| `public.service_interruptions` | `location` | `geography(Point,4326)` |
| `public.tanks` | `location` | `geography(Point,4326)` |
| `public.water_production_meters` | `location` | `geography` |
| `public.wells` | `location` | `geography(Point,4326)` |

These nine ordinary production tables make the drop/recreate procedure high-risk. Catalog output also contains the extension's large graph of dependent types, functions, casts, operators, and operator-family objects; the extension membership count alone is not a full app dependency inventory.

## Search path evidence

Read-only role configuration shows:

- `postgres`: `"$user", public, extensions`
- `supabase_admin`: `"$user", public, auth, extensions`
- `supabase_auth_admin`: `auth`
- `supabase_realtime_admin`: `public, extensions, realtime`
- `supabase_storage_admin`: `storage`

These are role-level settings only. A fresh catalog scan found 89 non-extension functions owned by `postgres` with an explicit function-level `search_path` that does not include `extensions`. The scan searched their definitions for `geometry`, `geography`, and `st_*` tokens; the 15 token matches were false positives such as `st_change_password` and status constants, and none of the scanned definitions contained `geometry` or `geography`. This lowers the known function-level search-path risk but does not replace a source/migration scan or the isolated rehearsal. A complete migration rehearsal must still check function-level `proconfig`, migrations, and application source.

## CI evidence — latest verified head (2026-10-24)

- Head commit `5b140c0978a91bab5b348ae6c936163e37391a9a`: database-contract run **867** completed with **success**; [run 40113130865](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130865). MIZAN CI run **836** completed with **success**; [run 40113130917](https://github.com/m86781653-crypto/mizanafter/actions/runs/40113130917).
- Added and executed `docs/audits/POSTGIS_RELOCATION_PREFLIGHT.sql` against production as eight separate read-only catalog queries; all eight queries completed successfully. This improves dependency evidence but is not a backup/restore rehearsal and does not change production.
- These CI results prove the branch passes against the fresh local Supabase bootstrap. They do **not** prove production is fixed: the live project still has PostGIS in `public` and exposed client privileges, confirmed by read-only SQL on 2026-10-24. Keep test 055 strict and the release/security blocker open until production remediation is rehearsed safely.

## Support response and implications

The recorded technical reply is under Supabase Support ticket `SU-520440`. Ticket `SU-516461` had only an automated receipt/linking notice, not a technical response. The recorded summary of `SU-520440` says to move PostGIS to `extensions`, avoid trying to alter extension-owned grants as `postgres`, and describes a backup/drop-recreate/restore procedure plus checking `search_path` and references to `geometry`, `geography`, and PostGIS functions. This is a summary, not a verbatim transcript.

Dropping/recreating PostGIS may affect its extension-owned types, functions, operators, casts, indexes, views, composite types, triggers, constraints, and application dependencies. A backup job is not proof of recoverability until a restore succeeds in an isolated non-production database.

## Required work before production operation

1. Preserve the original support response and validate the exact ordered procedure, particularly what “restore data” means and whether any privileged extension operation must be performed by Supabase.
2. Inventory every live relation/column using geometry, geography, raster, or PostGIS composite types; indexes; constraints; defaults; triggers; views/materialized views; user-defined functions; operators/casts; and dependent extensions.
3. Search migrations and application source for `public.geometry`, `public.geography`, `public.st_*`, unqualified PostGIS names, and explicit `search_path` assumptions. Inspect function-level `proconfig`, custom login-role search paths, Data API exposed schemas, and database webhooks.
4. Create a documented backup and prove restoration into an isolated non-production database. Verify spatial values, row counts, indexes, constraints, and critical MIZAN workflows.
5. Rehearse the exact support procedure in that isolated environment using PostGIS 3.3.7 and a representative schema. Record pre/post object inventories, logs, failures, elapsed time, and a tested rollback/recovery path.
6. Keep `extensions` out of Data API exposed schemas and prove the intended API boundary.
7. Keep test 055 strict. Only after the local test setup accurately represents the target schema may the contract be changed from direct-ACL assumptions to assertions about schema placement and Data API exposure.
8. Do not run destructive commands in production, merge PR #101, or deploy until the rehearsal and recovery are proven, all checks pass, and explicit written production approval is given.

## References

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect

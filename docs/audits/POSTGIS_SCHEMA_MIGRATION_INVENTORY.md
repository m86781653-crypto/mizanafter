# PostGIS schema migration dependency inventory

**Evidence date:** 2026-10-24  
**Project:** `dofteozulbjwnzofcfmo`  
**Mode:** read-only catalog queries; no production writes.

## Confirmed live state

- PostGIS version `3.3.7`, installed in `public`, owned by `supabase_admin`.
- Current SQL session is `postgres`, not superuser and not a member of `supabase_admin`.
- The three `public.st_estimatedextent` overloads remain executable by `anon`, `authenticated`, and PUBLIC.
- `public.spatial_ref_sys` remains selectable by `anon`, `authenticated`, and PUBLIC.
- Database-contract run 838 failed all four assertions in test 055. MIZAN CI run 807 passed on the earlier tested head. Later documentation-only workflow runs were not yet confirmed green at the last poll.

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

The catalog also reports composite types `public.geometry_dump` and `public.valid_detail` with geometry-typed attributes. These are not ordinary tables.

The dependency queries did not return PostGIS-dependent extension rows, and the view-definition heuristic returned no views/materialized views. Those empty results are bounded to the exact catalog queries used; they do not prove absence of every SQL or application dependency.

## Support response and implications

The user confirms a project-specific Supabase Support reply has already been received. Its recorded guidance says to move PostGIS to `extensions`, use a backup followed by dropping/recreating the extension and restoring data, and verify `search_path` plus `geometry`, `geography`, and PostGIS function references. This is a summary, not a verbatim transcript.

The suggested drop/recreate route is potentially destructive because the live tables above depend on PostGIS types. It must not be run against production until the exact support procedure is clarified and rehearsed in an isolated environment with a proven restore and rollback. Do not issue speculative SQL or attempt ACL/ownership changes as `postgres`.

## Read-only inventory still required before a rehearsed migration

- Every live relation/column using geometry, geography, raster, or PostGIS composite types.
- All indexes, constraints, defaults, triggers, views/materialized views, SQL functions, operators, casts, and dependent extensions referencing PostGIS objects.
- Application source and generated SQL containing `public.geometry`, `public.geography`, `public.st_*`, unqualified PostGIS names, or assumptions about `search_path`.
- Supabase Data API exposed schemas and any database webhooks or custom login-role search paths.
- Backup/restore coverage for data and extension-owned objects, validated by an actual restore into an isolated database.

## Release gate

Do not drop/recreate PostGIS, run production migrations, weaken test 055, merge PR #101, or deploy until:
1. Support's precise procedure is recorded and its prerequisites are understood.
2. A backup has been successfully restored in an isolated non-production environment.
3. The full procedure is rehearsed with the same extension version and dependency shape.
4. Pre/post inventories, application compatibility, search paths, Data API exposure, and recovery are verified.
5. Test 055 is adapted only after the local test setup correctly represents the target schema and verifies the intended API exposure boundary.
6. The user has given explicit written approval for the production operation.

## References

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://www.postgresql.org/docs/18/sql-revoke.html

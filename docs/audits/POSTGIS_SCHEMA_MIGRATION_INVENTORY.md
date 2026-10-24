# PostGIS schema-migration dependency inventory

**Evidence date:** 2026-10-24  
**Project:** `dofteozulbjwnzofcfmo`  
**Mode:** read-only catalog queries only; no production writes were performed.

## Confirmed live state

- PostGIS version: `3.3.7`.
- Extension schema: `public`.
- Extension owner: `supabase_admin`.
- SQL session: `postgres`; not a superuser and not a member of `supabase_admin`.
- The three `public.st_estimatedextent` overloads remain executable by `anon`, `authenticated`, and PUBLIC.
- `public.spatial_ref_sys` remains selectable by `anon`, `authenticated`, and PUBLIC.
- Latest database-contract workflow run 838 reached test 055. All four assertions failed; other listed SQL contracts passed. The MIZAN CI workflow run 807 passed.
- No workflow run was returned for the documentation-only commit `4cb9e2a3dcc4d5bd609bdf04a47ef185efe3d90c`; do not infer that commit has passed CI.

## Geometry/geography dependency evidence

The live catalog query found these nine ordinary tables with PostGIS-typed columns:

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

The catalog also reports two composite types with geometry-typed attributes: `public.geometry_dump` and `public.valid_detail`. They are not ordinary tables (`pg_class.relkind = 'c'`).

The dependency query did not return PostGIS-dependent extension rows, and the view-definition heuristic returned no views/materialized views. These empty results are limited to the exact catalog queries used; they are not a claim that every possible SQL or application dependency has been proven absent. The live tables above are sufficient to rule out the simple drop/recreate procedure as a safe self-service option.

## Officially supported remediation path

Supabase's current Security Advisor guidance says:

- When application tables have PostGIS columns, contact Supabase Support to move PostGIS to the `extensions` schema.
- The Support move is performed without dropping the extension; the documentation says tables retain PostGIS columns, data, and indexes, views continue to work, the move runs in one transaction, and it does not restart the database.
- Do not attempt ordinary `ALTER EXTENSION postgis SET SCHEMA extensions`; PostGIS is non-relocatable.
- Do not drop/recreate PostGIS in this project: that path drops dependent PostGIS columns, indexes, views, functions, and dependent extensions, and is unsuitable for these live tables without a separate restore procedure.
- After Support moves the extension, restart application connection pools so existing connections stop looking for `public.spatial_ref_sys`. Check any custom login-role search paths and any database webhooks that use PostGIS types.
- Keep `extensions` out of the Data API exposed-schema list. Moving the extension does not itself revoke object ACLs; it removes those objects from the exposed `public` API surface.

Official references:
- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://www.postgresql.org/docs/18/sql-revoke.html

## Release gate and test semantics

The current test 055 asserts that grants on existing extension-owned objects in `public` are absent. That assertion correctly fails against the current live state, but it is not the right final contract after the officially recommended schema move: Supabase documents that grants may remain on extension objects after the move while the Data API cannot access them because `extensions` is not exposed.

Do not weaken or skip test 055. Before changing it, establish a reproducible local test setup where PostGIS is installed in `extensions`, then revise the contract to verify the intended boundary: PostGIS is installed outside `public`; its catalog/function objects are absent from `public`; and the `extensions` schema is not exposed by the project's Data API configuration. The local migration chain and deployment process must be made consistent with that target without attempting to move the live extension through a normal application migration.

Do not merge or deploy until:
1. Supabase Support confirms/completes the supported move for this project.
2. Application code, function search paths, connection pools, and any webhook dependencies are checked.
3. The project's Data API exposed schemas are verified and `extensions` remains unexposed.
4. Read-only post-change catalog checks and the corrected contract test pass.
5. A rollback/recovery plan and explicit production approval exist.

No support ticket was submitted by this work, no support response is claimed, and no production modification was made.

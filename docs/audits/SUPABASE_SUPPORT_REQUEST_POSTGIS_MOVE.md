# Supabase Support request — move existing PostGIS safely

**Purpose:** request the vendor-supported, non-destructive move of the existing PostGIS extension from `public` to the non-exposed `extensions` schema.

**Project ref:** `dofteozulbjwnzofcfmo`  
**Current extension:** PostGIS `3.3.7`  
**Current schema / owner:** `public` / `supabase_admin`  
**Application state:** live production project; production change must preserve service availability and existing spatial data.

## Request text

Hello Supabase Support,

Please advise and, if supported, perform the documented Support-assisted move of PostGIS from `public` to `extensions` for project `dofteozulbjwnzofcfmo`.

Our read-only catalog checks confirm that PostGIS 3.3.7 is installed in `public` and owned by `supabase_admin`. The `postgres` session is not a superuser and is not a member of `supabase_admin`, so revoking extension-owned grants from the normal SQL Editor/migration role does not remove the grants. The three `public.st_estimatedextent` overloads remain executable by `anon`, `authenticated`, and PUBLIC, and `public.spatial_ref_sys` remains selectable by those roles.

The project has existing production geometry/geography columns in nine ordinary tables: `assets.location`, `customers.location`, `faults.location`, `meters.location`, `projects.location`, `service_interruptions.location`, `tanks.location`, `water_production_meters.location`, and `wells.location`. We therefore do not want to drop/recreate PostGIS ourselves or attempt unsupported ownership/ACL changes.

Please confirm the supported procedure and preconditions, then move the extension to `extensions` using the documented Support-assisted method that preserves the existing columns, data, indexes, views, and dependent objects. Please confirm whether any application connection-pool reconnection, role search_path, Data API schema configuration, or webhook follow-up is required for this specific project, and provide post-change verification evidence or exact read-only checks.

We will keep `extensions` out of the Data API exposed schemas. We will not make application or production changes until the supported procedure and required compatibility steps are understood and explicitly approved. Please advise on the safest sequence and any rollback/recovery considerations for this live project.

Official guidance consulted:
- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis

Thank you.

## Important

This file is a draft request only. It has not been submitted. No support ticket ID or vendor response is claimed. Do not treat its existence as approval or proof of a completed migration.

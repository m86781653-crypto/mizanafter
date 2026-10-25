# Supabase Support response record and PostGIS remediation gate

**Purpose:** record the project-specific support guidance already received and define the safe engineering work that remains. This is not a new support request.

**Project ref:** `dofteozulbjwnzofcfmo`  
**Support ticket with technical response:** `SU-520440`  
**Related ticket `SU-516461`:** automated receipt/linking notice only; no technical response recorded.  
**Current live extension:** PostGIS `3.3.7`, schema `public`, owner `supabase_admin`.

## Support response — recorded summary

The user confirms that Supabase Support has replied in the prior conversation. The response's substance, as captured in the conversation, is:

- PostGIS installed in `public` causes grants/access for `anon` and `authenticated`; relevant extension objects are owned by `supabase_admin`.
- Do not attempt to change those grants directly from the ordinary project SQL role.
- Move PostGIS to the `extensions` schema.
- The response describes a procedure involving a backup, dropping/recreating the extension in the target schema, and restoring data.
- Verify `search_path` and references to `geometry`, `geography`, and PostGIS functions, including schema-qualified references.

This is a summary of the response, not a verbatim transcript. Do not claim exact quoted wording from this file.

## Current official guidance update (2026-10-25)

The current Supabase Knowledge Base article `Security Advisor flags spatial_ref_sys and other PostGIS objects in the public schema` distinguishes projects with PostGIS-typed columns from projects without them. For projects with geometry/geography columns, it directs the user to ask Supabase Support to move PostGIS without dropping it; the provider operation is described as transactional and preserves the spatial columns, data, indexes, and dependent views. The published operation temporarily makes the extension relocatable, moves it to `extensions`, runs the documented extension update sequence, restores the non-relocatable flag, and commits.

This project has nine live geography columns and two PostGIS composite types, so the support-operated relocation is the preferred path. The older SU-520440 response summary describes backup/drop/recreate/restore, but it does not prove the current support-operated path was performed or approved. The follow-up required is to ask Support to perform/confirm the current non-destructive relocation on project `dofteozulbjwnzofcfmo`, PostGIS `3.3.7`, and confirm post-change verification. Do not execute the support-only catalog transaction as `postgres`.

The same current KB explains that the `supabase_admin` default ACLs cannot be changed by the project `postgres` role and apply to objects created by that internal role, principally extension-owned objects. Moving PostGIS out of the Data API-exposed `public` schema is the supported fix; repeated direct `REVOKE` or default-privilege attempts are not.

Official current references:
- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/kb/troubleshooting/cant-change-the-default-privileges-of-supabase_admin-in-the-public-schema

## Ready-to-send follow-up for existing ticket SU-520440

> Please follow up on the existing PostGIS support case for project `dofteozulbjwnzofcfmo`. The current live project has PostGIS 3.3.7 installed in `public`, owned by `supabase_admin`, with `extrelocatable=false`. Nine production tables contain `geography` columns, and the PostGIS composite types `geometry_dump` and `valid_detail` are present. The project SQL role `postgres` is not a member of `supabase_admin` and cannot safely perform the relocation.
>
> Supabase's current public KB directs projects with PostGIS-typed columns to ask Support to move PostGIS to the non-exposed `extensions` schema without dropping/recreating it. Please confirm and perform the supported, transactional relocation for this exact project/version, preserving all spatial columns, row data, indexes, views, functions, composite types, and dependencies. Please do not use `DROP EXTENSION ... CASCADE` as the routine path.
>
> After the operation, please provide the resulting extension schema/version and confirmation that the operation completed atomically without a database restart or partial state. We will independently verify the extension schema, all geometry/geography columns, dependent objects, and that `extensions` is not exposed through the Data API. We understand grants may remain on extension objects; the acceptance criterion is that those objects are no longer reachable through the exposed `public` API schema.
>
> Please also confirm whether any application-level `search_path` or schema-qualified references need adjustment based on the live dependency inventory.

This is prepared text only; it has **not** been sent. No support-side operation or production change has been performed.

## Critical engineering interpretation

The project has nine live tables with PostGIS-typed columns and two composite types with geometry-typed attributes. Dropping/recreating the extension can affect types, functions, operators, casts, indexes, views, composite types, triggers, constraints, and application SQL. A database backup is not proven recoverable until a restore is completed successfully in an isolated non-production database.

The support response is the project-specific direction to validate. Do not reinterpret it as permission to perform destructive operations immediately. No production operation is authorized by this record.

## Work sequence before any production operation

1. Preserve the original support message in the user's support conversation and confirm the exact order of operations, especially what the response means by “restore data” and whether Supabase must perform any privileged extension operation.
2. Capture a read-only pre-change inventory of the extension version/schema/owner, extension-owned objects, all PostGIS typed columns, indexes, constraints, functions, views, triggers, composite types, casts/operators, dependent extensions, Data API exposed schemas, custom role search paths, and database webhooks.
3. Create a backup using the documented platform-supported mechanism, record its timestamp and scope, then restore it to an isolated non-production project. Verify row counts, spatial values, indexes, constraints, and critical MIZAN workflows. Do not treat a successful backup job alone as proof.
4. Rehearse the exact support-recommended procedure in isolation with PostGIS 3.3.7 and a representative schema. Record every command, expected output, object counts, failures, elapsed time, and a tested rollback/recovery path. Never improvise the sequence against production.
5. Audit application source and SQL for `public.geometry`, `public.geography`, `public.st_*`, unqualified PostGIS references, and explicit `search_path` assumptions. Confirm connection pools are reconnected after the change if required.
6. Ensure `extensions` is not in the Data API exposed-schema configuration. Verify the resulting API boundary with direct read-only catalog checks and API-level tests.
7. Keep test 055 strict. Its current implementation asserts that grants on specific objects in `public` are absent. If the intended fix is schema isolation, establish a reproducible local test environment matching the target schema first, then revise the test to assert the real security boundary instead of masking failures.
8. Only after rehearsal, backup-restore validation, dependency checks, and rollback proof may a production plan be proposed. Production execution remains blocked until explicit written approval from the user.

## Current evidence

- Read-only live inventory: `POSTGIS_SCHEMA_MIGRATION_INVENTORY.md`.
- Release/security blocker: `SUPABASE_ADMIN_DEFAULT_PRIVILEGES_BLOCKER.md`.
- Latest verified live ACL state still shows the browser roles/PUBLIC have access to the three `st_estimatedextent` overloads and `spatial_ref_sys`.
- Database-contract run **861** on head `6a8525858143e4cc3fed6ca682c174c22bcac6d0` passed test 055 against a fresh local Supabase bootstrap. MIZAN CI run **830** also passed. These results do not establish that the live project has been remediated; read-only production checks on 2026-10-24 still confirmed PostGIS in `public`, three client-executable `st_estimatedextent` overloads, and client SELECT on `public.spatial_ref_sys`.
- No production SQL changes, extension drops/recreates, data restores, or deployments were performed as part of this work.

## Official general references

- https://supabase.com/kb/troubleshooting/security-advisor-flags-spatial_ref_sys-and-other-postgis-objects-in-the-public-schema
- https://supabase.com/docs/guides/database/extensions/postgis
- https://supabase.com/kb/troubleshooting/revoking-privileges-on-storage-pg_cron-vault-and-extension-objects-has-no-effect

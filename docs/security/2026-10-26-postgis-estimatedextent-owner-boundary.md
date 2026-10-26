# MIZAN AI — Supabase Security Baseline: PostGIS Estimated Extent

**Date:** 2026-10-26  
**Scope:** Evidence-only security work on an isolated branch. No production database, grants, migrations, application deployment, or production data were changed by this document.  
**Production project:** Supabase ref `dofteozulbjwnzofcfmo`  
**Related support case:** `SU-516461`  
**Related existing contract:** `supabase/tests/055_postgis_api_surface_contract.test.sql`

## Executive finding

The live production catalog currently contains three `public.st_estimatedextent` overloads. All three are owned by `supabase_admin`, are marked `SECURITY DEFINER`, and report `EXECUTE` privileges for both `anon` and `authenticated`. Their function-level configuration is null in the observed catalog query. This is a confirmed excessive-privilege surface in the exposed `public` schema. The query establishes the catalog privilege state; it does **not** by itself prove successful unauthenticated HTTP invocation, data disclosure, or a concrete exploit.

The existing clean-room database contract asserts that PostGIS belongs in the non-exposed `extensions` schema and that no `st_estimatedextent` overload remains in `public`. The live production catalog observation does not match that expected contract.

## Prioritized findings

### SEC-POSTGIS-001 — Public SECURITY DEFINER extension functions remain executable by anon

- **Disposition:** **Accepted Risk — Deferred P0 by explicit product-owner decision dated 2026-10-26.** This is a governance disposition, not a technical remediation or evidence that the exposure is safe.
- **Priority:** P0 accepted/deferred; exploit impact remains unproven.
- **Evidence observed:** Three `public.st_estimatedextent` overloads; owner `supabase_admin`; `prosecdef = true`; `has_function_privilege('anon', ..., 'EXECUTE') = true`; same privilege check is true for `authenticated`.
- **Why it matters:** A privileged function in an API-exposed schema with anonymous execution creates an unauthenticated callable surface. The actual endpoint reachability and information returned must be tested separately before claiming an exploit or data leak.
- **Root-cause boundary:** The extension and functions are owned by `supabase_admin`, not the application's ordinary migration role. Existing attempts to revoke privileges do not constitute proof of remediation; the live catalog is the authority.
- **Owner decision:** Do not attempt to remediate PostGIS or change extension/function ownership while this accepted-risk decision is in force. Do not alter its grants, schema placement, or definitions as part of this security branch.
- **Deferred follow-up condition:** Reopen only after a new explicit owner decision authorizes a provider-supported remediation plan. The risk remains open and is not considered technically closed.

### SEC-PRIVATE-001 — Two private SECURITY DEFINER routines have anon EXECUTE ACLs

- **Priority:** P2 / defense-in-depth follow-up, subject to endpoint reachability validation.
- **Evidence observed:** `private.mizan_household_history_sync` and `private.mizan_validate_production_measurement_scope` are marked `SECURITY DEFINER` and the privilege check reports `anon EXECUTE = true`.
- **Mitigating catalog state observed:** `anon` has no `USAGE` on schema `private`; the three observed `private` tables have RLS enabled, and the catalog checks showed no `anon` schema usage or table SELECT. These facts reduce the apparent direct API surface but do not replace function-body and API exposure review.
- **Required next evidence:** Inspect exact function identities/signatures, function bodies, inherited grants, schema exposure configuration, and all call paths. Only then determine whether an ACL correction is needed. No blanket revocation is authorized by this finding alone.

### DATA-DRIFT-001 — Live private table definitions are not fully reproducible from migrations

- **Priority:** P1 release-governance/data-recovery gap.
- **Evidence in repository:** Migration `20261021130304_enable_rls_on_private_operational_tables.sql` explicitly records that `private.admin_password_reset_tokens` and `private.customer_household_history` existed in the live database without corresponding CREATE TABLE migrations in the reviewed migration chain.
- **Observed protection:** Both tables currently have RLS enabled; the observed `private` schema has no `anon` USAGE and no `anon`/ `authenticated` table SELECT.
- **Risk statement:** Missing authoritative table definitions make clean-room reconstruction and schema-drift verification incomplete. This is not evidence that the tables are currently readable by anonymous users.
- **Required next evidence:** Recover authoritative definitions, constraints, indexes, triggers, grants, policies, and dependencies from the live catalog; reconcile them against source-controlled migrations; then create a reviewed forward-only reconstruction migration without modifying production records.

## Owner decision and risk acceptance record

- **Decision date:** 2026-10-26.
- **Decision owner:** Product owner (explicit instruction in the current conversation).
- **Decision:** Accept the observed PostGIS `st_estimatedextent` privilege/ownership exposure as **Accepted Risk — Deferred P0**. No ownership change or technical remediation is authorized in this workstream.
- **Scope of acceptance:** Deferral only; the catalog findings and uncertainty about actual API reachability remain recorded. This does not mean the exposure is harmless or that an exploit was demonstrated.
- **Reopen trigger:** Explicit owner authorization to resume the PostGIS remediation.

## Safe remediation sequence

1. Keep this work on an independent security branch.
2. Preserve raw catalog evidence and exact overload identities in review notes.
3. Resolve the `supabase_admin` ownership boundary through a documented supported route before attempting privilege-changing DDL.
4. Implement the smallest source-controlled change only after the correct owner/privilege path is established.
5. Add/adjust clean-room contracts; verify all required CI checks.
6. Re-query production read-only after any separately approved production remediation. Do not treat clean-room tests as proof of live production state.
7. Do not merge or deploy this security branch without review of the actual diff and passing checks.

## Evidence limitations

- No HTTP invocation of `st_estimatedextent` was performed as part of this baseline.
- No claim is made that the function returned sensitive data or that an attacker exploited it.
- No attempt was made to alter the extension owner, production grants, schema exposure, or function definitions.
- The observed `EXECUTE` ACL and `SECURITY DEFINER` attributes are sufficient to prioritize investigation, but not sufficient to claim a demonstrated breach.

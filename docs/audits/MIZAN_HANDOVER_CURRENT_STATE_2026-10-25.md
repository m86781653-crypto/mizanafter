# MIZAN AI — Current Handover Evidence Snapshot

**Snapshot date:** 2026-10-25  
**Repository:** `m86781653-crypto/mizanafter`  
**Production Supabase project:** `dofteozulbjwnzofcfmo`  
**Approved Vercel project:** `mizanafterv1`  
**Purpose:** Fresh, read-only release-gate evidence. This record does not authorize merge, migration, production write, or deployment.

## Executive disposition

**Production handover remains BLOCKED.** The current evidence shows unresolved PostGIS execution grants, migration-history/schema-effect divergence, an active-project authorization gap in the live helper, a customer/invoice cascade path, and a live operational-role snapshot that does not match the four-role contract. Payment replay hardening and Copilot completeness/scope fixes exist only in unmerged review branches. No production write was performed during this snapshot.

## Repository and migration inventory

| Evidence | Current observation |
|---|---|
| SQL migration files on `main` | 132 |
| Live migration-history records | 164 |
| Latest live migration record | `20261021130304 — enable_rls_on_private_operational_tables` |
| Repository files with at least one normalized live-name match | 105 |
| Live records with at least one normalized repository-name match | 117 |
| Repository files with no normalized live-name match | 27 |
| Live records with no normalized repository-name match | 47 |
| Duplicate normalized live-name groups | 12 |

Normalization lowercases names; strips a leading 8–14 digit timestamp, an optional 1–3 digit sequence prefix, a trailing 8–14 digit timestamp, an optional 1–3 digit suffix, punctuation, and separators. This is a reproducible **name-level** reconciliation only. Matching is many-to-many and does **not** prove SQL-body equivalence, successful application, or whether an unmatched file is pending. Do not compare version strings as if repository filename timestamps and live history versions were a canonical shared identifier.

### Duplicate normalized live-name groups

| Normalized migration name | Live history records |
|---|---|
| `authprovisioninghardening` | `20260924193943` / `auth_provisioning_hardening`; `20260924194019` / `auth_provisioning_hardening_020` |
| `criticaltableprivilegeminimization` | `20260924200401` / `024_critical_table_privilege_minimization`; `20260925205337` / `critical_table_privilege_minimization_033`; `20260925212843` / `critical_table_privilege_minimization` |
| `enforcesubtenantoperationalroles` | `20260925201955` / `enforce_subtenant_operational_roles`; `20260925212815` / `enforce_subtenant_operational_roles` |
| `lockdownsecuritydefinerfunctionexecution` | `20260925204608` / `lock_down_security_definer_function_execution`; `20260925212832` / `lock_down_security_definer_function_execution` |
| `hardenprofileroleimmutabilityforclients` | `20260925204732` / `harden_profile_role_immutability_for_clients`; `20260925212837` / `harden_profile_role_immutability_for_clients` |
| `enforceoperationalrpcwriteboundaries` | `20260925211241` / `enforce_operational_rpc_write_boundaries`; `20260925212922` / `enforce_operational_rpc_write_boundaries` |
| `bindinvoicetomrxreading` | `20260926161627` / `bind_invoice_to_mrx_reading`; `20260926161641` / `bind_invoice_to_mrx_reading` |
| `hardenproductionmeasurementcaptureauthority` | `20260930174012` / `harden_production_measurement_capture_authority`; `20260930195012` / `20260930210000_harden_production_measurement_capture_authority` |
| `hardeninterruptionevidencefunction` | `20260930174030` / `harden_interruption_evidence_function`; `20260930195019` / `20260930210100_harden_interruption_evidence_function` |
| `hardeninterruptionevidencegrants` | `20260930174118` / `harden_interruption_evidence_grants`; `20260930195026` / `20260930210200_harden_interruption_evidence_grants` |
| `hardenpostgismetadatadmlboundary` | `20260930174318` / `harden_postgis_metadata_dml_boundary`; `20260930195034` / `20260930210400_harden_postgis_metadata_dml_boundary` |
| `enforceproductionmeterphysicalidentity` | `20260930174644` / `enforce_production_meter_physical_identity`; `20260930195037` / `20260930210500_enforce_production_meter_physical_identity` |

### Repository migration files with no normalized live-name match (27)

- `20260919194212_001_core_schema`
- `20260922131354_002_auth_and_project_isolation`
- `20260923124051_003_sequences`
- `20260923143121_004_project_sequences`
- `20260925210000_reconcile_platform_admin_role_model`
- `20260925212500_restore_tenant_hierarchy_prerequisites`
- `20260925213200_restore_permission_catalog`
- `20260925214200_reconstruct_governed_database_objects`
- `20260925214250_restore_role_catalog`
- `20260925214275_restore_permission_catalog`
- `20260926011000_finalize_update_write_boundaries`
- `20260926180000_maintenance_work_order_governance`
- `20260926230000_establish_central_governance_role_model`
- `20260927223000_grant_authenticated_profile_policy_helpers`
- `20260928020000_align_subtenant_operational_role_invariant`
- `20260928033000_enforce_subtenant_project_profile_tenancy`
- `20260928035000_finalize_private_authorization_boundary`
- `20260928060000_unify_customer_meter_intake`
- `20260928060100_maintenance_memo_lifecycle`
- `20260929003000_automatic_customer_meter_link_date`
- `20260929010000_repair_audit_logs_user_index`
- `20260929015000_repair_audit_lineage_columns`
- `20260930175500_retire_legacy_interruption_rpc_paths`
- `20260930235000_revoke_public_structural_table_privileges`
- `20261017170000_require_active_project_tenant_for_access`
- `20261017180000_preserve_customer_financial_history`
- `20261018150000_add_meter_reading_client_capture_id`

### Live migration records with no normalized repository-name match (47)

- `20260924191021` — `api_privilege_hardening`
- `20260924191025` — `rls_and_query_plan_hardening`
- `20260924192155` — `lock_down_internal_auth_helpers`
- `20260924192232` — `tighten_security_definer_search_path`
- `20260924192316` — `lock_down_public_default_privileges`
- `20260924193943` — `auth_provisioning_hardening`
- `20260924194019` — `auth_provisioning_hardening_020`
- `20260924194117` — `tenant_policy_runtime_fix_021`
- `20260924194157` — `audit_writer_022`
- `20260924194332` — `audit_fk_immutability_023`
- `20260924213814` — `025_mrx_meter_identity_verification`
- `20260924214229` — `drop_legacy_mrx_capture_signature`
- `20260925134447` — `mrx_idempotency_authorization_order_027`
- `20260925134538` — `restrict_postgis_estimatedextent_rpc_surface_028`
- `20260925134551` — `remove_postgis_estimatedextent_public_execute_028_fix`
- `20260925142316` — `explicit_anon_rpc_hardening_029`
- `20260925143834` — `030_subscriber_single_page_data_model`
- `20260925144036` — `031_meter_identity_and_active_link_integrity`
- `20260925150650` — `hierarchical_tenant_governance`
- `20260925201333` — `service_interruptions_audit_timestamps`
- `20260925202453` — `032_service_interruptions_fk_indexes_and_profiles_rls_initplan`
- `20260925204926` — `lock_down_mizan_has_permission_execution`
- `20260925212008` — `034_lock_operational_billing_rpc_execution`
- `20260925212955` — `lock_down_postgis_estimatedextent_execution`
- `20260926151718` — `lock_down_postgis_estimatedextent_execute_final`
- `20260926152316` — `lock_down_private_trigger_helpers_execute`
- `20260926163619` — `harden_postgis_estimatedextent`
- `20260926164025` — `harden_postgis_catalog_and_index_integrity`
- `20260926181010` — `20260926234500_finalize_subtenant_user_claim_flow`
- `20260926181141` — `20260926235500_complete_subtenant_project_baseline_provisioning`
- `20260927190248` — `fix_profiles_self_read_for_authenticated_users`
- `20260927190409` — `restore_profiles_authenticated_select_grant`
- `20260927203014` — `fix_subtenant_provision_extension_qualification`
- `20260928134659` — `20260928062000_unified_subscriber_maintenance_workflows`
- `20260928134902` — `20260928063000_automatic_interruption_numbering`
- `20260928135219` — `20260928064000_fix_unified_meter_creation_flag`
- `20260928135631` — `20260928060000_unify_customer_meter_and_maintenance_records`
- `20260928154457` — `fair_variable_period_billing_20260928_v2`
- `20260929145247` — `20260929160000_lock_postgis_client_surface_parity`
- `20260929145409` — `20260929160500_explicit_postgis_client_grants_lockdown`
- `20260929211752` — `revoke_anon_postgis_estimatedextent`
- `20260929215432` — `remove_public_structural_privileges_final`
- `20260929215439` — `revoke_postgis_extent_client_execution_final`
- `20260930145201` — `retire_legacy_service_interruption_rpc_paths`
- `20260930152617` — `retire_legacy_operational_rpc_paths_live`
- `20260930174339` — `align_operational_reporting_and_water_balance_semantics`
- `20261021130304` — `enable_rls_on_private_operational_tables`

### Known effect mismatches confirmed by live catalog inspection

1. `private.mizan_can_access_project(uuid)` currently allows the direct tenant branch when the project tenant equals the user's tenant, but does not require the project status or that tenant status to be active in that branch. The sub-tenant/parent branch does check active tenant status.
2. `public.invoices` has both `invoices_customer_id_fkey ON DELETE CASCADE` and `fk_invoices_project_customer ON DELETE NO ACTION`. The legacy cascade remains present and can undermine preservation of customer financial history if that FK path is exercised.
3. The live migration history does not establish that all repository fixes were applied. The full SQL-body/effect matrix must distinguish absent behavior from already-present schema objects and from changes applied under a differently named/versioned record.
4. PR #110's clean-chain tests pass, but the migration ledger is divergent: 27 repository files have no normalized live-name match and 47 live records have no normalized repository-name match under the documented normalization, with 12 duplicate normalized live-name groups. Do not run production `db push`, use `--include-all`, or run `supabase migration repair` until every mismatch is reconciled against the live catalog and the intended deployment order is proven.

### Additional live-effect checks for PR #110 migration candidates (read-only, 2026-10-25)

| Candidate migration | Current live catalog/function evidence | Release interpretation |
| `20261017170000_require_active_project_tenant_for_access` (already on `main`) | The migration file exists in the clean-chain repository and the local lifecycle behavior contract passes, but the live `private.mizan_can_access_project(uuid)` definition still lacks `p.status = 'active'` and `t.status = 'active'` predicates. Its version/name is not represented as an exact matching live history record. | This is a proven clean-chain/live-runtime divergence. Do not infer production enforcement from the test result; resolve migration history before applying the change to production. |

|---|---|---|
| `20261018160000_recover_idempotent_meter_capture_after_deactivation` | The live `mrx_capture_meter_reading` checks mutable meter status before returning an existing `client_capture_id` result. The candidate's required replay-before-status ordering is not live. | Required behavior gap; do not apply the older timestamp blindly. |
| `20261019120000_restore_meter_business_date_contract` | `business_date`, `ai_detected_meter_number`, the business-date trigger, and the unique meter/day index already exist. A read-only comparison found **0** rows whose current `business_date` differs from the project/tenant-timezone-derived date, **0** active duplicate meter/day groups, and **0** null business dates. | The schema objects exist, but do not assume the migration is a no-op: it also replaces the trigger with tenant-timezone logic and recalculates rows. Preflight results are clean for current data; exact function effects still require review. |
| `20261019121000_restore_audit_event_id_contract` | `audit_logs.event_id` and its unique index already exist. | Schema portion is already present; reconcile the migration effect/history before replay. |
| `20261019130000_use_tenant_timezone_for_mrx_billing` | The live business-date trigger and invoice-issuance RPC do not contain the tenant-timezone variable/logic; they still use the fixed timezone behavior. | Required behavior gap for multi-tenant timezone correctness. |
| `20261019143000_align_profile_role_constraint_with_provisioning` and `20261024150000_allow_operations_maintenance_profile_role` | Live `profiles_role_allowed_chk` still excludes `operations_maintenance`. | Required role-contract gap; keep the forward fix in the release candidate. |
| `20261019150000_persist_production_reading_ocr_metadata` | `water_production_readings.ai_detected_serial_number`, `ai_confidence`, and `ai_model` are all absent from the live schema. | Required persistence gap; function code alone is not sufficient. |
| `20261020190000_reconcile_subtenant_onboarding_claim_rpc` | Live onboarding RPC contains role propagation and `must_change_password` behavior, but the migration name is not present in live history. | Key effects appear present; exact body and grant equivalence must be proven before marking it applied or replaying it. |
| `20261021130304_enable_rls_on_private_operational_tables` | Exact version and migration name match the latest live history record. | Already recorded as applied remotely; retain for clean-chain reproducibility, but do not reapply manually. |
| `20261024170000_scope_payment_idempotency_replay` | Live `mizan_record_payment` lacks `PAYMENT_IDEMPOTENCY_KEY_REUSED` and `PAYMENT_REFERENCE_REUSED` guards. | Required payment-integrity gap; branch tests passed, production remains unchanged. |

These findings show why migration-name matching is insufficient: some schema objects already exist while the intended function behavior does not. The older timestamp files are needed for clean-chain reproducibility but are not safe to apply to the live project until the complete remote/local migration list and body/effect map is reconciled. Supabase documents that `db push` compares local migration timestamps with the remote history and that `--include-all` includes every missing migration; neither command was run against production.

## PostGIS privilege evidence

Read-only catalog queries against production returned:

- PostGIS version `3.3.7` is installed in schema `public`, owned by `supabase_admin`.
- Three `public.st_estimatedextent` overloads are `SECURITY DEFINER`, owned by `supabase_admin`.
- Each overload is executable by `anon`, `authenticated`, and `PUBLIC`.
- `public.spatial_ref_sys` is owned by `supabase_admin`, has RLS disabled, and SELECT is available to `anon`, `authenticated`, and `PUBLIC`.
- The available `postgres` role is not a superuser and is not a member of `supabase_admin`.
- `pg_default_acl` for creator `supabase_admin` in schema `public` grants table, sequence, and function privileges to API roles on objects that this managed role creates, principally extension-owned objects. Current Supabase guidance explicitly says the project `postgres` role cannot change these internal defaults; the prior attempt failed with SQLSTATE `42501`. Do not attempt further default-ACL revokes or role-membership changes.
- A broader read-only query found `postgres` creator defaults differ: future tables grant `MAINTAIN` (`m`) to `anon`, `authenticated`, and `service_role`, while future sequences/functions are restricted to `postgres`. These defaults do not change the supported root fix: move PostGIS out of exposed schema `public` through Supabase Support; do not treat the `supabase_admin` defaults as a separate ACL-revocation task.

**Disposition:** unresolved security blocker. Do not treat a client-side `REVOKE` attempt by a non-owner as proof of remediation. Resolution requires a supported owner/platform-authorized path, followed by fresh catalog evidence and contract tests. No production grants, ownership, or extension schema were changed.

## Payment idempotency

The live six-argument function `mizan_record_payment(uuid,numeric,text,text,text,uuid)` is `SECURITY DEFINER`, owned by `postgres`, has an empty search path, denies execution to `anon`, and permits `authenticated`. The legacy five-argument overload denies both `anon` and `authenticated`.

A read-only function-definition probe confirmed that the live six-argument body does not contain the new `PAYMENT_IDEMPOTENCY_KEY_REUSED` or `PAYMENT_REFERENCE_REUSED` guards. Therefore the reviewed changes in PRs #104 and #106, and their combined PR #107, are **not** live production behavior.

PR #107 previously passed MIZAN CI #877 and database contract #908 on head `22d0eafb7f5ba8ce7afbd5658def1612585429a1`. A later review found that its client error classifier treated every non-PGRST SQLSTATE as definitive, which could release a key after ambiguous connection/statement-completion failures. The explicit conservative SQLSTATE allowlist and regression tests are now on head `5a033dca02dffeee96685803404ba727d1a38006`; MIZAN CI #903 and database contract #934 both passed on the current head, including the independent-session race contract. It remains a draft and unmerged. No production verification is implied.

## Fresh Supabase Security and Performance Advisor snapshot

Refreshed from Supabase Advisor at 2026-10-25 16:52 UTC; read-only catalog/body checks were also rerun:

### Security
- **ERROR (1):** `public.spatial_ref_sys` has RLS disabled in the exposed `public` schema.
- **WARN (1):** PostGIS is installed in `public`.
- **WARN (3):** all three `public.st_estimatedextent` overloads are callable by `anon` as `SECURITY DEFINER`.
- **WARN (29):** `SECURITY DEFINER` functions are callable by `authenticated`. This is an inventory for intent and authorization review, not proof that every function is vulnerable; many are intended governed RPCs.
- A fresh read-only body probe of the 29 flagged functions found 26 application RPCs contain `auth.uid()` checks; 22 of those also call the existing project access/write guards, while four use specialized onboarding or user-administration logic that still requires individual review. The other three are the PostGIS `st_estimatedextent` C overloads and have no authenticated-user guard. This string-based probe is triage evidence only, not a proof that every authorization path is correct.
- **INFO (5):** RLS-enabled tables have no policies: three in `private` and two sequence-counter tables in `public`. Direct grants and indirect function/trigger access must be reviewed before adding policies; do not blindly create policies just to silence the advisor.
- **WARN (1):** Supabase Auth leaked-password protection is disabled. The available connected toolset has no Auth security-settings mutation operation, so this setting was not changed.

### Performance
- **INFO (28):** foreign keys without covering indexes.
- **INFO (50):** indexes reported unused by the advisor.
- Exact read-only row counts for representative flagged tables: `faults` 2, `invoices` 10, `meter_readings` 10, `payments` 1, `pump_operation_cycles` 0, `service_interruptions` 0, `water_production_meters` 0, and `water_production_readings` 0. `pg_stat_user_tables` also shows the related tables are small (roughly 96–229 KB total relation size in the queried set), despite recorded sequential scans. These counts describe the current production dataset, not expected client scale.

Do not create 28 indexes or drop 50 indexes based on counts alone. The current row counts do not prove a production performance bottleneck; they are too small to justify blind index creation or removal. Prioritize candidate indexes using production query plans, representative expected scale, join/delete paths, write costs, and retention windows. The advisor's unused-index result can reflect limited production traffic and is not by itself evidence that an index is unnecessary.

## Water-production OCR persistence

A read-only production schema/function inspection confirmed:

- `public.water_production_readings` does not contain `ai_detected_serial_number`, `ai_confidence`, or `ai_model`.
- The live `mizan_capture_water_production_reading(...)` function validates OCR confidence/model inputs, but its definition does not reference `ai_detected_serial_number` and does not persist the three OCR metadata fields.
- PR #100 proposes the missing nullable columns, confidence range constraint, and updated governed capture function. Its recorded MIZAN CI #788 and database-contract #819 succeeded on the PR head; the PR remains open/unmerged. This is branch verification, not a production schema change.
- PR #101 also contains a broad branch version of this migration, but that branch additionally includes PostGIS/security/migration-history changes and must not be treated as a safe substitute for a scoped review.

**Disposition:** production water-production OCR metadata persistence remains unverified/unimplemented in the live schema. The required migration must be reconciled with the full production history before application; do not apply the older-timestamp migration blindly.

## Operational role snapshot

A live grouped query of `public.profiles` returned five role values:

- `central_governance`: 1
- `collection_officer`: 1
- `meter_reader`: 1
- `project_manager`: 1
- `viewer`: 1

The live `profiles_role_allowed_chk` constraint explicitly omits `operations_maintenance`, while the separate `profiles_role_check` constraint includes it. This conflicting pair is confirmed directly from `pg_constraint` and explains why a profile can be rejected by one check despite passing the other. PR #105 proposes a forward migration and rollback-fixture contract to align the stale allowlist; its recorded CI #844 and database contract #875 passed, but it is not merged/applied.

No `operations_maintenance` profile appeared in this snapshot. A more specific project/tenant join found:

- Active project `مشروع مياه مركز المسراخ`: active child tenant; 3 profiles — 1 `project_manager`, 1 `meter_reader`, 1 `collection_officer`, 0 `operations_maintenance`.
- Active project `مياه الريف - المنطقة الشمالية`: its child tenant is archived; the project has 0 profiles. This is an active-project/archived-tenant inconsistency that must be resolved through the approved lifecycle workflow, not by editing production rows directly.
- Three other projects in the query are archived and have no profiles.

This is a snapshot of current profiles/projects, not proof that no other identity can exist elsewhere or that every tenant has been inventoried. The contract requires four project-operational roles: `project_manager`, `meter_reader`, `collection_officer`, and `operations_maintenance`. Validate every active project and reconcile the unexpected `viewer` role against the approved reference before handover.

## AI analytical layer

The main branch contains an actual read-only Copilot path:
- Authenticated Edge Function `mizan-copilot`.
- Project operational KPIs sourced through `mizan_operational_report`.
- Context queries for customers, meters, faults, interruptions, readings, and wells.
- Gemini API generation using `GEMINI_API_KEY`.
- Governed audit logging through `mizan_log_ai_interaction`.

The existing implementation nevertheless had proven correctness and authorization gaps: OCR/anomaly/low-confidence counts were derived from a capped 1,000-row sample across all dates; open fault/interruption KPIs were based on arrays capped at 20; errors from several context queries were ignored; central governance access was not explicitly bound to the project's active parent tenant; archived projects could pass the local-role check; failures were not consistently audited; and the Gemini 3.8 Flash request included a deprecated temperature parameter. A dedicated unmerged fix is in PR #108, which adds exact period-scoped counts, Asia/Aden-aligned timestamp boundaries, fail-closed query handling, active project/subtenant/central-parent checks, four-role scoping, deterministic incident context, prompt-injection boundaries, failure audit logging, UI recovery, and removal of the deprecated Gemini parameter. The deployed function remains version 7; no live AI endpoint acceptance test has been claimed.

The configured model ID `gemini-3.8-flash` is listed as a stable model in the official Gemini API model documentation: https://ai.google.dev/gemini-api/docs/models/gemini-3.8-flash. This verifies the documented model identifier only. Google's current migration guidance also says to remove deprecated sampling parameters such as temperature for Gemini 3.8; PR #108 applies that correction. It does not prove production API-key validity, quota, latency, or successful live requests.

## Pull-request and release boundary

| PR | Scope | Latest recorded evidence | State |
|---|---|---|---|
| #96 | Original MRX durable online capture | Superseded/overlaps later MRX work; do not merge independently with #99 | Open, not merged |
| #99 | MRX persistence/retry, business date, audit lineage, billing timezone | MIZAN CI #794 passed; database-contract #825 failed at the PostGIS API-surface contract | Open, not merged |
| #100 | Persist production-reading OCR metadata | MIZAN CI #788 and database-contract #819 passed on its branch head | Open, not merged |
| #101 | Broad MRX/PostGIS/migration-chain consolidation | MIZAN CI #839 and database-contract #870 passed on its branch head; this does not remediate live PostGIS or authorize its broad migration diff | Open draft |
| #103 | Offline meter-reading retry backoff | MIZAN CI #841 and database-contract #872 passed | Open draft |
| #104 | Reload-safe payment operation persistence | MIZAN CI #876 and database-contract #907 passed on its recorded head | Open draft |
| #105 | Allow approved fourth operational role | MIZAN CI #844 and database-contract #875 passed on its recorded head | Open draft |
| #106 | Server-side payment replay payload validation | MIZAN CI #869 and database-contract #900 passed on its recorded head | Open draft |
| #107 | Combined payment fix | MIZAN CI #903 and database-contract #934 passed on head `5a033dca02dffeee96685803404ba727d1a38006`, including independent-session race contract | Open draft |
| #108 | Copilot context completeness, tenant scope, prompt boundary, failure audit, UI recovery, and water-balance comparability | Current head `d77901b2109cbc85275e3666d537eb04522d9709`: MIZAN CI #943 and Database Contract #974 both passed, including the water-balance helper unit tests; approved `mizanafterv1` preview passed. | Open draft |
| #109 | This current handover evidence/runbook update | Documentation-only branch; does not change production | Open draft |
| #110 | Combined handover candidate | Current head `6a3a395a87c57fb025478f73e00645a5a5048c75`: MIZAN CI #961 and Database Contract #992 both passed, including the shared water-balance behavioral tests, typecheck, lint, build, isolated Chromium MRX tests, PostGIS API-surface, role, payment, and lifecycle contracts. The `mizanafterv1` preview failed to start because Vercel returned a build-rate-limit/upgrade response; the previous preview success does not verify this head. Direct production-deployment inspection returns 403 for scope `mofeed1`, and the recommended team-access authorization call returned 404 `Team not found`. The follow-up for existing Support ticket SU-520440 is prepared but not sent. Production remains blocked by live PostGIS/schema exposure, migration divergence, unverified restore/rollback, Auth leaked-password protection configuration, and lack of access to inspect the production deployment commit. | Open draft; not merge-ready |

These are branch/test results, not production deployment evidence. PR #99 has a known database-contract failure and overlaps earlier MRX work; PR #101 has a broad migration/security diff and remains blocked by production PostGIS and migration-history divergence. Do not merge overlapping MRX branches together. No PR above was merged by this work. No production deployment was performed. Failures from other Vercel project/team contexts are not release evidence for the approved project `mizanafterv1`.

## Production backup, restore, and rollback runbook gate

**Status: documented plan only; no rehearsal completed.** The current tool session has no authorized isolated Supabase branch/restore environment, and the earlier branch-creation attempt required cost confirmation. Production backup state, PITR retention, and restore success have not been independently verified.

### Before a change window

1. Obtain explicit written approval for the exact production operation, target project, approved deployment target, maintenance window, and rollback authority. Approval to develop/test code is not approval to modify production.
2. Have the project owner/platform operator verify the current backup/PITR configuration, retention window, latest successful backup timestamp, and provider-supported restore procedure in the Supabase dashboard. Record evidence without copying credentials or secret values.
3. Produce a protected pre-change logical backup of schema, functions, policies, grants, extension metadata, and required data. Record the backup artifact identifier, size, checksum, timestamp, tool version, database/PostgreSQL/PostGIS versions, and storage location. Keep it outside the production project with restricted access.
4. Capture read-only baselines for migration history, extension ownership/schema/version, all PostGIS dependencies, function signatures and ACLs, RLS/policies, constraints, indexes, project/tenant status, operational roles, row counts for affected tables, Edge Function versions/configuration, and the approved Vercel deployed commit.
5. Do not proceed if the backup is incomplete, cannot be independently read, or has not been restored successfully into an isolated non-production environment.

### Isolated rehearsal

1. Restore the backup into a separate non-production project or approved isolated branch with compatible Postgres/PostGIS versions; never use production credentials or service-role secrets in the test environment.
2. Apply only the provider-confirmed PostGIS operation and the reconciled forward migrations. Do not replay historical migrations or edit migration history to make the ledger appear aligned.
3. Verify the extension schema/version, `st_estimatedextent` overload placement, `spatial_ref_sys` location, geometry/geography types, operators, casts, indexes, triggers, views, and every application function referencing PostGIS. Retained ACLs inside the unexposed `extensions` schema are expected; verify the Data API cannot resolve those objects. Check all `search_path='' ` functions for explicit schema qualification after any extension schema change.
4. Run the full database contract suite, the no-service-role contract, authorization and archived-tenant tests, meter-reading/OCR flows, production-cycle flows, billing/payment idempotency tests, reporting boundary tests, maintenance/interruption flows, and Copilot authorization/data-completeness tests.
5. Restore a second copy from the same backup and prove the recovery procedure independently. A successful SQL migration or a green CI run alone does not count as a restore rehearsal.

### Production execution gate

1. Require an approved runbook signed off by the project owner and the responsible database/platform operator, including exact SQL/provider actions, expected catalog changes, duration, impact, rollback trigger, and post-change verification queries.
2. Confirm the restore point and backup artifacts are still available immediately before the window. Establish a controlled write freeze or documented write-reconciliation procedure so writes after the recovery point are not silently lost.
3. Execute only the approved sequence, with the provider performing operations that require `supabase_admin` ownership. Do not grant role membership, bypass ownership checks, or attempt ineffective client-role `REVOKE` operations.
4. Stop immediately on any unexpected schema/object count, ACL, function resolution, API response, data-integrity, or application-health difference. Do not continue to the next step by assumption.

### Rollback criteria and recovery

- Roll back/stop if any expected ACL remains open, a required spatial symbol no longer resolves, a function signature or authorization check changes unexpectedly, a data invariant fails, the application build/acceptance suite fails, or the approved health checks regress.
- Use only the rehearsed recovery mechanism. If restoring in place would discard writes made after the recovery point, stop and use the pre-approved write-freeze/reconciliation plan; do not restore blindly.
- Re-run the same catalog, row-count, business-invariant, API, and end-to-end checks after recovery. Capture the final database and deployment identifiers and reconcile any writes made during the change window.
- If the restore or rollback path has not been demonstrated successfully in isolation, the production operation remains prohibited.

## Live deployment evidence and limits

- Supabase reports the production Edge Function `mizan-copilot` is ACTIVE at deployed version **7**, with source fingerprint `f9da279be9fbd73f836e489c6f7a3f06b5608f07916dcd723319d3c8b93c7f33`. The retrieved deployed source still contains the old capped 1,000-reading sample, counts capped by 20-row arrays, ignored context-query errors, and unscoped central/local project checks. PR #108 is not deployed to this function.
- The production Supabase project reports status `ACTIVE_HEALTHY`, database engine PostgreSQL 17.6.1.166. This is platform health metadata, not application acceptance evidence.
- GitHub's approved Vercel status context for PR #108's branch preview passed on the recorded commit. An attempt to inspect the `mizanafterv1` project directly through the connected Vercel API returned **403 scope authorization denied**. Consequently, the production Vercel deployment's exact commit/runtime has not been verified in this session. Do not treat the preview check as production deployment evidence.
- No Supabase Edge Function deployment or Vercel production deployment was performed.

### AI usage evidence from production

- A read-only query of `public.ai_logs` returned **0 total rows**; `first_log` and `last_log` are both null.
- The unified Supabase logs stream for the preceding 24 hours contained `pgbouncer_logs` and `postgres_logs`, but no `edge_logs` or `function_edge_logs` source rows.
- Therefore the Edge Function code's presence and ACTIVE deployment status do not establish that the analytical AI path has successfully processed real requests or emitted audit records. This may mean it has not been used, or that runtime logging is not captured in the available stream; the evidence does not distinguish those cases.
- PR #108 adds failure audit events, but it has not been deployed. After a controlled deployment is separately authorized, the release acceptance test must invoke the function with an approved authenticated test identity, verify a successful answer is based on the authoritative project report, verify unauthorized/archived contexts are denied, and confirm both success and controlled failure entries appear in `ai_logs`. Do not use a production user token or create production audit rows without an approved test plan.
- **New live-source comparison:** the active production `mizan-copilot` function is version 7 with source fingerprint `f9da279be9fbd73f836e489c6f7a3f06b5608f07916dcd723319d3c8b93c7f33`. Retrieved deployed source confirms the old implementation still uses `.limit(1000)` for reading rows, caps fault/interruption context arrays at 20 and reports those array lengths as totals, does not check several required query errors before treating missing results as empty/zero, does not reject archived project/tenant status, sends `temperature: 0.1`, and logs only the successful response path. The reviewed PR #108 branch contains the corresponding fixes, but the live function has not been updated. This is direct source evidence, not an inference from the version number.
- The live `mizan_operational_report(uuid,date,date)` RPC is a `SECURITY INVOKER` function and calls `private.mizan_can_access_project`; it returns exact period-scoped operational aggregates, including production, accepted consumption, balance gap and a comparability flag. The current live Copilot v7 context does not pass the balance-gap/comparability fields to the model, and its own reading-derived KPIs remain truncated as above.
- `public.ai_logs` has RLS enabled (not forced); the direct authenticated INSERT policy has `WITH CHECK (false)`, while the governed `mizan_log_ai_interaction` RPC is `SECURITY DEFINER`, requires `auth.uid()`, checks project access, and rejects blank question/answer. This is consistent with routing writes through the RPC, but its project-access guard depends on the same live `private.mizan_can_access_project` implementation whose archived-status enforcement remains a separate blocker.

## Required gates before client handover

1. Complete the migration SQL-body/effect matrix for all repository files and live records; resolve both confirmed effect mismatches and all unexplained security-sensitive differences.
2. Follow up with Supabase Support for the documented non-destructive PostGIS move to `extensions`; verify extension schema placement, dependent types/objects, and that `extensions` is not Data API-exposed. Do not require the retained extension-object grants to be revoked if schema isolation is proven.
3. Prove the four canonical operational roles and tenant/project isolation for every active project, including archived-project and archived-parent cases.
4. Complete review and integration of the payment fix; verify idempotent retry after reload, mismatched-key rejection, reference reuse rejection, and concurrent submissions in isolated CI.
5. Complete review and integration of the Copilot fix; test authorized/unauthorized tenant paths, archived project/parent rejection, query failure behavior, period-boundary counts, and full-context completeness.
6. Reconcile the repository migration chain and production schema/history before authorizing any migration; do not edit migration history or replay historical SQL as a shortcut.
7. Complete an isolated backup/restore rehearsal and rollback rehearsal before high-risk production changes.
8. Run authenticated end-to-end acceptance against the approved production deployment, covering camera/OCR/evidence, production cycles, reporting period boundaries, billing/collection, maintenance/interruption lifecycle, audit lineage, and password recovery.
9. Verify the actual deployed commit and runtime configuration for `mizanafterv1`; a successful branch preview is not production deployment evidence.
10. Close semantic parity review of the official product reference and record any owner-approved exceptions before final handover.

## Safety record

All production checks referenced in this snapshot were read-only catalog/function/data queries. No `service_role` was used. No production migration, grant, ownership, data, merge, or deployment change was performed.

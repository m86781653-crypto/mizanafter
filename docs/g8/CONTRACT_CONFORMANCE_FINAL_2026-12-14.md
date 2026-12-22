# MIZAN AI — Phase 2 Contract Conformance Evidence Report

**Date:** 2026-12-14 (Aden/UTC)  
**Production:** dofteozulbjwnzofcfmo — SELECT only.  
**Starting main:** bf5fbe6593831c6aa38e1d48764f50a7ff8dfc5d  
**Authorized contract alignment commit:** 0bfc3f172f7597434b5b4cd527eb418cb53f552d; blob a3777a06ec0f158b04296e3f1c50b226fac3c575.  
**Status:** Phase 2 evidence review/reporting completed with remaining gaps; not complete product conformance or institutional G8 acceptance.

## 1. Authority, continuity and evidence standard

Owner decision explicitly supersedes only §10.4 and §12.1. Authority Index v1.0 L10–18; Agent Execution Contract v1.0 L9–15,206–218; Master Product Reference v1.0 L244–272. Update 1 (CONTRACT_CONFORMANCE_UPDATE_2026-12-14.md @ bf5fbe6593831c6aa38e1d48764f50a7ff8dfc5d) is the accepted 47/76 baseline. Its 47 closed clauses are retained without reopening. Canonical manifest read first: 83 files, 82 active; 067 historical protected; cleanup disabled under DEC-RM-09; 15 private helper signatures DEC-RM-10. Local evidence: FINAL_RELEASE_READINESS_REPORT.md L3–5,37–61 (952/952 pgTAP, 106/106 Bun, 43/43 Chromium, on 7136ac worktree); CC_05_COMPLETION_2026-12-14.md L10,74 (964/964 Codex/owner-reported after additional 12 tests). The manifest is coverage inventory, not execution proof. Test source excerpts and documented aggregate PASS are not a fresh test run or production behavioral trace. No hosted CI/production behavioral tests were run. Historical reports and previously verified controls are incorporated by reference. No production DDL/DML, no RPC invocation with writes, no migrations or code edits.

## 2. Recalculation (same 76 units, no weights)

| Metric | Baseline | Update 1 | Update 2 | Delta vs Update 1 | Delta vs baseline |
| --- | --- | --- | --- | --- | --- |
| CONFORMANT | 44 (57.89%) | 47 (61.84%) | 49 (64.47%) | 2 | 5 |
| PARTIAL | 27 (35.53%) | 26 (34.21%) | 26 (34.21%) | 0 | -1 |
| NON-CONFORMANT | 3 (3.95%) | 2 (2.63%) | 0 (0.00%) | -2 | -3 |
| UNVERIFIED | 2 (2.63%) | 1 (1.32%) | 1 (1.32%) | 0 | -1 |

57.89% (44/76) → 61.84% (47/76) → **64.47% (49/76)**. Two additional clauses closed; +2.63 percentage points vs Update 1; 27 remain open. Both literal reference mismatches are resolved by the authorized change, not code modification.

| Clause | Before | After | Direct evidence |
| --- | --- | --- | --- |
| §10.4 | NON-CONFORMANT | CONFORMANT | Owner decision 2026-12-14; contract L112 @ 0bfc3f172f7597434b5b4cd527eb418cb53f552d, live pg_get_functiondef and proconfig for public.mizan_close_project_period(uuid,date,date) and public.mizan_get_project_period_closure(uuid,date) both search_path=""; application relations/helpers schema-qualified; WP-SEC-01 migration L18–19; 077_project_period_closure_contract.test.sql L31–59 local coverage. Original pinned setting explicitly superseded. |
| §12.1 | NON-CONFORMANT | CONFORMANT | Owner decision 2026-12-14; contract L134,136 @ 0bfc3f172f7597434b5b4cd527eb418cb53f552d; GitHub main HEAD verified at bf5fbe6593831c6aa38e1d48764f50a7ff8dfc5d before edit; historical branch retained; L138 deployment condition unchanged. |

Contract read-back at alignment commit: only lines 112,134,136 changed; identical line count and all other lines unchanged. L138 retains release verification requirement. Live closure definitions use SET search_path TO '' and application object references qualified (auth.uid, private helpers/tables, public tables); PostgreSQL built-ins resolved from implicit pg_catalog. §10.4 alignment does not imply all §10.2/10.3 guards proven.

## 3. CC-01 — Edge source inventory and behavioral evidence

All 11 blobs under supabase/functions/ at pinned tree (8 endpoints, 3 shared modules) read; blob SHA matched for each. Paths below relative to supabase/functions/. supabase/config.toml L12,16,20,24,28,32,36,40 sets verify_jwt=true for eight entries. No live Edge configuration/bundle/secret inspection was authorized (production SELECT only). No credential values collected or printed.

| File | Lines | Authentication | Privilege/use |
| --- | --- | --- | --- |
| admin-bootstrap-project-user/index.ts | 1–10 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy path; no DB/admin operation |
| admin-manage-project-user/index.ts | 1–7 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy admin path |
| bootstrap-authority-manager/index.ts | 1–10 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy path |
| create-project/index.ts | 1–10 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy path |
| provision-subtenant/index.ts | 1–7 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy provisioning |
| provision-user/index.ts | 1–10 | withSupabase auth:user; claims.sub; 401/410 | Disabled legacy path |
| mizan-copilot/index.ts | 14–32,34–74,85,102–113,116–166,197 | withSupabase auth:user; claims.sub; profile role; active project/tenant and local/central scope; ctx.supabase | User-context client in source; no explicit administrative Supabase client. GEMINI_API_KEY is a separate AI credential; no value read. Actual deployed bundle/key context not verified. |
| mizan-interruption-evidence-cleanup/index.ts | 23–35,41–102 | withSupabase auth:user; claims.id; ctx.supabase RPC and storage | Claimed-intent, metadata and remove/complete flow; manifest DEC-RM-09 requires disabled in production. No invocation. claims.id vs claims.sub difference is source observation, runtime effect unverified. |
| _shared/copilot-authoritative-data.ts | 1–31 | No independent endpoint/auth; pure shared logic | Source dependency; fail-closed authoritative data |
| _shared/copilot-numeric-verification.ts | 1–56 | No independent endpoint/auth; pure shared logic | Numeric verification, server labels |
| _shared/water-balance-context.ts | 1–49 | No independent endpoint/auth; pure shared logic | Water-balance comparability |

A lexical service_role occurrence in a disabled-path error name is not service key usage. Source shows user-context client design; deployed runtime equality remains unverified. The three shared modules have no standalone HTTP entrypoint. Cleanup remains disabled by documented DEC-RM-09; do not deploy, invoke or schedule. Source observation claims.id vs claims.sub must not be labeled a proven runtime failure.

### 3.1 Test-to-clause traceability (targeted inspection)

SQL test filenames below are under supabase/tests/. E2E and src paths are explicit. Test names/assertions are supported by the cited lines, with local aggregate result provenance above. No synthetic fixtures or SQL test files were executed on production. Existing 98 public policy inventory, 34 app tables RLS, 134 SECURITY DEFINER and 9 Storage policies from Update 1 retained. All 12 CC-01 targeted clauses remain partial; the new evidence improves scope, not full acceptance.

| Clause(s) | File:line | Positive/negative coverage and catalog | Decision/limit |
| --- | --- | --- | --- |
| §2.4 / §10.5 | 072_wp06_four_role_tenant_authorization_behavior.test.sql:51–103 (and role blocks through file end); 046_project_lifecycle_access_behavior.test.sql:37–50; 038_project_scoped_relationship_contract.test.sql:4–18; tests/e2e/operational-cycle.spec.ts:385–446 | Four roles own/other project tests for pumps/customers/payments/field_tasks; helper checks; cross-tenant report negative; existing live RLS inventory and FK/catalog evidence | PARTIAL: not exhaustive all operational relations and write paths; source tests and documented local run are not production all-role behavior. |
| §2.5 | 089_wp_sec_01_security_hardening_contract.test.sql:150–183; 073_wp07_copilot_rls_project_isolation.test.sql:192–257; 069_wp01_water_balance_behavioral_isolation.test.sql:85,104; tests/e2e/operational-cycle.spec.ts:449–457 | Foreign PM denial, peer intent/Storage denial, AI audit and cross-project data/tenant context; live private bucket/project policies from Update 1 | PARTIAL: no complete search/audit/Storage operation matrix across all scopes and production runtime. |
| §3.6 | 089_wp_sec_01_security_hardening_contract.test.sql:190–217; 091_platform_admin_role_alignment.test.sql:35–68; tests/onboarding/g8-remediation.spec.ts:208–219; CC_05_COMPLETION_2026-12-14.md:17,27–37 | Explicit local negative Platform Admin cases for work orders, payment/reading review, closure/restoration; positive manager cases; UI mock hides operational screens; live CC-05 five signatures | PARTIAL: no exhaustive live definition/behavior proof for all operational RPCs; no production Platform Admin session tested. |
| §3.7 / §3.9 | 039_password_state_authority_contract.test.sql:4–21; 074_claim_prevent_rebinding_contract.test.sql:40; tests/onboarding/onboarding.spec.ts:54–92,178–244; Edge inventory below | Password state authority, claim rebind guard, generic Auth responses, invitation token UI, 6 disabled legacy endpoints. Update 1 found only profiles.must_change_password boolean for names matching password/secret. | PARTIAL: not complete credential lifecycle/write/sanitization trace or all actual API responses; mock recovery is not production recovery. |
| §4.5 | 019_central_governance_user_administration_contract.test.sql:3–19; 030_no_service_role_application_contract.test.sql:27–54; tests/onboarding/onboarding.spec.ts:178–244 | Scoped RPC grants and helper constraints, central invitation UX; live prior grant evidence | PARTIAL: catalog checks/mock UI not full cross-scope user-management operation suite. |
| §4.6 | 014_update_write_boundary_contract.test.sql:5–103; 015_privilege_minimization_contract.test.sql:5–54; 023_root_security_write_boundaries.test.sql:1–33; 070_wp05_field_tasks_rls_behavior.test.sql:107–221; 089_wp_sec_01_security_hardening_contract.test.sql:176–180 | ACL/structural controls, direct intent rejection, role-dependent field task permissions; new live mutation policy predicates for 12 ACL-granted tables below | PARTIAL: policies intentionally permit some writes; not all 12 are RPC-only. Need authoritative table/action→RPC mapping, trigger semantics and behavior; cannot claim all I/U/D denied. |
| §10.1 | 030_no_service_role_application_contract.test.sql:5–25,27–54; 073_wp07_copilot_rls_project_isolation.test.sql:118–154; 95/95 src scan in Update 1; all 11 Edge source files inspected in this round | No explicit administrative Supabase client in reviewed Edge source; service_role strings in disabled error identifiers, not credential usage. Local contract checks function definitions; accepted administrative backup exception not app use. | PARTIAL: live Edge deployment source, runtime key context and indirect dependency configuration not verified under SELECT-only scope. |
| §10.2 / §10.3 | 013_authorization_surface_contract.test.sql:5–114; 022_authenticated_rls_helper_privilege_contract.test.sql:5–30; 035_mizan_security_definer_contract.test.sql:4–46; 089_wp_sec_01_security_hardening_contract.test.sql:3–31,150–217; 077_project_period_closure_contract.test.sql:31–37 | Local ACL/authentication/search_path checks and selected negative RPCs; prior production 134-definer inventory; new live two closure definitions | PARTIAL: full signature authorization, creation dates, schema qualification and behavior matrix not established; §10.4 reference alignment is separate. |
| §10.7 | 036_production_operational_governance_contract.test.sql:22–27; 013_authorization_surface_contract.test.sql:48; 091_platform_admin_role_alignment.test.sql:35–47; CC-05 report L31–37 | New live legacy EXECUTE catalog shows six selected operational legacy functions blocked plus manual invoice and 5-arg payment; 4 selected successor signatures granted; text assignment retirement already documented | PARTIAL: exhaustive historical signature→successor and old-client behavior not established. |
| §7.9 | src/pages/ReportsPage.tsx:255–256,276–277,353–359,439–446; tests/onboarding/g8-remediation.spec.ts:228–235; supabase/functions/mizan-copilot/index.ts:105,138–166 | UI/CSV explicitly distinguish potentially_affected_production_m3 from NRW; mock test distinguishes interruption coverage and overlap. Copilot still reads estimated_water_loss_m3 in interruption context (L105,161); model restricted to official metric keys at L164. | PARTIAL: legacy column name is observation, not established mislabeling; not all exports and live AI output verified. |
| §8.4 | 034_governed_operational_reporting_contract.test.sql:3–14; 069_wp01_water_balance_behavioral_isolation.test.sql:85,104; tests/onboarding/g8-remediation.spec.ts:228–235; src/pages/ReportsPage.tsx:63–73 | Live public.mizan_water_balance security_invoker=true, completed cycles by Aden stopped_at day and consumption quality statuses not_required/confirmed/accepted/approved. UI distinguishes overlap list and started-in-period indicator. | PARTIAL: §8.4 broader than view (already covered §8.6); all indicators and detail boundary semantics not established. |
| §9.7 | supabase/functions/mizan-copilot/index.ts:102–113,116–166,197; src/pages/DashboardPage.tsx:81–106; src/lib/copilot-authoritative-data.test.ts:7–24; src/lib/copilot-numeric-verification.test.ts:12–36; src/lib/water-balance-context.test.ts:5–59; tests/onboarding/g8-remediation.spec.ts:221–249 | Governed report RPCs, null preservation and fail-closed numeric verification, mock dashboard balance/gross-net tests. 091_wp_metrics_offline_and_acceptance_contract.test.sql:84–127,175–180 local aggregate cases | PARTIAL: deployed Edge bytes/runtime responses and whole metric semantics not verified. |
| §11.5 | src/lib/report-utils.test.ts:17–34; 034_governed_operational_reporting_contract.test.sql:12–14; tests/onboarding/g8-remediation.spec.ts:166–183; tests/e2e/operational-cycle.spec.ts:615–623 | Aden midnight conversion, exclusive date transitions, mocked last-day maintenance request and PDF, isolated daily production fixtures 7 and 11 on opposite sides of midnight | PARTIAL: no complete first/last boundary results for every indicator on deployed version; no tests rerun. |

### 3.2 New production catalog — 12 ACL-granted table mutation predicates

SELECT pg_policies tablename,policyname,cmd,qual,with_check for the 12 named public tables and INSERT/UPDATE/DELETE/ALL. Result: 35 policy rows (11 tables with 3 each, profiles with 2). Predicate groups:

| Tables | Observed live predicate | Limit |
| --- | --- | --- |
| customers | DELETE false; INSERT/UPDATE private.mizan_can_write_project(project_id,'customers',operation) | Insert/update not unconditional denial |
| field_tasks, kpi_snapshots, notifications, pumps, tanks, wells | I/U/D private.mizan_can_write_project(project_id,table,operation) | Role-dependent writes; 070 and 072 cover selected cases |
| districts, organizations, regions | I/U/D private.mizan_is_platform_admin() | Technical administration, not unconditional denial |
| profiles | DELETE platform_admin; UPDATE self or admin, with tenant/role/project/password-state constraints; no INSERT policy returned | Scoped profile write, not total denial |
| projects | DELETE platform_admin; INSERT/UPDATE checks admin or matching project_manager tenant or central_governance active child; UPDATE USING can_access_project(id) | Role/tenant policy; need complete governed RPC and trigger semantics |

No inference of a security exploit or universal direct-write rejection. The contract §4.6 applies where an authoritative RPC exists; not every table with an ACL write grant is necessarily RPC-only. No new trigger inventory or exhaustive action mapping was completed; this remains a specific gap.

### 3.3 New production catalog — legacy RPC grants

SELECT pg_proc proname, pg_get_function_identity_arguments, has_function_privilege(authenticated/anon, EXECUTE) for named legacy/successor family. All 12 returned signatures deny anon EXECUTE. Actual authenticated values:

| Signature | auth EXECUTE |
| --- | --- |
| mizan_create_invoice(uuid,uuid,uuid,date,date) | false |
| mizan_monthly_maintenance_report(uuid,date) | false |
| mizan_record_payment(uuid,numeric,text,text,text) | false |
| mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid) | false |
| mizan_report_service_interruption(uuid,text,text,text,text,text,timestamptz,integer,numeric) | false |
| mizan_update_fault_status(uuid,text,text) | false |
| mizan_update_service_interruption_status(uuid,text,text) | false |
| mizan_update_work_order_status(uuid,text,text) | false |
| mizan_close_work_order(uuid,text) | true |
| mizan_record_payment(uuid,numeric,text,text,text,uuid) | true |
| mizan_report_fault_with_impact(uuid,text,text,text,uuid,uuid,uuid,boolean,text,timestamptz,text,text,text,uuid,numeric) | true |
| mizan_restore_service_interruption(uuid,uuid,numeric) | true |

The live result covers the six retirement checks in 036 L22–27; additional manual invoice and old payment signature denial. CC-05 text assignment evidence retained (retired marker). Presence of successor grants is not proof of caller authorization. No complete legacy-client regression suite run.

## 4. Reporting / AI / period

See detailed traceability table in §3.1 for §7.9, §8.4, §9.7, §11.5. Production pg_class and pg_get_viewdef: public.mizan_water_balance reloptions={security_invoker=true}; production CTE sums completed pump_operation_cycles with stopped_at not null, grouped by Asia/Aden day; consumption CTE accepts quality_review_status in not_required, confirmed, accepted, approved and reading_date not null; joins project_id, period_date; storage delta helper; measurement flags distinguish missing data. This supports the prior §8.6 decision but does not automatically close the broader §8.4. No deployed Copilot execution, field data capture, or production boundary fixture mutation.

## 5. CC-04 — normalized migration candidate and catalog checks

Update 1: 196 files, 205 records, 57 content matches, 16 unique version, 57 unique name, 5 ambiguous, 61 unmatched; 75 production records without unique file association. Do not repeat closed mappings. All 61 previously unmatched files read in five batches (12+13+13+13+10), compared to all 75 previously unassociated stored statements via SELECT only. Normalization used SQL regexp_replace to remove full-line -- comments, non-greedy /*...*/ comments and whitespace, then lower-case. Stored statements joined with newline. This is deliberately only a candidate discovery heuristic: global whitespace/case/comment removal can change SQL literals, quoted identifiers and token boundaries. It cannot prove semantic or literal equivalence; no candidate promoted to a confirmed unique mapping. Seven files return a candidate, six distinct records; two files map to the same 20260925212307 record; 54 files return no normalized candidate. Five prior ambiguous files remain separate. No claim of missing or fully applied history.

For each source file regex extracted explicitly schema-qualified CREATE [OR REPLACE] FUNCTION/PROCEDURE/TABLE/VIEW/SEQUENCE/INDEX in public/private, and CREATE POLICY on qualified public/private/storage tables. Checked names against pg_proc, pg_class, pg_policies with SELECT. This is a **name-presence screen** only; not a SQL parser, signature/body equivalence, full dependency/effect check, unqualified/dynamic DDL, ALTER/DROP/GRANT/DML replay, or proof of migration execution. Counts are distinct names within each file, not distinct globally. 0/0 indicates no names extracted by this method, not a clean schema check. 161/281 per-file object references present, 120 absent in that name screen. Some historical policies may be superseded; no inference of deletion or missing migration solely from name absence.

| Previously unmatched file | Normalized candidate version:name (not confirmed) | Extracted names | Present | Absent |
| --- | --- | --- | --- | --- |
| 20260919194212_001_core_schema.sql | None | 0 | 0 | 0 |
| 20260922131354_002_auth_and_project_isolation.sql | None | 92 | 35 | 57 |
| 20260923124051_003_sequences.sql | None | 5 | 2 | 3 |
| 20260923143121_004_project_sequences.sql | None | 5 | 2 | 3 |
| 20260925210000_reconcile_platform_admin_role_model.sql | None | 0 | 0 | 0 |
| 20260925212500_restore_tenant_hierarchy_prerequisites.sql | None | 1 | 1 | 0 |
| 20260925213200_restore_permission_catalog.sql | None | 1 | 1 | 0 |
| 20260925214100_enforce_update_write_boundaries.sql | 20260925212307:035_enforce_update_write_boundaries | 15 | 14 | 1 |
| 20260925214200_reconstruct_governed_database_objects.sql | None | 5 | 5 | 0 |
| 20260925214250_restore_role_catalog.sql | None | 1 | 1 | 0 |
| 20260925214275_restore_permission_catalog.sql | None | 1 | 1 | 0 |
| 20260926011000_finalize_update_write_boundaries.sql | 20260925212307:035_enforce_update_write_boundaries | 15 | 14 | 1 |
| 20260926180000_maintenance_work_order_governance.sql | None | 2 | 2 | 0 |
| 20260926200000_remove_legacy_invoice_overload.sql | 20260926171655:remove_legacy_invoice_overload_20260926200000 | 0 | 0 | 0 |
| 20260926210000_finalize_invoice_source_and_tariff_write_boundary.sql | None | 1 | 1 | 0 |
| 20260926230000_establish_central_governance_role_model.sql | None | 4 | 4 | 0 |
| 20260927223000_grant_authenticated_profile_policy_helpers.sql | None | 0 | 0 | 0 |
| 20260928020000_align_subtenant_operational_role_invariant.sql | None | 0 | 0 | 0 |
| 20260928033000_enforce_subtenant_project_profile_tenancy.sql | None | 0 | 0 | 0 |
| 20260928035000_finalize_private_authorization_boundary.sql | None | 0 | 0 | 0 |
| 20260928060000_unify_customer_meter_intake.sql | None | 1 | 1 | 0 |
| 20260928060100_maintenance_memo_lifecycle.sql | None | 1 | 1 | 0 |
| 20260928223000_root_security_write_boundaries.sql | None | 1 | 1 | 0 |
| 20260928223500_revoke_postgis_catalog_client_grants.sql | None | 0 | 0 | 0 |
| 20260928230000_production_fk_indexes.sql | None | 0 | 0 | 0 |
| 20260928232000_index_private_foreign_keys.sql | None | 0 | 0 | 0 |
| 20260929003000_automatic_customer_meter_link_date.sql | None | 1 | 1 | 0 |
| 20260929010000_repair_audit_logs_user_index.sql | None | 0 | 0 | 0 |
| 20260929015000_repair_audit_lineage_columns.sql | None | 0 | 0 | 0 |
| 20260929020000_meter_reading_quality_engine.sql | 20260929142208:meter_reading_quality_engine_20260929020000 | 1 | 1 | 0 |
| 20260929023000_meter_reading_quality_review_workflow.sql | None | 2 | 2 | 0 |
| 20260929030000_meter_readings_quality_reviewed_by_index.sql | None | 0 | 0 | 0 |
| 20260930175500_retire_legacy_interruption_rpc_paths.sql | 20260930145201:retire_legacy_service_interruption_rpc_paths | 0 | 0 | 0 |
| 20260930235000_revoke_public_structural_table_privileges.sql | 20260929215432:remove_public_structural_privileges_final | 0 | 0 | 0 |
| 20261017170000_require_active_project_tenant_for_access.sql | None | 1 | 1 | 0 |
| 20261017180000_preserve_customer_financial_history.sql | None | 0 | 0 | 0 |
| 20261018150000_add_meter_reading_client_capture_id.sql | None | 0 | 0 | 0 |
| 20261024170000_scope_payment_idempotency_replay.sql | None | 1 | 1 | 0 |
| 20261026120000_align_four_operational_role_invariant.sql | 20261026183644:align_four_operational_role_invariant_20261026120000 | 0 | 0 | 0 |
| 20261027100000_revoke_service_role_customer_household_history.sql | None | 0 | 0 | 0 |
| 20261128160000_durable_interruption_evidence_upload_intents.sql | None | 13 | 13 | 0 |
| 20261128170000_enforce_intent_finalization_in_interruption_rpc.sql | None | 2 | 2 | 0 |
| 20261128180000_harden_intent_expiry_and_upload_gate.sql | None | 3 | 3 | 0 |
| 20261128190000_resolve_current_storage_object_metadata.sql | None | 5 | 5 | 0 |
| 20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql | None | 3 | 3 | 0 |
| 20261128210000_preserve_cleanup_reference_conflict_state.sql | None | 1 | 1 | 0 |
| 20261128220000_make_cleanup_claim_retry_idempotent.sql | None | 1 | 1 | 0 |
| 20261128230000_add_owned_evidence_intent_lookup.sql | None | 1 | 1 | 0 |
| 20261128240000_recheck_references_at_storage_delete.sql | None | 1 | 1 | 0 |
| 20261128250000_block_multiversion_staged_cleanup.sql | None | 3 | 3 | 0 |
| 20261128260000_preserve_intent_audit_without_operational_delete_fks.sql | None | 0 | 0 | 0 |
| 20261128270000_revalidate_interruption_before_staged_upload.sql | None | 1 | 1 | 0 |
| 20261128280000_revoke_service_role_interruption_lifecycle_rpc_execution.sql | None | 0 | 0 | 0 |
| 20261129001000_fix_operational_numbering_record_dispatch.sql | None | 1 | 1 | 0 |
| 20261130120000_projects_select_authorization_kernel.sql | None | 1 | 1 | 0 |
| 20261130130000_profiles_select_authorization_kernel.sql | None | 1 | 1 | 0 |
| 20261201120000_a3_rls_migration_apply_and_verify.sql | None | 69 | 14 | 55 |
| 20261201130000_grant_legacy_helpers_transitional.sql | None | 0 | 0 | 0 |
| 20261204100000_wp01_water_balance_availability_and_observation_time.sql | None | 4 | 4 | 0 |
| 20261206193000_email_acceptance_boundaries.sql | None | 3 | 3 | 0 |
| 20261208090000_g8_root_cause_remediation.sql | None | 11 | 11 | 0 |

Notable absent-name groups: 002_auth_and_project_isolation 57 historical policy names absent (e.g. assets:del_assets, profiles:insert_profile_admin); 003_sequences 3 (ins_seq,sel_seq,upd_seq); 004_project_sequences 3 (ins_proj_seq,sel_proj_seq,upd_proj_seq); 20260925214100 and 20260926011000 each 1 (field_tasks:mizan_tenant_update); 20261201120000 A3 55 absent historical policy names (e.g. assets:sel_assets, customers:ins_customers, invoices:sel_invoices). Current successor policy inventory in Update 1 is separate evidence; neither absence nor name presence proves full historical parity. Do not apply old migrations or edit migration records. Remaining work: quote-aware token comparison for candidates, authoritative alias/supersession and many-to-one provenance, signature/body/ACL/constraint/index/trigger and data-effect mapping; isolated canonical schema diff if authorized. §11.1 remains PARTIAL.

## 6. Full 76-clause overlay

| ID | Original matrix line | Requirement (original label) | Baseline | Update 1 | Update 2 | New disposition or prior gap |
| --- | --- | --- | --- | --- | --- | --- |
| §1.1 | 144 | منصة حوكمة مياه ريفية | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §1.2 | 145 | مشروع الإنتاج المحدد | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §2.1 | 146 | طبقة مالك/مدير المنصة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §2.2 | 147 | المستأجر المركزي المحدد | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §2.3 | 148 | مشروع واحد لكل مستأجر فرعي | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §2.4 | 149 | نطاق المشروع لكل البيانات التشغيلية | PARTIAL | PARTIAL | PARTIAL | لم يتحقق سلوك كل علاقة وكل مسار قراءة وكتابة عبر مستأجرين |
| §2.5 | 150 | عزل RLS/RPC/Storage والتقارير والبحث والتدقيق | PARTIAL | PARTIAL | PARTIAL | الكتالوج والاختبار المحلي لا يثبتان جميع مسارات الإنتاج بما فيها البحث والتدقيق |
| §3.1 | 151 | أربع هويات تشغيلية لكل مشروع نشط فعلياً | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.2 | 152 | مدير المشروع | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.3 | 153 | قارئ العدادات | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.4 | 154 | المحصل | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.5 | 155 | مسؤول التشغيل والصيانة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.6 | 156 | مدير المنصة تقني لا مشغل | PARTIAL | PARTIAL | PARTIAL | لم يثبت الرفض لكل RPC تشغيلي |
| §3.7 | 157 | عدم تخزين بيانات اعتماد في جداول التطبيق | PARTIAL | PARTIAL | PARTIAL | [CODE_DONE / ENV_PENDING] · PR #177/#178 · `tests/audit/credential-hygiene.test.ts:109,190` — `SECRET-01 profile and audit writes store a password-change flag only`; `SECRET-04 both slot writers persist SHA-256 only and claim checks the digest` · [PR177_LIVE_CLOSURE:16](PR177_LIVE_CLOSURE_2026-12-22.md#L16): `18/18 PASS` (live catalog) · Remaining ([L32–33](PR177_LIVE_CLOSURE_2026-12-22.md#L32-L33)): `Copilot runtime behavioral E2E testing remains NOT VERIFIED.`; `Historical log scrubbing remains NOT VERIFIED.` |
| §3.8 | 158 | Supabase Auth ورمز تهيئة محدود المدة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §3.9 | 159 | عدم كشف كلمات المرور الأولية عبر API | PARTIAL | PARTIAL | PARTIAL | [CODE_DONE / ENV_PENDING] · PR #177/#178 · `tests/audit/credential-hygiene.test.ts:59` — `CRED-01 provisioning projects identity fields and returns no initial password or secret` · [PR177_LIVE_CLOSURE:9](PR177_LIVE_CLOSURE_2026-12-22.md#L9): `32/32 unit tests PASS` · Remaining: لا تدقيق شامل لاستجابات كل API الفعلية |
| §4.1 | 160 | القارئ يلتقط ولا يعتمد مالياً | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §4.2 | 161 | المحصل يسجل والاعتماد منفصل | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §4.3 | 162 | التشغيل والصيانة والأدلة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §4.4 | 163 | المدير يضبط ويعتمد | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §4.5 | 164 | إدارة مستخدمين مركزية بنطاق RPC | PARTIAL | PARTIAL | PARTIAL | لم يثبت كل مسار إدارة مستخدم عبر مشروع غير مصرح في الإصدار المنشور |
| §4.6 | 165 | منع الكتابة المباشرة للجداول المحكومة | PARTIAL | PARTIAL | PARTIAL | العينة ليست جميع الجداول التي لها RPC حاكم |
| §5.1 | 166 | رقم تشغيلي ورقم تسلسلي منفصلان | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.2 | 167 | الرقم الفعلي هوية دليل OCR | PARTIAL | PARTIAL | PARTIAL | لم تثبت كل حالات الالتقاط الميدانية والربط في الإنتاج |
| §5.3 | 168 | القراءة مرتبطة بالعداد الصحيح | PARTIAL | PARTIAL | PARTIAL | وجود الحارس لا يثبت كل حالات الاستبدال والربط وعزل المشروع |
| §5.4 | 169 | هوية مزدوجة لعداد الإنتاج | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.5 | 170 | مسار دليل الإنتاج مقيد | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.6 | 171 | الصورة لازمة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.7 | 172 | القراءة مشتقة من OCR | PARTIAL | PARTIAL | PARTIAL | لم يثبت سلسلة OCR الحقيقية دون تجاوز على الإنتاج |
| §5.8 | 173 | ثقة OCR | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.9 | 174 | الهوية التسلسلية الفيزيائية | PARTIAL | PARTIAL | PARTIAL | الواجهة تستعمل serial_number المسجل إذا لم يستخرج OCR رقماً؛ إثبات الهوية من الصورة غير حاسم |
| §5.10 | 175 | توقيت التقاط من الخادم | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §5.11 | 176 | GPS اختياري | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §6.1 | 177 | قياس الإنتاج مستقل عن استهلاك المشترك | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §6.2 | 178 | سلطة الإنتاج من دورة البدء والإيقاف | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §6.3 | 179 | عدم التعويض بالقيمة الثابتة للبئر | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.1 | 180 | العطل والانقطاع سجلان منفصلان | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.2 | 181 | حفظ توقيت البلاغ | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.3 | 182 | حفظ بدء الانقطاع الفعلي | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.4 | 183 | سبب اختلاف التوقيت الجوهري | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.5 | 184 | ربط الانقطاع بالعطل | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.6 | 185 | التقاط دليل توقف وعودة عبر RPC | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.7 | 186 | مسار دليل الانقطاع محدد النطاق | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §7.8 | 187 | تقدير الإنتاج المتأثر بمعدل ومدة | PARTIAL | PARTIAL | PARTIAL | لم يختبر اختيار معدل المرجع وحالات غيابه ميدانياً في الإصدار الحالي |
| §7.9 | 188 | لا تسمية التقدير فاقداً فعلياً | PARTIAL | PARTIAL | PARTIAL | لم يراجع كل عنوان ومخرج وتصدير وإجابة Copilot · [PR #170 — PARTIAL](#pr-170-evidence) |
| §8.1 | 189 | فترة تقرير واحدة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §8.2 | 190 | نهاية حصرية في DB | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §8.3 | 191 | تحويل نهاية UI إلى اليوم التالي | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §8.4 | 192 | معنى فترة موحد لكل المؤشرات | PARTIAL | PARTIAL | PARTIAL | لم يثبت تعريف موحد لكل مؤشر وتفصيل؛ اختلاف overlap/starts قد يكون مقصوداً لا خطأ مثبتاً · [PR #170 — PARTIAL](#pr-170-evidence) |
| §8.5 | 193 | التقرير التشغيلي سلطة KPI | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §8.6 | 194 | view invoker ودورات وحالات استهلاك معتمدة | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.1 | 195 | تمييز الإنتاج المقاس | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.2 | 196 | تمييز الاستهلاك المسجل | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.3 | 197 | تمييز فجوة الميزان | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.4 | 198 | تمييز الإنتاج المحتمل التأثر | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.5 | 199 | تمييز مكافئ التغطية النظري | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.6 | 200 | عدم تسمية الفجوة NRW النهائي تلقائياً | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §9.7 | 201 | Copilot ولوحات القيادة بنفس الدلالة دون حساب قديم | PARTIAL | PARTIAL | PARTIAL | مصدر Edge المنشور فعلياً والاستجابات لم تطابق مباشرة مع SHA |
| §10.1 | 202 | لا مسار تطبيق يستخدم service_role | PARTIAL | PARTIAL | PARTIAL | [CODE_DONE / ENV_PENDING] · `supabase/tests/030_no_service_role_application_contract.test.sql:19` — `public/private application functions do not reference service_role` · PR #173/#177/#178 (supporting evidence) · Remaining (L63): `live Edge deployment source, runtime key context and indirect dependency configuration not verified under SELECT-only scope.` |
| §10.2 | 203 | مصادقة وتفويض SECURITY DEFINER | PARTIAL | PARTIAL | PARTIAL | لم يختبر كل توقيع وكل دور فعلياً في الإنتاج |
| §10.3 | 204 | الدوال الجديدة search_path فارغ وأسماء مؤهلة | PARTIAL | PARTIAL | PARTIAL | [CODE_DONE / ENV_PENDING] · PR #179/#180 — [PR179_CLOSURE:25](PR179_CLOSURE_2026-12-22.md#L25): `0 remaining path exceptions` (textual replay) · PR #183/#184 — [PR183_CLOSURE:18](PR183_CLOSURE_2026-12-22.md#L18): `4/4 PASS` (post-apply live catalog) · PR #185 — [BATCH1_AUDIT_CLOSURE:13](BATCH1_AUDIT_CLOSURE_2026-12-22.md#L13): `All 55/55 non-st_estimatedextent signatures in that result had search_path=""` · Remaining: [PR179_CLOSURE:25](PR179_CLOSURE_2026-12-22.md#L25) — review of 8 flagged declarations; [PR183_CLOSURE:30–31](PR183_CLOSURE_2026-12-22.md#L30-L31) — `Fresh-DB replay: NOT VERIFIED` (four declarations `NOT_IN_MIGRATIONS_HISTORY`); `Behavioral Runtime: NOT VERIFIED.` |
| §10.4 | 205 | الاحتفاظ بتثبيت pg_catalog, public لدالتي إغلاق الفترة | NON-CONFORMANT | NON-CONFORMANT | CONFORMANT | Owner decision 2026-12-14; contract L112 @ 0bfc3f172f7597434b5b4cd527eb418cb53f552d, live pg_get_functiondef and proconfig for public.mizan_close_project_period(uuid,date,date) and public.mizan_get_project_period_closure(uuid,date) both search_path=""; application relations/helpers schema-qualified; WP-SEC-01 migration L18–19; 077_project_period_closure_contract.test.sql L31–59 local coverage. Original pinned setting explicitly superseded. |
| §10.5 | 206 | عزل مشروع/مستأجر داخل DB | PARTIAL | PARTIAL | PARTIAL | لم يثبت مصفوفة جميع المسارات live |
| §10.6 | 207 | مسارات Storage خاصة بالمشروع والدليل | CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §10.7 | 208 | إيقاف RPC القديمة بعد الاستبدال | PARTIAL | PARTIAL | PARTIAL | لم يحصر كل توقيع legacy وسلوك كل عميل قديم |
| §11.1 | 209 | تسوية سلسلة الهجرات مع الإنتاج | PARTIAL | PARTIAL | PARTIAL | المطابقة الاسمية ليست تكافؤاً بنيوياً؛ لا تفسير كامل لكل alias/قرار |
| §11.2 | 210 | تحميل مشاريع الحوكمة بالمسار الحالي | PARTIAL | PARTIAL | PARTIAL | لم يختبر تحميل الحوكمة من الواجهة المنشورة |
| §11.3 | 211 | كل مشروع status=active له أدواره | NON-CONFORMANT | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §11.4 | 212 | اختبار سلسلة إنتاج كاملة | PARTIAL | PARTIAL | PARTIAL | لا اختبار كاميرا ميداني مؤكد على الإصدار المنشور |
| §11.5 | 213 | اختبار أول وآخر يوم | PARTIAL | PARTIAL | PARTIAL | [SMALL_EXTENSION] · PR #170/#171/#181/#182 · `tests/unit/reporting-export.test.ts:31` — `§8.4 Aden leap day uses an inclusive display end and exclusive RPC end` · [PR181_CLOSURE:11](PR181_CLOSURE_2026-12-22.md#L11): `119/119 PASS` · Remaining ([CONFORMANCE_RECALCULATION:181](CONFORMANCE_RECALCULATION_2026-12-19.md#L181)): `First and last day agreement across all indicators and details`; [PR181_CLOSURE:32](PR181_CLOSURE_2026-12-22.md#L32): `Production DB behavior remains NOT VERIFIED pending a separate live API check.` |
| §11.6 | 214 | استعادة كلمة المرور على origin الفعلي وإعدادات redirect | UNVERIFIED | UNVERIFIED | UNVERIFIED | لا دليل recovery حقيقي من origin الإنتاج |
| §11.7 | 215 | مراجعة Security/Performance Advisors بعد التغيير | UNVERIFIED | CONFORMANT | CONFORMANT | Retained: approved Update 1 |
| §11.8 | 216 | E2E authenticated شامل كل الوظائف المحددة | PARTIAL | PARTIAL | PARTIAL | لا إثبات مستقل شامل لكل السيناريوهات وGPS/استعادة كلمة المرور على الإصدار |
| §11.9 | 217 | التحقق المستقل من blockers قبل الدمج والنشر | PARTIAL | PARTIAL | PARTIAL | استثناء Billing موثق لكن لا إثبات مستقل شامل لكل blockers/قبول HTTP وUAT |
| §12.1 | 218 | فرع التطوير الحالي كما يسميه العقد | NON-CONFORMANT | NON-CONFORMANT | CONFORMANT | Owner decision 2026-12-14; contract L134,136 @ 0bfc3f172f7597434b5b4cd527eb418cb53f552d; GitHub main HEAD verified at bf5fbe6593831c6aa38e1d48764f50a7ff8dfc5d before edit; historical branch retained; L138 deployment condition unchanged. |
| §12.2 | 219 | عدم اعتبار الإنتاج محدثاً قبل إثبات الدمج والنشر | PARTIAL | CONFORMANT | CONFORMANT | Retained: approved Update 1 |

## 7. Executive remaining work (27 clauses)

| Package | Open IDs | Required next evidence / owner action |
| --- | --- | --- |
| CC-01 (12) | §2.4, §2.5, §3.6, §3.7, §3.9, §4.5, §4.6, §10.1, §10.2, §10.3, §10.5, §10.7 | Engineering: isolated full role/tenant/read-write/Storage/legacy matrix; authoritative RPC mapping; credential flow and deployed Edge identity without exposing secrets. Separate approval for tests with writes. Not owner-only. |
| CC-04 (1) | §11.1 | Engineering: historical provenance and semantic schema/effect reconciliation; owner decision only for documented unresolved exceptions. |
| Reporting/AI (4) | §7.9, §8.4, §9.7, §11.5 | Engineering: all report/export/AI labels and common period semantics; deployed Edge parity; full first/last day golden-data tests. |
| Field UAT (6) | §5.2, §5.3, §5.7, §5.9, §7.8, §11.4 | Owner/authorized field team: camera/OCR, physical serial and mismatch/link, evidence and full cycle, reference-rate cases; record version, expected and actual results. |
| Governance and acceptance (4) | §11.2, §11.6, §11.8, §11.9 | Actual authenticated governance project loading; production origin password recovery and redirect configuration (UNVERIFIED); cross-role authenticated E2E incl GPS/Storage/billing/reporting, independent release blocker evidence and institutional UAT. Owner/authorized test team required. |

Unresolved security/performance advisor items remain tracked in Update 1, including leaked-password protection, authenticated definer surface and performance observations; §11.7 review remains accepted, not a remediation certificate. Backup/restore and CI Billing deferred checks remain independent readiness gates. No overall G8 delivery approval.

## 8. Scope and final status

- PHASE 2 EVIDENCE CLOSURE: COMPLETE for executed review and authorized reference/report documentation only; CC-01, CC-04 and Reporting/AI remain partial.
- Previous conformance: 61.84% (47/76); updated: 64.47% (49/76); clauses upgraded: 2. 26 PARTIAL, 0 NON-CONFORMANT, 1 UNVERIFIED.
- Production DB writes: 0; DDL/DML: 0; new migrations: 0; application/Edge/test edits: 0; no deployment triggered manually. Only authorized contract and new report repository changes; docs commits use [skip ci], which is not proof of any Vercel auto-deployment outcome.
- Blockers: incomplete comprehensive behavioral/Edge/runtime evidence, historical migration provenance, field UAT and recovery/acceptance. See §7. No blocker to authorized documentation publication.

## PR 170 evidence

[PR #170](https://github.com/m86781653-crypto/mizanafter/pull/170) at `e3cf2f436e7cf5681a563d8786661e0935936c05` adds local evidence to the §3.1 findings. The earlier matrix records the original review. [Test output and current accounting](CONFORMANCE_RECALCULATION_2026-12-19.md#pr-170-local-results) cover the merged change.

### §7.9 — PARTIAL

The UI and CSV use “الإنتاج المحتمل المتأثر” (`src/pages/ReportsPage.tsx:242–243,453–460`). The portable report marks `potentially_affected_production_m3` as `estimate` (`src/lib/report-export.ts:49`). The browser tests check the CSV label and value, both print views and extracted PDF text (`tests/onboarding/reporting-export.spec.ts:69–88,122–143`). Neither PDF presented the fixture estimate as measured loss.

The local Copilot verifier rejects unsupported loss metrics and an added “فاقد فعلي” label (`tests/unit/reporting-export.test.ts:108–116`). The model context still includes `estimated_water_loss_m3` and the server verifies claims before returning the answer (`supabase/functions/mizan-copilot/index.ts:105,166,202`). The field name alone does not establish a mislabelled answer. **NOT VERIFIED** — live Gemini responses and complete deployed output coverage.

### §8.4 — PARTIAL

The local tests cover Aden midnight, leap day, the exclusive end, invoice and fault timestamps, maintenance events and conflicting project or period metadata (`tests/unit/reporting-export.test.ts:31–72`). For 2024-02-29 the browser sent `p_period_end: '2024-03-01'`. The fixture had one interruption start and two overlapping details, including an earlier start (`tests/onboarding/reporting-export.spec.ts:69–88`). The two counts answer different questions.

The SQL counts starts within the period and selects overlapping interruptions for detail (`supabase/migrations/20261221001000_wp_deep_governed_reporting_snapshots.sql:111,281–284`). The projection omits `restored_at`, so the client cannot independently check every carry-in against the start boundary (`src/lib/governed-report.ts:69–71`). **NOT VERIFIED** — first and last day agreement between database results and the UI across all indicators in [the reporting contract](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md#8-reporting-contract), including production, consumption and collection. PR #170 used mocked transport.

# CC-01 Authorization Evidence

**Date:** 2026-12-15
**Baseline:** main @ 437bae07c5400b3aa5a5a9b022f421a4119d496f
**Branch:** feat/cc-01-authorization-evidence

## Scope: 10 P0 Gaps

Production is **UNVERIFIED_TOOL_LIMITATION**. No direct production database connector was available. No production queries, writes, migrations or deployment took place. All current catalog counts and runtime observations below are local. The contract is `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:15,26,28,37,46,111,113,115`. Identifiers follow `docs/g8/CONTRACT_CONFORMANCE_FINAL_2026-12-14.md:182–261`.

Seven database clauses cover project scope (§2.4), policy boundaries (§2.5), technical administration (§3.6), governed writes (§4.6), physical identity (§5.3), database isolation (§10.5) and legacy retirement (§10.7). Three code-review clauses cover credential storage (§3.7), initial password exposure (§3.9) and service credentials (§10.1). Test 6 supplements §3.7 without double counting.

## Evidence Matrix (pgTAP-testable)

Line references under 094 refer to `supabase/tests/094_cc01_authorization_matrix.test.sql`. The rejection tests assert both SQLSTATE and message. An unrelated error fails the assertion.

| Gap | Requirement | 094 test and lines | Local result | Evidence and limits |
|---|---|---|---|---|
| §2.4 | Project-scoped reads and writes | 1–2, 31–59 | PASS | PM A reads A and creates two valid orders in A. B raises P0001 REPORT_PROJECT_FORBIDDEN and 42501 WORK_ORDER_CREATE_FORBIDDEN. RLS exposes meter A and hides the existing meter B. Selected relationships only. |
| §2.5 | RLS and Storage boundaries | 12, 105–129 | PASS, partial scope | 34/34 public tables and storage.objects have RLS. Nine exact policy definitions target authenticated. Existing 089:150–183,243–249 covers selected foreign reads and audit mutations. Search, all reports and Storage HTTP behavior are not proved by this assertion. |
| §3.6 | Platform administrator | 3–5, 61–70 | PASS | Order creation, UUID assignment and execution each raise 42501 PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN. CC-05 contract 091:35–68 also covers targeted creation and positive controls. No claim about every operational RPC. |
| §3.7 partial | Password column names | 6, 72–75 | PASS | No public password-named column other than profiles.must_change_password. Resetting the role avoids information_schema visibility filtering. |
| §4.6 | Direct browser writes | 7–8, 76–81 | PASS, partial scope | Authenticated lacks table and column INSERT on maintenance_work_orders and UPDATE on invoices. Two of eleven sampled tables retain grants. |
| §5.3 | Physical meter identity | 9, 83–90 | PASS | Reader A submits meter A with B's physical serial. P0001 METER_IDENTITY_MISMATCH is raised by the capture RPC before insertion. The composite FK is separate. The test does not attribute serial comparison to a trigger. |
| §10.5 | Database isolation | 10, 31–53, 92–95 | PASS | Same PM and dates. Coverage succeeds for A and raises 42501 REPORT_ACCESS_FORBIDDEN for B without a browser. The fixture also checks direct meter visibility. |
| §10.7 | Legacy entry points | 11, 99–101 | PASS | The seven-argument fault signature denies authenticated EXECUTE. See all six targeted signatures below and 036:22–27. |

### RPC signature and migration cross-check

The following definitions were inspected in local pg_proc and pg_get_functiondef. Paths below are relative to `supabase/migrations/`.

- `20261221000000_wp_deep_01_02_reporting_integrity.sql:8–17` defines the maintenance report project check. `20261221001000_wp_deep_governed_reporting_snapshots.sql:7–16` defines the separate coverage gate.
- `20261220_platform_admin_d012_alignment.sql:7–24,117–142,188–206` supplies creation, UUID assignment and execution. The PM guard is in `20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:90–115`.
- `20261217030000_wp_closure_and_baseline_governance.sql:642–671,719–728` checks capture permission and the physical serial. `20261001013000_enforce_project_scoped_relationships.sql:40` and pg_constraint identify fk_meter_readings_project_meter on (project_id, meter_id). Seven non-internal meter_readings triggers were inventoried. The photo test does not cover meter replacement or historical values.
- `20260929221120_harden_maintenance_workflow_rpcs.sql:1–4` and `20260930182000_retire_legacy_operational_rpc_paths.sql:2,4` identify the fault target and revocations. The optional two-argument order status overload is guarded in `20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:74–78`.

- `public.mizan_assign_work_order(uuid,text,date)`
- `public.mizan_assign_work_order(uuid,uuid,date)`
- `public.mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid)`
- `public.mizan_maintenance_report(uuid,date,date)`
- `public.mizan_record_work_order_execution(uuid,numeric,text,numeric,text)`
- `public.mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)`
- `public.mizan_reporting_meter_coverage(uuid,date,date)`
- `public.mrx_capture_meter_reading(uuid,numeric,timestamp with time zone,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)`

## Evidence Matrix (Code Review)

| Gap | Requirement | Method | Result | Notes |
|---|---|---|---|---|
| §3.7 | No credentials stored in application data | Public and private metadata, RPC definitions, provisioning and Auth source | PARTIAL | Names and reviewed flows cannot establish absence in JSON, free text, logs or historical values. No production values inspected. |
| §3.9 | No initial password returned by application APIs | Page and Edge grep, Auth context, onboarding and provisioning RPCs | PASS for reviewed source | No initial password returned by the reviewed paths. No deployed response capture. |
| §10.1 | No application service_role | Source grep, user context, contract 030 | PASS for reviewed source | Six disabled-path error identifiers. No service key use found in the reviewed sources. Runtime injection unverified. |

- `grep -rn "password\|Password" src/pages/ supabase/functions/ | grep -v test` returned 72 lines in seven pages. LoginPage (10) and ResetPasswordPage (11) connect to src/context/AuthContext.tsx:17–19. ChangePasswordPage:53–65 (19) and SettingsPage:82–106 (16) invoke Supabase Auth and the password-state RPC. OnboardingPage:28–33,57–68 (7) passes the selected password to Auth and an invitation token to the claim flow. No Edge password hits.
- ProjectsPage.tsx:20,23,106–120 (3) declares an optional password field. The provisioning payload maps role, name and email. The result uses onboarding_token and a boolean. UsersPage.tsx:17,94–104,138–145,204–210 (6) handles change flags and invitation issuance. An invitation token is sensitive and distinct from an initial password.
- `20261209160000_wave4_supervisory_reporting.sql:103–122` delegates Taiz provisioning. `20261206190000_tenant_email_reservations.sql:299–309,428–429` stores a digest in private.subtenant_user_slots.token_hash and returns an invitation token. `20261206182000_login_claim_schema_resolution_01.sql:15–22` compares the digest. The two public matches for password, secret or token were profiles.must_change_password and interruption_evidence_upload_intents.cleanup_claim_token. The latter is an operational claim token. No token values are recorded.
- `grep -rn "service_role\|SERVICE_ROLE" src/ supabase/functions/` found zero frontend hits and six Edge error identifiers. In supabase/functions/*/index.ts, admin-manage-project-user and provision-subtenant return 410 at line 6. admin-bootstrap-project-user, bootstrap-authority-manager, create-project and provision-user return the disabled-path error at lines 6–9. All six require user auth at lines 4–5. The other two use user context at mizan-copilot:14–22 and mizan-interruption-evidence-cleanup:23–34. Cleanup was inspected only. src/lib/supabase.ts:3–7 uses the anon key. Contract 030:5–25 checks removal of legacy automatic provisioning and service_role references in application functions.

## Storage Tests (Partial)

094 test 12 checks storage.objects RLS, names, commands, modes, role arrays and predicate presence. Both anon and authenticated have table SELECT. No object policy targets anon or PUBLIC. Table grants alone do not establish row visibility. The expressions below come from the local catalog.

**Deferred to CC-03 Release Acceptance** — HTTP upload, replacement, download and deletion across separate users and projects. No production Storage request was sent.

| Policy | Command | Mode | Roles | USING | WITH CHECK |
| --- | --- | --- | --- | --- | --- |
| `mizan_interruption_evidence_staged_delete` | `DELETE` | `PERMISSIVE` | `authenticated` | `((bucket_id = 'meter-readings'::text) AND (split_part(name, '/'::text, 6) = '_staged'::text) AND private.mizan_interruption_evidence_cleanup_allowed(name))` | — |
| `mizan_interruption_evidence_staged_delete_guard` | `DELETE` | `RESTRICTIVE` | `authenticated` | `((bucket_id <> 'meter-readings'::text) OR ((split_part(name, '/'::text, 6) = '_staged'::text) AND private.mizan_interruption_evidence_cleanup_allowed(name)))` | — |
| `mizan_interruption_evidence_staged_insert_guard` | `INSERT` | `RESTRICTIVE` | `authenticated` | — | `((bucket_id <> 'meter-readings'::text) OR (split_part(name, '/'::text, 6) <> '_staged'::text) OR private.mizan_interruption_evidence_upload_allowed(name))` |
| `mizan_interruption_evidence_staged_update_guard` | `UPDATE` | `RESTRICTIVE` | `authenticated` | `(bucket_id <> 'meter-readings'::text)` | `(bucket_id <> 'meter-readings'::text)` |
| `mizan_meter_readings_evidence_insert` | `INSERT` | `PERMISSIVE` | `authenticated` | — | `((bucket_id = 'meter-readings'::text) AND (cardinality(storage.foldername(name)) = 2) AND ((storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$'::text) AND private.mizan_can_write_project(private.mizan_evidence_project_id(name), 'meter_readings'::text, 'insert'::text))` |
| `mizan_meter_readings_evidence_select` | `SELECT` | `PERMISSIVE` | `authenticated` | `((bucket_id = 'meter-readings'::text) AND (COALESCE((storage.foldername(name))[2], ''::text) <> 'production'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND (private.mizan_user_role() <> 'central_governance'::text) AND private.mizan_has_permission('project.read'::text))` | — |
| `mizan_staged_evidence_read_owner` | `SELECT` | `RESTRICTIVE` | `authenticated` | `((bucket_id <> 'meter-readings'::text) OR (split_part(name, '/'::text, 6) <> '_staged'::text) OR ((owner_id = (( SELECT auth.uid() AS uid))::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name))))` | — |
| `mizan_water_production_evidence_insert` | `INSERT` | `PERMISSIVE` | `authenticated` | — | `((bucket_id = 'meter-readings'::text) AND ((storage.foldername(name))[2] = 'production'::text) AND ((storage.foldername(name))[3] ~* '^[0-9a-f-]{36}$'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND private.mizan_has_permission('water.production.capture'::text) AND ((cardinality(storage.foldername(name)) = 3) OR (((storage.foldername(name))[4] = 'interruption'::text) AND private.mizan_has_permission('maintenance.execute'::text) AND private.mizan_interruption_evidence_upload_allowed(name))))` |
| `mizan_water_production_evidence_select` | `SELECT` | `PERMISSIVE` | `authenticated` | `((bucket_id = 'meter-readings'::text) AND ((storage.foldername(name))[2] = 'production'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND private.mizan_has_permission('water.production.read'::text))` | — |

## Baseline Conformance Update

| Measure | Exact result |
|---|---|
| Initial inventory, CONTRACT_CONFORMANCE_2026-12-14.md:224–229 | 44 / 76 = 1100/19 % |
| Latest recorded baseline, CONTRACT_CONFORMANCE_FINAL_2026-12-14.md:13–22 | 49 / 76 = 1225/19 % |
| Evidence executed | 7/7 database clauses and 3/3 source reviews, including the overlapping column check |
| Completed local scenarios | 5/7 database (§2.4, §3.6, §5.3, §10.5, §10.7) and 2/3 code (§3.9, §10.1) = 7/10 |
| Remaining partial | §2.5 HTTP Storage and broader boundaries, §4.6 full action-to-RPC mapping, §3.7 actual values |
| Local projection if the seven scoped results are accepted as full closures | (49 + 7) / (76 − 0) = 56/76 = 1400/19 % |
| Confirmed overall conformance carried forward | (49 + 0) / (76 − 0) = 49/76 = 1225/19 % |

Percentages are exact fractions. The latest 49 includes prior approved changes. No separate WP-DEEP uplift was counted without a clause-by-clause decision. The final overlay at lines 191–192,198–201,207,210,244,248,250 records broader proof requirements. This package provides local evidence without independently promoting those ten contract-wide clauses. In particular the local definer count cannot replace the 57 in the Security Advisor backlog.

## Out of CC-01 Scope

- §10.2 and §10.3 remain a separate complete definer review under G8-P1-TICKET-05.
- §10.4 already has owner-approved wording in the final overlay at line 26. No new decision was made.
- §11.4–§11.9 belong to CC-03 release acceptance, §11.1 to CC-04 migration reconciliation.
- WP-DEEP-03, CC-05, A3 deferral, historical 067, PostGIS, DEC-RM-09 and DEC-RM-10 remain unchanged. The new test does not address or mutate stored closure records.

## Verification Approach

- GitHub confirmed #141, #142 and #143 merged into main at 679be37, 7f54eb8 and 437bae0 respectively. The first is outside the five-entry log.
- Supabase CLI 3.5.0, disposable Docker project mizan-cc01 on 127.0.0.1:61422. After resolving a port collision and disk exhaustion, local reset replayed 197 migrations. The temporary copy followed the core workflow's A3 deferral. Studio, Logflare, Vector and the Edge runtime were excluded from startup. Database, Auth and Storage were available.
- Catalog reads used default_transaction_read_only=on. Contract 094 uses authenticated JWT subjects inside BEGIN and ROLLBACK. The full local core run used the repository interruption fixture required for 066.
- CLI 3.5.0 takes positional file paths. Run `supabase test db supabase/tests/094_cc01_authorization_matrix.test.sql` then supply all 85 Core files from the manifest to `supabase test db`. The 85 already include 094. Historical 067 is outside Core under CANONICAL_TEST_MANIFEST.md:13.
- CI registration follows 093 in .github/workflows/database-contract.yml:759–761. The manifest lists 094 at line 127. Its header retains the literal range 001–093 imposed by scripts/ci/check-contract-manifest.mjs:56. The actual file and active counts are generated and verified. The generator is outside the four authorized files.

```text
094
All tests successful.
Files=1, Tests=12,  0 wallclock secs ( 0.01 usr +  0.00 sys =  0.01 CPU)
Result: PASS

Core
All tests successful.
Files=85, Tests=1024,  5 wallclock secs ( 0.24 usr  0.08 sys +  0.56 cusr  0.21 csys =  1.09 CPU)
Result: PASS

Verified 86 contracts: 85 core, 9 G8, independent 068 and historical 067.
```

## Local catalog evidence

### 1.1, 1.3 and 1.6 — RLS and table grants

34/34 public ordinary tables have RLS. SELECT grants cover 27 anon and 28 authenticated tables. The last three columns are authenticated grants. Of 25 public relations with project_id, 24 are base tables and one is the mizan_water_balance view. The view is excluded from the table count. There are 35 public foreign keys beginning with project_id and a related identifier.

| Table | project_id | 1.6 sample | RLS | anon SELECT | auth SELECT | INSERT | UPDATE | DELETE |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `ai_logs` | yes | no | yes | yes | yes | no | no | no |
| `assets` | yes | no | yes | yes | yes | no | no | no |
| `audit_logs` | yes | yes | yes | yes | yes | no | no | no |
| `customers` | yes | yes | yes | yes | yes | yes | yes | yes |
| `districts` | no | no | yes | yes | yes | yes | yes | yes |
| `faults` | yes | yes | yes | yes | yes | no | no | no |
| `field_tasks` | yes | no | yes | yes | yes | yes | yes | yes |
| `interruption_evidence_upload_intents` | yes | no | yes | no | no | no | no | no |
| `invoices` | yes | yes | yes | yes | yes | no | no | no |
| `kpi_snapshots` | yes | no | yes | yes | yes | yes | yes | yes |
| `maintenance_work_orders` | yes | yes | yes | yes | yes | no | no | no |
| `meter_readings` | yes | yes | yes | yes | yes | yes | yes | yes |
| `meters` | yes | yes | yes | yes | yes | no | no | no |
| `mizan_permissions` | no | no | yes | no | no | no | no | no |
| `mizan_role_catalog` | no | no | yes | no | no | no | no | no |
| `mizan_role_permissions` | no | no | yes | no | no | no | no | no |
| `notifications` | yes | no | yes | yes | yes | yes | yes | yes |
| `organizations` | no | no | yes | yes | yes | yes | yes | yes |
| `payments` | yes | yes | yes | yes | yes | no | no | no |
| `profiles` | yes | no | yes | yes | yes | yes | yes | yes |
| `project_seq_counters` | yes | no | yes | no | no | no | no | no |
| `projects` | no | no | yes | yes | yes | yes | yes | yes |
| `pump_operation_cycles` | yes | yes | yes | yes | yes | no | no | no |
| `pumps` | yes | no | yes | yes | yes | yes | yes | yes |
| `regions` | no | no | yes | yes | yes | yes | yes | yes |
| `seq_counters` | no | no | yes | no | no | no | no | no |
| `service_interruptions` | yes | yes | yes | no | yes | no | no | no |
| `tanks` | yes | no | yes | yes | yes | yes | yes | yes |
| `tariff_tiers` | no | no | yes | yes | yes | no | no | no |
| `tariffs` | yes | no | yes | yes | yes | no | no | no |
| `tenants` | no | no | yes | yes | yes | no | no | no |
| `water_production_meters` | yes | no | yes | yes | yes | no | no | no |
| `water_production_readings` | yes | yes | yes | yes | yes | no | no | no |
| `wells` | yes | no | yes | yes | yes | yes | yes | yes |

Nine of eleven sampled tables deny all three authenticated table writes. Grants remain on customers and meter_readings. The browser invokes customer creation via RPC and updates status directly in src/pages/CustomersPage.tsx:124,164. MRX capture uses src/lib/mrxOfflineQueue.ts:353 and src/lib/mirrorSync.ts:200. The predicate in 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:154–214 permits a scoped meter.capture insert and role-dependent customer operations. Table ACLs alone do not establish the outcome of a given request.

| Table | Policy | Operation | Roles | USING | WITH CHECK |
| --- | --- | --- | --- | --- | --- |
| `customers` | `ins_customers` | `INSERT` | `authenticated` | — | `private.mizan_can_write_project(project_id, 'customers'::text, 'insert'::text)` |
| `customers` | `mizan_tenant_update` | `UPDATE` | `authenticated` | `private.mizan_can_write_project(project_id, 'customers'::text, 'update'::text)` | `private.mizan_can_write_project(project_id, 'customers'::text, 'update'::text)` |
| `meter_readings` | `del_readings` | `DELETE` | `authenticated` | `private.mizan_can_write_project(project_id, 'meter_readings'::text, 'delete'::text)` | — |
| `meter_readings` | `ins_readings` | `INSERT` | `authenticated` | — | `private.mizan_can_write_project(project_id, 'meter_readings'::text, 'insert'::text)` |
| `meter_readings` | `mizan_tenant_update` | `UPDATE` | `authenticated` | `private.mizan_can_write_project(project_id, 'meter_readings'::text, 'update'::text)` | `private.mizan_can_write_project(project_id, 'meter_readings'::text, 'update'::text)` |

### 1.7 — Legacy RPCs

| Public signature | authenticated EXECUTE |
| --- | --- |
| `mizan_update_work_order_status(uuid,text)` | no |
| `mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)` | no |
| `mizan_update_work_order_status(uuid,text,text)` | no |
| `mizan_report_service_interruption(uuid,text,text,text,text,text,timestamp with time zone,integer,numeric)` | no |
| `mizan_assign_work_order(uuid,text,date)` | yes |
| `mizan_assign_work_order(uuid,uuid,date)` | yes |

The text overload rejects assignment with WORK_ORDER_TEXT_ASSIGNMENT_DISABLED after the administrator guard (20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:308–320). The active UUID path is used in src/pages/MaintenancePage.tsx:432–436. No calls to the other three retired names were found under src/ or supabase/functions/.

### 1.4 — Private catalog

67 signatures including 45 definers. EXECUTE counts are 0 anon, 15 authenticated, 0 service_role. Contract 089:13–38 checks the private allowlist.

| Signature | Definer | Configuration | anon | authenticated | service_role |
| --- | --- | --- | --- | --- | --- |
| `private._mizan_operational_metrics(uuid,date,date)` | no | `search_path=""` | no | yes | no |
| `private.mizan_assert_billing_date_open(uuid,timestamp with time zone)` | yes | `search_path=""` | no | no | no |
| `private.mizan_assess_meter_reading_quality()` | yes | `search_path=""` | no | no | no |
| `private.mizan_audit_row_change()` | yes | `search_path=""` | no | no | no |
| `private.mizan_auth_email_changed()` | yes | `search_path=""` | no | no | no |
| `private.mizan_authorize_period_close(uuid)` | no | `search_path=""` | no | no | no |
| `private.mizan_bill_reviewed_reading()` | yes | `search_path=""` | no | no | no |
| `private.mizan_bind_invoice_source_reading()` | yes | `search_path=""` | no | no | no |
| `private.mizan_block_audit_mutation()` | yes | `search_path=""` | no | no | no |
| `private.mizan_calculate_consumption_fee(uuid,numeric)` | yes | `search_path=""` | no | no | no |
| `private.mizan_calculate_consumption_fee_for_period(uuid,numeric,integer)` | yes | `search_path=""` | no | no | no |
| `private.mizan_can_access_project(uuid)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_can_manage_project_user(uuid)` | yes | `search_path=""` | no | no | no |
| `private.mizan_can_write_project(uuid,text,text)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_clear_must_change_password(uuid)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_commit_interruption_evidence_intent()` | yes | `search_path=""` | no | no | no |
| `private.mizan_create_slot(uuid,uuid,text,text,text,uuid)` | yes | `search_path=""` | no | no | no |
| `private.mizan_current_receivables(uuid)` | no | `search_path=""` | no | yes | no |
| `private.mizan_evidence_project_id(text)` | no | `search_path=""` | no | yes | no |
| `private.mizan_expire_slots(uuid,text,text)` | yes | `search_path=""` | no | no | no |
| `private.mizan_guard_accepted_production_evidence()` | yes | `search_path=""` | no | no | no |
| `private.mizan_guard_closed_billing_period()` | yes | `search_path=""` | no | no | no |
| `private.mizan_guard_committed_interruption_intent()` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_fault_restoration(uuid,uuid)` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_invoice_calculation_snapshot()` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_measured_tank_level()` | yes | `search_path=""` | no | no | no |
| `private.mizan_guard_payment_invoice()` | yes | `search_path=""` | no | no | no |
| `private.mizan_guard_pending_period_receipts()` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_pending_readings(uuid,date,date)` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_print_identity_snapshot()` | no | `search_path=""` | no | no | no |
| `private.mizan_guard_reading_chain()` | no | `search_path=""` | no | no | no |
| `private.mizan_has_permission(text)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_household_history_sync()` | yes | `search_path=""` | no | no | no |
| `private.mizan_household_members_for_date(uuid,date)` | yes | `search_path=""` | no | no | no |
| `private.mizan_interruption_evidence_cleanup_allowed(text)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_interruption_evidence_object_metadata(text)` | yes | `search_path=""` | no | no | no |
| `private.mizan_interruption_evidence_object_version_count(text)` | yes | `search_path=""` | no | no | no |
| `private.mizan_interruption_evidence_upload_allowed(text)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_invoice_tier_snapshot(uuid,numeric,integer,integer)` | no | `search_path=""` | no | no | no |
| `private.mizan_is_platform_admin()` | yes | `search_path=""` | no | yes | no |
| `private.mizan_issue_invoice_for_reading(uuid,date,date)` | yes | `search_path=""` | no | no | no |
| `private.mizan_meter_opening_value(uuid,uuid)` | no | `search_path=""` | no | no | no |
| `private.mizan_period_end_receivables(uuid,date)` | no | `search_path=""` | no | no | no |
| `private.mizan_previous_billable_reading(uuid,uuid,timestamp with time zone)` | no | `search_path=""` | no | no | no |
| `private.mizan_profile_email_changed()` | yes | `search_path=""` | no | no | no |
| `private.mizan_receivables_as_of_date(uuid,uuid,date)` | no | `search_path=""` | no | no | no |
| `private.mizan_refresh_email(text,boolean)` | yes | `search_path=""` | no | no | no |
| `private.mizan_reject_evidence_truncate()` | no | `search_path=""` | no | no | no |
| `private.mizan_reject_period_closure_mutation()` | no | `search_path=pg_catalog, public` | no | no | no |
| `private.mizan_require_project_manager(text)` | no | `search_path=""` | no | no | no |
| `private.mizan_restricted_signup_role(jsonb,jsonb)` | no | `search_path=""` | no | no | no |
| `private.mizan_signal_completed_cycle()` | no | `search_path=""` | no | no | no |
| `private.mizan_slot_email_changed()` | yes | `search_path=""` | no | no | no |
| `private.mizan_slot_project_scope(uuid)` | yes | `search_path=""` | no | no | no |
| `private.mizan_sync_meter_after_invoice()` | yes | `search_path=""` | no | no | no |
| `private.mizan_sync_meter_reading_quality_review_status()` | yes | `search_path=""` | no | no | no |
| `private.mizan_tank_storage_delta(uuid,timestamp with time zone,timestamp with time zone)` | yes | `search_path=""` | no | yes | no |
| `private.mizan_touch_updated_at()` | no | `search_path=""` | no | no | no |
| `private.mizan_user_must_change_password()` | yes | `search_path=""` | no | yes | no |
| `private.mizan_user_project_id()` | yes | `search_path=""` | no | yes | no |
| `private.mizan_user_role()` | yes | `search_path=""` | no | yes | no |
| `private.mizan_user_tenant_id()` | yes | `search_path=""` | no | yes | no |
| `private.mizan_validate_production_cycle_observation_order()` | yes | `search_path=""` | no | no | no |
| `private.mizan_validate_production_measurement_scope()` | yes | `search_path=""` | no | no | no |
| `private.mizan_validate_production_observation_time()` | yes | `search_path=""` | no | no | no |
| `private.mizan_validate_profile_role_change()` | yes | `search_path=""` | no | no | no |
| `private.mizan_write_audit(uuid,text,text,uuid,jsonb,jsonb,text,text)` | yes | `search_path=""` | no | no | no |

### 1.5 — Public SECURITY DEFINER catalog

81 signatures including 53 executable by authenticated and none by anon. This inventory records grants. The full internal guard review is separate. Each signature below is in public.

| Signature | Configuration | anon | authenticated |
| --- | --- | --- | --- |
| `get_user_project_id()` | `search_path=""` | no | yes |
| `handle_new_user()` | `search_path=""` | no | no |
| `is_super_admin()` | `search_path=""` | no | yes |
| `mizan_add_meter_to_customer(uuid,uuid,text,text,integer,text)` | `search_path=""` | no | yes |
| `mizan_assign_asset_number()` | `search_path=""` | no | no |
| `mizan_assign_customer_number()` | `search_path=""` | no | no |
| `mizan_assign_fault_number()` | `search_path=""` | no | no |
| `mizan_assign_field_task_number()` | `search_path=""` | no | no |
| `mizan_assign_invoice_number()` | `search_path=""` | no | no |
| `mizan_assign_meter_number()` | `search_path=""` | no | no |
| `mizan_assign_operational_number()` | `search_path=""` | no | no |
| `mizan_assign_pump_number()` | `search_path=""` | no | no |
| `mizan_assign_tank_number()` | `search_path=""` | no | no |
| `mizan_assign_well_number()` | `search_path=""` | no | no |
| `mizan_assign_work_order(uuid,text,date)` | `search_path=""` | no | yes |
| `mizan_assign_work_order(uuid,uuid,date)` | `search_path=""` | no | yes |
| `mizan_assign_work_order_number()` | `search_path=""` | no | no |
| `mizan_before_auth_user_created(jsonb)` | `search_path=""` | no | no |
| `mizan_cancel_interruption_evidence_upload_intent(uuid)` | `search_path=""` | no | yes |
| `mizan_capture_interruption_meter_reading(uuid,numeric,timestamp with time zone,text,numeric,numeric,numeric,text,text,text,numeric,text)` | `search_path=""` | no | yes |
| `mizan_capture_water_production_reading(uuid,numeric,timestamp with time zone,text,text,numeric,numeric,numeric,text,text,numeric,text)` | `search_path=""` | no | yes |
| `mizan_central_admin_activity(uuid)` | `search_path=""` | no | yes |
| `mizan_central_supervisory_report(date,date,uuid,uuid)` | `search_path=""` | no | yes |
| `mizan_check_period_closure_readiness(uuid,date)` | `search_path=""` | no | yes |
| `mizan_check_period_closure_readiness(uuid,date,date)` | `search_path=""` | no | yes |
| `mizan_claim_interruption_evidence_upload_cleanup(uuid)` | `search_path=""` | no | yes |
| `mizan_claim_subtenant_user_slot(text)` | `search_path=""` | no | yes |
| `mizan_close_project_period(uuid,date,date)` | `search_path=""` | no | yes |
| `mizan_close_work_order(uuid,text)` | `search_path=""` | no | yes |
| `mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid)` | `search_path=""` | no | yes |
| `mizan_create_customer_with_meter(uuid,text,text,text,text,text,integer,text,text,text,integer,text)` | `search_path=""` | no | yes |
| `mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric)` | `search_path=""` | no | yes |
| `mizan_create_invoice(uuid,uuid,uuid,date,date)` | `search_path=""` | no | no |
| `mizan_create_subtenant(text,text,text)` | `search_path=""` | no | no |
| `mizan_create_targeted_work_order(uuid,text,text,text,text,date,uuid,text,uuid)` | `search_path=""` | no | yes |
| `mizan_create_tariff_with_tiers(uuid,text,text,numeric,numeric,numeric,integer,jsonb)` | `search_path=""` | no | yes |
| `mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid)` | `search_path=""` | no | yes |
| `mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text)` | `search_path=""` | no | yes |
| `mizan_fault_to_work_order()` | `search_path=""` | no | no |
| `mizan_finalize_interruption_evidence_upload_intent(uuid)` | `search_path=""` | no | yes |
| `mizan_get_certified_report(uuid,date,date)` | `search_path=""` | no | yes |
| `mizan_get_interruption_evidence_upload_intent(uuid)` | `search_path=""` | no | yes |
| `mizan_get_pending_interruption_evidence_upload(uuid,text)` | `search_path=""` | no | yes |
| `mizan_get_project_period_closure(uuid,date)` | `search_path=""` | no | yes |
| `mizan_issue_subtenant_user_slot(uuid,text,text,text)` | `search_path=""` | no | yes |
| `mizan_list_project_users(uuid)` | `search_path=""` | no | yes |
| `mizan_list_reporting_cycles(uuid)` | `search_path=""` | no | yes |
| `mizan_list_subtenant_user_slots(uuid)` | `search_path=""` | no | yes |
| `mizan_list_tank_level_readings(uuid,uuid,integer,timestamp with time zone)` | `search_path=""` | no | yes |
| `mizan_log_ai_interaction(uuid,text,text,text,boolean,text)` | `search_path=""` | no | yes |
| `mizan_manage_project_user_profile(uuid,text,text,boolean)` | `search_path=""` | no | yes |
| `mizan_mark_interruption_evidence_upload_started(uuid)` | `search_path=""` | no | yes |
| `mizan_mark_work_order_memo_issued(uuid)` | `search_path=""` | no | yes |
| `mizan_monthly_maintenance_report(uuid,date)` | `search_path=""` | no | no |
| `mizan_next_project_code(uuid,text,text)` | `search_path=""` | no | no |
| `mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)` | `search_path=""` | no | yes |
| `mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,text,integer,numeric,numeric,text,date,uuid,jsonb)` | `search_path=""` | no | yes |
| `mizan_record_payment(uuid,numeric,text,text,text)` | `search_path=""` | no | no |
| `mizan_record_payment(uuid,numeric,text,text,text,uuid)` | `search_path=""` | no | yes |
| `mizan_record_tank_level_reading(uuid,uuid,timestamp with time zone,uuid,numeric,numeric,text)` | `search_path=""` | no | yes |
| `mizan_record_work_order_execution(uuid,numeric,text,numeric,text)` | `search_path=""` | no | yes |
| `mizan_register_asset(uuid,text,text,text,text,text,text,text,numeric,numeric,date,date)` | `search_path=""` | no | yes |
| `mizan_register_water_production_meter(uuid,uuid,uuid,text,text,numeric,date,text)` | `search_path=""` | no | yes |
| `mizan_reissue_subtenant_user_slot(uuid,uuid)` | `search_path=""` | no | yes |
| `mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)` | `search_path=""` | no | no |
| `mizan_report_fault_with_impact(uuid,text,text,text,uuid,uuid,uuid,boolean,text,timestamp with time zone,text,text,text,uuid,numeric)` | `search_path=""` | no | yes |
| `mizan_report_service_interruption(uuid,text,text,text,text,text,timestamp with time zone,integer,numeric)` | `search_path=""` | no | no |
| `mizan_restore_service_interruption(uuid,uuid,numeric)` | `search_path=""` | no | yes |
| `mizan_review_payment(uuid,text,text)` | `search_path=""` | no | yes |
| `mizan_revoke_subtenant_user_slot(uuid,uuid)` | `search_path=""` | no | yes |
| `mizan_start_pump_operation_cycle(uuid,uuid,timestamp with time zone,text)` | `search_path=""` | no | yes |
| `mizan_stop_pump_operation_cycle(uuid,uuid,timestamp with time zone,text)` | `search_path=""` | no | yes |
| `mizan_update_fault_status(uuid,text,text)` | `search_path=""` | no | no |
| `mizan_update_service_interruption_status(uuid,text,text)` | `search_path=""` | no | no |
| `mizan_update_work_order_status(uuid,text)` | `search_path=""` | no | no |
| `mizan_update_work_order_status(uuid,text,text)` | `search_path=""` | no | no |
| `mrx_capture_meter_reading(uuid,numeric,timestamp with time zone,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)` | `search_path=""` | no | yes |
| `mrx_review_meter_reading(uuid,text,text)` | `search_path=""` | no | yes |
| `next_project_seq_number(text,uuid)` | `search_path=""` | no | no |
| `next_seq_number(text)` | `search_path=""` | no | no |
| `set_meter_reading_business_date()` | `search_path=""` | no | no |

# G8-P1 Backlog — Post-Launch Items

## G8-P1-TICKET-01: Review service_role EXECUTE on internal MIZAN helpers

- Source: OBS-P2B-DEC-RM-10-02.
- Seven signatures:
  * public.enforce_profile_tenant_alignment()
  * public.enforce_project_tenant_alignment()
  * public.get_user_tenant_id()
  * public.is_main_tenant_user()
  * public.is_tenant_manager()
  * public.rls_auto_enable()
  * public.validate_meter_reading_invariants()
- Status: ACCEPTED FOR BACKLOG; non-blocking (Owner decision; admin role, internal use).
- Due: 30 days post-launch.
- Action: Evaluate whether any EXECUTE grants can be safely restricted after dependency and authorization regression verification; separate approval required.

## Other deferred items

- GitHub CI re-run after Billing resolves (Owner estimate: ~19 days).
- PostGIS anon exception review annually (Owner decision; accepted platform constraint in DELIVERY_PACK.md:93).
- Vercel team access audit.

## G8-P1-TICKET-02: Platform Admin Tenant Provisioning Vision
- **Operative owner decision (2026-12-24)** — P0, open. Secure, governed and scalable sub-tenant provisioning is required before the integrated field trial. Use the authorized provisioning workflow and verify effective authorization, transactional initialization, duplicate and concurrent requests, lifecycle transitions, rollback and audit integrity. This decision does not grant provisioning authority to additional roles or change the single-main-tenant model.
- **Historical record (2026-12-14)** — The original vision, deferral and unresolved questions are preserved below for lineage.
- Status: ACCEPTED — DEFERRED
- Date: 2026-12-14
- Owner: Owner (Mofeed Al-Salami)
- Vision:
  - Platform Admin can create main_tenants
  - Platform Admin can create standalone sub_tenants
  - Platform Admin creates sub_tenants (in addition to central_governance)
- Current State (owner-provided deployment context):
  - Only central_governance can create sub_tenants
  - No RPC for main_tenant creation
  - Constraint ux_one_active_main_tenant prevents multiple main_tenants
- Blockers:
  1. Main Tenant Model: Single (current) vs Multiple
  2. ux_one_active_main_tenant constraint
  3. mizan_provision_subtenant guard (requires central_governance)
  4. tenants_sub_has_parent constraint
- Decision Needed: Main Tenant Model (A or B)
- Timing: After field trial
- Priority: P1

## G8-P1-TICKET-03: Main Tenant Model Decision
- **Operative owner decision (2026-12-24)** — Keep a single main tenant. The integrated field trial must cover an architecture with no application-level limit on the number of sub-tenants, subject to verified infrastructure capacity and operational constraints. The former 2–3 sub-tenant assumption no longer governs trial scope. Operational capacity remains unverified.
- **Historical record (2026-12-14)** — The original decision and reconsideration timing are preserved below for lineage.
- Status: ACCEPTED — DEFERRED
- Date: 2026-12-14
- Decision: Single Main Tenant (Option A) for now
- Reconsider: After field trial with 2-3 sub-tenants
- Options:
  - A: Single Main Tenant (current) — no change
  - B: Multiple Main Tenants — remove ux_one_active_main_tenant
- Priority: P1

## G8-P1-TICKET-04: WP-DEEP Rollback Rehearsal
- Status: DEFERRED
- Date: 2026-12-15
- Requirement: Rehearse Reverse-DDL on isolated env
- Reason: RB-01 not execution-tested
- Due: Before any production emergency
- Priority: P2 (safety)

## G8-P1-TICKET-05: Security Advisor 57 authenticated DEFINER
- **Operative owner decision (2026-12-24)** — P0, open. Effective-privilege verification, privileged-function security and cross-tenant isolation are mandatory before the integrated field trial. Determine the relevant inventory and direct and indirect reachability across schemas, including role inheritance and effective EXECUTE access. Verify authorized paths and cross-tenant denials using isolated runtime tests. The historical count of 57 is not the operative scope.
- **Historical record (2026-12-15)** — The original advisory scope and deferral are preserved below for lineage.
- Status: DEFERRED
- Date: 2026-12-15
- Requirement: Audit all 57 authenticated DEFINER functions
- Subset: 2 new (mizan_get_certified_report, mizan_list_reporting_cycles)
- Verify: Internal guards enforce proper authorization
- Due: In CC-01
- Priority: P1

## G8-P1-TICKET-06: Remove direct write grants from customers and route status updates via RPC
- **Status:** CLOSED — VERIFIED IN PROD (§4.6 CONFORMANT)
- **Closure evidence:** [TICKET_06_CLOSURE_EVIDENCE.md](TICKET_06_CLOSURE_EVIDENCE.md)
- **Conformance:** 50/76 (1250/19%).
- **Merged SHA:** `29f42a9f3354eb8c57fd87de9cf5350cc02cdad8`
- **Date:** 2026-12-16
- **Owner:** Mofeed Alsalami
- **Contract Clause:** §4.6 (Direct browser writes to governed operational tables are denied where an authoritative RPC exists)
- **Finding:** CC-01 §4.6 production & source investigation confirmed architectural violation on `customers`:
  - `authenticated` holds table-level & column-level `INSERT`/`UPDATE`/`DELETE` grants on `public.customers`.
  - Permissive RLS policies (`mizan_tenant_insert`, `mizan_tenant_update`) allow conditional writes via `private.mizan_can_write_project` (`customer.manage` + project scope), preventing cross-tenant exploitation, while `mizan_tenant_delete` denies `DELETE` (`qual = false`).
  - Frontend uses direct `UPDATE` in `src/pages/CustomersPage.tsx:162-167` (`handleToggleStatus`) to toggle `active` / `suspended` status because no governing RPC exists for customer status updates (`mizan_create_customer_with_meter` and `mizan_register_subscriber` cover `INSERT` only).
  - By contrast, `public.meter_readings` was verified `OK` on production (`0/3` authenticated table/column write grants; all writes governed via `mrx_capture_meter_reading` and `mrx_review_meter_reading`).
- **Remediation Plan (Mandatory Sequence — Do Not Revoke Before RPC + UI Cutover):**
  1. Create governed `SECURITY DEFINER` RPC (e.g., `mizan_toggle_customer_status`) enforcing project access, `customer.manage` permission, non-platform-admin guard, and audit trail (`trg_audit_customers`).
  2. Update `src/pages/CustomersPage.tsx` (`handleToggleStatus`) and any remaining direct write paths to call the governed RPC.
  3. Add pgTAP contract tests verifying RPC authorization, cross-tenant denial, and direct write denial.
  4. Revoke direct `INSERT`/`UPDATE`/`DELETE` grants on `public.customers` from `authenticated` in an approved migration with verified rollback.
  5. Run full regression and offline/sync verification.
- **Priority:** P1 (Architectural conformance; mitigated in production by RLS and audit triggers)
- **Blocking Release:** NO — Deferred until after CC-03 and CC-04.

## G8-P1-TICKET-07: Audit Logs RLS vs project_manager audit.read Mismatch

- **Status:** ACCEPTED — DEFERRED to CC-02
- **Date:** 2026-12-16
- **Owner:** Mofeed Alsalami
- **Contract Clause:** Role permissions catalog conformance
- **Finding:**
  - Catalog: `('project_manager','audit.read')` at `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:41` (direct repository verification).
  - RLS policy `sel_audit`: `is_super_admin()` (platform_admin only; owner-supplied Codex/local DB evidence).
  - Result: PM cannot read audit logs of own project (reported local behavior; not independently verified on production in this documentation round).
- **Evidence:**
  - Codex Case 2 FAIL: "Expected length: 1, Received length: 0" (owner-supplied).
  - Local DB verified: `sel_audit → is_super_admin()` (owner-supplied).
- **Security Classification:** SAFE (RLS blocks unauthorized access), within the reported denial scenario.
  - This is a Contract Mismatch, not a demonstrated security vulnerability. No broader security assurance is implied.
- **Remediation Options (Owner decision required):**
  - A) Extend RLS to include `has_permission('audit.read')` + project_scope.
  - B) RPC route: `mizan_list_project_audit()` governed (recommended by owner).
  - C) Remove audit.read from PM catalog (catalog adjustment).
- **Impact Analysis Required:** Before remediation.
- **Priority:** P1 (Conformance, not security)
- **Blocking:** NO — Audit event created and readable by super_admin (owner-supplied access evidence; event existence independently verified).
- **Evidence boundary:** No production query or behavioral test for PM audit access was run in this documentation-only round. Verify live policy and effective role scope in CC-02 before remediation. No option is approved for implementation by this record.

## G8-P2-TICKET-08: Chromium CSS font loading and Arabic fallback

- **Status:** INFORMATIONAL — CSS path root cause unresolved
- **Priority:** P2
- **Date:** 2026-12-17
- **Finding (owner-supplied):** Chromium 140.0.7339.0 fails CSS font loading for Cairo Variable (`NetworkError`), while direct `FontFace + ArrayBuffer` loading succeeds. Root cause of the CSS path remains unresolved; named Arabic fallback stack (`PR #152`) mitigates the zero-height rendering collapse.
- **Merged SHA:** `f5bc3a81fa360ecf22bdf0c8f07e15957b262214` ([PR #152](https://github.com/m86781653-crypto/mizanafter/pull/152)).
- **Evidence boundary:** PR documents local operational-cycle and period-closure passes on Chromium 140.0.7339.0; no independent reproduction of the font-loading diagnosis or production runtime verification in this round. No new conformance closure claimed.

## G8-P3-TICKET-10: Edge Function boot blocked by sandbox DNS
- Status: DEFERRED (environmental)
- Priority: P3 (tool limitation)
- Date: 2026-12-18
- Finding: Edge Runtime fails to load `@supabase/server` from `registry.npmjs.org` (`503 BOOT_ERROR`, `Temporary failure in name resolution`).
- Impact: Storage Edge Function authorization tests blocked in sandbox.
- Workaround: Run on an authorized environment with DNS access.

## G8-P3-TICKET-11: Centralize Arabic font-family fallback stack
- Status: CLOSED
- Original finding: Font stack duplicated in 5 places (`src/index.css:10`, `tailwind.config.js:7-8`, `src/lib/report-print.ts:23`, `src/lib/invoice-print.ts:4`, `src/lib/maintenance-print.ts:5`).
- Resolution: Tailwind and the report, invoice and maintenance print templates use the stack in `src/lib/fonts.ts`. Keep `src/index.css` synchronized manually. Invoice and maintenance styles retain the `font:12px` shorthand.
- Verification: `npm run build` exited 0. Playwright reported `6 passed (42.8s)` for the six selected onboarding tests and exited 0.

## G8-P3-TICKET-12: Audit for font shorthand / inline style blocks
- Status: CLOSED (automated font/shorthand/index.css sync audit added and passing)
- Finding: Initial `grep` on `font-family` missed `invoice-print.ts` and `maintenance-print.ts` because they use CSS `font:` shorthand.
- Remediation: Include `font:`, `<style>`, and inline style checks in future CSS audits.

## G8-P2-TICKET-13: PDF extraction tests for Billing/Maintenance
- Status: CLOSED (verified with explicit Arabic PDF variants, see TICKET-17)
- Verification: The six print tests passed locally (`PLAYWRIGHT_EXIT=0`). Billing and Maintenance generate PDFs in print mode and use `pdftotext -layout` to check Arabic labels, the customer identity at issuance, the meter serial, the work description and the work order number.

## G8-P2-TICKET-14: Cross-tenant RPC tests missing from a3_rls_authorization
- Status: CLOSED (verified: AUTHORIZATION_EXIT=0, 400 CUSTOMER_WRITE_FORBIDDEN / CUSTOMER_NOT_FOUND)
- Date: 2026-12-18
- Finding: Scan of `supabase/tests/a3_rls_authorization.integration.mjs` (356 lines) found 0 cross-tenant RPC tests.
  TICKET-06 (migration 20261221001002) moved customer status writes to RPC (`mizan_toggle_customer_status`),
  but no test verifies that an RPC call targeting another tenant's customer is rejected.
- Test file has RPC infrastructure (`rpc()` helper at line 150-152) but no cross-tenant RPC invocation.
- Impact: Cross-tenant RPC isolation is not verified. RPC callers with a valid session could
  potentially affect another tenant's resources if RPC itself lacks tenant checks.
- Remediation: Add cross-tenant RPC tests for critical RPCs:
  - `mizan_toggle_customer_status` (Alpha attempts on Beta's customer)
  - `mizan_record_payment` (cross-tenant)
  - Others as identified
- Priority: P2 (security coverage gap)

## G8-P2-TICKET-15: Cross-tenant customer SELECT tests missing from a3_rls_authorization
- Status: CLOSED (verified: AUTHORIZATION_EXIT=0, HTTP 200 [])
- Date: 2026-12-18
- Finding: No cross-tenant SELECT test on `public.customers` for subtenant isolation.
  Before TICKET-06: cross-tenant customer isolation was tested implicitly via direct PATCH
  (expected 200 + empty rows — RLS blocked).
  After TICKET-06: direct PATCH returns 403 uniformly (privilege revocation), so RLS-based
  isolation on customers is no longer tested through this path.
- Impact: RLS isolation on customers table (Alpha cannot SELECT Beta's customer) is not directly verified.
- Remediation: Add cross-tenant SELECT test:
  assertEmpty(
    await api(alpha, `customers?id=eq.${fixtureId('00000000-0000-4000-8000-000000000948')}&select=id`, 'GET'),
    'Alpha cross-tenant customer SELECT must return empty (RLS)'
  );
- Priority: P2 (security coverage gap)

## G8-P3-TICKET-16: Vercel team membership blocks secondary project deployments
- Status: OPEN — P3 (informational / non-production)
- Date: 2026-12-18
- Finding: Secondary Vercel GitHub status checks `Vercel – mizanafter` and `Vercel – mizanafter-gojh` report `failure` due to team membership restrictions. Production project `mizanafterv1` (`mizanafterv1.vercel.app`) deploys cleanly and is `READY`.
- Impact: No impact on production (`mizanafterv1`). Causes noisy red status checks on PRs/commits.
- Remediation: Resolve team membership if those secondary projects are active, or unlink/remove them from Vercel if legacy.

## G8-P3-TICKET-17: Arabic PDF text extraction (pdftotext) lam-alef reversal
- Status: DEFERRED (upstream tool limitation)
- Priority: P3 (informational)
- Date: 2026-12-18
- Finding: `pdftotext` (poppler) extracts some Arabic lam-alef ligatures in reversed order.
  Examples from TICKET-13 tests:
  - "إصلاح" → "إصالح"
  - "استهلاك" → "استهالك"
  - "الإصدار" → "اإلصدار"
- Impact: Reversed letter order affects searches and copied text. DOM visibility checks do not establish how the PDF looks in a viewer.
- Workaround: `containsArabicVariant` in `tests/onboarding/g8-remediation.spec.ts` accepts only the canonical and observed forms of the three phrases above. Other text comparisons retain their exact spelling.

## G8-P2-TICKET-18: GitHub Actions billing blocks CC03-WP06
- Status: OPEN — P2
- Owner report: GitHub returned `403 Forbidden` when adding a payment method with Yemen as the billing country.
- Evidence at `624f0285f574ea5a1c996c588250a3f55085a7d9`: [database-contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/50303971474), [MIZAN CI](https://github.com/m86781653-crypto/mizanafter/actions/runs/50303971120) and [a3-rls-independent-contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/50303970904) concluded with `failure`. All six jobs recorded zero steps.
- GitHub annotation on all six jobs: “The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings”
- Impact: WP06 remains blocked. The workflows produced no test results.
- Next action: Restore hosted CI or validate equivalent checks on an approved alternative CI service or self-hosted runner. Any institutional waiver must explicitly document its scope and approval.

## G8-P0-TICKET-19: Complete 6 P0 PARTIAL Reference Requirements
- Status: OPEN — P0
- Date: 2026-12-19
- Owner: Mofeed Alsalami
- Original finding (2026-12-19): 6 P0 reference requirements classified PARTIAL:
  P0-07, P0-11, P0-12, P0-17, P0-18, P0-21
- Remediation: See audit report for specific gaps.
- Update (2026-12-20): 3/6 P0s VERIFIED — P0-07 (Owner-approved contractual status, PR #164), P0-17 (owner-approved fixture mechanism), P0-18 (PR #161).
- P0-07 VERIFIED (Contractual, PR #165). TICKET-31 RESOLVED (Option C). Remaining P0s: P0-11 (Android), P0-12 F2 (Docker), P0-21 (AI coverage).
- Tracking: P0-11 DEFERRED_NEEDS_ENV, P0-12 F1 fixed with F2 pending TICKET-23, P0-21 pending TICKET-29.
- Priority: P0

## G8-P1-TICKET-20: Complete 10 P1 PARTIAL Reference Requirements
- Status: OPEN — P1
- Date: 2026-12-19
- Owner: Mofeed Alsalami
- Original finding: 10 P1 reference requirements were PARTIAL.
- P1-06 (§13.12) and P1-02 (§13.11) → VERIFIED — Contractual (PR #167).
- P1-15 (§13.19) → VERIFIED — Contractual (v0.2.md). [Decision Log v0.2](../mizanbaseline/MIZAN_Decision_Log_v0.2.md) closes RG-04 for the repository.
- [PR #170](https://github.com/m86781653-crypto/mizanafter/pull/170) at `e3cf2f436e7cf5681a563d8786661e0935936c05` adds local evidence for P1-14 (§13.18). Its contractual status remains **PARTIAL**. Local CSV and JSON export checks passed. Production RLS and actual provider transfer remain NOT VERIFIED.
- Related original contract clauses [§8.4 and §7.9](CONTRACT_CONFORMANCE_FINAL_2026-12-14.md#pr-170-evidence) both remain **PARTIAL**. Full indicator boundary coverage and live Gemini replies remain NOT VERIFIED. These two clauses are outside the ten TICKET-20 requirements.
- [PR #170 test record](CONFORMANCE_RECALCULATION_2026-12-19.md#pr-170-local-results) documents eight pre-existing Bun failures on `main` — seven at `src/lib/mirrorSync.ts:319:28` and one at `src/lib/meter-reading-lifecycle.test.ts:463:20`. The same eight names failed on the archived base and the branch.
- Remaining PARTIAL (7): P1-01, P1-08, P1-09, P1-10, P1-12, P1-13, P1-14.
- Remediation: Complete gaps per audit report.
- Priority: P1

## G8-P0-TICKET-21: Verify 3 IMPLEMENTED Reference Requirements (Quick Wins)
- Status: CLOSED — VERIFIED
- Date: 2026-12-19
- Owner: Mofeed Alsalami
- Finding: 3 reference requirements classified IMPLEMENTED (static evidence):
  P0-08, P0-09, P0-10
- Action: Run corresponding tests to verify. If pass → confirm CLOSED.
- Tests: 077, 090, 093, period-closure.spec.ts
- Evidence: PR #159 merged (`7a3ebb610047dac8d27af05520021a4c255b2290`), SQL 077: 37/37 PASS (I1–I5), SQL 090: 32/32 PASS, SQL 093: 35/35 PASS, Playwright period-closure: 1/1 PASS.
- Evidence boundary: Execution results supplied and approved by the owner; PR #159 merge and its reported SQL 077 result verified from GitHub metadata. Independent test re-execution in this documentation round: NOT VERIFIED.
- Owner: Codex Cloud (parallel task)
- Priority: P0

## G8-P0-TICKET-22: PostGIS spatial_ref_sys — Harden Before Client Delivery
- Status: DEFERRED — Pre-Delivery Milestone
- Priority: P0 (Pre-Delivery Blocker)
- Date: 2026-12-19
- Owner: Mofeed Alsalami
- Finding: AUD-DB-001 — public.spatial_ref_sys RLS=false, anon+authenticated write privileges
- Deferral Rationale: PostGIS will be fully activated before client delivery
- Pre-Delivery: Activate → Verify → REVOKE writes → Keep SELECT
- Blocking: NO for dev, YES for final delivery
- Monitoring: log write attempts until fixed

## G8-P2-TICKET-23: Docker permission blocks F2 verification
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: F2 test (supabase/tests/p0-12-client-capture-id-reproduce.test.sql) planned 7 assertions, 0 executed.
  * Docker socket permission aborted (21s timeout)
  * Error: "permission denied while trying to connect to the docker API"
- Impact: P0-12 F2 (client_capture_id reuse) — NOT_VERIFIED
- Closure Path:
  * When Docker socket access available → run pgTAP test
  * If F2 confirms bug → radical fix required
  * If F2 safe → P0-12 closure possible
- Blocking: P0-12 final closure (F1 fixed, F2 pending)
- Reference: TICKET-19 Discovery + F2 test file
- Evidence boundary: Execution counts, timeout and error are owner-supplied; no Docker test execution in this docs-only round.

## G8-P2-TICKET-24: Central audit log storage (A.8.15 System-layer)
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: PR #161 audit records are stored in local IndexedDB; Dashboard diagnostics use the browser console. Central persistent storage for these events is NOT_VERIFIED.
- Impact: Central queryability and aggregate analysis are NOT_VERIFIED.
- Remediation: Implement central logging (Sentry / Logflare / Supabase Logs) for audit events
- Reference: ISO 27001 A.8.15 System layer

## G8-P2-TICKET-25: Tamper protection for audit logs (A.8.15 Security-layer)
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: Protection of local evidenceChecks from client tampering is NOT_VERIFIED.
- Impact: Potential client modification of local evidenceChecks; no actual tampering established.
- Remediation: Server-side immutable audit log + hash chain
- Reference: ISO 27001 A.8.15 Security layer

## G8-P2-TICKET-26: Log retention & analysis (A.8.15 Operations-layer)
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: Retention policy and analysis pipeline for PR #161 audit events are NOT_VERIFIED.
- Impact: Pattern detection and event correlation capabilities are NOT_VERIFIED.
- Remediation: Implement retention (90 days min, owner-defined target) + analysis dashboard + alerting on suspicious patterns
- Reference: ISO 27001 A.8.15 Operations layer

## G8-P2-TICKET-27: Sanitize lastError in mirrorSync (OBS-161-AUD-01)
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: mirrorSync.ts:270, 368, 385–387 stores error messages in lastError without verified sanitization.
- Impact: Potential leak of sensitive info in error messages; no actual leak established.
- Remediation: Sanitize error messages before storage; whitelist known safe messages; strip any PII/stack traces
- Reference: OBS-161-AUD-01 — Requires Further Evidence

## G8-P3-TICKET-28: Evaluate central logging provider
- Status: OPEN — P3
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: Need to select provider for TICKET-24
- Options: Sentry, Logflare, Supabase Logs, Axiom
- Remediation: Evaluate cost/features/compliance; select one
- Reference: TICKET-24 dependency

## G8-P2-TICKET-29: Full AI Coverage Audit (P0-21)
- Status: OPEN — P2
- Date: 2026-12-20
- Owner: Mofeed Alsalami
- Finding: P0-21 Discovery (2026-12-20) verified 3 critical AI paths:
  * WaterProduction OCR — PASS
  * Maintenance serial — PASS
  * Copilot numeric verification — PASS
- Full AI inventory: 32 files, 212 non-test lines (grep count)
- Not tested:
  * Dashboard AI indicators
  * CopilotPage full integration
  * Edge Runtime with real Gemini
  * Other AI paths
- Remediation: Complete AI path inventory + behavioral test coverage
- Priority: P2 (coverage gap, not confirmed bug)
- Evidence boundary: Discovery results and grep count are owner-supplied; independent verification of execution and inventory is NOT VERIFIED in this docs-only round. Contract P0-21 remains PARTIAL; TICKET-19 remains OPEN.

## TICKET-30: Apply P0-07 dashboard signals to production
- Status: RESOLVED (migration applied to production 2026-12-20)
- Owner-verified database objects: 3 triggers, 1 SECURITY DEFINER function with `search_path=""` and `auth_exec=false`, 1 SELECT policy for authenticated. The publication remains at 3 tables.
- Production live behavioral test: NOT_VERIFIED
- Reference: [§13.1 P0-07](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md), PR #164 and [rollback plan](ROLLBACK_PLAN_20261221001003.md).

## G8-P2-TICKET-31: P0-07 migration registry version mismatch
- Status: RESOLVED — Option C (Accepted)
- Registry parity: ACCEPTED AS-IS
- Repository filename version: `20261221001003` in `supabase/migrations/20261221001003_cc03_realtime_dashboard_signals.sql`
- Production registry version: `20261220184241` (MCP-generated, owner-supplied)
- All database objects verified: 3 triggers + 1 function + 1 policy (TICKET-30, owner verification on 2026-12-20).
- Functional behavior: VERIFIED (contractual)
- Production live behavioral test: NOT_VERIFIED
- Reference: [PR #165](https://github.com/m86781653-crypto/mizanafter/pull/165), TICKET-30 and contract §13.1.
- The owner accepted the version difference without renaming the file or repairing the registry. This preserves existing references. This decision supersedes the open status recorded in the [rollback plan](ROLLBACK_PLAN_20261221001003.md).

### Future database pushes

Supabase CLI 3.5.0 describes `--include-all` as “Include all migrations not found in the migration history table.” The flag does not establish that the two versions represent the same migration. The repository file contains plain `CREATE POLICY`, `CREATE FUNCTION` and `CREATE TRIGGER` statements. Replaying it can conflict with existing objects.

1. For a separately authorized push, confirm the target and preview the plan with `supabase db push --include-all --dry-run`.
2. Stop if the CLI reports a history mismatch, lists `20261221001003` for a target where TICKET-30 was applied, or includes any other already-applied or unexpected migration. Escalate for review before making changes.
3. Only if the preview lists exclusively approved, unapplied migrations, use `supabase db push --include-all` against the same target. Review the list again before confirming.

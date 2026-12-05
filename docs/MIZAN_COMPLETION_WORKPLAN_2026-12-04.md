# MIZAN AI — Completion Workplan
**Assessment snapshot:** 2026-12-04  
**Target branch:** `docs/delivery-closure-pack`  
**Baseline HEAD inspected:** `92fdf40d874dd6bc5df435c6b0c6939b50a1af8ee`  
**Status:** Initial execution plan derived from repository inventory and source inspection; not an owner-approved product-reference amendment, release authorization, or production-state certification.

## 1. Authority and evidence rules

Use the authority order in `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md` and the navigation order in `docs/mizanbaseline/README.md`. The owner-maintained Decision Log and explicit newer owner decisions take precedence, followed by Master Reference v0.1, dated Current System Baseline v0.1, supplementary Product Reference v1.0 DOCX, and its Markdown derivative. The Product Reference crosswalk and semantic parity remain OPEN. D-012 remains a repository addendum pending synchronization to the owner-maintained Decision Log.

The current-system baseline is historical evidence, not current truth. Repository code, migrations, tests, and CI runs establish only their own scope; they do not prove deployed Production behavior.

Classifications used below:
- **Implemented in repository:** a source path, schema/migration, or test artifact exists.
- **Partially Implemented:** source and selected contracts exist, but the full business outcome or acceptance evidence is incomplete.
- **Unverified:** available evidence does not establish the behavior.
- **Blocked / Deferred:** explicitly awaiting evidence, decision, or a separate authorization.

No feature is classified as production-verified from source presence alone.

## 2. Snapshot inventory

Recursive Git tree inspection at the baseline commit returned 418 entries (not truncated), including:
- 68 files under `src/`
- 165 SQL migrations under `supabase/migrations/`
- 62 files under `supabase/tests/` (SQL contracts plus integration/fixture scripts)
- 8 Edge Function source files under `supabase/functions/`
- 37 documentation files under `docs/`
- Four GitHub workflow files and separate Playwright/browser test assets.

The application includes pages for projects, infrastructure, customers/meters, readings, billing, maintenance, water production, reports, loss analysis, costs, users, and Copilot. Shared libraries include OCR, reading lifecycle, offline MRX queue/sync, water-production reconciliation, and interruption evidence lifecycle.

This is a repository inventory, not a runtime or Production inventory.

## 3. Component status map

| Domain | Repository evidence | Current classification | Remaining proof / work |
|---|---|---|---|
| Authentication and sessions | `AuthContext`, sign-in/reset/change-password pages, Supabase Auth integration | Partially Implemented | Role/session lifecycle, expired/revoked sessions, negative authorization and browser E2E |
| Projects, tenants, roles | `ProjectContext`, project/user pages, role maps, provisioning Edge Functions, SQL contracts | Partially Implemented | Full tenant/project isolation matrix and role-to-permission behavioral proof across UI, RPC, Edge Functions and Storage |
| Wells, pumps, tanks and assets | Infrastructure page, maintenance asset/fault/work-order models and migrations | Partially Implemented | Trace each asset to events, production, interruption, maintenance, cost and history; verify field workflow |
| Water production | `WaterProductionPage`, capture/start/stop/register RPC migrations, production SQL contract, ambiguous-RPC reconciliation helper/tests | Partially Implemented | Full production cycle E2E, evidence/time provenance, idempotency, live state and report reconciliation |
| Meter Reading / MRX / OCR | Reading page, camera/OCR/quality/lifecycle helpers, offline queue/sync, contracts 027/028/048/057 | Partially Implemented | Device/offline field tests, physical meter identity, retry/conflict/revocation behavior, sync observability and accepted-reading downstream use |
| Tariff, billing, payments | Billing page, tariff/invoice/payment migrations, approval/idempotency contracts | Partially Implemented | Deterministic fixture coverage, period boundaries, tariff version snapshots, duplicate/replay/concurrency and full collection reconciliation |
| Water balance / loss | `mizan_water_balance` view, operational report RPC, Loss Analysis page and Copilot water-balance guard | Partially Implemented | Comparable-period semantics, missing-data treatment, consistent source/period/unit definitions, and independent reconciliation |
| Operations and maintenance | Faults, interruptions, work orders, durable interruption evidence lifecycle, cleanup Edge Function | Partially Implemented | Storage integration, field E2E, lifecycle/concurrency contracts and explicit retention/cleanup authorization |
| Reports and analytics | Operational/maintenance RPCs, Reports page, Realtime subscriptions | Partially Implemented | Source-to-report reconciliation, filter/timezone/authorization tests, freshness and performance evidence |
| Copilot | Server-side Edge Function; project-scoped structured database queries; Gemini call; AI audit RPC; read-only prompt boundary | Partially Implemented | Answer evaluation, source attribution in UI, data freshness, prompt-injection tests, cost/latency controls |
| RAG / knowledge retrieval | No distinct embedding/vector-index/retrieval pipeline was identified in the inspected tree and relevant Copilot path | Unverified / not evidenced | Confirm whether RAG is an approved requirement; define authorized corpus, ownership, retention, tenant filters, citations and evaluation before implementation |
| Security and database governance | Extensive migration history, RLS/ACL contracts, private authorization helpers and four-role D-012 model | Partially Implemented | Verify runtime authorization and clean-chain contract coverage; do not infer Production state from migrations |
| UAT, backup/restore, release | UAT checklist, known-issues register, delivery docs | Blocked / Unverified | Execute approved UAT, isolated restore drill, production read-only smoke with authorized access, incident/rollback evidence and acceptance |

### Specific observation — water balance

The inspected `mizan_water_balance` view coalesces absent daily production or consumption to zero, while the Loss Analysis page aggregates rows and infers comparability from positive aggregate totals. This is a **Verified Finding about repository implementation**, not yet a proven incorrect Production result. It requires a focused domain decision and tests for missing-day versus measured-zero semantics before changing the view or UI.

### Specific observation — Copilot versus RAG

The inspected Copilot Edge Function fetches structured project-scoped records and an operational report, constructs a JSON context, then calls Gemini. It is a structured-data Copilot path. A separate document ingestion, chunking, embedding, vector retrieval, and citation path was not found in the inspected tree. Do not label this implementation RAG, and do not introduce a vector store or corpus without approved sources and requirements.

## 4. Prioritized short execution batches

Each batch should be small, isolated, independently testable, and recorded with requirement IDs, exact changed paths, evidence, environment, limitations, rollback, and acceptance. Preserve the existing core CI path; do not weaken assertions or convert missing evidence to zero/success.

| Order | Work package | Requirement focus | Deliverable and acceptance gate |
|---|---|---|---|
| 0 | **Baseline and traceability completion** | Master Reference sections 1–12; Product Reference sections 1–19; P0/P1 | Maintain one evidence-backed matrix linking requirement → code path → contract/E2E → result. Resolve no source conflict by inference. Record exact source/version and unresolved parity. |
| 1 | **Water production and operational-cycle truth** | P0-03–P0-10, P0-18, P0-20, P0-22; workflow specs for production and cycle continuity | Prove opening state → pump event → timestamped/evidenced capture → validation → trusted production → current state/report → close/finalize → carry-forward. Add only missing deterministic tests after mapping current RPCs and fixtures. |
| 2 | **Water balance and loss reconciliation** | P0-05–P0-08, P0-22; P1-02–P1-04 | Define comparable periods, accepted-consumption source, production source, units, timezone and missing-data semantics. Test measured zero separately from missing evidence; reconcile daily/monthly/report/Copilot values. No formula change until source reference and expected outcomes are mapped. |
| 3 | **MRX, OCR, offline and evidence reliability** | P0-04–P0-06, P0-11–P0-12, P0-18, P0-22; P1-07, P1-09–P1-10 | Verify image quality → OCR proposal → physical identity → reading validation → review/approval → MRX; then offline persistence, retry, idempotency, conflict handling, revocation and visible sync outcome. |
| 4 | **Tariff, billing and collection integrity** | P0-13, P0-18, P0-22; P1-03, P1-05 | Deterministic tests for effective tariff/version, billing periods, allowances/tiers, invoice snapshots, payment approval, replay/idempotency, concurrency and outstanding balance. Reconcile invoice/payment/report totals. |
| 5 | **Assets, faults, interruptions and maintenance** | P0-03–P0-04, P0-14, P0-18, P0-22; P1-02, P1-05 | Prove asset identity and history across fault → work order → execution/evidence → restoration → cost/downtime → report. Validate durable upload/finalization and Storage behavior in isolated integration tests. Cleanup/retention activation remains separately gated. |
| 6 | **Authorization and governance proof** | P0-01–P0-02, P0-14–P0-16, P0-19 | Build a four-operational-role and central/platform scope matrix from D-012; verify object/function authorization, tenant/project isolation, Storage and Edge Function boundaries with positive and negative tests. A3/067 remain separate and untouched. |
| 7 | **Copilot quality and RAG decision** | P0-05, P0-21–P0-22; P1-11–P1-12 | First decide whether RAG is required and identify owner-approved sources. If approved, design tenant-scoped ingestion/retrieval, source citations, freshness/deletion, prompt-injection isolation, evaluation, human review, observability and cost controls. Keep Copilot read-only. |
| 8 | **Reports, RTL, accessibility and performance** | P1-03–P1-10, P1-14–P1-15 | Reconcile report values to authoritative records; verify timezones, filters, exports, RTL/mobile, keyboard/focus/labels and applicable WCAG 2.2 criteria; measure performance on constrained networks/devices. |
| 9 | **Operational readiness and acceptance** | P0-15–P0-17, P1-10, P1-13–P1-15; gates 0–7 | Isolated backup/restore drill, monitoring and incident response, rollback evidence, UAT execution and customer acceptance. Production release/deployment remains a separate owner authorization. |

## 5. CI and protected boundaries

- Owner-provided baseline: core Database Contract Run `47352999174` = SUCCESS with deferred A3 isolated in its independent path. This establishes that run's result only; it is not Production or full-product acceptance.
- The repository workflow explicitly moves the deferred A3 migration out of the core local migration chain before core tests and restores it afterward. Keep this separation intact.
- A3 migration, test 067, §6 (OPEN), Gate G (Blocked / Out of Scope), PR #128, `main`, and the Production system are excluded from all batches in this plan.
- No use of `service_role` to prove authorization. No Production writes. No DDL/DML, grants, RLS changes, migration edits, workflow weakening, skipped assertions, merge, or deployment without the separately required approval.
- The A3 startup/postflight failure is tracked separately; do not conflate it with the successful core CI path.

## 6. Execution cadence and acceptance discipline

- Work one package at a time, normally one narrowly scoped PR/commit per independently verifiable outcome.
- Start each package with the smallest read-only source map and explicit preconditions; reuse existing tests and fixtures before adding new test harnesses.
- For database-affecting work, use disposable local Supabase only after inspecting every migration/test side effect. Never point local scripts at remote/Production.
- Run focused unit/contract tests, then relevant integration/negative/E2E/regression checks. Record exactly what ran and what did not.
- Do not claim acceptance from build/lint/typecheck or a passing subset. Preserve all existing assertions and report skipped/blocked tests explicitly.
- Any source conflict, uncertain formula, retention policy, RAG corpus, or role decision pauses only the affected package and is escalated for an explicit owner decision.

## 7. Immediate next action

Proceed to **WP-08 — Reports, RTL, accessibility and performance** using the existing source-to-report contracts and current UI paths. Preserve the unresolved RAG decision as a separate owner-decision item; do not introduce an embedding store or corpus without approved sources.


## 8. Verified execution update — 2026-12-05

**Latest verified execution HEAD:** `c604ae8f34a6863bb6f038571163134a60f5995d` on `docs/delivery-closure-pack`.

### WP-06 — four-role tenant authorization

**Status: CLOSED (repository and isolated local CI scope only).**

- The first run on the prior head exposed assertion 17 expecting `project_manager` to record payments. The approved tenant governance matrix assigns payment recording to `collection_officer` and payment review/approval to `project_manager`; the original test expectation did not match that separation of duties.
- Added `supabase/migrations/20261205120000_wp06_payment_role_permission_alignment.sql` to remove `collection.record` from `project_manager` and grant `collection.approve`, with explicit catalog preflight checks.
- Updated `supabase/tests/072_wp06_four_role_tenant_authorization_behavior.test.sql` to verify project-manager review versus collector recording, including the negative authorization assertion. Plan: 62 assertions.
- Evidence on HEAD `c604ae8f34a6863bb6f038571163134a60f5995d`: Database Contract run `47438851199` (#1443) SUCCESS; test 072 = 62/62 PASS. MIZAN CI run `47438851220` (#1402) SUCCESS.
- The earlier test-only correction was also verified on `49755b12319cf24458f172432c8c735e037c92eb`: Database Contract `47437537139` (#1441) and MIZAN CI `47437537202` (#1400) both SUCCESS.
- Scope limitation: these results prove isolated local migration/test behavior and CI only. They do not prove that any migration or permission change is applied in Production.

### WP-07 — Copilot / RAG

**Status: Copilot Partially Implemented; WP-07 security hardening Implemented and verified by isolated Database Contract + MIZAN CI on HEAD `2799a8cb3064d8e01e62d05be189b1ef434c2cb6`; Production runtime behavior remains Unverified. RAG Not Implemented in the inspected branch (external/untracked state and requirement approval remain unverified).**

- Repository evidence confirms an existing read-only structured-data Copilot path in `src/pages/CopilotPage.tsx` and `supabase/functions/mizan-copilot/index.ts`: project-scoped Supabase queries, governed operational report RPC, Gemini generation, and the `mizan_log_ai_interaction` audit RPC. Existing controls include project/tenant checks, fail-closed authoritative-query handling, bounded incident samples with exact counts, prompt-injection boundary instructions, and water-balance comparability handling.
- Verified UI provenance gap: the Edge Function previously returned only a small subset of counts in `data_context`, and the page discarded that metadata. The answer UI therefore did not show the reporting period, source datasets, data collection timestamp, or whether the water-balance period was comparable.
- Implemented on this branch: the Edge Function now returns period start/end, `Asia/Aden` timezone, collection timestamp, an allowlisted list of source identifiers, and water-balance comparability. The UI validates the metadata before rendering Arabic source labels, period, timestamp, and a non-comparability warning. Added `src/lib/copilot-source-attribution.ts` and five unit tests; included the new test in MIZAN CI and extended the Copilot source contract.
- Verification on HEAD `c604ae8f34a6863bb6f038571163134a60f5995d`: MIZAN CI #1402 SUCCESS; Bun reported 64 tests across 9 files, including five source-attribution tests; typecheck, lint, build, browser MRX tests, and Copilot source/provenance static contract completed successfully. Database Contract #1443 also SUCCESS, including test 072.
- RAG evidence: no distinct document ingestion/chunking, embedding generation, vector index, retrieval, or citation pipeline was identified in the inspected repository tree and Copilot implementation. Searches for `pgvector`, embeddings, and knowledge-base artifacts returned no matching repository results. This is classified **Not Implemented in the inspected repository scope**; it is not a claim about external or untracked systems.
- No RAG pipeline or vector store was introduced. Before such work, the owner must confirm whether RAG is required and approve the corpus, source ownership, tenant isolation, retention/deletion rules, citation requirements, and evaluation criteria.

- **WP-07 security inspection (baseline HEAD `3284d4d7a97c1271a90dd8e7e3d1d00cbd57b8ae`):** the Edge Function is configured with `withSupabase({ auth: 'user' })` and uses the request-scoped `ctx.supabase` for actor/project lookups, all Copilot source queries, the operational report RPC, and the audit RPC. The operational report is `SECURITY INVOKER`; the AI audit RPC is a narrowly scoped `SECURITY DEFINER` routine checking `auth.uid()` and `private.mizan_can_access_project`. The initial catalog contract found `public.tenants` had RLS enabled but no authenticated SELECT policy, despite the Edge Function reading tenant relationship metadata. This caused tenant-scope verification to fail closed. Added `supabase/migrations/20261205183000_wp07_tenant_metadata_select_rls.sql`: local users can read only their own tenant row; `central_governance` can read its own main-tenant row and its child tenants, not tenants under another parent. Test 073 verifies the 12 Copilot source tables have RLS and authenticated SELECT policies and exercises these tenant boundaries. No service-role client or key reference was found in the Copilot Edge Function. These are repository/local-CI findings, not Production runtime proof.
- **Verified Finding — cross-project chat context retention:** `CopilotPage` retained prior messages when `currentProject.id` changed, and a pending response could append after a project switch. This could display Project A conversation content in Project B's chat UI even though the Edge Function request is project-scoped. **Fix committed in this package:** reset conversation/input/loading state on project changes, increment a project-scope generation, and discard stale responses and stale finally-state updates after a scope change.
- **New contract:** `supabase/tests/073_wp07_copilot_rls_project_isolation.test.sql` adds 25 pgTAP assertions for RLS across the 12 Copilot source tables, authenticated SELECT policies, absence of anon/PUBLIC policies, invoker/report project scoping, the gated audit RPC, absence of service-role dependency in RPC definitions, no direct authenticated `ai_logs` INSERT, behavioral Project A/Project B isolation, and local/central tenant metadata boundaries. All fixtures are enclosed in a rollback-only transaction. `.github/workflows/database-contract.yml` explicitly runs test 073; the MIZAN CI Copilot static contract checks user-scoped Supabase usage, absence of service-role client/key references, and project-switch stale-response invalidation. Verified: Database Contract run `47549275198` SUCCESS and MIZAN CI run `47549275186` SUCCESS on HEAD `2799a8cb3064d8e01e62d05be189b1ef434c2cb6`. Only the two conditional diagnostic steps were skipped in Database Contract; no test failures remained.
- **RAG disposition:** no document ingestion, chunking, embeddings, vector index/retrieval, or retrieval citations exist in the inspected branch path. RAG is recorded as **Not Implemented in the inspected repository scope**; this does not assert that no external/untracked system exists. Do not add a vector store or corpus until the owner approves the requirement and source/retention/isolation/evaluation policy.

### Protected boundaries reaffirmed

No Production connection or access attempt was made. `main`, PR #128, deferred A3, and contract 067 remain untouched. §6 remains OPEN; Gate G remains Blocked / Out of Scope. No merge or deployment was performed.

## WP-08 — Reports, RTL, accessibility and performance (2026-12-05)

**Overall requirement status: Partially Implemented.** The bounded source and CI work below is verified. Full accessibility conformance and measured performance acceptance remain Requires Further Evidence; this package is not a platform-wide WCAG or production-performance certification.

### Findings, changes, and evidence

- **Reports and export — Implemented within the inspected scope.**
  - `src/pages/ReportsPage.tsx`: replaced broad row projections with explicit report column projections; removed an unused payments data query; changed count-only datasets to exact head-count queries; retained only the selected asset columns required by CSV export; constrained work-order retrieval to the selected reporting period.
  - Corrected the print-window lifecycle by opening a window handle and clearing `opener` before writing, rather than combining `noopener` with a required return handle.
  - CSV serialization now quotes fields, doubles embedded quotes, emits UTF-8 BOM and CRLF records, and neutralizes spreadsheet formulas in untrusted text cells while preserving numeric values.
  - Added `src/lib/report-utils.ts` and `src/lib/report-utils.test.ts` for Aden business-date calculation, exclusive date boundaries, Yemen-midnight-to-UTC conversion, and CSV safety. The unit suite covers date rollover/leap day, invalid dates, timezone conversion, quoting, and formula injection.

- **RTL and language — Verified Control.**
  - `index.html` already declares Arabic document language and `dir="rtl"`. No directionality change was justified; existing application direction was preserved.
  - No separate RTL rewrite was made. The CI source contract now asserts the document language/direction and the report business-date helper location.

- **Accessibility — Partially Implemented.**
  - Water-balance visual indicators now expose `progressbar` semantics with accessible labels and bounded values.
  - CSV export controls have report-specific accessible names.
  - The CI contract checks these semantics. A full WCAG 2.2 AA audit, axe scan, keyboard/screen-reader UAT, and accessibility review across every application route were not performed and remain unverified.

- **Performance — Partially Implemented.**
  - Report count queries use `head: true` with exact counts where row materialization is unnecessary.
  - Removed the unused payment-row retrieval and narrowed the projections for invoices, faults, work orders, interruptions, and assets.
  - Work orders are restricted to the selected reporting period.
  - No production telemetry, representative large-tenant benchmark, query-plan capture, or pagination/maximum-export-size test was performed. Export datasets that still require row materialization need further scale verification.

### Test and CI evidence

- MIZAN CI run **47447032968**, run #1414, **SUCCESS** on commit `d710ce0ca9a0ed7bcb59527fa43b30c324d6558d`.
  - 70 Bun tests passed across 10 files; 253 assertions.
  - TypeScript, ESLint, and Vite build passed.
  - Playwright MRX/offline/Copilot checks passed.
  - Reports/RTL/accessibility/query-efficiency and UI source-of-truth static contracts passed.
- Database Contract run **47447032956**, run #1455, **SUCCESS on attempt 2** on the same commit.
  - Local Supabase startup, runtime integration, and SQL contract suite passed.
  - WP-06 test 072 passed with 62 assertions.
  - Attempt 1 encountered Docker container cleanup exit 125 after the affected SQL contract itself reported PASS; the failed job was rerun and the complete job passed on attempt 2.
- The new tests are UI/report utility tests, not database SQL contracts; no new test was required in `.github/workflows/database-contract.yml`. The report utility test was registered in `.github/workflows/mizan-ci.yml`.
- CI evidence is isolated GitHub Actions/local Supabase evidence. It is not Production behavioral evidence.

### Protected boundaries

No Production connection, query, DDL, or data change was attempted. No `service_role` was used to prove authorization. `main`, PR #128, deferred A3, and contract 067 remain untouched. §6 remains **OPEN**; Gate G remains **Blocked / Out of Scope**. WP-06 remains closed within its previously established repository/local-test scope. WP-07 is not reopened; RAG remains separately Unverified as recorded above. No merge or deployment was performed.


### WP-08 completion pass — 2026-12-05 (based on HEAD 45c6dad5)

**Status: Partially Implemented; repository-level corrections and regression contracts added.** This pass does not certify WCAG 2.2 AA, production-scale performance, or live deployed behavior.

- **Reports — Verified Finding / fixed:** report-period validation previously checked string length/order only, allowing impossible calendar dates to reach date conversion. Added strict ISO calendar-date/range validation, accessible error messaging, and guards preventing report RPC/data requests for invalid periods.
- **Reports — Verified Finding / fixed:** asynchronous report fetches could complete after a newer request/project selection and overwrite newer state. Added request-generation invalidation so stale responses/errors/finalizers cannot update current report state.
- **Reports — Verified Finding / fixed:** invoice, fault, work-order, asset, and interruption detail queries relied on the API row cap without proving all matching rows were returned. Added exact-count comparisons and fail-closed behavior when count metadata is unavailable or returned rows differ from the exact count. This prevents silently exporting truncated reports; pagination is not implemented, so large periods may require narrowing.
- **RTL — Verified Control:** retained document-level Arabic language and RTL declarations and Arabic report labels. No broad directionality rewrite was warranted.
- **Accessibility — improved, partial:** report period inputs expose aria-invalid and an associated role=alert message when invalid. Existing export accessible names, visible focus styles, and water-balance progress semantics remain covered by CI source contracts. No axe scan, full route audit, keyboard-only UAT, or screen-reader review was executed.
- **Performance — source-level guardrails:** count-only queries remain head/count queries; unused payment-row retrieval remains removed; selected columns and work-order period bounds remain explicit. Exact counts detect possible truncation for detail exports. No query-plan capture, pagination, large-tenant benchmark, constrained-network/device benchmark, or Production telemetry was collected.
- **Regression tests:** extended report utility tests for impossible dates, ordered date ranges, and fail-closed row-count completeness. The MIZAN CI static contract checks these guards and accessible invalid-period feedback. Existing assertions and Database Contract tests were not weakened or removed.
- **Environment and evidence limits:** validation is via final GitHub Actions runs on this branch/HEAD. Local runtime execution was not performed in this agent environment. Production behavior, tenant-scale performance, and external accessibility-tool results remain Requires Further Evidence.

## WP-09 — Operational readiness and acceptance evidence (proposed; owner approval required)

The next package should consolidate G7/G8 evidence without assuming Production readiness:

1. Read-only inventory of monitoring/alerting, operational runbooks, backup schedules, restore evidence, release controls, and rollback procedures.
2. Evidence-based gap matrix for backup/restore, incident response, access recovery, integration health, and release observability.
3. Define isolated restore/rollback rehearsal scope and acceptance criteria before any execution.
4. Prepare customer UAT scenarios, traceability to requirements, defect disposition, sign-off evidence, and knowledge-transfer checklist.
5. Keep deployment and Production changes separately gated by explicit authorization. Do not declare G7 or G8 passed until the required evidence and approvals exist.

**WP-09 status: Not Started / proposed.** Confirm scope and acceptance authority before any operational or Production action.

## WP-09 — Operational readiness and delivery acceptance (Read-Only / Documentation) — 2026-12-05

**Scope executed:** repository/documentation inspection and workplan update only. No Production connection, database query, migration, configuration change, restore/rollback execution, merge, or deployment was performed. This section records repository evidence and defines proposed future acceptance work; it does not certify operational readiness or close G7/G8.

### 9.1 Inspection basis and evidence boundary

- Branch and starting HEAD: `docs/delivery-closure-pack` at `1e7912f4f5de9e97c735b5d19d23559a9dbe062e`.
- Recursive Git tree: 432 entries; response was not truncated. The inspected tree includes four workflow files, UAT checklist, known-issues register, production read-only smoke report, durable interruption-evidence plan, production delivery contract, and application/Edge Function source.
- Search of repository paths for monitoring, alerting, observability, runbooks, incidents, backup, restore, rollback, release, health, and deployment found no dedicated monitoring/alerting configuration, operational runbook, backup schedule/retention specification, restore automation, or rollback runbook. This is **Requires Further Evidence / repository-scope observation**, not proof that no external provider configuration or operator-held procedure exists.
- Workflow files are CI automation. Their existence and green results prove only the specific workflow execution on the exact commit/environment; they are not production uptime monitoring, alerting, deployment approval, backup evidence, or application health telemetry.
- `docs/UAT_CHECKLIST.md` explicitly remains a draft with all acceptance items Not Run and customer decision Pending.
- `docs/evidence/PROD_READONLY_SMOKE_REPORT.md` records that the production URL/browser session was not established; application open, sign-in, Pumps, Wells, and Camera remain Unverified.
- `docs/MAINT-E02-DURABLE-EVIDENCE-PLAN.md` records that staged evidence cleanup has no schedule/trigger, `expires_at` remains NULL, Storage versioning is Unverified, and database/Storage/concurrency/field tests remain outstanding. No cleanup activation is implied by WP-09.
- `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md` defines release verification expectations, including migration reconciliation, operational roles, production measurement flow, reporting boundaries, password recovery, security/performance review, authenticated E2E, and independent release blockers.
- Authority follows `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md`; code and tests are implementation evidence, not a substitute for owner-approved product requirements or deployed-state evidence.

### 9.2 Read-only operational inventory

| Area | Repository evidence inspected | Finding / classification | Evidence still required |
|---|---|---|---|
| Monitoring and alerting | Recursive repository tree; four `.github/workflows/*.yml`; Edge Function sources | **Requires Further Evidence.** CI workflows exist; no dedicated application/infra monitoring, alert rules, on-call routing, or alert runbook was found in the inspected tree. | Owner/provider inventory, monitored service/SLI definitions, alert thresholds, routing/ownership, alert delivery test, retention and escalation records. |
| Operational runbooks / incident response | `docs/KNOWN_ISSUES.md`, `docs/MAINT-E02-DURABLE-EVIDENCE-PLAN.md`, delivery contract | **Partially Documented / Requires Further Evidence.** Known issues and feature-specific plans exist; no complete incident classification, response, escalation, communications, recovery, and post-incident runbook was identified. | Approved operator runbooks, responsibility/coverage matrix, incident log template, severity and escalation policy, tabletop evidence. |
| Backup and retention | Repository tree, UAT section 6, known issues | **Unverified.** UAT specifies what a restore drill must prove; no repository evidence establishes backup schedule, successful backup jobs, retention, immutable/offsite copies, or restore capability. | Provider backup configuration/export, backup job history, artifact IDs/checksums, retention policy, access controls, restore logs and measured RPO/RTO. |
| Restore and rollback | UAT section 6; delivery contract release checks; migration/workflow structure | **Unverified / Not Executed.** No restore/rollback execution evidence was found in this inspection. A documented test checklist is not a successful restore. | Approved isolated restore rehearsal and non-production rollback rehearsal with before/after reconciliation and measured recovery objectives. |
| Access and recovery | Auth pages/context in repository; UAT role/session checks; `docs/KNOWN_ISSUES.md` §13 | **CRITICAL-KI-01 RESOLVED via Owner Option A** for the migration-history version mismatch. This does not establish MCP reconnection, end-to-end account recovery, operator break-glass, or credential rotation. Those operational capabilities remain Requires Further Evidence. | Separate owner-authorized MCP reauthorization if still required; approved access inventory, least-privilege review, tested account recovery and credential rotation. |
| Integration health | Supabase Auth/DB/Storage usage, Edge Functions, Gemini-backed Copilot, GitHub Actions | **Partially Implemented / Requires Further Evidence.** Integration code and CI checks exist; no live health dashboard, alert delivery, provider dependency SLO, synthetic transaction, or operational integration incident history was identified. | Non-production authenticated synthetic checks, provider status/health evidence, error/latency telemetry, retry/dead-letter review, dependency ownership and outage procedure. |
| Release and deployment monitoring | `.github/workflows/database-contract.yml`, `.github/workflows/mizan-ci.yml`, production delivery contract, reference authority index historical deployment note | **Partially Implemented / Requires Further Evidence.** Branch push/PR CI automation exists. No current verified production release/deployment identity, post-deploy smoke record, rollback trigger, or deployment alert evidence is present in this package. Historical Vercel status observations in the authority index are dated and access-limited; they are not current deployment proof. | Exact release SHA/environment mapping, approval record, deployment result, post-deploy synthetic smoke, error/latency comparison, rollback decision log and monitoring window. |
| Evidence lifecycle / cleanup | `supabase/functions/mizan-interruption-evidence-cleanup/index.ts`, MAINT-E02 plan | **Implemented in repository / operational activation Blocked.** A user-authenticated cleanup flow and fail-closed checks are present in source; no schedule/trigger invokes it and retention is unset. | Isolated DB/Storage integration and concurrency tests, approved retention, owner approval for activation, alerting/audit and controlled field UAT. |

### 9.3 Separate Supabase MCP access recovery (historically associated with CRITICAL-KI-01)

**Classification: RESOLVED via Owner Option A (see `docs/KNOWN_ISSUES.md` §13) for the migration-history version mismatch.** This closes only the recorded version mismatch by owner-accepted exception; it does not imply successful Supabase MCP reconnection or fresh Production access. Any separate MCP credential/connection recovery remains a distinct operational item requiring its own evidence and authorization.

- The known-issues register records PostgreSQL `28P01` authentication failures for both `postgres` and `supabase_read_only_user` through the available Supabase MCP database paths. Project metadata `ACTIVE_HEALTHY` did not establish database credential-path health.
- No successful Production SQL connection, policy/constraint snapshot, migration-state reconciliation, or authenticated behavioral test is evidenced. The current Production state of `public.field_tasks` policies and the related finite/nonnegative constraint remains **Unverified**; the risk described in the known-issues register must not be represented as a confirmed exposed Production state or exploited incident.
- Corrective migration and isolated CI evidence recorded in the known-issues register are repository/local CI evidence only. They do not establish Production application.
- This WP-09 round made **no Production connection or access attempt**, in accordance with the owner's explicit prohibition.
- Proposed recovery sequence, only after a separate explicit owner authorization: (1) owner reauthorizes/refreshes the existing Supabase MCP connection without placing credentials in repository content; (2) validate the read-only connection using approved catalog-only queries; (3) capture and review policy/constraint/migration-history evidence with timestamps and environment; (4) compare observed state to the approved migration and reference; (5) report discrepancies and request a separate narrowly scoped remediation approval if required. A read-only reauthorization does not authorize DDL/DML, migration application, policy changes, or Production behavioral writes.
- Never use `service_role` to establish ordinary-user authorization. Any later authenticated authorization proof must use actual least-privilege identities and separately approved test conditions.

### 9.4 Proposed isolated restore and rollback rehearsal — not authorized or executed

**Purpose:** demonstrate recoverability before any future release decision without touching Production.

**Preconditions:**
1. Owner approves a dedicated isolated non-production target, exact backup artifact, test window, operators, and data-handling controls.
2. Record source environment identity, backup timestamp, artifact identifier/checksum, encryption/access controls, retention class, schema/migration reference, and approved RPO/RTO targets. Do not invent numeric RPO/RTO targets; obtain them from the owner/business continuity requirement.
3. Confirm the target is isolated from Production integrations, outbound notifications, scheduled jobs, Storage deletion, and external side effects.
4. Review migration and restore procedures; prepare an evidence/rollback plan and abort criteria. No destructive test against a shared or Production environment.

**Restore acceptance criteria:**
- Backup artifact integrity is verified before restore.
- Restore completes into the isolated target without modifying the source or Production.
- Restored schema, extensions, migration history, roles/grants, RLS policies, functions/triggers, and required configuration are reconciled against the expected snapshot.
- Representative tenant/project relationships and operational records reconcile using deterministic counts/checksums and approved domain invariants; sensitive data remains protected.
- Required Storage references and a controlled sample of objects are verified using approved read-only or isolated test access; no production object is altered.
- Authenticated least-privilege smoke tests cover sign-in/session, project isolation, critical read workflows, reports, and integration connectivity. Do not use `service_role` as a substitute for user authorization.
- Measure actual restore duration and recoverable data point; compare them with owner-approved RTO/RPO. Record every discrepancy and the test environment.
- Restore is accepted only when all mandatory checks pass or each exception is explicitly approved by the owner.

**Rollback rehearsal acceptance criteria:**
- Rehearse only in the isolated environment using the release-specific documented rollback/forward-recovery procedure.
- Demonstrate application/schema compatibility at the defined rollback point, including migration dependencies and persisted data written by the candidate release.
- Verify critical read workflows, authorization boundaries, integration isolation, report reconciliation, and audit continuity after rollback.
- Confirm no unintended data loss, duplicate processing, orphaned Storage references, or incompatible client/API/RPC behavior; record reconciliation evidence.
- Measure rollback duration and compare against owner-approved recovery objectives.
- Abort on uncertain migration reversibility, unbounded data transformation, missing backup, failed integrity check, or unexpected external side effect. Escalate rather than improvising a Production rollback.
- A successful rehearsal is evidence only for the rehearsed version, dataset, environment, and procedure; it does not authorize Production deployment or rollback.

**Required deliverables:** approved rehearsal plan, backup manifest/checksum, sanitized execution logs, migration/schema comparison, reconciliation report, RPO/RTO measurements, exception register, operator review, and owner acceptance. No rehearsal was run in this WP-09 round.

### 9.5 UAT scenarios and traceability

The existing `docs/UAT_CHECKLIST.md` remains the baseline checklist and is not replaced. The following scenario set maps its sections to requirement families already referenced by the completion workplan and production delivery contract:

| Scenario ID | Workflow and expected evidence | Requirement mapping | Automated evidence first; human decision boundary |
|---|---|---|---|
| UAT-01 | Authentication, session expiry/revocation, role navigation, denied cross-project reads/writes and exports | P0-01–P0-02, P0-14–P0-16, P0-19 | Automated role matrix, negative API/DB tests, browser assertions and sanitized audit IDs; owner/customer reviews exceptions and role intent. |
| UAT-02 | Daily operations: project scope, pumps, wells, assets, customers/meters, loading/error/empty states | P0-03–P0-04, P0-18, P0-22 | Seeded fixture IDs, Playwright navigation and project-scope assertions; human confirms operational terminology and workflow fit. |
| UAT-03 | Production capture, physical meter identity, evidence provenance, cycle start/stop, duplicate retry, report reconciliation | P0-03–P0-10, P0-18, P0-20, P0-22 | Contract/E2E fixtures, deterministic calculation oracle and audit correlation IDs; human validates domain interpretation and exceptions. |
| UAT-04 | MRX/OCR, offline queue, reconnect, retry/idempotency, conflict, revoked access and visible sync result | P0-04–P0-06, P0-11–P0-12, P0-18; P1-07, P1-09–P1-10 | Automated browser/offline tests and sanitized sync telemetry; field representative confirms device/camera/network usability. |
| UAT-05 | Tariff, invoice, payment recording/approval, duplicate submission and outstanding balance | P0-13, P0-18, P0-22; P1-03, P1-05 | Deterministic billing fixtures, role-negative tests and independent expected-value reconciliation; authorized finance/customer representative approves business outcomes. |
| UAT-06 | Fault/interruption, work order, evidence upload/finalization, restoration and maintenance report | P0-03–P0-04, P0-14, P0-18, P0-22; P1-02, P1-05 | Lifecycle/Storage integration tests, audit trail and fixture reconciliation; human validates evidence sufficiency and operational closure. |
| UAT-07 | Report filters, date/time boundaries, Arabic/RTL, CSV integrity, authorization and accessible interaction | P1-03–P1-10, P1-14–P1-15 | Snapshot/contract tests, timezone and CSV fixtures, keyboard/axe automation where adopted; human reviews screen-reader and visual usability on agreed devices. |
| UAT-08 | Restore/recovery evidence and continuity of critical workflows | P0-15–P0-17, P1-10, P1-13–P1-15 | Automated reconciliation and smoke suite against isolated restored target; owner/operator accepts measured recovery objectives. Not run or authorized in this round. |
| UAT-09 | Release identity, post-release health, integration availability, incident/rollback readiness | P0-15–P0-17, P1-10, P1-13–P1-15; G7 | Automated CI/release manifest and post-deploy synthetic checks after separate authorization; release owner makes go/no-go decision. No deployment is authorized here. |

**Automation and minimum manual burden:**
- Prefer deterministic seeded fixtures, stable scenario IDs, repeatable Playwright/API/database contract checks, and machine-generated sanitized evidence manifests over asking end users to re-enter test data or manually calculate expected results.
- Reuse existing test fixtures and CI workflows; add new automated checks only when a mapped requirement lacks evidence. Never weaken assertions or use Production records as test fixtures.
- Capture environment, build SHA, scenario ID, timestamps/timezone, test account role (not identity secrets), expected/actual result, artifact links, and correlation IDs automatically where tooling supports it.
- Keep human input to tasks automation cannot validly decide: domain acceptance, physical field usability, review of exceptions, customer sign-off, and owner release authorization.
- Do not collect passwords, tokens, personal data, or unnecessary screenshots. Sanitize logs and exports before attaching evidence.
- Every scenario outcome must be Pass / Fail / Blocked / Not Applicable with evidence and defect/exception reference. A route or source file existing is not a pass.

### 9.6 Customer acceptance and knowledge transfer

**Acceptance record required (currently Pending / Not evidenced):**
- Approved UAT scope, environment/build SHA, date/timezone, participating customer role(s), executed scenario IDs, evidence references, defects and severity, retest results, accepted exceptions, and explicit accept/reject decision.
- Customer acceptance must identify the authorized accepting party through the owner's governance process; do not invent a name or infer authority from a GitHub account.
- Acceptance of UAT is not deployment approval. Production deployment, migration, and rollback each retain their separate approval gates.
- No customer acceptance or owner release decision was recorded by this WP-09 documentation task.

**Knowledge-transfer package proposed:**
1. System context and approved reference/decision hierarchy; architecture and trust boundaries.
2. Role-to-permission and tenant/project scope matrix; account recovery and escalation contacts maintained outside source control.
3. Operator runbooks for daily operations, failed integrations, offline sync recovery, evidence upload lifecycle, incident triage, backup verification, restore, rollback, and release monitoring.
4. Dashboard/alert catalogue with service ownership, thresholds, escalation, and evidence retention.
5. Release manifest, CI interpretation, environment configuration inventory, deployment/rollback checklist, and known-issues register.
6. UAT outcomes, unresolved risks, approved exceptions, support handover, and training attendance/competency record.
7. Explicit confirmation of materials handed over and receiving-party acknowledgement; secrets and credentials must be transferred only through approved secret-management channels, never in repository documentation.

### 9.7 Consolidated WP-09 gap and action register

| ID | Component / requirement | Evidence and date | Classification / status | Impact and dependency | Recommended next action / acceptance |
|---|---|---|---|---|---|
| WP09-OPS-01 | Monitoring, alerts, runbooks — P0-15–P0-17; G7 | Recursive tree at baseline HEAD; workflows and docs inspected 2026-12-05 | Requires Further Evidence | No evidence of operational detection/escalation; external provider configuration may exist | Owner supplies authoritative monitoring/runbook inventory; test alert delivery and incident escalation in non-production. |
| WP09-BCP-01 | Backup/restore — P0-15–P0-17; P1-13–P1-15; G7 | UAT checklist sections 6–7; no backup/restore artifact or runbook in inspected tree | Unverified / Not Executed | Recoverability and RPO/RTO cannot be asserted | Approve isolated restore rehearsal and meet §9.4 criteria before any release-readiness claim. |
| WP09-MCP-01 | Supabase MCP database connection / access recovery | Historical PostgreSQL 28P01 attempts recorded in the known-issues register; no connection attempt in this WP-09 round | Blocked / Requires Further Evidence (separate operational item; not CRITICAL-KI-01 migration-history mismatch) | Fresh MCP connectivity and any new Production catalog evidence remain unavailable; owner-controlled reauthorization is a prerequisite | If still required, obtain separate read-only MCP reauthorization and collect catalog-only evidence. No migration application, ledger repair, or policy change is implied. |
| WP09-ACCESS-01 | Account and operational access recovery — P0-01–P0-02, P0-19 | Auth source paths and UAT checklist; no complete recovery drill evidence | Partially Implemented / Requires Further Evidence | Expired/revoked session, recovery and operator continuity not accepted end-to-end | Define recovery owner/process; automate expiry/revocation and least-privilege negative tests; document human escalation. |
| WP09-INT-01 | Supabase Auth/DB/Storage and Gemini integration health | Source paths, CI contracts, MAINT-E02 plan | Requires Further Evidence | CI/static evidence does not establish live provider health or alerting | Add isolated synthetic checks, bounded retry/error telemetry, provider dependency and outage runbook; no Production probe without approval. |
| WP09-REL-01 | Release observability and rollback — G7 | Workflow definitions and delivery contract | Partially Implemented / Requires Further Evidence | CI does not prove deployment identity or post-deploy health | Produce SHA-to-environment release manifest, approved go/no-go, synthetic smoke and rollback evidence in an authorized release window. |
| WP09-UAT-01 | Customer acceptance and knowledge transfer — G8 | `docs/UAT_CHECKLIST.md` draft; production smoke report | Blocked / Pending | No executed customer acceptance evidence | Execute mapped UAT in approved environment, close/block defects, record authorized sign-off and knowledge-transfer receipt. |
| WP09-EVID-01 | Maintenance evidence cleanup activation | MAINT-E02 plan and cleanup Edge Function | Blocked / Deferred | No schedule, no retention value, runtime Storage behavior unverified | Keep dormant until owner-approved retention, isolated integration/concurrency evidence, and separate activation approval. |

### 9.8 Gate and protected-boundary disposition

- WP-09 documentation: **Completed for this read-only repository scope**; operational readiness itself remains **Unverified / Blocked** pending the evidence and approvals above.
- G7 (release/operational readiness): **Not passed**; requires verified backup/restore, monitoring, incident response, release/rollback evidence, and separate release authorization.
- G8 (customer acceptance and handover): **Not passed**; UAT checklist is still draft/not run and customer acceptance is pending.
- `§6` remains **OPEN**. Gate `G` remains **Blocked / Out of Scope**.
- WP-06 remains closed within its previously recorded repository/local CI scope; it is not reopened.
- WP-07 remains as previously recorded; no RAG/vector architecture is introduced or inferred.
- `main`, PR #128, deferred A3 migration, and contract 067 remain untouched. No `service_role` authorization proof, Production connection/query, DDL/DML, restore/rollback test, merge, or deployment was performed.

### 9.9 Next action and required authorization

Recommended next step, if current MCP access recovery is still required, is to request a narrowly scoped owner decision for **read-only Supabase MCP reauthorization solely to establish the connection and collect catalog-only evidence**. This is separate from the resolved migration-history mismatch and does not reopen CRITICAL-KI-01. That permission must not include migration application or policy modification. In parallel, the owner can appoint the acceptance authority and approve a non-production restore/UAT rehearsal plan. Production changes, restore execution, rollback execution, merge, and deployment require separate explicit approvals.


## 10. WP-05 — field_tasks RLS reconciliation and fixed_fee finite contract (2026-12-05)

**Status: Corrective source and behavioral test changes committed to `docs/delivery-closure-pack`; isolated CI verification pending. Production application is not authorized by this work package.**

- **Baseline and evidence:** production catalog snapshot `docs/evidence/rollback_reference_field_tasks_20261205.md`, captured before any change, records four permissive authenticated `mizan_tenant_*` policies on `public.field_tasks` and the prior validated `tariffs_fixed_fee_nonnegative` definition. This snapshot is a rollback reference only; Production has not been modified.
- **Migration correction:** `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` now drops every existing policy on `public.field_tasks` inside its explicit transaction before creating exactly four canonical `authenticated` policies. The cleanup is strictly scoped to this table and therefore does not remove similarly named policies on other tables.
- **Read authorization:** `sel_ftasks` requires `private.mizan_can_access_project(project_id)`, excludes `central_governance`, and requires `private.mizan_has_permission('project.read')`. The four policy set is canonicalized to prevent an older permissive policy from OR-combining with the new predicate.
- **Write authorization:** INSERT, UPDATE, and DELETE remain scoped through `private.mizan_can_write_project` with their respective action names. No grants, helper functions, role catalog, or permission matrix were modified.
- **fixed_fee:** preflight aborts if existing values are negative or stringify to `NaN`, `Infinity`, or `-Infinity`. The replacement CHECK preserves `NULL` and rejects those values plus negative finite values. Both DDL operations remain inside `BEGIN` / `COMMIT`.
- **Behavioral contracts:** `070_wp05_field_tasks_rls_behavior.test.sql` now has 27 assertions using synthetic users and project fixtures in a rollback-only transaction. It checks exact policy convergence, no `mizan_tenant_*` or anon/PUBLIC policies, project isolation, read access for the four operational roles, explicit denial for `central_governance` and a role without `project.read`, and actual authenticated project-manager INSERT/UPDATE/DELETE. Existing `071_wp04_fixed_fee_finite_contract.test.sql` retains seven checks for negative finite, NaN, positive/negative Infinity rejection and NULL acceptance.
- **Role-matrix basis:** the existing `072_wp06_four_role_tenant_authorization_behavior.test.sql` and `060_four_operational_role_invariant.test.sql` were inspected to preserve the approved four-role split. Project managers retain the field-task write path; meter readers, collection officers, and operations maintenance retain project-scoped reads. The WP-05 change does not alter the underlying permission matrix.
- **CI:** the first Database Contract attempt (`47525803505`) stopped at contract 014 because that test still selected the retired `mizan_tenant_update` identity for `field_tasks`; no WP-05 test ran in that attempt. Contract 014 was corrected to select `upd_ftasks` without changing its authorization assertions. MIZAN CI passed on the preceding source/doc HEAD (`84e3c2e84a3286ae361036f03038898024d405fb`, run `47525803544`). Both workflows must be re-run and recorded on the final HEAD after this compatibility-contract update. CI evidence is isolated local CI only.
- **Decision boundary:** the migration-history version mismatch is **RESOLVED via Owner Option A** as recorded in `docs/KNOWN_ISSUES.md` §13. This does not prove fresh MCP connectivity or ordinary authenticated-user behavior in Production. Any such access/behavioral assurance remains a separate, owner-authorized evidence task. No Production DDL/DML or behavioral test was performed in this WP-09 round.
- **Protected boundaries:** no changes to `main`, PR #128, deferred A3 migration, or contract 067; no `service_role` use for user authorization; §6 remains **OPEN**; Gate G remains **Blocked / Out of Scope**.


## 11. WP-05 — Production application and catalog verification (2026-12-05)

**Status: Applied in Production; target catalog state verified read-only; migration-history version parity deviation remains open.**

### Execution record

- **Target:** Supabase project `dofteozulbjwnzofcfmo`.
- **Authorized artifact:** `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` from `docs/delivery-closure-pack`, previously verified at HEAD `1726a302e0c44808cbcb0e8a4b5770a49a9ac627`.
- **Preflight:** catalog checks confirmed the required tables and authorization helpers. Aggregate-only preflight returned zero rejected `fixed_fee` values; no tariff rows or tenant/user data were retrieved.
- **Application:** Supabase MCP migration application returned `success: true`. Only the WP-05 migration was submitted. Its DDL is wrapped in one explicit `BEGIN` / `COMMIT` transaction. No manual SQL patch was used.
- **Catalog verification:** Read-only query returned zero `mizan_tenant_*` policies and zero anon/PUBLIC policies on `public.field_tasks`; the four and only four policies are `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, and `del_ftasks`, all with role `authenticated`. The `tariffs_fixed_fee_nonnegative` constraint exists with definition `CHECK (((fixed_fee IS NULL) OR ((fixed_fee >= (0)::numeric) AND ((fixed_fee)::text <> ALL (ARRAY['NaN'::text, 'Infinity'::text, '-Infinity'::text])))))` and `convalidated = true`.
- **Migration history deviation:** Supabase MCP recorded the migration name `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite` at version `20261205143507`, not literal version `20261204110000`. The migration body is applied and the catalog state is verified, but the exact requested history version is a deviation. Do not patch `schema_migrations` manually; record and resolve through the supported migration-history governance process.
- **Data protection:** No PII, tenant rows, user rows, credentials, keys, or secrets were queried or displayed. No service_role authorization proof was used.

### Work package status and remaining proof

- WP-05 schema/catalog remediation: **Applied / Verified (catalog scope)**.
- Runtime behavior under ordinary authenticated identities after Production change: **Requires Further Evidence**; no user data or production behavioral writes were used for verification.
- CRITICAL-KI-01: **OPEN** pending explicit owner disposition of migration-history version parity and remaining behavioral assurance. The underlying policy/constraint catalog remediation itself is applied.
- Rollback reference `docs/evidence/rollback_reference_field_tasks_20261205.md` was not modified.
- No other migration, including WP-06 or deferred A3, was applied.

### Gate and protected-boundary disposition

- §6 remains **OPEN**.
- Gate G remains **Blocked / Out of Scope**.
- G7 and G8 remain **Not Passed**; no release readiness, customer acceptance, backup/restore acceptance, merge, or deployment is claimed.
- `main`, PR #128, deferred A3, and contract 067 remain untouched.
- No use of `service_role` to prove ordinary-user authorization.
- Database Contract and MIZAN CI must be recorded against the final documentation HEAD; their outcomes do not substitute for Production runtime or release acceptance evidence.

### Next action

Resolve the migration-history version discrepancy through the approved Supabase migration governance procedure without direct edits to `schema_migrations`; then obtain final CI results on the final documentation commit. Keep CRITICAL-KI-01 open until the discrepancy and remaining acceptance evidence are formally dispositioned.


## 12. WP-05 — migration-history reconciliation review and documentation update (2026-12-05)

**Status: Repository review and documentation update completed; Production ledger reconciliation remains BLOCKED / not authorized.**

### 12.1 Repository evidence and method review

- Reviewed the current workplan, known-issues register, reference authority index, reference governance closure register, reference parity audit, migration-history diagnostic audit, Supabase configuration, migration inventory, and both CI workflow definitions at the prior documentation HEAD `9c21548dafe9a767c345a5659ca401225cdc5c5a`.
- The directly relevant prior artifact is `docs/audits/MIZAN_MIGRATION_HISTORY_NAME_RECONCILIATION_2026-10-17.md`. It expressly describes itself as diagnostic only, not applied-state equivalence or migration authorization. Its normalization method strips filename timestamps/prefixes/punctuation and compares names; it warns that normalized matches are many-to-many and do not prove SQL-body identity or semantic equivalence.
- That audit leaves reconciliation **BLOCKED / unresolved** until each repository file and live record is compared with actual SQL definitions, deployment records, and schema state, with an explicit per-item status. It explicitly says not to use `supabase db push`, replay historical files, or edit migration history as a shortcut.
- `.github/workflows/database-contract.yml` checks migration filename timestamp validity, duplicate timestamps, and lexical ordering; it isolates deferred A3 and boots/runs the migration chain in a local CI Supabase environment. This is a clean-chain CI check, not a Production migration-history repair/reconciliation mechanism. `.github/workflows/mizan-ci.yml` covers application and UI contracts, not migration-ledger repair.
- No repository-approved, owner-ratified procedure was identified for reconciling the specific Production record below. The older audit's status taxonomy is useful for review but does not authorize writes or prescribe a safe ledger mutation.

### 12.2 WP-05 Production record assessment

- **Migration artifact:** `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql`.
- **Observed live record (previous read-only Supabase MCP evidence):** name `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite`, version `20261205143507`.
- **Expected filename timestamp:** `20261204110000`.
- **Assessment:** name-to-artifact correspondence is observed, while literal version parity is **Deviation / Requires Further Evidence**. The catalog/application evidence establishes the WP-05 schema target was applied and verified within catalog scope; it does not establish a supported history rewrite or exact migration-version identity. Do not infer unapplied state from the mismatch.
- **Post-application catalog evidence:** exactly `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, and `del_ftasks` on `public.field_tasks`, all targeting `authenticated`; zero `mizan_tenant_*` policies; zero policies targeting `anon` or `PUBLIC`; validated `tariffs_fixed_fee_nonnegative` constraint with NULL allowed and negative/NaN/Infinity/-Infinity rejected; aggregate-only preflight rejected count zero.
- **Limits:** catalog inspection does not prove ordinary authenticated runtime behavior in Production. Isolated CI does not prove Production behavior or resolve the live migration-history discrepancy.

### 12.3 Required disposition

1. Keep CRITICAL-KI-01 **OPEN / Critical / Requires Further Evidence**.
2. Request an owner-governed decision identifying the supported Supabase migration-history reconciliation procedure and the evidence needed for this exact version/name pair. Do not execute `supabase db push`, replay the migration, or manually modify `supabase_migrations.schema_migrations`; no ledger correction is authorized in this work package.
3. If approved as a separate task, evaluate any required ordinary-authenticated behavioral assurance using least-privilege identities and safe test conditions. Do not use `service_role` to prove user authorization.
4. Preserve the existing rollback reference without modification.

### 12.4 CI and protected boundaries

- Previous final CI evidence on parent HEAD `9c21548dafe9a767c345a5659ca401225cdc5c5a`: Database Contract run `47532115020` SUCCESS; MIZAN CI run `47532115008` SUCCESS. Fresh runs are required for the new final documentation HEAD.
- No Production DDL/DML, migration application, ledger mutation, or tenant/user data access was performed in this review.
- `main`, PR #128, deferred A3 migration, contract 067, and `docs/evidence/rollback_reference_field_tasks_20261205.md` remain untouched.
- §6 remains **OPEN**; Gate G remains **Blocked / Out of Scope**; G7 and G8 remain **Not Passed**. No merge, deployment, release-readiness, or customer-acceptance claim is made.

### 12.5 Gate recommendation

Do **not** advance to G7 or G8. The next action is governance-level resolution of CRITICAL-KI-01's migration-history discrepancy, followed by any required safe authenticated assurance. G7 still requires independent operational, backup/restore, monitoring, release and rollback evidence; G8 requires executed UAT, authorized customer acceptance, and knowledge-transfer evidence.

## 13. WP-09 — Production migration inventory and delivery closure boundary (2026-12-05)

**Status: Repository audit and closure documentation prepared; Production verification of WP-07 is BLOCKED by MCP authentication error 28P01. No Production migration was applied.**

### 13.1 Production migration disposition (Git + prior Migration Audit only)

| Migration / artifact | Applied? | Verification | Impact |
|---|---|---|---|
| 20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql | YES | Prior Production catalog verified (2026-12-05); migration name recorded as version 20261205143507; owner accepted the version mismatch under RESOLVED-KI-01 | — |
| 20261205183000_wp07_tenant_metadata_select_rls.sql | UNVERIFIED — PENDING-PROD-MIGRATION | Production verification blocked by 28P01; no direct database attempt in this round | Production policy sel_tenants_copilot_scope is unconfirmed; Copilot tenant metadata isolation may be incomplete until separately applied and verified |
| 20261205120000_wp06_payment_role_permission_alignment.sql | UNVERIFIED (default: not applied unless proven) | No Production application evidence in reviewed records | Separate WP-06 migration artifact; do not confuse with CI contract/test 072_wp06_four_role_tenant_authorization_behavior.test.sql |
| 20261201120000_a3_rls_migration_apply_and_verify.sql | DEFERRED | Explicit owner decision; no Production application evidence | Legacy RLS remains under existing mitigations; A3 and contract 067 remain out of scope |

The WP-06 test 072 is an isolated CI contract/test, not a Production migration and not evidence of Production application. The repository also contains a separately named WP-06 migration artifact, whose Production state remains unverified.

### 13.2 Verification constraint and evidence boundary

- Production Supabase MCP connectivity is blocked by PostgreSQL 28P01. Per instruction, no execute_sql, list_tables, or alternate direct database access was attempted.
- Classification relies only on repository Git, prior Migration Audit evidence, and the default rule Not Applied unless proven otherwise.
- CI migration-chain success, where available, is isolated local evidence and is not used as proof of Production migration application.
- WP-05 is classified Applied based on the prior Production application/catalog evidence and the owner-accepted RESOLVED-KI-01 disposition; this does not establish ordinary authenticated-user runtime behavior.
- WP-07 is PENDING-PROD-MIGRATION (verification blocked by 28P01). The Production existence/effect of sel_tenants_copilot_scope is not confirmed. Copilot tenant isolation must not be represented as fully verified in Production.

### 13.3 Pre-Go-Live Action Required — separate authorization boundary

1. Restore read-only MCP authentication (28P01) through the owner-controlled credential/access process.
2. After connectivity is restored and read-only access is explicitly authorized, run only:
   SELECT version FROM supabase_migrations.schema_migrations ORDER BY version DESC LIMIT 10;
3. If 20261205183000 is absent, record WP-07 as pending and request a separate explicit owner authorization before applying 20261205183000_wp07_tenant_metadata_select_rls.sql. This work package does not authorize application.
4. If 20261205183000 is present, verify sel_tenants_copilot_scope from the catalog using a separately authorized read-only check, then update this table to YES only when the policy definition is confirmed.

No Production query or migration application is included in this round.

### 13.4 Deferred work and acceptance gates

- DEFERRED-KI-02 RAG remains deferred to the post-delivery stabilization sprint; no RAG feature or pipeline work is included.
- A3 migration 20261201120000_a3_rls_migration_apply_and_verify.sql remains deferred by owner decision; contract 067 remains untouched.
- §6 remains OPEN. Gate G remains Blocked / Out of Scope.
- G7 remains Not Passed: Production migration verification, live operational/monitoring evidence, backup/restore rehearsal, release identity, post-deploy health, and rollback readiness are not established by this repository audit or CI.
- G8 remains Not Passed: executed UAT, authorized customer acceptance, and knowledge-transfer evidence are not established.
- No merge, deployment, release approval, or customer acceptance is claimed.

### 13.5 Protected boundaries and next step

No Production DDL/DML, migration application, migration repair, or read/write to supabase_migrations.schema_migrations was performed. No user/tenant rows, secrets, or credentials were accessed or displayed. No changes to main, PR #128, contract 067, or deferred A3. The rollback reference docs/evidence/rollback_reference_field_tasks_20261205.md remains unchanged. No service_role authorization proof was used.

**Next step:** obtain owner-controlled read-only MCP recovery, then complete the WP-07 migration-history/catalog verification. Any migration application requires a distinct approval. Continue G7/G8 evidence closure only after those dependencies are resolved.

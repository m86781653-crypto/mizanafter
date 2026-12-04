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

**Status: Partially Implemented; structured Copilot path enhanced; RAG remains Unverified / not evidenced.**

- Repository evidence confirms an existing read-only structured-data Copilot path in `src/pages/CopilotPage.tsx` and `supabase/functions/mizan-copilot/index.ts`: project-scoped Supabase queries, governed operational report RPC, Gemini generation, and the `mizan_log_ai_interaction` audit RPC. Existing controls include project/tenant checks, fail-closed authoritative-query handling, bounded incident samples with exact counts, prompt-injection boundary instructions, and water-balance comparability handling.
- Verified UI provenance gap: the Edge Function previously returned only a small subset of counts in `data_context`, and the page discarded that metadata. The answer UI therefore did not show the reporting period, source datasets, data collection timestamp, or whether the water-balance period was comparable.
- Implemented on this branch: the Edge Function now returns period start/end, `Asia/Aden` timezone, collection timestamp, an allowlisted list of source identifiers, and water-balance comparability. The UI validates the metadata before rendering Arabic source labels, period, timestamp, and a non-comparability warning. Added `src/lib/copilot-source-attribution.ts` and five unit tests; included the new test in MIZAN CI and extended the Copilot source contract.
- Verification on HEAD `c604ae8f34a6863bb6f038571163134a60f5995d`: MIZAN CI #1402 SUCCESS; Bun reported 64 tests across 9 files, including five source-attribution tests; typecheck, lint, build, browser MRX tests, and Copilot source/provenance static contract completed successfully. Database Contract #1443 also SUCCESS, including test 072.
- RAG evidence: no distinct document ingestion/chunking, embedding generation, vector index, retrieval, or citation pipeline was identified in the inspected repository tree and Copilot implementation. Searches for `pgvector`, embeddings, and knowledge-base artifacts returned no matching repository results. This is classified **Unverified / not evidenced**, not proof that no external or untracked implementation exists.
- No RAG pipeline or vector store was introduced. Before such work, the owner must confirm whether RAG is required and approve the corpus, source ownership, tenant isolation, retention/deletion rules, citation requirements, and evaluation criteria.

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

## WP-09 — Operational readiness and acceptance evidence (proposed; owner approval required)

The next package should consolidate G7/G8 evidence without assuming Production readiness:

1. Read-only inventory of monitoring/alerting, operational runbooks, backup schedules, restore evidence, release controls, and rollback procedures.
2. Evidence-based gap matrix for backup/restore, incident response, access recovery, integration health, and release observability.
3. Define isolated restore/rollback rehearsal scope and acceptance criteria before any execution.
4. Prepare customer UAT scenarios, traceability to requirements, defect disposition, sign-off evidence, and knowledge-transfer checklist.
5. Keep deployment and Production changes separately gated by explicit authorization. Do not declare G7 or G8 passed until the required evidence and approvals exist.

**WP-09 status: Not Started / proposed.** Confirm scope and acceptance authority before any operational or Production action.

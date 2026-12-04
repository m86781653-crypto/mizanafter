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

Start **WP-01 / WP-02** with a read-only crosswalk of the existing production RPCs, `mizan_water_balance`, operational report RPC, accepted-reading definitions, and their current SQL/UI tests. Produce exact expected-versus-actual cases for same-day, missing-day, late/offline capture, and non-comparable periods. Do not modify the view, migration chain, A3, or production. Once the cases are grounded in the authoritative business rules, implement the smallest isolated application/test change and verify it in local disposable CI.

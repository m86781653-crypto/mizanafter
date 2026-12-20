# Conformance Recalculation — 2026-12-19

## Historical Conformance
- Conformance: 50/76 (65.79%)
- Date: 2026-12-14
- Source: G8_P1_BACKLOG.md:75
- Status: PRESERVED — historical record
- Source reconciliation: At the target SHA, G8_P1_BACKLOG.md:75 reads `- **Conformance:** 50/76 (1250/19%).` and line 77 reads `- **Date:** 2026-12-16`. The 65.79% figure is the arithmetic equivalent rounded to two decimal places; the 2026-12-14 date is owner-supplied and NOT VERIFIED by that line. The historical source is unchanged.

## After Reference Crosswalk
- Contract clauses: 76 → 95 (added 19 P0/P1)
- Reference audit: 19 requirements
  * IMPLEMENTED: 3 (P0-08, P0-09, P0-10)
  * PARTIAL: 16 (6 P0 + 10 P1)
  * NOT_IMPLEMENTED: 0
  * NOT_VERIFIED: 0
- Historical Crosswalk evidence boundary: Classification counts were the owner-supplied static Crosswalk results, not verified runtime acceptance.
- Historical test execution status: NOT VERIFIED — pending Codex verification (superseded for TICKET-21 by the owner-approved execution evidence below).

## Updated Conformance — Verified post-PR #159
- Updated Conformance: 53/95 (55.79%) — Verified post-PR #159
- TICKET-21: CLOSED — VERIFIED (P0-08, P0-09, P0-10; 3/3)
- Evidence: PR #159 merged (`7a3ebb610047dac8d27af05520021a4c255b2290`), SQL 077: 37/37 PASS (I1–I5), SQL 090: 32/32 PASS, SQL 093: 35/35 PASS, Playwright period-closure: 1/1 PASS.
- Evidence boundary: Execution results supplied and approved by the owner; PR #159 merge and its reported SQL 077 result verified from GitHub metadata. Independent test re-execution in this documentation round: NOT VERIFIED.
- Historical: 50/76 (65.79%) — PRESERVED

## Proposed Calculations — historical pre-closure scenarios
- Strict: 50/95 = 52.63%
- Moderate: 53/95 = 55.79% (50 + 3 IMPLEMENTED)
- Progressive: 69/95 = 72.63% (if all 16 PARTIAL completed)

## Roadmap
- Previous strict baseline: 50/95 = 52.63%
- Historical milestone (owner-approved verification of 3): 53/95 = 55.79%
- Complete P0 (6): 59/95 = 62.11%
- Complete P1 (10): 69/95 = 72.63%
- Complete original 26 open: 95/95 = 100%

## Note
The 65.79% figure was based on 76-clause contract.
It did not account for 19 reference requirements implemented in code
but not documented in contract. This is a documentation gap, not a code gap.

This note refers to the contract omission; it does not negate the remaining implementation or evidence gaps in the 16 PARTIAL requirements. The pre-closure calculations are retained for traceability; 53/95 is the owner-approved historical post-TICKET-21 conformance; see the latest conformance table below. Future milestones, including 95/95, remain conditional and are not release or delivery approval.

## PostGIS Deferral
- TICKET-22: Harden before delivery
- Not counted in current Conformance
- Finding and deferral are owner-supplied; no production database connection or PostGIS changes were made in this round.

## P0-12 + P0-18 Verification (2026-12-20)

- F1 (Storage 409): VERIFIED — SYNC-01..06 PASS
  * 6/6 audit fields verified
  * No sensitive data in structured logs
  * SHA-256 hashes logged
- F3 (Dashboard): VERIFIED — FAIL-01..07 PASS
  * 4/4 error fields verified
  * console.warn only (no backend message leak)

Evidence boundary: Test execution results are owner-confirmed and reported in PR #161; not independently re-executed in this round. Static evidence: src/lib/mirrorSync.ts:203–224; src/pages/DashboardPage.tsx:61–68. Merged SHA: 1881a9be3e036432ce309127627bff9f9d00b235.

### ISO 27001 A.8.15 Status: PARTIAL

**Application-level:** VERIFIED (PR #161)
- Structured audit logs ✅
- Audit fields: capture_id, project_id, user_id, action, result, timestamp ✅
- No image/secrets in structured logs ✅
- SHA-256 hashes stored ✅

**System-level:** NOT_VERIFIED — TICKET-24
**Security-level:** NOT_VERIFIED — TICKET-25
**Operations-level:** NOT_VERIFIED — TICKET-26

**Full A.8.15 compliance = separate "Logging Infrastructure" project**
— not a PR-level requirement under the owner-approved override. The layer taxonomy is a project governance convention. OBS-161-AUD-01 (lastError) remains Requires Further Evidence — TICKET-27.

- P0-18: VERIFIED (owner-approved scope)
- P0-12: PARTIAL (F1 fixed, F2 pending)
- Owner-approved post-PR #161 conformance: 53/95 → 54/95 (56.84%).
- Historical 50/76 (65.79%) and 53/95 (55.79%) preserved; no full delivery approval implied.

## P0-17 Verification (2026-12-19)

- Status: VERIFIED — Fixture Mechanism
- Evidence (owner-supplied execution results):
  * SYNC-01..06 backup drill — 6/6 PASS
  * restore_seconds=23, recovery_age=25 (within limits)
  * SHA-256 integrity verified
  * AES256.CFB encryption verified
  * stderr hypothesis REJECTED (STDERR_REPLAY_EXIT=0)
- Root cause of previous exit code 1: NOT VERIFIED (reported transient incident; cause not established)
- Closure: P0-17 = CLOSED (fixture mechanism, owner-approved accounting)
- Evidence boundary: Prior-round results supplied by the owner; independent test execution, raw logs, and actual production restore proof are NOT VERIFIED in this docs-only round. Existing contract evidence: scripts/ci/backup-dr.sh:185, 221, 226; docs/g7/03_BACKUP_STRATEGY.md:37.

## Updated Conformance Table — 2026-12-20

| Milestone | Conformance | Status |
|---|---|---|
| Historical | 50/76 (65.79%) | PRESERVED |
| After PR #160 (TICKET-21) | 53/95 (55.79%) | Owner-approved |
| After PR #161 (F1+F3) | 54/95 (56.84%) | Owner-approved; F1 remains partial at P0-12 clause level |
| After P0-17 (documentation) | 55/95 (57.89%) | Owner-approved fixture scope, PR #162 at f2603d3740ef0da18a376bb8d7543330b5ca2544 |
| After P0-07 (§13.1, PR #164) | 56/95 (58.95%) | VERIFIED — Owner-approved (Contractual) |
| After P1-02 (§13.11) and P1-06 (§13.12, PR #167) | 58/95 (61.05%) | VERIFIED — Contractual |
| After P1-15 (§13.19, [Decision Log v0.2](../mizanbaseline/MIZAN_Decision_Log_v0.2.md)) | 59/95 (62.11%) | VERIFIED — Contractual |

- Conformance: 58/95 (61.05%) -> 59/95 (62.11%), remaining 36 clauses
- TICKET-20: P1-15 adds one verified clause. RG-04 records repository synchronization of D-012 within that clause.
- TICKET-19: 3/6 P0s VERIFIED (P0-07, P0-17, P0-18); remaining P0-11 (DEFERRED_NEEDS_ENV), P0-12 F2 (TICKET-23), P0-21 (TICKET-29)
- Reference compatibility: PR #158 and the existing contract establish 95 clauses (76 + 19); the 97-clause description in the request is NOT VERIFIED. No denominator change or full delivery approval.

## P0-11 Classification

- Status: DEFERRED_NEEDS_ENV
- Finding: Offline field preservation (P0-11)
- Discovery: Coverage + Environment gap
- Requirement: Field acceptance on actual Android devices
- Blocker: No physical Android device in current environment (owner-reported)
- Action: Requires owner-provided test device
- Priority: P2 (blocked until device available)
- Evidence boundary: Contract §13.5 remains PARTIAL; field acceptance NOT VERIFIED. This is a discovery/environment classification, not a change to the contractual P0 requirement priority.

## P0-21 Discovery Results (2026-12-20)

- Status in contract: PARTIAL (unchanged)
- Discovery evidence:
  * WaterProduction OCR — mismatchBlocked true (PASS)
  * Maintenance serial — writes [] (rejected, PASS)
  * Copilot — answer false (4 failure scenarios, PASS)
- Test results: 3/3 PASS
- Coverage gap:
  * 32 AI files (212 non-test lines) — not all tested
  * External Gemini / Edge Runtime — not tested
- Reference: TICKET-29 (full AI coverage audit)
- Classification note: 3 critical paths verified; full P0-21 closure requires TICKET-29
- Evidence boundary: Discovery results and inventory counts are owner-supplied; raw execution logs, grep counts and independent test re-execution are NOT VERIFIED in this documentation round.

Contract §13.9 classification: PARTIAL (unchanged).
P0-21 discovery added no verified clause to the 55/95 (57.89%) baseline.

## P0-07 contractual verification (2026-12-20)

- [§13.1 P0-07](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md): VERIFIED — Owner-approved (Contractual). PR #164 at `937d0d4f5248124c7e588d78de077a79efd9bb50` accounts for the one-clause increase.
- Local evidence: LIVE-01..08 (8/8 PASS), 089 SQL Contract (56/56 PASS), P0-07 Reproduce (1/1 PASS)
- Production database objects: APPLIED — VERIFIED (owner evidence, TICKET-30 RESOLVED).
- Production live behavioral test: NOT_VERIFIED
- Registry parity: MISMATCH — TICKET-31 (repo: 20261221001003 vs production: 20261220184241)
- [Rollback plan](ROLLBACK_PLAN_20261221001003.md): DOCUMENTED — NOT EXECUTED.

## TICKET-20 — P1-02 and P1-06 verification

[PR #167](https://github.com/m86781653-crypto/mizanafter/pull/167) merged at `d1d233cfc58c1825b5c2b33d387f26746200a329`. The two clauses add one each to the verified count. The following local results come from the PR. This documentation update did not rerun the tests.

| Check | Passed | PR #167 output | Exit code |
|---|---:|---|---|
| TypeScript | — | `TypeScript EXIT_CODE=0` | 0 |
| Vitest | 4/4 | `Tests  4 passed (4)` | `Vitest EXIT_CODE=0` |
| Bun | 15/15 | `15 pass`, `0 fail` | `Bun EXIT_CODE=0` |
| New pgTAP | 13/13 | `Files=1, Tests=13`, `Result: PASS` | `P1-SQL EXIT_CODE=0` |
| SQL 084 | 16/16 | `Files=1, Tests=16`, `Result: PASS` | `SQL084 EXIT_CODE=0` |
| SQL 091 | 11/11 | `Files=1, Tests=11`, `Result: PASS` | `SQL091 EXIT_CODE=0` |
| SQL 093 | 35/35 | `Files=1, Tests=35`, `Result: PASS` | `SQL093 EXIT_CODE=0` |
| New Playwright | 8/8 | `8 passed (36.0s)` | `P1-UI EXIT_CODE=0` |
| G8 Remediation | 16/16 | `16 passed (1.1m)` | `G8 EXIT_CODE=0` |
| Onboarding | 11/11 | `11 passed (46.0s)` | `Onboarding EXIT_CODE=0` |
| Operational Cycle | 1/1 | `1 passed (26.2s)` | `Operational EXIT_CODE=0` |
| Period Closure | 1/1 | `1 passed (10.4s)` | `Closure EXIT_CODE=0` |

**Total: 131/131 passed.** The total counts 19 unit tests, 75 pgTAP assertions and 37 Playwright tests. Shared suites count once. TypeScript is a separate check.

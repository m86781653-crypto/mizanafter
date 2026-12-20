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
- Current (owner-approved verification of 3): 53/95 = 55.79%
- Complete P0 (6): 59/95 = 62.11%
- Complete P1 (10): 69/95 = 72.63%
- Complete original 26 open: 95/95 = 100%

## Note
The 65.79% figure was based on 76-clause contract.
It did not account for 19 reference requirements implemented in code
but not documented in contract. This is a documentation gap, not a code gap.

This note refers to the contract omission; it does not negate the remaining implementation or evidence gaps in the 16 PARTIAL requirements. The pre-closure calculations are retained for traceability; 53/95 is the owner-approved updated conformance. Future milestones, including 95/95, remain conditional and are not release or delivery approval.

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
- Current owner-approved conformance: 53/95 → 54/95 (56.84%).
- Historical 50/76 (65.79%) and 53/95 (55.79%) preserved; no full delivery approval implied.

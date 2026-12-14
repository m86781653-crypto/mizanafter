# G6 Acceptance Tests — OPS-ROLE-UNIFIED-FIX-DESIGN-01 v2.2

## Phase 1 (Completed)

| # | Test | Status | Evidence |
|---|------|--------|----------|
| T1 | PM creates WO (manual) | PASS | Phase 1 M1.1 |
| T2 | OM manual create rejected (WORK_ORDER_CREATE_FORBIDDEN_MANUAL) | PASS | Phase 1 M1.2 |
| T3 | p_assigned_to non-empty rejected (WORK_ORDER_ASSIGNMENT_RPC_REQUIRED) | PASS | Phase 1 M1.3 |
| T4 | Fault trigger WO creation | PASS | Phase 1 M1.4 |
| T5 | Zero Backfill assertion | PASS | Phase 1 M2.1 |
| T6 | Column + FK + Index present | PASS | Phase 1 M2.2 |
| T7 | Text signature rejected (WORK_ORDER_TEXT_ASSIGNMENT_DISABLED) | PASS | Phase 1 M2.3 |
| T8 | UUID assignment succeeds | PASS | Phase 1 M2.4 |
| T9 | Cross-project UUID rejected (WORK_ORDER_ASSIGNEE_FORBIDDEN) | PASS | Phase 1 M2.5 |
| T10 | Cross-tenant execution denied (WORK_ORDER_EXECUTION_FORBIDDEN) | PASS | Phase 1 M2.6 — layer isolation deferred to G7 |
| T11 | OM rejected from operational_report (REPORT_ACCESS_FORBIDDEN) | PASS | Phase 1 M3.1 |
| T12 | PM retains 7-key report | PASS | Phase 1 M3.2 |
| T13 | Dashboard 7 keys, no financial fields | PASS | Phase 1 M3.3 |
| T14 | P13: baseline comparison | PASS | Phase 1 M3.4 — empty diff |

## Phase 3 (This session)

| # | Test | Status |
|---|------|--------|
| T15 | ACL A01-A07 pgTAP (supabase test db) | PASS (7/7) |
| T16 | P14: cross-role parity | PASS (7 of 7 keys and values match, OM full report denied with 42501) |
| T17 | UI lifecycle: project switch, late responses, double-submit | PASS (Chromium, 3/3 with stubbed requests) |
| T18 | Rollback rehearsal R3 → R1 → R2 → reapply | PASS (isolated reset and clean reapplication of M1–M3) |

## Notes

- T10 proves defense-in-depth (execution blocked) but not layer isolation.
- T17 ran the maintenance component in Chromium. The harness controlled the active project and held RPC responses to verify stale-response rejection and exactly one UUID assignment request.
- The component uses the manager/admin rule in M1 and M2. The existing page access map exposes Maintenance to project managers and excludes it for platform admins.
- T17.1/T17.2: Verified via test harness only (2026-12-12). Real UI project-switch path UNREACHABLE in production because platform_admin role does not have MaintenancePage access. Defensive code verified. Owner acceptance: Mofeed Al-Salami, 2026-12-12.
- Firefox: Deferred to post-deploy monitoring. Owner decision 2026-12-12.
- Process deviation: G7.C full-stack local tests executed prior to explicit staging authorization. Local-only, zero production impact. Owner acknowledged.
- The local project manager lookup also returned the scoped `users` array and the eligible technician UUID.
- R2 remains commented in the repository. Its transaction was activated in a temporary local copy. The rehearsal verified removal of the UUID overload, column and index, plus restoration of the two legacy function bodies.
- The first reset recreated the baseline but exited on a local Storage health check routed through the workspace proxy. The reset completed with a PostgreSQL-only stack, all three migrations reapplied, and ACL passed again (7/7).

## Production Deployment (2026-12-12)

- M1: APPLIED (20261211223148).
- M2: APPLIED (20261211223456).
- M3: APPLIED (20261211223720).
- M3a: APPLIED (20261211224128).
- Q0–Q7 verification: 8/8 PASS.
- 24h observation: IN PROGRESS, led by the Owner.
- Rollback capability: INTACT.

Source: [Owner-reported production deployment](../g7/15_DEPLOYMENT_LOG.md).

## G8-P0 + WP-01..08 — Production Deployment (2026-12-14)

- DB Migrations: 4/4 APPLIED.
- Reference counts: PRESERVED (10/10).
- DEC-RM-10 gate: PASSED (Owner Option A, documented PostGIS exception).
- PR #140: MERGING / pending verification.
- Frontend: PENDING.
- Smoke tests: PENDING.
- Local tests reported by Owner: 952/952 pgTAP, 106/106 Bun, 43/43 Playwright; GitHub CI deferred (Billing).
- See [deployment log](../g8/DEPLOYMENT_LOG.md) and [G8-P1 backlog](../g8/G8_P1_BACKLOG.md).
- This record is not formal G8 institutional UAT or acceptance.

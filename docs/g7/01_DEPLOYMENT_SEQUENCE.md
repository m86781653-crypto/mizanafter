# Deployment Sequence — OPS-ROLE-UNIFIED-FIX-DESIGN-01 v2.2

## Pre-conditions (all must be TRUE)

- [ ] Owner Deployment Approval recorded in 11_GO_NO_GO_CRITERIA.md
- [ ] 03_BACKUP_STRATEGY executed, snapshot verified
- [ ] 09_PRE_DEPLOYMENT_CHECKLIST complete
- [ ] 06_COMMUNICATION_PLAN: 24h notice sent
- [ ] 07_CANARY_E2E_PLAN: staging PASS
- [ ] 05_ROLLBACK_TRIGGERS: on-call briefed
- [ ] 08_T17_MANUAL_UI_SCRIPT: staging PASS
- [ ] 04_MONITORING_PLAN: dashboards live

## Sequence (each step is atomic)

### Step 1 — M1 (create_work_order authorization)

Apply `supabase/migrations/20261211010000_ops_fix_01_manual_work_order_authorization.sql`.

Verify:

- V1.1: PM creates WO via RPC → success.
- V1.2: OM manual create → `WORK_ORDER_CREATE_FORBIDDEN_MANUAL` (42501).
- V1.3: Non-empty `p_assigned_to` → `WORK_ORDER_ASSIGNMENT_RPC_REQUIRED`.
- V1.4: Insert a test fault → verify the trigger creates a WO via its SECURITY DEFINER path.
- V1.5: Roll back the test transaction, including the fault and its work order. Confirm no test WO persisted before M2.

All V1.x must pass. On failure, stop and consult 05_ROLLBACK_TRIGGERS. Allow about 5 minutes.

### Step 2 — M2 (assignee identity)

Apply `supabase/migrations/20261211011000_ops_fix_02_work_order_assignee_identity.sql`.

Verify:

- V2.1: Zero Backfill passes (WO count = 0 at migration start).
- V2.2: Column, FK and index are present.
- V2.3: Text signature returns `WORK_ORDER_TEXT_ASSIGNMENT_DISABLED`.
- V2.4: PM assigns a test WO to OM in the same project → success.
- V2.5: PM attempts to assign to OM in another project → `WORK_ORDER_ASSIGNEE_FORBIDDEN`.
- V2.6: Cross-tenant OM execution is rejected. Record the observed denial and its layer if independently established.
- V2.7: Roll back verification fixtures and confirm no test WO persisted.

All V2.x must pass. On failure, stop and consult 05_ROLLBACK_TRIGGERS. Allow about 10 minutes. Verify the backup before this step. Emergency removal of the column can lose UUID assignments.

### Step 3 — M3 and M3a (report authorization)

Capture the pre-M3 PM report for P13, then apply both migrations in order.

1. `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql`
2. `supabase/migrations/20261211012500_ops_fix_05a_metrics_error_priority.sql`

Verify:

- V3.1: OM calls `mizan_operational_report` → `REPORT_ACCESS_FORBIDDEN` (42501).
- V3.2: PM report contains all seven operational indicators with valid values.
- V3.3: OM calls `mizan_operations_dashboard` → exactly seven keys and no financial fields.
- V3.4: PM report matches the pre-M3 output for the same period (P13).
- V3.5: OM dashboard matches the PM report for all seven indicators (P14).
- V3.6: OM dashboard rejects a different project with `P0001 / REPORT_PROJECT_FORBIDDEN`.

R3a restores the original M3 helper if an M3a-only rollback is authorized. R3 removes the helper when reverting M3. Apply R3a before R3 if the rollback plan calls for both.

All V3.x must pass. On failure, stop and consult 05_ROLLBACK_TRIGGERS. Allow about 10 minutes.

### Post-deployment

- Run 10_POST_DEPLOYMENT_VERIFICATION.sql.
- Update G6_ACCEPTANCE_TESTS.md to DEPLOYED.
- Notify the audience in 06_COMMUNICATION_PLAN.
- Observe for 72 hours under 04_MONITORING_PLAN.

Expected duration is 30–45 minutes. R1 and R3 remain available under the decision matrix. R2 is emergency-only and may cause data loss.

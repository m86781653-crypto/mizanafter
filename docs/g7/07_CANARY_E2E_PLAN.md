# Canary E2E Plan — Staging Pre-Deployment

## Environment

- A staging Supabase project separate from production.
- Schema parity verified with `supabase db diff` against the approved schema snapshot or equivalent isolated baseline.
- Two PMs and two OMs, matching the production baseline roles.

## Full-stack test scenario

### Setup

1. Create active tenants A and B and a project in each.
2. Create PM_A and OM_A in tenant A, and PM_B and OM_B in tenant B.
3. Confirm M1, M2 and M3 are applied in staging.

### Scenario 1 — PM_A creates and assigns

1. Log in as PM_A and create WO-001 in project A using the UI.
2. Open the assignment modal. Select OM_A, set a scheduled date and click «اعتماد التخصيص».
3. Verify that the modal closes and the reloaded work order shows OM_A, the correct UUID and name, and status `in_progress`.

### Scenario 2 — OM_A executes

1. Log in as OM_A and record execution of WO-001.
2. Verify status `completed`, a populated `completed_date`, and an audit event with action `WORK_ORDER_EXECUTED`.

### Scenario 3 — PM_A reads the report

1. Log in as PM_A and open Reports.
2. Verify that the report loads, contains the seven operational indicators and does not return `REPORT_ACCESS_FORBIDDEN`.

### Scenario 4 — OM_A is blocked from the report

1. Using OM_A's staging session, verify that the full report is unavailable in the UI and the governed full report RPC returns `REPORT_ACCESS_FORBIDDEN` (42501).
2. Confirm that the response contains no financial data.

### Scenario 5 — OM_A reads the dashboard

1. Open the operations dashboard as OM_A.
2. Compare the seven indicators with the PM_A report for the same project and period.
3. Confirm that the dashboard payload contains exactly seven keys and no financial fields.

### Scenario 6 — Cross-tenant isolation

1. Use PM_B's staging session to verify that assignment of the synthetic WO in project A is denied.
2. Expect `WORK_ORDER_ASSIGNEE_FORBIDDEN` or `WORK_ORDER_ASSIGN_FORBIDDEN` and verify the work order did not change.

### Scenario 7 — Browser-level verification

1. Launch Chromium and log in as PM_A against staging without mocks.
2. Complete the create, assign and verify flow.
3. Check for console errors and 5xx network responses.

## Pass criteria

All seven scenarios must pass. Record each result and its evidence before requesting Deployment Approval.

## Cleanup

Reset the disposable staging environment or remove only the designated staging test fixtures using the approved cleanup procedure.

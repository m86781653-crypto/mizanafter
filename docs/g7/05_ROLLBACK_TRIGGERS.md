# Rollback Triggers — When to Execute R1 / R3 / R2

## Decision matrix

| Symptom | Response | Rationale |
|---|---|---|
| After M1: OM can still create a manual WO | Halt rollout, contain exposure and review R1 | R1 restores the same legacy authorization behavior |
| After M1: Fault trigger stops creating WOs | Evaluate R1 | M1 may break automation |
| After M1: Error rate above 2% on mizan_create_work_order | Evaluate R1 | Regression |
| After M2: Assign succeeds but assigned_user_id is NULL | Escalate under 02_R2_EMERGENCY_RUNBOOK | Possible data corruption |
| After M2: Error rate above 5% on mizan_assign_work_order | Investigate for 15 minutes, then escalate if unresolved | Assess impact and R2 eligibility |
| After M2: Cross-tenant assignment succeeds | Immediately freeze affected writes and open a security incident | Evaluate R2 only through the approval gate |
| After M3: OM can read operational_report | Halt rollout, contain exposure and review R3 | R3 restores the same legacy report access |
| After M3: PM cannot read operational_report | Evaluate R3 | M3 may break PM access |
| After M3: Report error rate above 10% | Evaluate R3 | Regression |
| After M3: P13 report output differs from pre-M3 | Evaluate R3 | Semantic regression |
| After deploy: RLS fails on maintenance_work_orders | Immediately contain and open a security incident | Assess policy and grant state independently of R2 |

## Time budget

- M1: identify within 15 minutes, then decide whether to authorize R1.
- M2: identify within 30 minutes, then assess R2 against the emergency criteria.
- M3: identify within 15 minutes, then decide whether to authorize R3.

## Escalation

- On-call engineer → Platform Admin (5 minutes) → Owner (10 minutes) → recorded decision.
- R2 requires the written approvals and backup criteria in 02_R2_EMERGENCY_RUNBOOK.

## Post-rollback

- Document root cause.
- Add the root cause to G8 planning before retry.
- A retry within 48 hours requires explicit G8 approval.

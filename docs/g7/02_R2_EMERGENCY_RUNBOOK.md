# R2 Emergency Runbook (DATA LOSS — OWNER APPROVAL REQUIRED)

## When to authorize R2

R2 may be executed only when all of the following are true:

- [ ] M2 has been applied to production.
- [ ] A verified backup exists (03_BACKUP_STRATEGY).
- [ ] UUID assignment is causing verified data corruption or a business-critical workflow is broken.
- [ ] R1 and R3 have been ruled out for the incident.
- [ ] The Owner and Platform Admin have explicitly approved in writing.
- [ ] The maintenance window has been announced.

## When R2 must stay inactive

- Backup or restore verification is missing.
- A UI-only issue can be handled without dropping the relationship.
- The system is in peak hours or affected PMs and OMs have yet to be notified.
- There is no verified incident that meets the authorization criteria.

## Authorized executors

- Owner (primary).
- Platform Admin (secondary), with the Owner's written approval on record.

## Execution steps

1. Announce emergency maintenance using 06_COMMUNICATION_PLAN.
2. Verify that the backup is restorable.
3. Stop affected writes. Preserve and verify UUID assignee relationships. Assess dependencies and coordinate the frontend rollback.
4. Open `supabase/rollbacks/R2_ops_fix_02.sql` and retain the checked-in file fully commented.
5. In a temporary execution copy, preserve the warning as a comment and activate only the SQL from `BEGIN;` through `COMMIT;`.
6. Execute the single transaction with stop-on-error enabled.
7. Verify the resulting catalog and text signature using the read-only queries below.
8. If execution fails, stop. Verify the transaction outcome before invoking the approved recovery plan. Any restore requires explicit authorization.
9. Announce the verified result and disclose any confirmed data loss.

## Verification queries after R2

```sql
-- Expect no rows.
SELECT column_name
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'maintenance_work_orders'
  AND column_name = 'assigned_user_id';

-- Expect the text signature and NULL for the UUID signature and index.
SELECT to_regprocedure('public.mizan_assign_work_order(uuid,text,date)') AS text_signature,
       to_regprocedure('public.mizan_assign_work_order(uuid,uuid,date)') AS uuid_signature,
       to_regclass('public.idx_mwo_assigned_user') AS uuid_index;
```

## If R2 fails after starting

PostgreSQL rolls back the failed transaction. Keep the transaction intact and verify whether it committed if the connection failed. Any retry needs root cause analysis and a fresh approval.

## Post-R2 actions

- Verify against the backup.
- Record the execution timestamp, approvers, and outcome in the evidence log.
- Complete root cause analysis before considering another deployment.

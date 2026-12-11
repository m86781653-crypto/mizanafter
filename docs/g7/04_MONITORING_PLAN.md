# Monitoring Plan — Based on EVID-OPS-428 Greenfield Baseline

## Baseline (from EVID-OPS-428)

- Affected RPC calls over the prior 30 days: unverified because `track_functions=none`.
- Work orders: 0.
- Active PMs: 2. Active OMs: 2.
- Active tenants: 3.
- Active projects: 3, including one in an archived tenant (OBS-02).

## Greenfield monitoring expectation

Use zero calls as a planning assumption. Investigate the first unexpected error in the workflow. Confirm whether every successful non-canary call is expected user activity.

## Metrics to watch (72 hours after deployment)

| Metric | Source | Threshold | Action |
|---|---|---|---|
| mizan_create_work_order errors | Supabase logs | Any 5xx | Investigate |
| mizan_create_work_order calls | Supabase logs | Above canary-only traffic | Verify real user activity |
| mizan_assign_work_order errors | Supabase logs | Any 5xx | Investigate |
| mizan_assign_work_order calls | Supabase logs | Above canary-only traffic | Verify real user activity |
| mizan_record_work_order_execution errors | Supabase logs | Any 5xx | Investigate |
| mizan_operational_report errors | Supabase logs | Any 5xx | Investigate |
| mizan_operations_dashboard errors | Supabase logs | Any 5xx | Investigate |
| WORK_ORDER_ASSIGNMENT_RPC_REQUIRED | App logs | Above 0 | Verify create requests omit text assignment |
| WORK_ORDER_TEXT_ASSIGNMENT_DISABLED | App logs | Above 0 | Check for cached clients |
| REPORT_ACCESS_FORBIDDEN (OM) | Supabase logs | All attempted full report calls | Expected denial |
| Audit events | Authorized DB read | Compare with baseline | Verify recorded activity |

## Alternate baseline source (audit table)

```sql
SELECT action, count(*) AS events, max(created_at) AS last_event
FROM public.audit_logs
WHERE created_at >= now() - interval '1 hour'
GROUP BY action
ORDER BY action;
```

Audit counts cover recorded events. Use Supabase logs for rejected calls and coverage of the other RPCs.

## Alert setup

- Automated email to the Owner for each 5xx and escalation after more than five consecutive 5xx on a listed RPC.
- The Owner sends deployment milestone updates manually in WhatsApp.
- See [dashboard setup](04a_MONITORING_DASHBOARDS_CONFIG.md) and [alert routing](04b_ALERTS_CONFIG.md).

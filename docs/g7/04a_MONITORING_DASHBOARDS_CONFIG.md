# G7 Monitoring Dashboards

**Observation window:** from the start of maintenance through T+72h. Open the Supabase project only during an authorized rehearsal or monitoring window. The queries below are read-only.

In **Logs Explorer → API Gateway**, inspect a known staging RPC request to verify the field shape. Save the two gateway queries below if Saved Queries is available. In **SQL Editor**, save the two PostgreSQL queries as snippets. Run each on staging and retain the result and timestamp before marking monitoring live.

## 1. RPC errors by function

**Filter:** API Gateway logs for the six exact RPC routes below. Start at one hour and extend to 72 hours as needed. Count 5xx separately from caller denials.

```sql
-- Supabase Logs Explorer SQL (BigQuery dialect).
SELECT
  SPLIT(req.path, '/')[SAFE_OFFSET(4)] AS rpc,
  COUNT(*) AS requests,
  COUNTIF(res.status_code BETWEEN 500 AND 599) AS errors_5xx,
  COUNTIF(res.status_code BETWEEN 400 AND 499) AS responses_4xx
FROM edge_logs AS e
CROSS JOIN UNNEST(e.metadata) AS m
CROSS JOIN UNNEST(m.request) AS req
CROSS JOIN UNNEST(m.response) AS res
WHERE e.timestamp >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
  AND REGEXP_CONTAINS(req.path, r'^/rest/v1/rpc/mizan_(create_work_order|create_targeted_work_order|assign_work_order|record_work_order_execution|operational_report|operations_dashboard)$')
GROUP BY rpc
ORDER BY errors_5xx DESC, rpc;
```

**Read it:** investigate any 5xx. Expected authorization denials may contribute to 4xx. A missing row means no matching request was observed during the window.

## 2. RPC latency (p50, p95, p99)

**Filter:** the same exact routes and time window, successful responses only. Confirm on a known staging request that `response.origin_time` is present and measured in milliseconds. If absent or a different field is used, leave the dashboard pending until the correct gateway duration is mapped.

```sql
-- Supabase Logs Explorer SQL (BigQuery dialect).
WITH samples AS (
  SELECT
    SPLIT(req.path, '/')[SAFE_OFFSET(4)] AS rpc,
    SAFE_CAST(JSON_VALUE(TO_JSON_STRING(res), '$.origin_time') AS FLOAT64) AS ms
  FROM edge_logs AS e
  CROSS JOIN UNNEST(e.metadata) AS m
  CROSS JOIN UNNEST(m.request) AS req
  CROSS JOIN UNNEST(m.response) AS res
  WHERE e.timestamp >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
    AND res.status_code BETWEEN 200 AND 299
    AND REGEXP_CONTAINS(req.path, r'^/rest/v1/rpc/mizan_(create_work_order|create_targeted_work_order|assign_work_order|record_work_order_execution|operational_report|operations_dashboard)$')
)
SELECT rpc, COUNT(*) AS successful_requests, COUNT(ms) AS timed_requests,
  APPROX_QUANTILES(ms, 100)[SAFE_OFFSET(50)] AS p50_ms,
  APPROX_QUANTILES(ms, 100)[SAFE_OFFSET(95)] AS p95_ms,
  APPROX_QUANTILES(ms, 100)[SAFE_OFFSET(99)] AS p99_ms
FROM samples
GROUP BY rpc
ORDER BY rpc;
```

**Read it:** p50 is the middle response, p95 and p99 show the slow tail. Review the sample count before interpreting percentile changes. A null percentile means no timing samples.

## 3. Work order status distribution

**Filter:** current status across the approved observation scope. For one project, add `WHERE project_id = '<approved-project-uuid>'::uuid` before `GROUP BY`. Run with an authorized operator account.

```sql
SELECT status, count(*) AS work_orders
FROM public.maintenance_work_orders
GROUP BY status
ORDER BY status;
```

**Read it:** compare with the zero-work-order baseline and the expected canary lifecycle. Check for a sustained increase in open or in-progress orders. No rows means no visible work orders.

## 4. Active database sessions

**Filter:** PostgreSQL client backends in the current database. Show active and idle-in-transaction work, without query text or client IPs.

```sql
SELECT application_name, state, wait_event_type, count(*) AS sessions
FROM pg_catalog.pg_stat_activity
WHERE datname = current_database()
  AND backend_type = 'client backend'
  AND pid <> pg_backend_pid()
  AND state IN ('active', 'idle in transaction', 'idle in transaction (aborted)')
GROUP BY application_name, state, wait_event_type
ORDER BY sessions DESC, application_name;
```

**Read it:** investigate lock waits and idle transactions before applying a migration. These are database sessions, including pooled connections. Also check affected-user activity through gateway logs and the agreed write freeze.

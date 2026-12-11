-- Post-Deployment Verification — OPS-ROLE-UNIFIED-FIX-DESIGN-01 v2.2
-- Run after M3a, during the separately authorized deployment. This script is read-only.
-- Interpret results alongside V1–V3 and the separately captured P13/P14 evidence.

BEGIN READ ONLY;

-- Q0: Migration records on production.
-- Expected: 4 rows (all OPS migrations applied).
-- Some Supabase ledgers do not expose installed_on. Show NULL in that case.
SELECT m.version, m.name, to_jsonb(m)->>'installed_on' AS installed_on
FROM supabase_migrations.schema_migrations AS m
WHERE m.name IN (
  'ops_fix_01_manual_work_order_authorization',
  'ops_fix_02_work_order_assignee_identity',
  'ops_fix_05_operational_report_authorization',
  'ops_fix_05a_metrics_error_priority'
)
ORDER BY m.version;

-- Q1: Exact function identities and catalog checks for the authorization changes.
WITH expected(label, signature, expected_body_marker) AS (
  VALUES
    ('M1', 'public.mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid)', 'WORK_ORDER_CREATE_FORBIDDEN_MANUAL'),
    ('M2-new', 'public.mizan_assign_work_order(uuid,uuid,date)', 'WORK_ORDER_ASSIGNEE_FORBIDDEN'),
    ('M2-old-disabled', 'public.mizan_assign_work_order(uuid,text,date)', 'WORK_ORDER_TEXT_ASSIGNMENT_DISABLED'),
    ('M3-report', 'public.mizan_operational_report(uuid,date,date)', 'REPORT_ACCESS_FORBIDDEN'),
    ('M3-helper', 'private._mizan_operational_metrics(uuid,date,date)', 'OPERATIONS_METRICS_FORBIDDEN')
)
SELECT expected.label,
       expected.signature,
       p.oid IS NOT NULL AS present,
       coalesce(strpos(p.prosrc, expected.expected_body_marker) > 0, false) AS definition_marker_present
FROM expected
LEFT JOIN pg_catalog.pg_proc p ON p.oid = to_regprocedure(expected.signature)
ORDER BY expected.label;

-- Q2: Column, foreign key and index.
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'maintenance_work_orders'
  AND column_name = 'assigned_user_id';

SELECT pg_get_constraintdef(c.oid) AS foreign_key
FROM pg_catalog.pg_constraint c
JOIN pg_catalog.pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = ANY(c.conkey)
WHERE c.conrelid = 'public.maintenance_work_orders'::regclass
  AND c.contype = 'f' AND a.attname = 'assigned_user_id';

SELECT indexname, indexdef
FROM pg_catalog.pg_indexes
WHERE schemaname = 'public' AND tablename = 'maintenance_work_orders'
  AND indexname = 'idx_mwo_assigned_user';

-- Q3: Post-deployment work order count. The pre-M2 zero assertion is recorded separately.
SELECT count(*) AS total_wos FROM public.maintenance_work_orders;

-- Q4: Function privileges.
SELECT
  has_function_privilege('authenticated', 'public.mizan_assign_work_order(uuid,uuid,date)', 'EXECUTE') AS auth_can_assign,
  has_function_privilege('anon', 'public.mizan_assign_work_order(uuid,uuid,date)', 'EXECUTE') AS anon_can_assign,
  has_function_privilege('authenticated', 'public.mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid)', 'EXECUTE') AS auth_can_create;

-- Q5: Effective table and column privileges, including grants inherited from PUBLIC.
SELECT
  has_table_privilege('authenticated', 'public.maintenance_work_orders', 'SELECT') AS auth_can_select,
  (has_table_privilege('authenticated', 'public.maintenance_work_orders', 'INSERT,UPDATE,DELETE,TRUNCATE')
   OR has_any_column_privilege('authenticated', 'public.maintenance_work_orders', 'INSERT,UPDATE')) AS auth_can_write,
  (has_table_privilege('anon', 'public.maintenance_work_orders', 'INSERT,UPDATE,DELETE,TRUNCATE')
   OR has_any_column_privilege('anon', 'public.maintenance_work_orders', 'INSERT,UPDATE')) AS anon_can_write;

-- Q6: RLS enabled.
SELECT relname, relrowsecurity
FROM pg_catalog.pg_class
WHERE oid = 'public.maintenance_work_orders'::regclass;

-- Q7: Audit events by action in the last 24 hours.
SELECT action, count(*) AS events, max(created_at) AS last_event
FROM public.audit_logs
WHERE created_at >= now() - interval '24 hours'
GROUP BY action
ORDER BY action;

COMMIT;

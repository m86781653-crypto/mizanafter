-- PACK-01 local catalog audit
-- READ-ONLY SELECTs ONLY. Run only against the disposable local Supabase database.
-- DRAFT — NOT APPLIED. No production/remote connection.

\echo '4.1 invoice helper identity, owner, SECURITY DEFINER, settings and effective EXECUTE'
SELECT
  p.oid::regprocedure AS function_identity,
  n.nspname AS schema_name,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  p.proacl AS explicit_acl,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') AS service_role_can_execute,
  has_function_privilege('postgres', p.oid, 'EXECUTE') AS postgres_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading'
ORDER BY p.oid;

\echo '4.2 expanded explicit/default ACL, including PUBLIC'
SELECT
  p.oid::regprocedure AS function_identity,
  CASE WHEN x.grantee = 0 THEN 'PUBLIC'
       ELSE pg_get_userbyid(x.grantee) END AS grantee,
  x.privilege_type,
  x.is_grantable
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
CROSS JOIN LATERAL aclexplode(
  COALESCE(p.proacl, acldefault('f', p.proowner))
) AS x
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading'
ORDER BY p.oid, grantee, x.privilege_type;

\echo '4.3 private schema USAGE'
SELECT
  has_schema_privilege('anon', 'private', 'USAGE') AS anon_private_usage,
  has_schema_privilege('authenticated', 'private', 'USAGE') AS authenticated_private_usage,
  has_schema_privilege('service_role', 'private', 'USAGE') AS service_role_private_usage,
  has_schema_privilege('postgres', 'private', 'USAGE') AS postgres_private_usage;

\echo '4.3b role membership'
SELECT
  member.rolname AS member_role,
  parent.rolname AS granted_role,
  m.admin_option
FROM pg_auth_members m
JOIN pg_roles member ON member.oid = m.member
JOIN pg_roles parent ON parent.oid = m.roleid
WHERE member.rolname IN ('anon','authenticated','service_role','postgres')
   OR parent.rolname IN ('anon','authenticated','service_role','postgres')
ORDER BY member_role, granted_role;

\echo '4.4 helper definitions and stored function text references'
SELECT
  n.nspname AS schema_name,
  p.oid::regprocedure AS function_identity,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  l.lanname AS language,
  pg_get_functiondef(p.oid) AS definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
JOIN pg_language l ON l.oid = p.prolang
WHERE p.prokind IN ('f','p')
  AND (
    pg_get_functiondef(p.oid) ILIKE '%mizan_issue_invoice_for_reading%'
    OR (n.nspname = 'private' AND p.proname = 'mizan_issue_invoice_for_reading')
  )
ORDER BY p.oid;

\echo '4.5 trigger inventory and exact definitions on MRX/billing tables'
SELECT
  n.nspname AS table_schema,
  c.relname AS table_name,
  t.tgname AS trigger_name,
  t.tgenabled AS enabled_state,
  pg_get_triggerdef(t.oid, true) AS trigger_definition,
  pn.nspname AS function_schema,
  p.oid::regprocedure AS trigger_function,
  pg_get_userbyid(p.proowner) AS function_owner,
  p.prosecdef AS function_security_definer,
  p.proconfig AS function_settings
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
JOIN pg_namespace pn ON pn.oid = p.pronamespace
WHERE NOT t.tgisinternal
  AND n.nspname = 'public'
  AND c.relname IN ('meter_readings','invoices','meters')
ORDER BY c.relname, t.tgname;

\echo '4.6 trigger function definitions mentioning baseline/invoice linkage'
SELECT DISTINCT
  tn.nspname AS table_schema,
  tc.relname AS table_name,
  t.tgname AS trigger_name,
  p.oid::regprocedure AS trigger_function,
  pg_get_functiondef(p.oid) AS trigger_function_definition
FROM pg_trigger t
JOIN pg_class tc ON tc.oid = t.tgrelid
JOIN pg_namespace tn ON tn.oid = tc.relnamespace
JOIN pg_proc p ON p.oid = t.tgfoid
WHERE NOT t.tgisinternal
  AND (
    pg_get_functiondef(p.oid) ILIKE '%last_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%mizan_issue_invoice_for_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%source_reading_id%'
  )
ORDER BY tn.nspname, tc.relname, t.tgname;

\echo '4.6b catalog dependencies referencing the invoice helper'
SELECT
  d.classid::regclass AS dependent_catalog,
  d.objid,
  d.refclassid::regclass AS referenced_catalog,
  d.refobjid,
  d.deptype
FROM pg_depend d
WHERE d.refobjid IN (
  SELECT p.oid
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'private'
    AND p.proname = 'mizan_issue_invoice_for_reading'
);

\echo '4.7 candidate meter baseline writers'
SELECT
  n.nspname AS schema_name,
  p.oid::regprocedure AS function_identity,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  pg_get_functiondef(p.oid) AS definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.prokind = 'f'
  AND (
    pg_get_functiondef(p.oid) ILIKE '%last_reading%'
    OR pg_get_functiondef(p.oid) ILIKE '%last_reading_date%'
  )
ORDER BY p.oid;

\echo '4.8 relevant columns'
SELECT
  table_schema, table_name, column_name, data_type, is_nullable
FROM information_schema.columns
WHERE (table_schema, table_name) IN
      (('public','meter_readings'),('public','meters'),('public','invoices'))
ORDER BY table_name, ordinal_position;

\echo '4.8b indexes'
SELECT
  schemaname, tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('meter_readings','meters','invoices')
ORDER BY tablename, indexname;

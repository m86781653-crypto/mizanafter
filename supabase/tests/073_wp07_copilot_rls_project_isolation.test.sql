BEGIN;
SELECT plan(18);

-- Every table read by the Copilot Edge Function must enforce RLS and expose
-- an authenticated SELECT policy. This is catalog-level coverage, not a
-- substitute for the behavioral Project A / Project B checks below.
SELECT is(
  (SELECT count(*)::integer
   FROM pg_class c
   JOIN pg_namespace n ON n.oid=c.relnamespace
   WHERE n.nspname='public'
     AND c.relname IN (
       'profiles','projects','tenants','customers','meters','faults',
       'service_interruptions','meter_readings','wells','invoices',
       'payments','pump_operation_cycles'
     )
     AND c.relkind IN ('r','p')
     AND c.relrowsecurity),
  12,
  'all twelve Copilot actor, project, and data source tables have RLS enabled'
);

SELECT 'COPILOT_RLS_MISSING_AUTH_SELECT' AS diagnostic, source.table_name
FROM (VALUES
  ('profiles'),('projects'),('tenants'),('customers'),('meters'),('faults'),
  ('service_interruptions'),('meter_readings'),('wells'),('invoices'),
  ('payments'),('pump_operation_cycles')
) AS source(table_name)
WHERE NOT EXISTS (
  SELECT 1 FROM pg_policies p
  WHERE p.schemaname='public'
    AND p.tablename=source.table_name
    AND p.roles @> ARRAY['authenticated']::name[]
    AND p.cmd IN ('SELECT','ALL')
);

SELECT is(
  (SELECT count(DISTINCT tablename)::integer
   FROM pg_policies
   WHERE schemaname='public'
     AND tablename IN (
       'profiles','projects','tenants','customers','meters','faults',
       'service_interruptions','meter_readings','wells','invoices',
       'payments','pump_operation_cycles'
     )
     AND roles @> ARRAY['authenticated']::name[]
     AND cmd IN ('SELECT','ALL')),
  12,
  'all Copilot source tables have an authenticated SELECT policy'
);

SELECT is(
  (SELECT count(*)::integer
   FROM pg_policies
   WHERE schemaname='public'
     AND tablename IN (
       'profiles','projects','tenants','customers','meters','faults',
       'service_interruptions','meter_readings','wells','invoices',
       'payments','pump_operation_cycles'
     )
     AND roles && ARRAY['anon','public']::name[]),
  0,
  'Copilot source tables expose no anon or PUBLIC policies'
);

SELECT ok(
  (SELECT NOT prosecdef
   FROM pg_proc
   WHERE oid='public.mizan_operational_report(uuid,date,date)'::regprocedure),
  'Copilot operational report executes as SECURITY INVOKER'
);

SELECT ok(
  position('auth.uid() is null' IN lower(pg_get_functiondef(
    'public.mizan_operational_report(uuid,date,date)'::regprocedure
  ))) > 0,
  'Copilot operational report requires an authenticated actor'
);

SELECT ok(
  position('project_id=p_project_id' IN
    regexp_replace(lower(pg_get_functiondef(
      'public.mizan_operational_report(uuid,date,date)'::regprocedure
    )), '[[:space:]]', '', 'g')) > 0,
  'Copilot operational report scopes each source aggregation to its requested project'
);

SELECT is(
  has_function_privilege('authenticated','public.mizan_operational_report(uuid,date,date)','EXECUTE'),
  true,
  'authenticated users can invoke the RLS-invoker operational report'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) acl
    JOIN pg_roles r ON r.oid=acl.grantee
    WHERE p.oid='public.mizan_operational_report(uuid,date,date)'::regprocedure
      AND r.rolname='service_role'
      AND acl.privilege_type='EXECUTE'
  ),
  'operational report has no explicit service_role EXECUTE grant'
);

SELECT ok(
  (SELECT prosecdef
   FROM pg_proc
   WHERE oid='public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text)'::regprocedure)
  AND position('auth.uid() is null' IN lower(pg_get_functiondef(
    'public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text)'::regprocedure
  ))) > 0
  AND position('mizan_can_access_project' IN pg_get_functiondef(
    'public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text)'::regprocedure
  )) > 0,
  'AI audit SECURITY DEFINER RPC enforces authenticated identity and project access'
);

SELECT is(
  has_function_privilege('authenticated','public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text)','EXECUTE'),
  true,
  'authenticated users can use the governed AI audit RPC'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_proc p CROSS JOIN LATERAL aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) acl
    JOIN pg_roles r ON r.oid=acl.grantee
    WHERE p.oid='public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text)'::regprocedure
      AND r.rolname='service_role'
      AND acl.privilege_type='EXECUTE'
  ),
  'AI audit RPC has no explicit service_role EXECUTE grant'
);

SELECT is(
  has_table_privilege('authenticated','public.ai_logs','INSERT'),
  false,
  'authenticated Copilot callers cannot bypass the governed audit RPC with direct table INSERT'
);

-- Two independent child tenants/projects and authenticated project managers.
-- All fixture rows are rolled back; no service_role identity is used.
INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000901','WP07 Parent','WP07 Parent','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000000902','WP07 Tenant A','WP07 Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000000901'),
 ('00000000-0000-4000-8000-000000000903','WP07 Tenant B','WP07 Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000000901');

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES
 ('00000000-0000-4000-8000-000000000911','WP07 Project A','00000000-0000-4000-8000-000000000902','active'),
 ('00000000-0000-4000-8000-000000000912','WP07 Project B','00000000-0000-4000-8000-000000000903','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000921','authenticated','authenticated','wp07-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000922','authenticated','authenticated','wp07-b@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id,project_id)
VALUES
 ('00000000-0000-4000-8000-000000000921','wp07-a@test.invalid','WP07 Project A User','project_manager',false,'00000000-0000-4000-8000-000000000902','00000000-0000-4000-8000-000000000911'),
 ('00000000-0000-4000-8000-000000000922','wp07-b@test.invalid','WP07 Project B User','project_manager',false,'00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000912');

INSERT INTO public.customers (id,project_id,customer_number,name_ar)
VALUES
 ('00000000-0000-4000-8000-000000000931','00000000-0000-4000-8000-000000000911','WP07-CUST-A','WP07 Customer A'),
 ('00000000-0000-4000-8000-000000000932','00000000-0000-4000-8000-000000000912','WP07-CUST-B','WP07 Customer B');

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000921',true);

SELECT ok(
  private.mizan_can_access_project('00000000-0000-4000-8000-000000000911'::uuid),
  'Project A user is authorized for Project A'
);
SELECT ok(
  NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000000912'::uuid),
  'Project A user is not authorized for Project B'
);
SELECT is(
  (SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000931'),
  1,
  'Project A Copilot source query can see Project A customer context'
);
SELECT is(
  (SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000932'),
  0,
  'Project A Copilot source query cannot see Project B customer context'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000922',true);
SELECT is(
  (SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000932'),
  1,
  'Project B Copilot source query can see Project B customer context'
);
SELECT is(
  (SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000931'),
  0,
  'Project B Copilot source query cannot see Project A customer context'
);

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

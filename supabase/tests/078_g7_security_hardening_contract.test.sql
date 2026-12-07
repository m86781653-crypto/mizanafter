BEGIN;
SELECT plan(11);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(p.proacl) acl
    WHERE p.oid = 'public.mizan_before_auth_user_created(jsonb)'::regprocedure
      AND acl.grantee = 'supabase_auth_admin'::regrole AND acl.privilege_type = 'EXECUTE'
  ) AND has_function_privilege('supabase_auth_admin','public.mizan_before_auth_user_created(jsonb)','EXECUTE'),
  'Auth Hook has an explicit and effective Auth admin grant'
);
SELECT ok(
  NOT has_function_privilege('anon','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
  AND NOT has_function_privilege('authenticated','public.mizan_before_auth_user_created(jsonb)','EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) acl
    WHERE p.oid = 'public.mizan_before_auth_user_created(jsonb)'::regprocedure
      AND acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
  ), 'Auth Hook is not executable by PUBLIC or client roles'
);

CREATE TEMP TABLE g7_provisioning AS
SELECT * FROM pg_proc WHERE oid =
  'public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,jsonb)'::regprocedure;
SELECT ok(has_function_privilege('authenticated',(SELECT oid FROM g7_provisioning),'EXECUTE'),
  'authenticated keeps the governed nine-argument provisioning entry point');
SELECT ok(
  NOT has_function_privilege('anon',(SELECT oid FROM g7_provisioning),'EXECUTE')
  AND NOT has_function_privilege('service_role',(SELECT oid FROM g7_provisioning),'EXECUTE')
  AND NOT EXISTS (
    SELECT 1 FROM g7_provisioning p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) acl
    WHERE acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
  ), 'PUBLIC, anon and service_role cannot execute the nine-argument overload'
);

SELECT is((SELECT count(DISTINCT table_name) FROM private.a3_compatibility_policy_backup WHERE applied),
  19::bigint, 'A3 installed snapshot includes all 19 governed tables');
SELECT ok(NOT EXISTS (
  WITH installed AS (
    SELECT table_name,policy_name,command,permissive,roles,using_expr,check_expr
    FROM private.a3_compatibility_policy_backup WHERE applied
  ), live AS (
    SELECT tablename,policyname,cmd,permissive,roles,qual,with_check
    FROM pg_policies WHERE schemaname = 'public' AND tablename IN (SELECT table_name FROM installed)
  )
  (SELECT * FROM installed EXCEPT SELECT * FROM live)
  UNION ALL
  (SELECT * FROM live EXCEPT SELECT * FROM installed)
), 'A3 policy count and full definitions equal the installed catalog snapshot');
SELECT is((SELECT array_agg(policyname::text ORDER BY policyname)
  FROM pg_policies WHERE schemaname='public' AND tablename='field_tasks'),
  ARRAY['del_ftasks','ins_ftasks','sel_ftasks','upd_ftasks'], 'WP-05 policy identities remain intact');
SELECT ok(
  (SELECT count(*) FROM public.mizan_role_permissions WHERE (role_code,permission_code) IN
      (('collection_officer','collection.record'),('project_manager','collection.approve'))) = 2
  AND NOT EXISTS (SELECT 1 FROM public.mizan_role_permissions WHERE (role_code,permission_code) IN
      (('collection_officer','collection.approve'),('project_manager','collection.record'))),
  'WP-06 maker-checker mapping is preserved');
SELECT ok(EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='tenants'
  AND policyname='sel_tenants_copilot_scope' AND cmd='SELECT' AND roles=ARRAY['authenticated']::name[]),
  'WP-07 Copilot tenant policy remains scoped to authenticated SELECT');
SELECT is(
  (SELECT count(DISTINCT tablename) FROM pg_publication_tables WHERE pubname='supabase_realtime'
    AND schemaname='public' AND tablename IN ('meter_readings','invoices','payments')),
  3::bigint, 'project Realtime subscriptions target published tables');

SET LOCAL ROLE authenticated;
SELECT lives_ok(
  'SELECT project_id, period_date, production_m3, recorded_consumption_m3, unaccounted_gap_m3
   FROM public.mizan_water_balance ORDER BY period_date DESC LIMIT 1',
  'the five-column client projection works with authenticated API privileges'
);
RESET ROLE;

SELECT * FROM finish();
ROLLBACK;

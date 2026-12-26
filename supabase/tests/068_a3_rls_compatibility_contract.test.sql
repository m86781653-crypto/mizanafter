BEGIN;
SELECT plan(24);

CREATE TEMP TABLE expected_project_reads(table_name text, permission text) ON COMMIT DROP;
INSERT INTO expected_project_reads VALUES
 ('assets','governance.portfolio.read'),('kpi_snapshots','governance.portfolio.read'),
 ('pumps','governance.portfolio.read'),('tanks','governance.portfolio.read'),('wells','governance.portfolio.read'),
 ('faults','governance.control.read'),('maintenance_work_orders','governance.control.read'),
 ('customers',NULL),('invoices',NULL),('meter_readings',NULL),('meters',NULL),
 ('notifications',NULL),('payments',NULL),('tariffs',NULL);

SELECT is((SELECT count(*) FROM expected_project_reads e JOIN pg_policies p ON p.tablename=e.table_name
  WHERE schemaname='public' AND cmd='SELECT' AND permissive='PERMISSIVE'
    AND roles=ARRAY['authenticated']::name[]
    AND qual ~ 'mizan_can_access_project\(project_id\)'
    AND qual ~ 'SELECT private.mizan_user_role\('
    AND qual ~ 'SELECT private.mizan_has_permission\(''project.read'''
    AND qual ~ '<> ''central_governance'''
    AND (e.permission IS NULL OR position(quote_literal(e.permission) IN qual) > 0)
),14::bigint,'all fourteen SELECT policies enforce project scope and cached role/permission gates');

SELECT ok(NOT EXISTS (
  SELECT 1 FROM pg_policies WHERE schemaname='public' AND permissive='PERMISSIVE'
  AND tablename IN (SELECT table_name FROM expected_project_reads UNION ALL
                    VALUES ('tariff_tiers'),('audit_logs'),('ai_logs'),('projects'),('water_production_meters'))
  GROUP BY tablename,cmd HAVING count(*) > 1 OR cmd='ALL'
),'no targeted permissive policy overlaps an operation');

SELECT ok(EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public'
  AND tablename='water_production_meters' AND cmd='SELECT' AND roles=ARRAY['authenticated']::name[]
  AND qual ~ 'mizan_can_access_project\(project_id\)' AND qual ~ '<> ''central_governance'''
  AND qual ~ 'SELECT private.mizan_has_permission\(''project.read'''
  AND qual ~ 'SELECT private.mizan_has_permission\(''water.production.read'''
  AND qual ~ ' OR '
), 'production meter SELECT excludes governance and requires one operational permission and project scope');

SELECT ok(EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='tariff_tiers'
  AND cmd='SELECT' AND qual ~ 'mizan_can_access_project' AND qual ~ 'project.read'
  AND qual ~ '<> ''central_governance'''), 'tariff tier SELECT is project scoped and excludes central governance');
SELECT ok(EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='tariff_tiers'
  AND cmd='UPDATE' AND qual ~ 'mizan_can_write_project' AND with_check ~ 'mizan_can_write_project'
  AND qual !~ 'mizan_can_access_project'), 'tariff tier UPDATE guards both sides with write authorization');

SELECT is((SELECT count(*) FROM pg_policies WHERE schemaname='public'
  AND (tablename,cmd) IN (('projects','DELETE'),('ai_logs','SELECT'))
  AND regexp_replace(qual,'[[:space:]]+',' ','g') ~ '^\( SELECT private.mizan_is_platform_admin\(\)( AS mizan_is_platform_admin)?\)$'
),2::bigint,'projects DELETE and AI logs SELECT use only the cached platform-admin predicate');
SELECT ok(NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers'
  AND cmd='DELETE' AND qual IS DISTINCT FROM 'false'), 'customer DELETE remains denied');

SELECT is((SELECT array_agg(policyname::text ORDER BY policyname) FROM pg_policies
  WHERE schemaname='public' AND tablename='field_tasks'),
  ARRAY['del_ftasks','ins_ftasks','sel_ftasks','upd_ftasks'],'WP-05 field task policies remain canonical');
SELECT ok(EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid='public.tariffs'::regclass
  AND conname='tariffs_fixed_fee_nonnegative' AND convalidated),'WP-05 tariff fixed-fee constraint remains validated');
SELECT is((SELECT count(*) FROM public.mizan_role_permissions WHERE
  (role_code, permission_code) IN (('collection_officer','collection.record'),('project_manager','collection.approve'))),
  2::bigint,'WP-06 preserves the two required maker-checker permissions');
SELECT is((SELECT count(*) FROM public.mizan_role_permissions WHERE
  (role_code, permission_code) IN (('collection_officer','collection.approve'),('project_manager','collection.record'))),
  0::bigint,'WP-06 never grants reversed maker-checker permissions');
SELECT ok(EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='tenants'
  AND policyname='sel_tenants_copilot_scope'),'WP-07 Copilot tenant visibility is preserved');
SELECT ok(to_regclass('private.mizan_email_reservations') IS NOT NULL
  AND to_regprocedure('public.mizan_before_auth_user_created(jsonb)') IS NOT NULL
  AND pg_get_functiondef('public.mizan_claim_subtenant_user_slot(text)'::regprocedure) ~ 'extensions.digest'
  AND pg_get_functiondef('public.mizan_claim_subtenant_user_slot(text)'::regprocedure) ~ 'USER_ALREADY_PROVISIONED',
  'email reservations, Auth preflight and existing claim protections remain');
SELECT ok((SELECT count(*) FROM pg_policies WHERE schemaname='public' AND tablename IN ('audit_logs','ai_logs')
  AND cmd='INSERT' AND with_check='false')=2 AND NOT EXISTS (
    SELECT 1 FROM unnest(ARRAY['public.audit_logs','public.ai_logs']) AS tab(name)
    CROSS JOIN unnest(ARRAY['anon','authenticated']) AS client(name)
    CROSS JOIN unnest(ARRAY['INSERT','UPDATE','DELETE']) AS op(name)
    WHERE has_table_privilege(client.name,tab.name,op.name)
      OR CASE WHEN op.name <> 'DELETE' THEN has_any_column_privilege(client.name,tab.name,op.name) ELSE false END
  ),'audit and AI writes remain fail-closed with no client table or column grants');

SELECT is((SELECT count(DISTINCT table_name) FROM private.a3_compatibility_policy_backup
  WHERE NOT applied),19::bigint,'rollback captures every governed table');

SELECT ok(EXISTS (
  SELECT 1 FROM private.a3_compatibility_policy_backup
  WHERE table_name = 'audit_logs' AND policy_name = 'ins_audit' AND applied
    AND command = 'INSERT' AND permissive = 'PERMISSIVE'
    AND roles = ARRAY['authenticated']::name[] AND using_expr IS NULL AND check_expr = 'false'
), 'rollback captures the fail-closed audit policy independently of the original state');

SELECT ok(NOT EXISTS (
  SELECT 1 FROM pg_policy p
  WHERE p.polrelid = 'public.tenants'::regclass AND p.polname = 'tenant_self_read'
    AND NOT (
      p.polcmd = 'r' AND p.polpermissive
      AND p.polroles = ARRAY['authenticated'::regrole::oid] AND p.polwithcheck IS NULL
      AND COALESCE(pg_get_expr(p.polqual, p.polrelid) IN (
        '(id = ( SELECT private.mizan_user_tenant_id() AS mizan_user_tenant_id))',
        '((id = ( SELECT private.mizan_user_tenant_id() AS mizan_user_tenant_id)) OR ((parent_tenant_id = ( SELECT private.mizan_user_tenant_id() AS mizan_user_tenant_id)) AND (tenant_type = ''sub_tenant''::text)) OR ( SELECT private.mizan_is_platform_admin() AS mizan_is_platform_admin))'
      ), false)
    )
),'tenant_self_read, when present, matches one approved baseline with authenticated SELECT only');

-- Historical 067 is protected. Verify successor coverage by table/operation
-- instead of pinning old policy names, as authorized by the A3 compatibility
-- migration 20261207180000:32-38,252-254,288-303.
WITH expected AS (
  SELECT tab, cmd FROM unnest(ARRAY['assets','kpi_snapshots','pumps','tanks','wells',
    'faults','maintenance_work_orders','customers','invoices','meter_readings',
    'meters','notifications','payments','tariffs','projects','tariff_tiers']) t(tab)
  CROSS JOIN unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) o(cmd)
  WHERE (tab,cmd) <> ('customers','DELETE')
  UNION ALL VALUES ('ai_logs','SELECT'),('ai_logs','INSERT'),
    ('audit_logs','SELECT'),('water_production_meters','SELECT')
)
SELECT is((SELECT count(*) FROM expected e WHERE
  (SELECT count(*) FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd=e.cmd AND p.permissive='PERMISSIVE')=1
  AND EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd=e.cmd AND p.permissive='PERMISSIVE'
    AND p.roles=ARRAY['authenticated']::name[])
  AND NOT EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd='ALL' AND p.permissive='PERMISSIVE')
),67::bigint,'Compatibility successor covers every required table operation once, authenticated only');

-- 067: old update policy names were an inventory diagnostic, not the
-- authority for whether all table-scoped updates have a write boundary.
WITH expected(tab) AS (SELECT unnest(ARRAY['assets','customers','faults','field_tasks',
 'invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters',
 'notifications','payments','pumps','tanks','tariff_tiers','tariffs','wells']))
SELECT is((SELECT count(*) FROM expected e WHERE
  (SELECT count(*) FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd='UPDATE' AND p.permissive='PERMISSIVE')=1
  AND EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd='UPDATE' AND p.permissive='PERMISSIVE'
    AND p.roles=ARRAY['authenticated']::name[]
    AND p.qual ~ 'mizan_can_write_project' AND p.with_check ~ 'mizan_can_write_project')
  AND NOT EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
    AND p.tablename=e.tab AND p.cmd='ALL' AND p.permissive='PERMISSIVE')
),16::bigint,'All historical table-scoped UPDATE surfaces retain both write predicates without relying on obsolete names');

SELECT ok(EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public'
 AND tablename='service_interruptions' AND policyname='mizan_service_interruptions_select'
 AND cmd='SELECT' AND roles=ARRAY['authenticated']::name[]
 AND qual='private.mizan_can_access_project(project_id)'),
 'Protected service-interruption scoped read remains present');

SELECT ok(EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='organizations'
 AND policyname='sel_orgs' AND cmd='SELECT' AND qual='true')
 AND EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='districts'
 AND policyname='sel_districts' AND cmd='SELECT' AND qual='true')
 AND EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='regions'
 AND policyname='sel_regions' AND cmd='SELECT' AND qual='true'),
 'Approved reference SELECT policies retain historical predicates');

SELECT ok(to_regprocedure('private.mizan_can_access_project(uuid)') IS NOT NULL
 AND to_regprocedure('private.mizan_can_write_project(uuid,text,text)') IS NOT NULL
 AND to_regprocedure('private.mizan_user_role()') IS NOT NULL
 AND to_regprocedure('private.mizan_has_permission(text)') IS NOT NULL
 AND to_regprocedure('private.mizan_is_platform_admin()') IS NOT NULL,
 'Five historical authorization helper signatures remain available');

SELECT ok(NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public'
 AND tablename='customers' AND policyname='del_customers'),
 'Historical out-of-scope customer-delete policy is not recreated');

-- Independently preserve the exact historical table/operation coverage,
-- which is not identical to the successor migration's required-operation set.
WITH expected(tab,cmd) AS (VALUES
 ('ai_logs','SELECT'),('assets','DELETE'),('assets','INSERT'),('assets','SELECT'),
 ('assets','UPDATE'),('audit_logs','SELECT'),('customers','INSERT'),('customers','SELECT'),
 ('customers','UPDATE'),('faults','DELETE'),('faults','INSERT'),('faults','SELECT'),
 ('faults','UPDATE'),('field_tasks','DELETE'),('field_tasks','INSERT'),('field_tasks','SELECT'),
 ('field_tasks','UPDATE'),('invoices','DELETE'),('invoices','INSERT'),('invoices','SELECT'),
 ('invoices','UPDATE'),('kpi_snapshots','DELETE'),('kpi_snapshots','INSERT'),('kpi_snapshots','SELECT'),
 ('kpi_snapshots','UPDATE'),('maintenance_work_orders','DELETE'),('maintenance_work_orders','INSERT'),('maintenance_work_orders','SELECT'),
 ('maintenance_work_orders','UPDATE'),('meter_readings','DELETE'),('meter_readings','INSERT'),('meter_readings','SELECT'),
 ('meter_readings','UPDATE'),('meters','DELETE'),('meters','INSERT'),('meters','SELECT'),
 ('meters','UPDATE'),('notifications','DELETE'),('notifications','INSERT'),('notifications','SELECT'),
 ('notifications','UPDATE'),('payments','DELETE'),('payments','INSERT'),('payments','SELECT'),
 ('payments','UPDATE'),('profiles','DELETE'),('projects','DELETE'),('pumps','DELETE'),
 ('pumps','INSERT'),('pumps','SELECT'),('pumps','UPDATE'),('tanks','DELETE'),
 ('tanks','INSERT'),('tanks','SELECT'),('tanks','UPDATE'),('tariff_tiers','DELETE'),
 ('tariff_tiers','INSERT'),('tariff_tiers','SELECT'),('tariff_tiers','UPDATE'),('tariffs','DELETE'),
 ('tariffs','INSERT'),('tariffs','SELECT'),('tariffs','UPDATE'),('wells','DELETE'),
 ('wells','INSERT'),('wells','SELECT'),('wells','UPDATE')
)
SELECT is((SELECT count(*) FROM expected e WHERE
  (SELECT count(*) FROM pg_policies p WHERE p.schemaname='public'
   AND p.tablename=e.tab AND p.cmd=e.cmd AND p.permissive='PERMISSIVE')=1
  AND EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
   AND p.tablename=e.tab AND p.cmd=e.cmd AND p.permissive='PERMISSIVE'
   AND p.roles=ARRAY['authenticated']::name[])
  AND NOT EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public'
   AND p.tablename=e.tab AND p.cmd='ALL' AND p.permissive='PERMISSIVE')
),67::bigint,'All 67 historical table-operation boundaries survive independently of policy names');

SELECT * FROM finish();
ROLLBACK;

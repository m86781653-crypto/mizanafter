-- CC-05: exercise authorization under authenticated RLS, then check lifecycle unfiltered.
BEGIN;
SELECT plan(18);

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('00000000-0000-4000-8000-00000000cc01','CC-05 Main','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-00000000cc02','CC-05 Child','sub_tenant','active','00000000-0000-4000-8000-00000000cc01');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
 ('00000000-0000-4000-8000-00000000cc03','CC-05 Project','00000000-0000-4000-8000-00000000cc02','active');
INSERT INTO public.assets(id,project_id,asset_code,name_ar) VALUES
 ('00000000-0000-4000-8000-00000000cc04','00000000-0000-4000-8000-00000000cc03',NULL,'CC-05 Asset');

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id,'authenticated','authenticated',id::text||'@example.invalid','{}'
FROM unnest(ARRAY['00000000-0000-4000-8000-00000000cc05','00000000-0000-4000-8000-00000000cc06',
                  '00000000-0000-4000-8000-00000000cc07']::uuid[]) AS u(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,t::uuid,p::uuid,id||'@example.invalid',false
FROM (VALUES
 ('00000000-0000-4000-8000-00000000cc05','platform_admin','00000000-0000-4000-8000-00000000cc01',NULL),
 ('00000000-0000-4000-8000-00000000cc06','project_manager','00000000-0000-4000-8000-00000000cc02','00000000-0000-4000-8000-00000000cc03'),
 ('00000000-0000-4000-8000-00000000cc07','operations_maintenance','00000000-0000-4000-8000-00000000cc02','00000000-0000-4000-8000-00000000cc03')
) AS u(id,r,t,p);

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-00000000cc06';
-- Use valid open and assigned orders to rule out missing-object and wrong-state errors.
SELECT set_config('cc05.open_id',(public.mizan_create_work_order(
  '00000000-0000-4000-8000-00000000cc03','CC-05 Open')).id::text,true);
SELECT set_config('cc05.assigned_id',(public.mizan_assign_work_order(
  (public.mizan_create_work_order('00000000-0000-4000-8000-00000000cc03','CC-05 Assigned')).id,
  '00000000-0000-4000-8000-00000000cc07'::uuid,NULL)).id::text,true);

SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-00000000cc05';
-- §3.6: a visible, active project must still reject operational writes.
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-00000000cc03'),
  'Admin fixture has project visibility before denial checks');
SELECT ok(NOT EXISTS (
  SELECT 1 FROM unnest(ARRAY['customers','meters','meter_readings','payments','invoices',
    'tariffs','tariff_tiers','faults','maintenance_work_orders','service_interruptions',
    'water_production_readings','pump_operation_cycles','mizan_project_period_closures']) AS t(resource)
  CROSS JOIN unnest(ARRAY['insert','update','delete']) AS op(action_name)
  WHERE private.mizan_can_write_project('00000000-0000-4000-8000-00000000cc03',
                                        t.resource,op.action_name) IS DISTINCT FROM false
), 'Project visibility confers no operational write permission');
-- These RPCs must reject before looking up the target or writing any rows.
-- Legacy production RPCs are now inaccessible; the signed replacement is
-- separately exercised by subscriber-acceptance/production-identity.sql.
SELECT throws_ok($$ SELECT public.mizan_toggle_customer_status(
  '00000000-0000-4000-8000-00000000cc03','00000000-0000-4000-8000-00000000cc08','inactive') $$,
  'P0001','CUSTOMER_WRITE_FORBIDDEN','Platform Admin cannot change customer status');
SELECT throws_ok($$ SELECT public.mizan_report_fault_with_impact(
  '00000000-0000-4000-8000-00000000cc03','mechanical') $$,
  'P0001','FAULT_CREATE_FORBIDDEN','Platform Admin cannot submit a fault');
SELECT throws_ok($$ SELECT public.mizan_start_pump_operation_cycle(
  '00000000-0000-4000-8000-00000000cc09','00000000-0000-4000-8000-00000000cc10') $$,
  '42501','permission denied for function mizan_start_pump_operation_cycle','Platform Admin cannot start a pump cycle via closed legacy RPC');
SELECT throws_ok($$ SELECT public.mizan_stop_pump_operation_cycle(
  '00000000-0000-4000-8000-00000000cc11','00000000-0000-4000-8000-00000000cc10') $$,
  '42501','permission denied for function mizan_stop_pump_operation_cycle','Platform Admin cannot stop a pump cycle via closed legacy RPC');

SELECT throws_ok($$ SELECT public.mizan_create_work_order(
  '00000000-0000-4000-8000-00000000cc03','CC-05 Manual') $$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Platform Admin cannot create work order');
SELECT throws_ok($$ SELECT public.mizan_create_targeted_work_order(
  '00000000-0000-4000-8000-00000000cc03','CC-05 Target','corrective','medium',
  NULL,NULL,NULL,'asset','00000000-0000-4000-8000-00000000cc04') $$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Platform Admin cannot create targeted work order');
SELECT throws_ok($$ SELECT public.mizan_assign_work_order(
  current_setting('cc05.open_id')::uuid,'00000000-0000-4000-8000-00000000cc07'::uuid,NULL) $$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Platform Admin cannot assign work order');
SELECT throws_ok($$ SELECT public.mizan_record_work_order_execution(
  current_setting('cc05.assigned_id')::uuid,1.0,'parts',100,'notes') $$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Platform Admin cannot execute work order');

SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-00000000cc06';
SELECT is((public.mizan_create_work_order(
  '00000000-0000-4000-8000-00000000cc03','CC-05 Manual')).status,
  'open','Project Manager can create work order');
SELECT is((public.mizan_create_targeted_work_order(
  '00000000-0000-4000-8000-00000000cc03','CC-05 Target','corrective','medium',
  NULL,NULL,NULL,'asset','00000000-0000-4000-8000-00000000cc04')).asset_id,
  '00000000-0000-4000-8000-00000000cc04'::uuid,'Project Manager can create targeted work order');
SELECT is((public.mizan_assign_work_order(
  current_setting('cc05.open_id')::uuid,'00000000-0000-4000-8000-00000000cc07'::uuid,NULL)).assigned_user_id,
  '00000000-0000-4000-8000-00000000cc07'::uuid,'Project Manager can assign work order');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-00000000cc07';
SELECT is((public.mizan_record_work_order_execution(
  current_setting('cc05.open_id')::uuid,1.0,'parts',100,'notes')).status,
  'completed','Assigned Operations Maintenance user can execute work order');

SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-00000000cc05';
SELECT is((SELECT count(*) FROM public.tenants WHERE id='00000000-0000-4000-8000-00000000cc01'),
  1::bigint,'Platform Admin can read its own main tenant data');
SELECT is((SELECT count(*) FROM public.projects WHERE id='00000000-0000-4000-8000-00000000cc03'),
  1::bigint,'Platform Admin can read project data');

RESET ROLE;
SET LOCAL request.jwt.claim.sub='';

-- A fresh local reset has no OBS-02 project. In that case, exercise the actual
-- UPDATE recorded by Supabase, inside this rollback-only fixture. Never repair
-- an existing project here: its persisted status must pass the assertion below.
DO $fixture$
DECLARE
  archive_sql text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.projects WHERE id='cff3879a-e7f4-4f86-9543-e24cc5ba0e0d') THEN
    INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id)
    VALUES ('9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0','OBS-02 fixture','sub_tenant','archived',
            '00000000-0000-4000-8000-00000000cc01');
    INSERT INTO public.projects(id,name_ar,tenant_id,status)
    VALUES ('cff3879a-e7f4-4f86-9543-e24cc5ba0e0d','OBS-02 fixture',
            '9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0','active');

    SELECT statement INTO STRICT archive_sql
    FROM supabase_migrations.schema_migrations m
    CROSS JOIN LATERAL unnest(m.statements) AS s(statement)
    WHERE m.version='20261220' AND m.name='platform_admin_d012_alignment'
      AND statement LIKE '%UPDATE public.projects%';
    EXECUTE archive_sql;
  END IF;
END;
$fixture$;

SELECT is((SELECT status FROM public.projects
  WHERE id='cff3879a-e7f4-4f86-9543-e24cc5ba0e0d'
    AND tenant_id='9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0'),
  'archived','OBS-02 project status is archived');
SELECT is((SELECT count(*) FROM public.projects p
  JOIN public.tenants t ON t.id=p.tenant_id
  WHERE p.status='active' AND t.status='archived'),
  0::bigint,'§11.3: No active projects in archived tenants');
SELECT * FROM finish();
ROLLBACK;

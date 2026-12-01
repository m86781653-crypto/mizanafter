-- A3-RLS-MIGRATION-APPLY-AND-VERIFY-01
-- Scope: 67 approved A policies + fail-closed audit INSERT policies only.
-- No B/C policy changes beyond ins_audit/ins_ailogs; no GRANT/REVOKE, RPC, trigger, data or schema changes.

BEGIN;

DO $a3_preflight$
DECLARE
  v_expected_count integer;
  v_actual_count integer;
  v_mismatch_count integer;
BEGIN
  SELECT count(*) INTO v_expected_count FROM (VALUES
    ('sel_ailogs', 'ai_logs', 'SELECT'),
    ('del_assets', 'assets', 'DELETE'),
    ('ins_assets', 'assets', 'INSERT'),
    ('sel_assets', 'assets', 'SELECT'),
    ('upd_assets', 'assets', 'UPDATE'),
    ('sel_audit', 'audit_logs', 'SELECT'),
    ('ins_customers', 'customers', 'INSERT'),
    ('sel_customers', 'customers', 'SELECT'),
    ('upd_customers', 'customers', 'UPDATE'),
    ('del_faults', 'faults', 'DELETE'),
    ('ins_faults', 'faults', 'INSERT'),
    ('sel_faults', 'faults', 'SELECT'),
    ('upd_faults', 'faults', 'UPDATE'),
    ('del_ftasks', 'field_tasks', 'DELETE'),
    ('ins_ftasks', 'field_tasks', 'INSERT'),
    ('sel_ftasks', 'field_tasks', 'SELECT'),
    ('upd_ftasks', 'field_tasks', 'UPDATE'),
    ('del_invoices', 'invoices', 'DELETE'),
    ('ins_invoices', 'invoices', 'INSERT'),
    ('sel_invoices', 'invoices', 'SELECT'),
    ('upd_invoices', 'invoices', 'UPDATE'),
    ('del_kpi', 'kpi_snapshots', 'DELETE'),
    ('ins_kpi', 'kpi_snapshots', 'INSERT'),
    ('sel_kpi', 'kpi_snapshots', 'SELECT'),
    ('upd_kpi', 'kpi_snapshots', 'UPDATE'),
    ('del_mwo', 'maintenance_work_orders', 'DELETE'),
    ('ins_mwo', 'maintenance_work_orders', 'INSERT'),
    ('sel_mwo', 'maintenance_work_orders', 'SELECT'),
    ('upd_mwo', 'maintenance_work_orders', 'UPDATE'),
    ('del_readings', 'meter_readings', 'DELETE'),
    ('ins_readings', 'meter_readings', 'INSERT'),
    ('sel_readings', 'meter_readings', 'SELECT'),
    ('upd_readings', 'meter_readings', 'UPDATE'),
    ('del_meters', 'meters', 'DELETE'),
    ('ins_meters', 'meters', 'INSERT'),
    ('sel_meters', 'meters', 'SELECT'),
    ('upd_meters', 'meters', 'UPDATE'),
    ('del_notifs', 'notifications', 'DELETE'),
    ('ins_notifs', 'notifications', 'INSERT'),
    ('sel_notifs', 'notifications', 'SELECT'),
    ('upd_notifs', 'notifications', 'UPDATE'),
    ('del_payments', 'payments', 'DELETE'),
    ('ins_payments', 'payments', 'INSERT'),
    ('sel_payments', 'payments', 'SELECT'),
    ('upd_payments', 'payments', 'UPDATE'),
    ('delete_profile_admin', 'profiles', 'DELETE'),
    ('del_projects', 'projects', 'DELETE'),
    ('del_pumps', 'pumps', 'DELETE'),
    ('ins_pumps', 'pumps', 'INSERT'),
    ('sel_pumps', 'pumps', 'SELECT'),
    ('upd_pumps', 'pumps', 'UPDATE'),
    ('del_tanks', 'tanks', 'DELETE'),
    ('ins_tanks', 'tanks', 'INSERT'),
    ('sel_tanks', 'tanks', 'SELECT'),
    ('upd_tanks', 'tanks', 'UPDATE'),
    ('del_tiers', 'tariff_tiers', 'DELETE'),
    ('ins_tiers', 'tariff_tiers', 'INSERT'),
    ('sel_tiers', 'tariff_tiers', 'SELECT'),
    ('upd_tiers', 'tariff_tiers', 'UPDATE'),
    ('del_tariffs', 'tariffs', 'DELETE'),
    ('ins_tariffs', 'tariffs', 'INSERT'),
    ('sel_tariffs', 'tariffs', 'SELECT'),
    ('upd_tariffs', 'tariffs', 'UPDATE'),
    ('del_wells', 'wells', 'DELETE'),
    ('ins_wells', 'wells', 'INSERT'),
    ('sel_wells', 'wells', 'SELECT'),
    ('upd_wells', 'wells', 'UPDATE')
  ) AS expected(policy_name, table_name, command_name);

  SELECT count(*) INTO v_actual_count
  FROM pg_policies p
  JOIN (VALUES
    ('sel_ailogs', 'ai_logs', 'SELECT'),
    ('del_assets', 'assets', 'DELETE'),
    ('ins_assets', 'assets', 'INSERT'),
    ('sel_assets', 'assets', 'SELECT'),
    ('upd_assets', 'assets', 'UPDATE'),
    ('sel_audit', 'audit_logs', 'SELECT'),
    ('ins_customers', 'customers', 'INSERT'),
    ('sel_customers', 'customers', 'SELECT'),
    ('upd_customers', 'customers', 'UPDATE'),
    ('del_faults', 'faults', 'DELETE'),
    ('ins_faults', 'faults', 'INSERT'),
    ('sel_faults', 'faults', 'SELECT'),
    ('upd_faults', 'faults', 'UPDATE'),
    ('del_ftasks', 'field_tasks', 'DELETE'),
    ('ins_ftasks', 'field_tasks', 'INSERT'),
    ('sel_ftasks', 'field_tasks', 'SELECT'),
    ('upd_ftasks', 'field_tasks', 'UPDATE'),
    ('del_invoices', 'invoices', 'DELETE'),
    ('ins_invoices', 'invoices', 'INSERT'),
    ('sel_invoices', 'invoices', 'SELECT'),
    ('upd_invoices', 'invoices', 'UPDATE'),
    ('del_kpi', 'kpi_snapshots', 'DELETE'),
    ('ins_kpi', 'kpi_snapshots', 'INSERT'),
    ('sel_kpi', 'kpi_snapshots', 'SELECT'),
    ('upd_kpi', 'kpi_snapshots', 'UPDATE'),
    ('del_mwo', 'maintenance_work_orders', 'DELETE'),
    ('ins_mwo', 'maintenance_work_orders', 'INSERT'),
    ('sel_mwo', 'maintenance_work_orders', 'SELECT'),
    ('upd_mwo', 'maintenance_work_orders', 'UPDATE'),
    ('del_readings', 'meter_readings', 'DELETE'),
    ('ins_readings', 'meter_readings', 'INSERT'),
    ('sel_readings', 'meter_readings', 'SELECT'),
    ('upd_readings', 'meter_readings', 'UPDATE'),
    ('del_meters', 'meters', 'DELETE'),
    ('ins_meters', 'meters', 'INSERT'),
    ('sel_meters', 'meters', 'SELECT'),
    ('upd_meters', 'meters', 'UPDATE'),
    ('del_notifs', 'notifications', 'DELETE'),
    ('ins_notifs', 'notifications', 'INSERT'),
    ('sel_notifs', 'notifications', 'SELECT'),
    ('upd_notifs', 'notifications', 'UPDATE'),
    ('del_payments', 'payments', 'DELETE'),
    ('ins_payments', 'payments', 'INSERT'),
    ('sel_payments', 'payments', 'SELECT'),
    ('upd_payments', 'payments', 'UPDATE'),
    ('delete_profile_admin', 'profiles', 'DELETE'),
    ('del_projects', 'projects', 'DELETE'),
    ('del_pumps', 'pumps', 'DELETE'),
    ('ins_pumps', 'pumps', 'INSERT'),
    ('sel_pumps', 'pumps', 'SELECT'),
    ('upd_pumps', 'pumps', 'UPDATE'),
    ('del_tanks', 'tanks', 'DELETE'),
    ('ins_tanks', 'tanks', 'INSERT'),
    ('sel_tanks', 'tanks', 'SELECT'),
    ('upd_tanks', 'tanks', 'UPDATE'),
    ('del_tiers', 'tariff_tiers', 'DELETE'),
    ('ins_tiers', 'tariff_tiers', 'INSERT'),
    ('sel_tiers', 'tariff_tiers', 'SELECT'),
    ('upd_tiers', 'tariff_tiers', 'UPDATE'),
    ('del_tariffs', 'tariffs', 'DELETE'),
    ('ins_tariffs', 'tariffs', 'INSERT'),
    ('sel_tariffs', 'tariffs', 'SELECT'),
    ('upd_tariffs', 'tariffs', 'UPDATE'),
    ('del_wells', 'wells', 'DELETE'),
    ('ins_wells', 'wells', 'INSERT'),
    ('sel_wells', 'wells', 'SELECT'),
    ('upd_wells', 'wells', 'UPDATE')
  ) AS expected(policy_name, table_name, command_name)
    ON p.schemaname='public'
   AND p.policyname=expected.policy_name
   AND p.tablename=expected.table_name
   AND p.cmd=expected.command_name
   AND p.roles=ARRAY['authenticated']::name[]
   AND p.permissive='PERMISSIVE';

  IF v_actual_count <> v_expected_count THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: expected 67 legacy policy identities with expected table, command, role and permissive mode; found %', v_actual_count;
  END IF;

  SELECT count(*) INTO v_mismatch_count
  FROM (VALUES
    ('sel_ailogs', 'ai_logs', 'SELECT'),
    ('del_assets', 'assets', 'DELETE'),
    ('ins_assets', 'assets', 'INSERT'),
    ('sel_assets', 'assets', 'SELECT'),
    ('upd_assets', 'assets', 'UPDATE'),
    ('sel_audit', 'audit_logs', 'SELECT'),
    ('ins_customers', 'customers', 'INSERT'),
    ('sel_customers', 'customers', 'SELECT'),
    ('upd_customers', 'customers', 'UPDATE'),
    ('del_faults', 'faults', 'DELETE'),
    ('ins_faults', 'faults', 'INSERT'),
    ('sel_faults', 'faults', 'SELECT'),
    ('upd_faults', 'faults', 'UPDATE'),
    ('del_ftasks', 'field_tasks', 'DELETE'),
    ('ins_ftasks', 'field_tasks', 'INSERT'),
    ('sel_ftasks', 'field_tasks', 'SELECT'),
    ('upd_ftasks', 'field_tasks', 'UPDATE'),
    ('del_invoices', 'invoices', 'DELETE'),
    ('ins_invoices', 'invoices', 'INSERT'),
    ('sel_invoices', 'invoices', 'SELECT'),
    ('upd_invoices', 'invoices', 'UPDATE'),
    ('del_kpi', 'kpi_snapshots', 'DELETE'),
    ('ins_kpi', 'kpi_snapshots', 'INSERT'),
    ('sel_kpi', 'kpi_snapshots', 'SELECT'),
    ('upd_kpi', 'kpi_snapshots', 'UPDATE'),
    ('del_mwo', 'maintenance_work_orders', 'DELETE'),
    ('ins_mwo', 'maintenance_work_orders', 'INSERT'),
    ('sel_mwo', 'maintenance_work_orders', 'SELECT'),
    ('upd_mwo', 'maintenance_work_orders', 'UPDATE'),
    ('del_readings', 'meter_readings', 'DELETE'),
    ('ins_readings', 'meter_readings', 'INSERT'),
    ('sel_readings', 'meter_readings', 'SELECT'),
    ('upd_readings', 'meter_readings', 'UPDATE'),
    ('del_meters', 'meters', 'DELETE'),
    ('ins_meters', 'meters', 'INSERT'),
    ('sel_meters', 'meters', 'SELECT'),
    ('upd_meters', 'meters', 'UPDATE'),
    ('del_notifs', 'notifications', 'DELETE'),
    ('ins_notifs', 'notifications', 'INSERT'),
    ('sel_notifs', 'notifications', 'SELECT'),
    ('upd_notifs', 'notifications', 'UPDATE'),
    ('del_payments', 'payments', 'DELETE'),
    ('ins_payments', 'payments', 'INSERT'),
    ('sel_payments', 'payments', 'SELECT'),
    ('upd_payments', 'payments', 'UPDATE'),
    ('delete_profile_admin', 'profiles', 'DELETE'),
    ('del_projects', 'projects', 'DELETE'),
    ('del_pumps', 'pumps', 'DELETE'),
    ('ins_pumps', 'pumps', 'INSERT'),
    ('sel_pumps', 'pumps', 'SELECT'),
    ('upd_pumps', 'pumps', 'UPDATE'),
    ('del_tanks', 'tanks', 'DELETE'),
    ('ins_tanks', 'tanks', 'INSERT'),
    ('sel_tanks', 'tanks', 'SELECT'),
    ('upd_tanks', 'tanks', 'UPDATE'),
    ('del_tiers', 'tariff_tiers', 'DELETE'),
    ('ins_tiers', 'tariff_tiers', 'INSERT'),
    ('sel_tiers', 'tariff_tiers', 'SELECT'),
    ('upd_tiers', 'tariff_tiers', 'UPDATE'),
    ('del_tariffs', 'tariffs', 'DELETE'),
    ('ins_tariffs', 'tariffs', 'INSERT'),
    ('sel_tariffs', 'tariffs', 'SELECT'),
    ('upd_tariffs', 'tariffs', 'UPDATE'),
    ('del_wells', 'wells', 'DELETE'),
    ('ins_wells', 'wells', 'INSERT'),
    ('sel_wells', 'wells', 'SELECT'),
    ('upd_wells', 'wells', 'UPDATE')
  ) AS expected(policy_name, table_name, command_name)
  LEFT JOIN pg_policies p
    ON p.schemaname='public'
   AND p.policyname=expected.policy_name
   AND p.tablename=expected.table_name
  WHERE p.policyname IS NULL OR p.cmd <> expected.command_name
     OR p.roles <> ARRAY['authenticated']::name[]
     OR p.permissive <> 'PERMISSIVE';

  IF v_mismatch_count <> 0 THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: % legacy policy identities differ from the approved baseline', v_mismatch_count;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='audit_logs' AND policyname='ins_audit' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[] AND permissive='PERMISSIVE' AND lower(coalesce(with_check,''))='true')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='ai_logs' AND policyname='ins_ailogs' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[] AND permissive='PERMISSIVE' AND lower(coalesce(with_check,''))='true') THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: expected audit-log INSERT policies are missing or have changed';
  END IF;

  IF to_regprocedure('private.mizan_can_access_project(uuid)') IS NULL
     OR to_regprocedure('private.mizan_can_write_project(uuid,text,text)') IS NULL
     OR to_regprocedure('private.mizan_user_role()') IS NULL
     OR to_regprocedure('private.mizan_has_permission(text)') IS NULL
     OR to_regprocedure('private.mizan_is_platform_admin()') IS NULL THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: one or more approved authorization helpers are missing';
  END IF;

  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers' AND policyname='del_customers') THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: out-of-scope customers.del_customers unexpectedly exists';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='service_interruptions' AND policyname='mizan_service_interruptions_select' AND cmd='SELECT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='organizations' AND policyname='sel_orgs' AND cmd='SELECT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='districts' AND policyname='sel_districts' AND cmd='SELECT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='regions' AND policyname='sel_regions' AND cmd='SELECT') THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: an explicitly preserved B/C policy is missing';
  END IF;

  IF (SELECT count(*) FROM pg_policies WHERE schemaname='public' AND policyname='mizan_tenant_update') <> 15 THEN
    RAISE EXCEPTION 'A3 RLS preflight failed: expected 15 preserved mizan_tenant_update policies';
  END IF;
END
$a3_preflight$;

-- Apply the approved 67-policy kernel definitions.

DROP POLICY IF EXISTS "sel_ailogs" ON public.ai_logs;
DROP POLICY IF EXISTS "del_assets" ON public.assets;
DROP POLICY IF EXISTS "ins_assets" ON public.assets;
DROP POLICY IF EXISTS "sel_assets" ON public.assets;
DROP POLICY IF EXISTS "upd_assets" ON public.assets;
DROP POLICY IF EXISTS "sel_audit" ON public.audit_logs;
DROP POLICY IF EXISTS "ins_customers" ON public.customers;
DROP POLICY IF EXISTS "sel_customers" ON public.customers;
DROP POLICY IF EXISTS "upd_customers" ON public.customers;
DROP POLICY IF EXISTS "del_faults" ON public.faults;
DROP POLICY IF EXISTS "ins_faults" ON public.faults;
DROP POLICY IF EXISTS "sel_faults" ON public.faults;
DROP POLICY IF EXISTS "upd_faults" ON public.faults;
DROP POLICY IF EXISTS "del_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "ins_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "sel_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "upd_ftasks" ON public.field_tasks;
DROP POLICY IF EXISTS "del_invoices" ON public.invoices;
DROP POLICY IF EXISTS "ins_invoices" ON public.invoices;
DROP POLICY IF EXISTS "sel_invoices" ON public.invoices;
DROP POLICY IF EXISTS "upd_invoices" ON public.invoices;
DROP POLICY IF EXISTS "del_kpi" ON public.kpi_snapshots;
DROP POLICY IF EXISTS "ins_kpi" ON public.kpi_snapshots;
DROP POLICY IF EXISTS "sel_kpi" ON public.kpi_snapshots;
DROP POLICY IF EXISTS "upd_kpi" ON public.kpi_snapshots;
DROP POLICY IF EXISTS "del_mwo" ON public.maintenance_work_orders;
DROP POLICY IF EXISTS "ins_mwo" ON public.maintenance_work_orders;
DROP POLICY IF EXISTS "sel_mwo" ON public.maintenance_work_orders;
DROP POLICY IF EXISTS "upd_mwo" ON public.maintenance_work_orders;
DROP POLICY IF EXISTS "del_readings" ON public.meter_readings;
DROP POLICY IF EXISTS "ins_readings" ON public.meter_readings;
DROP POLICY IF EXISTS "sel_readings" ON public.meter_readings;
DROP POLICY IF EXISTS "upd_readings" ON public.meter_readings;
DROP POLICY IF EXISTS "del_meters" ON public.meters;
DROP POLICY IF EXISTS "ins_meters" ON public.meters;
DROP POLICY IF EXISTS "sel_meters" ON public.meters;
DROP POLICY IF EXISTS "upd_meters" ON public.meters;
DROP POLICY IF EXISTS "del_notifs" ON public.notifications;
DROP POLICY IF EXISTS "ins_notifs" ON public.notifications;
DROP POLICY IF EXISTS "sel_notifs" ON public.notifications;
DROP POLICY IF EXISTS "upd_notifs" ON public.notifications;
DROP POLICY IF EXISTS "del_payments" ON public.payments;
DROP POLICY IF EXISTS "ins_payments" ON public.payments;
DROP POLICY IF EXISTS "sel_payments" ON public.payments;
DROP POLICY IF EXISTS "upd_payments" ON public.payments;
DROP POLICY IF EXISTS "delete_profile_admin" ON public.profiles;
DROP POLICY IF EXISTS "del_projects" ON public.projects;
DROP POLICY IF EXISTS "del_pumps" ON public.pumps;
DROP POLICY IF EXISTS "ins_pumps" ON public.pumps;
DROP POLICY IF EXISTS "sel_pumps" ON public.pumps;
DROP POLICY IF EXISTS "upd_pumps" ON public.pumps;
DROP POLICY IF EXISTS "del_tanks" ON public.tanks;
DROP POLICY IF EXISTS "ins_tanks" ON public.tanks;
DROP POLICY IF EXISTS "sel_tanks" ON public.tanks;
DROP POLICY IF EXISTS "upd_tanks" ON public.tanks;
DROP POLICY IF EXISTS "del_tiers" ON public.tariff_tiers;
DROP POLICY IF EXISTS "ins_tiers" ON public.tariff_tiers;
DROP POLICY IF EXISTS "sel_tiers" ON public.tariff_tiers;
DROP POLICY IF EXISTS "upd_tiers" ON public.tariff_tiers;
DROP POLICY IF EXISTS "del_tariffs" ON public.tariffs;
DROP POLICY IF EXISTS "ins_tariffs" ON public.tariffs;
DROP POLICY IF EXISTS "sel_tariffs" ON public.tariffs;
DROP POLICY IF EXISTS "upd_tariffs" ON public.tariffs;
DROP POLICY IF EXISTS "del_wells" ON public.wells;
DROP POLICY IF EXISTS "ins_wells" ON public.wells;
DROP POLICY IF EXISTS "sel_wells" ON public.wells;
DROP POLICY IF EXISTS "upd_wells" ON public.wells;

-- Recreate 67 legacy policies with table-specific authorization.

CREATE POLICY "sel_ailogs" ON public.ai_logs AS PERMISSIVE FOR SELECT TO authenticated
USING (private.mizan_is_platform_admin());
CREATE POLICY "del_assets" ON public.assets AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'assets', 'delete'));
CREATE POLICY "ins_assets" ON public.assets AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'assets', 'insert'));
CREATE POLICY "sel_assets" ON public.assets AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.portfolio.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_assets" ON public.assets AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'assets', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'assets', 'update'));
CREATE POLICY "sel_audit" ON public.audit_logs AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_is_platform_admin() OR (project_id IS NOT NULL AND private.mizan_can_access_project(project_id) AND private.mizan_has_permission('audit.read'))));
CREATE POLICY "ins_customers" ON public.customers AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'customers', 'insert'));
CREATE POLICY "sel_customers" ON public.customers AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_customers" ON public.customers AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'customers', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'customers', 'update'));
CREATE POLICY "del_faults" ON public.faults AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'faults', 'delete'));
CREATE POLICY "ins_faults" ON public.faults AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'faults', 'insert'));
CREATE POLICY "sel_faults" ON public.faults AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.control.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_faults" ON public.faults AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'faults', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'faults', 'update'));
CREATE POLICY "del_ftasks" ON public.field_tasks AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'field_tasks', 'delete'));
CREATE POLICY "ins_ftasks" ON public.field_tasks AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'field_tasks', 'insert'));
CREATE POLICY "sel_ftasks" ON public.field_tasks AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_ftasks" ON public.field_tasks AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'field_tasks', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'field_tasks', 'update'));
CREATE POLICY "del_invoices" ON public.invoices AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'invoices', 'delete'));
CREATE POLICY "ins_invoices" ON public.invoices AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'invoices', 'insert'));
CREATE POLICY "sel_invoices" ON public.invoices AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_invoices" ON public.invoices AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'invoices', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'invoices', 'update'));
CREATE POLICY "del_kpi" ON public.kpi_snapshots AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'kpi_snapshots', 'delete'));
CREATE POLICY "ins_kpi" ON public.kpi_snapshots AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'kpi_snapshots', 'insert'));
CREATE POLICY "sel_kpi" ON public.kpi_snapshots AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.portfolio.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_kpi" ON public.kpi_snapshots AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'kpi_snapshots', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'kpi_snapshots', 'update'));
CREATE POLICY "del_mwo" ON public.maintenance_work_orders AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'maintenance_work_orders', 'delete'));
CREATE POLICY "ins_mwo" ON public.maintenance_work_orders AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'maintenance_work_orders', 'insert'));
CREATE POLICY "sel_mwo" ON public.maintenance_work_orders AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.control.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_mwo" ON public.maintenance_work_orders AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'maintenance_work_orders', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'maintenance_work_orders', 'update'));
CREATE POLICY "del_readings" ON public.meter_readings AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'meter_readings', 'delete'));
CREATE POLICY "ins_readings" ON public.meter_readings AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'meter_readings', 'insert'));
CREATE POLICY "sel_readings" ON public.meter_readings AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_readings" ON public.meter_readings AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'meter_readings', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'meter_readings', 'update'));
CREATE POLICY "del_meters" ON public.meters AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'meters', 'delete'));
CREATE POLICY "ins_meters" ON public.meters AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'meters', 'insert'));
CREATE POLICY "sel_meters" ON public.meters AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_meters" ON public.meters AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'meters', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'meters', 'update'));
CREATE POLICY "del_notifs" ON public.notifications AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'notifications', 'delete'));
CREATE POLICY "ins_notifs" ON public.notifications AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'notifications', 'insert'));
CREATE POLICY "sel_notifs" ON public.notifications AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_notifs" ON public.notifications AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'notifications', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'notifications', 'update'));
CREATE POLICY "del_payments" ON public.payments AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'payments', 'delete'));
CREATE POLICY "ins_payments" ON public.payments AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'payments', 'insert'));
CREATE POLICY "sel_payments" ON public.payments AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_payments" ON public.payments AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'payments', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'payments', 'update'));
CREATE POLICY "delete_profile_admin" ON public.profiles AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_is_platform_admin());
CREATE POLICY "del_projects" ON public.projects AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_is_platform_admin());
CREATE POLICY "del_pumps" ON public.pumps AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'pumps', 'delete'));
CREATE POLICY "ins_pumps" ON public.pumps AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'pumps', 'insert'));
CREATE POLICY "sel_pumps" ON public.pumps AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.portfolio.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_pumps" ON public.pumps AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'pumps', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'pumps', 'update'));
CREATE POLICY "del_tanks" ON public.tanks AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'tanks', 'delete'));
CREATE POLICY "ins_tanks" ON public.tanks AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'tanks', 'insert'));
CREATE POLICY "sel_tanks" ON public.tanks AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.portfolio.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_tanks" ON public.tanks AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'tanks', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'tanks', 'update'));
CREATE POLICY "del_tiers" ON public.tariff_tiers AS PERMISSIVE FOR DELETE TO authenticated
USING ((EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, 'tariff_tiers', 'delete'))));
CREATE POLICY "ins_tiers" ON public.tariff_tiers AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK ((EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, 'tariff_tiers', 'insert'))));
CREATE POLICY "sel_tiers" ON public.tariff_tiers AS PERMISSIVE FOR SELECT TO authenticated
USING ((EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_access_project(t.project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read'))));
CREATE POLICY "upd_tiers" ON public.tariff_tiers AS PERMISSIVE FOR UPDATE TO authenticated
USING ((EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, 'tariff_tiers', 'update'))))
WITH CHECK ((EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, 'tariff_tiers', 'update'))));
CREATE POLICY "del_tariffs" ON public.tariffs AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'tariffs', 'delete'));
CREATE POLICY "ins_tariffs" ON public.tariffs AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'tariffs', 'insert'));
CREATE POLICY "sel_tariffs" ON public.tariffs AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')));
CREATE POLICY "upd_tariffs" ON public.tariffs AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'tariffs', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'tariffs', 'update'));
CREATE POLICY "del_wells" ON public.wells AS PERMISSIVE FOR DELETE TO authenticated
USING (private.mizan_can_write_project(project_id, 'wells', 'delete'));
CREATE POLICY "ins_wells" ON public.wells AS PERMISSIVE FOR INSERT TO authenticated
WITH CHECK (private.mizan_can_write_project(project_id, 'wells', 'insert'));
CREATE POLICY "sel_wells" ON public.wells AS PERMISSIVE FOR SELECT TO authenticated
USING ((private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = 'central_governance' AND private.mizan_has_permission('governance.portfolio.read')) OR (private.mizan_user_role() <> 'central_governance' AND private.mizan_has_permission('project.read')))));
CREATE POLICY "upd_wells" ON public.wells AS PERMISSIVE FOR UPDATE TO authenticated
USING (private.mizan_can_write_project(project_id, 'wells', 'update'))
WITH CHECK (private.mizan_can_write_project(project_id, 'wells', 'update'));

-- Fail-closed INSERT policies; trusted SECURITY DEFINER functions write these logs.
DROP POLICY IF EXISTS "ins_audit" ON public.audit_logs;
CREATE POLICY "ins_audit" ON public.audit_logs AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (false);
DROP POLICY IF EXISTS "ins_ailogs" ON public.ai_logs;
CREATE POLICY "ins_ailogs" ON public.ai_logs AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (false);
-- sel_districts, sel_orgs, sel_regions unchanged.
-- All B policies unchanged; their OR interaction is tested separately.
DO $a3_verify$
DECLARE
  v_expected_count integer;
  v_actual_count integer;
  v_mismatch_count integer;
BEGIN
  SELECT count(*) INTO v_expected_count FROM (VALUES
      ('sel_ailogs', 'ai_logs', 'SELECT', 'private.mizan_is_platform_admin()', NULL),
      ('del_assets', 'assets', 'DELETE', 'private.mizan_can_write_project(project_id, ''assets'', ''delete'')', NULL),
      ('ins_assets', 'assets', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''assets'', ''insert'')'),
      ('sel_assets', 'assets', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_assets', 'assets', 'UPDATE', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')'),
      ('sel_audit', 'audit_logs', 'SELECT', '(private.mizan_is_platform_admin() OR (project_id IS NOT NULL AND private.mizan_can_access_project(project_id) AND private.mizan_has_permission(''audit.read'')))', NULL),
      ('ins_customers', 'customers', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''customers'', ''insert'')'),
      ('sel_customers', 'customers', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_customers', 'customers', 'UPDATE', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')'),
      ('del_faults', 'faults', 'DELETE', 'private.mizan_can_write_project(project_id, ''faults'', ''delete'')', NULL),
      ('ins_faults', 'faults', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''faults'', ''insert'')'),
      ('sel_faults', 'faults', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_faults', 'faults', 'UPDATE', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')'),
      ('del_ftasks', 'field_tasks', 'DELETE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''delete'')', NULL),
      ('ins_ftasks', 'field_tasks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''field_tasks'', ''insert'')'),
      ('sel_ftasks', 'field_tasks', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_ftasks', 'field_tasks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')'),
      ('del_invoices', 'invoices', 'DELETE', 'private.mizan_can_write_project(project_id, ''invoices'', ''delete'')', NULL),
      ('ins_invoices', 'invoices', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''invoices'', ''insert'')'),
      ('sel_invoices', 'invoices', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_invoices', 'invoices', 'UPDATE', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')'),
      ('del_kpi', 'kpi_snapshots', 'DELETE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''delete'')', NULL),
      ('ins_kpi', 'kpi_snapshots', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''insert'')'),
      ('sel_kpi', 'kpi_snapshots', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_kpi', 'kpi_snapshots', 'UPDATE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')'),
      ('del_mwo', 'maintenance_work_orders', 'DELETE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''delete'')', NULL),
      ('ins_mwo', 'maintenance_work_orders', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''insert'')'),
      ('sel_mwo', 'maintenance_work_orders', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_mwo', 'maintenance_work_orders', 'UPDATE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')'),
      ('del_readings', 'meter_readings', 'DELETE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''delete'')', NULL),
      ('ins_readings', 'meter_readings', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meter_readings'', ''insert'')'),
      ('sel_readings', 'meter_readings', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_readings', 'meter_readings', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')'),
      ('del_meters', 'meters', 'DELETE', 'private.mizan_can_write_project(project_id, ''meters'', ''delete'')', NULL),
      ('ins_meters', 'meters', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meters'', ''insert'')'),
      ('sel_meters', 'meters', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_meters', 'meters', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')'),
      ('del_notifs', 'notifications', 'DELETE', 'private.mizan_can_write_project(project_id, ''notifications'', ''delete'')', NULL),
      ('ins_notifs', 'notifications', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''notifications'', ''insert'')'),
      ('sel_notifs', 'notifications', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_notifs', 'notifications', 'UPDATE', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')'),
      ('del_payments', 'payments', 'DELETE', 'private.mizan_can_write_project(project_id, ''payments'', ''delete'')', NULL),
      ('ins_payments', 'payments', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''payments'', ''insert'')'),
      ('sel_payments', 'payments', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_payments', 'payments', 'UPDATE', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')'),
      ('delete_profile_admin', 'profiles', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_projects', 'projects', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_pumps', 'pumps', 'DELETE', 'private.mizan_can_write_project(project_id, ''pumps'', ''delete'')', NULL),
      ('ins_pumps', 'pumps', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''pumps'', ''insert'')'),
      ('sel_pumps', 'pumps', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_pumps', 'pumps', 'UPDATE', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')'),
      ('del_tanks', 'tanks', 'DELETE', 'private.mizan_can_write_project(project_id, ''tanks'', ''delete'')', NULL),
      ('ins_tanks', 'tanks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tanks'', ''insert'')'),
      ('sel_tanks', 'tanks', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_tanks', 'tanks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')'),
      ('del_tiers', 'tariff_tiers', 'DELETE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''delete'')))', NULL),
      ('ins_tiers', 'tariff_tiers', 'INSERT', NULL, '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''insert'')))'),
      ('sel_tiers', 'tariff_tiers', 'SELECT', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_access_project(t.project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read'')))', NULL),
      ('upd_tiers', 'tariff_tiers', 'UPDATE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))'),
      ('del_tariffs', 'tariffs', 'DELETE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''delete'')', NULL),
      ('ins_tariffs', 'tariffs', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tariffs'', ''insert'')'),
      ('sel_tariffs', 'tariffs', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_tariffs', 'tariffs', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')'),
      ('del_wells', 'wells', 'DELETE', 'private.mizan_can_write_project(project_id, ''wells'', ''delete'')', NULL),
      ('ins_wells', 'wells', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''wells'', ''insert'')'),
      ('sel_wells', 'wells', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_wells', 'wells', 'UPDATE', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')')
  ) AS expected(policy_name, table_name, command_name, expected_qual, expected_check);

  SELECT count(*) INTO v_actual_count
  FROM pg_policies p
  JOIN (VALUES
      ('sel_ailogs', 'ai_logs', 'SELECT', 'private.mizan_is_platform_admin()', NULL),
      ('del_assets', 'assets', 'DELETE', 'private.mizan_can_write_project(project_id, ''assets'', ''delete'')', NULL),
      ('ins_assets', 'assets', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''assets'', ''insert'')'),
      ('sel_assets', 'assets', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_assets', 'assets', 'UPDATE', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')'),
      ('sel_audit', 'audit_logs', 'SELECT', '(private.mizan_is_platform_admin() OR (project_id IS NOT NULL AND private.mizan_can_access_project(project_id) AND private.mizan_has_permission(''audit.read'')))', NULL),
      ('ins_customers', 'customers', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''customers'', ''insert'')'),
      ('sel_customers', 'customers', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_customers', 'customers', 'UPDATE', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')'),
      ('del_faults', 'faults', 'DELETE', 'private.mizan_can_write_project(project_id, ''faults'', ''delete'')', NULL),
      ('ins_faults', 'faults', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''faults'', ''insert'')'),
      ('sel_faults', 'faults', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_faults', 'faults', 'UPDATE', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')'),
      ('del_ftasks', 'field_tasks', 'DELETE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''delete'')', NULL),
      ('ins_ftasks', 'field_tasks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''field_tasks'', ''insert'')'),
      ('sel_ftasks', 'field_tasks', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_ftasks', 'field_tasks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')'),
      ('del_invoices', 'invoices', 'DELETE', 'private.mizan_can_write_project(project_id, ''invoices'', ''delete'')', NULL),
      ('ins_invoices', 'invoices', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''invoices'', ''insert'')'),
      ('sel_invoices', 'invoices', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_invoices', 'invoices', 'UPDATE', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')'),
      ('del_kpi', 'kpi_snapshots', 'DELETE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''delete'')', NULL),
      ('ins_kpi', 'kpi_snapshots', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''insert'')'),
      ('sel_kpi', 'kpi_snapshots', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_kpi', 'kpi_snapshots', 'UPDATE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')'),
      ('del_mwo', 'maintenance_work_orders', 'DELETE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''delete'')', NULL),
      ('ins_mwo', 'maintenance_work_orders', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''insert'')'),
      ('sel_mwo', 'maintenance_work_orders', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_mwo', 'maintenance_work_orders', 'UPDATE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')'),
      ('del_readings', 'meter_readings', 'DELETE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''delete'')', NULL),
      ('ins_readings', 'meter_readings', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meter_readings'', ''insert'')'),
      ('sel_readings', 'meter_readings', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_readings', 'meter_readings', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')'),
      ('del_meters', 'meters', 'DELETE', 'private.mizan_can_write_project(project_id, ''meters'', ''delete'')', NULL),
      ('ins_meters', 'meters', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meters'', ''insert'')'),
      ('sel_meters', 'meters', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_meters', 'meters', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')'),
      ('del_notifs', 'notifications', 'DELETE', 'private.mizan_can_write_project(project_id, ''notifications'', ''delete'')', NULL),
      ('ins_notifs', 'notifications', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''notifications'', ''insert'')'),
      ('sel_notifs', 'notifications', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_notifs', 'notifications', 'UPDATE', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')'),
      ('del_payments', 'payments', 'DELETE', 'private.mizan_can_write_project(project_id, ''payments'', ''delete'')', NULL),
      ('ins_payments', 'payments', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''payments'', ''insert'')'),
      ('sel_payments', 'payments', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_payments', 'payments', 'UPDATE', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')'),
      ('delete_profile_admin', 'profiles', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_projects', 'projects', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_pumps', 'pumps', 'DELETE', 'private.mizan_can_write_project(project_id, ''pumps'', ''delete'')', NULL),
      ('ins_pumps', 'pumps', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''pumps'', ''insert'')'),
      ('sel_pumps', 'pumps', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_pumps', 'pumps', 'UPDATE', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')'),
      ('del_tanks', 'tanks', 'DELETE', 'private.mizan_can_write_project(project_id, ''tanks'', ''delete'')', NULL),
      ('ins_tanks', 'tanks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tanks'', ''insert'')'),
      ('sel_tanks', 'tanks', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_tanks', 'tanks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')'),
      ('del_tiers', 'tariff_tiers', 'DELETE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''delete'')))', NULL),
      ('ins_tiers', 'tariff_tiers', 'INSERT', NULL, '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''insert'')))'),
      ('sel_tiers', 'tariff_tiers', 'SELECT', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_access_project(t.project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read'')))', NULL),
      ('upd_tiers', 'tariff_tiers', 'UPDATE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))'),
      ('del_tariffs', 'tariffs', 'DELETE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''delete'')', NULL),
      ('ins_tariffs', 'tariffs', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tariffs'', ''insert'')'),
      ('sel_tariffs', 'tariffs', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_tariffs', 'tariffs', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')'),
      ('del_wells', 'wells', 'DELETE', 'private.mizan_can_write_project(project_id, ''wells'', ''delete'')', NULL),
      ('ins_wells', 'wells', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''wells'', ''insert'')'),
      ('sel_wells', 'wells', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_wells', 'wells', 'UPDATE', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')')
  ) AS expected(policy_name, table_name, command_name, expected_qual, expected_check)
    ON p.schemaname='public'
   AND p.policyname=expected.policy_name
   AND p.tablename=expected.table_name
   AND p.cmd=expected.command_name
   AND p.roles=ARRAY['authenticated']::name[]
   AND p.permissive='PERMISSIVE'
   AND regexp_replace(coalesce(p.qual,''), '\s+', '', 'g') = regexp_replace(coalesce(expected.expected_qual,''), '\s+', '', 'g')
   AND regexp_replace(coalesce(p.with_check,''), '\s+', '', 'g') = regexp_replace(coalesce(expected.expected_check,''), '\s+', '', 'g');

  IF v_actual_count <> v_expected_count THEN
    RAISE EXCEPTION 'A3 RLS postflight failed: expected 67 exact policy identities, roles, commands, USING and WITH CHECK expressions; verified %', v_actual_count;
  END IF;

  SELECT count(*) INTO v_mismatch_count
  FROM (VALUES
      ('sel_ailogs', 'ai_logs', 'SELECT', 'private.mizan_is_platform_admin()', NULL),
      ('del_assets', 'assets', 'DELETE', 'private.mizan_can_write_project(project_id, ''assets'', ''delete'')', NULL),
      ('ins_assets', 'assets', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''assets'', ''insert'')'),
      ('sel_assets', 'assets', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_assets', 'assets', 'UPDATE', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')', 'private.mizan_can_write_project(project_id, ''assets'', ''update'')'),
      ('sel_audit', 'audit_logs', 'SELECT', '(private.mizan_is_platform_admin() OR (project_id IS NOT NULL AND private.mizan_can_access_project(project_id) AND private.mizan_has_permission(''audit.read'')))', NULL),
      ('ins_customers', 'customers', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''customers'', ''insert'')'),
      ('sel_customers', 'customers', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_customers', 'customers', 'UPDATE', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')', 'private.mizan_can_write_project(project_id, ''customers'', ''update'')'),
      ('del_faults', 'faults', 'DELETE', 'private.mizan_can_write_project(project_id, ''faults'', ''delete'')', NULL),
      ('ins_faults', 'faults', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''faults'', ''insert'')'),
      ('sel_faults', 'faults', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_faults', 'faults', 'UPDATE', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')', 'private.mizan_can_write_project(project_id, ''faults'', ''update'')'),
      ('del_ftasks', 'field_tasks', 'DELETE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''delete'')', NULL),
      ('ins_ftasks', 'field_tasks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''field_tasks'', ''insert'')'),
      ('sel_ftasks', 'field_tasks', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_ftasks', 'field_tasks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')', 'private.mizan_can_write_project(project_id, ''field_tasks'', ''update'')'),
      ('del_invoices', 'invoices', 'DELETE', 'private.mizan_can_write_project(project_id, ''invoices'', ''delete'')', NULL),
      ('ins_invoices', 'invoices', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''invoices'', ''insert'')'),
      ('sel_invoices', 'invoices', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_invoices', 'invoices', 'UPDATE', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')', 'private.mizan_can_write_project(project_id, ''invoices'', ''update'')'),
      ('del_kpi', 'kpi_snapshots', 'DELETE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''delete'')', NULL),
      ('ins_kpi', 'kpi_snapshots', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''insert'')'),
      ('sel_kpi', 'kpi_snapshots', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_kpi', 'kpi_snapshots', 'UPDATE', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')', 'private.mizan_can_write_project(project_id, ''kpi_snapshots'', ''update'')'),
      ('del_mwo', 'maintenance_work_orders', 'DELETE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''delete'')', NULL),
      ('ins_mwo', 'maintenance_work_orders', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''insert'')'),
      ('sel_mwo', 'maintenance_work_orders', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.control.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_mwo', 'maintenance_work_orders', 'UPDATE', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')', 'private.mizan_can_write_project(project_id, ''maintenance_work_orders'', ''update'')'),
      ('del_readings', 'meter_readings', 'DELETE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''delete'')', NULL),
      ('ins_readings', 'meter_readings', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meter_readings'', ''insert'')'),
      ('sel_readings', 'meter_readings', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_readings', 'meter_readings', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')', 'private.mizan_can_write_project(project_id, ''meter_readings'', ''update'')'),
      ('del_meters', 'meters', 'DELETE', 'private.mizan_can_write_project(project_id, ''meters'', ''delete'')', NULL),
      ('ins_meters', 'meters', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''meters'', ''insert'')'),
      ('sel_meters', 'meters', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_meters', 'meters', 'UPDATE', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')', 'private.mizan_can_write_project(project_id, ''meters'', ''update'')'),
      ('del_notifs', 'notifications', 'DELETE', 'private.mizan_can_write_project(project_id, ''notifications'', ''delete'')', NULL),
      ('ins_notifs', 'notifications', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''notifications'', ''insert'')'),
      ('sel_notifs', 'notifications', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_notifs', 'notifications', 'UPDATE', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')', 'private.mizan_can_write_project(project_id, ''notifications'', ''update'')'),
      ('del_payments', 'payments', 'DELETE', 'private.mizan_can_write_project(project_id, ''payments'', ''delete'')', NULL),
      ('ins_payments', 'payments', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''payments'', ''insert'')'),
      ('sel_payments', 'payments', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_payments', 'payments', 'UPDATE', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')', 'private.mizan_can_write_project(project_id, ''payments'', ''update'')'),
      ('delete_profile_admin', 'profiles', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_projects', 'projects', 'DELETE', 'private.mizan_is_platform_admin()', NULL),
      ('del_pumps', 'pumps', 'DELETE', 'private.mizan_can_write_project(project_id, ''pumps'', ''delete'')', NULL),
      ('ins_pumps', 'pumps', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''pumps'', ''insert'')'),
      ('sel_pumps', 'pumps', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_pumps', 'pumps', 'UPDATE', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')', 'private.mizan_can_write_project(project_id, ''pumps'', ''update'')'),
      ('del_tanks', 'tanks', 'DELETE', 'private.mizan_can_write_project(project_id, ''tanks'', ''delete'')', NULL),
      ('ins_tanks', 'tanks', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tanks'', ''insert'')'),
      ('sel_tanks', 'tanks', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_tanks', 'tanks', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')', 'private.mizan_can_write_project(project_id, ''tanks'', ''update'')'),
      ('del_tiers', 'tariff_tiers', 'DELETE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''delete'')))', NULL),
      ('ins_tiers', 'tariff_tiers', 'INSERT', NULL, '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''insert'')))'),
      ('sel_tiers', 'tariff_tiers', 'SELECT', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_access_project(t.project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read'')))', NULL),
      ('upd_tiers', 'tariff_tiers', 'UPDATE', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))', '(EXISTS (SELECT 1 FROM public.tariffs t WHERE t.id = tariff_tiers.tariff_id AND private.mizan_can_write_project(t.project_id, ''tariff_tiers'', ''update'')))'),
      ('del_tariffs', 'tariffs', 'DELETE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''delete'')', NULL),
      ('ins_tariffs', 'tariffs', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''tariffs'', ''insert'')'),
      ('sel_tariffs', 'tariffs', 'SELECT', '(private.mizan_can_access_project(project_id) AND private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))', NULL),
      ('upd_tariffs', 'tariffs', 'UPDATE', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')', 'private.mizan_can_write_project(project_id, ''tariffs'', ''update'')'),
      ('del_wells', 'wells', 'DELETE', 'private.mizan_can_write_project(project_id, ''wells'', ''delete'')', NULL),
      ('ins_wells', 'wells', 'INSERT', NULL, 'private.mizan_can_write_project(project_id, ''wells'', ''insert'')'),
      ('sel_wells', 'wells', 'SELECT', '(private.mizan_can_access_project(project_id) AND ((private.mizan_user_role() = ''central_governance'' AND private.mizan_has_permission(''governance.portfolio.read'')) OR (private.mizan_user_role() <> ''central_governance'' AND private.mizan_has_permission(''project.read''))))', NULL),
      ('upd_wells', 'wells', 'UPDATE', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')', 'private.mizan_can_write_project(project_id, ''wells'', ''update'')')
  ) AS expected(policy_name, table_name, command_name, expected_qual, expected_check)
  LEFT JOIN pg_policies p
    ON p.schemaname='public'
   AND p.policyname=expected.policy_name
   AND p.tablename=expected.table_name
  WHERE p.policyname IS NULL
     OR p.cmd <> expected.command_name
     OR p.roles <> ARRAY['authenticated']::name[]
     OR p.permissive <> 'PERMISSIVE'
     OR regexp_replace(coalesce(p.qual,''), '\s+', '', 'g') <> regexp_replace(coalesce(expected.expected_qual,''), '\s+', '', 'g')
     OR regexp_replace(coalesce(p.with_check,''), '\s+', '', 'g') <> regexp_replace(coalesce(expected.expected_check,''), '\s+', '', 'g');

  IF v_mismatch_count <> 0 THEN
    RAISE EXCEPTION 'A3 RLS postflight failed: % policy definitions differ from approved expressions', v_mismatch_count;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='audit_logs' AND policyname='ins_audit' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[] AND permissive='PERMISSIVE' AND regexp_replace(coalesce(with_check,''), '\s+', '', 'g') IN ('false','(false)'))
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='ai_logs' AND policyname='ins_ailogs' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[] AND permissive='PERMISSIVE' AND regexp_replace(coalesce(with_check,''), '\s+', '', 'g') IN ('false','(false)')) THEN
    RAISE EXCEPTION 'A3 RLS postflight failed: audit-log INSERT policies are not fail-closed';
  END IF;

  IF (SELECT count(*) FROM pg_policies WHERE schemaname='public' AND policyname='mizan_tenant_update') <> 15
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='service_interruptions' AND policyname='mizan_service_interruptions_select' AND cmd='SELECT' AND qual='private.mizan_can_access_project(project_id)')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='organizations' AND policyname='sel_orgs' AND cmd='SELECT' AND qual='true')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='districts' AND policyname='sel_districts' AND cmd='SELECT' AND qual='true')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='regions' AND policyname='sel_regions' AND cmd='SELECT' AND qual='true') THEN
    RAISE EXCEPTION 'A3 RLS postflight failed: one or more explicitly preserved B/C policies changed';
  END IF;

  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers' AND policyname='del_customers') THEN
    RAISE EXCEPTION 'A3 RLS postflight failed: out-of-scope customers.del_customers was created';
  END IF;
END
$a3_verify$;


COMMIT;

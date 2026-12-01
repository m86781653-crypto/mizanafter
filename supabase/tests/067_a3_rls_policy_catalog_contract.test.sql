BEGIN;
SELECT plan(11);

SELECT is(
  (SELECT count(*)::integer
   FROM pg_policies
   WHERE schemaname='public'
     AND (policyname, tablename) IN (
       ('sel_ailogs','ai_logs'),
       ('del_assets','assets'),('ins_assets','assets'),('sel_assets','assets'),('upd_assets','assets'),
       ('sel_audit','audit_logs'),
       ('ins_customers','customers'),('sel_customers','customers'),('upd_customers','customers'),
       ('del_faults','faults'),('ins_faults','faults'),('sel_faults','faults'),('upd_faults','faults'),
       ('del_ftasks','field_tasks'),('ins_ftasks','field_tasks'),('sel_ftasks','field_tasks'),('upd_ftasks','field_tasks'),
       ('del_invoices','invoices'),('ins_invoices','invoices'),('sel_invoices','invoices'),('upd_invoices','invoices'),
       ('del_kpi','kpi_snapshots'),('ins_kpi','kpi_snapshots'),('sel_kpi','kpi_snapshots'),('upd_kpi','kpi_snapshots'),
       ('del_mwo','maintenance_work_orders'),('ins_mwo','maintenance_work_orders'),('sel_mwo','maintenance_work_orders'),('upd_mwo','maintenance_work_orders'),
       ('del_readings','meter_readings'),('ins_readings','meter_readings'),('sel_readings','meter_readings'),('upd_readings','meter_readings'),
       ('del_meters','meters'),('ins_meters','meters'),('sel_meters','meters'),('upd_meters','meters'),
       ('del_notifs','notifications'),('ins_notifs','notifications'),('sel_notifs','notifications'),('upd_notifs','notifications'),
       ('del_payments','payments'),('ins_payments','payments'),('sel_payments','payments'),('upd_payments','payments'),
       ('delete_profile_admin','profiles'),('del_projects','projects'),
       ('del_pumps','pumps'),('ins_pumps','pumps'),('sel_pumps','pumps'),('upd_pumps','pumps'),
       ('del_tanks','tanks'),('ins_tanks','tanks'),('sel_tanks','tanks'),('upd_tanks','tanks'),
       ('del_tiers','tariff_tiers'),('ins_tiers','tariff_tiers'),('sel_tiers','tariff_tiers'),('upd_tiers','tariff_tiers'),
       ('del_tariffs','tariffs'),('ins_tariffs','tariffs'),('sel_tariffs','tariffs'),('upd_tariffs','tariffs'),
       ('del_wells','wells'),('ins_wells','wells'),('sel_wells','wells'),('upd_wells','wells')
     )),
  67,
  'the approved 67 A policies exist exactly once on their approved tables'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND (policyname,tablename) IN (
        ('sel_ailogs','ai_logs'),('del_assets','assets'),('ins_assets','assets'),('sel_assets','assets'),('upd_assets','assets'),
        ('sel_audit','audit_logs'),('ins_customers','customers'),('sel_customers','customers'),('upd_customers','customers'),
        ('del_faults','faults'),('ins_faults','faults'),('sel_faults','faults'),('upd_faults','faults'),
        ('del_ftasks','field_tasks'),('ins_ftasks','field_tasks'),('sel_ftasks','field_tasks'),('upd_ftasks','field_tasks'),
        ('del_invoices','invoices'),('ins_invoices','invoices'),('sel_invoices','invoices'),('upd_invoices','invoices'),
        ('del_kpi','kpi_snapshots'),('ins_kpi','kpi_snapshots'),('sel_kpi','kpi_snapshots'),('upd_kpi','kpi_snapshots'),
        ('del_mwo','maintenance_work_orders'),('ins_mwo','maintenance_work_orders'),('sel_mwo','maintenance_work_orders'),('upd_mwo','maintenance_work_orders'),
        ('del_readings','meter_readings'),('ins_readings','meter_readings'),('sel_readings','meter_readings'),('upd_readings','meter_readings'),
        ('del_meters','meters'),('ins_meters','meters'),('sel_meters','meters'),('upd_meters','meters'),
        ('del_notifs','notifications'),('ins_notifs','notifications'),('sel_notifs','notifications'),('upd_notifs','notifications'),
        ('del_payments','payments'),('ins_payments','payments'),('sel_payments','payments'),('upd_payments','payments'),
        ('delete_profile_admin','profiles'),('del_projects','projects'),
        ('del_pumps','pumps'),('ins_pumps','pumps'),('sel_pumps','pumps'),('upd_pumps','pumps'),
        ('del_tanks','tanks'),('ins_tanks','tanks'),('sel_tanks','tanks'),('upd_tanks','tanks'),
        ('del_tiers','tariff_tiers'),('ins_tiers','tariff_tiers'),('sel_tiers','tariff_tiers'),('upd_tiers','tariff_tiers'),
        ('del_tariffs','tariffs'),('ins_tariffs','tariffs'),('sel_tariffs','tariffs'),('upd_tariffs','tariffs'),
        ('del_wells','wells'),('ins_wells','wells'),('sel_wells','wells'),('upd_wells','wells')
      )
      AND (roles <> ARRAY['authenticated']::name[] OR permissive <> 'PERMISSIVE')
  ),
  'all 67 A policies target authenticated and remain PERMISSIVE'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='audit_logs'
    AND policyname='ins_audit' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[]
    AND permissive='PERMISSIVE' AND lower(coalesce(with_check,'')) IN ('false','(false)'))
  AND EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='ai_logs'
    AND policyname='ins_ailogs' AND cmd='INSERT' AND roles=ARRAY['authenticated']::name[]
    AND permissive='PERMISSIVE' AND lower(coalesce(with_check,'')) IN ('false','(false)')),
  'audit_logs and ai_logs INSERT policies are fail-closed'
);

SELECT ok(
  NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='customers' AND policyname='del_customers'),
  'the out-of-scope customers.del_customers policy remains absent'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies WHERE schemaname='public' AND policyname='mizan_tenant_update'),
  15,
  'all 15 pre-existing B update policies remain present'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='service_interruptions'
    AND policyname='mizan_service_interruptions_select' AND cmd='SELECT'
    AND roles=ARRAY['authenticated']::name[]
    AND qual='private.mizan_can_access_project(project_id)'),
  'the approved B service-interruption SELECT policy remains unchanged'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='organizations'
    AND policyname='sel_orgs' AND cmd='SELECT' AND qual='true')
  AND EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='districts'
    AND policyname='sel_districts' AND cmd='SELECT' AND qual='true')
  AND EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='regions'
    AND policyname='sel_regions' AND cmd='SELECT' AND qual='true'),
  'the three explicitly preserved C reference SELECT policies remain unchanged'
);

SELECT ok(
  NOT has_table_privilege('anon','public.audit_logs','INSERT')
  AND NOT has_table_privilege('authenticated','public.audit_logs','INSERT')
  AND NOT has_table_privilege('anon','public.audit_logs','UPDATE')
  AND NOT has_table_privilege('authenticated','public.audit_logs','UPDATE')
  AND NOT has_table_privilege('anon','public.audit_logs','DELETE')
  AND NOT has_table_privilege('authenticated','public.audit_logs','DELETE'),
  'audit_logs has no effective direct client DML privileges'
);

SELECT ok(
  NOT has_table_privilege('anon','public.ai_logs','INSERT')
  AND NOT has_table_privilege('authenticated','public.ai_logs','INSERT')
  AND NOT has_table_privilege('anon','public.ai_logs','UPDATE')
  AND NOT has_table_privilege('authenticated','public.ai_logs','UPDATE')
  AND NOT has_table_privilege('anon','public.ai_logs','DELETE')
  AND NOT has_table_privilege('authenticated','public.ai_logs','DELETE'),
  'ai_logs has no effective direct client DML privileges'
);

SELECT ok(
  to_regprocedure('private.mizan_can_access_project(uuid)') IS NOT NULL
  AND to_regprocedure('private.mizan_can_write_project(uuid,text,text)') IS NOT NULL
  AND to_regprocedure('private.mizan_user_role()') IS NOT NULL
  AND to_regprocedure('private.mizan_has_permission(text)') IS NOT NULL
  AND to_regprocedure('private.mizan_is_platform_admin()') IS NOT NULL,
  'the five required authorization helpers remain available'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND policyname IN (
        'upd_assets','upd_customers','upd_faults','upd_ftasks','upd_invoices','upd_kpi',
        'upd_mwo','upd_readings','upd_meters','upd_notifs','upd_payments','upd_pumps',
        'upd_tanks','upd_tiers','upd_tariffs','upd_wells'
      )
      AND cmd='UPDATE'
      AND (
        coalesce(qual,'') NOT LIKE '%mizan_can_write_project%'
        OR coalesce(with_check,'') NOT LIKE '%mizan_can_write_project%'
      )
  ),
  'all table-scoped A UPDATE policies retain both USING and WITH CHECK authorization helpers'
);

SELECT * FROM finish();
ROLLBACK;

-- Remove direct service_role table privileges from all application-owned public tables.
-- Supabase's service_role is intentionally not used by the browser client or the
-- current user-authenticated Edge Function path. Controlled SECURITY DEFINER
-- routines remain the only approved server-side elevation boundary.
BEGIN;

DO $guard$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'ai_logs',
    'assets',
    'audit_logs',
    'customers',
    'districts',
    'faults',
    'field_tasks',
    'invoices',
    'kpi_snapshots',
    'maintenance_work_orders',
    'meter_readings',
    'meters',
    'mizan_permissions',
    'mizan_role_catalog',
    'mizan_role_permissions',
    'notifications',
    'organizations',
    'payments',
    'profiles',
    'project_seq_counters',
    'projects',
    'pump_operation_cycles',
    'pumps',
    'regions',
    'seq_counters',
    'service_interruptions',
    'tanks',
    'tariff_tiers',
    'tariffs',
    'tenants',
    'water_production_meters',
    'water_production_readings',
    'wells'
  ] LOOP
    IF to_regclass('public.' || quote_ident(table_name)) IS NULL THEN
      RAISE EXCEPTION 'Required application table public.% is missing; refusing partial privilege hardening', table_name;
    END IF;
  END LOOP;
END
$guard$;

REVOKE ALL PRIVILEGES ON TABLE
  public.ai_logs,
  public.assets,
  public.audit_logs,
  public.customers,
  public.districts,
  public.faults,
  public.field_tasks,
  public.invoices,
  public.kpi_snapshots,
  public.maintenance_work_orders,
  public.meter_readings,
  public.meters,
  public.mizan_permissions,
  public.mizan_role_catalog,
  public.mizan_role_permissions,
  public.notifications,
  public.organizations,
  public.payments,
  public.profiles,
  public.project_seq_counters,
  public.projects,
  public.pump_operation_cycles,
  public.pumps,
  public.regions,
  public.seq_counters,
  public.service_interruptions,
  public.tanks,
  public.tariff_tiers,
  public.tariffs,
  public.tenants,
  public.water_production_meters,
  public.water_production_readings,
  public.wells
FROM service_role;

-- Prevent postgres-owned application tables created in the future from
-- inheriting default table privileges for service_role.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL PRIVILEGES ON TABLES FROM service_role;

DO $verify$
DECLARE
  table_name text;
  privilege_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'ai_logs',
    'assets',
    'audit_logs',
    'customers',
    'districts',
    'faults',
    'field_tasks',
    'invoices',
    'kpi_snapshots',
    'maintenance_work_orders',
    'meter_readings',
    'meters',
    'mizan_permissions',
    'mizan_role_catalog',
    'mizan_role_permissions',
    'notifications',
    'organizations',
    'payments',
    'profiles',
    'project_seq_counters',
    'projects',
    'pump_operation_cycles',
    'pumps',
    'regions',
    'seq_counters',
    'service_interruptions',
    'tanks',
    'tariff_tiers',
    'tariffs',
    'tenants',
    'water_production_meters',
    'water_production_readings',
    'wells'
  ] LOOP
    FOREACH privilege_name IN ARRAY ARRAY[
      'SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE',
      'REFERENCES', 'TRIGGER', 'MAINTAIN'
    ] LOOP
      IF has_table_privilege('service_role', to_regclass('public.' || quote_ident(table_name)), privilege_name) THEN
        RAISE EXCEPTION 'service_role retains % on public.%', privilege_name, table_name;
      END IF;
    END LOOP;
  END LOOP;

  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    JOIN pg_namespace n ON n.oid = d.defaclnamespace
    CROSS JOIN LATERAL aclexplode(d.defaclacl) acl
    WHERE d.defaclrole = (SELECT oid FROM pg_roles WHERE rolname = 'postgres')
      AND n.nspname = 'public'
      AND d.defaclobjtype = 'r'
      AND acl.grantee = (SELECT oid FROM pg_roles WHERE rolname = 'service_role')
  ) THEN
    RAISE EXCEPTION 'postgres default privileges still grant service_role access to future public tables';
  END IF;
END
$verify$;

COMMIT;

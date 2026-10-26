BEGIN;
SELECT plan(3);

WITH application_tables(table_name) AS (
  VALUES
    ('ai_logs'),
    ('assets'),
    ('audit_logs'),
    ('customers'),
    ('districts'),
    ('faults'),
    ('field_tasks'),
    ('invoices'),
    ('kpi_snapshots'),
    ('maintenance_work_orders'),
    ('meter_readings'),
    ('meters'),
    ('mizan_permissions'),
    ('mizan_role_catalog'),
    ('mizan_role_permissions'),
    ('notifications'),
    ('organizations'),
    ('payments'),
    ('profiles'),
    ('project_seq_counters'),
    ('projects'),
    ('pump_operation_cycles'),
    ('pumps'),
    ('regions'),
    ('seq_counters'),
    ('service_interruptions'),
    ('tanks'),
    ('tariff_tiers'),
    ('tariffs'),
    ('tenants'),
    ('water_production_meters'),
    ('water_production_readings'),
    ('wells')
)
SELECT is(
  (SELECT count(*)::bigint FROM application_tables t
   WHERE to_regclass('public.' || quote_ident(t.table_name)) IS NOT NULL),
  33::bigint,
  'all expected application tables exist for the ACL contract'
);

WITH application_tables(table_name) AS (
  VALUES
    ('ai_logs'),
    ('assets'),
    ('audit_logs'),
    ('customers'),
    ('districts'),
    ('faults'),
    ('field_tasks'),
    ('invoices'),
    ('kpi_snapshots'),
    ('maintenance_work_orders'),
    ('meter_readings'),
    ('meters'),
    ('mizan_permissions'),
    ('mizan_role_catalog'),
    ('mizan_role_permissions'),
    ('notifications'),
    ('organizations'),
    ('payments'),
    ('profiles'),
    ('project_seq_counters'),
    ('projects'),
    ('pump_operation_cycles'),
    ('pumps'),
    ('regions'),
    ('seq_counters'),
    ('service_interruptions'),
    ('tanks'),
    ('tariff_tiers'),
    ('tariffs'),
    ('tenants'),
    ('water_production_meters'),
    ('water_production_readings'),
    ('wells')
),
privileges(privilege_name) AS (
  VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE'),
         ('REFERENCES'), ('TRIGGER'), ('MAINTAIN')
)
SELECT is(
  (SELECT count(*)::bigint
   FROM application_tables t
   CROSS JOIN privileges p
   WHERE has_table_privilege(
     'service_role',
     to_regclass('public.' || quote_ident(t.table_name)),
     p.privilege_name
   )),
  0::bigint,
  'service_role has no effective direct table privileges on application-owned public tables'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM pg_default_acl d
   JOIN pg_namespace n ON n.oid = d.defaclnamespace
   CROSS JOIN LATERAL aclexplode(d.defaclacl) acl
   WHERE d.defaclrole = (SELECT oid FROM pg_roles WHERE rolname = 'postgres')
     AND n.nspname = 'public'
     AND d.defaclobjtype = 'r'
     AND acl.grantee = (SELECT oid FROM pg_roles WHERE rolname = 'service_role')),
  0::bigint,
  'postgres default privileges do not grant service_role access to future public tables'
);

SELECT * FROM finish();
ROLLBACK;

-- Least-privilege hardening: PostgreSQL 17 MAINTAIN is not needed by API roles.
-- Deliberately preserve service_role privileges on public application tables.
BEGIN;

DO $guard$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'pump_operation_cycles',
    'water_production_meters',
    'water_production_readings'
  ] LOOP
    IF to_regclass('public.' || quote_ident(table_name)) IS NULL THEN
      RAISE EXCEPTION 'Required application table public.% is missing; refusing partial ACL hardening', table_name;
    END IF;
  END LOOP;
END
$guard$;

REVOKE MAINTAIN ON TABLE
  public.pump_operation_cycles,
  public.water_production_meters,
  public.water_production_readings
FROM anon, authenticated;

DO $verify$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'pump_operation_cycles',
    'water_production_meters',
    'water_production_readings'
  ] LOOP
    IF has_table_privilege('anon', to_regclass('public.' || quote_ident(table_name)), 'MAINTAIN') THEN
      RAISE EXCEPTION 'anon retains MAINTAIN on public.%', table_name;
    END IF;
    IF has_table_privilege('authenticated', to_regclass('public.' || quote_ident(table_name)), 'MAINTAIN') THEN
      RAISE EXCEPTION 'authenticated retains MAINTAIN on public.%', table_name;
    END IF;
  END LOOP;
END
$verify$;

COMMIT;

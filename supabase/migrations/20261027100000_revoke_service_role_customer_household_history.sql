-- MIZAN AI: private tenant history is backend-only and deny-by-default.
-- Revoke the explicit service_role table grant. Trusted SECURITY DEFINER routines
-- owned by postgres continue to execute their database logic without a direct
-- service_role table grant; client roles remain without direct table privileges.
BEGIN;

DO $guard$
BEGIN
  IF to_regclass('private.customer_household_history') IS NULL THEN
    RAISE EXCEPTION 'Required table private.customer_household_history is missing; refusing ACL change';
  END IF;

  IF (SELECT relrowsecurity FROM pg_class WHERE oid = 'private.customer_household_history'::regclass) IS DISTINCT FROM TRUE THEN
    RAISE EXCEPTION 'RLS must remain enabled on private.customer_household_history';
  END IF;
END
$guard$;

REVOKE ALL PRIVILEGES ON TABLE private.customer_household_history FROM service_role;

DO $verify$
BEGIN
  IF has_table_privilege('service_role', 'private.customer_household_history', 'SELECT')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'INSERT')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'UPDATE')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'DELETE')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'TRUNCATE')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'REFERENCES')
     OR has_table_privilege('service_role', 'private.customer_household_history', 'TRIGGER') THEN
    RAISE EXCEPTION 'service_role still has a direct table privilege on private.customer_household_history';
  END IF;
END
$verify$;

COMMIT;

-- MIZAN AI: revoke all direct table privileges from service_role.
-- Production is expected to already contain this live table. The clean-room
-- CI migration chain intentionally does not reconstruct live-only tables, so
-- absence is tolerated there; production release is accepted only after the
-- separate read-only ACL verification confirms the table exists and privileges
-- are absent.
BEGIN;

DO $revoke$
BEGIN
  IF to_regclass('private.customer_household_history') IS NULL THEN
    RAISE NOTICE 'Skipping private.customer_household_history ACL change: table absent in clean-room database';
    RETURN;
  END IF;

  IF (SELECT relrowsecurity
      FROM pg_class
      WHERE oid = 'private.customer_household_history'::regclass) IS DISTINCT FROM TRUE THEN
    RAISE EXCEPTION 'RLS must remain enabled on private.customer_household_history';
  END IF;

  EXECUTE 'REVOKE ALL PRIVILEGES ON TABLE private.customer_household_history FROM service_role';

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
$revoke$;

COMMIT;

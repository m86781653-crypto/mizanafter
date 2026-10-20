-- Enable row-level security on private operational tables that must not be
-- directly accessible through PostgREST. No client table privileges or policies
-- are granted here; access remains through reviewed SECURITY DEFINER routines
-- owned by postgres. Do not FORCE ROW LEVEL SECURITY: that would change owner
-- semantics and can break existing routines.
BEGIN;

ALTER TABLE private.subtenant_user_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.admin_password_reset_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.customer_household_history ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT n.nspname, c.relname, c.relrowsecurity, c.relforcerowsecurity
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'private'
      AND c.relname IN (
        'subtenant_user_slots',
        'admin_password_reset_tokens',
        'customer_household_history'
      )
      AND c.relkind = 'r'
  LOOP
    IF NOT r.relrowsecurity OR r.relforcerowsecurity THEN
      RAISE EXCEPTION 'Unexpected RLS state for %.% (enabled %, forced %)',
        r.nspname, r.relname, r.relrowsecurity, r.relforcerowsecurity;
    END IF;
  END LOOP;

  IF (
    SELECT count(*)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'private'
      AND c.relname IN (
        'subtenant_user_slots',
        'admin_password_reset_tokens',
        'customer_household_history'
      )
      AND c.relkind = 'r'
      AND c.relrowsecurity
      AND NOT c.relforcerowsecurity
  ) <> 3 THEN
    RAISE EXCEPTION 'Private-table RLS verification failed';
  END IF;
END
$$;

COMMIT;

-- Enable row-level security on private operational tables that exist in the
-- reproducible migration chain. No client table privileges or policies are
-- granted here; access remains through reviewed SECURITY DEFINER routines
-- owned by postgres. Do not FORCE ROW LEVEL SECURITY: that would change owner
-- semantics and can break existing routines.
--
-- Schema-drift evidence (2026-10-21):
--   private.subtenant_user_slots is created by
--   20260926233000_secure_subtenant_provisioning_without_service_role.sql.
--   private.admin_password_reset_tokens and private.customer_household_history
--   exist in the live database but no CREATE TABLE migration for either object
--   was found in the repair branch's migration chain. They are therefore
--   conditionally hardened here only when present. This compatibility guard
--   does NOT establish that those live-only tables are reproducible from source;
--   that remains a separate schema-drift/release item and must not be marked
--   resolved until their authoritative definitions are recovered and versioned.
BEGIN;

ALTER TABLE private.subtenant_user_slots ENABLE ROW LEVEL SECURITY;

DO $rls$
DECLARE
  v_table text;
  v_rel regclass;
  v_rls boolean;
  v_force boolean;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'admin_password_reset_tokens',
    'customer_household_history'
  ]
  LOOP
    v_rel := to_regclass(format('%I.%I', 'private', v_table));
    IF v_rel IS NOT NULL THEN
      EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', v_rel);
    END IF;
  END LOOP;

  -- The reproducible table is mandatory; do not silently skip it.
  SELECT c.relrowsecurity, c.relforcerowsecurity
    INTO v_rls, v_force
  FROM pg_class c
  WHERE c.oid = 'private.subtenant_user_slots'::regclass
    AND c.relkind = 'r';

  IF NOT FOUND OR NOT v_rls OR v_force THEN
    RAISE EXCEPTION
      'Unexpected RLS state for private.subtenant_user_slots (enabled %, forced %)',
      v_rls, v_force;
  END IF;

  -- Verify each optional live-only table if it exists in this database.
  FOREACH v_table IN ARRAY ARRAY[
    'admin_password_reset_tokens',
    'customer_household_history'
  ]
  LOOP
    v_rel := to_regclass(format('%I.%I', 'private', v_table));
    IF v_rel IS NOT NULL THEN
      SELECT c.relrowsecurity, c.relforcerowsecurity
        INTO v_rls, v_force
      FROM pg_class c
      WHERE c.oid = v_rel AND c.relkind = 'r';

      IF NOT FOUND OR NOT v_rls OR v_force THEN
        RAISE EXCEPTION
          'Unexpected RLS state for private.% (enabled %, forced %)',
          v_table, v_rls, v_force;
      END IF;
    END IF;
  END LOOP;
END
$rls$;

COMMIT;

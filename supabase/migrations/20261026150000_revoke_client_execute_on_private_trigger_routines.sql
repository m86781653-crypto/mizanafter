-- MIZAN AI — Remove default client EXECUTE grants from private trigger-only SECURITY DEFINER functions.
-- This migration changes function ACLs only; it does not change function bodies,
-- trigger definitions, data, schema usage, or production deployment state.
-- PostGIS accepted-risk scope is explicitly excluded.

BEGIN;

DO $migration$
DECLARE
  v_function regprocedure;
  v_identity text;
BEGIN
  FOREACH v_identity IN ARRAY ARRAY[
    'private.mizan_household_history_sync()',
    'private.mizan_validate_production_measurement_scope()'
  ]
  LOOP
    v_function := to_regprocedure(v_identity);
    IF v_function IS NOT NULL THEN
      IF NOT EXISTS (
        SELECT 1
        FROM pg_proc p
        WHERE p.oid = v_function
          AND p.prorettype = 'trigger'::regtype
          AND p.prosecdef
      ) THEN
        RAISE EXCEPTION
          'Unexpected function identity/type/security for %; refusing ACL change',
          v_identity;
      END IF;

      EXECUTE format(
        'REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated',
        v_function
      );
    END IF;
  END LOOP;
END
$migration$;

COMMIT;

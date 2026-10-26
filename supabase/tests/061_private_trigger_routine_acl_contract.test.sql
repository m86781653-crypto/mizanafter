BEGIN;
SELECT plan(6);

SELECT ok(
  to_regprocedure('private.mizan_household_history_sync()') IS NULL
  OR (
    NOT has_function_privilege('anon', 'private.mizan_household_history_sync()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.mizan_household_history_sync()', 'EXECUTE')
  ),
  'household-history trigger routine is not directly executable by client roles when present'
);

SELECT ok(
  to_regprocedure('private.mizan_validate_production_measurement_scope()') IS NULL
  OR (
    NOT has_function_privilege('anon', 'private.mizan_validate_production_measurement_scope()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.mizan_validate_production_measurement_scope()', 'EXECUTE')
  ),
  'production-measurement trigger routine is not directly executable by client roles when present'
);

SELECT ok(
  to_regprocedure('private.mizan_household_history_sync()') IS NULL
  OR (
    (SELECT p.prorettype = 'trigger'::regtype AND p.prosecdef
     FROM pg_proc p WHERE p.oid = to_regprocedure('private.mizan_household_history_sync()'))
  ),
  'household-history routine retains its trigger-only SECURITY DEFINER identity'
);

SELECT ok(
  to_regprocedure('private.mizan_validate_production_measurement_scope()') IS NULL
  OR (
    (SELECT p.prorettype = 'trigger'::regtype AND p.prosecdef
     FROM pg_proc p WHERE p.oid = to_regprocedure('private.mizan_validate_production_measurement_scope()'))
  ),
  'production-measurement routine retains its trigger-only SECURITY DEFINER identity'
);

SELECT ok(
  NOT has_schema_privilege('anon', 'private', 'USAGE'),
  'private schema remains unavailable to anon'
);

SELECT ok(
  has_schema_privilege('authenticated', 'private', 'USAGE')
  OR NOT EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='private' AND p.prosecdef
      AND has_function_privilege('authenticated',p.oid,'EXECUTE')
  ),
  'authenticated private-schema access is not removed while authorized invoker dependencies remain'
);

SELECT * FROM finish();
ROLLBACK;

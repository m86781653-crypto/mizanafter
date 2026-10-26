BEGIN;
SELECT plan(7);

SELECT ok(
  to_regclass('private.customer_household_history') IS NOT NULL,
  'private customer household history table exists'
);

SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE oid='private.customer_household_history'::regclass),
  'RLS remains enabled on private customer household history'
);

SELECT ok(
  NOT has_table_privilege('service_role','private.customer_household_history','SELECT'),
  'service_role cannot SELECT private household history directly'
);

SELECT ok(
  NOT has_table_privilege('service_role','private.customer_household_history','INSERT')
  AND NOT has_table_privilege('service_role','private.customer_household_history','UPDATE')
  AND NOT has_table_privilege('service_role','private.customer_household_history','DELETE'),
  'service_role cannot INSERT, UPDATE, or DELETE private household history directly'
);

SELECT ok(
  NOT has_table_privilege('service_role','private.customer_household_history','TRUNCATE')
  AND NOT has_table_privilege('service_role','private.customer_household_history','REFERENCES')
  AND NOT has_table_privilege('service_role','private.customer_household_history','TRIGGER'),
  'service_role has no other direct table privileges'
);

SELECT ok(
  NOT has_table_privilege('anon','private.customer_household_history','SELECT')
  AND NOT has_table_privilege('authenticated','private.customer_household_history','SELECT')
  AND NOT has_table_privilege('anon','private.customer_household_history','INSERT')
  AND NOT has_table_privilege('authenticated','private.customer_household_history','INSERT')
  AND NOT has_table_privilege('anon','private.customer_household_history','UPDATE')
  AND NOT has_table_privilege('authenticated','private.customer_household_history','UPDATE')
  AND NOT has_table_privilege('anon','private.customer_household_history','DELETE')
  AND NOT has_table_privilege('authenticated','private.customer_household_history','DELETE'),
  'anon and authenticated have no direct table access'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid=t.tgrelid
    JOIN pg_namespace n ON n.oid=c.relnamespace
    JOIN pg_proc p ON p.oid=t.tgfoid
    WHERE NOT t.tgisinternal
      AND n.nspname='public'
      AND c.relname='customers'
      AND t.tgname='trg_customer_household_history'
      AND p.oid='private.mizan_household_history_sync()'::regprocedure
      AND p.prosecdef
      AND pg_get_userbyid(p.proowner)='postgres'
  ),
  'trusted postgres-owned SECURITY DEFINER trigger remains wired to customer writes'
);

SELECT * FROM finish();
ROLLBACK;

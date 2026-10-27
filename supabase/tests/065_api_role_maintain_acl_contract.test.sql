BEGIN;
SELECT plan(4);

SELECT is(
  (SELECT count(*)::bigint
   FROM (VALUES
     ('pump_operation_cycles'),
     ('water_production_meters'),
     ('water_production_readings')
   ) AS expected(table_name)
   WHERE to_regclass('public.' || quote_ident(table_name)) IS NOT NULL),
  3::bigint,
  'all three application tables exist'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM (VALUES
     ('pump_operation_cycles'),
     ('water_production_meters'),
     ('water_production_readings')
   ) AS expected(table_name)
   WHERE has_table_privilege('anon', to_regclass('public.' || quote_ident(table_name)), 'MAINTAIN')),
  0::bigint,
  'anon has no MAINTAIN privilege on application tables'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM (VALUES
     ('pump_operation_cycles'),
     ('water_production_meters'),
     ('water_production_readings')
   ) AS expected(table_name)
   WHERE has_table_privilege('authenticated', to_regclass('public.' || quote_ident(table_name)), 'MAINTAIN')),
  0::bigint,
  'authenticated has no MAINTAIN privilege on application tables'
);

SELECT is(
  (SELECT count(*)::bigint
   FROM (VALUES
     ('pump_operation_cycles'),
     ('water_production_meters'),
     ('water_production_readings')
   ) AS expected(table_name)
   WHERE (SELECT relrowsecurity FROM pg_class WHERE oid=to_regclass('public.' || quote_ident(table_name))) IS TRUE),
  3::bigint,
  'RLS remains enabled on all three application tables'
);

SELECT * FROM finish();
ROLLBACK;

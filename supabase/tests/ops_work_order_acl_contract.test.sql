BEGIN;

SELECT plan(7);

SELECT ok(
  NOT has_table_privilege('authenticated','public.maintenance_work_orders','INSERT')
  AND NOT has_any_column_privilege('authenticated','public.maintenance_work_orders','INSERT'),
  'A01: authenticated cannot directly insert work orders'
);

SELECT ok(
  NOT has_table_privilege('authenticated','public.maintenance_work_orders','UPDATE')
  AND NOT has_any_column_privilege('authenticated','public.maintenance_work_orders','UPDATE'),
  'A02: authenticated cannot directly update work orders'
);

SELECT ok(
  NOT has_table_privilege('authenticated','public.maintenance_work_orders','DELETE'),
  'A03: authenticated cannot directly delete work orders'
);

SELECT ok(
  NOT has_table_privilege('authenticated','public.maintenance_work_orders','TRUNCATE'),
  'A04: authenticated cannot truncate work orders'
);

SELECT ok(
  NOT has_table_privilege('anon','public.maintenance_work_orders','INSERT,UPDATE,DELETE,TRUNCATE')
  AND NOT has_any_column_privilege('anon','public.maintenance_work_orders','INSERT,UPDATE'),
  'A05: anon has no direct work order write privileges'
);

SELECT ok(
  has_table_privilege('authenticated','public.maintenance_work_orders','SELECT'),
  'A06: authenticated retains governed read access'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_class c
    WHERE c.oid='public.maintenance_work_orders'::regclass
      AND c.relrowsecurity
  ),
  'A07: work order row level security remains enabled'
);

SELECT * FROM finish();
ROLLBACK;

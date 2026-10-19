BEGIN;
SELECT plan(3);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public'
      AND table_name='audit_logs'
      AND column_name='event_id'
      AND data_type='uuid'
  ),
  'audit log event_id exists as a UUID'
);

SELECT ok(
  (SELECT column_default LIKE '%gen_random_uuid%'
   FROM information_schema.columns
   WHERE table_schema='public' AND table_name='audit_logs' AND column_name='event_id'),
  'audit log event_id receives a server-generated default'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname='public'
      AND tablename='audit_logs'
      AND indexname='ux_audit_logs_event_id'
      AND indexdef LIKE '%UNIQUE INDEX%'
  ),
  'audit event identifiers are unique when present'
);

SELECT * FROM finish();
ROLLBACK;

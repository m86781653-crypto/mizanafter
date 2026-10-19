BEGIN;
SELECT plan(4);

SELECT ok(
  pg_get_functiondef('public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'::regprocedure)
    LIKE '%v_timezone%'
  AND pg_get_functiondef('public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'::regprocedure)
    LIKE '%t.timezone%',
  'MRX capture reads the project tenant timezone'
);

SELECT ok(
  pg_get_functiondef('public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'::regprocedure)
    LIKE '%at time zone v_timezone%',
  'MRX duplicate-day and invoice date calculations use the tenant timezone'
);

SELECT ok(
  pg_get_functiondef('private.mizan_issue_invoice_for_reading(uuid,date,date)'::regprocedure)
    LIKE '%v_timezone%'
  AND pg_get_functiondef('private.mizan_issue_invoice_for_reading(uuid,date,date)'::regprocedure)
    LIKE '%t.timezone%',
  'invoice billing period reads the project tenant timezone'
);

SELECT ok(
  pg_get_functiondef('private.mizan_issue_invoice_for_reading(uuid,date,date)'::regprocedure)
    LIKE '%at time zone v_timezone%',
  'invoice period fallback dates use the same tenant timezone'
);

SELECT * FROM finish();
ROLLBACK;

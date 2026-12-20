-- §10.3: retain the existing trigger binding and invoker privileges.
BEGIN;

CREATE OR REPLACE FUNCTION private.mizan_reject_period_closure_mutation()
RETURNS pg_catalog.trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'PERIOD_CLOSURE_IMMUTABLE' USING ERRCODE = '55000';
END;
$$;

REVOKE ALL ON FUNCTION private.mizan_reject_period_closure_mutation()
  FROM PUBLIC, anon, authenticated, service_role;

COMMIT;

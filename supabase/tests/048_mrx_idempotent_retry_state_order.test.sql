-- Retry recovery must preserve current authorization while resolving already committed captures
-- before mutable meter status checks. This prevents an accepted capture from becoming unrecoverable
-- solely because the meter was deactivated before the client received its acknowledgement.
begin;
select plan(1);

do $$
declare
  v_def text;
  v_auth integer;
  v_permission integer;
  v_existing_capture integer;
  v_inactive_guard integer;
  v_insert integer;
begin
  select regexp_replace(pg_get_functiondef(to_regprocedure(
    'public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'
  )), E'\\s+', ' ', 'g') into v_def;
  if v_def is null then raise exception 'MRX_CAPTURE_RPC_MISSING'; end if;

  v_auth := position('AUTH_REQUIRED' in v_def);
  v_permission := position('METER_CAPTURE_FORBIDDEN' in v_def);
  v_existing_capture := position('where client_capture_id=p_client_capture_id and meter_id=p_meter_id' in v_def);
  v_inactive_guard := position('METER_NOT_ACTIVE' in v_def);
  v_insert := position('insert into public.meter_readings(' in v_def);

  if v_auth = 0 or v_permission = 0 or v_existing_capture = 0 or v_inactive_guard = 0 or v_insert = 0 then
    raise exception 'MRX_IDEMPOTENT_RETRY_GUARDS_MISSING';
  end if;
  if not (v_auth < v_permission and v_permission < v_existing_capture
      and v_existing_capture < v_inactive_guard and v_inactive_guard < v_insert) then
    raise exception 'MRX_IDEMPOTENT_RETRY_AUTHORIZATION_OR_STATE_ORDER_INVALID';
  end if;
end $$;

select ok(true, 'authorized retries resolve existing MRX captures before mutable meter-state rejection');
select * from finish();
rollback;

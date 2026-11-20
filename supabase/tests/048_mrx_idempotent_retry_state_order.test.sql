-- Retry recovery must preserve current authorization while resolving already committed captures
-- before mutable meter status checks. This prevents an accepted capture from becoming unrecoverable
-- solely because the meter was deactivated before the client received its acknowledgement.
begin;
select plan(5);

do $$
declare
  v_def text;
  v_auth integer;
  v_identity integer;
  v_permission integer;
  v_existing_capture integer;
  v_inactive_guard integer;
  v_insert integer;
  v_invoice_call integer;
  v_customer_guard integer;
  v_serial_guard integer;
  v_business_date_guard integer;
  v_serial_identity_guard integer;
begin
  select lower(regexp_replace(pg_get_functiondef(to_regprocedure(
    'public.mrx_capture_meter_reading(uuid,numeric,uuid,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'
  )), E'\\s+', ' ', 'g')) into v_def;
  if v_def is null then raise exception 'MRX_CAPTURE_RPC_MISSING'; end if;

  v_auth := position('auth_required' in v_def);
  v_identity := position('capture_creator_mismatch' in v_def);
  v_permission := position('meter_capture_forbidden' in v_def);
  v_existing_capture := position('where client_capture_id = p_client_capture_id and meter_id = p_meter_id' in v_def);
  v_inactive_guard := position('meter_not_active' in v_def);
  v_insert := position('insert into public.meter_readings(' in v_def);
  v_invoice_call := position('private.mizan_issue_invoice_for_reading(' in v_def);
  v_customer_guard := position('meter_customer_required' in v_def);
  v_serial_guard := position('meter_serial_required' in v_def);
  v_business_date_guard := position('reading_already_exists_for_date' in v_def);
  v_serial_identity_guard := position('meter_identity_mismatch' in v_def);

  if v_auth = 0 or v_identity = 0 or v_permission = 0 or v_existing_capture = 0 or v_inactive_guard = 0 or v_insert = 0 then
    raise exception 'MRX_IDEMPOTENT_RETRY_GUARDS_MISSING';
  end if;
  if v_invoice_call = 0 or v_customer_guard = 0 or v_serial_guard = 0
     or v_business_date_guard = 0 or v_serial_identity_guard = 0 then
    raise exception 'MRX_AUTHORITATIVE_BILLING_OR_METER_INVARIANTS_MISSING';
  end if;
  if not (v_auth < v_identity and v_identity < v_permission and v_permission < v_existing_capture
      and v_existing_capture < v_inactive_guard and v_inactive_guard < v_insert) then
    raise exception 'MRX_IDEMPOTENT_RETRY_AUTHORIZATION_OR_STATE_ORDER_INVALID';
  end if;
end $$;

select has_column(
  'public','meter_readings','captured_by_user_id',
  'meter_readings stores the authenticated creator identity'
);

select ok(
  pg_get_functiondef('public.mrx_capture_meter_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text)'::regprocedure)
    like '%CAPTURE_CREATOR_REQUIRED%',
  'legacy capture RPC rejects requests that cannot prove the original creator'
);

select has_column(
  'public','meter_readings','client_capture_id',
  'meter_readings stores the stable client capture ID used by MRX retries'
);

select has_index(
  'public','meter_readings','ux_meter_readings_client_capture_id',
  'MRX client capture IDs are unique when present'
);

select ok(true, 'authorized retries resolve existing MRX captures before mutable meter-state rejection');
select * from finish();
rollback;

-- AUD-02 / AUD-03 / AUD-06. Only the review transition dispatches billing.
-- The previous dispatcher was inline in MRX capture. Keep both quality triggers.
begin;

alter table public.meter_readings
  drop constraint meter_readings_quality_review_status_check,
  add constraint meter_readings_quality_review_status_check
    check (quality_review_status in ('not_required','pending','approved','confirmed','rejected','waived'));

-- A governed capture requests pending. Keep the existing server-derived
-- status for legacy imports and reset the decision if evidence changes.

create or replace function private.mizan_sync_meter_reading_quality_review_status()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
begin
  if tg_op = 'INSERT' then
    new.quality_review_status := case
      when new.anomaly_flag or new.quality_review_status = 'pending' then 'pending'
      else 'not_required'
    end;
    new.quality_reviewed_by := null;
    new.quality_reviewed_at := null;
    new.quality_review_note := null;
    return new;
  end if;

  if new.anomaly_flag then
    new.quality_review_status := 'pending';
    new.quality_reviewed_by := null;
    new.quality_reviewed_at := null;
    new.quality_review_note := null;
  elsif not new.anomaly_flag then
    new.quality_review_status := 'not_required';
    new.quality_reviewed_by := null;
    new.quality_reviewed_at := null;
    new.quality_review_note := null;
  end if;
  return new;
end;
$function$;

-- Bind the exact reviewed row even if a later reading has the same value.

create or replace function private.mizan_bind_invoice_source_reading()
returns trigger
language plpgsql
security definer
set search_path=''
as $$
declare
  r public.meter_readings;
begin
  select * into r
  from public.meter_readings
  where id = (
    select mr.id
    from public.meter_readings mr
    where (new.source_reading_id is null or mr.id = new.source_reading_id)
      and mr.project_id = new.project_id
      and mr.meter_id = new.meter_id
      and mr.customer_id = new.customer_id
      and mr.status not in ('void','exception')
      and mr.reading_value = new.current_reading
    order by mr.reading_date desc, mr.created_at desc, mr.id desc
    limit 1
  )
  for share;

  if not found then
    raise exception 'METER_READING_SOURCE_REQUIRED';
  end if;

  if r.quality_review_status not in ('approved','confirmed','not_required') then
    raise exception 'READING_NOT_APPROVED' using errcode = '23514';
  end if;

  new.source_reading_id := r.id;
  new.previous_reading := r.previous_reading;
  new.consumption_m3 := coalesce(r.consumption, r.reading_value - r.previous_reading);
  return new;
end;
$$;

-- Late decisions must not move the current meter back to an older date.

create or replace function private.mizan_sync_meter_after_invoice()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.meters set last_reading=new.current_reading,
    last_reading_date=coalesce((select reading_date from public.meter_readings where id=new.source_reading_id),last_reading_date)
  where id=new.meter_id and project_id=new.project_id
    and (last_reading_date is null or last_reading_date <=
      (select reading_date from public.meter_readings where id=new.source_reading_id));
  return new;
end;
$$;

create function private.mizan_bill_reviewed_reading()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if new.status in ('void','exception') then
    raise exception 'READING_NOT_BILLABLE' using errcode = '23514';
  end if;
  -- Derive the period from the source reading and tenant timezone, not review time.
  -- The engine locks the reading and reuses an existing source-bound invoice.
  perform private.mizan_issue_invoice_for_reading(new.id, null, null);
  return new;
end;
$fn$;
revoke all on function private.mizan_bill_reviewed_reading() from public, anon, authenticated;

create trigger mizan_bill_reviewed_reading
after update of quality_review_status on public.meter_readings
for each row
when (old.quality_review_status = 'pending' and new.quality_review_status in ('approved','confirmed'))
execute function private.mizan_bill_reviewed_reading();

create or replace function public.mrx_capture_meter_reading(
  p_meter_id uuid,p_reading_value numeric,p_reading_date timestamptz default null,
  p_reading_method text default 'photo',p_image_url text default null,p_gps_lat numeric default null,
  p_gps_lng numeric default null,p_gps_accuracy numeric default null,p_ai_extracted_value numeric default null,
  p_ai_confidence numeric default null,p_ai_model text default null,p_notes text default null,
  p_client_capture_id uuid default null,p_detected_meter_number text default null
)
returns public.meter_readings language plpgsql security definer set search_path=''
as $function$
declare
  v_meter public.meters%rowtype; v_previous numeric;
  v_reading_date timestamptz; v_project_id uuid; v_customer_id uuid;
  v_reading public.meter_readings%rowtype; v_expected_serial text; v_detected_serial text; v_business_date date; v_timezone text;
begin
  if (select auth.uid()) is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_reading_value is null or p_reading_value<0 then raise exception 'INVALID_READING_VALUE'; end if;

  select * into v_meter from public.meters where id=p_meter_id for update;
  if not found then raise exception 'METER_NOT_FOUND'; end if;

  v_project_id:=v_meter.project_id;
  v_customer_id:=v_meter.customer_id;
  select coalesce(t.timezone, 'Asia/Aden') into v_timezone
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where p.id = v_project_id;
  v_timezone := coalesce(v_timezone, 'Asia/Aden');
  v_expected_serial:=lower(regexp_replace(coalesce(v_meter.serial_number,''),'[^a-zA-Z0-9]+','','g'));
  v_detected_serial:=lower(regexp_replace(coalesce(p_detected_meter_number,''),'[^a-zA-Z0-9]+','','g'));

  if not private.mizan_has_permission('meter.capture')
     or not private.mizan_can_write_project(v_project_id,'meter_readings','insert')
  then raise exception 'METER_CAPTURE_FORBIDDEN'; end if;

  if p_client_capture_id is not null then
    select * into v_reading
    from public.meter_readings
    where client_capture_id=p_client_capture_id and meter_id=p_meter_id
    limit 1;
    if found then return v_reading; end if;
  end if;

  if v_meter.status<>'active' then raise exception 'METER_NOT_ACTIVE'; end if;
  if v_customer_id is null then raise exception 'METER_CUSTOMER_REQUIRED'; end if;
  if v_expected_serial='' then raise exception 'METER_SERIAL_REQUIRED'; end if;

  v_reading_date:=coalesce(p_reading_date,now());
  v_business_date:=(v_reading_date at time zone v_timezone)::date;

  if exists(
    select 1 from public.meter_readings mr
    where mr.meter_id=p_meter_id
      and mr.business_date=v_business_date
      and mr.status not in ('void','exception')
  ) then
    raise exception 'READING_ALREADY_EXISTS_FOR_DATE';
  end if;

  if exists(
    select 1 from public.customers c
    where c.id=v_customer_id
      and c.connection_date is not null
      and v_business_date<c.connection_date
  ) then
    raise exception 'READING_BEFORE_SERVICE_START';
  end if;

  if v_meter.installation_date is not null and v_business_date<v_meter.installation_date then
    raise exception 'READING_BEFORE_METER_INSTALLATION';
  end if;

  select mr.reading_value
    into v_previous
  from public.meter_readings mr
  where mr.meter_id=p_meter_id
    and mr.reading_date <= v_reading_date
    and mr.status not in ('void','exception')
  order by mr.reading_date desc,mr.created_at desc
  limit 1;

  v_previous:=coalesce(v_previous,v_meter.last_reading,0);

  if p_reading_value<v_previous then
    raise exception 'READING_DECREASE_REQUIRES_EXCEPTION';
  end if;

  if p_ai_confidence is not null and (p_ai_confidence<0 or p_ai_confidence>100) then
    raise exception 'INVALID_AI_CONFIDENCE';
  end if;

  if lower(coalesce(p_reading_method,''))='photo' then
    if p_image_url is null or p_ai_extracted_value is null or p_ai_confidence is null or p_ai_model is null then
      raise exception 'PHOTO_OCR_REQUIRED';
    end if;
    if p_ai_confidence<70 then raise exception 'OCR_CONFIDENCE_TOO_LOW'; end if;
    if abs(p_reading_value-p_ai_extracted_value)>0.01 then raise exception 'READING_MUST_MATCH_OCR'; end if;
    if v_expected_serial<>v_detected_serial then raise exception 'METER_IDENTITY_MISMATCH'; end if;
  elsif lower(coalesce(p_reading_method,''))='manual_exception' then
    if not private.mizan_has_permission('meter.exception') then raise exception 'METER_EXCEPTION_FORBIDDEN'; end if;
    if nullif(trim(coalesce(p_notes,'')),'') is null then raise exception 'EXCEPTION_REASON_REQUIRED'; end if;
    if nullif(trim(coalesce(p_image_url,'')),'') is null then raise exception 'EXCEPTION_EVIDENCE_REQUIRED'; end if;
    if p_ai_extracted_value is not null
       or p_ai_confidence is not null
       or p_ai_model is not null
       or nullif(trim(coalesce(p_detected_meter_number,'')),'') is not null
    then raise exception 'MANUAL_EXCEPTION_OCR_METADATA_FORBIDDEN'; end if;
  else
    raise exception 'INVALID_READING_METHOD';
  end if;

  insert into public.meter_readings(
    meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id,quality_review_status
  )
  values(
    p_meter_id,v_project_id,v_customer_id,p_reading_value,v_previous,p_reading_value-v_previous,
    v_reading_date,coalesce(nullif(p_reading_method,''),'photo'),p_image_url,p_ai_extracted_value,
    p_ai_confidence,p_ai_model,p_detected_meter_number,'recorded',false,null,p_gps_lat,p_gps_lng,
    p_gps_accuracy,'synced',(select p.full_name from public.profiles p where p.id=(select auth.uid())),
    p_notes,p_client_capture_id,'pending'
  )
  returning * into v_reading;

  update public.meters
  set last_reading=p_reading_value,last_reading_date=v_reading_date,updated_at=now()
  where id=p_meter_id;

  -- Only server-assessed routine captures have no human review requirement.
  -- Never acknowledge a flagged capture, including on client-key replay.
  if v_reading.anomaly_flag is false then
    update public.meter_readings
       set quality_review_status = 'confirmed',
           quality_reviewed_at = now(),
           quality_review_note = 'AUTO_CONFIRMED_BY_QUALITY_ENGINE'
     where id = v_reading.id and quality_review_status = 'pending'
     returning * into strict v_reading;
  end if;

  insert into public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,entity_type,entity_id,reason,result,before_data,after_data
  )
  values(
    'meter_readings',v_reading.id,'MRX_CAPTURE',(select auth.uid()),(select auth.uid()),v_project_id,
    'meter_reading',v_reading.id,
    case when lower(coalesce(p_reading_method,''))='manual_exception' then p_notes else null end,
    'recorded',
    jsonb_build_object('previous_reading',v_previous,'client_capture_id',p_client_capture_id),
    jsonb_build_object(
      'reading_value',p_reading_value,'reading_method',p_reading_method,'reading_date',v_reading_date,
      'status','recorded','quality_review_status',v_reading.quality_review_status,'ai_confidence',p_ai_confidence,'ai_model',p_ai_model,
      'detected_serial_number',p_detected_meter_number,
      'gps_lat',p_gps_lat,'gps_lng',p_gps_lng,'gps_accuracy',p_gps_accuracy,
      'client_capture_id',p_client_capture_id
    )
  );

  return v_reading;
end;
$function$;

create or replace function public.mrx_review_meter_reading(
  p_reading_id uuid,
  p_decision text,
  p_note text default null
)
returns public.meter_readings
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_reading public.meter_readings%rowtype;
  v_status text;
  v_uid uuid := (select auth.uid());
  v_previous_review_status text;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED'; end if;

  if (private.mizan_user_role() in ('project_manager','platform_admin')) is not true then
    raise exception 'REVIEW_FORBIDDEN' using errcode = '42501';
  end if;

  v_status := lower(trim(coalesce(p_decision,'')));
  if v_status not in ('approved','confirmed','rejected','waived') then
    raise exception 'INVALID_QUALITY_REVIEW_DECISION';
  end if;

  select * into v_reading
  from public.meter_readings
  where id = p_reading_id
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found then
    raise exception 'REVIEW_FORBIDDEN' using errcode = '42501';
  end if;
  if v_reading.quality_review_status <> 'pending' then
    raise exception 'READING_NOT_PENDING' using errcode = '55000';
  end if;

  if nullif(trim(coalesce(p_note,'')),'') is null then
    raise exception 'QUALITY_REVIEW_NOTE_REQUIRED';
  end if;

  v_previous_review_status := v_reading.quality_review_status;

  update public.meter_readings
  set quality_review_status = v_status,
      quality_reviewed_by = v_uid,
      quality_reviewed_at = now(),
      quality_review_note = trim(p_note)
  where id = v_reading.id
  returning * into v_reading;

  insert into public.audit_logs(
    table_name, record_id, action, user_id, actor_user_id, project_id,
    entity_type, entity_id, reason, result, before_data, after_data
  )
  values(
    'meter_readings', v_reading.id, 'MRX_QUALITY_REVIEW', v_uid, v_uid, v_reading.project_id,
    'meter_reading', v_reading.id, trim(p_note), v_status,
    jsonb_build_object(
      'quality_review_status', v_previous_review_status,
      'anomaly_flag', v_reading.anomaly_flag,
      'anomaly_reason', v_reading.anomaly_reason
    ),
    jsonb_build_object(
      'quality_review_status', v_status,
      'quality_reviewed_by', v_uid,
      'quality_reviewed_at', v_reading.quality_reviewed_at,
      'quality_review_note', v_reading.quality_review_note
    )
  );

  return v_reading;
end;
$function$;

-- Lock the scoped invoice until the write commits. Also protect the approval
-- of receipts recorded before voiding, while allowing their rejection.
create function private.mizan_guard_payment_invoice()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare
  v_status text;
begin
  if new.invoice_id is null then return new; end if;
  if tg_op = 'UPDATE' and new.approval_status = 'rejected'
     and new.invoice_id is not distinct from old.invoice_id
     and new.project_id is not distinct from old.project_id then
    return new;
  end if;
  select i.status into v_status from public.invoices i
    where i.project_id = new.project_id and i.id = new.invoice_id
    for share;
  if not found then
    raise exception 'INVOICE_NOT_FOUND' using errcode = '23503';
  end if;
  if v_status = 'void' then
    raise exception 'INVOICE_VOID' using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_payment_invoice() from public, anon, authenticated;

create trigger mizan_guard_payment_invoice
before insert or update of invoice_id, project_id, approval_status on public.payments
for each row execute function private.mizan_guard_payment_invoice();

create or replace function public.mizan_record_payment(
  p_invoice_id uuid,
  p_amount numeric,
  p_payment_method text default 'cash',
  p_reference_number text default null,
  p_notes text default null,
  p_client_payment_id uuid default null
)
returns public.payments
language plpgsql
security definer
set search_path=''
as $function$
declare
  inv public.invoices%rowtype;
  pay public.payments%rowtype;
  pending_amount numeric;
  available_balance numeric;
  v_collector_name text;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('mizan:payment-invoice:' || p_invoice_id::text, 0)
  );

  select * into inv
  from public.invoices
  where id = p_invoice_id for share;

  if not found then
    raise exception 'INVOICE_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.record')
     or not private.mizan_can_write_project(inv.project_id,'payments','insert')
  then
    raise exception 'COLLECTION_FORBIDDEN';
  end if;

  -- Return invoice state only after authorizing the caller for its project.
  if inv.status = 'void' then
    raise exception 'INVOICE_VOID' using errcode = '23514';
  end if;

  if p_amount is null or p_amount<=0 then
    raise exception 'INVALID_PAYMENT_AMOUNT';
  end if;

  -- A project-scoped reference can be submitted against different invoices.
  -- Serialize that namespace before checking/inserting, so correctness does not
  -- depend solely on a unique-index violation to resolve concurrent requests.
  if p_reference_number is not null then
    perform pg_advisory_xact_lock(
      hashtextextended(
        'mizan:payment-reference:' || inv.project_id::text || ':' || p_reference_number,
        0
      )
    );
  end if;

  if p_client_payment_id is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and client_payment_id=p_client_payment_id
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.project_id is distinct from inv.project_id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.reference_number is distinct from p_reference_number
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_IDEMPOTENCY_KEY_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  if p_reference_number is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and reference_number=p_reference_number
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_REFERENCE_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  select coalesce(sum(p.amount),0)
    into pending_amount
  from public.payments p
  where p.invoice_id=inv.id
    and p.approval_status='pending';

  available_balance:=greatest(
    coalesce(inv.grand_total,0)-coalesce(inv.amount_paid,0)-pending_amount,
    0
  );

  if p_amount>available_balance then
    raise exception 'PAYMENT_EXCEEDS_AVAILABLE_BALANCE';
  end if;

  select p.full_name into v_collector_name
  from public.profiles p
  where p.id=(select auth.uid());

  insert into public.payments(
    project_id,invoice_id,customer_id,receipt_number,amount,payment_method,
    collector_name,reference_number,notes,approval_status,recorded_by,client_payment_id
  )
  values(
    inv.project_id,inv.id,inv.customer_id,public.mizan_next_project_code(inv.project_id,'receipt','RCP-'),
    p_amount,coalesce(nullif(p_payment_method,''),'cash'),v_collector_name,
    p_reference_number,p_notes,'pending',(select auth.uid()),p_client_payment_id
  )
  returning * into pay;

  insert into public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  values(
    'payments',pay.id,'PAYMENT_RECORDED',(select auth.uid()),(select auth.uid()),
    inv.project_id,'payment',pay.id,p_notes,'pending_approval',
    jsonb_build_object('invoice_id',inv.id,'balance',inv.balance),
    jsonb_build_object(
      'amount',pay.amount,
      'receipt_number',pay.receipt_number,
      'approval_status',pay.approval_status,
      'recorded_by',pay.recorded_by,
      'collector_name',pay.collector_name,
      'client_payment_id',pay.client_payment_id
    )
  );

  return pay;

exception when unique_violation then
  if p_client_payment_id is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and client_payment_id=p_client_payment_id
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.project_id is distinct from inv.project_id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.reference_number is distinct from p_reference_number
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_IDEMPOTENCY_KEY_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  if p_reference_number is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and reference_number=p_reference_number
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_REFERENCE_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  raise;
end;
$function$;

commit;

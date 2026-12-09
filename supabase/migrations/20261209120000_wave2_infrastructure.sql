begin;
set local lock_timeout='5s';
create or replace function public.mizan_next_project_code(
  p_project_id uuid,
  p_sequence_name text,
  p_prefix text
)
returns text
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_counter bigint;
  v_width integer := 6;
  v_source regclass;
  v_column text;
  v_prefix text := p_prefix;
  v_max bigint := 0;
  v_pattern text;

begin
  if p_project_id is null then raise exception 'project_id is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_project_id::text || ':' || p_sequence_name, 0));
  case p_sequence_name
    when 'well' then v_source := 'public.wells'; v_column := 'code'; v_prefix := 'W-'; v_pattern := '^(?:W|WELL)-([0-9]{1,18})$';
    when 'pump' then v_source := 'public.pumps'; v_column := 'code'; v_prefix := 'P-'; v_pattern := '^(?:P|PUMP)-([0-9]{1,18})$';
    when 'tank' then v_source := 'public.tanks'; v_column := 'code'; v_prefix := 'T-'; v_pattern := '^(?:T|TANK)-([0-9]{1,18})$';
    when 'asset' then v_source := 'public.assets'; v_column := 'asset_code'; v_prefix := 'AST-'; v_pattern := '^AST-([0-9]{1,18})$';
    when 'production_meter' then v_source := 'public.water_production_meters'; v_column := 'meter_number'; v_prefix := 'PM-'; v_pattern := '^PM-([0-9]{1,18})$';
    when 'receipt' then v_source := 'public.payments'; v_column := 'receipt_number'; v_prefix := 'RCP-'; v_pattern := '^RCP-([0-9]{1,18})$';
    else null;
  end case;
  if v_source is not null then
    execute format('select coalesce(max(substring(%I from $2)::bigint),0) from %s where project_id=$1',
      v_column,v_source) into v_max using p_project_id,v_pattern;
    if p_sequence_name <> 'receipt' then v_width := 3; end if;
  end if;
  insert into public.project_seq_counters (id, project_id, seq_name, counter)
  values (p_project_id::text || ':' || p_sequence_name, p_project_id, p_sequence_name, 0)
  on conflict (id) do nothing;
  update public.project_seq_counters
     set counter = greatest(counter,v_max) + 1
   where id = p_project_id::text || ':' || p_sequence_name
   returning counter into v_counter;
  return v_prefix || lpad(v_counter::text, greatest(v_width,length(v_counter::text)), '0');
end;
$$;


create or replace function public.mizan_register_water_production_meter(
 p_project_id uuid,p_well_id uuid,p_pump_id uuid,p_meter_number text,p_serial_number text default null,
 p_initial_reading numeric default 0,p_installed_at date default null,p_notes text default null)
returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_uid uuid:=auth.uid();v_id uuid;
begin
 if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
 if private.mizan_user_role()<>'project_manager' or not private.mizan_has_permission('project.manage') then raise exception 'PRODUCTION_METER_SETUP_FORBIDDEN' using errcode='42501'; end if;
 if not private.mizan_can_access_project(p_project_id) then raise exception 'PROJECT_ACCESS_DENIED' using errcode='42501'; end if;
 if nullif(trim(p_meter_number),'') is null and p_installed_at is null then
   raise exception 'INSTALLATION_DATE_REQUIRED' using errcode='22023';
 end if;
 if nullif(trim(p_serial_number),'') is null then raise exception 'METER_SERIAL_REQUIRED' using errcode='22023'; end if;
 if p_initial_reading is null or p_initial_reading<0 or p_initial_reading>='Infinity'::numeric then raise exception 'INITIAL_READING_INVALID' using errcode='22023'; end if;
 if not exists(select 1 from public.wells w where w.id=p_well_id and w.project_id=p_project_id) then raise exception 'WELL_SCOPE_INVALID' using errcode='22023'; end if;
 if not exists(select 1 from public.pumps p where p.id=p_pump_id and p.project_id=p_project_id and p.well_id=p_well_id) then raise exception 'PUMP_SCOPE_INVALID' using errcode='22023'; end if;
 insert into public.water_production_meters(project_id,well_id,pump_id,meter_number,serial_number,initial_reading,installed_at,notes)
 values(p_project_id,p_well_id,p_pump_id,coalesce(nullif(trim(p_meter_number),''),public.mizan_next_project_code(p_project_id,'production_meter','PM-')),trim(p_serial_number),p_initial_reading,p_installed_at,nullif(trim(p_notes),''))
 returning id into v_id;
 return v_id;
end;$function$;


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
  where id = p_invoice_id;

  if not found then
    raise exception 'INVOICE_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.record')
     or not private.mizan_can_write_project(inv.project_id,'payments','insert')
  then
    raise exception 'COLLECTION_FORBIDDEN';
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

alter table public.maintenance_work_orders
  add column tank_id uuid,
  add column production_meter_id uuid,
  add foreign key(project_id,tank_id) references public.tanks(project_id,id),
  add foreign key(project_id,production_meter_id) references public.water_production_meters(project_id,id);

create function public.mizan_create_targeted_work_order(
  p_project_id uuid,p_description text,p_type text,p_priority text,p_assigned_to text,
  p_scheduled_date date,p_fault_id uuid,p_target_kind text,p_target_id uuid
) returns public.maintenance_work_orders
language plpgsql security definer set search_path='' as $fn$
declare v_order public.maintenance_work_orders;
begin
  if auth.uid() is null or not private.mizan_can_write_project(p_project_id,'maintenance_work_orders','insert')
    then raise exception 'WORK_ORDER_CREATE_FORBIDDEN' using errcode='42501'; end if;
  if (p_target_id is null) <> (p_target_kind is null)
    or p_target_kind not in ('asset','well','pump','tank','production_meter') then
    raise exception 'INVALID_WORK_ORDER_TARGET' using errcode='22023'; end if;
  v_order:=public.mizan_create_work_order(p_project_id,p_description,p_type,p_priority,p_assigned_to,p_scheduled_date,p_fault_id,
    case when p_target_kind='asset' then p_target_id end,
    case when p_target_kind='well' then p_target_id end,
    case when p_target_kind='pump' then p_target_id end);
  if p_target_kind in ('tank','production_meter') then
    update public.maintenance_work_orders
      set tank_id=case when p_target_kind='tank' then p_target_id end,
          production_meter_id=case when p_target_kind='production_meter' then p_target_id end
      where id=v_order.id and project_id=p_project_id returning * into v_order;
  end if;
  return v_order;
end;
$fn$;
revoke all on function public.mizan_create_targeted_work_order(uuid,text,text,text,text,date,uuid,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.mizan_create_targeted_work_order(uuid,text,text,text,text,date,uuid,text,uuid) to authenticated;

commit;

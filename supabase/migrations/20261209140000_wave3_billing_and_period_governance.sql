begin;

-- Keep the existing historical charging engine and extend its issue-time snapshots.
create or replace function private.mizan_issue_invoice_for_reading(
  p_reading_id uuid,
  p_period_start date,
  p_period_end date
)
returns public.invoices
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_reading public.meter_readings%rowtype;
  v_meter public.meters%rowtype;
  v_customer public.customers%rowtype;
  v_invoice public.invoices%rowtype;
  v_previous_date date;
  v_period_start date;
  v_period_end date;
  v_total_days integer;
  v_consumption numeric;
  v_remaining_consumption numeric;
  v_segment_start date;
  v_segment_end date;
  v_next_household_date date;
  v_next_tariff_date date;
  v_household_members integer;
  v_segment_days integer;
  v_segment_consumption numeric;
  v_allowance_m3 numeric;
  v_included_m3 numeric;
  v_tiered_m3 numeric;
  v_base_fee numeric;
  v_tiered_fee numeric;
  v_fixed_fee numeric;
  v_current_charge numeric := 0;
  v_arrears numeric := 0;
  v_grand_total numeric;
  v_tariff public.tariffs%rowtype;
  v_last_segment boolean;
  v_segments jsonb := '[]'::jsonb;
  v_timezone text;
  v_issuer jsonb;
  v_due_date date;
begin
  select * into v_reading
  from public.meter_readings
  where id = p_reading_id
  for update;

  if not found then raise exception 'READING_NOT_FOUND'; end if;

  select coalesce(t.timezone, 'Asia/Aden') into v_timezone
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where p.id = v_reading.project_id;
  v_timezone := coalesce(v_timezone, 'Asia/Aden');

  if exists(select 1 from public.invoices where source_reading_id = p_reading_id) then
    select * into v_invoice
    from public.invoices
    where source_reading_id = p_reading_id
    limit 1;
    return v_invoice;
  end if;

  select * into v_meter
  from public.meters
  where id = v_reading.meter_id
    and project_id = v_reading.project_id
  for update;

  if not found then raise exception 'METER_NOT_FOUND'; end if;

  select * into v_customer
  from public.customers
  where id = v_reading.customer_id
    and project_id = v_reading.project_id
    and status = 'active'
  for update;

  if not found then raise exception 'CUSTOMER_NOT_FOUND'; end if;

  v_consumption := greatest(coalesce(v_reading.consumption,0),0);

  select
    (mr.reading_date at time zone v_timezone)::date
  into v_previous_date
  from public.meter_readings mr
  where mr.meter_id = v_reading.meter_id
    and mr.reading_date < v_reading.reading_date
    and mr.status not in ('void','exception')
  order by mr.reading_date desc, mr.created_at desc, mr.id desc
  limit 1;

  v_period_end := coalesce(p_period_end, (v_reading.reading_date at time zone v_timezone)::date);

  if v_previous_date is not null then
    v_period_start := v_previous_date;
  else
    v_period_start := coalesce(
      p_period_start,
      v_customer.connection_date,
      v_meter.installation_date,
      v_period_end
    );
  end if;

  if v_period_start > v_period_end then
    raise exception 'INVALID_BILLING_PERIOD';
  end if;

  v_total_days := greatest(v_period_end - v_period_start, 1);

  v_segment_start := v_period_start;
  v_remaining_consumption := v_consumption;

  while v_segment_start < v_period_end loop
    select * into v_tariff
    from public.tariffs t
    where t.project_id = v_reading.project_id
      and t.customer_type = coalesce(v_customer.customer_type,'residential')
      and t.is_active = true
      and t.effective_from <= v_segment_start
      and (t.effective_to is null or t.effective_to >= v_segment_start)
    order by t.effective_from desc, t.version desc, t.id desc
    limit 1;

    if not found then
      if exists (
        select 1 from public.tariffs t
        where t.project_id = v_reading.project_id
          and t.customer_type = coalesce(v_customer.customer_type,'residential')
          and t.is_active
          and t.effective_to < v_segment_start
      ) then raise exception 'TARIFF_EXPIRED_FOR_PERIOD'; end if;
      raise exception 'ACTIVE_TARIFF_NOT_FOUND_FOR_DATE';
    end if;

    select min(x.effective_from)
      into v_next_tariff_date
    from public.tariffs x
    where x.project_id = v_reading.project_id
      and x.customer_type = coalesce(v_customer.customer_type,'residential')
      and x.is_active = true
      and x.effective_from > v_segment_start
      and x.effective_from <= v_period_end;

    select min(h.effective_from)
      into v_next_household_date
    from private.customer_household_history h
    where h.customer_id = v_customer.id
      and h.effective_from > v_segment_start
      and h.effective_from <= v_period_end;

    -- The reading date is excluded from the charged interval, as before.
    -- A tariff is valid through effective_to, including that business day.
    v_segment_end := least(v_period_end - 1, v_tariff.effective_to);
    if v_next_tariff_date is not null then
      v_segment_end := least(v_segment_end, v_next_tariff_date - 1);
    end if;
    if v_next_household_date is not null then
      v_segment_end := least(v_segment_end, v_next_household_date - 1);
    end if;

    if v_segment_end < v_segment_start then
      v_segment_end := v_segment_start;
    end if;

    v_segment_days := greatest(v_segment_end - v_segment_start + 1, 1);

    -- Consumption is apportioned only when no interval read exists.
    -- The exact cumulative difference remains the source of truth.
    v_segment_consumption := case
      when v_segment_end >= v_period_end - 1 then
        v_remaining_consumption
      else
        v_consumption * v_segment_days::numeric / v_total_days::numeric
    end;

    v_remaining_consumption := greatest(v_remaining_consumption - v_segment_consumption, 0);

    v_household_members := private.mizan_household_members_for_date(v_customer.id, v_segment_start);

    v_allowance_m3 :=
      v_household_members
      * coalesce(v_tariff.base_liters_per_person_per_day,50)
      * v_segment_days / 1000;

    v_included_m3 := least(v_segment_consumption, v_allowance_m3);
    v_tiered_m3 := greatest(v_segment_consumption - v_allowance_m3, 0);

    v_base_fee := round(v_included_m3 * coalesce(v_tariff.base_price_per_m3,0), 0);
    v_tiered_fee := case
      when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id, v_tiered_m3, v_segment_days)
      else 0
    end;

    v_fixed_fee := round(coalesce(v_tariff.fixed_fee,0)
      * v_segment_days / greatest(v_tariff.reference_period_days,1), 0);

    v_current_charge := v_current_charge + v_base_fee + v_tiered_fee + v_fixed_fee;

    v_segments := v_segments || jsonb_build_array(jsonb_build_object(
      'start_date', v_segment_start,
      'end_date', v_segment_end,
      'days', v_segment_days,
      'household_members', v_household_members,
      'tariff_id', v_tariff.id,
      'tariff_version', v_tariff.version,
      'reference_period_days', v_tariff.reference_period_days,
      'allocated_consumption_m3', v_segment_consumption,
      'allowance_m3', v_allowance_m3,
      'included_m3', v_included_m3,
      'tiered_m3', v_tiered_m3,
      'tariff_name', v_tariff.name_ar,
      'base_price_per_m3', v_tariff.base_price_per_m3,
      'base_liters_per_person_per_day', coalesce(v_tariff.base_liters_per_person_per_day, 50),
      'reference_fixed_fee', coalesce(v_tariff.fixed_fee, 0),
      'tariff_brackets', (select coalesce(jsonb_agg(jsonb_build_object(
        'from_m3', tier.from_m3, 'to_m3', tier.to_m3, 'price_per_m3', tier.price_per_m3
      ) order by tier.from_m3), '[]'::jsonb) from public.tariff_tiers tier where tier.tariff_id = v_tariff.id),
      'tier_lines', private.mizan_invoice_tier_snapshot(v_tariff.id,v_tiered_m3,v_segment_days,v_tariff.reference_period_days),
      'base_fee', v_base_fee,
      'tiered_fee', v_tiered_fee,
      'fixed_fee', v_fixed_fee
    ));

    if v_segment_end >= v_period_end - 1 then
      exit;
    end if;

    v_segment_start := v_segment_end + 1;
  end loop;

  -- For a same-day first read, the loop above has no segment. Charge one actual day.
  if jsonb_array_length(v_segments) = 0 then
    select * into v_tariff
    from public.tariffs t
    where t.project_id = v_reading.project_id
      and t.customer_type = coalesce(v_customer.customer_type,'residential')
      and t.is_active = true
      and t.effective_from <= v_period_end
      and (t.effective_to is null or t.effective_to >= v_period_end)
    order by t.effective_from desc, t.version desc, t.id desc
    limit 1;

    if not found then
      if exists (
        select 1 from public.tariffs t
        where t.project_id = v_reading.project_id
          and t.customer_type = coalesce(v_customer.customer_type,'residential')
          and t.is_active
          and t.effective_to < v_period_end
      ) then raise exception 'TARIFF_EXPIRED_FOR_PERIOD'; end if;
      raise exception 'ACTIVE_TARIFF_NOT_FOUND';
    end if;

    v_household_members := private.mizan_household_members_for_date(v_customer.id, v_period_end);
    v_allowance_m3 := v_household_members * coalesce(v_tariff.base_liters_per_person_per_day,50) / 1000;
    v_included_m3 := least(v_consumption,v_allowance_m3);
    v_tiered_m3 := greatest(v_consumption-v_allowance_m3,0);
    v_base_fee := round(v_included_m3 * coalesce(v_tariff.base_price_per_m3,0), 0);
    v_tiered_fee := case when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id,v_tiered_m3,1)
      else 0 end;
    v_fixed_fee := round(coalesce(v_tariff.fixed_fee,0) / greatest(v_tariff.reference_period_days,1), 0);
    v_current_charge := v_base_fee + v_tiered_fee + v_fixed_fee;
    v_segments := jsonb_build_array(jsonb_build_object(
      'start_date',v_period_end,'end_date',v_period_end,'days',1,
      'household_members',v_household_members,'tariff_id',v_tariff.id,
      'tariff_version',v_tariff.version,'reference_period_days',v_tariff.reference_period_days,
      'allocated_consumption_m3',v_consumption,'allowance_m3',v_allowance_m3,
      'included_m3',v_included_m3,'tiered_m3',v_tiered_m3,
      'tariff_name',v_tariff.name_ar,
      'base_price_per_m3',v_tariff.base_price_per_m3,
      'base_liters_per_person_per_day', coalesce(v_tariff.base_liters_per_person_per_day, 50),
      'reference_fixed_fee', coalesce(v_tariff.fixed_fee, 0),
      'tariff_brackets', (select coalesce(jsonb_agg(jsonb_build_object(
        'from_m3', tier.from_m3, 'to_m3', tier.to_m3, 'price_per_m3', tier.price_per_m3
      ) order by tier.from_m3), '[]'::jsonb) from public.tariff_tiers tier where tier.tariff_id = v_tariff.id),
      'tier_lines',private.mizan_invoice_tier_snapshot(v_tariff.id,v_tiered_m3,1,v_tariff.reference_period_days),
      'base_fee',v_base_fee,'tiered_fee',v_tiered_fee,'fixed_fee',v_fixed_fee
    ));
  end if;

  select coalesce((
    select r.balance from private.mizan_current_receivables(v_customer.project_id) r
    where r.customer_id = v_customer.id
  ), 0) into v_arrears;

  v_arrears := round(v_arrears, 0);
  v_grand_total := round(v_current_charge + v_arrears, 0);

  select coalesce(sum((s->>'allowance_m3')::numeric),0),
         coalesce(sum((s->>'included_m3')::numeric),0),
         coalesce(sum((s->>'tiered_m3')::numeric),0),
         coalesce(sum((s->>'fixed_fee')::numeric),0)
    into v_allowance_m3, v_included_m3, v_tiered_m3, v_fixed_fee
  from jsonb_array_elements(v_segments) s;

  select jsonb_build_object('authority',coalesce(parent.name_ar,t.name_ar), 'project',p.name_ar, 'district',d.name_ar,
     'organization',o.name_ar,'phone',o.phone,'email',o.email,'address',coalesce(o.address,p.address))
    into v_issuer
    from public.projects p left join public.tenants t on t.id=p.tenant_id
    left join public.tenants parent on parent.id=t.parent_tenant_id
    left join public.organizations o on o.id=p.organization_id
    left join public.districts d on d.id=p.district_id
    where p.id=v_reading.project_id;
  v_due_date := (now() at time zone v_timezone)::date + 30;

  insert into public.invoices(
    project_id,customer_id,meter_id,invoice_number,
    billing_period_start,billing_period_end,
    previous_reading,current_reading,consumption_m3,
    fixed_fee,consumption_fee,total_amount,
    previous_balance,grand_total,amount_paid,balance,status,
    source_reading_id,tariff_id,tariff_version,
    included_consumption_m3,tiered_consumption_m3,
    billing_days,allowance_m3,household_members,fixed_fee_prorated,calculation_snapshot,due_date,print_identity_snapshot
  )
  values(
    v_reading.project_id,v_customer.id,v_meter.id,null,
    v_period_start,v_period_end,
    coalesce(v_reading.previous_reading,0),v_reading.reading_value,v_consumption,
    v_fixed_fee,v_current_charge-v_fixed_fee,v_current_charge,
    v_arrears,v_grand_total,0,v_grand_total,
    case when v_grand_total=0 then 'paid' else 'unpaid' end,
    v_reading.id,
    nullif((v_segments->-1->>'tariff_id'),'')::uuid,
    nullif((v_segments->-1->>'tariff_version'),'')::integer,
    v_included_m3,v_tiered_m3,
    v_total_days,v_allowance_m3,
    case when jsonb_array_length(v_segments)=1 then (v_segments->0->>'household_members')::integer else null end,
    v_fixed_fee,
    jsonb_build_object(
      'engine_version','fair-variable-period-v1',
      'monetary_policy_version','yer-whole-segment-v1',
      'reading_id',v_reading.id,
      'reading_status',v_reading.status,
      'previous_reading',coalesce(v_reading.previous_reading,0),
      'current_reading',v_reading.reading_value,
      'period_start',v_period_start,
      'period_end',v_period_end,
      'billing_days',v_total_days,
      'actual_consumption_m3',v_consumption,
      'segments',v_segments,
      'arrears',v_arrears,
      'grand_total',v_grand_total,
      'allocation_method','daily_proration_when_interval_read_is_unavailable'
    ),
    v_due_date,
    jsonb_build_object(
      'issuer_snapshot',v_issuer,
      'customer_snapshot',jsonb_build_object('name',v_customer.name_ar,'number',v_customer.customer_number,
        'address',v_customer.address,'classification',v_customer.customer_type,'household_members',
        private.mizan_household_members_for_date(v_customer.id,(now() at time zone v_timezone)::date)),
      'meter_snapshot',jsonb_build_object('operational_number',v_meter.meter_number,'physical_serial',v_meter.serial_number),
      'tariff_snapshot',v_segments,'due_date',v_due_date
    )
  )
  returning * into v_invoice;

  perform private.mizan_write_audit(
    v_reading.project_id,
    'INVOICE_CREATED_AUTOMATICALLY',
    'invoice',
    v_invoice.id,
    null,
    jsonb_build_object(
      'reading_id',v_reading.id,
      'meter_id',v_meter.id,
      'customer_id',v_customer.id,
      'billing_days',v_total_days,
      'consumption_m3',v_consumption,
      'allowance_m3',v_allowance_m3,
      'grand_total',v_grand_total
    ),
    null,
    'success'
  );

  return v_invoice;
end;
$function$;

create function private.mizan_guard_invoice_calculation_snapshot()
returns trigger language plpgsql set search_path = '' as $fn$
begin
  if new.calculation_snapshot is distinct from old.calculation_snapshot then
    raise exception 'INVOICE_CALCULATION_IMMUTABLE' using errcode = '55000';
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_invoice_calculation_snapshot() from public, anon, authenticated;
create trigger invoice_calculation_immutable
before update of calculation_snapshot on public.invoices
for each row execute function private.mizan_guard_invoice_calculation_snapshot();

-- Cross-period collections may only apply a newly approved receipt to the
-- live balance fields; the historical charge and closure snapshot stay fixed.
create table private.mizan_invoice_settlement_context (
  invoice_id uuid primary key,
  payment_id uuid not null
);
revoke all on table private.mizan_invoice_settlement_context from public, anon, authenticated;

create or replace function public.mizan_review_payment(
  p_payment_id uuid,
  p_decision text,
  p_reason text default null
) returns public.payments
language plpgsql
security definer
set search_path = ''
as $function$
declare
  pay public.payments%rowtype;
  inv public.invoices%rowtype;
  new_paid numeric;
  new_balance numeric;
  new_status text;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED';
  end if;

  if private.mizan_user_role() is distinct from 'project_manager' then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

  if lower(coalesce(p_decision, '')) not in ('approved', 'rejected') then
    raise exception 'INVALID_PAYMENT_DECISION';
  end if;

  if lower(p_decision) = 'rejected'
     and nullif(trim(coalesce(p_reason, '')), '') is null
  then
    raise exception 'REJECTION_REASON_REQUIRED';
  end if;

  select * into pay
  from public.payments
  where id = p_payment_id
  for update;

  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.approve')
     or not private.mizan_can_write_project(pay.project_id, 'payments', 'update')
  then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

  if pay.recorded_by = (select auth.uid()) then
    raise exception 'PAYMENT_SELF_APPROVAL_FORBIDDEN';
  end if;

  if pay.approval_status <> 'pending' then
    raise exception 'PAYMENT_ALREADY_REVIEWED';
  end if;

  if lower(p_decision) = 'rejected' then
    update public.payments
    set approval_status = 'rejected',
        rejected_by = (select auth.uid()),
        rejected_at = now(),
        approval_reason = nullif(trim(coalesce(p_reason, '')), '')
    where id = pay.id
    returning * into pay;

    insert into public.audit_logs(
      table_name, record_id, action, user_id, actor_user_id, project_id,
      entity_type, entity_id, reason, result, before_data, after_data
    )
    values (
      'payments', pay.id, 'PAYMENT_REJECTED',
      (select auth.uid()), (select auth.uid()), pay.project_id,
      'payment', pay.id, pay.approval_reason, 'rejected',
      jsonb_build_object('approval_status', 'pending'),
      jsonb_build_object(
        'approval_status', pay.approval_status,
        'rejected_by', pay.rejected_by,
        'rejected_at', pay.rejected_at
      )
    );

    return pay;
  end if;

  select * into inv
  from public.invoices
  where id = pay.invoice_id
  for update;

  if not found then
    raise exception 'INVOICE_NOT_FOUND';
  end if;

  if pay.amount > coalesce(inv.balance, 0) then
    raise exception 'PAYMENT_BALANCE_CHANGED';
  end if;

  new_paid := coalesce(inv.amount_paid, 0) + pay.amount;
  new_balance := greatest(coalesce(inv.grand_total, 0) - new_paid, 0);
  new_status := case when new_balance = 0 then 'paid' else 'partial' end;

  update public.payments
  set approval_status = 'approved',
      approved_by = (select auth.uid()),
      approved_at = now(),
      approval_reason = nullif(trim(coalesce(p_reason, '')), '')
  where id = pay.id
  returning * into pay;

  insert into private.mizan_invoice_settlement_context(invoice_id, payment_id)
  values (inv.id, pay.id);

  update public.invoices
  set amount_paid = new_paid,
      balance = new_balance,
      status = new_status,
      updated_at = now()
  where id = inv.id;

  delete from private.mizan_invoice_settlement_context where invoice_id = inv.id;

  insert into public.audit_logs(
    table_name, record_id, action, user_id, actor_user_id, project_id,
    entity_type, entity_id, reason, result, before_data, after_data
  )
  values (
    'payments', pay.id, 'PAYMENT_APPROVED',
    (select auth.uid()), (select auth.uid()), pay.project_id,
    'payment', pay.id, pay.approval_reason, 'approved',
    jsonb_build_object(
      'approval_status', 'pending',
      'invoice_amount_paid', inv.amount_paid,
      'invoice_balance', inv.balance
    ),
    jsonb_build_object(
      'approval_status', pay.approval_status,
      'approved_by', pay.approved_by,
      'approved_at', pay.approved_at,
      'invoice_amount_paid', new_paid,
      'invoice_balance', new_balance
    )
  );

  return pay;
end;
$function$;

-- Match the existing closure RPC's half-open Aden dates and project lock.
-- Shared writer locks let documents be written concurrently. A competing
-- close makes the writer fail promptly, so a caller can retry after closure.
create function private.mizan_assert_billing_date_open(p_project_id uuid, p_document_at timestamptz)
returns void language plpgsql security definer set search_path = '' as $fn$
declare
  v_day date := (p_document_at at time zone 'Asia/Aden')::date;
begin
  if not pg_try_advisory_xact_lock_shared(
    hashtextextended('mizan.period-closure:' || p_project_id::text, 0)
  ) then
    raise exception 'PERIOD_CLOSE_IN_PROGRESS' using errcode = '55P03';
  end if;

  if exists (
    select 1 from private.mizan_project_period_closures c
    where c.project_id = p_project_id and v_day >= c.period_start and v_day < c.period_end
  ) then
    raise exception 'OPERATING_PERIOD_CLOSED' using errcode = '55000';
  end if;
end;
$fn$;
revoke all on function private.mizan_assert_billing_date_open(uuid,timestamptz) from public, anon, authenticated;

create function private.mizan_guard_closed_billing_period()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare
  v_old_at timestamptz;
  v_new_at timestamptz;
begin
  if tg_op <> 'INSERT' then
    v_old_at := (to_jsonb(old) ->> tg_argv[0])::timestamptz;
    if tg_table_name = 'invoices' and tg_op = 'UPDATE' then
      if (to_jsonb(new) - array['amount_paid','balance','status','updated_at'])
        = (to_jsonb(old) - array['amount_paid','balance','status','updated_at'])
        and exists (
          select 1 from private.mizan_invoice_settlement_context c
          join public.payments p on p.id = c.payment_id
          where c.invoice_id = old.id and p.invoice_id = old.id and p.project_id = old.project_id
            and p.approval_status = 'approved' and p.approved_by = (select auth.uid())
            and new.amount_paid = coalesce(old.amount_paid, 0) + p.amount
            and new.balance = greatest(coalesce(old.grand_total, 0) - new.amount_paid, 0)
            and new.status = case when new.balance = 0 then 'paid' else 'partial' end
        )
      then
        -- The receipt update in the same transaction already acquired the shared
        -- project lock and checked that the receipt itself is in an open period.
        return new;
      end if;
    end if;

    perform private.mizan_assert_billing_date_open(old.project_id, v_old_at);
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;

  v_new_at := (to_jsonb(new) ->> tg_argv[0])::timestamptz;
  if tg_op = 'INSERT' or (new.project_id, v_new_at) is distinct from (old.project_id, v_old_at) then
    perform private.mizan_assert_billing_date_open(new.project_id, v_new_at);
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_closed_billing_period() from public, anon, authenticated;

create trigger billing_period_open
before insert or update or delete on public.meter_readings
for each row execute function private.mizan_guard_closed_billing_period('reading_date');
create trigger billing_period_open
before insert or update or delete on public.invoices
for each row execute function private.mizan_guard_closed_billing_period('issue_date');
create trigger billing_period_open
before insert or update or delete on public.payments
for each row execute function private.mizan_guard_closed_billing_period('payment_date');

-- Avoid leaving pending receipts in a closed period where they cannot be reviewed.
create function private.mizan_guard_pending_period_receipts()
returns trigger language plpgsql set search_path = '' as $fn$
begin
  if exists (
    select 1 from public.payments p where p.project_id = new.project_id
      and p.approval_status = 'pending'
      and p.payment_date >= (new.period_start::timestamp at time zone 'Asia/Aden')
      and p.payment_date < (new.period_end::timestamp at time zone 'Asia/Aden')
  ) then
    raise exception 'PERIOD_PENDING_RECEIPTS' using errcode = '55000';
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_pending_period_receipts() from public, anon, authenticated;
create trigger check_pending_period_receipts
before insert on private.mizan_project_period_closures
for each row execute function private.mizan_guard_pending_period_receipts();

commit;

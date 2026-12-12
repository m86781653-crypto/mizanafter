-- G8 invoice cycle. Requires 20261215_radical_financial_continuity.
-- Guards run with the existing RPCs' privileges, never as public entry points.
begin;

-- ISO 24512:2024 service assessment / ASVS V11: no unfinished readings
-- inside the same Aden [start,end) business interval used by period closure.
create function private.mizan_guard_pending_readings(
  p_project_id uuid, p_start date, p_end date
) returns void language plpgsql stable security invoker set search_path = ''
as $guard$
begin
  if exists (
    select 1 from public.meter_readings r
    where r.project_id = p_project_id and r.quality_review_status = 'pending'
      and r.reading_date >= (p_start::timestamp at time zone 'Asia/Aden')
      and r.reading_date < (p_end::timestamp at time zone 'Asia/Aden')
  ) then
    raise exception 'UNRESOLVED_METER_READINGS' using errcode = '42501';
  end if;
end;
$guard$;
revoke all on function private.mizan_guard_pending_readings(uuid,date,date)
  from public, anon, authenticated, service_role;

-- IFRS 15.105-108: a dated receivables projection, not revenue recognition.
-- Use creation events through local end-of-day. Reverse settlement events
-- after that cutoff, preserving legacy opening settlements in amount_paid.
-- As in mizan_current_receivables, only the first opening debt is external.
-- Existing void flags have no historical timestamp and are always excluded.
create function private.mizan_receivables_as_of_date(
  p_project_id uuid, p_customer_id uuid, p_as_of_date date
) returns numeric language sql stable strict security invoker set search_path = ''
as $ledger$
  with boundary as (
    select (p_as_of_date + 1)::timestamp at time zone coalesce(t.timezone,'Asia/Aden') as cutoff
    from public.projects p join public.tenants t on t.id = p.tenant_id
    where p.id = p_project_id
  ), issued as (
    select i.id, coalesce(i.grand_total,0) as grand_total,
           coalesce(i.amount_paid,0) as amount_paid,
           case when row_number() over (order by i.issue_date nulls last, i.created_at, i.id) = 1
                then 0 else coalesce(i.previous_balance,0) end as already_carried
    from public.invoices i cross join boundary b
    where i.project_id = p_project_id and i.customer_id = p_customer_id
      and i.created_at < b.cutoff and i.status is distinct from 'void'
  ), later_settlements as (
    select p.invoice_id, sum(p.amount) as approved_later
    from public.payments p cross join boundary b
    where p.project_id = p_project_id and p.approval_status = 'approved'
      and coalesce(p.approved_at, p.payment_date) >= b.cutoff
      and p.invoice_id in (select id from issued)
    group by p.invoice_id
  )
  select greatest(0, coalesce(sum(i.grand_total - i.amount_paid
    + coalesce(s.approved_later,0) - i.already_carried),0))
  from issued i left join later_settlements s on s.invoice_id = i.id;
$ledger$;
revoke all on function private.mizan_receivables_as_of_date(uuid,uuid,date)
  from public, anon, authenticated, service_role;

-- OWASP A06:2025. One predecessor rule for capture, approval and period pricing.
create function private.mizan_previous_billable_reading(
  p_project_id uuid, p_meter_id uuid, p_before timestamptz
) returns table (reading_value numeric, reading_date timestamptz)
language sql stable security invoker set search_path = ''
as $previous$
  select r.reading_value, r.reading_date
  from public.meter_readings r
  where r.project_id = p_project_id and r.meter_id = p_meter_id
    and r.reading_date < p_before and r.status not in ('void','exception')
    and r.quality_review_status in ('approved','confirmed','not_required')
  order by r.reading_date desc, r.created_at desc, r.id desc
  limit 1;
$previous$;
revoke all on function private.mizan_previous_billable_reading(uuid,uuid,timestamptz)
  from public, anon, authenticated, service_role;

-- If the meter already has history, last_reading can be a legacy provisional
-- value. Recover the installation baseline from the first capture in that case.
create function private.mizan_meter_opening_value(p_project_id uuid, p_meter_id uuid)
returns numeric language sql stable security invoker set search_path = ''
as $opening$
  select coalesce((
    select coalesce(r.previous_reading,0) from public.meter_readings r
    where r.project_id = p_project_id and r.meter_id = p_meter_id
    order by r.reading_date, r.created_at, r.id limit 1
  ), m.last_reading, 0)
  from public.meters m where m.project_id = p_project_id and m.id = p_meter_id;
$opening$;
revoke all on function private.mizan_meter_opening_value(uuid,uuid)
  from public, anon, authenticated, service_role;

-- Serialize decisions on the same meter with MRX. Earlier pending rows may
-- have been approved since capture. Never bill an interval already covered
-- by a later invoice. Rejection and waiver remain available for that case.
create function private.mizan_guard_reading_chain()
returns trigger language plpgsql security invoker set search_path = ''
as $chain$
declare
  baseline numeric;
begin
  perform 1 from public.meters m
    where m.id = new.meter_id and m.project_id = new.project_id for update;
  if exists (
    select 1 from public.invoices i
    join public.meter_readings r on r.id = i.source_reading_id and r.project_id = i.project_id
    where i.project_id = new.project_id and i.meter_id = new.meter_id
      and i.status is distinct from 'void' and r.reading_date > new.reading_date
  ) then
    raise exception 'READING_INTERVAL_ALREADY_BILLED' using errcode = '23514';
  end if;
  select r.reading_value into baseline
    from private.mizan_previous_billable_reading(new.project_id,new.meter_id,new.reading_date) r;
  new.previous_reading := coalesce(baseline,private.mizan_meter_opening_value(new.project_id,new.meter_id));
  if new.reading_value < new.previous_reading then
    raise exception 'READING_DECREASE_REQUIRES_EXCEPTION';
  end if;
  new.consumption := new.reading_value - new.previous_reading;
  return new;
end;
$chain$;
revoke all on function private.mizan_guard_reading_chain() from public, anon, authenticated, service_role;

create trigger mizan_guard_reading_chain
before update of quality_review_status on public.meter_readings
for each row
when (old.quality_review_status = 'pending' and new.quality_review_status in ('approved','confirmed'))
execute function private.mizan_guard_reading_chain();

CREATE OR REPLACE FUNCTION public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public AS $$
DECLARE
  actor uuid := auth.uid();
  previous private.mizan_project_period_closures%ROWTYPE;
  closure private.mizan_project_period_closures%ROWTYPE;
  starts_at timestamptz;
  ends_at timestamptz;
  observed_at timestamptz;
  result jsonb;
  continuing jsonb;
BEGIN
  IF actor IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501';
  END IF;
  IF p_project_id IS NULL OR private.mizan_user_role() IS DISTINCT FROM 'project_manager'
    OR private.mizan_can_write_project(p_project_id, 'mizan_project_period_closures', 'insert') IS NOT TRUE
    OR NOT EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.tenants t ON t.id = p.tenant_id AND t.status = 'active'
      JOIN public.profiles u ON u.id = actor AND u.project_id = p.id AND u.tenant_id = p.tenant_id
      WHERE p.id = p_project_id AND p.status = 'active'
    )
  THEN RAISE EXCEPTION 'PERIOD_CLOSURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  IF p_period_start IS NULL OR p_period_end IS NULL OR NOT isfinite(p_period_start)
    OR NOT isfinite(p_period_end) OR p_period_end <= p_period_start
  THEN RAISE EXCEPTION 'PERIOD_RANGE_INVALID' USING ERRCODE = '22023'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('mizan.period-closure:' || p_project_id::text, 0));
  SELECT * INTO closure FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id AND period_start = p_period_start AND period_end = p_period_end;
  IF FOUND THEN RETURN to_jsonb(closure); END IF;

  SELECT * INTO previous FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id ORDER BY period_end DESC LIMIT 1;
  IF previous.id IS NOT NULL AND p_period_start < previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_OVERLAP' USING ERRCODE = '22023';
  END IF;
  IF previous.id IS NOT NULL AND p_period_start > previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_GAP' USING ERRCODE = '22023';
  END IF;

  starts_at := p_period_start::timestamp AT TIME ZONE 'Asia/Aden';
  ends_at := p_period_end::timestamp AT TIME ZONE 'Asia/Aden';
  IF ends_at > clock_timestamp() THEN
    RAISE EXCEPTION 'PERIOD_NOT_ENDED' USING ERRCODE = '22023';
  END IF;

  -- Authorization, project lock, idempotent lookup and range checks precede
  -- this guard. The shared billing lock prevents a concurrent late write.
  PERFORM private.mizan_guard_pending_readings(p_project_id,p_period_start,p_period_end);

  -- One statement observes all sources under the same MVCC snapshot. Flows
  -- use the business-date window; continuing state is observed at closure.
  -- DDD: the ledger owns the amount. The invoice ID is provenance only.
  WITH ledger_balances AS (
    SELECT r.customer_id, ref.id AS source_invoice_id, r.balance
    FROM private.mizan_current_receivables(p_project_id) r
    CROSS JOIN LATERAL (
      SELECT i.id FROM public.invoices i
      WHERE i.project_id = p_project_id AND i.customer_id = r.customer_id
        AND i.status IS DISTINCT FROM 'void'
      ORDER BY i.issue_date DESC NULLS LAST, i.created_at DESC NULLS LAST, i.id DESC
      LIMIT 1
    ) ref
    WHERE r.balance > 0
  )
  SELECT clock_timestamp(), jsonb_build_object(
    'starts_at', starts_at, 'ends_at', ends_at,
    'production_m3', (SELECT sum(c.production_m3) FROM public.pump_operation_cycles c
      WHERE c.project_id = p_project_id AND c.status = 'completed' AND c.stopped_at >= starts_at AND c.stopped_at < ends_at),
    'recorded_consumption_m3', (SELECT sum(r.consumption) FROM public.meter_readings r
      WHERE r.project_id = p_project_id AND r.reading_date >= starts_at AND r.reading_date < ends_at
        AND r.quality_review_status IN ('not_required','confirmed','accepted','approved')),
    'invoice_count', (SELECT count(*) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'invoiced_amount', (SELECT coalesce(sum(i.grand_total), 0) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'approved_collected_amount', (SELECT coalesce(sum(p.amount), 0) FROM public.payments p WHERE p.project_id = p_project_id
      AND p.approval_status = 'approved' AND p.payment_date >= starts_at AND p.payment_date < ends_at),
    'outstanding_amount', (SELECT coalesce(sum(i.balance), 0) FROM ledger_balances i),
    'fault_count', (SELECT count(*) FROM public.faults f WHERE f.project_id = p_project_id
      AND f.reported_at >= starts_at AND f.reported_at < ends_at),
    'service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.started_at >= starts_at AND s.started_at < ends_at),
    'open_service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.status NOT IN ('restored','closed')),
    'maintenance_created_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.created_at >= starts_at AND w.created_at < ends_at),
    'maintenance_closed_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.closed_at >= starts_at AND w.closed_at < ends_at)
  ), jsonb_build_object(
    'work_orders', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_work_order_id',w.id,'status',w.status,'fault_id',w.fault_id) ORDER BY w.id)
      FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id AND w.status NOT IN ('closed','cancelled')), '[]'::jsonb),
    'interruptions', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_interruption_id',s.id,'status',s.status,'started_at',s.started_at) ORDER BY s.id)
      FROM public.service_interruptions s WHERE s.project_id = p_project_id AND s.status NOT IN ('restored','closed')), '[]'::jsonb),
    'pump_cycles', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_cycle_id',c.id,'pump_id',c.pump_id,
        'start_reading_id',r.id,'start_reading',r.reading_value,'started_at',c.started_at) ORDER BY c.id)
      FROM public.pump_operation_cycles c JOIN public.water_production_readings r ON r.id = c.start_reading_id AND r.project_id = c.project_id
      WHERE c.project_id = p_project_id AND c.status = 'running'), '[]'::jsonb),
    'receivables', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.customer_id) FROM ledger_balances i), '[]'::jsonb)
  ) INTO observed_at, result, continuing;

  INSERT INTO private.mizan_project_period_closures (
    project_id, period_start, period_end, closed_at, closed_by, previous_closure_id, opening_source, closing_result, carry_forward
  ) VALUES (
    p_project_id, p_period_start, p_period_end, observed_at, actor, previous.id,
    CASE WHEN previous.id IS NULL THEN jsonb_build_object('kind','initial_project_period','project_id',p_project_id,'period_start',p_period_start)
      ELSE jsonb_build_object('kind','previous_closure','previous_closure_id',previous.id) END,
    result, continuing
  ) RETURNING * INTO closure;

  PERFORM private.mizan_write_audit(p_project_id, 'PROJECT_PERIOD_CLOSED', 'mizan_project_period_closures', closure.id,
    NULL, jsonb_build_object('period_start',p_period_start,'period_end',p_period_end,'previous_closure_id',previous.id), NULL, 'success');
  RETURN to_jsonb(closure);
END;
$$;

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

  select (mr.reading_date at time zone v_timezone)::date into v_previous_date
  from private.mizan_previous_billable_reading(
    v_reading.project_id, v_reading.meter_id, v_reading.reading_date
  ) mr;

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

  v_arrears := private.mizan_receivables_as_of_date(
    v_reading.project_id, v_customer.id, v_period_end
  );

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
      'arrears_as_of',v_period_end,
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

  select mr.reading_value into v_previous
  from private.mizan_previous_billable_reading(v_project_id,p_meter_id,v_reading_date) mr;
  v_previous := coalesce(v_previous,private.mizan_meter_opening_value(v_project_id,p_meter_id));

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

  -- Only mizan_sync_meter_after_invoice advances the meter after acceptance.
  -- A pending reading must not become the next capture's fallback.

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

commit;

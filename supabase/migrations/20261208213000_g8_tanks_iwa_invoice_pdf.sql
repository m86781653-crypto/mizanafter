begin;
set local lock_timeout = '5s';

alter table public.tanks add column full_water_height_m numeric
  check (full_water_height_m > 0 and full_water_height_m < 'Infinity'::numeric);
alter table public.tanks add constraint tanks_project_id_id_g8_unique unique (project_id,id);
alter table public.invoices add column print_identity_snapshot jsonb;

create table private.tank_level_readings (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id),
  tank_id uuid not null,
  observed_at timestamptz not null,
  recorded_at timestamptz not null default now(),
  volume_m3 numeric not null check (volume_m3 >= 0 and volume_m3 < 'Infinity'::numeric),
  level_height_m numeric check (level_height_m >= 0 and level_height_m < 'Infinity'::numeric),
  measurement_method text not null check (measurement_method in ('manual_volume','calibrated_height')),
  recorded_by uuid not null,
  notes text,
  client_capture_id uuid not null,
  foreign key (project_id,tank_id) references public.tanks(project_id,id),
  unique (tank_id, client_capture_id)
);
alter table private.tank_level_readings enable row level security;
revoke all on private.tank_level_readings from public, anon, authenticated, service_role;
create index tank_level_readings_history_idx
  on private.tank_level_readings (tank_id, observed_at desc, recorded_at desc, id desc);

create function private.mizan_guard_measured_tank_level()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare v_measured numeric;
begin
  select r.volume_m3 into v_measured from private.tank_level_readings r
  where r.project_id=old.project_id and r.tank_id=old.id
  order by r.observed_at desc,r.recorded_at desc,r.id desc limit 1;
  if found and new.current_level_m3 is distinct from v_measured then
    raise exception 'TANK_LEVEL_MUST_USE_MEASUREMENT' using errcode='55000';
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_measured_tank_level() from public,anon,authenticated,service_role;
create trigger measured_tank_level_guard before update of current_level_m3 on public.tanks
for each row execute function private.mizan_guard_measured_tank_level();

create function public.mizan_record_tank_level_reading(
  p_project_id uuid, p_tank_id uuid, p_observed_at timestamptz, p_client_capture_id uuid,
  p_volume_m3 numeric default null, p_level_height_m numeric default null, p_notes text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  actor uuid := auth.uid();
  tank public.tanks%rowtype;
  reading private.tank_level_readings%rowtype;
  v_volume numeric;
begin
  if actor is null or p_project_id is null or not private.mizan_can_access_project(p_project_id)
    or not (private.mizan_can_write_project(p_project_id,'tanks','update')
      or private.mizan_has_permission('water.production.capture')) then
    raise exception 'TANK_LEVEL_FORBIDDEN' using errcode = '42501';
  end if;
  select * into tank from public.tanks where id=p_tank_id and project_id=p_project_id for update;
  if not found then raise exception 'TANK_NOT_FOUND' using errcode = '22023'; end if;
  if p_client_capture_id is null or p_observed_at is null or not isfinite(p_observed_at) or p_observed_at > now()
    or (p_volume_m3 is null) = (p_level_height_m is null)
    or coalesce(p_volume_m3,p_level_height_m) < 0
    or coalesce(p_volume_m3,p_level_height_m) >= 'Infinity'::numeric
    or char_length(p_notes) > 1000 then
    raise exception 'INVALID_TANK_MEASUREMENT' using errcode = '22023';
  end if;
  select * into reading from private.tank_level_readings
  where tank_id=p_tank_id and client_capture_id=p_client_capture_id;
  if found then
    if reading.recorded_by <> actor or reading.observed_at <> p_observed_at
      or reading.level_height_m is distinct from p_level_height_m
      or (p_volume_m3 is not null and reading.volume_m3 <> p_volume_m3)
      or reading.notes is distinct from nullif(btrim(p_notes),'') then
      raise exception 'TANK_CAPTURE_ID_REUSED' using errcode = '22023';
    end if;
    return to_jsonb(reading);
  end if;
  if p_level_height_m is not null then
    if tank.full_water_height_m is null or tank.capacity_m3 is null or tank.capacity_m3 <= 0
      or tank.capacity_m3 >= 'Infinity'::numeric or p_level_height_m > tank.full_water_height_m then
      raise exception 'TANK_HEIGHT_CALIBRATION_REQUIRED' using errcode = '22023';
    end if;
    v_volume := round(tank.capacity_m3 * p_level_height_m / tank.full_water_height_m, 6);
  else
    v_volume := p_volume_m3;
  end if;
  if tank.capacity_m3 > 0 and v_volume > tank.capacity_m3 then
    raise exception 'TANK_VOLUME_EXCEEDS_CAPACITY' using errcode = '22023';
  end if;
  insert into private.tank_level_readings(project_id,tank_id,observed_at,volume_m3,level_height_m,measurement_method,recorded_by,notes,client_capture_id)
  values (p_project_id,p_tank_id,p_observed_at,v_volume,p_level_height_m,
    case when p_level_height_m is null then 'manual_volume' else 'calibrated_height' end,actor,nullif(btrim(p_notes),''),p_client_capture_id)
  returning * into reading;
  update public.tanks set current_level_m3=(
    select r.volume_m3 from private.tank_level_readings r where r.tank_id=p_tank_id
    order by r.observed_at desc,r.recorded_at desc,r.id desc limit 1
  ) where id=p_tank_id and project_id=p_project_id;
  return to_jsonb(reading);
end;
$fn$;

create function public.mizan_list_tank_level_readings(
  p_project_id uuid, p_tank_id uuid default null, p_limit integer default 50,
  p_before_observed_at timestamptz default null
)
returns setof private.tank_level_readings language plpgsql stable security definer set search_path = '' as $fn$
begin
  if auth.uid() is null or p_project_id is null or not private.mizan_can_access_project(p_project_id)
    or not private.mizan_has_permission('project.read') then
    raise exception 'TANK_LEVEL_FORBIDDEN' using errcode = '42501';
  end if;
  return query select r.* from private.tank_level_readings r
    where r.project_id=p_project_id and (p_tank_id is null or r.tank_id=p_tank_id)
      and (p_before_observed_at is null or r.observed_at<p_before_observed_at)
    order by r.observed_at desc,r.recorded_at desc,r.id desc
    limit least(200,greatest(1,coalesce(p_limit,50)));
end;
$fn$;

-- Boundary samples must be distinct and within one day of each boundary.
-- Incomplete coverage for any tank invalidates the project delta.
create function private.mizan_tank_storage_delta(p_project_id uuid,p_start timestamptz,p_end timestamptz)
returns numeric language sql stable security definer set search_path = '' as $fn$
  select case when count(*) > 0 and count(*) = count(*) filter (
      where opening.id is not null and closing.id is not null and closing.observed_at > opening.observed_at
    ) then sum(closing.volume_m3 - opening.volume_m3) end
  from public.tanks t
  left join lateral (
    select r.id,r.observed_at,r.volume_m3 from private.tank_level_readings r
    where r.tank_id=t.id and r.project_id=p_project_id and r.observed_at<=p_start and r.observed_at>=p_start-interval '24 hours'
    order by r.observed_at desc,r.recorded_at desc,r.id desc limit 1
  ) opening on true
  left join lateral (
    select r.id,r.observed_at,r.volume_m3 from private.tank_level_readings r
    where r.tank_id=t.id and r.project_id=p_project_id and r.observed_at<=p_end and r.observed_at>=p_end-interval '24 hours'
    order by r.observed_at desc,r.recorded_at desc,r.id desc limit 1
  ) closing on true
  where t.project_id=p_project_id and coalesce(t.created_at,'-infinity'::timestamptz)<=p_end
    and p_end<=now() and p_end>p_start and auth.uid() is not null
    and private.mizan_can_access_project(p_project_id) and private.mizan_has_permission('project.read')
$fn$;

revoke all on function public.mizan_record_tank_level_reading(uuid,uuid,timestamptz,uuid,numeric,numeric,text) from public,anon,authenticated,service_role;
grant execute on function public.mizan_record_tank_level_reading(uuid,uuid,timestamptz,uuid,numeric,numeric,text) to authenticated;
revoke all on function public.mizan_list_tank_level_readings(uuid,uuid,integer,timestamptz) from public,anon,authenticated,service_role;
grant execute on function public.mizan_list_tank_level_readings(uuid,uuid,integer,timestamptz) to authenticated;
revoke all on function private.mizan_tank_storage_delta(uuid,timestamptz,timestamptz) from public,anon,authenticated,service_role;
grant execute on function private.mizan_tank_storage_delta(uuid,timestamptz,timestamptz) to authenticated;

create function private.mizan_guard_print_identity_snapshot()
returns trigger language plpgsql set search_path='' as $fn$
begin
  if new.print_identity_snapshot is distinct from old.print_identity_snapshot then
    raise exception 'INVOICE_PRINT_IDENTITY_IMMUTABLE' using errcode='55000';
  end if;
  return new;
end;
$fn$;
revoke all on function private.mizan_guard_print_identity_snapshot() from public,anon,authenticated,service_role;
create trigger invoice_print_identity_immutable before update of print_identity_snapshot on public.invoices
for each row execute function private.mizan_guard_print_identity_snapshot();

-- Record actual tier allocations at issue time. Amounts here are unrounded
-- products; the segment's charged fees retain the existing whole-YER policy.
create function private.mizan_invoice_tier_snapshot(p_tariff_id uuid,p_consumption numeric,p_days integer,p_reference_days integer)
returns jsonb language sql stable set search_path='' as $fn$
  select coalesce(jsonb_agg(jsonb_build_object(
    'from_m3', x.from_m3, 'to_m3', x.to_m3, 'quantity_m3', x.quantity,
    'price_per_m3', x.price_per_m3, 'amount', x.quantity*x.price_per_m3
  ) order by x.from_m3), '[]'::jsonb)
  from (
    select t.from_m3,t.to_m3,t.price_per_m3,
      greatest(least(p_consumption, t.to_m3*(p_days::numeric/p_reference_days))
        - t.from_m3*(p_days::numeric/p_reference_days),0) as quantity
    from public.tariff_tiers t where t.tariff_id=p_tariff_id
  ) x where x.quantity>0
$fn$;
revoke all on function private.mizan_invoice_tier_snapshot(uuid,numeric,integer,integer) from public,anon,authenticated,service_role;

create or replace view public.mizan_water_balance
with (security_invoker=true)
as
with production as (
  select c.project_id,
         (c.stopped_at at time zone 'Asia/Aden')::date as period_date,
         coalesce(sum(c.production_m3), 0) as production_m3
  from public.pump_operation_cycles c
  where c.status = 'completed' and c.stopped_at is not null
  group by c.project_id, (c.stopped_at at time zone 'Asia/Aden')::date
), consumption as (
  select r.project_id,
         (r.reading_date at time zone 'Asia/Aden')::date as period_date,
         coalesce(sum(r.consumption), 0) as recorded_consumption_m3
  from public.meter_readings r
  where r.quality_review_status in ('not_required','confirmed','accepted','approved')
    and r.reading_date is not null
  group by r.project_id, (r.reading_date at time zone 'Asia/Aden')::date
), periods as (
  select project_id, period_date from production
  union
  select project_id, period_date from consumption
)
select p.project_id,
       p.period_date,
       coalesce(pr.production_m3, 0) as production_m3,
       coalesce(c.recorded_consumption_m3, 0) as recorded_consumption_m3,
       coalesce(pr.production_m3, 0) - coalesce(c.recorded_consumption_m3, 0) as unaccounted_gap_m3,
       (pr.project_id is not null) as has_production,
       (c.project_id is not null) as has_consumption,
       s.delta as tank_storage_delta_m3,
       s.delta is not null as tank_storage_adjusted,
       case when pr.project_id is not null and c.project_id is not null
         then pr.production_m3 - c.recorded_consumption_m3 - s.delta end as water_balance_adjusted_gap_m3
from periods p
left join production pr using (project_id, period_date)
left join consumption c using (project_id, period_date)
cross join lateral (
  select private.mizan_tank_storage_delta(p.project_id,p.period_date::timestamp at time zone 'Asia/Aden',
    (p.period_date+1)::timestamp at time zone 'Asia/Aden') as delta
) s;

create or replace function public.mizan_operational_report(p_project_id uuid,p_period_start date,p_period_end date)
returns jsonb language plpgsql security invoker set search_path=''
as $function$
declare v_start timestamptz;v_end timestamptz;v_result jsonb;v_storage_delta numeric;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 if p_project_id is null or p_period_start is null or p_period_end is null then raise exception 'REPORT_PARAMETERS_REQUIRED'; end if;
 if p_period_end<=p_period_start then raise exception 'REPORT_PERIOD_INVALID'; end if;
 if not private.mizan_can_access_project(p_project_id) then raise exception 'REPORT_PROJECT_FORBIDDEN'; end if;
 v_start:=p_period_start::timestamp at time zone 'Asia/Aden';
 v_end:=p_period_end::timestamp at time zone 'Asia/Aden';
 v_storage_delta:=private.mizan_tank_storage_delta(p_project_id,v_start,least(v_end,now()));
 select jsonb_build_object(
 'project_id',p_project_id,'period_start',p_period_start,'period_end',p_period_end-1,
 'customer_count',(select count(*) from public.customers c where c.project_id=p_project_id),
 'meter_count',(select count(*) from public.meters m where m.project_id=p_project_id),
 'invoice_count',(select count(*) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),
 'invoiced_amount',coalesce((select sum(coalesce(i.grand_total,0)) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),0),
 'period_new_invoiced_amount',coalesce((select sum(i.total_amount) from public.invoices i
   where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end and i.status <> 'void'),0),
 'approved_collected_amount',coalesce((select sum(coalesce(p.amount,0)) from public.payments p where p.project_id=p_project_id and p.approval_status='approved' and p.payment_date>=v_start and p.payment_date<v_end),0),
 'current_outstanding_amount',coalesce((select sum(r.balance) from private.mizan_current_receivables(p_project_id) r),0),
 'reading_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end),
 'reading_anomaly_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and coalesce(r.anomaly_flag,false)),
 'accepted_reading_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),
 'production_m3',coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0),
 'recorded_consumption_m3',coalesce((select sum(coalesce(r.consumption,0)) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),0),
 'water_balance_gap_m3',
 coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0)
 - coalesce((select sum(coalesce(r.consumption,0)) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),0),
 'water_balance_has_production',exists(select 1 from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),
 'water_balance_has_consumption',exists(select 1 from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),
 'fault_count',(select count(*) from public.faults f where f.project_id=p_project_id and f.reported_at>=v_start and f.reported_at<v_end),
 'open_fault_count',(select count(*) from public.faults f where f.project_id=p_project_id and f.status not in ('closed','resolved')),
 'maintenance_created_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at>=v_start and w.created_at<v_end),
 'maintenance_completed_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),
 'maintenance_closed_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.closed_at>=v_start and w.closed_at<v_end),
 'maintenance_cost',coalesce((select sum(coalesce(w.cost,0)) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),0),
 'maintenance_downtime_hours',coalesce((select sum(coalesce(w.downtime_hours,0)) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),0),
 'open_maintenance_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at<v_end and w.status in ('open','in_progress','review_required')),
 'service_interruption_count',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.started_at>=v_start and s.started_at<v_end),
 'coverage_equivalent_person_days',(
   select sum(s.coverage_equivalent_person_days)
   from public.service_interruptions s
   where s.project_id=p_project_id and s.started_at>=v_start and s.started_at<v_end
 ),
 'open_service_interruption_count',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.status not in ('restored','closed')),
 'data_quality',jsonb_build_object('period_is_valid',true,'water_balance_is_comparable',
   exists(select 1 from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end)
   and exists(select 1 from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved'))
   and not exists (
     select (c.stopped_at at time zone 'Asia/Aden')::date
     from public.pump_operation_cycles c
     where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end
     except
     select (r.reading_date at time zone 'Asia/Aden')::date
     from public.meter_readings r
     where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end
       and r.quality_review_status in ('not_required','confirmed','accepted','approved')
   )
   and not exists (
     select (r.reading_date at time zone 'Asia/Aden')::date
     from public.meter_readings r
     where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end
       and r.quality_review_status in ('not_required','confirmed','accepted','approved')
     except
     select (c.stopped_at at time zone 'Asia/Aden')::date
     from public.pump_operation_cycles c
     where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end
   ))
 ) into v_result;
 return v_result || jsonb_build_object(
   'tank_storage_delta_m3',v_storage_delta,
   'tank_storage_adjusted',v_storage_delta is not null,
   'water_balance_adjusted_gap_m3',
     case when (v_result->'data_quality'->>'water_balance_is_comparable')::boolean
       then (v_result->>'water_balance_gap_m3')::numeric-v_storage_delta end
 );
end;$function$;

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

  select jsonb_build_object('authority',coalesce(parent.name_ar,t.name_ar), 'project',p.name_ar,
     'organization',o.name_ar,'phone',o.phone,'email',o.email,'address',coalesce(o.address,p.address))
    into v_issuer
    from public.projects p left join public.tenants t on t.id=p.tenant_id
    left join public.tenants parent on parent.id=t.parent_tenant_id
    left join public.organizations o on o.id=p.organization_id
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
        'classification',v_customer.customer_type,'household_members',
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

commit;

-- WP-01 additive, backward-compatible water-balance and observation chronology update.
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
       (c.project_id is not null) as has_consumption
from periods p
left join production pr using (project_id, period_date)
left join consumption c using (project_id, period_date);

comment on view public.mizan_water_balance is
  'Backward-compatible daily balance; independent source flags distinguish measured zero from missing. Production uses completed-cycle stop date; MRX uses accepted reading_date in Asia/Aden.';

create or replace function public.mizan_operational_report(p_project_id uuid,p_period_start date,p_period_end date)
returns jsonb language plpgsql security invoker set search_path=''
as $function$
declare v_start timestamptz;v_end timestamptz;v_result jsonb;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 if p_project_id is null or p_period_start is null or p_period_end is null then raise exception 'REPORT_PARAMETERS_REQUIRED'; end if;
 if p_period_end<=p_period_start then raise exception 'REPORT_PERIOD_INVALID'; end if;
 if not private.mizan_can_access_project(p_project_id) then raise exception 'REPORT_PROJECT_FORBIDDEN'; end if;
 v_start:=p_period_start::timestamp at time zone 'Asia/Aden';
 v_end:=p_period_end::timestamp at time zone 'Asia/Aden';
 select jsonb_build_object(
 'project_id',p_project_id,'period_start',p_period_start,'period_end',p_period_end-1,
 'customer_count',(select count(*) from public.customers c where c.project_id=p_project_id),
 'meter_count',(select count(*) from public.meters m where m.project_id=p_project_id),
 'invoice_count',(select count(*) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),
 'invoiced_amount',coalesce((select sum(coalesce(i.grand_total,0)) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),0),
 'approved_collected_amount',coalesce((select sum(coalesce(p.amount,0)) from public.payments p where p.project_id=p_project_id and p.approval_status='approved' and p.payment_date>=v_start and p.payment_date<v_end),0),
 'current_outstanding_amount',coalesce((select sum(greatest(coalesce(i.balance,0),0)) from public.invoices i where i.project_id=p_project_id and i.status<>'paid'),0),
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
 return v_result;
end;$function$;


create or replace function private.mizan_validate_production_observation_time()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if new.captured_at is null then
    raise exception 'PRODUCTION_CAPTURE_TIME_REQUIRED' using errcode = '22023';
  end if;
  if new.captured_at > now() + interval '5 minutes' then
    raise exception 'PRODUCTION_CAPTURE_TIME_IN_FUTURE' using errcode = '22023';
  end if;
  return new;
end;
$function$;
revoke all on function private.mizan_validate_production_observation_time() from public, anon, authenticated;
drop trigger if exists trg_validate_production_observation_time on public.water_production_readings;
create trigger trg_validate_production_observation_time
before insert or update of captured_at on public.water_production_readings
for each row execute function private.mizan_validate_production_observation_time();

create or replace function private.mizan_validate_production_cycle_observation_order()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare
  v_start_captured_at timestamptz;
  v_stop_captured_at timestamptz;
begin
  if new.start_reading_id is not null then
    select r.captured_at into v_start_captured_at
    from public.water_production_readings r
    where r.id = new.start_reading_id and r.project_id = new.project_id
      and r.production_meter_id = new.production_meter_id;
    if not found then raise exception 'PRODUCTION_START_OBSERVATION_SCOPE_INVALID' using errcode = '22023'; end if;
    if new.started_at is null or new.started_at < v_start_captured_at then
      raise exception 'PRODUCTION_START_TIME_PRECEDES_OBSERVATION' using errcode = '22023';
    end if;
  end if;
  if new.stop_reading_id is not null then
    select r.captured_at into v_stop_captured_at
    from public.water_production_readings r
    where r.id = new.stop_reading_id and r.project_id = new.project_id
      and r.production_meter_id = new.production_meter_id;
    if not found then raise exception 'PRODUCTION_STOP_OBSERVATION_SCOPE_INVALID' using errcode = '22023'; end if;
    if new.stopped_at is null or new.stopped_at < v_stop_captured_at then
      raise exception 'PRODUCTION_STOP_TIME_PRECEDES_OBSERVATION' using errcode = '22023';
    end if;
    if new.started_at is not null and new.stopped_at < new.started_at then
      raise exception 'PRODUCTION_CYCLE_TIME_ORDER_INVALID' using errcode = '22023';
    end if;
  end if;
  if new.started_at > now() + interval '5 minutes'
     or (new.stopped_at is not null and new.stopped_at > now() + interval '5 minutes') then
    raise exception 'PRODUCTION_CYCLE_TIME_IN_FUTURE' using errcode = '22023';
  end if;
  return new;
end;
$function$;
revoke all on function private.mizan_validate_production_cycle_observation_order() from public, anon, authenticated;
drop trigger if exists trg_validate_production_cycle_observation_order on public.pump_operation_cycles;
create trigger trg_validate_production_cycle_observation_order
before insert or update of started_at, start_reading_id, stopped_at, stop_reading_id
on public.pump_operation_cycles for each row
execute function private.mizan_validate_production_cycle_observation_order();
revoke all on public.mizan_water_balance from public, anon;
grant select on public.mizan_water_balance to authenticated;

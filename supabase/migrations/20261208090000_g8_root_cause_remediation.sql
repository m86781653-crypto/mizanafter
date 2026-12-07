begin;

create or replace function private.mizan_can_access_project(target_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path=''
as $$
select exists (
  select 1
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where p.id = target_project_id
    and p.status = 'active'
    and t.status = 'active'
    and (
      private.mizan_is_platform_admin()
      or p.tenant_id = private.mizan_user_tenant_id()
      or (
        private.mizan_user_role() = 'central_governance'
        and t.tenant_type = 'sub_tenant'
        and exists (
          select 1 from public.tenants parent
          where parent.id = t.parent_tenant_id
            and parent.id = private.mizan_user_tenant_id()
            and parent.tenant_type = 'main_tenant'
            and parent.status = 'active'
        )
      )
    )
)
$$;

create or replace function private.mizan_can_write_project(
  target_project_id uuid,
  table_name text,
  operation text
)
returns boolean
language plpgsql
stable
security definer
set search_path=''
as $function$
declare
  role_code text;
begin
  if target_project_id is null or private.mizan_user_tenant_id() is null then
    return false;
  end if;

  if not private.mizan_can_access_project(target_project_id) then
    return false;
  end if;

  if private.mizan_is_platform_admin() then
    return true;
  end if;

  role_code := private.mizan_user_role();

  if role_code = 'central_governance' then
    return false;
  end if;

  -- Financial and measurement separation of duties.
  if table_name = 'meter_readings' then
    return operation = 'insert'
      and private.mizan_has_permission('meter.capture');
  end if;

  if table_name = 'payments' then
    if operation = 'insert' then
      return private.mizan_has_permission('collection.record');
    end if;
    if operation = 'update' then
      return private.mizan_has_permission('collection.approve');
    end if;
    return false;
  end if;

  -- Invoices are system-generated from governed readings. Direct client
  -- UPDATE/DELETE would break auditability and calculation lineage.
  if table_name = 'invoices' then
    if operation = 'select' then
      return private.mizan_has_permission('project.read');
    end if;
    return false;
  end if;

  if table_name in ('tariffs','tariff_tiers') then
    return operation in ('insert','update')
      and private.mizan_has_permission('billing.manage');
  end if;

  if table_name in ('customers','meters') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('customer.manage');
    end if;
    if operation = 'delete' then
      return private.mizan_has_permission('customer.manage')
        and role_code = 'project_manager';
    end if;
    return false;
  end if;

  if table_name in ('faults','maintenance_work_orders','service_interruptions') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('maintenance.manage')
        or private.mizan_has_permission('maintenance.execute');
    end if;
    return false;
  end if;

  if table_name in ('assets','wells','pumps','tanks') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('project.manage');
    end if;
    return false;
  end if;

  if table_name in ('notifications','kpi_snapshots') then
    return operation in ('insert','update')
      and role_code = 'project_manager';
  end if;

  -- Audit/AI logs are system-owned and must never be client-written.
  if table_name in ('audit_logs','ai_logs') then
    return false;
  end if;

  return operation in ('insert','update')
    and private.mizan_has_permission('project.manage');
end;
$function$;

create function private.mizan_evidence_project_id(object_name text)
returns uuid language sql immutable set search_path = ''
as $$
  select case when split_part(object_name, '/', 1)
    ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then split_part(object_name, '/', 1)::uuid end
$$;
revoke all on function private.mizan_evidence_project_id(text) from public, anon;
grant execute on function private.mizan_evidence_project_id(text) to authenticated;

-- Keep legacy subscriber evidence readable while reserving the production namespace.
alter policy mizan_meter_readings_evidence_select on storage.objects
using (
  bucket_id = 'meter-readings'
  and coalesce((storage.foldername(name))[2], '') <> 'production'
  and private.mizan_can_access_project(private.mizan_evidence_project_id(name))
  and private.mizan_user_role() <> 'central_governance'
  and private.mizan_has_permission('project.read')
);

alter policy mizan_meter_readings_evidence_insert on storage.objects
with check (
  bucket_id = 'meter-readings'
  and cardinality(storage.foldername(name)) = 2
  and (storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$'
  and private.mizan_can_write_project(private.mizan_evidence_project_id(name), 'meter_readings', 'insert')
);

-- The subscriber upload flow is append-only. Existing write boundaries already
-- deny subscriber UPDATE and DELETE. Only staged cleanup has a DELETE policy.
drop policy mizan_meter_readings_evidence_update on storage.objects;
drop policy mizan_meter_readings_evidence_delete on storage.objects;

alter policy mizan_water_production_evidence_select on storage.objects
using (
  bucket_id = 'meter-readings'
  and (storage.foldername(name))[2] = 'production'
  and private.mizan_can_access_project(private.mizan_evidence_project_id(name))
  and private.mizan_has_permission('water.production.read')
);

alter policy mizan_water_production_evidence_insert on storage.objects
with check (
  bucket_id = 'meter-readings'
  and (storage.foldername(name))[2] = 'production'
  and (storage.foldername(name))[3] ~* '^[0-9a-f-]{36}$'
  and private.mizan_can_access_project(private.mizan_evidence_project_id(name))
  and private.mizan_has_permission('water.production.capture')
  and (
    cardinality(storage.foldername(name)) = 3
    or (
      (storage.foldername(name))[4] = 'interruption'
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_interruption_evidence_upload_allowed(name)
    )
  )
);

update storage.buckets
set allowed_mime_types = array['image/jpeg','image/png','image/webp'],
    file_size_limit = 10485760
where id = 'meter-readings';

alter table public.water_production_readings
  add column device_captured_at timestamptz;
comment on column public.water_production_readings.device_captured_at is
  'Client-reported context only. captured_at is the official server timestamp for new captures.';

create or replace function public.mizan_capture_water_production_reading(
 p_production_meter_id uuid,p_reading_value numeric,p_captured_at timestamptz default null,p_capture_phase text default 'check',
 p_image_url text default null,p_gps_lat numeric default null,p_gps_lng numeric default null,p_gps_accuracy numeric default null,
 p_notes text default null,p_detected_serial_number text default null,p_ai_confidence numeric default null,p_ai_model text default null)
returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_uid uuid:=auth.uid();v_meter public.water_production_meters%rowtype;v_id uuid;v_prefix text;v_expected_serial text;v_detected_serial text;
begin
 if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
 if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN' using errcode='42501'; end if;
 if p_reading_value is null or p_reading_value<0 then raise exception 'READING_VALUE_INVALID' using errcode='22023'; end if;
 if p_capture_phase not in('start','stop','check') then raise exception 'CAPTURE_PHASE_INVALID' using errcode='22023'; end if;
 select * into v_meter from public.water_production_meters where id=p_production_meter_id and status='active';
 if not found then raise exception 'PRODUCTION_METER_NOT_FOUND' using errcode='22023'; end if;
 if not private.mizan_can_access_project(v_meter.project_id) then raise exception 'PROJECT_ACCESS_DENIED' using errcode='42501'; end if;
 if nullif(trim(coalesce(p_image_url,'')),'') is null then raise exception 'PRODUCTION_EVIDENCE_IMAGE_REQUIRED' using errcode='22023'; end if;
 if nullif(trim(coalesce(v_meter.serial_number,'')),'') is null then raise exception 'PRODUCTION_METER_SERIAL_REQUIRED' using errcode='22023'; end if;
 if p_ai_confidence is null or p_ai_confidence<70 or p_ai_confidence>100 then raise exception 'PRODUCTION_OCR_CONFIDENCE_INVALID' using errcode='22023'; end if;
 if nullif(trim(coalesce(p_ai_model,'')),'') is null then raise exception 'PRODUCTION_OCR_MODEL_REQUIRED' using errcode='22023'; end if;
 v_expected_serial:=upper(regexp_replace(trim(v_meter.serial_number),'[^a-zA-Z0-9]+','','g'));
 v_detected_serial:=upper(regexp_replace(trim(coalesce(p_detected_serial_number,'')),'[^a-zA-Z0-9]+','','g'));
 if v_detected_serial='' or v_expected_serial<>v_detected_serial then raise exception 'PRODUCTION_METER_IDENTITY_MISMATCH' using errcode='22023'; end if;
 v_prefix:=v_meter.project_id::text||'/production/'||v_meter.id::text||'/';
 if left(p_image_url,length(v_prefix))<>v_prefix then raise exception 'PRODUCTION_EVIDENCE_PATH_INVALID' using errcode='22023'; end if;
 insert into public.water_production_readings(project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,device_captured_at,capture_phase,image_url,gps_lat,gps_lng,gps_accuracy,captured_by,notes,ai_detected_serial_number,ai_confidence,ai_model)
 values(v_meter.project_id,v_meter.id,v_meter.well_id,v_meter.pump_id,p_reading_value,now(),p_captured_at,p_capture_phase,nullif(trim(p_image_url),''),p_gps_lat,p_gps_lng,p_gps_accuracy,v_uid,nullif(trim(coalesce(p_notes,'')),''),nullif(trim(coalesce(p_detected_serial_number,'')),''),p_ai_confidence,nullif(trim(coalesce(p_ai_model,'')),'') )
 returning id into v_id;
 return v_id;
end;$function$;

create or replace function public.mizan_start_pump_operation_cycle(p_production_meter_id uuid,p_reading_id uuid,p_started_at timestamptz default now(),p_notes text default null) returns uuid language plpgsql security definer set search_path to '' as $fn$
declare v_uid uuid:=auth.uid();v_reading public.water_production_readings%rowtype;v_id uuid;
begin
if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501';end if;
if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN' using errcode='42501';end if;
select * into v_reading from public.water_production_readings where id=p_reading_id and production_meter_id=p_production_meter_id and capture_phase='start' and captured_by=v_uid and status='pending';
if not found then raise exception 'START_READING_INVALID' using errcode='22023';end if;
if not private.mizan_can_access_project(v_reading.project_id) then raise exception 'PROJECT_ACCESS_DENIED' using errcode='42501';end if;
if exists(select 1 from public.pump_operation_cycles where project_id=v_reading.project_id and pump_id=v_reading.pump_id and status='running') then raise exception 'PUMP_ALREADY_RUNNING' using errcode='23505';end if;
insert into public.pump_operation_cycles(project_id,well_id,pump_id,production_meter_id,started_at,start_reading_id,started_by,notes)
values(v_reading.project_id,v_reading.well_id,v_reading.pump_id,v_reading.production_meter_id,v_reading.captured_at,v_reading.id,v_uid,nullif(trim(p_notes),'')) returning id into v_id;
return v_id;end;$fn$;

create or replace function public.mizan_stop_pump_operation_cycle(p_cycle_id uuid,p_reading_id uuid,p_stopped_at timestamptz default now(),p_notes text default null) returns numeric language plpgsql security definer set search_path to '' as $fn$
declare v_uid uuid:=auth.uid();v_cycle public.pump_operation_cycles%rowtype;v_stop public.water_production_readings%rowtype;v_start public.water_production_readings%rowtype;v_production numeric;
begin
if v_uid is null then raise exception 'AUTH_REQUIRED' using errcode='42501';end if;
if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN' using errcode='42501';end if;
select * into v_cycle from public.pump_operation_cycles where id=p_cycle_id and status='running' for update;
if not found then raise exception 'RUNNING_CYCLE_NOT_FOUND' using errcode='22023';end if;
if not private.mizan_can_access_project(v_cycle.project_id) then raise exception 'PROJECT_ACCESS_DENIED' using errcode='42501';end if;
select * into v_stop from public.water_production_readings where id=p_reading_id and production_meter_id=v_cycle.production_meter_id and pump_id=v_cycle.pump_id and capture_phase='stop' and captured_by=v_uid and status='pending';
if not found then raise exception 'STOP_READING_INVALID' using errcode='22023';end if;
select * into v_start from public.water_production_readings where id=v_cycle.start_reading_id;
if v_stop.reading_value<v_start.reading_value then raise exception 'METER_ROLLOVER_OR_INVALID_READING' using errcode='22023';end if;
if v_stop.captured_at<v_cycle.started_at then raise exception 'STOP_TIME_INVALID' using errcode='22023';end if;
v_production:=v_stop.reading_value-v_start.reading_value;
update public.pump_operation_cycles set stopped_at=v_stop.captured_at,stop_reading_id=v_stop.id,production_m3=v_production,status='completed',stopped_by=v_uid,notes=coalesce(nullif(trim(p_notes),''),notes),updated_at=now() where id=v_cycle.id;
update public.water_production_readings set status='accepted' where id in(v_start.id,v_stop.id);
return v_production;end;$fn$;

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

-- Count each billed charge once, including an imported opening balance if
-- the first invoice carries debt. Apply approved amounts from every invoice,
-- even when a payment was assigned to an earlier invoice after a rollover.
create function private.mizan_current_receivables(p_project_id uuid)
returns table(customer_id uuid, balance numeric) language sql stable set search_path = ''
as $$
  with charges as (
    select i.customer_id,
      coalesce(i.grand_total, 0) - coalesce(i.previous_balance, 0) - coalesce(i.amount_paid, 0) as movement,
      first_value(coalesce(i.previous_balance, 0)) over (
        partition by i.customer_id
        order by i.issue_date nulls last, i.created_at nulls last, i.id
      ) as opening_balance
    from public.invoices i
    where i.project_id = p_project_id and i.status is distinct from 'void'
  )
  select charges.customer_id, greatest(sum(movement) + max(opening_balance), 0)
  from charges
  group by charges.customer_id
$$;
revoke all on function private.mizan_current_receivables(uuid) from public, anon;
grant execute on function private.mizan_current_receivables(uuid) to authenticated;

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

create or replace function public.mizan_list_project_users(p_project_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_actor_role text := private.mizan_user_role();
  v_users jsonb;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if not private.mizan_can_access_project(p_project_id) then
    raise exception 'FORBIDDEN_PROJECT_SCOPE' using errcode='42501';
  end if;
  if not exists (
    select 1 from public.projects p
    join public.tenants t on t.id = p.tenant_id
    where p.id = p_project_id and t.tenant_type = 'sub_tenant'
      and (
        (v_actor_role = 'central_governance'
          and t.parent_tenant_id = private.mizan_user_tenant_id()
          and private.mizan_has_permission('governance.users.manage'))
        or (v_actor_role = 'project_manager'
          and t.id = private.mizan_user_tenant_id()
          and private.mizan_has_permission('project.read')
          and exists (select 1 from public.profiles actor
                      where actor.id = auth.uid() and actor.project_id = p.id))
      )
  ) then
    raise exception 'FORBIDDEN' using errcode='42501';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', p.id, 'email', p.email, 'full_name', p.full_name,
      'phone', p.phone, 'role', p.role, 'tenant_id', p.tenant_id,
      'project_id', p.project_id, 'must_change_password', case when v_actor_role = 'central_governance' then p.must_change_password end
    ) order by p.role
  ), '[]'::jsonb)
  into v_users
  from public.profiles p
  where p.project_id = p_project_id
    and p.role in ('project_manager','meter_reader','collection_officer','operations_maintenance');

  return jsonb_build_object('project_id', p_project_id, 'users', v_users);
end;
$function$;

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
  v_tariff_count integer;
  v_last_segment boolean;
  v_segments jsonb := '[]'::jsonb;
  v_timezone text;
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

  select count(*) into v_tariff_count
  from public.tariffs t
  where t.project_id = v_reading.project_id
    and t.customer_type = coalesce(v_customer.customer_type,'residential')
    and t.is_active = true
    and t.effective_from <= v_period_end
    and (t.effective_to is null or t.effective_to >= v_period_start);

  if v_tariff_count = 0 then raise exception 'ACTIVE_TARIFF_NOT_FOUND'; end if;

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

    if not found then raise exception 'ACTIVE_TARIFF_NOT_FOUND_FOR_DATE'; end if;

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

    v_segment_end := v_period_end - 1;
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

    v_base_fee := v_included_m3 * coalesce(v_tariff.base_price_per_m3,0);
    v_tiered_fee := case
      when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id, v_tiered_m3, v_segment_days)
      else 0
    end;

    v_fixed_fee := coalesce(v_tariff.fixed_fee,0)
      * v_segment_days
      / greatest(v_tariff.reference_period_days,1);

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

    if not found then raise exception 'ACTIVE_TARIFF_NOT_FOUND'; end if;

    v_household_members := private.mizan_household_members_for_date(v_customer.id, v_period_end);
    v_allowance_m3 := v_household_members * coalesce(v_tariff.base_liters_per_person_per_day,50) / 1000;
    v_included_m3 := least(v_consumption,v_allowance_m3);
    v_tiered_m3 := greatest(v_consumption-v_allowance_m3,0);
    v_base_fee := v_included_m3 * coalesce(v_tariff.base_price_per_m3,0);
    v_tiered_fee := case when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id,v_tiered_m3,1)
      else 0 end;
    v_fixed_fee := coalesce(v_tariff.fixed_fee,0) / greatest(v_tariff.reference_period_days,1);
    v_current_charge := v_base_fee + v_tiered_fee + v_fixed_fee;
    v_segments := jsonb_build_array(jsonb_build_object(
      'start_date',v_period_end,'end_date',v_period_end,'days',1,
      'household_members',v_household_members,'tariff_id',v_tariff.id,
      'tariff_version',v_tariff.version,'reference_period_days',v_tariff.reference_period_days,
      'allocated_consumption_m3',v_consumption,'allowance_m3',v_allowance_m3,
      'included_m3',v_included_m3,'tiered_m3',v_tiered_m3,
      'base_fee',v_base_fee,'tiered_fee',v_tiered_fee,'fixed_fee',v_fixed_fee
    ));
  end if;

  select coalesce((
    select r.balance from private.mizan_current_receivables(v_customer.project_id) r
    where r.customer_id = v_customer.id
  ), 0) into v_arrears;

  v_grand_total := v_current_charge + v_arrears;

  select coalesce(sum((s->>'allowance_m3')::numeric),0),
         coalesce(sum((s->>'included_m3')::numeric),0),
         coalesce(sum((s->>'tiered_m3')::numeric),0),
         coalesce(sum((s->>'fixed_fee')::numeric),0)
    into v_allowance_m3, v_included_m3, v_tiered_m3, v_fixed_fee
  from jsonb_array_elements(v_segments) s;

  insert into public.invoices(
    project_id,customer_id,meter_id,invoice_number,
    billing_period_start,billing_period_end,
    previous_reading,current_reading,consumption_m3,
    fixed_fee,consumption_fee,total_amount,
    previous_balance,grand_total,amount_paid,balance,status,
    source_reading_id,tariff_id,tariff_version,
    included_consumption_m3,tiered_consumption_m3,
    billing_days,allowance_m3,household_members,fixed_fee_prorated,calculation_snapshot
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

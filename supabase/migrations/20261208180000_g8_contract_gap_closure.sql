begin;
set local lock_timeout = '5s';

-- Fail closed on ambiguous existing data; reconciliation requires an owner decision.
lock table public.projects in share row exclusive mode;
do $preflight$
begin
  if exists (
    select 1 from public.projects where tenant_id is not null
    group by tenant_id having count(*) > 1
  ) then
    raise exception 'PROJECT_TENANT_DUPLICATES_REQUIRE_RECONCILIATION' using errcode = '23505';
  end if;
end;
$preflight$;

alter table public.projects
  add constraint projects_one_per_tenant unique (tenant_id);

update public.tenants
set name_ar = 'هيئة مياه الريف بمحافظة تعز'
where tenant_type = 'main_tenant' and name_ar = 'هيئة مياه الريف';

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
 -- Match an exact object key in the evidence bucket and hold it through the insert.
 perform 1 from storage.objects o
 where o.bucket_id = 'meter-readings' and o.name = p_image_url
 for share;
 if not found then
   raise exception 'PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND' using errcode = '22023';
 end if;
 insert into public.water_production_readings(project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,device_captured_at,capture_phase,image_url,gps_lat,gps_lng,gps_accuracy,captured_by,notes,ai_detected_serial_number,ai_confidence,ai_model)
 values(v_meter.project_id,v_meter.id,v_meter.well_id,v_meter.pump_id,p_reading_value,now(),p_captured_at,p_capture_phase,nullif(trim(p_image_url),''),p_gps_lat,p_gps_lng,p_gps_accuracy,v_uid,nullif(trim(coalesce(p_notes,'')),''),nullif(trim(coalesce(p_detected_serial_number,'')),''),p_ai_confidence,nullif(trim(coalesce(p_ai_model,'')),'') )
 returning id into v_id;
 return v_id;
end;$function$;

create or replace function public.mizan_capture_interruption_meter_reading(
 p_interruption_id uuid,p_reading_value numeric,p_captured_at timestamptz,p_image_url text,p_gps_lat numeric default null,
 p_gps_lng numeric default null,p_gps_accuracy numeric default null,p_notes text default null,p_evidence_phase text default 'stop',
 p_detected_serial_number text default null,p_ai_confidence numeric default null,p_ai_model text default null)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
  v_i public.service_interruptions;
  v_r public.water_production_readings;
  v_reading_id uuid;
  v_meter uuid;
  v_expected_path text;
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN'; end if;

  select * into v_i
  from public.service_interruptions
  where id = p_interruption_id
  for update;
  if v_i.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_i.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN'; end if;
  if p_evidence_phase is null or p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;

  v_meter := v_i.production_meter_id;
  if v_meter is null and v_i.pump_id is not null then
    select id into v_meter
    from public.water_production_meters
    where project_id = v_i.project_id and pump_id = v_i.pump_id and status = 'active'
    order by created_at desc
    limit 1;
  end if;
  if v_meter is null then raise exception 'PRODUCTION_METER_REQUIRED'; end if;

  v_expected_path := v_i.project_id::text || '/production/' || v_meter::text
    || '/interruption/' || v_i.id::text || '/';
  if nullif(trim(coalesce(p_image_url,'')),'') is null then raise exception 'INTERRUPTION_EVIDENCE_IMAGE_REQUIRED'; end if;
  if left(p_image_url,length(v_expected_path)) <> v_expected_path then raise exception 'INTERRUPTION_EVIDENCE_PATH_INVALID'; end if;

  if split_part(p_image_url,'/',6) <> '_staged' then
    raise exception 'EVIDENCE_INTENT_REQUIRED' using errcode = '22023';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where object_path = p_image_url
  for update;

  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;
  if v_intent.interruption_id <> v_i.id
    or v_intent.project_id <> v_i.project_id
    or v_intent.production_meter_id <> v_meter
    or v_intent.evidence_phase <> p_evidence_phase then
    raise exception 'EVIDENCE_INTENT_SCOPE_MISMATCH';
  end if;
  if v_intent.reading_value <> p_reading_value
    or v_intent.detected_serial_number is distinct from nullif(trim(coalesce(p_detected_serial_number,'')),'')
    or v_intent.ai_confidence is distinct from p_ai_confidence
    or v_intent.ai_model is distinct from nullif(trim(coalesce(p_ai_model,'')),'')
    or v_intent.gps_lat is distinct from p_gps_lat
    or v_intent.gps_lng is distinct from p_gps_lng
    or v_intent.gps_accuracy is distinct from p_gps_accuracy then
    raise exception 'EVIDENCE_INTENT_PAYLOAD_MISMATCH';
  end if;

  select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(p_image_url) o;
  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from auth.uid()::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  perform set_config('mizan.interruption_evidence_intent_id',v_intent.id::text,true);

  if p_evidence_phase = 'stop' and v_i.stop_reading_id is not null then raise exception 'STOP_EVIDENCE_ALREADY_EXISTS'; end if;
  if p_evidence_phase = 'restart' and v_i.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
  if p_evidence_phase = 'restart' and v_i.restart_reading_id is not null then raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS'; end if;
  if v_i.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  v_reading_id := public.mizan_capture_water_production_reading(
    v_meter,p_reading_value,p_captured_at,'check',p_image_url,p_gps_lat,p_gps_lng,p_gps_accuracy,
    p_notes,p_detected_serial_number,p_ai_confidence,p_ai_model
  );
  select * into strict v_r from public.water_production_readings where id = v_reading_id;

  if p_evidence_phase = 'stop' then
    update public.service_interruptions
    set production_meter_id = v_meter,stop_reading_id = v_r.id
    where id = v_i.id;
  else
    update public.service_interruptions
    set production_meter_id = v_meter,restart_reading_id = v_r.id
    where id = v_i.id;
  end if;

  update public.interruption_evidence_upload_intents
  set status = 'committed',reading_id = v_r.id,committed_at = now(),updated_at = now()
  where id = v_intent.id and status = 'uploading';
  if not found then raise exception 'EVIDENCE_INTENT_FINALIZATION_NOT_COMMITTED'; end if;

  return jsonb_build_object(
    'interruption_id',v_i.id,
    'reading_id',v_r.id,
    'evidence_phase',p_evidence_phase,
    'captured_at',v_r.captured_at,
    'reading',to_jsonb(v_r)
  );
end;
$function$;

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
 return v_result;
end;$function$;

commit;

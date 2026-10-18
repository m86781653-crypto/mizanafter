-- Keep retries idempotent when a meter becomes inactive after the server
-- committed a capture but before the client durably recorded its acknowledgement.
-- Authorization remains mandatory before returning an existing capture.
create or replace function public.mrx_capture_meter_reading(
  p_meter_id uuid,
  p_reading_value numeric,
  p_reading_date timestamptz default null,
  p_reading_method text default 'photo',
  p_image_url text default null,
  p_gps_lat numeric default null,
  p_gps_lng numeric default null,
  p_gps_accuracy numeric default null,
  p_ai_extracted_value numeric default null,
  p_ai_confidence numeric default null,
  p_ai_model text default null,
  p_notes text default null,
  p_client_capture_id uuid default null,
  p_detected_meter_number text default null
) returns public.meter_readings
language plpgsql security definer set search_path to ''
as $function$
declare
  v_meter public.meters%rowtype;
  v_previous numeric;
  v_reading_date timestamptz;
  v_project_id uuid;
  v_customer_id uuid;
  v_reading public.meter_readings%rowtype;
  v_expected_meter text;
  v_detected_meter text;
begin
  if (select auth.uid()) is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_reading_value is null or p_reading_value < 0 then raise exception 'INVALID_READING_VALUE'; end if;

  select * into v_meter from public.meters where id = p_meter_id for update;
  if not found then raise exception 'METER_NOT_FOUND'; end if;
  v_project_id := v_meter.project_id;
  v_customer_id := v_meter.customer_id;
  v_expected_meter := lower(regexp_replace(coalesce(v_meter.meter_number, ''), '[^a-zA-Z0-9]+', '', 'g'));
  v_detected_meter := lower(regexp_replace(coalesce(p_detected_meter_number, ''), '[^a-zA-Z0-9]+', '', 'g'));

  -- Never reveal an existing capture until the caller's current project write
  -- authorization has been checked.
  if not private.mizan_has_permission('meter.capture')
     or not private.mizan_can_write_project(v_project_id, 'meter_readings', 'insert')
  then raise exception 'METER_CAPTURE_FORBIDDEN'; end if;

  -- Resolve a previously committed capture before mutable meter-state checks.
  -- This lets an authorized retry recover after the meter was deactivated while
  -- the client was offline or had lost the original RPC acknowledgement.
  if p_client_capture_id is not null then
    select * into v_reading
    from public.meter_readings
    where client_capture_id = p_client_capture_id and meter_id = p_meter_id
    limit 1;
    if found then return v_reading; end if;
  end if;

  if v_meter.status <> 'active' then raise exception 'METER_NOT_ACTIVE'; end if;

  v_reading_date := coalesce(p_reading_date, now());
  select mr.reading_value into v_previous
  from public.meter_readings mr
  where mr.meter_id = p_meter_id and mr.status not in ('void', 'exception')
  order by mr.reading_date desc, mr.created_at desc
  limit 1;
  v_previous := coalesce(v_previous, v_meter.last_reading, 0);

  if p_reading_value < v_previous then raise exception 'READING_DECREASE_REQUIRES_EXCEPTION'; end if;
  if p_ai_confidence is not null and (p_ai_confidence < 0 or p_ai_confidence > 100) then
    raise exception 'INVALID_AI_CONFIDENCE';
  end if;

  if lower(coalesce(p_reading_method, '')) = 'photo' then
    if p_image_url is null or p_ai_extracted_value is null or p_ai_confidence is null or p_ai_model is null then
      raise exception 'PHOTO_OCR_REQUIRED';
    end if;
    if p_ai_confidence < 70 then raise exception 'OCR_CONFIDENCE_TOO_LOW'; end if;
    if abs(p_reading_value - p_ai_extracted_value) > 0.01 then raise exception 'READING_MUST_MATCH_OCR'; end if;
    if v_expected_meter = '' or v_detected_meter = '' or v_expected_meter <> v_detected_meter then
      raise exception 'METER_IDENTITY_MISMATCH';
    end if;
  elsif lower(coalesce(p_reading_method, '')) = 'manual_exception' then
    if not private.mizan_has_permission('meter.exception') then raise exception 'METER_EXCEPTION_FORBIDDEN'; end if;
    if nullif(trim(coalesce(p_notes, '')), '') is null then raise exception 'EXCEPTION_REASON_REQUIRED'; end if;
  else
    raise exception 'INVALID_READING_METHOD';
  end if;

  insert into public.meter_readings(
    meter_id, project_id, customer_id, reading_value, previous_reading, consumption, reading_date,
    reading_method, image_url, ai_extracted_value, ai_confidence, ai_model, ai_detected_meter_number,
    status, anomaly_flag, anomaly_reason, gps_lat, gps_lng, gps_accuracy, sync_status, reader_name, notes, client_capture_id
  ) values (
    p_meter_id, v_project_id, v_customer_id, p_reading_value, v_previous, p_reading_value - v_previous,
    v_reading_date, coalesce(nullif(p_reading_method, ''), 'photo'), p_image_url, p_ai_extracted_value,
    p_ai_confidence, p_ai_model, p_detected_meter_number, 'approved', false, null, p_gps_lat, p_gps_lng,
    p_gps_accuracy, 'synced', null, p_notes, p_client_capture_id
  ) returning * into v_reading;

  update public.meters set last_reading = p_reading_value, last_reading_date = v_reading_date, updated_at = now()
  where id = p_meter_id;

  insert into public.audit_logs(
    table_name, record_id, action, user_id, actor_user_id, project_id, entity_type, entity_id,
    reason, result, before_data, after_data
  ) values (
    'meter_readings', v_reading.id, 'MRX_CAPTURE', (select auth.uid()), (select auth.uid()), v_project_id,
    'meter_reading', v_reading.id,
    case when lower(coalesce(p_reading_method, '')) = 'manual_exception' then p_notes else null end,
    'accepted',
    jsonb_build_object('previous_reading', v_previous, 'client_capture_id', p_client_capture_id),
    jsonb_build_object(
      'reading_value', p_reading_value, 'reading_method', p_reading_method, 'reading_date', v_reading_date,
      'ai_confidence', p_ai_confidence, 'ai_model', p_ai_model, 'detected_meter_number', p_detected_meter_number,
      'gps_lat', p_gps_lat, 'gps_lng', p_gps_lng, 'gps_accuracy', p_gps_accuracy,
      'client_capture_id', p_client_capture_id
    )
  );
  return v_reading;
end;
$function$;

begin;

create table private.production_capture_idempotency (
  owner_user_id uuid not null,
  client_capture_id uuid not null,
  project_id uuid not null,
  production_meter_id uuid not null,
  request_hash bytea not null,
  evidence_sha256 text not null,
  reading_id uuid,
  cycle_id uuid,
  production_m3 numeric,
  primary key (owner_user_id, client_capture_id)
);

alter table private.production_capture_idempotency enable row level security;
revoke all on private.production_capture_idempotency from public, anon, authenticated, service_role;

create function public.mizan_submit_production_capture_v2(
  p_client_capture_id uuid,
  p_project_id uuid,
  p_production_meter_id uuid,
  p_pump_id uuid,
  p_cycle_id uuid,
  p_capture_phase text,
  p_reading_value numeric,
  p_captured_at timestamptz,
  p_image_url text,
  p_evidence_sha256 text,
  p_detected_serial_number text,
  p_ai_confidence numeric,
  p_ai_model text,
  p_gps_lat numeric default null,
  p_gps_lng numeric default null,
  p_gps_accuracy numeric default null
) returns jsonb
language plpgsql security definer set search_path to ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_meter public.water_production_meters%rowtype;
  v_entry private.production_capture_idempotency%rowtype;
  v_hash bytea;
  v_prefix text;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if private.mizan_has_permission('water.production.capture') is not true then
    raise exception 'PRODUCTION_CAPTURE_FORBIDDEN' using errcode = '42501';
  end if;
  if p_project_id is null or private.mizan_can_access_project(p_project_id) is not true then
    raise exception 'PROJECT_ACCESS_DENIED' using errcode = '42501';
  end if;
  if p_client_capture_id is null or p_production_meter_id is null or p_pump_id is null
    or p_captured_at is null or not isfinite(p_captured_at) or p_capture_phase is null
    or not ((p_capture_phase = 'start' and p_cycle_id is null)
         or (p_capture_phase = 'stop' and p_cycle_id is not null)) then
    raise exception 'PRODUCTION_CAPTURE_SCOPE_INVALID' using errcode = '22023';
  end if;
  if p_reading_value is null or p_reading_value < 0 or p_reading_value >= 'Infinity'::numeric then
    raise exception 'READING_VALUE_INVALID' using errcode = '22023';
  end if;
  if p_ai_confidence is null or not (p_ai_confidence between 70 and 100) then
    raise exception 'PRODUCTION_OCR_CONFIDENCE_INVALID' using errcode = '22023';
  end if;
  if (p_gps_lat is not null and not (p_gps_lat between -90 and 90))
     or (p_gps_lng is not null and not (p_gps_lng between -180 and 180))
     or (p_gps_accuracy is not null and not (p_gps_accuracy >= 0 and p_gps_accuracy < 'Infinity'::numeric)) then
    raise exception 'PRODUCTION_GPS_INVALID' using errcode = '22023';
  end if;
  if p_evidence_sha256 is null or p_evidence_sha256 !~ '^[0-9a-f]{64}$' then
    raise exception 'PRODUCTION_EVIDENCE_HASH_INVALID' using errcode = '22023';
  end if;
  v_prefix := p_project_id::text || '/production/' || p_production_meter_id::text || '/' || p_client_capture_id::text;
  if p_image_url is null or p_image_url not in (v_prefix || '.png', v_prefix || '.jpg', v_prefix || '.webp') then
    raise exception 'PRODUCTION_EVIDENCE_PATH_INVALID' using errcode = '22023';
  end if;

  -- Hash the typed request on the server. The evidence hash is the client's byte
  -- attestation and is included in the replay comparison.
  v_hash := extensions.digest(jsonb_build_array(
    p_project_id, p_production_meter_id, p_pump_id, p_cycle_id, p_capture_phase,
    trim_scale(p_reading_value), extract(epoch from p_captured_at), p_image_url, p_evidence_sha256,
    p_detected_serial_number, trim_scale(p_ai_confidence), p_ai_model,
    trim_scale(p_gps_lat), trim_scale(p_gps_lng), trim_scale(p_gps_accuracy)
  )::text, 'sha256');

  -- A competing insert waits for the transaction owning this key. A failed
  -- capture/transition rolls back the reservation along with any reading.
  insert into private.production_capture_idempotency (
    owner_user_id, client_capture_id, project_id, production_meter_id, request_hash, evidence_sha256
  ) values (v_uid, p_client_capture_id, p_project_id, p_production_meter_id, v_hash, p_evidence_sha256)
  on conflict (owner_user_id, client_capture_id) do nothing
  returning * into v_entry;

  if not found then
    select * into strict v_entry from private.production_capture_idempotency
    where owner_user_id = v_uid and client_capture_id = p_client_capture_id;
    if v_entry.request_hash is distinct from v_hash then
      raise exception 'PRODUCTION_CAPTURE_IDEMPOTENCY_MISMATCH' using errcode = '22023';
    end if;
  else
    select m.* into v_meter
    from public.water_production_meters m
    join public.pumps p on p.id = m.pump_id and p.project_id = m.project_id and p.well_id = m.well_id
    where m.id = p_production_meter_id and m.project_id = p_project_id
      and m.pump_id = p_pump_id and m.status = 'active'
    for share of m, p;
    if not found then
      raise exception 'PRODUCTION_CAPTURE_METER_SCOPE_INVALID' using errcode = '22023';
    end if;
    if p_capture_phase = 'stop' then
      perform 1 from public.pump_operation_cycles c
      where c.id = p_cycle_id and c.status = 'running' and c.project_id = p_project_id
        and c.production_meter_id = v_meter.id and c.pump_id = v_meter.pump_id and c.well_id = v_meter.well_id
      for update;
      if not found then
        raise exception 'RUNNING_CYCLE_NOT_FOUND' using errcode = '22023';
      end if;
    end if;
    perform 1 from private.mizan_interruption_evidence_object_metadata(p_image_url) o
    where o.owner_id = v_uid::text;
    if not found then
      raise exception 'PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND' using errcode = '22023';
    end if;

    -- The legacy RPC writes server now() and records p_captured_at as device evidence.
    v_entry.reading_id := public.mizan_capture_water_production_reading(
      p_production_meter_id, p_reading_value, p_captured_at, p_capture_phase, p_image_url,
      p_gps_lat, p_gps_lng, p_gps_accuracy, null, p_detected_serial_number, p_ai_confidence, p_ai_model
    );
    if p_capture_phase = 'start' then
      v_entry.cycle_id := public.mizan_start_pump_operation_cycle(p_production_meter_id, v_entry.reading_id);
    else
      v_entry.cycle_id := p_cycle_id;
      v_entry.production_m3 := public.mizan_stop_pump_operation_cycle(p_cycle_id, v_entry.reading_id);
    end if;
    update private.production_capture_idempotency
    set reading_id = v_entry.reading_id, cycle_id = v_entry.cycle_id, production_m3 = v_entry.production_m3
    where owner_user_id = v_uid and client_capture_id = p_client_capture_id;
  end if;

  return jsonb_build_object(
    'reading_id', v_entry.reading_id, 'cycle_id', v_entry.cycle_id, 'production_m3', v_entry.production_m3
  );
end;
$function$;

revoke all on function public.mizan_submit_production_capture_v2(
  uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric
) from public, anon, authenticated, service_role;
grant execute on function public.mizan_submit_production_capture_v2(
  uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric
) to authenticated;

commit;

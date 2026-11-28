-- Resolve only the current Storage object version when versioning is enabled.
-- Storage metadata is queried read-only; object mutations remain exclusively through the Storage API.

create or replace function private.mizan_interruption_evidence_object_metadata(p_object_name text)
returns table(owner_id text,object_size bigint)
language plpgsql
stable
security definer
set search_path=''
as $function$
begin
  if exists (
    select 1 from pg_attribute
    where attrelid = 'storage.objects'::regclass
      and attname = 'archived_at'
      and not attisdropped
  ) then
    return query execute
      'select o.owner_id,
              case when coalesce(o.metadata->>''size'','''') ~ ''^[0-9]+$''
                then (o.metadata->>''size'')::bigint else null end
       from storage.objects o
       where o.bucket_id = $1 and o.name = $2 and o.archived_at is null
       order by o.created_at desc,o.id desc
       limit 1'
      using 'meter-readings',p_object_name;
  else
    return query execute
      'select o.owner_id,
              case when coalesce(o.metadata->>''size'','''') ~ ''^[0-9]+$''
                then (o.metadata->>''size'')::bigint else null end
       from storage.objects o
       where o.bucket_id = $1 and o.name = $2
       order by o.created_at desc,o.id desc
       limit 1'
      using 'meter-readings',p_object_name;
  end if;
end;
$function$;

revoke all on function private.mizan_interruption_evidence_object_metadata(text) from public,anon,authenticated,service_role;


create or replace function public.mizan_get_pending_interruption_evidence_upload(
  p_interruption_id uuid,
  p_evidence_phase text
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
  v_exists boolean := false;
  v_valid boolean := false;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_evidence_phase is null or p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where interruption_id = p_interruption_id
    and evidence_phase = p_evidence_phase
    and actor_user_id = auth.uid()
    and status in ('prepared','uploading')
    and (expires_at is null or expires_at > now())
  order by created_at desc
  limit 1;

  if v_intent.id is null then return null; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;

    select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;

  v_exists := found;
  v_valid := v_exists and v_owner_id = auth.uid()::text and v_size = v_intent.expected_size;

  return jsonb_build_object(
    'intent',to_jsonb(v_intent),
    'object_exists',v_exists,
    'object_valid',v_valid
  );
end;
$function$;

create or replace function public.mizan_finalize_interruption_evidence_upload_intent(p_intent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
  v_interruption public.service_interruptions;
  v_owner_id text;
  v_size bigint;
  v_result jsonb;
  v_existing_reading_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  -- Lock order is interruption first, then intent. The trigger uses the same order.
  select * into v_interruption
  from public.service_interruptions
  where id = v_interruption_id
  for update;
  if v_interruption.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;

  if v_intent.status = 'committed' then
    return jsonb_build_object('status','committed','reading_id',v_intent.reading_id,'intent_id',v_intent.id);
  end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_FINALIZABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;

  if v_interruption.project_id <> v_intent.project_id
    or v_interruption.production_meter_id is not null and v_interruption.production_meter_id <> v_intent.production_meter_id then
    raise exception 'EVIDENCE_INTENT_SCOPE_MISMATCH';
  end if;
  if v_interruption.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  if v_intent.evidence_phase = 'stop' then
    v_existing_reading_id := v_interruption.stop_reading_id;
  else
    if v_interruption.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
    v_existing_reading_id := v_interruption.restart_reading_id;
  end if;

  if v_existing_reading_id is not null then
    update public.interruption_evidence_upload_intents
    set status = 'superseded',updated_at = now()
    where id = v_intent.id;
    return jsonb_build_object('status','superseded','reading_id',v_existing_reading_id,'intent_id',v_intent.id);
  end if;

    select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;

  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from auth.uid()::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  select public.mizan_capture_interruption_meter_reading(
    v_intent.interruption_id,
    v_intent.reading_value,
    now(),
    v_intent.object_path,
    v_intent.gps_lat,
    v_intent.gps_lng,
    v_intent.gps_accuracy,
    null,
    v_intent.evidence_phase,
    v_intent.detected_serial_number,
    v_intent.ai_confidence,
    v_intent.ai_model
  ) into v_result;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id;

  if v_intent.status <> 'committed' or v_intent.reading_id is null then
    raise exception 'EVIDENCE_INTENT_FINALIZATION_NOT_COMMITTED';
  end if;

  return jsonb_build_object(
    'status','committed',
    'intent_id',v_intent.id,
    'reading_id',v_intent.reading_id,
    'capture',v_result
  );
end;
$function$;

create or replace function public.mizan_capture_interruption_meter_reading(
 p_interruption_id uuid,p_reading_value numeric,p_captured_at timestamptz,p_image_url text,p_gps_lat numeric default null,
 p_gps_lng numeric default null,p_gps_accuracy numeric default null,p_notes text default null,p_evidence_phase text default 'stop',
 p_detected_serial_number text default null,p_ai_confidence numeric default null,p_ai_model text default null)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
  v_i public.service_interruptions;
  v_r public.water_production_readings;
  v_meter uuid;
  v_expected_path text;
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
  v_staged boolean := false;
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

  v_staged := split_part(p_image_url,'/',6) = '_staged';
  if v_staged then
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
  end if;

  if p_evidence_phase = 'stop' and v_i.stop_reading_id is not null then raise exception 'STOP_EVIDENCE_ALREADY_EXISTS'; end if;
  if p_evidence_phase = 'restart' and v_i.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
  if p_evidence_phase = 'restart' and v_i.restart_reading_id is not null then raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS'; end if;
  if v_i.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  select * into v_r
  from public.mizan_capture_water_production_reading(
    v_meter,p_reading_value,now(),'check',p_image_url,p_gps_lat,p_gps_lng,p_gps_accuracy,
    p_notes,p_detected_serial_number,p_ai_confidence,p_ai_model
  );

  if p_evidence_phase = 'stop' then
    update public.service_interruptions
    set production_meter_id = v_meter,stop_reading_id = v_r.id
    where id = v_i.id;
  else
    update public.service_interruptions
    set production_meter_id = v_meter,restart_reading_id = v_r.id
    where id = v_i.id;
  end if;

  if v_staged then
    update public.interruption_evidence_upload_intents
    set status = 'committed',reading_id = v_r.id,committed_at = now(),updated_at = now()
    where id = v_intent.id and status = 'uploading';
    if not found then raise exception 'EVIDENCE_INTENT_FINALIZATION_NOT_COMMITTED'; end if;
  end if;

  return jsonb_build_object(
    'interruption_id',v_i.id,
    'reading_id',v_r.id,
    'evidence_phase',p_evidence_phase,
    'captured_at',v_r.captured_at,
    'reading',to_jsonb(v_r)
  );
end;
$function$;

create or replace function private.mizan_commit_interruption_evidence_intent()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_marker text;
  v_owner_id text;
  v_size bigint;
begin
  if new.image_url is null or split_part(new.image_url,'/',6) <> '_staged' then
    return new;
  end if;

  v_marker := current_setting('mizan.interruption_evidence_intent_id',true);
  if v_marker is null or v_marker = '' then raise exception 'EVIDENCE_FINALIZATION_RPC_REQUIRED'; end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where object_path = new.image_url
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_marker <> v_intent.id::text then raise exception 'EVIDENCE_INTENT_MARKER_MISMATCH'; end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if v_intent.actor_user_id <> auth.uid() or new.captured_by <> v_intent.actor_user_id then
    raise exception 'EVIDENCE_INTENT_FORBIDDEN';
  end if;
  if new.project_id <> v_intent.project_id
    or new.production_meter_id <> v_intent.production_meter_id
    or new.capture_phase <> 'check'
    or new.reading_value <> v_intent.reading_value
    or new.ai_detected_serial_number is distinct from v_intent.detected_serial_number
    or new.ai_confidence is distinct from v_intent.ai_confidence
    or new.ai_model is distinct from v_intent.ai_model
    or new.gps_lat is distinct from v_intent.gps_lat
    or new.gps_lng is distinct from v_intent.gps_lng
    or new.gps_accuracy is distinct from v_intent.gps_accuracy then
    raise exception 'EVIDENCE_INTENT_PAYLOAD_MISMATCH';
  end if;

    select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(new.image_url) o;
  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from v_intent.actor_user_id::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  return new;
end;
$function$;

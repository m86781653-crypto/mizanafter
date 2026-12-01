-- Durable upload intents and atomic finalization for maintenance interruption evidence.
-- This migration is additive. It does not change existing legacy upload paths or activate cleanup.
-- expires_at intentionally remains NULL until the owner approves an operational retention policy.

create table public.interruption_evidence_upload_intents (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete restrict,
  interruption_id uuid not null references public.service_interruptions(id) on delete restrict,
  production_meter_id uuid not null references public.water_production_meters(id) on delete restrict,
  evidence_phase text not null check (evidence_phase in ('stop','restart')),
  actor_user_id uuid not null references public.profiles(id) on delete restrict,
  idempotency_key uuid not null,
  object_path text not null unique,
  expected_size bigint not null check (expected_size > 0),
  expected_content_type text not null check (expected_content_type like 'image/%'),
  reading_value numeric not null check (reading_value >= 0),
  detected_serial_number text not null check (length(trim(detected_serial_number)) > 0),
  ai_confidence numeric not null check (ai_confidence between 70 and 100),
  ai_model text not null check (length(trim(ai_model)) > 0),
  gps_lat numeric,
  gps_lng numeric,
  gps_accuracy numeric,
  status text not null default 'prepared'
    check (status in ('prepared','uploading','committed','cancelled','superseded','expired','reference_conflict','cleanup_claimed','cleanup_failed','deleted')),
  reading_id uuid references public.water_production_readings(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  upload_started_at timestamptz,
  committed_at timestamptz,
  cancelled_at timestamptz,
  expires_at timestamptz,
  cleanup_claimed_at timestamptz,
  cleanup_claimed_by uuid references public.profiles(id) on delete restrict,
  cleanup_claim_token uuid,
  cleanup_lease_expires_at timestamptz,
  cleanup_attempts integer not null default 0 check (cleanup_attempts >= 0),
  cleaned_at timestamptz,
  last_cleanup_error text,
  constraint interruption_evidence_upload_intents_actor_key_uq unique (actor_user_id,idempotency_key),
  constraint interruption_evidence_upload_intents_gps_ck check (
    (gps_lat is null or gps_lat between -90 and 90)
    and (gps_lng is null or gps_lng between -180 and 180)
    and (gps_accuracy is null or gps_accuracy >= 0)
  ),
  constraint interruption_evidence_upload_intents_cleanup_state_ck check (
    (status <> 'cleanup_claimed')
    or (cleanup_claimed_by is not null and cleanup_claim_token is not null and cleanup_lease_expires_at is not null)
  ),
  constraint interruption_evidence_upload_intents_committed_state_ck check (
    (status <> 'committed') or (reading_id is not null and committed_at is not null)
  )
);

create index interruption_evidence_upload_intents_lookup_idx
  on public.interruption_evidence_upload_intents(interruption_id,evidence_phase,actor_user_id,created_at desc);
create index interruption_evidence_upload_intents_cleanup_idx
  on public.interruption_evidence_upload_intents(status,expires_at)
  where status in ('prepared','uploading','cancelled','superseded','expired','cleanup_failed','cleanup_claimed');

alter table public.interruption_evidence_upload_intents enable row level security;
revoke all on public.interruption_evidence_upload_intents from public,anon,authenticated,service_role;

comment on table public.interruption_evidence_upload_intents is
  'Durable lifecycle record for staged maintenance interruption evidence. No expiry is assigned until the owner approves retention policy.';
comment on column public.interruption_evidence_upload_intents.expires_at is
  'NULL until an owner-approved operational retention policy is established; NULL intents are never eligible for cleanup.';

create or replace function private.mizan_interruption_evidence_upload_allowed(p_object_name text)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    where i.object_path = p_object_name
      and i.actor_user_id = auth.uid()
      and i.status in ('prepared','uploading')
      and (i.expires_at is null or i.expires_at > now())
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_has_permission('water.production.capture')
  );
$function$;

create or replace function private.mizan_interruption_evidence_cleanup_allowed(p_object_name text)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    where i.object_path = p_object_name
      and i.status = 'cleanup_claimed'
      and i.cleanup_claimed_by = auth.uid()
      and i.cleanup_lease_expires_at > now()
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
  );
$function$;

revoke all on function private.mizan_interruption_evidence_upload_allowed(text) from public,anon;
grant execute on function private.mizan_interruption_evidence_upload_allowed(text) to authenticated;
revoke all on function private.mizan_interruption_evidence_cleanup_allowed(text) from public,anon;
grant execute on function private.mizan_interruption_evidence_cleanup_allowed(text) to authenticated;

-- Restrictive policies narrow only the new _staged interruption namespace.
-- Existing MRX offline-sync and ordinary water-production paths remain governed by their existing policies.
drop policy if exists mizan_interruption_evidence_staged_insert_guard on storage.objects;
create policy mizan_interruption_evidence_staged_insert_guard
on storage.objects as restrictive
for insert to authenticated
with check (
  bucket_id <> 'meter-readings'
  or split_part(name,'/',6) <> '_staged'
  or private.mizan_interruption_evidence_upload_allowed(name)
);

drop policy if exists mizan_interruption_evidence_staged_update_guard on storage.objects;
create policy mizan_interruption_evidence_staged_update_guard
on storage.objects as restrictive
for update to authenticated
using (
  bucket_id <> 'meter-readings'
  or split_part(name,'/',6) <> '_staged'
)
with check (
  bucket_id <> 'meter-readings'
  or split_part(name,'/',6) <> '_staged'
);

drop policy if exists mizan_interruption_evidence_staged_delete on storage.objects;
create policy mizan_interruption_evidence_staged_delete
on storage.objects
for delete to authenticated
using (
  bucket_id = 'meter-readings'
  and split_part(name,'/',6) = '_staged'
  and private.mizan_interruption_evidence_cleanup_allowed(name)
);

drop policy if exists mizan_interruption_evidence_staged_delete_guard on storage.objects;
create policy mizan_interruption_evidence_staged_delete_guard
on storage.objects as restrictive
for delete to authenticated
using (
  bucket_id <> 'meter-readings'
  or split_part(name,'/',6) <> '_staged'
  or private.mizan_interruption_evidence_cleanup_allowed(name)
);

create or replace function public.mizan_create_interruption_evidence_upload_intent(
  p_interruption_id uuid,
  p_evidence_phase text,
  p_idempotency_key uuid,
  p_expected_size bigint,
  p_expected_content_type text,
  p_reading_value numeric,
  p_detected_serial_number text,
  p_ai_confidence numeric,
  p_ai_model text,
  p_gps_lat numeric default null,
  p_gps_lng numeric default null,
  p_gps_accuracy numeric default null
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_actor uuid := auth.uid();
  v_interruption public.service_interruptions;
  v_meter public.water_production_meters;
  v_intent public.interruption_evidence_upload_intents;
  v_extension text;
  v_path text;
begin
  if v_actor is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;
  if p_idempotency_key is null then raise exception 'EVIDENCE_IDEMPOTENCY_KEY_REQUIRED'; end if;
  if p_expected_size is null or p_expected_size <= 0 then raise exception 'EVIDENCE_FILE_SIZE_INVALID'; end if;
  if p_expected_content_type is null or p_expected_content_type not like 'image/%' then raise exception 'EVIDENCE_CONTENT_TYPE_INVALID'; end if;
  if p_reading_value is null or p_reading_value < 0 then raise exception 'INVALID_READING_VALUE'; end if;
  if nullif(trim(coalesce(p_detected_serial_number,'')),'') is null then raise exception 'PRODUCTION_METER_SERIAL_REQUIRED'; end if;
  if p_ai_confidence is null or p_ai_confidence < 70 or p_ai_confidence > 100 then raise exception 'PRODUCTION_OCR_CONFIDENCE_INVALID'; end if;
  if nullif(trim(coalesce(p_ai_model,'')),'') is null then raise exception 'PRODUCTION_OCR_MODEL_REQUIRED'; end if;
  if p_gps_lat is not null and p_gps_lat not between -90 and 90 then raise exception 'GPS_LATITUDE_INVALID'; end if;
  if p_gps_lng is not null and p_gps_lng not between -180 and 180 then raise exception 'GPS_LONGITUDE_INVALID'; end if;
  if p_gps_accuracy is not null and p_gps_accuracy < 0 then raise exception 'GPS_ACCURACY_INVALID'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN'; end if;
  if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN'; end if;

  select * into v_interruption
  from public.service_interruptions
  where id = p_interruption_id
  for update;

  if v_interruption.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_interruption.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_interruption.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  v_meter := null;
  if v_interruption.production_meter_id is not null then
    select * into v_meter
    from public.water_production_meters
    where id = v_interruption.production_meter_id
      and project_id = v_interruption.project_id
      and status = 'active';
  elsif v_interruption.pump_id is not null then
    select * into v_meter
    from public.water_production_meters
    where project_id = v_interruption.project_id
      and pump_id = v_interruption.pump_id
      and status = 'active'
    order by created_at desc
    limit 1;
  end if;
  if v_meter.id is null then raise exception 'PRODUCTION_METER_REQUIRED'; end if;

  if p_evidence_phase = 'stop' and v_interruption.stop_reading_id is not null then
    raise exception 'STOP_EVIDENCE_ALREADY_EXISTS';
  end if;
  if p_evidence_phase = 'restart' and v_interruption.stop_reading_id is null then
    raise exception 'STOP_EVIDENCE_REQUIRED_FIRST';
  end if;
  if p_evidence_phase = 'restart' and v_interruption.restart_reading_id is not null then
    raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where actor_user_id = v_actor
    and idempotency_key = p_idempotency_key;

  if v_intent.id is not null then
    if v_intent.interruption_id is distinct from p_interruption_id
      or v_intent.evidence_phase is distinct from p_evidence_phase
      or v_intent.expected_size is distinct from p_expected_size
      or v_intent.expected_content_type is distinct from p_expected_content_type
      or v_intent.reading_value is distinct from p_reading_value
      or v_intent.detected_serial_number is distinct from p_detected_serial_number
      or v_intent.ai_confidence is distinct from p_ai_confidence
      or v_intent.ai_model is distinct from p_ai_model
      or v_intent.gps_lat is distinct from p_gps_lat
      or v_intent.gps_lng is distinct from p_gps_lng
      or v_intent.gps_accuracy is distinct from p_gps_accuracy then
      raise exception 'EVIDENCE_IDEMPOTENCY_KEY_REUSED';
    end if;
    return to_jsonb(v_intent);
  end if;

  if p_expected_content_type = 'image/png' then
    v_extension := 'png';
  elsif p_expected_content_type = 'image/webp' then
    v_extension := 'webp';
  else
    v_extension := 'jpg';
  end if;

  v_path := v_interruption.project_id::text || '/production/' || v_meter.id::text
    || '/interruption/' || v_interruption.id::text || '/_staged/'
    || gen_random_uuid()::text || '/evidence.' || v_extension;

  insert into public.interruption_evidence_upload_intents (
    project_id,interruption_id,production_meter_id,evidence_phase,actor_user_id,
    idempotency_key,object_path,expected_size,expected_content_type,reading_value,
    detected_serial_number,ai_confidence,ai_model,gps_lat,gps_lng,gps_accuracy
  )
  values (
    v_interruption.project_id,v_interruption.id,v_meter.id,p_evidence_phase,v_actor,
    p_idempotency_key,v_path,p_expected_size,p_expected_content_type,p_reading_value,
    trim(p_detected_serial_number),p_ai_confidence,trim(p_ai_model),p_gps_lat,p_gps_lng,p_gps_accuracy
  )
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
$function$;

create or replace function public.mizan_mark_interruption_evidence_upload_started(p_intent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;
  if v_intent.status = 'uploading' then return to_jsonb(v_intent); end if;
  if v_intent.status <> 'prepared' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;

  update public.interruption_evidence_upload_intents
  set status = 'uploading', upload_started_at = coalesce(upload_started_at,now()), updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
$function$;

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
  if p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where interruption_id = p_interruption_id
    and evidence_phase = p_evidence_phase
    and actor_user_id = auth.uid()
    and status in ('prepared','uploading')
  order by created_at desc
  limit 1;

  if v_intent.id is null then return null; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;

  select o.owner_id,
         case when coalesce(o.metadata->>'size','') ~ '^[0-9]+$'
           then (o.metadata->>'size')::bigint else null end
  into v_owner_id,v_size
  from storage.objects o
  where o.bucket_id = 'meter-readings'
    and o.name = v_intent.object_path;

  v_exists := found;
  v_valid := v_exists and v_owner_id = auth.uid()::text and v_size = v_intent.expected_size;

  return jsonb_build_object(
    'intent',to_jsonb(v_intent),
    'object_exists',v_exists,
    'object_valid',v_valid
  );
end;
$function$;

create or replace function public.mizan_cancel_interruption_evidence_upload_intent(p_intent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_intent.status in ('committed','deleted','cleanup_claimed') then raise exception 'EVIDENCE_INTENT_NOT_CANCELLABLE'; end if;
  if v_intent.status not in ('prepared','uploading') then return to_jsonb(v_intent); end if;

  update public.interruption_evidence_upload_intents
  set status = 'cancelled',cancelled_at = now(),updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return to_jsonb(v_intent);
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

  select o.owner_id,
         case when coalesce(o.metadata->>'size','') ~ '^[0-9]+$'
           then (o.metadata->>'size')::bigint else null end
  into v_owner_id,v_size
  from storage.objects o
  where o.bucket_id = 'meter-readings'
    and o.name = v_intent.object_path;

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

create or replace function private.mizan_commit_interruption_evidence_intent()
returns trigger
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_interruption_id uuid;
  v_interruption public.service_interruptions;
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
begin
  if new.image_url is null or split_part(new.image_url,'/',6) <> '_staged' then
    return new;
  end if;

  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where object_path = new.image_url;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  select * into v_interruption
  from public.service_interruptions
  where id = v_interruption_id
  for update;
  if v_interruption.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where object_path = new.image_url
  for update;

  if auth.uid() is null or v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;
  if new.project_id <> v_intent.project_id
    or new.production_meter_id <> v_intent.production_meter_id
    or new.captured_by <> v_intent.actor_user_id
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
  if v_interruption.project_id <> v_intent.project_id then raise exception 'EVIDENCE_INTENT_PROJECT_MISMATCH'; end if;
  if v_interruption.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  select o.owner_id,
         case when coalesce(o.metadata->>'size','') ~ '^[0-9]+$'
           then (o.metadata->>'size')::bigint else null end
  into v_owner_id,v_size
  from storage.objects o
  where o.bucket_id = 'meter-readings'
    and o.name = new.image_url;
  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from v_intent.actor_user_id::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  if v_intent.evidence_phase = 'stop' then
    if v_interruption.stop_reading_id is not null then raise exception 'STOP_EVIDENCE_ALREADY_EXISTS'; end if;
    update public.service_interruptions
    set production_meter_id = v_intent.production_meter_id,
        stop_reading_id = new.id
    where id = v_interruption.id;
  else
    if v_interruption.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
    if v_interruption.restart_reading_id is not null then raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS'; end if;
    update public.service_interruptions
    set production_meter_id = v_intent.production_meter_id,
        restart_reading_id = new.id
    where id = v_interruption.id;
  end if;

  update public.interruption_evidence_upload_intents
  set status = 'committed',
      reading_id = new.id,
      committed_at = now(),
      updated_at = now()
  where id = v_intent.id;

  return new;
end;
$function$;

drop trigger if exists trg_mizan_commit_interruption_evidence_intent on public.water_production_readings;
create trigger trg_mizan_commit_interruption_evidence_intent
after insert on public.water_production_readings
for each row
when (new.image_url is not null and split_part(new.image_url,'/',6) = '_staged')
execute function private.mizan_commit_interruption_evidence_intent();

revoke all on function private.mizan_commit_interruption_evidence_intent() from public,anon,authenticated,service_role;
revoke all on function public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric) from public,anon;
grant execute on function public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric) to authenticated;
revoke all on function public.mizan_mark_interruption_evidence_upload_started(uuid) from public,anon;
grant execute on function public.mizan_mark_interruption_evidence_upload_started(uuid) to authenticated;
revoke all on function public.mizan_get_pending_interruption_evidence_upload(uuid,text) from public,anon;
grant execute on function public.mizan_get_pending_interruption_evidence_upload(uuid,text) to authenticated;
revoke all on function public.mizan_cancel_interruption_evidence_upload_intent(uuid) from public,anon;
grant execute on function public.mizan_cancel_interruption_evidence_upload_intent(uuid) to authenticated;
revoke all on function public.mizan_finalize_interruption_evidence_upload_intent(uuid) from public,anon;
grant execute on function public.mizan_finalize_interruption_evidence_upload_intent(uuid) to authenticated;

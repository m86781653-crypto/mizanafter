-- Standalone upgrade for the A3 + section 6 + G7 production baseline.
-- The historical development chain remains intact. This file can also replay on
-- a database which already has those lifecycle migrations and the earlier G8 migration.
begin;
set local lock_timeout = '5s';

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

-- Consolidated lifecycle from 20261128160000–20261128280000. UUID references
-- retain provenance without introducing operational delete foreign keys.
create table if not exists public.interruption_evidence_upload_intents (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  interruption_id uuid not null,
  production_meter_id uuid not null,
  evidence_phase text not null check (evidence_phase in ('stop','restart')),
  actor_user_id uuid not null,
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
  reading_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  upload_started_at timestamptz,
  committed_at timestamptz,
  cancelled_at timestamptz,
  expires_at timestamptz,
  cleanup_claimed_at timestamptz,
  cleanup_claimed_by uuid,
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

create index if not exists interruption_evidence_upload_intents_lookup_idx
  on public.interruption_evidence_upload_intents(interruption_id,evidence_phase,actor_user_id,created_at desc);
create index if not exists interruption_evidence_upload_intents_cleanup_idx
  on public.interruption_evidence_upload_intents(status,expires_at)
  where status in ('prepared','uploading','cancelled','superseded','expired','cleanup_failed','cleanup_claimed');

create index if not exists interruption_evidence_upload_intents_reading_idx
  on public.interruption_evidence_upload_intents(reading_id) where reading_id is not null;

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
    join public.service_interruptions s
      on s.id = i.interruption_id
     and s.project_id = i.project_id
    join public.water_production_meters m
      on m.id = i.production_meter_id
     and m.project_id = i.project_id
     and m.status = 'active'
    where i.object_path = p_object_name
      and i.actor_user_id = auth.uid()
      and i.status = 'uploading'
      and (i.expires_at is null or i.expires_at > now())
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_has_permission('water.production.capture')
      and s.status not in ('restored','closed')
      and (
        (i.evidence_phase = 'stop' and s.stop_reading_id is null)
        or
        (i.evidence_phase = 'restart' and s.stop_reading_id is not null and s.restart_reading_id is null)
      )
      and (s.production_meter_id is null or s.production_meter_id = i.production_meter_id)
  );
$function$;

create or replace function private.mizan_interruption_evidence_object_version_count(p_object_name text)
returns integer
language sql
stable
security definer
set search_path=''
as $function$
  select count(*)::integer
  from storage.objects o
  where o.bucket_id = 'meter-readings'
    and o.name = p_object_name;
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
      and i.reading_id is null
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_interruption_evidence_object_version_count(i.object_path) = 1
      and not exists (select 1 from public.water_production_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.meter_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.service_interruptions s where s.evidence_url = i.object_path)
  );
$function$;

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
  if p_expected_size is null or p_expected_size <= 0 or p_expected_size > 10485760 then raise exception 'EVIDENCE_FILE_SIZE_INVALID'; end if;
  if p_expected_content_type is null or p_expected_content_type not in ('image/jpeg','image/png','image/webp') then raise exception 'EVIDENCE_CONTENT_TYPE_INVALID'; end if;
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

    select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;

  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from auth.uid()::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  select public.mizan_capture_interruption_meter_reading(
    v_intent.interruption_id,
    v_intent.reading_value,
    null,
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

create or replace function public.mizan_claim_interruption_evidence_upload_cleanup(p_intent_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_interruption_id uuid;
  v_intent public.interruption_evidence_upload_intents;
  v_has_reference boolean;
  v_token uuid;
  v_version_count integer;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;

  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  -- Keep the same lock order as create/finalize: interruption first, then intent.
  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN'; end if;

  if v_intent.expires_at is null or v_intent.expires_at > now() then
    return jsonb_build_object('status','not_eligible','intent_id',v_intent.id);
  end if;
  if v_intent.status in ('committed','deleted','reference_conflict') then
    return jsonb_build_object('status',v_intent.status,'intent_id',v_intent.id);
  end if;
  if v_intent.reading_id is not null then
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;
  if v_intent.status = 'cleanup_claimed' and v_intent.cleanup_lease_expires_at > now() then
    if v_intent.cleanup_claimed_by = auth.uid() then
      return jsonb_build_object(
        'status','claimed',
        'intent_id',v_intent.id,
        'object_path',v_intent.object_path,
        'claim_token',v_intent.cleanup_claim_token,
        'lease_expires_at',v_intent.cleanup_lease_expires_at
      );
    end if;
    return jsonb_build_object('status','claimed_by_other','intent_id',v_intent.id);
  end if;
  if v_intent.status not in ('prepared','uploading','cancelled','superseded','expired','cleanup_failed','cleanup_claimed') then
    return jsonb_build_object('status','not_eligible','intent_id',v_intent.id);
  end if;

  select
    exists(select 1 from public.water_production_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.meter_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.service_interruptions i where i.evidence_url = v_intent.object_path)
    or v_intent.reading_id is not null
  into v_has_reference;

  if v_has_reference then
    update public.interruption_evidence_upload_intents
    set status = 'reference_conflict',updated_at = now(),last_cleanup_error = 'A persistent database reference exists; automatic cleanup is prohibited.'
    where id = v_intent.id;
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;

  select private.mizan_interruption_evidence_object_version_count(v_intent.object_path)
  into v_version_count;
  if v_version_count = 0 then
    return jsonb_build_object('status','storage_metadata_missing','intent_id',v_intent.id);
  end if;
  if v_version_count > 1 then
    return jsonb_build_object('status','multiple_storage_versions_require_review','intent_id',v_intent.id,'version_count',v_version_count);
  end if;

  v_token := gen_random_uuid();
  update public.interruption_evidence_upload_intents
  set status = 'cleanup_claimed',
      cleanup_claimed_at = now(),
      cleanup_claimed_by = auth.uid(),
      cleanup_claim_token = v_token,
      cleanup_lease_expires_at = now() + interval '10 minutes',
      cleanup_attempts = cleanup_attempts + 1,
      last_cleanup_error = null,
      updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object(
    'status','claimed',
    'intent_id',v_intent.id,
    'object_path',v_intent.object_path,
    'claim_token',v_token,
    'lease_expires_at',v_intent.cleanup_lease_expires_at
  );
end;
$function$;

create or replace function public.mizan_complete_interruption_evidence_upload_cleanup(
  p_intent_id uuid,
  p_claim_token uuid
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
  v_has_reference boolean;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by <> auth.uid()
    or v_intent.cleanup_claim_token is distinct from p_claim_token
    or v_intent.status <> 'cleanup_claimed' then
    raise exception 'EVIDENCE_CLEANUP_CLAIM_INVALID';
  end if;
  if not private.mizan_can_access_project(v_intent.project_id)
    or not private.mizan_has_permission('maintenance.execute') then
    raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN';
  end if;

  select
    exists(select 1 from public.water_production_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.meter_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.service_interruptions i where i.evidence_url = v_intent.object_path)
    or v_intent.reading_id is not null
  into v_has_reference;
  if v_has_reference then
    update public.interruption_evidence_upload_intents
    set status = 'reference_conflict',cleanup_claim_token = null,cleanup_lease_expires_at = null,
        updated_at = now(),last_cleanup_error = 'A persistent database reference appeared during cleanup.'
    where id = v_intent.id;
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;

  select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;
  if found then raise exception 'EVIDENCE_OBJECT_STILL_PRESENT'; end if;

  update public.interruption_evidence_upload_intents
  set status = 'deleted',
      cleaned_at = now(),
      cleanup_claim_token = null,
      cleanup_lease_expires_at = null,
      updated_at = now(),
      last_cleanup_error = null
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object('status','deleted','intent_id',v_intent.id,'cleaned_at',v_intent.cleaned_at);
end;
$function$;

create or replace function public.mizan_fail_interruption_evidence_upload_cleanup(
  p_intent_id uuid,
  p_claim_token uuid,
  p_error text
)
returns jsonb
language plpgsql
security definer
set search_path=''
as $function$
declare
  v_intent public.interruption_evidence_upload_intents;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by <> auth.uid()
    or v_intent.cleanup_claim_token is distinct from p_claim_token
    or v_intent.status <> 'cleanup_claimed' then
    raise exception 'EVIDENCE_CLEANUP_CLAIM_INVALID';
  end if;
  if not private.mizan_can_access_project(v_intent.project_id)
    or not private.mizan_has_permission('maintenance.execute') then
    raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN';
  end if;

  update public.interruption_evidence_upload_intents
  set status = 'cleanup_failed',
      cleanup_claim_token = null,
      cleanup_lease_expires_at = null,
      last_cleanup_error = left(coalesce(nullif(trim(p_error),''),'STORAGE_DELETE_FAILED'),500),
      updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object('status','cleanup_failed','intent_id',v_intent.id,'attempts',v_intent.cleanup_attempts);
end;
$function$;

create or replace function public.mizan_get_interruption_evidence_upload_intent(p_intent_id uuid)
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

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and status in ('prepared','uploading')
    and (expires_at is null or expires_at > now());

  if v_intent.id is null then return null; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute')
    or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;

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
using (bucket_id <> 'meter-readings')
with check (bucket_id <> 'meter-readings');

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
  or (split_part(name,'/',6) = '_staged'
      and private.mizan_interruption_evidence_cleanup_allowed(name))
);

drop trigger if exists trg_mizan_commit_interruption_evidence_intent on public.water_production_readings;
create trigger trg_mizan_commit_interruption_evidence_intent
after insert on public.water_production_readings
for each row
when (new.image_url is not null and split_part(new.image_url,'/',6) = '_staged')
execute function private.mizan_commit_interruption_evidence_intent();

create or replace function private.mizan_evidence_project_id(object_name text)
returns uuid language sql immutable set search_path = ''
as $$
  select case when split_part(object_name, '/', 1)
    ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then split_part(object_name, '/', 1)::uuid end
$$;
revoke all on function private.mizan_evidence_project_id(text) from public, anon;
grant execute on function private.mizan_evidence_project_id(text) to authenticated;

-- Keep legacy subscriber evidence readable while reserving the production namespace.
drop policy if exists mizan_meter_readings_evidence_select on storage.objects;
create policy mizan_meter_readings_evidence_select on storage.objects for select to authenticated
using (
  bucket_id = 'meter-readings'
  and coalesce((storage.foldername(name))[2], '') <> 'production'
  and private.mizan_can_access_project(private.mizan_evidence_project_id(name))
  and private.mizan_user_role() <> 'central_governance'
  and private.mizan_has_permission('project.read')
);

drop policy if exists mizan_meter_readings_evidence_insert on storage.objects;
create policy mizan_meter_readings_evidence_insert on storage.objects for insert to authenticated
with check (
  bucket_id = 'meter-readings'
  and cardinality(storage.foldername(name)) = 2
  and (storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$'
  and private.mizan_can_write_project(private.mizan_evidence_project_id(name), 'meter_readings', 'insert')
);

-- The subscriber upload flow is append-only. Existing write boundaries already
-- deny subscriber UPDATE and DELETE. Only staged cleanup has a DELETE policy.
drop policy if exists mizan_meter_readings_evidence_update on storage.objects;
drop policy if exists mizan_meter_readings_evidence_delete on storage.objects;

drop policy if exists mizan_water_production_evidence_select on storage.objects;
create policy mizan_water_production_evidence_select on storage.objects for select to authenticated
using (
  bucket_id = 'meter-readings'
  and (storage.foldername(name))[2] = 'production'
  and private.mizan_can_access_project(private.mizan_evidence_project_id(name))
  and private.mizan_has_permission('water.production.read')
);

drop policy if exists mizan_water_production_evidence_insert on storage.objects;
create policy mizan_water_production_evidence_insert on storage.objects for insert to authenticated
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

insert into storage.buckets (id, name, public, allowed_mime_types, file_size_limit)
values ('meter-readings', 'meter-readings', false, array['image/jpeg','image/png','image/webp'], 10485760)
on conflict (id) do update
set public = excluded.public,
    allowed_mime_types = excluded.allowed_mime_types,
    file_size_limit = excluded.file_size_limit;

alter table public.water_production_readings
  add column if not exists device_captured_at timestamptz;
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
create or replace function private.mizan_current_receivables(p_project_id uuid)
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

revoke all on function private.mizan_commit_interruption_evidence_intent() from public,anon,authenticated,service_role;
revoke all on function public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric) from public,anon,service_role;
grant execute on function public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric) to authenticated;
revoke all on function public.mizan_mark_interruption_evidence_upload_started(uuid) from public,anon,service_role;
grant execute on function public.mizan_mark_interruption_evidence_upload_started(uuid) to authenticated;
revoke all on function public.mizan_get_pending_interruption_evidence_upload(uuid,text) from public,anon,service_role;
grant execute on function public.mizan_get_pending_interruption_evidence_upload(uuid,text) to authenticated;
revoke all on function public.mizan_cancel_interruption_evidence_upload_intent(uuid) from public,anon,service_role;
grant execute on function public.mizan_cancel_interruption_evidence_upload_intent(uuid) to authenticated;
revoke all on function public.mizan_finalize_interruption_evidence_upload_intent(uuid) from public,anon,service_role;
grant execute on function public.mizan_finalize_interruption_evidence_upload_intent(uuid) to authenticated;
revoke all on function public.mizan_claim_interruption_evidence_upload_cleanup(uuid) from public,anon,service_role;
grant execute on function public.mizan_claim_interruption_evidence_upload_cleanup(uuid) to authenticated;
revoke all on function public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid) from public,anon,service_role;
grant execute on function public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid) to authenticated;
revoke all on function public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text) from public,anon,service_role;
grant execute on function public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text) to authenticated;

revoke all on function public.mizan_get_interruption_evidence_upload_intent(uuid) from public,anon,service_role;
grant execute on function public.mizan_get_interruption_evidence_upload_intent(uuid) to authenticated;

revoke all on function public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text) from public,anon,service_role;
grant execute on function public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text) to authenticated;

revoke all on function private.mizan_interruption_evidence_object_metadata(text) from public, anon, authenticated, service_role;
revoke all on function private.mizan_interruption_evidence_object_version_count(text) from public, anon, authenticated, service_role;
revoke all on function private.mizan_interruption_evidence_upload_allowed(text) from public, anon, service_role;
revoke all on function private.mizan_interruption_evidence_cleanup_allowed(text) from public, anon, service_role;
grant execute on function private.mizan_interruption_evidence_upload_allowed(text), private.mizan_interruption_evidence_cleanup_allowed(text) to authenticated;
revoke execute on function public.mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text) from public, anon, service_role;
grant execute on function public.mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text) to authenticated;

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

-- Once accepted, preserve both the evidence reading and the intent that proves its provenance.
create or replace function private.mizan_guard_committed_interruption_intent()
returns trigger language plpgsql set search_path = ''
as $function$
begin
  if old.status = 'committed' or old.reading_id is not null then
    raise exception 'COMMITTED_EVIDENCE_IMMUTABLE' using errcode = '55000';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;
revoke all on function private.mizan_guard_committed_interruption_intent() from public, anon, authenticated, service_role;
drop trigger if exists trg_mizan_guard_committed_interruption_intent on public.interruption_evidence_upload_intents;
create trigger trg_mizan_guard_committed_interruption_intent
before update or delete on public.interruption_evidence_upload_intents
for each row execute function private.mizan_guard_committed_interruption_intent();

create or replace function private.mizan_guard_accepted_production_evidence()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if old.image_url is not null and (
    old.status = 'accepted'
    or exists (
      select 1 from public.interruption_evidence_upload_intents i where i.reading_id = old.id
    )
    or exists (
      select 1 from public.service_interruptions s
      where s.project_id = old.project_id
        and (s.stop_reading_id = old.id or s.restart_reading_id = old.id)
    )
  ) then
    raise exception 'COMMITTED_EVIDENCE_IMMUTABLE' using errcode = '55000';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;
revoke all on function private.mizan_guard_accepted_production_evidence() from public, anon, authenticated, service_role;
drop trigger if exists trg_mizan_guard_accepted_production_evidence on public.water_production_readings;
create trigger trg_mizan_guard_accepted_production_evidence
before update or delete on public.water_production_readings
for each row execute function private.mizan_guard_accepted_production_evidence();

-- TRUNCATE cannot be allowed to bypass the row-level evidence guards.
create or replace function private.mizan_reject_evidence_truncate()
returns trigger language plpgsql set search_path = ''
as $function$
begin
  raise exception 'COMMITTED_EVIDENCE_IMMUTABLE' using errcode = '55000';
end;
$function$;
revoke all on function private.mizan_reject_evidence_truncate() from public, anon, authenticated, service_role;
drop trigger if exists trg_mizan_reject_evidence_truncate on public.interruption_evidence_upload_intents;
create trigger trg_mizan_reject_evidence_truncate before truncate on public.interruption_evidence_upload_intents
for each statement execute function private.mizan_reject_evidence_truncate();
drop trigger if exists trg_mizan_reject_evidence_truncate on public.water_production_readings;
create trigger trg_mizan_reject_evidence_truncate before truncate on public.water_production_readings
for each statement execute function private.mizan_reject_evidence_truncate();

-- Preserve the canonical index name, but make uniqueness match the replay scope.
do $payment_index$
declare
  v_index regclass := to_regclass('public.ux_payments_client_payment_id');
begin
  if v_index is not null and not exists (
    select 1 from pg_index i
    where i.indexrelid = v_index and i.indisunique and i.indisvalid
      and position('(project_id, client_payment_id)' in pg_get_indexdef(v_index)) > 0
      and pg_get_expr(i.indpred, i.indrelid) = '(client_payment_id IS NOT NULL)'
  ) then
    drop index public.ux_payments_client_payment_id;
  end if;
end
$payment_index$;
create unique index if not exists ux_payments_client_payment_id
  on public.payments (project_id, client_payment_id) where client_payment_id is not null;

-- Prevent a client-supplied payment idempotency key from returning a different
-- payment row when replayed against another invoice, project, actor, or payload.
-- This migration changes only the governed RPC definition; it does not modify rows.
create or replace function public.mizan_record_payment(
  p_invoice_id uuid,
  p_amount numeric,
  p_payment_method text default 'cash',
  p_reference_number text default null,
  p_notes text default null,
  p_client_payment_id uuid default null
)
returns public.payments
language plpgsql
security definer
set search_path=''
as $function$
declare
  inv public.invoices%rowtype;
  pay public.payments%rowtype;
  pending_amount numeric;
  available_balance numeric;
  v_collector_name text;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('mizan:payment-invoice:' || p_invoice_id::text, 0)
  );

  select * into inv
  from public.invoices
  where id = p_invoice_id;

  if not found then
    raise exception 'INVOICE_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.record')
     or not private.mizan_can_write_project(inv.project_id,'payments','insert')
  then
    raise exception 'COLLECTION_FORBIDDEN';
  end if;

  if p_amount is null or p_amount<=0 then
    raise exception 'INVALID_PAYMENT_AMOUNT';
  end if;

  -- A project-scoped reference can be submitted against different invoices.
  -- Serialize that namespace before checking/inserting, so correctness does not
  -- depend solely on a unique-index violation to resolve concurrent requests.
  if p_reference_number is not null then
    perform pg_advisory_xact_lock(
      hashtextextended(
        'mizan:payment-reference:' || inv.project_id::text || ':' || p_reference_number,
        0
      )
    );
  end if;

  if p_client_payment_id is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and client_payment_id=p_client_payment_id
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.project_id is distinct from inv.project_id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.reference_number is distinct from p_reference_number
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_IDEMPOTENCY_KEY_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  if p_reference_number is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and reference_number=p_reference_number
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_REFERENCE_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  select coalesce(sum(p.amount),0)
    into pending_amount
  from public.payments p
  where p.invoice_id=inv.id
    and p.approval_status='pending';

  available_balance:=greatest(
    coalesce(inv.grand_total,0)-coalesce(inv.amount_paid,0)-pending_amount,
    0
  );

  if p_amount>available_balance then
    raise exception 'PAYMENT_EXCEEDS_AVAILABLE_BALANCE';
  end if;

  select p.full_name into v_collector_name
  from public.profiles p
  where p.id=(select auth.uid());

  insert into public.payments(
    project_id,invoice_id,customer_id,receipt_number,amount,payment_method,
    collector_name,reference_number,notes,approval_status,recorded_by,client_payment_id
  )
  values(
    inv.project_id,inv.id,inv.customer_id,public.next_seq_number('RCP'),
    p_amount,coalesce(nullif(p_payment_method,''),'cash'),v_collector_name,
    p_reference_number,p_notes,'pending',(select auth.uid()),p_client_payment_id
  )
  returning * into pay;

  insert into public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  values(
    'payments',pay.id,'PAYMENT_RECORDED',(select auth.uid()),(select auth.uid()),
    inv.project_id,'payment',pay.id,p_notes,'pending_approval',
    jsonb_build_object('invoice_id',inv.id,'balance',inv.balance),
    jsonb_build_object(
      'amount',pay.amount,
      'receipt_number',pay.receipt_number,
      'approval_status',pay.approval_status,
      'recorded_by',pay.recorded_by,
      'collector_name',pay.collector_name,
      'client_payment_id',pay.client_payment_id
    )
  );

  return pay;

exception when unique_violation then
  if p_client_payment_id is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and client_payment_id=p_client_payment_id
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.project_id is distinct from inv.project_id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.reference_number is distinct from p_reference_number
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_IDEMPOTENCY_KEY_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  if p_reference_number is not null then
    select * into pay
    from public.payments
    where project_id=inv.project_id
      and reference_number=p_reference_number
    limit 1;
    if found then
      if pay.invoice_id is distinct from inv.id
         or pay.recorded_by is distinct from (select auth.uid())
         or pay.amount is distinct from p_amount
         or pay.payment_method is distinct from coalesce(nullif(p_payment_method,''),'cash')
         or pay.notes is distinct from p_notes
      then
        raise exception 'PAYMENT_REFERENCE_REUSED' using errcode='22023';
      end if;
      return pay;
    end if;
  end if;

  raise;
end;
$function$;

revoke all on function public.mizan_record_payment(uuid,numeric,text,text,text,uuid) from public,anon,service_role;
grant execute on function public.mizan_record_payment(uuid,numeric,text,text,text,uuid) to authenticated;

commit;

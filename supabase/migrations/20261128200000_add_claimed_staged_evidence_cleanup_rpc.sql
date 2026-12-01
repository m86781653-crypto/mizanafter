-- Controlled cleanup claims for staged interruption evidence only.
-- No expiry is assigned by this migration; NULL expires_at means no intent can be claimed.
-- All object deletion must use the authenticated Storage API, never SQL against storage.objects.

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
  if v_intent.status = 'cleanup_claimed' and v_intent.cleanup_lease_expires_at > now() then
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
    raise exception 'EVIDENCE_CLEANUP_REFERENCE_CONFLICT';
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

revoke all on function public.mizan_claim_interruption_evidence_upload_cleanup(uuid) from public,anon,service_role;
grant execute on function public.mizan_claim_interruption_evidence_upload_cleanup(uuid) to authenticated;
revoke all on function public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid) from public,anon,service_role;
grant execute on function public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid) to authenticated;
revoke all on function public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text) from public,anon,service_role;
grant execute on function public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text) to authenticated;

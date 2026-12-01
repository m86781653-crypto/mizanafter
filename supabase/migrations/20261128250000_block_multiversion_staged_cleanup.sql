-- Never claim cleanup when the staged path has no metadata row or multiple object versions.
-- A multi-version path requires manual review; this worker never removes historical versions.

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

revoke all on function private.mizan_interruption_evidence_object_version_count(text) from public,anon,authenticated,service_role;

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

revoke all on function private.mizan_interruption_evidence_cleanup_allowed(text) from public,anon;
grant execute on function private.mizan_interruption_evidence_cleanup_allowed(text) to authenticated;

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

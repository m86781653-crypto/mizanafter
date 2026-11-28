-- Make cleanup claims idempotent for the same authenticated operator after a lost response.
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

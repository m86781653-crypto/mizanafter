-- Preserve reference-conflict state when a second check finds a live reference.
-- Do not raise after updating: an exception would roll back the safety state transition.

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

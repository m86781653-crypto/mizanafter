-- Retrieve a specific pending intent owned by the authenticated actor.
-- This prevents one browser tab from accidentally switching to another tab's newer intent.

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

revoke all on function public.mizan_get_interruption_evidence_upload_intent(uuid) from public,anon,service_role;
grant execute on function public.mizan_get_interruption_evidence_upload_intent(uuid) to authenticated;

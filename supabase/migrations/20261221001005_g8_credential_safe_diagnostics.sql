-- §3.7: authenticated callers can invoke these RPCs directly.
-- Keep the scope checks and signatures from 20261217020000. Store diagnostic
-- codes and outcomes only, never raw service errors or conversation text.
BEGIN;

CREATE OR REPLACE FUNCTION public.mizan_fail_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid, p_error text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by is distinct from auth.uid()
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
      last_cleanup_error = case p_error
        when 'STORAGE_OBJECT_INFO_UNAVAILABLE' then 'STORAGE_OBJECT_INFO_UNAVAILABLE'
        when 'CURRENT_STORAGE_VERSION_IS_DELETE_MARKER' then 'CURRENT_STORAGE_VERSION_IS_DELETE_MARKER'
        when 'STORAGE_VERSION_STATE_UNVERIFIED' then 'STORAGE_VERSION_STATE_UNVERIFIED'
        else 'STORAGE_DELETE_FAILED'
      end,
      updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object('status','cleanup_failed','intent_id',v_intent.id,'attempts',v_intent.cleanup_attempts);
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_log_ai_interaction(p_project_id uuid, p_question text, p_answer text, p_model text, p_success boolean DEFAULT true, p_error_message text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode='42501';
  end if;

  if (private.mizan_user_role() in ('central_governance','project_manager')) is not true
    or p_project_id is null or private.mizan_can_access_project(p_project_id) is not true then
    raise exception 'AI_LOG_PROJECT_FORBIDDEN' using errcode='42501';
  end if;

  if nullif(trim(coalesce(p_question,'')),'') is null then
    raise exception 'AI_LOG_QUESTION_REQUIRED' using errcode='22023';
  end if;

  if nullif(trim(coalesce(p_answer,'')),'') is null then
    raise exception 'AI_LOG_ANSWER_REQUIRED' using errcode='22023';
  end if;

  insert into public.ai_logs(
    operation, model, input_summary, output_summary, confidence,
    duration_ms, success, error_message, user_id, project_id
  )
  values(
    'mizan_copilot',
    case when p_model = 'gemini-3.8-flash' then 'gemini-3.8-flash' end,
    'COPILOT_QUERY',
    case when coalesce(p_success,true) then 'COPILOT_ANSWERED' else 'COPILOT_FAILED' end,
    null,
    null,
    coalesce(p_success,true),
    case
      when p_error_message is null then null
      when p_error_message in (
        'AUTHORITATIVE_DATA_QUERY_FAILED', 'OPERATIONAL_REPORT_UNAVAILABLE',
        'GEMINI_KEY_MISSING', 'GEMINI_NETWORK_ERROR', 'GEMINI_INVALID_RESPONSE',
        'GEMINI_EMPTY_ANSWER', 'COPILOT_NUMERIC_VERIFICATION_FAILED'
      ) or p_error_message ~ '^GEMINI_HTTP_[1-5][0-9]{2}$' then p_error_message
      else 'COPILOT_ERROR'
    end,
    auth.uid(),
    p_project_id
  )
  returning id into v_id;

  return v_id;
end;
$function$;

COMMIT;

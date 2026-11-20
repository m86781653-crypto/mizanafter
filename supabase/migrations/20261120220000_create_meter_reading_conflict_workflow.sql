-- FIX-04: durable, two-stage meter-reading conflict case management.
-- Conflict registration and decisions are audit-only: no reading, meter baseline,
-- invoice, or financial state is changed by this workflow.
BEGIN;

CREATE TABLE IF NOT EXISTS public.meter_reading_conflicts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_capture_id uuid NOT NULL UNIQUE,
  meter_id uuid NOT NULL,
  project_id uuid NOT NULL,
  customer_id uuid,
  proposed_reading numeric NOT NULL CHECK (proposed_reading >= 0),
  previous_reading numeric NOT NULL CHECK (previous_reading >= 0),
  CONSTRAINT meter_reading_conflicts_must_decrease CHECK (proposed_reading < previous_reading),
  meter_baseline_at_submission numeric NOT NULL CHECK (meter_baseline_at_submission >= 0),
  reading_date timestamptz NOT NULL,
  business_date date NOT NULL,
  evidence_path text NOT NULL,
  submitted_by_user_id uuid NOT NULL REFERENCES auth.users(id),
  status text NOT NULL DEFAULT 'pending_operations_review'
    CHECK (status IN ('pending_operations_review','pending_project_manager_decision','decision_approved','decision_rejected')),
  operations_reviewed_by uuid REFERENCES auth.users(id),
  operations_reviewed_at timestamptz,
  operations_recommendation text,
  manager_decision text CHECK (manager_decision IN ('approved','rejected')),
  manager_reviewed_by uuid REFERENCES auth.users(id),
  manager_reviewed_at timestamptz,
  manager_review_note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT fk_meter_reading_conflicts_project_meter
    FOREIGN KEY (project_id,meter_id) REFERENCES public.meters(project_id,id),
  CONSTRAINT fk_meter_reading_conflicts_project_customer
    FOREIGN KEY (project_id,customer_id) REFERENCES public.customers(project_id,id),
  CONSTRAINT meter_reading_conflicts_workflow_state_check CHECK (
    (status='pending_operations_review' AND operations_reviewed_by IS NULL AND manager_decision IS NULL AND manager_reviewed_by IS NULL)
    OR (status='pending_project_manager_decision' AND operations_reviewed_by IS NOT NULL AND operations_recommendation IS NOT NULL AND manager_decision IS NULL AND manager_reviewed_by IS NULL)
    OR (status='decision_approved' AND operations_reviewed_by IS NOT NULL AND operations_recommendation IS NOT NULL AND manager_decision='approved' AND manager_reviewed_by IS NOT NULL)
    OR (status='decision_rejected' AND operations_reviewed_by IS NOT NULL AND operations_recommendation IS NOT NULL AND manager_decision='rejected' AND manager_reviewed_by IS NOT NULL)
  )
);

CREATE INDEX IF NOT EXISTS idx_meter_reading_conflicts_project_status_created
  ON public.meter_reading_conflicts(project_id,status,created_at DESC);

ALTER TABLE public.meter_reading_conflicts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.meter_reading_conflicts FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.meter_reading_conflicts TO authenticated;

DROP POLICY IF EXISTS meter_reading_conflicts_select ON public.meter_reading_conflicts;
CREATE POLICY meter_reading_conflicts_select
ON public.meter_reading_conflicts
FOR SELECT TO authenticated
USING (
  private.mizan_can_access_project(project_id)
  AND (
    submitted_by_user_id = (SELECT auth.uid())
    OR private.mizan_has_permission('meter.exception')
    OR private.mizan_has_permission('meter.quality.review')
    OR private.mizan_is_platform_admin()
  )
);

CREATE OR REPLACE FUNCTION public.mrx_register_meter_reading_conflict(
  p_meter_id uuid,
  p_reading_value numeric,
  p_reading_date timestamptz,
  p_reading_method text,
  p_image_url text,
  p_notes text,
  p_client_capture_id uuid,
  p_capture_user_id uuid
)
RETURNS public.meter_reading_conflicts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_meter public.meters%rowtype;
  v_existing public.meter_reading_conflicts%rowtype;
  v_conflict public.meter_reading_conflicts%rowtype;
  v_previous numeric;
  v_timezone text;
  v_business_date date;
  v_parts text[];
  v_file_name text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF p_capture_user_id IS NULL OR p_capture_user_id <> v_uid THEN
    RAISE EXCEPTION 'CAPTURE_CREATOR_MISMATCH' USING ERRCODE='42501';
  END IF;
  IF p_client_capture_id IS NULL THEN RAISE EXCEPTION 'CAPTURE_ID_REQUIRED'; END IF;
  IF p_reading_value IS NULL OR p_reading_value < 0 THEN RAISE EXCEPTION 'INVALID_READING_VALUE'; END IF;
  IF p_reading_date IS NULL OR nullif(trim(coalesce(p_image_url,'')),'') IS NULL THEN
    RAISE EXCEPTION 'CONFLICT_EVIDENCE_REQUIRED';
  END IF;
  IF lower(coalesce(p_reading_method,''))='photo' THEN
    IF NOT private.mizan_has_permission('meter.capture') THEN
      RAISE EXCEPTION 'METER_CAPTURE_FORBIDDEN' USING ERRCODE='42501';
    END IF;
  ELSIF lower(coalesce(p_reading_method,''))='manual_exception' THEN
    IF NOT private.mizan_has_permission('meter.exception') THEN
      RAISE EXCEPTION 'METER_EXCEPTION_FORBIDDEN' USING ERRCODE='42501';
    END IF;
  ELSE
    RAISE EXCEPTION 'INVALID_READING_METHOD';
  END IF;

  SELECT * INTO v_existing
  FROM public.meter_reading_conflicts
  WHERE client_capture_id = p_client_capture_id
  LIMIT 1;

  IF FOUND THEN
    IF v_existing.submitted_by_user_id <> v_uid
       OR v_existing.meter_id <> p_meter_id
       OR v_existing.proposed_reading <> p_reading_value
       OR v_existing.evidence_path <> p_image_url THEN
      RAISE EXCEPTION 'CONFLICT_IDEMPOTENCY_MISMATCH';
    END IF;
    IF NOT private.mizan_can_access_project(v_existing.project_id) THEN
      RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
    END IF;
    RETURN v_existing;
  END IF;

  SELECT * INTO v_meter
  FROM public.meters
  WHERE id = p_meter_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_NOT_FOUND'; END IF;
  IF NOT private.mizan_can_access_project(v_meter.project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  IF v_meter.status <> 'active' THEN RAISE EXCEPTION 'METER_NOT_ACTIVE'; END IF;

  v_parts := storage.foldername(p_image_url);
  v_file_name := split_part(p_image_url,'/',array_length(string_to_array(p_image_url,'/'),1));
  IF v_parts IS NULL
     OR v_parts[1] IS DISTINCT FROM v_meter.project_id::text
     OR v_parts[2] IS DISTINCT FROM p_meter_id::text
     OR v_file_name !~ ('^' || p_client_capture_id::text || '[.](jpg|jpeg|png|webp)

  IF NOT EXISTS (
    SELECT 1 FROM storage.objects
    WHERE bucket_id='meter-readings' AND name=p_image_url
  ) THEN
    RAISE EXCEPTION 'METER_CONFLICT_EVIDENCE_NOT_UPLOADED';
  END IF;

  SELECT coalesce(t.timezone,'Asia/Aden')
    INTO v_timezone
  FROM public.projects p
  JOIN public.tenants t ON t.id=p.tenant_id
  WHERE p.id=v_meter.project_id;
  v_timezone := coalesce(v_timezone,'Asia/Aden');
  v_business_date := (p_reading_date AT TIME ZONE v_timezone)::date;

  SELECT mr.reading_value INTO v_previous
  FROM public.meter_readings mr
  WHERE mr.meter_id=p_meter_id
    AND mr.reading_date <= p_reading_date
    AND mr.status NOT IN ('void','exception')
  ORDER BY mr.reading_date DESC,mr.created_at DESC
  LIMIT 1;
  v_previous := coalesce(v_previous,v_meter.last_reading,0);

  IF p_reading_value >= v_previous THEN
    RAISE EXCEPTION 'CONFLICT_NOT_PRESENT';
  END IF;

  INSERT INTO public.meter_reading_conflicts(
    client_capture_id,meter_id,project_id,customer_id,proposed_reading,
    previous_reading,meter_baseline_at_submission,reading_date,business_date,
    evidence_path,submitted_by_user_id,status
  )
  VALUES(
    p_client_capture_id,p_meter_id,v_meter.project_id,v_meter.customer_id,p_reading_value,
    v_previous,coalesce(v_meter.last_reading,0),p_reading_date,v_business_date,
    p_image_url,v_uid,'pending_operations_review'
  )
  ON CONFLICT (client_capture_id) DO NOTHING
  RETURNING * INTO v_conflict;

  IF v_conflict.id IS NULL THEN
    SELECT * INTO v_conflict FROM public.meter_reading_conflicts
    WHERE client_capture_id=p_client_capture_id;
    IF v_conflict.submitted_by_user_id <> v_uid
       OR v_conflict.meter_id <> p_meter_id
       OR v_conflict.proposed_reading <> p_reading_value THEN
      RAISE EXCEPTION 'CONFLICT_IDEMPOTENCY_MISMATCH';
    END IF;
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_SUBMITTED',
    v_uid,v_uid,v_meter.project_id,'meter_reading_conflict',v_conflict.id,
    p_notes,'pending_operations_review',
    jsonb_build_object('meter_baseline',v_meter.last_reading,'previous_reading',v_previous),
    jsonb_build_object('proposed_reading',p_reading_value,'evidence_path',p_image_url,'client_capture_id',p_client_capture_id)
  );

  RETURN v_conflict;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading_conflict(
  p_conflict_id uuid,
  p_operations_recommendation text
)
RETURNS public.meter_reading_conflicts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_conflict public.meter_reading_conflicts%rowtype;
  v_previous_status text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT private.mizan_has_permission('meter.exception') THEN
    RAISE EXCEPTION 'METER_EXCEPTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF nullif(trim(coalesce(p_operations_recommendation,'')),'') IS NULL THEN
    RAISE EXCEPTION 'OPERATIONS_RECOMMENDATION_REQUIRED';
  END IF;

  SELECT * INTO v_conflict
  FROM public.meter_reading_conflicts
  WHERE id=p_conflict_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_CONFLICT_NOT_FOUND'; END IF;
  IF NOT private.mizan_can_access_project(v_conflict.project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  IF v_conflict.status <> 'pending_operations_review' THEN
    RAISE EXCEPTION 'METER_CONFLICT_NOT_PENDING_OPERATIONS_REVIEW';
  END IF;

  v_previous_status := v_conflict.status;
  UPDATE public.meter_reading_conflicts
  SET status='pending_project_manager_decision',
      operations_reviewed_by=v_uid,
      operations_reviewed_at=now(),
      operations_recommendation=trim(p_operations_recommendation),
      updated_at=now()
  WHERE id=p_conflict_id
  RETURNING * INTO v_conflict;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_OPERATIONS_REVIEW',
    v_uid,v_uid,v_conflict.project_id,'meter_reading_conflict',v_conflict.id,
    trim(p_operations_recommendation),v_conflict.status,
    jsonb_build_object('status',v_previous_status),
    jsonb_build_object('status',v_conflict.status,'operations_reviewed_by',v_uid,'operations_recommendation',v_conflict.operations_recommendation)
  );

  RETURN v_conflict;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_decide_meter_reading_conflict(
  p_conflict_id uuid,
  p_decision text,
  p_note text
)
RETURNS public.meter_reading_conflicts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_conflict public.meter_reading_conflicts%rowtype;
  v_decision text := lower(trim(coalesce(p_decision,'')));
  v_previous_status text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT private.mizan_has_permission('meter.quality.review')
     AND NOT private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'METER_REVIEW_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_decision NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'INVALID_CONFLICT_DECISION'; END IF;
  IF nullif(trim(coalesce(p_note,'')),'') IS NULL THEN RAISE EXCEPTION 'CONFLICT_DECISION_NOTE_REQUIRED'; END IF;

  SELECT * INTO v_conflict
  FROM public.meter_reading_conflicts
  WHERE id=p_conflict_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_CONFLICT_NOT_FOUND'; END IF;
  IF NOT private.mizan_can_access_project(v_conflict.project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  IF v_conflict.status <> 'pending_project_manager_decision' THEN
    RAISE EXCEPTION 'METER_CONFLICT_NOT_PENDING_MANAGER_DECISION';
  END IF;

  v_previous_status := v_conflict.status;
  UPDATE public.meter_reading_conflicts
  SET status=CASE WHEN v_decision='approved' THEN 'decision_approved' ELSE 'decision_rejected' END,
      manager_decision=v_decision,
      manager_reviewed_by=v_uid,
      manager_reviewed_at=now(),
      manager_review_note=trim(p_note),
      updated_at=now()
  WHERE id=p_conflict_id
  RETURNING * INTO v_conflict;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_MANAGER_DECISION',
    v_uid,v_uid,v_conflict.project_id,'meter_reading_conflict',v_conflict.id,
    trim(p_note),v_conflict.status,
    jsonb_build_object('status',v_previous_status),
    jsonb_build_object('status',v_conflict.status,'manager_decision',v_decision,'manager_reviewed_by',v_uid)
  );

  RETURN v_conflict;
END;
$function$;

REVOKE ALL ON FUNCTION public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.mrx_review_meter_reading_conflict(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.mrx_decide_meter_reading_conflict(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mrx_review_meter_reading_conflict(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mrx_decide_meter_reading_conflict(uuid,text,text) TO authenticated;

DO $verify$
BEGIN
  IF NOT has_function_privilege('authenticated','public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Conflict registration RPC execution boundary is invalid';
  END IF;
  IF NOT has_function_privilege('authenticated','public.mrx_review_meter_reading_conflict(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_review_meter_reading_conflict(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Operations conflict review RPC execution boundary is invalid';
  END IF;
  IF NOT has_function_privilege('authenticated','public.mrx_decide_meter_reading_conflict(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_decide_meter_reading_conflict(uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Manager conflict decision RPC execution boundary is invalid';
  END IF;
END
$verify$;

COMMIT;
) THEN
    RAISE EXCEPTION 'METER_CONFLICT_EVIDENCE_PATH_INVALID';
  END IF;
  IF lower(p_reading_method)='photo' AND array_length(v_parts,1) <> 2 THEN
    RAISE EXCEPTION 'METER_CONFLICT_EVIDENCE_PATH_INVALID';
  END IF;
  IF lower(p_reading_method)='manual_exception'
     AND (array_length(v_parts,1) <> 3 OR v_parts[3] IS DISTINCT FROM 'exceptions') THEN
    RAISE EXCEPTION 'METER_CONFLICT_EVIDENCE_PATH_INVALID';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM storage.objects
    WHERE bucket_id='meter-readings' AND name=p_image_url
  ) THEN
    RAISE EXCEPTION 'METER_CONFLICT_EVIDENCE_NOT_UPLOADED';
  END IF;

  SELECT coalesce(t.timezone,'Asia/Aden')
    INTO v_timezone
  FROM public.projects p
  JOIN public.tenants t ON t.id=p.tenant_id
  WHERE p.id=v_meter.project_id;
  v_timezone := coalesce(v_timezone,'Asia/Aden');
  v_business_date := (p_reading_date AT TIME ZONE v_timezone)::date;

  SELECT mr.reading_value INTO v_previous
  FROM public.meter_readings mr
  WHERE mr.meter_id=p_meter_id
    AND mr.reading_date <= p_reading_date
    AND mr.status NOT IN ('void','exception')
  ORDER BY mr.reading_date DESC,mr.created_at DESC
  LIMIT 1;
  v_previous := coalesce(v_previous,v_meter.last_reading,0);

  IF p_reading_value >= v_previous THEN
    RAISE EXCEPTION 'CONFLICT_NOT_PRESENT';
  END IF;

  INSERT INTO public.meter_reading_conflicts(
    client_capture_id,meter_id,project_id,customer_id,proposed_reading,
    previous_reading,meter_baseline_at_submission,reading_date,business_date,
    evidence_path,submitted_by_user_id,status
  )
  VALUES(
    p_client_capture_id,p_meter_id,v_meter.project_id,v_meter.customer_id,p_reading_value,
    v_previous,coalesce(v_meter.last_reading,0),p_reading_date,v_business_date,
    p_image_url,v_uid,'pending_operations_review'
  )
  ON CONFLICT (client_capture_id) DO NOTHING
  RETURNING * INTO v_conflict;

  IF v_conflict.id IS NULL THEN
    SELECT * INTO v_conflict FROM public.meter_reading_conflicts
    WHERE client_capture_id=p_client_capture_id;
    IF v_conflict.submitted_by_user_id <> v_uid
       OR v_conflict.meter_id <> p_meter_id
       OR v_conflict.proposed_reading <> p_reading_value THEN
      RAISE EXCEPTION 'CONFLICT_IDEMPOTENCY_MISMATCH';
    END IF;
  END IF;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_SUBMITTED',
    v_uid,v_uid,v_meter.project_id,'meter_reading_conflict',v_conflict.id,
    p_notes,'pending_operations_review',
    jsonb_build_object('meter_baseline',v_meter.last_reading,'previous_reading',v_previous),
    jsonb_build_object('proposed_reading',p_reading_value,'evidence_path',p_image_url,'client_capture_id',p_client_capture_id)
  );

  RETURN v_conflict;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading_conflict(
  p_conflict_id uuid,
  p_operations_recommendation text
)
RETURNS public.meter_reading_conflicts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_conflict public.meter_reading_conflicts%rowtype;
  v_previous_status text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT private.mizan_has_permission('meter.exception') THEN
    RAISE EXCEPTION 'METER_EXCEPTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF nullif(trim(coalesce(p_operations_recommendation,'')),'') IS NULL THEN
    RAISE EXCEPTION 'OPERATIONS_RECOMMENDATION_REQUIRED';
  END IF;

  SELECT * INTO v_conflict
  FROM public.meter_reading_conflicts
  WHERE id=p_conflict_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_CONFLICT_NOT_FOUND'; END IF;
  IF NOT private.mizan_can_access_project(v_conflict.project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  IF v_conflict.status <> 'pending_operations_review' THEN
    RAISE EXCEPTION 'METER_CONFLICT_NOT_PENDING_OPERATIONS_REVIEW';
  END IF;

  v_previous_status := v_conflict.status;
  UPDATE public.meter_reading_conflicts
  SET status='pending_project_manager_decision',
      operations_reviewed_by=v_uid,
      operations_reviewed_at=now(),
      operations_recommendation=trim(p_operations_recommendation),
      updated_at=now()
  WHERE id=p_conflict_id
  RETURNING * INTO v_conflict;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_OPERATIONS_REVIEW',
    v_uid,v_uid,v_conflict.project_id,'meter_reading_conflict',v_conflict.id,
    trim(p_operations_recommendation),v_conflict.status,
    jsonb_build_object('status',v_previous_status),
    jsonb_build_object('status',v_conflict.status,'operations_reviewed_by',v_uid,'operations_recommendation',v_conflict.operations_recommendation)
  );

  RETURN v_conflict;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_decide_meter_reading_conflict(
  p_conflict_id uuid,
  p_decision text,
  p_note text
)
RETURNS public.meter_reading_conflicts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_conflict public.meter_reading_conflicts%rowtype;
  v_decision text := lower(trim(coalesce(p_decision,'')));
  v_previous_status text;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501'; END IF;
  IF NOT private.mizan_has_permission('meter.quality.review')
     AND NOT private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'METER_REVIEW_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF v_decision NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'INVALID_CONFLICT_DECISION'; END IF;
  IF nullif(trim(coalesce(p_note,'')),'') IS NULL THEN RAISE EXCEPTION 'CONFLICT_DECISION_NOTE_REQUIRED'; END IF;

  SELECT * INTO v_conflict
  FROM public.meter_reading_conflicts
  WHERE id=p_conflict_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'METER_CONFLICT_NOT_FOUND'; END IF;
  IF NOT private.mizan_can_access_project(v_conflict.project_id) THEN
    RAISE EXCEPTION 'PROJECT_ACCESS_DENIED' USING ERRCODE='42501';
  END IF;
  IF v_conflict.status <> 'pending_project_manager_decision' THEN
    RAISE EXCEPTION 'METER_CONFLICT_NOT_PENDING_MANAGER_DECISION';
  END IF;

  v_previous_status := v_conflict.status;
  UPDATE public.meter_reading_conflicts
  SET status=CASE WHEN v_decision='approved' THEN 'decision_approved' ELSE 'decision_rejected' END,
      manager_decision=v_decision,
      manager_reviewed_by=v_uid,
      manager_reviewed_at=now(),
      manager_review_note=trim(p_note),
      updated_at=now()
  WHERE id=p_conflict_id
  RETURNING * INTO v_conflict;

  INSERT INTO public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,
    entity_type,entity_id,reason,result,before_data,after_data
  )
  VALUES(
    'meter_reading_conflicts',v_conflict.id,'MRX_READING_CONFLICT_MANAGER_DECISION',
    v_uid,v_uid,v_conflict.project_id,'meter_reading_conflict',v_conflict.id,
    trim(p_note),v_conflict.status,
    jsonb_build_object('status',v_previous_status),
    jsonb_build_object('status',v_conflict.status,'manager_decision',v_decision,'manager_reviewed_by',v_uid)
  );

  RETURN v_conflict;
END;
$function$;

REVOKE ALL ON FUNCTION public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.mrx_review_meter_reading_conflict(uuid,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.mrx_decide_meter_reading_conflict(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mrx_review_meter_reading_conflict(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mrx_decide_meter_reading_conflict(uuid,text,text) TO authenticated;

DO $verify$
BEGIN
  IF NOT has_function_privilege('authenticated','public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_register_meter_reading_conflict(uuid,numeric,timestamptz,text,text,text,uuid,uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Conflict registration RPC execution boundary is invalid';
  END IF;
  IF NOT has_function_privilege('authenticated','public.mrx_review_meter_reading_conflict(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_review_meter_reading_conflict(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Operations conflict review RPC execution boundary is invalid';
  END IF;
  IF NOT has_function_privilege('authenticated','public.mrx_decide_meter_reading_conflict(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.mrx_decide_meter_reading_conflict(uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Manager conflict decision RPC execution boundary is invalid';
  END IF;
END
$verify$;

COMMIT;

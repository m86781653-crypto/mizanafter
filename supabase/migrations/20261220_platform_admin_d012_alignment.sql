-- CC-05 / D-012. Reassert the four canonical WP-SEC-01 definitions.
-- At 1a7f726 they already deny platform administrators. Do not reintroduce
-- the superseded WP-SYNC-01 exception or remove the explicit execution denial.
-- The active assignment overload is (uuid, uuid, date). Text assignment stays retired.
BEGIN;

CREATE OR REPLACE FUNCTION public.mizan_create_work_order(p_project_id uuid, p_description text, p_type text DEFAULT 'corrective'::text, p_priority text DEFAULT 'medium'::text, p_assigned_to text DEFAULT NULL::text, p_scheduled_date date DEFAULT NULL::date, p_fault_id uuid DEFAULT NULL::uuid, p_asset_id uuid DEFAULT NULL::uuid, p_well_id uuid DEFAULT NULL::uuid, p_pump_id uuid DEFAULT NULL::uuid)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_wo public.maintenance_work_orders;
BEGIN
  IF private.mizan_require_project_manager('WORK_ORDER_CREATE_FORBIDDEN_MANUAL')
     IS DISTINCT FROM p_project_id THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF private.mizan_can_write_project(
    p_project_id,'maintenance_work_orders','insert'
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF NULLIF(trim(p_assigned_to),'') IS NOT NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGNMENT_RPC_REQUIRED' USING ERRCODE='42501';
  END IF;

  IF NULLIF(trim(coalesce(p_description,'')),'') IS NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_DESCRIPTION_REQUIRED';
  END IF;

  IF p_type IS NULL OR p_type NOT IN (
    'corrective','preventive','inspection','emergency'
  ) THEN
    RAISE EXCEPTION 'INVALID_WORK_ORDER_TYPE';
  END IF;

  IF p_priority IS NULL OR p_priority NOT IN (
    'low','medium','high','urgent'
  ) THEN
    RAISE EXCEPTION 'INVALID_WORK_ORDER_PRIORITY';
  END IF;

  IF p_fault_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.faults f
    WHERE f.id=p_fault_id AND f.project_id=p_project_id
  ) THEN
    RAISE EXCEPTION 'FAULT_PROJECT_MISMATCH';
  END IF;

  INSERT INTO public.maintenance_work_orders(
    project_id, fault_id, asset_id, well_id, pump_id,
    type, priority, status, description, assigned_to, scheduled_date
  )
  VALUES(
    p_project_id, p_fault_id, p_asset_id, p_well_id, p_pump_id,
    p_type, p_priority, 'open', trim(p_description), NULL, p_scheduled_date
  )
  RETURNING * INTO v_wo;

  RETURN v_wo;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_create_targeted_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_order public.maintenance_work_orders;
BEGIN
  IF private.mizan_require_project_manager('WORK_ORDER_CREATE_FORBIDDEN_MANUAL')
     IS DISTINCT FROM p_project_id THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF private.mizan_can_write_project(
    p_project_id,'maintenance_work_orders','insert'
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF NULLIF(trim(p_assigned_to),'') IS NOT NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGNMENT_RPC_REQUIRED' USING ERRCODE='42501';
  END IF;

  IF (p_target_id IS NULL) <> (p_target_kind IS NULL)
    OR p_target_kind NOT IN ('asset','well','pump','tank','production_meter')
  THEN
    RAISE EXCEPTION 'INVALID_WORK_ORDER_TARGET' USING ERRCODE='22023';
  END IF;

  v_order:=public.mizan_create_work_order(
    p_project_id, p_description, p_type, p_priority, NULL, p_scheduled_date, p_fault_id,
    CASE WHEN p_target_kind='asset' THEN p_target_id END,
    CASE WHEN p_target_kind='well' THEN p_target_id END,
    CASE WHEN p_target_kind='pump' THEN p_target_id END
  );

  IF p_target_kind IN ('tank','production_meter') THEN
    UPDATE public.maintenance_work_orders AS wo
    SET tank_id=CASE WHEN p_target_kind='tank' THEN p_target_id END,
        production_meter_id=CASE WHEN p_target_kind='production_meter' THEN p_target_id END
    WHERE wo.id = v_order.id AND wo.project_id = p_project_id
    RETURNING wo.* INTO STRICT v_order;
  END IF;

  RETURN v_order;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_user_id uuid, p_scheduled_date date DEFAULT NULL::date)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_project_id uuid;
  v_wo public.maintenance_work_orders;
  v_assignee public.profiles;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;

  v_project_id := private.mizan_require_project_manager('WORK_ORDER_ASSIGN_FORBIDDEN');

  SELECT * INTO v_wo
  FROM public.maintenance_work_orders
  WHERE id=p_work_order_id
    AND project_id=v_project_id
    AND private.mizan_can_access_project(project_id) IS TRUE
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGN_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF v_wo.status IN ('completed','closed','cancelled') THEN
    RAISE EXCEPTION 'WORK_ORDER_ALREADY_CLOSED';
  END IF;

  SELECT pr.* INTO v_assignee
  FROM public.profiles pr
  JOIN public.projects pj ON pj.id=pr.project_id AND pj.tenant_id=pr.tenant_id
  JOIN public.tenants t ON t.id=pj.tenant_id
  WHERE pr.id=p_assigned_user_id
    AND pr.project_id=v_wo.project_id
    AND pr.role='operations_maintenance'
    AND pj.status='active'
    AND t.status='active'
    AND NULLIF(trim(pr.full_name),'') IS NOT NULL
  FOR SHARE OF pr,pj,t;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGNEE_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  UPDATE public.maintenance_work_orders
  SET assigned_user_id=v_assignee.id,
      assigned_to=trim(v_assignee.full_name),
      scheduled_date=coalesce(p_scheduled_date,scheduled_date),
      status=CASE WHEN status='open' THEN 'in_progress' ELSE status END
  WHERE id=p_work_order_id
  RETURNING * INTO v_wo;

  PERFORM private.mizan_write_audit(
    v_wo.project_id, 'WORK_ORDER_ASSIGNED', 'maintenance_work_order', v_wo.id, NULL,
    jsonb_build_object(
      'work_order_number',v_wo.work_order_number,
      'assigned_user_id',v_wo.assigned_user_id,
      'assigned_to',v_wo.assigned_to,
      'scheduled_date',v_wo.scheduled_date
    ),
    NULL, 'success'
  );

  RETURN v_wo;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_record_work_order_execution(p_work_order_id uuid, p_downtime_hours numeric DEFAULT NULL::numeric, p_parts_used text DEFAULT NULL::text, p_cost numeric DEFAULT 0, p_notes text DEFAULT NULL::text)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_wo public.maintenance_work_orders;
  v_assignee public.profiles;
BEGIN
  IF private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;

  IF private.mizan_has_permission('maintenance.execute') IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_EXECUTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF p_downtime_hours IS NOT NULL AND p_downtime_hours < 0 THEN
    RAISE EXCEPTION 'INVALID_DOWNTIME_HOURS';
  END IF;

  IF p_cost IS NULL OR p_cost < 0 THEN
    RAISE EXCEPTION 'INVALID_MAINTENANCE_COST';
  END IF;

  SELECT * INTO v_wo
  FROM public.maintenance_work_orders
  WHERE id=p_work_order_id
    AND project_id=private.mizan_user_project_id()
    AND private.mizan_can_access_project(project_id) IS TRUE
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'WORK_ORDER_EXECUTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF v_wo.assigned_user_id IS NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_MUST_BE_ASSIGNED' USING ERRCODE='42501';
  END IF;

  IF v_wo.assigned_user_id IS DISTINCT FROM auth.uid()
  THEN
    RAISE EXCEPTION 'WORK_ORDER_NOT_ASSIGNED_TO_YOU' USING ERRCODE='42501';
  END IF;

  IF v_wo.status IS DISTINCT FROM 'in_progress' THEN
    RAISE EXCEPTION 'WORK_ORDER_MUST_BE_IN_PROGRESS';
  END IF;

  IF NULLIF(trim(coalesce(v_wo.assigned_to,'')),'') IS NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_MUST_BE_ASSIGNED';
  END IF;

  SELECT pr.* INTO v_assignee
  FROM public.profiles pr
  JOIN public.projects pj ON pj.id=pr.project_id AND pj.tenant_id=pr.tenant_id
  JOIN public.tenants t ON t.id=pj.tenant_id
  WHERE pr.id=v_wo.assigned_user_id
    AND pr.project_id=v_wo.project_id
    AND pr.role='operations_maintenance'
    AND pj.status='active'
    AND t.status='active'
    AND NULLIF(trim(pr.full_name),'') IS NOT NULL
  FOR SHARE OF pr,pj,t;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGNEE_NO_LONGER_ELIGIBLE' USING ERRCODE='42501';
  END IF;

  UPDATE public.maintenance_work_orders
  SET status='completed',
      completed_date=coalesce(completed_date,now()),
      downtime_hours=coalesce(p_downtime_hours,downtime_hours),
      parts_used=CASE WHEN p_parts_used IS NOT NULL THEN NULLIF(trim(p_parts_used),'') ELSE parts_used END,
      cost=p_cost,
      notes=CASE WHEN p_notes IS NOT NULL THEN NULLIF(trim(p_notes),'') ELSE notes END
  WHERE id=p_work_order_id
  RETURNING * INTO v_wo;

  PERFORM private.mizan_write_audit(
    v_wo.project_id, 'WORK_ORDER_EXECUTED', 'maintenance_work_order', v_wo.id, NULL,
    jsonb_build_object(
      'work_order_number',v_wo.work_order_number,
      'assigned_user_id',v_wo.assigned_user_id,
      'downtime_hours',v_wo.downtime_hours,
      'cost',v_wo.cost,
      'parts_used',v_wo.parts_used
    ),
    NULL, 'success'
  );

  RETURN v_wo;
END;
$function$;

-- OBS-02: update only the reviewed project/tenant pair.
UPDATE public.projects
SET status = 'archived'
WHERE id = 'cff3879a-e7f4-4f86-9543-e24cc5ba0e0d'
  AND status = 'active'
  AND tenant_id = '9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0';

DO $obs02_verify$
DECLARE
  v_status text;
  v_tenant uuid;
BEGIN
  SELECT status, tenant_id INTO v_status, v_tenant
  FROM public.projects
  WHERE id = 'cff3879a-e7f4-4f86-9543-e24cc5ba0e0d';

  IF NOT FOUND THEN
    RAISE NOTICE 'OBS-02 project absent in this database; no row archived';
    RETURN;
  END IF;
  IF v_tenant IS DISTINCT FROM '9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0'::uuid
     OR v_status IS DISTINCT FROM 'archived' THEN
    RAISE EXCEPTION 'OBS02_ARCHIVE_FAILED — status is %, tenant is %', v_status, v_tenant;
  END IF;
  RAISE NOTICE 'OBS-02 project archived successfully';
END;
$obs02_verify$;

COMMIT;

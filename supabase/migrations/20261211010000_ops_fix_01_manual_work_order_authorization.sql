BEGIN;

CREATE OR REPLACE FUNCTION public.mizan_create_work_order(
  p_project_id uuid,
  p_description text,
  p_type text DEFAULT 'corrective'::text,
  p_priority text DEFAULT 'medium'::text,
  p_assigned_to text DEFAULT NULL::text,
  p_scheduled_date date DEFAULT NULL::date,
  p_fault_id uuid DEFAULT NULL::uuid,
  p_asset_id uuid DEFAULT NULL::uuid,
  p_well_id uuid DEFAULT NULL::uuid,
  p_pump_id uuid DEFAULT NULL::uuid
)
RETURNS public.maintenance_work_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_wo public.maintenance_work_orders;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;

  IF (
    private.mizan_user_role()='project_manager'
    OR private.mizan_is_platform_admin()
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN_MANUAL' USING ERRCODE='42501';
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

CREATE OR REPLACE FUNCTION public.mizan_create_targeted_work_order(
  p_project_id uuid,
  p_description text,
  p_type text,
  p_priority text,
  p_assigned_to text,
  p_scheduled_date date,
  p_fault_id uuid,
  p_target_kind text,
  p_target_id uuid
)
RETURNS public.maintenance_work_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_order public.maintenance_work_orders;
BEGIN
  IF auth.uid() IS NULL OR (
    private.mizan_user_role()='project_manager'
    OR private.mizan_is_platform_admin()
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_CREATE_FORBIDDEN_MANUAL' USING ERRCODE='42501';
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
    UPDATE public.maintenance_work_orders
    SET tank_id=CASE WHEN p_target_kind='tank' THEN p_target_id END,
        production_meter_id=CASE WHEN p_target_kind='production_meter' THEN p_target_id END
    WHERE id=v_order.id AND project_id=p_project_id
    RETURNING * INTO v_order;
  END IF;

  RETURN v_order;
END;
$function$;

COMMIT;

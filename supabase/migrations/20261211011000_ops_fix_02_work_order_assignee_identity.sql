-- CONSTRAINT: profiles_required_role_per_tenant_uidx enforces one
-- operations_maintenance per tenant. Multi-tech scenarios out of scope.
-- See EVID-OPS-426.

BEGIN;

LOCK TABLE public.maintenance_work_orders IN ACCESS EXCLUSIVE MODE;

DO $block$
DECLARE v_count bigint;
BEGIN
  SELECT count(*) INTO v_count FROM public.maintenance_work_orders;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'ZERO_BACKFILL_BROKEN — count = %', v_count;
  END IF;
END;
$block$;

ALTER TABLE public.maintenance_work_orders
ADD COLUMN assigned_user_id uuid REFERENCES public.profiles(id) ON DELETE RESTRICT;

CREATE INDEX idx_mwo_assigned_user
ON public.maintenance_work_orders(assigned_user_id)
WHERE assigned_user_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(
  p_work_order_id uuid,
  p_assigned_to text,
  p_scheduled_date date DEFAULT NULL::date
)
RETURNS public.maintenance_work_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  RAISE EXCEPTION 'WORK_ORDER_TEXT_ASSIGNMENT_DISABLED' USING ERRCODE='42501';
END;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(
  p_work_order_id uuid,
  p_assigned_user_id uuid,
  p_scheduled_date date DEFAULT NULL::date
)
RETURNS public.maintenance_work_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_wo public.maintenance_work_orders;
  v_assignee public.profiles;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;

  IF (
    private.mizan_user_role()='project_manager'
    OR private.mizan_is_platform_admin()
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'WORK_ORDER_ASSIGN_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  SELECT * INTO v_wo
  FROM public.maintenance_work_orders
  WHERE id=p_work_order_id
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

REVOKE ALL ON FUNCTION public.mizan_assign_work_order(uuid,uuid,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.mizan_assign_work_order(uuid,uuid,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_record_work_order_execution(
  p_work_order_id uuid,
  p_downtime_hours numeric DEFAULT NULL::numeric,
  p_parts_used text DEFAULT NULL::text,
  p_cost numeric DEFAULT 0,
  p_notes text DEFAULT NULL::text
)
RETURNS public.maintenance_work_orders
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_wo public.maintenance_work_orders;
  v_assignee public.profiles;
BEGIN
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
    AND private.mizan_can_access_project(project_id) IS TRUE
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'WORK_ORDER_EXECUTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;

  IF v_wo.assigned_user_id IS NULL THEN
    RAISE EXCEPTION 'WORK_ORDER_MUST_BE_ASSIGNED' USING ERRCODE='42501';
  END IF;

  IF v_wo.assigned_user_id IS DISTINCT FROM auth.uid()
    AND (
      private.mizan_user_role()='project_manager'
      OR private.mizan_is_platform_admin()
    ) IS NOT TRUE THEN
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

COMMIT;

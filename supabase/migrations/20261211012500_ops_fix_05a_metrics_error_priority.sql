BEGIN;

CREATE OR REPLACE FUNCTION private._mizan_operational_metrics(
  p_project_id uuid,
  p_period_start date,
  p_period_end date
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
DECLARE
  v_start timestamptz;
  v_end timestamptz;
  v_storage_delta numeric;
  v_result jsonb;
BEGIN
  -- Preserve the original report error priority before checking allowed roles.
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501';
  END IF;

  IF p_project_id IS NULL OR p_period_start IS NULL OR p_period_end IS NULL THEN
    RAISE EXCEPTION 'REPORT_PARAMETERS_REQUIRED';
  END IF;

  IF p_period_end <= p_period_start THEN
    RAISE EXCEPTION 'REPORT_PERIOD_INVALID';
  END IF;

  IF private.mizan_can_access_project(p_project_id) IS NOT TRUE THEN
    RAISE EXCEPTION 'REPORT_PROJECT_FORBIDDEN';
  END IF;

  IF (
    private.mizan_user_role() IN (
      'operations_maintenance', 'operations_officer', 'central_governance',
      'project_manager', 'tenant_manager', 'data_exception_officer', 'viewer'
    )
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'OPERATIONS_METRICS_FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  v_start := p_period_start::timestamp AT TIME ZONE 'Asia/Aden';
  v_end := p_period_end::timestamp AT TIME ZONE 'Asia/Aden';
  v_storage_delta := private.mizan_tank_storage_delta(p_project_id, v_start, least(v_end,now()));

  SELECT jsonb_build_object(
    'production_m3', coalesce((
      SELECT sum(coalesce(c.production_m3,0)) FROM public.pump_operation_cycles c
      WHERE c.project_id=p_project_id AND c.status='completed' AND c.stopped_at>=v_start AND c.stopped_at<v_end
    ),0),
    'water_balance_has_production', EXISTS (
      SELECT 1 FROM public.pump_operation_cycles c
      WHERE c.project_id=p_project_id AND c.status='completed' AND c.stopped_at>=v_start AND c.stopped_at<v_end
    ),
    'tank_storage_delta_m3', v_storage_delta,
    'tank_storage_adjusted', v_storage_delta IS NOT NULL,
    'open_fault_count', (
      SELECT count(*) FROM public.faults f
      WHERE f.project_id=p_project_id AND f.status NOT IN ('closed','resolved')
    ),
    'open_maintenance_count', (
      SELECT count(*) FROM public.maintenance_work_orders w
      WHERE w.project_id=p_project_id AND w.created_at<v_end AND w.status IN ('open','in_progress','review_required')
    ),
    'open_service_interruption_count', (
      SELECT count(*) FROM public.service_interruptions s
      WHERE s.project_id=p_project_id AND s.status NOT IN ('restored','closed')
    )
  ) INTO v_result;

  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION private._mizan_operational_metrics(uuid,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private._mizan_operational_metrics(uuid,date,date) TO authenticated;

COMMIT;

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
  IF auth.uid() IS NULL OR (
    private.mizan_user_role() IN (
      'operations_maintenance', 'operations_officer', 'central_governance',
      'project_manager', 'tenant_manager', 'data_exception_officer', 'viewer'
    )
  ) IS NOT TRUE
  OR private.mizan_can_access_project(p_project_id) IS NOT TRUE THEN
    RAISE EXCEPTION 'OPERATIONS_METRICS_FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  IF p_project_id IS NULL OR p_period_start IS NULL OR p_period_end IS NULL THEN
    RAISE EXCEPTION 'REPORT_PARAMETERS_REQUIRED';
  END IF;

  IF p_period_end <= p_period_start THEN
    RAISE EXCEPTION 'REPORT_PERIOD_INVALID';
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

CREATE OR REPLACE FUNCTION public.mizan_operations_dashboard(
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
BEGIN
  IF auth.uid() IS NULL OR (
    private.mizan_user_role() IN ('operations_maintenance', 'operations_officer')
  ) IS NOT TRUE THEN
    RAISE EXCEPTION 'OPERATIONS_DASHBOARD_FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  RETURN private._mizan_operational_metrics(p_project_id, p_period_start, p_period_end);
END;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_operational_report(p_project_id uuid, p_period_start date, p_period_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY INVOKER
 SET search_path TO ''
as $function$
declare v_start timestamptz;v_end timestamptz;v_result jsonb;v_storage_delta numeric;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 if p_project_id is null or p_period_start is null or p_period_end is null then raise exception 'REPORT_PARAMETERS_REQUIRED'; end if;
 if p_period_end<=p_period_start then raise exception 'REPORT_PERIOD_INVALID'; end if;
 if not private.mizan_can_access_project(p_project_id) then raise exception 'REPORT_PROJECT_FORBIDDEN'; end if;
 if (
   private.mizan_user_role() in (
     'central_governance','project_manager','tenant_manager','data_exception_officer','viewer'
   )
 ) is not true
 or private.mizan_can_access_project(p_project_id) is not true
 then
   raise exception 'REPORT_ACCESS_FORBIDDEN' using errcode='42501';
 end if;

 v_start:=p_period_start::timestamp at time zone 'Asia/Aden';
 v_end:=p_period_end::timestamp at time zone 'Asia/Aden';
 v_storage_delta:=private.mizan_tank_storage_delta(p_project_id,v_start,least(v_end,now()));
 select jsonb_build_object(
 'project_id',p_project_id,'period_start',p_period_start,'period_end',p_period_end-1,
 'customer_count',(select count(*) from public.customers c where c.project_id=p_project_id),
 'meter_count',(select count(*) from public.meters m where m.project_id=p_project_id),
 'invoice_count',(select count(*) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),
 'invoiced_amount',coalesce((select sum(coalesce(i.grand_total,0)) from public.invoices i where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end),0),
 'period_new_invoiced_amount',coalesce((select sum(i.total_amount) from public.invoices i
   where i.project_id=p_project_id and i.issue_date>=v_start and i.issue_date<v_end and i.status <> 'void'),0),
 'approved_collected_amount',coalesce((select sum(coalesce(p.amount,0)) from public.payments p where p.project_id=p_project_id and p.approval_status='approved' and p.payment_date>=v_start and p.payment_date<v_end),0),
 'current_outstanding_amount',coalesce((select sum(r.balance) from private.mizan_current_receivables(p_project_id) r),0),
 'reading_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end),
 'reading_anomaly_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and coalesce(r.anomaly_flag,false)),
 'accepted_reading_count',(select count(*) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),
 'production_m3',coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0),
 'recorded_consumption_m3',coalesce((select sum(coalesce(r.consumption,0)) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),0),
 'water_balance_gap_m3',
 coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0)
 - coalesce((select sum(coalesce(r.consumption,0)) from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),0),
 'water_balance_has_production',exists(select 1 from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),
 'water_balance_has_consumption',exists(select 1 from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved')),
 'fault_count',(select count(*) from public.faults f where f.project_id=p_project_id and f.reported_at>=v_start and f.reported_at<v_end),
 'open_fault_count',(select count(*) from public.faults f where f.project_id=p_project_id and f.status not in ('closed','resolved')),
 'maintenance_created_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at>=v_start and w.created_at<v_end),
 'maintenance_completed_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),
 'maintenance_closed_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.closed_at>=v_start and w.closed_at<v_end),
 'maintenance_cost',coalesce((select sum(coalesce(w.cost,0)) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),0),
 'maintenance_downtime_hours',coalesce((select sum(coalesce(w.downtime_hours,0)) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),0),
 'open_maintenance_count',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at<v_end and w.status in ('open','in_progress','review_required')),
 'service_interruption_count',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.started_at>=v_start and s.started_at<v_end),
 'coverage_equivalent_person_days',(
   select sum(s.coverage_equivalent_person_days)
   from public.service_interruptions s
   where s.project_id=p_project_id and s.started_at>=v_start and s.started_at<v_end
 ),
 'open_service_interruption_count',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.status not in ('restored','closed')),
 'data_quality',jsonb_build_object('period_is_valid',true,'water_balance_is_comparable',
   exists(select 1 from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end)
   and exists(select 1 from public.meter_readings r where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end and r.quality_review_status in ('not_required','confirmed','accepted','approved'))
   and not exists (
     select (c.stopped_at at time zone 'Asia/Aden')::date
     from public.pump_operation_cycles c
     where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end
     except
     select (r.reading_date at time zone 'Asia/Aden')::date
     from public.meter_readings r
     where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end
       and r.quality_review_status in ('not_required','confirmed','accepted','approved')
   )
   and not exists (
     select (r.reading_date at time zone 'Asia/Aden')::date
     from public.meter_readings r
     where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end
       and r.quality_review_status in ('not_required','confirmed','accepted','approved')
     except
     select (c.stopped_at at time zone 'Asia/Aden')::date
     from public.pump_operation_cycles c
     where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end
   ))
 ) into v_result;
 return v_result || jsonb_build_object(
   'tank_storage_delta_m3',v_storage_delta,
   'tank_storage_adjusted',v_storage_delta is not null,
   'water_balance_adjusted_gap_m3',
     case when (v_result->'data_quality'->>'water_balance_is_comparable')::boolean
       then (v_result->>'water_balance_gap_m3')::numeric-v_storage_delta end
 );
end;$function$;

COMMIT;

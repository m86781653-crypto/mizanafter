-- WP-DEEP-01/02 increment 2: immutable exact-period report snapshots and governed catalogue.
-- Preserve V1 records and the current operational RPC for live consumers.
-- Preserve DEC-RM-10: no additional private EXECUTE grants. New public report
-- entry points explicitly enforce current role/project/permission and projection.
BEGIN;
-- DEC-DEEP-04: field roster eligibility observed at capture, not reconstructed history.
CREATE FUNCTION public.mizan_reporting_meter_coverage(p_project_id uuid,p_period_start date,p_period_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE
    OR (CASE WHEN private.mizan_user_role()='central_governance' THEN
      private.mizan_has_permission('governance.portfolio.read') AND private.mizan_has_permission('governance.control.read')
      ELSE private.mizan_user_role() IN ('project_manager','tenant_manager','data_exception_officer','viewer') AND private.mizan_has_permission('project.read') END) IS NOT TRUE
  THEN RAISE EXCEPTION 'REPORT_ACCESS_FORBIDDEN' USING ERRCODE='42501'; END IF;
  IF p_period_start IS NULL OR p_period_end IS NULL OR NOT pg_catalog.isfinite(p_period_start)
    OR NOT pg_catalog.isfinite(p_period_end) OR p_period_end<=p_period_start
  THEN RAISE EXCEPTION 'REPORT_PERIOD_INVALID' USING ERRCODE='22023'; END IF;
  WITH eligible AS MATERIALIZED (
    SELECT m.id FROM public.meters m
    JOIN public.customers c ON c.id=m.customer_id AND c.project_id=m.project_id
    WHERE m.project_id=p_project_id AND m.status='active'
      AND (m.installation_date IS NULL OR m.installation_date<p_period_end)
  ), observed AS (
    SELECT DISTINCT r.meter_id AS id FROM public.meter_readings r JOIN eligible e ON e.id=r.meter_id
    WHERE r.project_id=p_project_id
      AND r.reading_date>=p_period_start::timestamp AT TIME ZONE 'Asia/Aden'
      AND r.reading_date<p_period_end::timestamp AT TIME ZONE 'Asia/Aden'
      AND r.quality_review_status IN ('not_required','confirmed','accepted','approved')
      AND r.status NOT IN ('void','exception')
  ), counts AS (
    SELECT (SELECT count(*) FROM eligible) AS eligible_count,(SELECT count(*) FROM observed) AS read_count
  )
  SELECT pg_catalog.jsonb_build_object(
    'reading_coverage_percent',CASE WHEN eligible_count>0 THEN 100.0*read_count/eligible_count END,
    'eligible_meter_count',eligible_count,'covered_meter_count',read_count,
    'eligibility_basis','active_roster_at_observation',
    'eligible_meter_ids',coalesce((SELECT pg_catalog.jsonb_agg(e.id ORDER BY e.id) FROM eligible e),'[]'::jsonb),
    'covered_meter_ids',coalesce((SELECT pg_catalog.jsonb_agg(o.id ORDER BY o.id) FROM observed o),'[]'::jsonb))
  INTO v_result FROM counts;
  RETURN CASE WHEN private.mizan_user_role()='central_governance' THEN v_result-'eligible_meter_ids'-'covered_meter_ids' ELSE v_result END;
END;
$function$;
REVOKE ALL ON FUNCTION public.mizan_reporting_meter_coverage(uuid,date,date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_reporting_meter_coverage(uuid,date,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_operational_report(p_project_id uuid, p_period_start date, p_period_end date)
 RETURNS jsonb
 LANGUAGE plpgsql STABLE SECURITY INVOKER
 SET search_path TO ''
AS $function$
declare v_start timestamptz;v_end timestamptz;v_result jsonb;v_storage_delta numeric;
 v_maintenance jsonb;
 v_coverage jsonb;
 v_billed numeric;
 v_input numeric;
 v_nrw numeric;
 v_production_measured boolean;
 v_consumption_measured boolean;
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
 v_maintenance:=public.mizan_maintenance_report(p_project_id,p_period_start,p_period_end);
 v_coverage:=public.mizan_reporting_meter_coverage(p_project_id,p_period_start,p_period_end);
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
 'maintenance_cost',v_maintenance->'total_maintenance_cost',
 'average_resolution_hours',v_maintenance->'average_resolution_hours',
 'in_period_interruption_hours',v_maintenance->'in_period_interruption_hours',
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

 -- Keep the legacy measured gap independent of billed authorized consumption.
 -- Use the same non-void service window as mizan_billed_consumption.
 select case when count(*)=count(i.consumption_m3) then sum(i.consumption_m3) end
 into v_billed from public.invoices i
 where i.project_id=p_project_id and i.status <> 'void'
   and i.billing_period_start>=p_period_start and i.billing_period_end<=p_period_end;

 v_production_measured := (v_result->>'water_balance_has_production')::boolean
   and not exists (select 1 from public.pump_operation_cycles c
     where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start
       and c.stopped_at<v_end and c.production_m3 is null);
 v_consumption_measured := (v_result->>'water_balance_has_consumption')::boolean
   and not exists (select 1 from public.meter_readings r
     where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end
       and r.quality_review_status in ('not_required','confirmed','accepted','approved') and r.consumption is null);
 if v_production_measured and v_storage_delta is not null then
   v_input := (v_result->>'production_m3')::numeric - v_storage_delta;
 end if;
 -- Preserve Wave 4 coverage checks. A billed total must reconcile to the
 -- synchronized consumption observations before a loss can be attributed.
 if v_input>0 and v_consumption_measured
    and (v_result#>>'{data_quality,water_balance_is_comparable}')::boolean
    and v_billed=(v_result->>'recorded_consumption_m3')::numeric then
   v_nrw := v_input - v_billed;
 end if;
 v_result := pg_catalog.jsonb_set(v_result,'{data_quality}',(v_result->'data_quality') || (v_maintenance->'data_quality'));
 return v_result || (v_coverage - 'eligible_meter_ids' - 'covered_meter_ids') || jsonb_build_object(
   'collection_efficiency_percent',CASE WHEN (v_result->>'period_new_invoiced_amount')::numeric>0
     THEN 100*(v_result->>'approved_collected_amount')::numeric/(v_result->>'period_new_invoiced_amount')::numeric END,
   'water_balance_gap_percent',CASE WHEN v_production_measured AND v_consumption_measured
     AND (v_result#>>'{data_quality,water_balance_is_comparable}')::boolean IS TRUE
     AND (v_result->>'production_m3')::numeric>0
     THEN 100*(v_result->>'water_balance_gap_m3')::numeric/(v_result->>'production_m3')::numeric END,
   'consumption_to_production_percent',CASE WHEN v_production_measured AND v_consumption_measured
     AND (v_result#>>'{data_quality,water_balance_is_comparable}')::boolean IS TRUE
     AND (v_result->>'production_m3')::numeric>0
     THEN 100*(v_result->>'recorded_consumption_m3')::numeric/(v_result->>'production_m3')::numeric END,
   'has_production_measurement',v_production_measured,
   'has_consumption_measurement',v_consumption_measured,
   'has_tank_measurement',v_storage_delta is not null,
   'system_input_m3',v_input,
   'billed_consumption_m3',v_billed,
   'nrw_m3',v_nrw,
   'nrw_percent',case when v_input>0 then 100*v_nrw/v_input end,
   'tank_storage_delta_m3',v_storage_delta,
   'tank_storage_adjusted',v_storage_delta is not null,
   'water_balance_adjusted_gap_m3',
     case when (v_result->'data_quality'->>'water_balance_is_comparable')::boolean
       then (v_result->>'water_balance_gap_m3')::numeric-v_storage_delta end
 );
end;$function$;
create or replace function public.mizan_maintenance_report(p_project_id uuid,p_period_start date,p_period_end date)
returns jsonb language plpgsql stable security invoker set search_path=''
as $function$
declare v_start timestamptz;v_end timestamptz;v_result jsonb;
v_cost_data jsonb; v_hours numeric; v_as_of timestamptz:=pg_catalog.now();
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 if p_project_id is null or p_period_start is null or p_period_end is null then raise exception 'REPORT_PERIOD_REQUIRED'; end if;
 if p_period_end<=p_period_start then raise exception 'REPORT_PERIOD_INVALID'; end if;
 if not private.mizan_can_access_project(p_project_id) then raise exception 'REPORT_PROJECT_FORBIDDEN'; end if;
 v_start:=p_period_start::timestamp at time zone 'Asia/Aden';
 v_end:=p_period_end::timestamp at time zone 'Asia/Aden';
 select jsonb_build_object(
   'project_id',p_project_id,'period_start',p_period_start,'period_end',p_period_end-1,
   'work_orders_created',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at>=v_start and w.created_at<v_end),
   'work_orders_completed',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.completed_date>=v_start and w.completed_date<v_end),
   'work_orders_closed',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.closed_at>=v_start and w.closed_at<v_end),
   'work_orders_open_at_end',(select count(*) from public.maintenance_work_orders w where w.project_id=p_project_id and w.created_at<v_end and w.status in ('open','in_progress','review_required')),
   'faults_reported',(select count(*) from public.faults f where f.project_id=p_project_id and f.reported_at>=v_start and f.reported_at<v_end),
   'unplanned_interruptions',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.interruption_class='unplanned' and s.started_at<v_end and coalesce(s.restored_at,now())>=v_start),
   'planned_interruptions',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.interruption_class='planned' and s.started_at<v_end and coalesce(s.restored_at,now())>=v_start),
   'total_downtime_hours',coalesce((select sum(greatest(0,extract(epoch from (coalesce(s.restored_at,now())-s.started_at))/3600.0)) from public.service_interruptions s where s.project_id=p_project_id and s.started_at<v_end and coalesce(s.restored_at,now())>=v_start),0),
   'potentially_affected_production_m3',coalesce((select sum(coalesce(s.potentially_affected_production_m3,0)) from public.service_interruptions s where s.project_id=p_project_id and s.started_at<v_end and coalesce(s.restored_at,now())>=v_start),0),
   'interruptions_needing_review',(select count(*) from public.service_interruptions s where s.project_id=p_project_id and s.started_at<v_end and ((s.restored_at is not null and s.stop_reading_id is not null and s.restart_reading_id is not null and exists(select 1 from public.water_production_readings x join public.water_production_readings y on y.id=s.restart_reading_id where x.id=s.stop_reading_id and y.production_meter_id=x.production_meter_id and y.reading_value<>x.reading_value)) or (s.started_at_source='observed' and nullif(trim(coalesce(s.start_time_reason,'')),'') is null)))
 ) into v_result;
  SELECT pg_catalog.jsonb_build_object(
    'total_maintenance_cost', CASE WHEN count(*) > 0 AND count(w.cost)=count(*) THEN sum(w.cost) END,
    'average_resolution_hours', pg_catalog.round(avg(extract(epoch FROM (w.completed_date-w.created_at))/3600.0)::numeric,2),
    'data_quality',pg_catalog.jsonb_build_object(
      'maintenance_cost_complete',count(*) > 0 AND count(w.cost)=count(*),
      'maintenance_completed_orders',count(*),
      'maintenance_cost_recorded_orders',count(w.cost),
      'maintenance_cost_missing_orders',count(*)-count(w.cost)))
  INTO v_cost_data FROM public.maintenance_work_orders w
  WHERE w.project_id=p_project_id AND w.completed_date>=v_start AND w.completed_date<v_end;
  SELECT coalesce(sum(greatest(0,extract(epoch FROM
    (least(coalesce(s.restored_at,v_as_of),v_end,v_as_of)-greatest(s.started_at,v_start)))/3600.0)),0)
  INTO v_hours FROM public.service_interruptions s
  WHERE s.project_id=p_project_id AND s.started_at<least(v_end,v_as_of)
    AND coalesce(s.restored_at,v_as_of)>v_start;

 -- Preserve the maintenance RPC for operational roles without introducing a new financial projection.
 if (private.mizan_user_role() in ('central_governance','project_manager','tenant_manager','data_exception_officer','viewer')) is not true then
   v_cost_data := v_cost_data || pg_catalog.jsonb_build_object('total_maintenance_cost',NULL);
 end if;
 return v_result || v_cost_data || pg_catalog.jsonb_build_object('in_period_interruption_hours',v_hours);
end;$function$;
-- The same STABLE, RLS-preserving capture serves live reports and closure.
CREATE FUNCTION public.mizan_live_report_snapshot(p_project_id uuid,p_period_start date,p_period_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$
DECLARE
  v_start timestamptz:=p_period_start::timestamp AT TIME ZONE 'Asia/Aden';
  v_end timestamptz:=p_period_end::timestamp AT TIME ZONE 'Asia/Aden';
  v_op jsonb;
  v_maint jsonb;
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE
    OR private.mizan_has_permission('project.read') IS NOT TRUE
    OR (private.mizan_user_role() IN ('project_manager','tenant_manager','data_exception_officer','viewer')) IS NOT TRUE
  THEN RAISE EXCEPTION 'REPORT_ACCESS_FORBIDDEN' USING ERRCODE='42501'; END IF;
  v_op:=public.mizan_operational_report(p_project_id,p_period_start,p_period_end);
  v_maint:=public.mizan_maintenance_report(p_project_id,p_period_start,p_period_end);
  SELECT pg_catalog.jsonb_build_object(
    'identity',pg_catalog.jsonb_build_object('project_id',p.id,'project_name',p.name_ar,'district',d.name_ar,'district_id',p.district_id,'design_capacity_m3_day',p.design_capacity),
    'operation',v_op,
    'maintenance',v_maint,
    'coverage_cohort',public.mizan_reporting_meter_coverage(p_project_id,p_period_start,p_period_end),
    'details',pg_catalog.jsonb_build_object(
      'customers',v_op->'customer_count','meters',v_op->'meter_count','readingCount',v_op->'reading_count','faultCount',v_op->'fault_count',
      'wellCount',(SELECT count(*) FROM public.wells w WHERE w.project_id=p_project_id),
      'pumpCount',(SELECT count(*) FROM public.pumps x WHERE x.project_id=p_project_id),
      'assetCount',(SELECT count(*) FROM public.assets a WHERE a.project_id=p_project_id),
      'invoices',coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.invoice_number,x.issue_date) FROM
        (SELECT i.invoice_number,i.total_amount,i.grand_total,i.amount_paid,i.balance,i.status,i.issue_date FROM public.invoices i
         WHERE i.project_id=p_project_id AND i.issue_date>=v_start AND i.issue_date<v_end) x),'[]'::jsonb),
      'faults',coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.fault_number,x.reported_at) FROM
        (SELECT f.fault_number,f.fault_type,f.severity,f.status,f.reported_at FROM public.faults f
         WHERE f.project_id=p_project_id AND f.reported_at>=v_start AND f.reported_at<v_end) x),'[]'::jsonb),
      'workOrders',coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.work_order_number) FROM
        (SELECT w.work_order_number,w.type,w.priority,w.status,w.assigned_to,w.scheduled_date,w.completed_date,w.closed_at,w.created_at
         FROM public.maintenance_work_orders w WHERE w.project_id=p_project_id AND
          ((w.created_at>=v_start AND w.created_at<v_end) OR (w.completed_date>=v_start AND w.completed_date<v_end)
           OR (w.closed_at>=v_start AND w.closed_at<v_end))) x),'[]'::jsonb),
      'assets',coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.asset_code,x.name_ar) FROM
        (SELECT a.asset_code,a.name_ar,a.category,a.status,a.purchase_cost FROM public.assets a WHERE a.project_id=p_project_id) x),'[]'::jsonb),
      'interruptions',coalesce((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.started_at DESC,x.interruption_number) FROM
        (SELECT s.interruption_number,s.interruption_type,s.severity,s.status,s.started_at,s.affected_subscribers,
          s.potentially_affected_production_m3,s.coverage_equivalent_person_days FROM public.service_interruptions s
         WHERE s.project_id=p_project_id AND s.started_at<v_end AND (s.restored_at IS NULL OR s.restored_at>=v_start)) x),'[]'::jsonb)),
    'supervisory',pg_catalog.jsonb_build_object(
      'assets',pg_catalog.jsonb_build_array(
        (SELECT pg_catalog.jsonb_build_object('active',count(*) FILTER (WHERE w.status IN ('active','operational')),
          'down',count(*) FILTER (WHERE w.status IN ('maintenance','broken','inactive','down')),'total',count(*)) FROM public.wells w WHERE w.project_id=p_project_id),
        (SELECT pg_catalog.jsonb_build_object('active',count(*) FILTER (WHERE a.status IN ('active','operational','running')),
          'down',count(*) FILTER (WHERE a.status IN ('maintenance','broken','inactive','down')),'total',count(*)) FROM public.pumps a WHERE a.project_id=p_project_id),
        (SELECT pg_catalog.jsonb_build_object('active',count(*) FILTER (WHERE a.status IN ('active','operational')),
          'down',count(*) FILTER (WHERE a.status IN ('maintenance','broken','inactive','down')),'total',count(*)) FROM public.tanks a WHERE a.project_id=p_project_id)),
      'mttr_hours',(SELECT avg(w.downtime_hours) FROM public.maintenance_work_orders w WHERE w.project_id=p_project_id
        AND w.type='corrective' AND w.completed_date>=v_start AND w.completed_date<v_end)))
  INTO v_result FROM public.projects p LEFT JOIN public.districts d ON d.id=p.district_id WHERE p.id=p_project_id;
  IF v_result IS NULL THEN RAISE EXCEPTION 'REPORT_PROJECT_FORBIDDEN'; END IF;
  RETURN v_result;
END;
$function$;
REVOKE ALL ON FUNCTION public.mizan_live_report_snapshot(uuid,date,date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_live_report_snapshot(uuid,date,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  actor uuid := auth.uid();
  previous private.mizan_project_period_closures%ROWTYPE;
  closure private.mizan_project_period_closures%ROWTYPE;
  starts_at timestamptz;
  ends_at timestamptz;
  observed_at timestamptz;
  result jsonb;
  continuing jsonb;
BEGIN
  PERFORM private.mizan_authorize_period_close(p_project_id);
  IF p_period_start IS NULL OR p_period_end IS NULL OR NOT isfinite(p_period_start)
    OR NOT isfinite(p_period_end) OR p_period_end <= p_period_start
  THEN RAISE EXCEPTION 'PERIOD_RANGE_INVALID' USING ERRCODE = '22023'; END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('mizan.period-closure:' || p_project_id::text, 0));
  SELECT * INTO closure FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id AND period_start = p_period_start AND period_end = p_period_end;
  IF FOUND THEN RETURN to_jsonb(closure); END IF;

  SELECT * INTO previous FROM private.mizan_project_period_closures
  WHERE project_id = p_project_id ORDER BY period_end DESC LIMIT 1;
  IF previous.id IS NOT NULL AND p_period_start < previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_OVERLAP' USING ERRCODE = '22023';
  END IF;
  IF previous.id IS NOT NULL AND p_period_start > previous.period_end THEN
    RAISE EXCEPTION 'PERIOD_GAP' USING ERRCODE = '22023';
  END IF;

  starts_at := p_period_start::timestamp AT TIME ZONE 'Asia/Aden';
  ends_at := p_period_end::timestamp AT TIME ZONE 'Asia/Aden';
  IF ends_at > clock_timestamp() THEN
    RAISE EXCEPTION 'PERIOD_NOT_ENDED' USING ERRCODE = '22023';
  END IF;

  -- Authorization, project lock, idempotent lookup and range checks precede
  -- this guard. The shared billing lock prevents a concurrent late write.
  PERFORM private.mizan_guard_pending_readings(p_project_id,p_period_start,p_period_end);

  -- One statement observes all sources under the same MVCC snapshot. Flows
  -- use the business-date window; continuing state is observed at closure.
  -- DDD: the ledger owns the amount. The invoice ID is provenance only.
  WITH ledger_balances AS (
    SELECT r.customer_id, ref.id AS source_invoice_id, r.balance
    FROM private.mizan_current_receivables(p_project_id) r
    CROSS JOIN LATERAL (
      SELECT i.id FROM public.invoices i
      WHERE i.project_id = p_project_id AND i.customer_id = r.customer_id
        AND i.status IS DISTINCT FROM 'void'
      ORDER BY i.issue_date DESC NULLS LAST, i.created_at DESC NULLS LAST, i.id DESC
      LIMIT 1
    ) ref
    WHERE r.balance > 0
  )
  SELECT clock_timestamp(), jsonb_build_object(
    'starts_at', starts_at, 'ends_at', ends_at,
    'production_m3', (SELECT sum(c.production_m3) FROM public.pump_operation_cycles c
      WHERE c.project_id = p_project_id AND c.status = 'completed' AND c.stopped_at >= starts_at AND c.stopped_at < ends_at),
    'recorded_consumption_m3', (SELECT sum(r.consumption) FROM public.meter_readings r
      WHERE r.project_id = p_project_id AND r.reading_date >= starts_at AND r.reading_date < ends_at
        AND r.quality_review_status IN ('not_required','confirmed','accepted','approved')),
    'invoice_count', (SELECT count(*) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'invoiced_amount', (SELECT coalesce(sum(i.grand_total), 0) FROM public.invoices i WHERE i.project_id = p_project_id
      AND i.issue_date >= starts_at AND i.issue_date < ends_at),
    'approved_collected_amount', (SELECT coalesce(sum(p.amount), 0) FROM public.payments p WHERE p.project_id = p_project_id
      AND p.approval_status = 'approved' AND p.payment_date >= starts_at AND p.payment_date < ends_at),
    -- Current at capture is recorded for replay. The getter recomputes live debt.
    'period_end_receivables', private.mizan_period_end_receivables(p_project_id,p_period_end),
    'closure_observed_receivables', (SELECT coalesce(sum(i.balance), 0) FROM ledger_balances i),
    'current_outstanding_receivables', (SELECT coalesce(sum(i.balance), 0) FROM ledger_balances i),
    'outstanding_amount', (SELECT coalesce(sum(i.balance), 0) FROM ledger_balances i),
    'fault_count', (SELECT count(*) FROM public.faults f WHERE f.project_id = p_project_id
      AND f.reported_at >= starts_at AND f.reported_at < ends_at),
    'service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.started_at >= starts_at AND s.started_at < ends_at),
    'open_service_interruption_count', (SELECT count(*) FROM public.service_interruptions s WHERE s.project_id = p_project_id
      AND s.status NOT IN ('restored','closed')),
    'maintenance_created_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.created_at >= starts_at AND w.created_at < ends_at),
    'maintenance_closed_count', (SELECT count(*) FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id
      AND w.closed_at >= starts_at AND w.closed_at < ends_at),
    'report_snapshot', public.mizan_live_report_snapshot(p_project_id,p_period_start,p_period_end)
  ), jsonb_build_object(
    'work_orders', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_work_order_id',w.id,'status',w.status,'fault_id',w.fault_id) ORDER BY w.id)
      FROM public.maintenance_work_orders w WHERE w.project_id = p_project_id AND w.status NOT IN ('closed','cancelled')), '[]'::jsonb),
    'interruptions', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_interruption_id',s.id,'status',s.status,'started_at',s.started_at) ORDER BY s.id)
      FROM public.service_interruptions s WHERE s.project_id = p_project_id AND s.status NOT IN ('restored','closed')), '[]'::jsonb),
    'pump_cycles', COALESCE((SELECT jsonb_agg(jsonb_build_object('source_cycle_id',c.id,'pump_id',c.pump_id,
        'start_reading_id',r.id,'start_reading',r.reading_value,'started_at',c.started_at) ORDER BY c.id)
      FROM public.pump_operation_cycles c JOIN public.water_production_readings r ON r.id = c.start_reading_id AND r.project_id = c.project_id
      WHERE c.project_id = p_project_id AND c.status = 'running'), '[]'::jsonb),
    'receivables', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.customer_id) FROM ledger_balances i), '[]'::jsonb)
  ) INTO observed_at, result, continuing;

  INSERT INTO private.mizan_project_period_closures (
    project_id, period_start, period_end, closed_at, closed_by, previous_closure_id, opening_source, closing_result, carry_forward, snapshot_version
  ) VALUES (
    p_project_id, p_period_start, p_period_end, observed_at, actor, previous.id,
    CASE WHEN previous.id IS NULL THEN jsonb_build_object('kind','initial_project_period','project_id',p_project_id,'period_start',p_period_start)
      ELSE jsonb_build_object('kind','previous_closure','previous_closure_id',previous.id) END,
    result, continuing, 2
  ) RETURNING * INTO closure;

  PERFORM private.mizan_write_audit(p_project_id, 'PROJECT_PERIOD_CLOSED', 'mizan_project_period_closures', closure.id,
    NULL, jsonb_build_object('period_start',p_period_start,'period_end',p_period_end,'previous_closure_id',previous.id), NULL, 'success');
  RETURN to_jsonb(closure);
END;
$function$;
CREATE OR REPLACE FUNCTION public.mizan_get_project_period_closure(p_project_id uuid, p_period_start date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  closure private.mizan_project_period_closures%ROWTYPE;
  previous private.mizan_project_period_closures%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE
    OR private.mizan_has_permission('project.read') IS NOT TRUE
  THEN RAISE EXCEPTION 'PERIOD_READ_FORBIDDEN' USING ERRCODE = '42501'; END IF;

  SELECT * INTO closure FROM private.mizan_project_period_closures
    WHERE project_id = p_project_id AND period_start = p_period_start;
  SELECT * INTO previous FROM private.mizan_project_period_closures
    WHERE project_id = p_project_id AND period_end = p_period_start;

  RETURN jsonb_build_object(
    'period_end_receivables', closure.closing_result->'period_end_receivables',
    'closure_observed_receivables', coalesce(closure.closing_result->'closure_observed_receivables',
                                            closure.closing_result->'outstanding_amount'),
    'current_outstanding_receivables', CASE WHEN private.mizan_user_role() IN
      ('project_manager','tenant_manager','central_governance','data_exception_officer','viewer')
      THEN (SELECT coalesce(sum(r.balance),0) FROM private.mizan_current_receivables(p_project_id) r) END,
    'closure', CASE WHEN closure.id IS NOT NULL THEN
      CASE WHEN private.mizan_user_role() IN ('project_manager','tenant_manager','data_exception_officer','viewer')
        THEN to_jsonb(closure)
        ELSE pg_catalog.jsonb_set(to_jsonb(closure),'{closing_result}',closure.closing_result-'report_snapshot') END
      END,
    'opening', CASE WHEN previous.id IS NOT NULL THEN jsonb_build_object(
      'previous_closure_id', previous.id, 'period_start', p_period_start, 'state', previous.carry_forward) END
  );
END;
$function$;
CREATE FUNCTION public.mizan_get_certified_report(p_project_id uuid,p_period_start date,p_period_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_role text:=private.mizan_user_role();
  v_closure private.mizan_project_period_closures%ROWTYPE;
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE OR
    (CASE WHEN v_role='central_governance' THEN
       private.mizan_has_permission('governance.portfolio.read') AND private.mizan_has_permission('governance.control.read')
     ELSE v_role IN ('project_manager','tenant_manager','data_exception_officer','viewer') AND private.mizan_has_permission('project.read') END) IS NOT TRUE
  THEN RAISE EXCEPTION 'REPORT_ACCESS_FORBIDDEN' USING ERRCODE='42501'; END IF;
  IF p_period_start IS NULL OR p_period_end IS NULL OR NOT pg_catalog.isfinite(p_period_start)
    OR NOT pg_catalog.isfinite(p_period_end) OR p_period_end<=p_period_start
  THEN RAISE EXCEPTION 'REPORT_PERIOD_INVALID' USING ERRCODE='22023'; END IF;
  SELECT * INTO v_closure FROM private.mizan_project_period_closures c
  WHERE c.project_id=p_project_id AND c.period_start=p_period_start AND c.period_end=p_period_end;
  IF NOT FOUND THEN RETURN NULL; END IF;
  IF v_closure.snapshot_version=2 AND pg_catalog.jsonb_typeof(v_closure.closing_result->'report_snapshot')='object' THEN
    v_result:=v_closure.closing_result->'report_snapshot';
  ELSIF v_closure.snapshot_version=1 THEN
    v_result:=pg_catalog.jsonb_build_object(
      'operation',(v_closure.closing_result - 'report_snapshot') || pg_catalog.jsonb_build_object(
        'current_outstanding_amount',coalesce(v_closure.closing_result->'closure_observed_receivables',v_closure.closing_result->'outstanding_amount'),
        'has_production_measurement',NULL,'nrw_m3',NULL,'nrw_percent',NULL),
      'maintenance',NULL,'identity',NULL,'details',NULL,'supervisory',NULL,'coverage_cohort',NULL);
  ELSE
    RAISE EXCEPTION 'REPORT_SNAPSHOT_VERSION_UNSUPPORTED' USING ERRCODE='55000';
  END IF;
  IF v_role='central_governance' THEN
    v_result:=v_result-'details'-'coverage_cohort'-'maintenance';
  END IF;
  RETURN pg_catalog.jsonb_build_object(
    'project_id',p_project_id,'report_source',CASE WHEN v_closure.snapshot_version=2 THEN 'closed' ELSE 'closed_legacy' END,
    'closure_id',v_closure.id,'snapshot_version',v_closure.snapshot_version,'observed_at',v_closure.closed_at,
    'period_start',v_closure.period_start,'period_end_exclusive',v_closure.period_end,'timezone',v_closure.timezone,
    'report_snapshot',v_result);
END;
$function$;
REVOKE ALL ON FUNCTION public.mizan_get_certified_report(uuid,date,date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_get_certified_report(uuid,date,date) TO authenticated;

CREATE FUNCTION public.mizan_governed_report(p_project_id uuid,p_period_start date,p_period_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$
DECLARE v_closed jsonb;
BEGIN
  IF (private.mizan_user_role() IN ('project_manager','tenant_manager','data_exception_officer','viewer')) IS NOT TRUE
  THEN RAISE EXCEPTION 'REPORT_ACCESS_FORBIDDEN' USING ERRCODE='42501'; END IF;
  v_closed:=public.mizan_get_certified_report(p_project_id,p_period_start,p_period_end);
  IF v_closed IS NOT NULL THEN RETURN v_closed; END IF;
  RETURN pg_catalog.jsonb_build_object('project_id',p_project_id,'report_source','live','closure_id',NULL,'snapshot_version',NULL,
    'observed_at',pg_catalog.statement_timestamp(),'period_start',p_period_start,'period_end_exclusive',p_period_end,'timezone','Asia/Aden',
    'report_snapshot',public.mizan_live_report_snapshot(p_project_id,p_period_start,p_period_end));
END;
$function$;
REVOKE ALL ON FUNCTION public.mizan_governed_report(uuid,date,date) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_governed_report(uuid,date,date) TO authenticated;

CREATE FUNCTION public.mizan_list_reporting_cycles(p_project_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_result jsonb; v_role text:=private.mizan_user_role();
BEGIN
  IF auth.uid() IS NULL OR private.mizan_can_access_project(p_project_id) IS NOT TRUE OR
    (CASE WHEN v_role='central_governance' THEN
       private.mizan_has_permission('governance.portfolio.read') AND private.mizan_has_permission('governance.control.read')
     ELSE v_role IN ('project_manager','tenant_manager','data_exception_officer','viewer') AND private.mizan_has_permission('project.read') END) IS NOT TRUE
  THEN RAISE EXCEPTION 'REPORT_ACCESS_FORBIDDEN' USING ERRCODE='42501'; END IF;
  SELECT coalesce(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'closure_id',c.id,'period_start',c.period_start,'period_end_exclusive',c.period_end,
    'snapshot_version',c.snapshot_version,
    'production_m3',CASE WHEN c.snapshot_version=2 THEN
       CASE WHEN (c.closing_result#>>'{report_snapshot,operation,water_balance_has_production}')::boolean IS TRUE
         THEN c.closing_result#>'{report_snapshot,operation,production_m3}' END
       WHEN c.snapshot_version=1 THEN c.closing_result->'production_m3' END,
    'recorded_consumption_m3',CASE WHEN c.snapshot_version=2 THEN
       CASE WHEN (c.closing_result#>>'{report_snapshot,operation,water_balance_has_consumption}')::boolean IS TRUE
         THEN c.closing_result#>'{report_snapshot,operation,recorded_consumption_m3}' END
       WHEN c.snapshot_version=1 THEN c.closing_result->'recorded_consumption_m3' END,
    'water_balance_adjusted_gap_m3',CASE WHEN c.snapshot_version=2 THEN c.closing_result#>'{report_snapshot,operation,water_balance_adjusted_gap_m3}' END,
    'tank_storage_delta_m3',CASE WHEN c.snapshot_version=2 THEN c.closing_result#>'{report_snapshot,operation,tank_storage_delta_m3}' END,
    'water_balance_is_comparable',CASE WHEN c.snapshot_version=2 THEN c.closing_result#>'{report_snapshot,operation,data_quality,water_balance_is_comparable}' END
  ) ORDER BY c.period_start DESC),'[]'::jsonb)
  INTO v_result FROM private.mizan_project_period_closures c WHERE c.project_id=p_project_id;
  RETURN v_result;
END;
$function$;
REVOKE ALL ON FUNCTION public.mizan_list_reporting_cycles(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.mizan_list_reporting_cycles(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.mizan_central_supervisory_report(p_period_start date, p_period_end date, p_project_id uuid DEFAULT NULL::uuid, p_district_id uuid DEFAULT NULL::uuid)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_start timestamptz := p_period_start::timestamp at time zone 'Asia/Aden';
  v_end timestamptz := p_period_end::timestamp at time zone 'Asia/Aden';
  v_parent uuid := private.mizan_user_tenant_id();
begin
  if auth.uid() is null or private.mizan_user_role() is distinct from 'central_governance'
    or not exists (select 1 from public.tenants t where t.id=v_parent and t.status='active' and t.tenant_type='main_tenant')
  then raise exception 'SUPERVISORY_REPORT_FORBIDDEN' using errcode='42501'; end if;
  if p_period_start is null or p_period_end is null or not isfinite(p_period_start)
    or not isfinite(p_period_end) or p_period_end <= p_period_start
  then raise exception 'REPORT_PERIOD_INVALID' using errcode='22023'; end if;

  -- Materialize the authorized rows once. The SETOF contract remains one
  -- row per project. No unscoped totals and no summary row for empty scopes.
  return query
  with authorized_projects as materialized (
  select p.id,p.name_ar,p.district_id,d.name_ar as district_name,p.design_capacity
  from public.projects p
  join public.tenants t on t.id=p.tenant_id
  left join public.districts d on d.id=p.district_id
  where t.parent_tenant_id=v_parent and t.tenant_type='sub_tenant' and t.status='active' and p.status='active'
    and (p_project_id is null or p_project_id=p.id) and (p_district_id is null or p_district_id=p.district_id)
  ), projects as materialized (
  select CASE WHEN frozen.snapshot IS NOT NULL THEN pg_catalog.jsonb_build_object(
    'project_id',p.id,
    'project_name',coalesce(frozen.snapshot#>>'{report_snapshot,identity,project_name}',p.name_ar),
    'district',frozen.snapshot#>'{report_snapshot,identity,district}',
    'district_id',frozen.snapshot#>'{report_snapshot,identity,district_id}',
    'design_capacity_m3_day',frozen.snapshot#>'{report_snapshot,identity,design_capacity_m3_day}',
    'days',p_period_end-p_period_start,
    'operation',frozen.snapshot#>'{report_snapshot,operation}',
    'assets',coalesce(nullif(frozen.snapshot#>'{report_snapshot,supervisory,assets}','null'::jsonb),'[{"active":null,"down":null,"total":null},{"active":null,"down":null,"total":null},{"active":null,"down":null,"total":null}]'::jsonb),
    'mttr_hours',frozen.snapshot#>'{report_snapshot,supervisory,mttr_hours}',
    'period_closed',true,'report_source',frozen.snapshot->'report_source',
    'closure_id',frozen.snapshot->'closure_id','snapshot_version',frozen.snapshot->'snapshot_version',
    'observed_at',frozen.snapshot->'observed_at'
  ) ELSE jsonb_build_object(
    'project_id', p.id, 'project_name', p.name_ar, 'district', p.district_name, 'district_id', p.district_id,
    'design_capacity_m3_day', p.design_capacity, 'days', p_period_end-p_period_start,
    'operation', public.mizan_operational_report(p.id,p_period_start,p_period_end),
    'assets', jsonb_build_array(
      (select jsonb_build_object('active',count(*) filter (where w.status in ('active','operational')),
        'down',count(*) filter (where w.status in ('maintenance','broken','inactive','down')), 'total',count(*))
        from public.wells w where w.project_id=p.id),
      (select jsonb_build_object('active',count(*) filter (where a.status in ('active','operational','running')),
        'down',count(*) filter (where a.status in ('maintenance','broken','inactive','down')), 'total',count(*))
        from public.pumps a where a.project_id=p.id),
      (select jsonb_build_object('active',count(*) filter (where a.status in ('active','operational')),
        'down',count(*) filter (where a.status in ('maintenance','broken','inactive','down')), 'total',count(*))
        from public.tanks a where a.project_id=p.id)
    ),
    'mttr_hours', (select avg(w.downtime_hours) from public.maintenance_work_orders w
      where w.project_id=p.id and w.type='corrective' and w.completed_date>=v_start and w.completed_date<v_end),
    'period_closed',false,'report_source','live','closure_id',NULL,'snapshot_version',NULL,'observed_at',pg_catalog.statement_timestamp()
  ) END as detail
  from authorized_projects p
  CROSS JOIN LATERAL (SELECT public.mizan_get_certified_report(p.id,p_period_start,p_period_end) AS snapshot OFFSET 0) frozen
  ), values_by_project as (
    select detail, detail->'operation' as op from projects
  ), totals as (
    select count(*) as project_count, count(op->>'nrw_m3') as nrw_project_count,
      case when count(*)=count(op->>'production_m3') AND bool_and((op->>'has_production_measurement')::boolean IS TRUE)
        then sum((op->>'production_m3')::numeric) end as production_m3,
      case when count(op->>'billed_consumption_m3')=count(*)
        then sum((op->>'billed_consumption_m3')::numeric) end as billed_consumption_m3,
      case when count(op->>'system_input_m3')=count(*)
        then sum((op->>'system_input_m3')::numeric) end as system_input_m3,
      case when count(op->>'nrw_m3')=count(*) then sum((op->>'nrw_m3')::numeric) end as nrw_m3,
      case when count(*)=count(op->>'period_new_invoiced_amount') then sum((op->>'period_new_invoiced_amount')::numeric) end as period_new_invoiced_amount,
      case when count(*)=count(op->>'approved_collected_amount') then sum((op->>'approved_collected_amount')::numeric) end as approved_collected_amount,
      case when count(*)=count(op->>'current_outstanding_amount') then sum((op->>'current_outstanding_amount')::numeric) end as current_outstanding_amount,
      case when count(*)=count(op->>'open_maintenance_count') then sum((op->>'open_maintenance_count')::bigint) end as open_maintenance_count,
      case when count(*)=count(op->>'open_service_interruption_count') then sum((op->>'open_service_interruption_count')::bigint) end as open_service_interruption_count
    from values_by_project
  )
  select v.detail || jsonb_build_object(
    'capacity_utilization_percent',CASE WHEN (v.detail#>>'{operation,water_balance_has_production}')::boolean IS TRUE AND (v.detail->>'design_capacity_m3_day')::numeric>0 AND (v.detail->>'days')::integer>0 THEN 100*(v.detail#>>'{operation,production_m3}')::numeric/((v.detail->>'design_capacity_m3_day')::numeric*(v.detail->>'days')::integer) END,
    'billed_consumption_m3', v.op->'billed_consumption_m3',
    'portfolio_summary', to_jsonb(t) || jsonb_build_object(
      'nrw_percent',case when t.system_input_m3>0 then 100*t.nrw_m3/t.system_input_m3 end,
      'collection_efficiency_percent',case when t.period_new_invoiced_amount>0
        then 100*t.approved_collected_amount/t.period_new_invoiced_amount end
    ))
  from values_by_project v cross join totals t
  order by v.detail->>'project_name', (v.detail->>'project_id')::uuid;
end;
$function$;
COMMIT;

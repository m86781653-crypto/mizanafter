-- Stage 11B: reduce repeated invoker/RLS scans without changing authorization or report semantics.
-- Reference: MIZAN_Master_Product_Reference_v1.0.md:196-203; contract P1-09.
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
 v_reading_count bigint;
 v_anomaly_count bigint;
 v_accepted_count bigint;
 v_recorded_consumption numeric;
 v_missing_consumption boolean;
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
 -- Reuse one RLS-governed scan for the repeated reading-window aggregates.
 -- Keep accepted-state, null and period-boundary semantics unchanged.
 select count(*),
   count(*) filter (where coalesce(r.anomaly_flag,false)),
   count(*) filter (where r.quality_review_status in ('not_required','confirmed','accepted','approved')),
   coalesce(sum(coalesce(r.consumption,0)) filter (where r.quality_review_status in ('not_required','confirmed','accepted','approved')),0),
   coalesce(bool_or(r.consumption is null) filter (where r.quality_review_status in ('not_required','confirmed','accepted','approved')),false)
 into v_reading_count,v_anomaly_count,v_accepted_count,v_recorded_consumption,v_missing_consumption
 from public.meter_readings r
 where r.project_id=p_project_id and r.reading_date>=v_start and r.reading_date<v_end;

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
 'reading_count',v_reading_count,
 'reading_anomaly_count',v_anomaly_count,
 'accepted_reading_count',v_accepted_count,
 'production_m3',coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0),
 'recorded_consumption_m3',v_recorded_consumption,
 'water_balance_gap_m3',
 coalesce((select sum(coalesce(c.production_m3,0)) from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),0)
 - v_recorded_consumption,
 'water_balance_has_production',exists(select 1 from public.pump_operation_cycles c where c.project_id=p_project_id and c.status='completed' and c.stopped_at>=v_start and c.stopped_at<v_end),
 'water_balance_has_consumption',(v_accepted_count>0),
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
   and (v_accepted_count>0)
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
   and not v_missing_consumption;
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

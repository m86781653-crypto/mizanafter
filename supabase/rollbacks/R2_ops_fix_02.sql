/*
DATA LOSS WARNING — DO NOT RUN AUTOMATICALLY

R2: Emergency rollback of OPS-FIX-02.
Source: EVID-OPS-425-C/D (verbatim).

This rollback removes the UUID-based assignee relationship.
Restores original text-based assignment and execution authorization.

Required before manual activation:
- Explicit owner approval.
- Stop affected application write paths.
- Preserve and verify assigned_user_id relationships.
- Coordinate frontend rollback.
- Assess dependencies on the new UUID function and column.

Do not use CASCADE. Do not edit migration history manually.

BEGIN;

LOCK TABLE public.maintenance_work_orders IN ACCESS EXCLUSIVE MODE;

DROP FUNCTION IF EXISTS public.mizan_assign_work_order(uuid, uuid, date);

CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_to text, p_scheduled_date date DEFAULT NULL::date)
 RETURNS maintenance_work_orders LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare v_wo public.maintenance_work_orders; v_role text;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  v_role := private.mizan_user_role();
  if not (v_role = 'project_manager' or private.mizan_is_platform_admin()) then raise exception 'WORK_ORDER_ASSIGN_FORBIDDEN'; end if;
  if nullif(trim(coalesce(p_assigned_to,'')), '') is null then raise exception 'ASSIGNEE_NAME_REQUIRED'; end if;
  select * into v_wo from public.maintenance_work_orders where id=p_work_order_id for update;
  if v_wo.id is null then raise exception 'WORK_ORDER_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_wo.project_id) then raise exception 'WORK_ORDER_PROJECT_FORBIDDEN'; end if;
  if v_wo.status in ('completed','closed','cancelled') then raise exception 'WORK_ORDER_ALREADY_CLOSED'; end if;
  update public.maintenance_work_orders
  set assigned_to=trim(p_assigned_to), scheduled_date=coalesce(p_scheduled_date,scheduled_date),
      status=case when status='open' then 'in_progress' else status end
  where id=p_work_order_id returning * into v_wo;
  perform private.mizan_write_audit(
    v_wo.project_id,'WORK_ORDER_ASSIGNED','maintenance_work_order',v_wo.id,null,
    jsonb_build_object('work_order_number',v_wo.work_order_number,'assigned_to',v_wo.assigned_to,'scheduled_date',v_wo.scheduled_date),
    null,'success'
  );
  return v_wo;
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_record_work_order_execution(p_work_order_id uuid, p_downtime_hours numeric DEFAULT NULL::numeric, p_parts_used text DEFAULT NULL::text, p_cost numeric DEFAULT 0, p_notes text DEFAULT NULL::text)
 RETURNS maintenance_work_orders LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare v_wo public.maintenance_work_orders;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'WORK_ORDER_EXECUTION_FORBIDDEN'; end if;
  if p_downtime_hours is not null and p_downtime_hours < 0 then raise exception 'INVALID_DOWNTIME_HOURS'; end if;
  if p_cost is null or p_cost < 0 then raise exception 'INVALID_MAINTENANCE_COST'; end if;
  select * into v_wo from public.maintenance_work_orders where id=p_work_order_id for update;
  if v_wo.id is null then raise exception 'WORK_ORDER_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_wo.project_id) then raise exception 'WORK_ORDER_PROJECT_FORBIDDEN'; end if;
  if v_wo.status <> 'in_progress' then raise exception 'WORK_ORDER_MUST_BE_IN_PROGRESS'; end if;
  if nullif(trim(coalesce(v_wo.assigned_to,'')),'') is null then raise exception 'WORK_ORDER_MUST_BE_ASSIGNED'; end if;
  update public.maintenance_work_orders
  set status='completed', completed_date=coalesce(completed_date,now()), downtime_hours=coalesce(p_downtime_hours,downtime_hours),
      parts_used=case when p_parts_used is not null then nullif(trim(p_parts_used),'') else parts_used end,
      cost=p_cost, notes=case when p_notes is not null then nullif(trim(p_notes),'') else notes end
  where id=p_work_order_id returning * into v_wo;
  perform private.mizan_write_audit(
    v_wo.project_id,'WORK_ORDER_EXECUTED','maintenance_work_order',v_wo.id,null,
    jsonb_build_object('work_order_number',v_wo.work_order_number,'downtime_hours',v_wo.downtime_hours,'cost',v_wo.cost,'parts_used',v_wo.parts_used),
    null,'success'
  );
  return v_wo;
end;
$function$;

DROP INDEX IF EXISTS public.idx_mwo_assigned_user;
ALTER TABLE public.maintenance_work_orders DROP COLUMN IF EXISTS assigned_user_id;
COMMIT;
*/

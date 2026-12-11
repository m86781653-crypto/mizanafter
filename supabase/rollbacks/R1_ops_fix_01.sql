-- R1: Emergency rollback of OPS-FIX-01.
-- Source: EVID-OPS-425-A/B (verbatim).
-- WARNING: Restores the previous manual creation authorization gap.
-- Owner approval required before execution.

BEGIN;

CREATE OR REPLACE FUNCTION public.mizan_create_work_order(p_project_id uuid, p_description text, p_type text DEFAULT 'corrective'::text, p_priority text DEFAULT 'medium'::text, p_assigned_to text DEFAULT NULL::text, p_scheduled_date date DEFAULT NULL::date, p_fault_id uuid DEFAULT NULL::uuid, p_asset_id uuid DEFAULT NULL::uuid, p_well_id uuid DEFAULT NULL::uuid, p_pump_id uuid DEFAULT NULL::uuid)
 RETURNS maintenance_work_orders LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare v_wo public.maintenance_work_orders;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if nullif(trim(coalesce(p_description,'')),'') is null then raise exception 'WORK_ORDER_DESCRIPTION_REQUIRED'; end if;
  if p_type not in ('corrective','preventive','inspection','emergency') then raise exception 'INVALID_WORK_ORDER_TYPE'; end if;
  if p_priority not in ('low','medium','high','urgent') then raise exception 'INVALID_WORK_ORDER_PRIORITY'; end if;
  if not private.mizan_can_write_project(p_project_id,'maintenance_work_orders','insert') then raise exception 'WORK_ORDER_CREATE_FORBIDDEN'; end if;
  if p_fault_id is not null and not exists(select 1 from public.faults where id=p_fault_id and project_id=p_project_id) then raise exception 'FAULT_PROJECT_MISMATCH'; end if;
  insert into public.maintenance_work_orders(project_id,fault_id,asset_id,well_id,pump_id,type,priority,status,description,assigned_to,scheduled_date)
  values(p_project_id,p_fault_id,p_asset_id,p_well_id,p_pump_id,p_type,p_priority,'open',trim(p_description),nullif(trim(p_assigned_to),''),p_scheduled_date)
  returning * into v_wo;
  return v_wo;
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_create_targeted_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid)
 RETURNS maintenance_work_orders LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare v_order public.maintenance_work_orders;
begin
  if auth.uid() is null or not private.mizan_can_write_project(p_project_id,'maintenance_work_orders','insert')
    then raise exception 'WORK_ORDER_CREATE_FORBIDDEN' using errcode='42501'; end if;
  if (p_target_id is null) <> (p_target_kind is null)
    or p_target_kind not in ('asset','well','pump','tank','production_meter') then
    raise exception 'INVALID_WORK_ORDER_TARGET' using errcode='22023'; end if;
  v_order:=public.mizan_create_work_order(p_project_id,p_description,p_type,p_priority,p_assigned_to,p_scheduled_date,p_fault_id,
    case when p_target_kind='asset' then p_target_id end,
    case when p_target_kind='well' then p_target_id end,
    case when p_target_kind='pump' then p_target_id end);
  if p_target_kind in ('tank','production_meter') then
    update public.maintenance_work_orders
      set tank_id=case when p_target_kind='tank' then p_target_id end,
          production_meter_id=case when p_target_kind='production_meter' then p_target_id end
      where id=v_order.id and project_id=p_project_id returning * into v_order;
  end if;
  return v_order;
end;
$function$;

COMMIT;

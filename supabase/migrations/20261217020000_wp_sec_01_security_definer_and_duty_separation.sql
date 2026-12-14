-- WP-SEC-01. All DDL and ACL changes commit as a unit.
BEGIN;

-- Pin the remaining legacy paths without changing signatures or function owners.
ALTER FUNCTION public.get_user_project_id() SET search_path = '';
ALTER FUNCTION public.is_super_admin() SET search_path = '';
ALTER FUNCTION public.mizan_assign_asset_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_customer_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_fault_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_field_task_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_invoice_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_meter_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_operational_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_pump_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_tank_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_well_number() SET search_path = '';
ALTER FUNCTION public.mizan_assign_work_order_number() SET search_path = '';
ALTER FUNCTION public.mizan_close_project_period(uuid,date,date) SET search_path = '';
ALTER FUNCTION public.mizan_get_project_period_closure(uuid,date) SET search_path = '';
ALTER FUNCTION public.mizan_next_project_code(uuid,text,text) SET search_path = '';
ALTER FUNCTION public.next_project_seq_number(text,uuid) SET search_path = '';
ALTER FUNCTION public.next_seq_number(text) SET search_path = '';

-- No new application grants on private. Existing RLS/invoker dependencies
-- are pinned by signature in 089 (including contracts 022 and 068).
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA private FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION private.mizan_validate_profile_role_change() FROM authenticated;
-- Sequence allocators, trigger functions and deprecated status setters are internal.
REVOKE EXECUTE ON FUNCTION public.get_user_project_id() FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.is_super_admin() FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_add_meter_to_customer(uuid,uuid,text,text,integer,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_asset_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_customer_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_fault_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_field_task_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_invoice_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_meter_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_operational_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_pump_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_tank_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_well_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_assign_work_order_number() FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.mizan_claim_subtenant_user_slot(text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_complete_password_change() FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_create_customer_with_meter(uuid,text,text,text,text,text,integer,text,text,text,integer,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_create_invoice(uuid,uuid,uuid,date,date) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_create_subtenant(text,text,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_create_tariff_with_tiers(uuid,text,text,numeric,numeric,numeric,integer,jsonb) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_list_project_users(uuid) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_log_ai_interaction(uuid,text,text,text,boolean,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_manage_project_user_profile(uuid,text,text,boolean) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_mark_work_order_memo_issued(uuid) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_next_project_code(uuid,text,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_provision_subtenant(text,text,text,text,text,text,numeric,text,text,integer,numeric,numeric,text,date,uuid,jsonb) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_record_payment(uuid,numeric,text,text,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_register_asset(uuid,text,text,text,text,text,text,text,numeric,numeric,date,date) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_register_water_production_meter(uuid,uuid,uuid,text,text,numeric,date,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_report_fault_with_impact(uuid,text,text,text,uuid,uuid,uuid,boolean,text,timestamp with time zone,text,text,text,uuid,numeric) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_report_service_interruption(uuid,text,text,text,text,text,timestamp with time zone,integer,numeric) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_restore_service_interruption(uuid,uuid,numeric) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_review_payment(uuid,text,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_start_pump_operation_cycle(uuid,uuid,timestamp with time zone,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_stop_pump_operation_cycle(uuid,uuid,timestamp with time zone,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mizan_update_service_interruption_status(uuid,text,text) FROM PUBLIC, anon, service_role;
DO $migrate02$
BEGIN
  -- Defensive: only revoke if the two-arg overload exists.
  -- Production audit (Phase 2A-Alt-Complete): only (uuid,text,text) exists.
  -- Repository history preserves both overloads. This handles both states.
  IF to_regprocedure(
    'public.mizan_update_work_order_status(uuid,text)'
  ) IS NOT NULL THEN
    REVOKE EXECUTE ON FUNCTION
      public.mizan_update_work_order_status(uuid,text)
    FROM PUBLIC, anon, service_role, authenticated;
  END IF;
END
$migrate02$;
REVOKE EXECUTE ON FUNCTION public.mrx_capture_meter_reading(uuid,numeric,timestamp with time zone,text,text,numeric,numeric,numeric,numeric,numeric,text,text,uuid,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.mrx_review_meter_reading(uuid,text,text) FROM PUBLIC, anon, service_role;
REVOKE EXECUTE ON FUNCTION public.next_project_seq_number(text,uuid) FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.next_seq_number(text) FROM PUBLIC, anon, service_role, authenticated;
REVOKE EXECUTE ON FUNCTION public.set_meter_reading_business_date() FROM PUBLIC, anon, service_role, authenticated;

-- DEC-RM-05. Lock the manager's membership and both active scope rows
-- before taking any object lock. Execute only inside an owner RPC.
CREATE OR REPLACE FUNCTION private.mizan_require_project_manager(p_denial text)
RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path = ''
AS $guard$
DECLARE
  v_project_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE='42501';
  END IF;
  IF private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  SELECT pj.id INTO v_project_id
  FROM public.profiles pr
  JOIN public.projects pj ON pj.id=pr.project_id AND pj.tenant_id=pr.tenant_id
  JOIN public.tenants t ON t.id=pj.tenant_id
  WHERE pr.id=auth.uid() AND pr.role='project_manager'
    AND pj.status='active' AND t.status='active'
  FOR SHARE OF pr,pj,t;
  IF NOT FOUND THEN
    RAISE EXCEPTION '%' , p_denial USING ERRCODE='42501';
  END IF;
  RETURN v_project_id;
END;
$guard$;
REVOKE ALL ON FUNCTION private.mizan_require_project_manager(text)
  FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.mizan_can_access_project(target_project_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select exists (
  select 1
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where auth.uid() is not null and p.id = target_project_id
    and p.status = 'active'
    and t.status = 'active'
    and (
      private.mizan_is_platform_admin()
      or (p.tenant_id = private.mizan_user_tenant_id()
          and p.id = private.mizan_user_project_id())
      or (
        private.mizan_user_role() = 'central_governance'
        and t.tenant_type = 'sub_tenant'
        and exists (
          select 1 from public.tenants parent
          where parent.id = t.parent_tenant_id
            and parent.id = private.mizan_user_tenant_id()
            and parent.tenant_type = 'main_tenant'
            and parent.status = 'active'
        )
      )
    )
)
$function$;

CREATE OR REPLACE FUNCTION private.mizan_can_write_project(target_project_id uuid, table_name text, operation text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  role_code text;
begin
  if target_project_id is null or private.mizan_user_tenant_id() is null then
    return false;
  end if;

  if not private.mizan_can_access_project(target_project_id) then
    return false;
  end if;

  if private.mizan_is_platform_admin() then
    return false;
  end if;

  role_code := private.mizan_user_role();

  if role_code = 'central_governance' then
    return false;
  end if;

  -- Financial and measurement separation of duties.
  if table_name = 'meter_readings' then
    return operation = 'insert'
      and private.mizan_has_permission('meter.capture');
  end if;

  if table_name = 'payments' then
    if operation = 'insert' then
      return private.mizan_has_permission('collection.record');
    end if;
    if operation = 'update' then
      return private.mizan_has_permission('collection.approve');
    end if;
    return false;
  end if;

  -- Invoices are system-generated from governed readings. Direct client
  -- UPDATE/DELETE would break auditability and calculation lineage.
  if table_name = 'invoices' then
    if operation = 'select' then
      return private.mizan_has_permission('project.read');
    end if;
    return false;
  end if;

  if table_name in ('tariffs','tariff_tiers') then
    return operation in ('insert','update')
      and private.mizan_has_permission('billing.manage');
  end if;

  if table_name in ('customers','meters') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('customer.manage');
    end if;
    if operation = 'delete' then
      return private.mizan_has_permission('customer.manage')
        and role_code = 'project_manager';
    end if;
    return false;
  end if;

  if table_name in ('faults','maintenance_work_orders','service_interruptions') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('maintenance.manage')
        or private.mizan_has_permission('maintenance.execute');
    end if;
    return false;
  end if;

  if table_name in ('assets','wells','pumps','tanks') then
    if operation in ('insert','update') then
      return private.mizan_has_permission('project.manage');
    end if;
    return false;
  end if;

  if table_name in ('notifications','kpi_snapshots') then
    return operation in ('insert','update')
      and role_code = 'project_manager';
  end if;

  -- Audit/AI logs are system-owned and must never be client-written.
  if table_name in ('audit_logs','ai_logs') then
    return false;
  end if;

  return operation in ('insert','update')
    and private.mizan_has_permission('project.manage');
end;
$function$;

CREATE OR REPLACE FUNCTION private.mizan_interruption_evidence_cleanup_allowed(p_object_name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.interruption_evidence_upload_intents i
    where i.object_path = p_object_name
      and i.status = 'cleanup_claimed'
      and i.actor_user_id = auth.uid()
      and i.cleanup_claimed_by = auth.uid()
      and i.cleanup_lease_expires_at > now()
      and i.reading_id is null
      and private.mizan_can_access_project(i.project_id)
      and private.mizan_has_permission('maintenance.execute')
      and private.mizan_interruption_evidence_object_version_count(i.object_path) = 1
      and not exists (select 1 from public.water_production_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.meter_readings r where r.image_url = i.object_path)
      and not exists (select 1 from public.service_interruptions s where s.evidence_url = i.object_path)
  );
$function$;

CREATE OR REPLACE FUNCTION private.mizan_interruption_evidence_object_metadata(p_object_name text)
 RETURNS TABLE(owner_id text, object_size bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (
    select 1 from pg_catalog.pg_attribute
    where attrelid = 'storage.objects'::regclass
      and attname = 'archived_at'
      and not attisdropped
  ) then
    return query execute
      'select o.owner_id,
              case when coalesce(o.metadata->>''size'','''') ~ ''^[0-9]+$''
                then (o.metadata->>''size'')::bigint else null end
       from storage.objects o
       where o.bucket_id = $1 and o.name = $2 and o.archived_at is null
       order by o.created_at desc,o.id desc
       limit 1'
      using 'meter-readings',p_object_name;
  else
    return query execute
      'select o.owner_id,
              case when coalesce(o.metadata->>''size'','''') ~ ''^[0-9]+$''
                then (o.metadata->>''size'')::bigint else null end
       from storage.objects o
       where o.bucket_id = $1 and o.name = $2
       order by o.created_at desc,o.id desc
       limit 1'
      using 'meter-readings',p_object_name;
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_to text, p_scheduled_date date DEFAULT NULL::date)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  RAISE EXCEPTION 'WORK_ORDER_TEXT_ASSIGNMENT_DISABLED' USING ERRCODE='42501';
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

CREATE OR REPLACE FUNCTION public.mizan_cancel_interruption_evidence_upload_intent(p_intent_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found or v_intent.actor_user_id is distinct from auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_intent.status in ('committed','deleted','cleanup_claimed') then raise exception 'EVIDENCE_INTENT_NOT_CANCELLABLE'; end if;
  if v_intent.status not in ('prepared','uploading') then return to_jsonb(v_intent); end if;

  update public.interruption_evidence_upload_intents
  set status = 'cancelled',cancelled_at = now(),updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_capture_interruption_meter_reading(p_interruption_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_image_url text, p_gps_lat numeric DEFAULT NULL::numeric, p_gps_lng numeric DEFAULT NULL::numeric, p_gps_accuracy numeric DEFAULT NULL::numeric, p_notes text DEFAULT NULL::text, p_evidence_phase text DEFAULT 'stop'::text, p_detected_serial_number text DEFAULT NULL::text, p_ai_confidence numeric DEFAULT NULL::numeric, p_ai_model text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_i public.service_interruptions;
  v_r public.water_production_readings;
  v_reading_id uuid;
  v_meter uuid;
  v_expected_path text;
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN'; end if;

  select * into v_i
  from public.service_interruptions
  where id = p_interruption_id
    and private.mizan_can_access_project(project_id) is true
  for update;
  if v_i.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_i.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN'; end if;
  if p_evidence_phase is null or p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;

  v_meter := v_i.production_meter_id;
  if v_meter is null and v_i.pump_id is not null then
    select id into v_meter
    from public.water_production_meters
    where project_id = v_i.project_id and pump_id = v_i.pump_id and status = 'active'
    order by created_at desc
    limit 1;
  end if;
  if v_meter is null then raise exception 'PRODUCTION_METER_REQUIRED'; end if;

  v_expected_path := v_i.project_id::text || '/production/' || v_meter::text
    || '/interruption/' || v_i.id::text || '/';
  if nullif(trim(coalesce(p_image_url,'')),'') is null then raise exception 'INTERRUPTION_EVIDENCE_IMAGE_REQUIRED'; end if;
  if left(p_image_url,length(v_expected_path)) <> v_expected_path then raise exception 'INTERRUPTION_EVIDENCE_PATH_INVALID'; end if;

  if split_part(p_image_url,'/',6) <> '_staged' then
    raise exception 'EVIDENCE_INTENT_REQUIRED' using errcode = '22023';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where object_path = p_image_url
  for update;

  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;
  if v_intent.interruption_id <> v_i.id
    or v_intent.project_id <> v_i.project_id
    or v_intent.production_meter_id <> v_meter
    or v_intent.evidence_phase <> p_evidence_phase then
    raise exception 'EVIDENCE_INTENT_SCOPE_MISMATCH';
  end if;
  if v_intent.reading_value <> p_reading_value
    or v_intent.detected_serial_number is distinct from nullif(trim(coalesce(p_detected_serial_number,'')),'')
    or v_intent.ai_confidence is distinct from p_ai_confidence
    or v_intent.ai_model is distinct from nullif(trim(coalesce(p_ai_model,'')),'')
    or v_intent.gps_lat is distinct from p_gps_lat
    or v_intent.gps_lng is distinct from p_gps_lng
    or v_intent.gps_accuracy is distinct from p_gps_accuracy then
    raise exception 'EVIDENCE_INTENT_PAYLOAD_MISMATCH';
  end if;

  select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(p_image_url) o;
  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from auth.uid()::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  perform set_config('mizan.interruption_evidence_intent_id',v_intent.id::text,true);

  if p_evidence_phase = 'stop' and v_i.stop_reading_id is not null then raise exception 'STOP_EVIDENCE_ALREADY_EXISTS'; end if;
  if p_evidence_phase = 'restart' and v_i.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
  if p_evidence_phase = 'restart' and v_i.restart_reading_id is not null then raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS'; end if;
  if v_i.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  v_reading_id := public.mizan_capture_water_production_reading(
    v_meter,p_reading_value,p_captured_at,'check',p_image_url,p_gps_lat,p_gps_lng,p_gps_accuracy,
    p_notes,p_detected_serial_number,p_ai_confidence,p_ai_model
  );
  select * into strict v_r from public.water_production_readings where id = v_reading_id;

  if p_evidence_phase = 'stop' then
    update public.service_interruptions
    set production_meter_id = v_meter,stop_reading_id = v_r.id
    where id = v_i.id;
  else
    update public.service_interruptions
    set production_meter_id = v_meter,restart_reading_id = v_r.id
    where id = v_i.id;
  end if;

  update public.interruption_evidence_upload_intents
  set status = 'committed',reading_id = v_r.id,committed_at = now(),updated_at = now()
  where id = v_intent.id and status = 'uploading';
  if not found then raise exception 'EVIDENCE_INTENT_FINALIZATION_NOT_COMMITTED'; end if;

  return jsonb_build_object(
    'interruption_id',v_i.id,
    'reading_id',v_r.id,
    'evidence_phase',p_evidence_phase,
    'captured_at',v_r.captured_at,
    'reading',to_jsonb(v_r)
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_central_admin_activity(p_project_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare parent_id uuid := private.mizan_user_tenant_id();
begin
  if auth.uid() is null or private.mizan_user_role() is distinct from 'central_governance'
    or not exists (select 1 from public.tenants t where t.id=parent_id and t.tenant_type='main_tenant' and t.status='active')
  then raise exception 'CENTRAL_ACTIVITY_FORBIDDEN' using errcode='42501'; end if;
  return (
    with scope as (
      select p.id from public.projects p join public.tenants t on t.id=p.tenant_id
      where t.parent_tenant_id=parent_id and t.tenant_type='sub_tenant' and t.status='active' and p.status='active'
        and (p_project_id is null or p.id=p_project_id)
    )
    select jsonb_build_object(
      'audit',coalesce((select jsonb_agg(to_jsonb(a) order by a.created_at desc,a.id) from (
        select l.id,l.action,l.table_name,l.created_at from public.audit_logs l join scope s on s.id=l.project_id
        order by l.created_at desc,l.id limit 50
      ) a),'[]'::jsonb),
      'ai_logs',coalesce((select jsonb_agg(to_jsonb(a) order by a.created_at desc,a.id) from (
        select l.id,l.operation,l.model,l.confidence,l.duration_ms,l.success,l.created_at from public.ai_logs l join scope s on s.id=l.project_id
        order by l.created_at desc,l.id limit 50
      ) a),'[]'::jsonb),
      'notifications',coalesce((select jsonb_agg(to_jsonb(n) order by n.created_at desc,n.id) from (
        select l.id,l.title_ar,l.body_ar,l.severity,l.created_at from public.notifications l join scope s on s.id=l.project_id
        order by l.created_at desc,l.id limit 30
      ) n),'[]'::jsonb)
    )
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_claim_interruption_evidence_upload_cleanup(p_intent_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_interruption_id uuid;
  v_intent public.interruption_evidence_upload_intents;
  v_has_reference boolean;
  v_token uuid;
  v_version_count integer;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;

  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  -- Keep the same lock order as create/finalize: interruption first, then intent.
  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN'; end if;

  if v_intent.expires_at is null or v_intent.expires_at > now() then
    return jsonb_build_object('status','not_eligible','intent_id',v_intent.id);
  end if;
  if v_intent.status in ('committed','deleted','reference_conflict') then
    return jsonb_build_object('status',v_intent.status,'intent_id',v_intent.id);
  end if;
  if v_intent.reading_id is not null then
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;
  if v_intent.status = 'cleanup_claimed' and v_intent.cleanup_lease_expires_at > now() then
    if v_intent.cleanup_claimed_by = auth.uid() then
      return jsonb_build_object(
        'status','claimed',
        'intent_id',v_intent.id,
        'object_path',v_intent.object_path,
        'claim_token',v_intent.cleanup_claim_token,
        'lease_expires_at',v_intent.cleanup_lease_expires_at
      );
    end if;
    return jsonb_build_object('status','claimed_by_other','intent_id',v_intent.id);
  end if;
  if v_intent.status not in ('prepared','uploading','cancelled','superseded','expired','cleanup_failed','cleanup_claimed') then
    return jsonb_build_object('status','not_eligible','intent_id',v_intent.id);
  end if;

  select
    exists(select 1 from public.water_production_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.meter_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.service_interruptions i where i.evidence_url = v_intent.object_path)
    or v_intent.reading_id is not null
  into v_has_reference;

  if v_has_reference then
    update public.interruption_evidence_upload_intents
    set status = 'reference_conflict',updated_at = now(),last_cleanup_error = 'A persistent database reference exists; automatic cleanup is prohibited.'
    where id = v_intent.id;
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;

  select private.mizan_interruption_evidence_object_version_count(v_intent.object_path)
  into v_version_count;
  if v_version_count = 0 then
    return jsonb_build_object('status','storage_metadata_missing','intent_id',v_intent.id);
  end if;
  if v_version_count > 1 then
    return jsonb_build_object('status','multiple_storage_versions_require_review','intent_id',v_intent.id,'version_count',v_version_count);
  end if;

  v_token := gen_random_uuid();
  update public.interruption_evidence_upload_intents
  set status = 'cleanup_claimed',
      cleanup_claimed_at = now(),
      cleanup_claimed_by = auth.uid(),
      cleanup_claim_token = v_token,
      cleanup_lease_expires_at = now() + interval '10 minutes',
      cleanup_attempts = cleanup_attempts + 1,
      last_cleanup_error = null,
      updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object(
    'status','claimed',
    'intent_id',v_intent.id,
    'object_path',v_intent.object_path,
    'claim_token',v_token,
    'lease_expires_at',v_intent.cleanup_lease_expires_at
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_close_work_order(p_work_order_id uuid, p_notes text DEFAULT NULL::text)
 RETURNS public.maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_wo public.maintenance_work_orders; v_project_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  v_project_id := private.mizan_require_project_manager('WORK_ORDER_CLOSURE_FORBIDDEN');
  select * into v_wo from public.maintenance_work_orders
  where id=p_work_order_id and project_id=v_project_id for update;
  if not found then raise exception 'WORK_ORDER_CLOSURE_FORBIDDEN' using errcode='42501'; end if;
  if v_wo.assigned_user_id=auth.uid() then
    raise exception 'WORK_ORDER_SELF_CLOSURE_FORBIDDEN' using errcode='42501';
  end if;
  if v_wo.status is distinct from 'completed' then raise exception 'WORK_ORDER_MUST_BE_COMPLETED_BEFORE_CLOSURE'; end if;
  update public.maintenance_work_orders set status='closed',closed_at=coalesce(closed_at,now()),closed_by=coalesce(closed_by,auth.uid()),notes=case when p_notes is not null then nullif(trim(p_notes),'') else notes end where id=p_work_order_id returning * into v_wo;
  if v_wo.fault_id is not null then update public.faults set status='closed',resolved_at=coalesce(resolved_at,coalesce(v_wo.completed_date,now())),resolution_notes=coalesce(nullif(trim(p_notes),''),resolution_notes) where id=v_wo.fault_id and project_id=v_project_id and status <> 'closed'; end if;
  perform private.mizan_write_audit(v_wo.project_id,'WORK_ORDER_CLOSED','maintenance_work_order',v_wo.id,null,jsonb_build_object('work_order_number',v_wo.work_order_number,'closed_at',v_wo.closed_at,'closed_by',v_wo.closed_by),null,'success');
  return v_wo;
end; $function$;

CREATE OR REPLACE FUNCTION public.mizan_complete_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_owner_id text;
  v_size bigint;
  v_has_reference boolean;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by is distinct from auth.uid()
    or v_intent.cleanup_claim_token is distinct from p_claim_token
    or v_intent.status <> 'cleanup_claimed' then
    raise exception 'EVIDENCE_CLEANUP_CLAIM_INVALID';
  end if;
  if not private.mizan_can_access_project(v_intent.project_id)
    or not private.mizan_has_permission('maintenance.execute') then
    raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN';
  end if;

  select
    exists(select 1 from public.water_production_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.meter_readings r where r.image_url = v_intent.object_path)
    or exists(select 1 from public.service_interruptions i where i.evidence_url = v_intent.object_path)
    or v_intent.reading_id is not null
  into v_has_reference;
  if v_has_reference then
    update public.interruption_evidence_upload_intents
    set status = 'reference_conflict',cleanup_claim_token = null,cleanup_lease_expires_at = null,
        updated_at = now(),last_cleanup_error = 'A persistent database reference appeared during cleanup.'
    where id = v_intent.id;
    return jsonb_build_object('status','reference_conflict','intent_id',v_intent.id);
  end if;

  select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;
  if found then raise exception 'EVIDENCE_OBJECT_STILL_PRESENT'; end if;

  update public.interruption_evidence_upload_intents
  set status = 'deleted',
      cleaned_at = now(),
      cleanup_claim_token = null,
      cleanup_lease_expires_at = null,
      updated_at = now(),
      last_cleanup_error = null
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object('status','deleted','intent_id',v_intent.id,'cleaned_at',v_intent.cleaned_at);
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_create_interruption_evidence_upload_intent(p_interruption_id uuid, p_evidence_phase text, p_idempotency_key uuid, p_expected_size bigint, p_expected_content_type text, p_reading_value numeric, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text, p_gps_lat numeric DEFAULT NULL::numeric, p_gps_lng numeric DEFAULT NULL::numeric, p_gps_accuracy numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := auth.uid();
  v_interruption public.service_interruptions;
  v_meter public.water_production_meters;
  v_intent public.interruption_evidence_upload_intents;
  v_extension text;
  v_path text;
begin
  if v_actor is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_evidence_phase not in ('stop','restart') then raise exception 'INVALID_EVIDENCE_PHASE'; end if;
  if p_idempotency_key is null then raise exception 'EVIDENCE_IDEMPOTENCY_KEY_REQUIRED'; end if;
  if p_expected_size is null or p_expected_size <= 0 or p_expected_size > 10485760 then raise exception 'EVIDENCE_FILE_SIZE_INVALID'; end if;
  if p_expected_content_type is null or p_expected_content_type not in ('image/jpeg','image/png','image/webp') then raise exception 'EVIDENCE_CONTENT_TYPE_INVALID'; end if;
  if p_reading_value is null or p_reading_value < 0 then raise exception 'INVALID_READING_VALUE'; end if;
  if nullif(trim(coalesce(p_detected_serial_number,'')),'') is null then raise exception 'PRODUCTION_METER_SERIAL_REQUIRED'; end if;
  if p_ai_confidence is null or p_ai_confidence < 70 or p_ai_confidence > 100 then raise exception 'PRODUCTION_OCR_CONFIDENCE_INVALID'; end if;
  if nullif(trim(coalesce(p_ai_model,'')),'') is null then raise exception 'PRODUCTION_OCR_MODEL_REQUIRED'; end if;
  if p_gps_lat is not null and p_gps_lat not between -90 and 90 then raise exception 'GPS_LATITUDE_INVALID'; end if;
  if p_gps_lng is not null and p_gps_lng not between -180 and 180 then raise exception 'GPS_LONGITUDE_INVALID'; end if;
  if p_gps_accuracy is not null and p_gps_accuracy < 0 then raise exception 'GPS_ACCURACY_INVALID'; end if;
  if not private.mizan_has_permission('maintenance.execute') then raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN'; end if;
  if not private.mizan_has_permission('water.production.capture') then raise exception 'PRODUCTION_CAPTURE_FORBIDDEN'; end if;

  select * into v_interruption
  from public.service_interruptions
  where id = p_interruption_id
    and private.mizan_can_access_project(project_id) is true
  for update;

  if v_interruption.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_interruption.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_interruption.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  v_meter := null;
  if v_interruption.production_meter_id is not null then
    select * into v_meter
    from public.water_production_meters
    where id = v_interruption.production_meter_id
      and project_id = v_interruption.project_id
      and status = 'active';
  elsif v_interruption.pump_id is not null then
    select * into v_meter
    from public.water_production_meters
    where project_id = v_interruption.project_id
      and pump_id = v_interruption.pump_id
      and status = 'active'
    order by created_at desc
    limit 1;
  end if;
  if v_meter.id is null then raise exception 'PRODUCTION_METER_REQUIRED'; end if;

  if p_evidence_phase = 'stop' and v_interruption.stop_reading_id is not null then
    raise exception 'STOP_EVIDENCE_ALREADY_EXISTS';
  end if;
  if p_evidence_phase = 'restart' and v_interruption.stop_reading_id is null then
    raise exception 'STOP_EVIDENCE_REQUIRED_FIRST';
  end if;
  if p_evidence_phase = 'restart' and v_interruption.restart_reading_id is not null then
    raise exception 'RESTART_EVIDENCE_ALREADY_EXISTS';
  end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where actor_user_id = v_actor
    and idempotency_key = p_idempotency_key;

  if v_intent.id is not null then
    if v_intent.interruption_id is distinct from p_interruption_id
      or v_intent.evidence_phase is distinct from p_evidence_phase
      or v_intent.expected_size is distinct from p_expected_size
      or v_intent.expected_content_type is distinct from p_expected_content_type
      or v_intent.reading_value is distinct from p_reading_value
      or v_intent.detected_serial_number is distinct from p_detected_serial_number
      or v_intent.ai_confidence is distinct from p_ai_confidence
      or v_intent.ai_model is distinct from p_ai_model
      or v_intent.gps_lat is distinct from p_gps_lat
      or v_intent.gps_lng is distinct from p_gps_lng
      or v_intent.gps_accuracy is distinct from p_gps_accuracy then
      raise exception 'EVIDENCE_IDEMPOTENCY_KEY_REUSED';
    end if;
    return to_jsonb(v_intent);
  end if;

  if p_expected_content_type = 'image/png' then
    v_extension := 'png';
  elsif p_expected_content_type = 'image/webp' then
    v_extension := 'webp';
  else
    v_extension := 'jpg';
  end if;

  v_path := v_interruption.project_id::text || '/production/' || v_meter.id::text
    || '/interruption/' || v_interruption.id::text || '/_staged/'
    || gen_random_uuid()::text || '/evidence.' || v_extension;

  insert into public.interruption_evidence_upload_intents (
    project_id,interruption_id,production_meter_id,evidence_phase,actor_user_id,
    idempotency_key,object_path,expected_size,expected_content_type,reading_value,
    detected_serial_number,ai_confidence,ai_model,gps_lat,gps_lng,gps_accuracy
  )
  values (
    v_interruption.project_id,v_interruption.id,v_meter.id,p_evidence_phase,v_actor,
    p_idempotency_key,v_path,p_expected_size,p_expected_content_type,p_reading_value,
    trim(p_detected_serial_number),p_ai_confidence,trim(p_ai_model),p_gps_lat,p_gps_lng,p_gps_accuracy
  )
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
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

CREATE OR REPLACE FUNCTION public.mizan_fail_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid, p_error text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by is distinct from auth.uid()
    or v_intent.cleanup_claim_token is distinct from p_claim_token
    or v_intent.status <> 'cleanup_claimed' then
    raise exception 'EVIDENCE_CLEANUP_CLAIM_INVALID';
  end if;
  if not private.mizan_can_access_project(v_intent.project_id)
    or not private.mizan_has_permission('maintenance.execute') then
    raise exception 'INTERRUPTION_EVIDENCE_CLEANUP_FORBIDDEN';
  end if;

  update public.interruption_evidence_upload_intents
  set status = 'cleanup_failed',
      cleanup_claim_token = null,
      cleanup_lease_expires_at = null,
      last_cleanup_error = left(coalesce(nullif(trim(p_error),''),'STORAGE_DELETE_FAILED'),500),
      updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return jsonb_build_object('status','cleanup_failed','intent_id',v_intent.id,'attempts',v_intent.cleanup_attempts);
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_finalize_interruption_evidence_upload_intent(p_intent_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
  v_interruption public.service_interruptions;
  v_owner_id text;
  v_size bigint;
  v_result jsonb;
  v_existing_reading_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  -- Lock order is interruption first, then intent. The trigger uses the same order.
  select * into v_interruption
  from public.service_interruptions
  where id = v_interruption_id
  for update;
  if v_interruption.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found or v_intent.actor_user_id is distinct from auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;

  if v_intent.status = 'committed' then
    return jsonb_build_object('status','committed','reading_id',v_intent.reading_id,'intent_id',v_intent.id);
  end if;
  if v_intent.status <> 'uploading' then raise exception 'EVIDENCE_INTENT_NOT_FINALIZABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;

  if v_interruption.project_id <> v_intent.project_id
    or v_interruption.production_meter_id is not null and v_interruption.production_meter_id <> v_intent.production_meter_id then
    raise exception 'EVIDENCE_INTENT_SCOPE_MISMATCH';
  end if;
  if v_interruption.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  if v_intent.evidence_phase = 'stop' then
    v_existing_reading_id := v_interruption.stop_reading_id;
  else
    if v_interruption.stop_reading_id is null then raise exception 'STOP_EVIDENCE_REQUIRED_FIRST'; end if;
    v_existing_reading_id := v_interruption.restart_reading_id;
  end if;

  if v_existing_reading_id is not null then
    update public.interruption_evidence_upload_intents
    set status = 'superseded',updated_at = now()
    where id = v_intent.id;
    return jsonb_build_object('status','superseded','reading_id',v_existing_reading_id,'intent_id',v_intent.id);
  end if;

    select o.owner_id,o.object_size
  into v_owner_id,v_size
  from private.mizan_interruption_evidence_object_metadata(v_intent.object_path) o;

  if not found then raise exception 'EVIDENCE_OBJECT_NOT_FOUND'; end if;
  if v_owner_id is distinct from auth.uid()::text then raise exception 'EVIDENCE_OBJECT_OWNER_MISMATCH'; end if;
  if v_size is distinct from v_intent.expected_size then raise exception 'EVIDENCE_OBJECT_SIZE_MISMATCH'; end if;

  select public.mizan_capture_interruption_meter_reading(
    v_intent.interruption_id,
    v_intent.reading_value,
    null,
    v_intent.object_path,
    v_intent.gps_lat,
    v_intent.gps_lng,
    v_intent.gps_accuracy,
    null,
    v_intent.evidence_phase,
    v_intent.detected_serial_number,
    v_intent.ai_confidence,
    v_intent.ai_model
  ) into v_result;

  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true;

  if v_intent.status <> 'committed' or v_intent.reading_id is null then
    raise exception 'EVIDENCE_INTENT_FINALIZATION_NOT_COMMITTED';
  end if;

  return jsonb_build_object(
    'status','committed',
    'intent_id',v_intent.id,
    'reading_id',v_intent.reading_id,
    'capture',v_result
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_log_ai_interaction(p_project_id uuid, p_question text, p_answer text, p_model text, p_success boolean DEFAULT true, p_error_message text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode='42501';
  end if;

  if (private.mizan_user_role() in ('central_governance','project_manager')) is not true
    or p_project_id is null or private.mizan_can_access_project(p_project_id) is not true then
    raise exception 'AI_LOG_PROJECT_FORBIDDEN' using errcode='42501';
  end if;

  if nullif(trim(coalesce(p_question,'')),'') is null then
    raise exception 'AI_LOG_QUESTION_REQUIRED' using errcode='22023';
  end if;

  if nullif(trim(coalesce(p_answer,'')),'') is null then
    raise exception 'AI_LOG_ANSWER_REQUIRED' using errcode='22023';
  end if;

  insert into public.ai_logs(
    operation, model, input_summary, output_summary, confidence,
    duration_ms, success, error_message, user_id, project_id
  )
  values(
    'mizan_copilot',
    nullif(trim(coalesce(p_model,'')),''),
    left(trim(p_question),500),
    left(trim(p_answer),1000),
    null,
    null,
    coalesce(p_success,true),
    nullif(trim(coalesce(p_error_message,'')),''),
    auth.uid(),
    p_project_id
  )
  returning id into v_id;

  return v_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.mizan_mark_interruption_evidence_upload_started(p_intent_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_intent public.interruption_evidence_upload_intents;
  v_interruption_id uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  select interruption_id into v_interruption_id
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
    and actor_user_id = auth.uid()
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found or v_intent.actor_user_id is distinct from auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if not private.mizan_has_permission('maintenance.execute') or not private.mizan_has_permission('water.production.capture') then
    raise exception 'INTERRUPTION_EVIDENCE_FORBIDDEN';
  end if;
  if v_intent.status = 'uploading' then return to_jsonb(v_intent); end if;
  if v_intent.status <> 'prepared' then raise exception 'EVIDENCE_INTENT_NOT_UPLOADABLE'; end if;
  if v_intent.expires_at is not null and v_intent.expires_at <= now() then raise exception 'EVIDENCE_INTENT_EXPIRED'; end if;

  update public.interruption_evidence_upload_intents
  set status = 'uploading', upload_started_at = coalesce(upload_started_at,now()), updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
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

CREATE OR REPLACE FUNCTION public.mizan_restore_service_interruption(p_interruption_id uuid, p_restart_reading_id uuid DEFAULT NULL::uuid, p_coverage_benchmark_lpd numeric DEFAULT NULL::numeric)
 RETURNS public.service_interruptions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_project_id uuid; v_i public.service_interruptions; v_r public.water_production_readings; v_rate numeric; v_hours numeric; v_potential numeric; v_benchmark numeric;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
 v_project_id := private.mizan_require_project_manager('INTERRUPTION_RESTORE_FORBIDDEN');
 select * into v_i from public.service_interruptions
 where id=p_interruption_id and project_id=v_project_id for update;
 if not found then raise exception 'INTERRUPTION_RESTORE_FORBIDDEN' using errcode='42501'; end if;
 if p_restart_reading_id is distinct from v_i.restart_reading_id
    or (v_i.stop_reading_id is not null and v_i.restart_reading_id is null) then
   raise exception 'RESTART_READING_MISMATCH';
 end if;
 if v_i.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;
 if p_restart_reading_id is not null then
   select * into v_r from public.water_production_readings where id=p_restart_reading_id and project_id=v_i.project_id and production_meter_id=v_i.production_meter_id;
   if v_r.id is null then raise exception 'RESTART_READING_MISMATCH'; end if;
   if v_r.captured_by=auth.uid() then
     raise exception 'INTERRUPTION_SELF_APPROVAL_FORBIDDEN' using errcode='42501';
   end if;
   if v_r.captured_at<v_i.started_at then raise exception 'RESTART_READING_BEFORE_START'; end if;
 end if;
 select p.flow_rate_m3_h into v_rate from public.pumps p where p.id=v_i.pump_id and p.project_id=v_i.project_id;
 v_hours:=greatest(0,extract(epoch from(coalesce(v_r.captured_at,now())-v_i.started_at))/3600.0);
 if v_rate is not null and v_rate>0 then v_potential:=round((v_rate*v_hours)::numeric,3); end if;
 v_benchmark:=coalesce(p_coverage_benchmark_lpd,v_i.coverage_benchmark_lpd);
 update public.service_interruptions
 set status='restored',restored_at=coalesce(v_r.captured_at,now()),restored_by=auth.uid(),
     restart_reading_id=coalesce(p_restart_reading_id,restart_reading_id),
     potentially_affected_production_m3=v_potential,coverage_benchmark_lpd=v_benchmark,
     coverage_equivalent_person_days=case when v_benchmark is not null and v_benchmark>0 and v_potential is not null then round((v_potential*1000.0/v_benchmark)::numeric,2) else null end
 where id=v_i.id returning * into v_i;
 perform private.mizan_write_audit(v_i.project_id,'SERVICE_INTERRUPTION_RESTORED','service_interruption',v_i.id,null,jsonb_build_object('interruption_number',v_i.interruption_number,'restored_at',v_i.restored_at,'restart_reading_id',v_i.restart_reading_id,'potentially_affected_production_m3',v_i.potentially_affected_production_m3),null,'success');
 return v_i;
end;$function$;

CREATE OR REPLACE FUNCTION public.mizan_review_payment(p_payment_id uuid, p_decision text, p_reason text DEFAULT NULL::text)
 RETURNS public.payments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_project_id uuid;
  pay public.payments%rowtype;
  inv public.invoices%rowtype;
  new_paid numeric;
  new_balance numeric;
  new_status text;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED';
  end if;

  IF private.mizan_is_platform_admin() THEN
    RAISE EXCEPTION 'PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN' USING ERRCODE='42501';
  END IF;
  if private.mizan_user_role() is distinct from 'project_manager' then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

  v_project_id := private.mizan_require_project_manager('PAYMENT_APPROVAL_FORBIDDEN');

  if lower(coalesce(p_decision, '')) not in ('approved', 'rejected') then
    raise exception 'INVALID_PAYMENT_DECISION';
  end if;

  if lower(p_decision) = 'rejected'
     and nullif(trim(coalesce(p_reason, '')), '') is null
  then
    raise exception 'REJECTION_REASON_REQUIRED';
  end if;

  select * into pay
  from public.payments
  where id = p_payment_id and project_id = v_project_id
  for update;

  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.approve')
     or not private.mizan_can_write_project(pay.project_id, 'payments', 'update')
  then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

  if pay.recorded_by is null or pay.recorded_by = (select auth.uid()) then
    raise exception 'PAYMENT_SELF_APPROVAL_FORBIDDEN';
  end if;

  if pay.approval_status <> 'pending' then
    raise exception 'PAYMENT_ALREADY_REVIEWED';
  end if;

  if lower(p_decision) = 'rejected' then
    update public.payments
    set approval_status = 'rejected',
        rejected_by = (select auth.uid()),
        rejected_at = now(),
        approval_reason = nullif(trim(coalesce(p_reason, '')), '')
    where id = pay.id
    returning * into pay;

    insert into public.audit_logs(
      table_name, record_id, action, user_id, actor_user_id, project_id,
      entity_type, entity_id, reason, result, before_data, after_data
    )
    values (
      'payments', pay.id, 'PAYMENT_REJECTED',
      (select auth.uid()), (select auth.uid()), pay.project_id,
      'payment', pay.id, pay.approval_reason, 'rejected',
      jsonb_build_object('approval_status', 'pending'),
      jsonb_build_object(
        'approval_status', pay.approval_status,
        'rejected_by', pay.rejected_by,
        'rejected_at', pay.rejected_at
      )
    );

    return pay;
  end if;

  select * into inv
  from public.invoices
  where id = pay.invoice_id
  for update;

  if not found then
    raise exception 'INVOICE_NOT_FOUND';
  end if;

  if pay.amount > coalesce(inv.balance, 0) then
    raise exception 'PAYMENT_BALANCE_CHANGED';
  end if;

  new_paid := coalesce(inv.amount_paid, 0) + pay.amount;
  new_balance := greatest(coalesce(inv.grand_total, 0) - new_paid, 0);
  new_status := case when new_balance = 0 then 'paid' else 'partial' end;

  update public.payments
  set approval_status = 'approved',
      approved_by = (select auth.uid()),
      approved_at = now(),
      approval_reason = nullif(trim(coalesce(p_reason, '')), '')
  where id = pay.id
  returning * into pay;

  insert into private.mizan_invoice_settlement_context(invoice_id, payment_id)
  values (inv.id, pay.id);

  update public.invoices
  set amount_paid = new_paid,
      balance = new_balance,
      status = new_status,
      updated_at = now()
  where id = inv.id;

  delete from private.mizan_invoice_settlement_context where invoice_id = inv.id;

  insert into public.audit_logs(
    table_name, record_id, action, user_id, actor_user_id, project_id,
    entity_type, entity_id, reason, result, before_data, after_data
  )
  values (
    'payments', pay.id, 'PAYMENT_APPROVED',
    (select auth.uid()), (select auth.uid()), pay.project_id,
    'payment', pay.id, pay.approval_reason, 'approved',
    jsonb_build_object(
      'approval_status', 'pending',
      'invoice_amount_paid', inv.amount_paid,
      'invoice_balance', inv.balance
    ),
    jsonb_build_object(
      'approval_status', pay.approval_status,
      'approved_by', pay.approved_by,
      'approved_at', pay.approved_at,
      'invoice_amount_paid', new_paid,
      'invoice_balance', new_balance
    )
  );

  return pay;
end;
$function$;

CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading(p_reading_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS public.meter_readings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_project_id uuid;
  v_reading public.meter_readings%rowtype;
  v_status text;
  v_uid uuid := (select auth.uid());
  v_previous_review_status text;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED'; end if;

  v_project_id := private.mizan_require_project_manager('REVIEW_FORBIDDEN');

  v_status := lower(trim(coalesce(p_decision,'')));
  if v_status not in ('approved','confirmed','rejected','waived') then
    raise exception 'INVALID_QUALITY_REVIEW_DECISION';
  end if;

  select * into v_reading
  from public.meter_readings
  where id = p_reading_id and project_id = v_project_id
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found then
    raise exception 'REVIEW_FORBIDDEN' using errcode = '42501';
  end if;
  -- The capture event survives later role changes of the same actor.
  if exists (
    select 1 from public.audit_logs l
    where l.project_id=v_project_id and l.record_id=p_reading_id
      and l.action='MRX_CAPTURE' and auth.uid() in (l.actor_user_id,l.user_id)
  ) then
    raise exception 'READING_SELF_APPROVAL_FORBIDDEN' using errcode='42501';
  end if;
  if v_reading.quality_review_status is distinct from 'pending' then
    raise exception 'READING_NOT_PENDING' using errcode = '55000';
  end if;

  if nullif(trim(coalesce(p_note,'')),'') is null then
    raise exception 'QUALITY_REVIEW_NOTE_REQUIRED';
  end if;

  v_previous_review_status := v_reading.quality_review_status;

  update public.meter_readings
  set quality_review_status = v_status,
      quality_reviewed_by = v_uid,
      quality_reviewed_at = now(),
      quality_review_note = trim(p_note)
  where id = v_reading.id
  returning * into v_reading;

  insert into public.audit_logs(
    table_name, record_id, action, user_id, actor_user_id, project_id,
    entity_type, entity_id, reason, result, before_data, after_data
  )
  values(
    'meter_readings', v_reading.id, 'MRX_QUALITY_REVIEW', v_uid, v_uid, v_reading.project_id,
    'meter_reading', v_reading.id, trim(p_note), v_status,
    jsonb_build_object(
      'quality_review_status', v_previous_review_status,
      'anomaly_flag', v_reading.anomaly_flag,
      'anomaly_reason', v_reading.anomaly_reason
    ),
    jsonb_build_object(
      'quality_review_status', v_status,
      'quality_reviewed_by', v_uid,
      'quality_reviewed_at', v_reading.quality_reviewed_at,
      'quality_review_note', v_reading.quality_review_note
    )
  );

  return v_reading;
end;
$function$;

-- Audit events are written only through governed owner functions.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.audit_logs
  FROM PUBLIC, anon, authenticated, service_role;

-- Restrictive policy intersects all existing permissive object policies.
CREATE POLICY mizan_staged_evidence_read_owner ON storage.objects
AS RESTRICTIVE FOR SELECT TO authenticated
USING (
  bucket_id <> 'meter-readings'
  OR split_part(name,'/',6) <> '_staged'
  OR (owner_id = (select auth.uid())::text
      AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)))
);

-- Logical DELETE / TRUNCATE events cannot be checked against a live row.
-- Refuse publication drift instead of changing other applications' feeds.
DO $publication$
BEGIN
  IF (SELECT array_agg(schemaname::text || '.' || tablename::text ORDER BY schemaname,tablename)
      FROM pg_catalog.pg_publication_tables WHERE pubname='supabase_realtime')
      IS DISTINCT FROM ARRAY['public.invoices','public.meter_readings','public.payments'] THEN
    RAISE EXCEPTION 'UNREVIEWED_REALTIME_PUBLICATION';
  END IF;
  ALTER PUBLICATION supabase_realtime SET (publish='insert, update');
END;
$publication$;

-- ═══════════════════════════════════════
-- DEC-RM-10 Diagnostic (read-only, no changes)
-- ═══════════════════════════════════════
-- This section collects diagnostic data about service_role on
-- SECURITY DEFINER functions. It does NOT modify any permissions.
-- The full DEC-RM-10 audit is deferred to post-deployment phase.
-- Uses to_regprocedure for NULL-safe lookup (avoids invalid_regprocedure).
-- ═══════════════════════════════════════

DO $migrate02_diag$
DECLARE
  v_oid REGPROCEDURE := to_regprocedure(
    'public.mizan_update_work_order_status(uuid,text,text)'
  );
  v_svc_can_three BOOLEAN;
  v_auth_can_three BOOLEAN;
  v_is_definer_three BOOLEAN;
BEGIN
  IF v_oid IS NOT NULL THEN
    SELECT
      has_function_privilege('service_role', v_oid, 'EXECUTE'),
      has_function_privilege('authenticated', v_oid, 'EXECUTE'),
      p.prosecdef
    INTO v_svc_can_three, v_auth_can_three, v_is_definer_three
    FROM pg_proc p
    WHERE p.oid = v_oid;

    RAISE NOTICE 'DEC-RM-10 Diagnostic:';
    RAISE NOTICE '  three-arg is SECURITY DEFINER: %', v_is_definer_three;
    RAISE NOTICE '  three-arg auth can execute: %', v_auth_can_three;
    RAISE NOTICE '  three-arg service_role can execute: %', v_svc_can_three;

    IF v_svc_can_three IS TRUE THEN
      RAISE NOTICE 'DEC-RM-10 WARNING: service_role can execute SECURITY DEFINER function.';
      RAISE NOTICE '  Deferred to post-deploy audit. Do not fix in this migration.';
    END IF;
  ELSE
    RAISE NOTICE 'DEC-RM-10 Diagnostic: three-arg signature absent in this environment.';
  END IF;
END
$migrate02_diag$;

COMMIT;

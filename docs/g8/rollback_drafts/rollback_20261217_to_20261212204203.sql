-- rollback_20261217_to_20261212204203.sql
-- PRE-MIGRATION SNAPSHOT: project dofteozulbjwnzofcfmo; 2026-12-13T21:36:34Z metadata capture.
-- Source: pg_proc / pg_namespace / pg_get_functiondef / aclexplode.
-- Target branch commit ed38502, 4 migrations 20261217010000..040000.
-- DRAFT FOR ISOLATED TEST ONLY; never execute on production without explicit authorization.
-- Known forward blocker: migration 020000 line 68 references absent public.mizan_update_work_order_status(uuid,text).
-- Scope: schema/function/ACL reversal, not data, migration ledger, or restoration of transactions made after upgrade.
-- In a separately authorized rollback-only test, replace terminal COMMIT with ROLLBACK. Do not nest BEGIN.
BEGIN;
SET LOCAL search_path = pg_catalog, public;
DO $preflight$
BEGIN
  IF current_user <> 'postgres' THEN RAISE EXCEPTION 'ROLLBACK_REQUIRES_POSTGRES_OWNER'; END IF;
END;
$preflight$;

-- Part 1A: Drop new triggers and policies (source: pg_trigger and pg_policies returned zero rows).
DROP TRIGGER IF EXISTS mizan_invalidate_production ON public.pump_operation_cycles;
DROP TRIGGER IF EXISTS mizan_bill_trusted_capture ON public.meter_readings;
DROP POLICY IF EXISTS mizan_read_project_metric_events ON realtime.messages;
DROP POLICY IF EXISTS mizan_staged_evidence_read_owner ON storage.objects;
-- New helper functions are dropped after old callers have been restored (Part 1B).
-- No CASCADE.

-- Part 2: Restore all 48 complete existing function definitions.
-- Exact original pg_get_functiondef text, with a statement terminator appended.
-- private.mizan_has_permission(permission_code text); owner=postgres; md5=cc0db2fa7842acfd8ee0e1b02aacb856; chars=347
CREATE OR REPLACE FUNCTION private.mizan_has_permission(permission_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select coalesce(exists(
  select 1
  from public.mizan_role_permissions rp
  where rp.role_code = private.mizan_user_role()
    and rp.permission_code = $1
),false)
$function$
;
-- private.mizan_can_access_project(target_project_id uuid); owner=postgres; md5=4a585a61abd35fc6ea7c1bfe2723b5ff; chars=879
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
  where p.id = target_project_id
    and p.status = 'active'
    and t.status = 'active'
    and (
      private.mizan_is_platform_admin()
      or p.tenant_id = private.mizan_user_tenant_id()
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
$function$
;
-- private.mizan_can_write_project(target_project_id uuid, table_name text, operation text); owner=postgres; md5=7a808d7254bf345a7eef27bf3d87aa12; chars=2847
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
    return true;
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
$function$
;
-- public.next_seq_number(seq_name text); owner=postgres; md5=c2637077bb88dc76d0eb14d6755e4afa; chars=692
CREATE OR REPLACE FUNCTION public.next_seq_number(seq_name text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  current_year int;
  next_val bigint;
  result text;
BEGIN
  current_year := EXTRACT(YEAR FROM now())::int;
  
  INSERT INTO public.seq_counters (id, counter, year)
  VALUES (seq_name, 1, current_year)
  ON CONFLICT (id) DO UPDATE
    SET counter = CASE WHEN seq_counters.year = current_year THEN seq_counters.counter + 1 ELSE 1 END,
        year = current_year
    RETURNING counter INTO next_val;
  
  result := seq_name || '-' || current_year::text || '-' || LPAD(next_val::text, 4, '0');
  RETURN result;
END;
$function$
;
-- public.next_project_seq_number(seq_name text, project_uuid uuid); owner=postgres; md5=70c7ff40920366801b4210fc826ca52d; chars=1221
CREATE OR REPLACE FUNCTION public.next_project_seq_number(seq_name text, project_uuid uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  seq_id text;
  next_val bigint;
  prefix text;
  project_prefix text;
  proj_name text;
  result text;
BEGIN
  -- Extract prefix from seq_name (e.g., 'CUS' from 'CUS')
  prefix := upper(seq_name);
  seq_id := prefix || '-' || project_uuid::text;

  -- Get project name for prefix
  SELECT COALESCE(name_ar, name_en, 'PRJ') INTO proj_name
    FROM public.projects WHERE id = project_uuid;

  -- Build project prefix: first 3 alphanumeric chars of name, uppercased
  project_prefix := upper(regexp_replace(substring(proj_name from 1 for 3), '[^a-zA-Z0-9]', '', 'g'));
  IF project_prefix = '' THEN
    project_prefix := 'PRJ';
  END IF;

  -- Atomically increment counter
  INSERT INTO public.project_seq_counters (id, project_id, seq_name, counter)
  VALUES (seq_id, project_uuid, prefix, 1)
  ON CONFLICT (id) DO UPDATE
    SET counter = project_seq_counters.counter + 1
    RETURNING counter INTO next_val;

  result := prefix || '-' || project_prefix || '-' || LPAD(next_val::text, 4, '0');
  RETURN result;
END;
$function$
;
-- public.mizan_next_project_code(p_project_id uuid, p_sequence_name text, p_prefix text); owner=postgres; md5=e9bb35448a173f07712c4e72890e76a3; chars=2203
CREATE OR REPLACE FUNCTION public.mizan_next_project_code(p_project_id uuid, p_sequence_name text, p_prefix text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_counter bigint;
  v_width integer := 6;
  v_source regclass;
  v_column text;
  v_prefix text := p_prefix;
  v_max bigint := 0;
  v_pattern text;

begin
  if p_project_id is null then raise exception 'project_id is required'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_project_id::text || ':' || p_sequence_name, 0));
  case p_sequence_name
    when 'well' then v_source := 'public.wells'; v_column := 'code'; v_prefix := 'W-'; v_pattern := '^(?:W|WELL)-([0-9]{1,18})$';
    when 'pump' then v_source := 'public.pumps'; v_column := 'code'; v_prefix := 'P-'; v_pattern := '^(?:P|PUMP)-([0-9]{1,18})$';
    when 'tank' then v_source := 'public.tanks'; v_column := 'code'; v_prefix := 'T-'; v_pattern := '^(?:T|TANK)-([0-9]{1,18})$';
    when 'asset' then v_source := 'public.assets'; v_column := 'asset_code'; v_prefix := 'AST-'; v_pattern := '^AST-([0-9]{1,18})$';
    when 'production_meter' then v_source := 'public.water_production_meters'; v_column := 'meter_number'; v_prefix := 'PM-'; v_pattern := '^PM-([0-9]{1,18})$';
    when 'receipt' then v_source := 'public.payments'; v_column := 'receipt_number'; v_prefix := 'RCP-'; v_pattern := '^RCP-([0-9]{1,18})$';
    else null;
  end case;
  if v_source is not null then
    execute format('select coalesce(max(substring(%I from $2)::bigint),0) from %s where project_id=$1',
      v_column,v_source) into v_max using p_project_id,v_pattern;
    if p_sequence_name <> 'receipt' then v_width := 3; end if;
  end if;
  insert into public.project_seq_counters (id, project_id, seq_name, counter)
  values (p_project_id::text || ':' || p_sequence_name, p_project_id, p_sequence_name, 0)
  on conflict (id) do nothing;
  update public.project_seq_counters
     set counter = greatest(counter,v_max) + 1
   where id = p_project_id::text || ':' || p_sequence_name
   returning counter into v_counter;
  return v_prefix || lpad(v_counter::text, greatest(v_width,length(v_counter::text)), '0');
end;
$function$
;
-- public.get_user_project_id(); owner=postgres; md5=4fba4845a3ca45391d4d5767f1579cb8; chars=227
CREATE OR REPLACE FUNCTION public.get_user_project_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT project_id FROM public.profiles WHERE id = auth.uid();
$function$
;
-- public.is_super_admin(); owner=postgres; md5=dc101b1b923dbff4b20845892364e957; chars=269
CREATE OR REPLACE FUNCTION public.is_super_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'super_admin'
  );
$function$
;
-- private.mizan_interruption_evidence_object_metadata(p_object_name text); owner=postgres; md5=342be960044fd08f973bc28ec3726815; chars=1206
CREATE OR REPLACE FUNCTION private.mizan_interruption_evidence_object_metadata(p_object_name text)
 RETURNS TABLE(owner_id text, object_size bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (
    select 1 from pg_attribute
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
$function$
;
-- private.mizan_interruption_evidence_cleanup_allowed(p_object_name text); owner=postgres; md5=f7deb6d47116853983ab9e98d6cdc604; chars=1004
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
$function$
;
-- private.mizan_issue_invoice_for_reading(p_reading_id uuid, p_period_start date, p_period_end date); owner=postgres; md5=370998eccfd7135089c9803dc20ef289; chars=14699
CREATE OR REPLACE FUNCTION private.mizan_issue_invoice_for_reading(p_reading_id uuid, p_period_start date, p_period_end date)
 RETURNS invoices
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_reading public.meter_readings%rowtype;
  v_meter public.meters%rowtype;
  v_customer public.customers%rowtype;
  v_invoice public.invoices%rowtype;
  v_previous_date date;
  v_period_start date;
  v_period_end date;
  v_total_days integer;
  v_consumption numeric;
  v_remaining_consumption numeric;
  v_segment_start date;
  v_segment_end date;
  v_next_household_date date;
  v_next_tariff_date date;
  v_household_members integer;
  v_segment_days integer;
  v_segment_consumption numeric;
  v_allowance_m3 numeric;
  v_included_m3 numeric;
  v_tiered_m3 numeric;
  v_base_fee numeric;
  v_tiered_fee numeric;
  v_fixed_fee numeric;
  v_current_charge numeric := 0;
  v_arrears numeric := 0;
  v_grand_total numeric;
  v_tariff public.tariffs%rowtype;
  v_last_segment boolean;
  v_segments jsonb := '[]'::jsonb;
  v_timezone text;
  v_issuer jsonb;
  v_due_date date;
begin
  select * into v_reading
  from public.meter_readings
  where id = p_reading_id
  for update;

  if not found then raise exception 'READING_NOT_FOUND'; end if;

  select coalesce(t.timezone, 'Asia/Aden') into v_timezone
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where p.id = v_reading.project_id;
  v_timezone := coalesce(v_timezone, 'Asia/Aden');

  if exists(select 1 from public.invoices where source_reading_id = p_reading_id) then
    select * into v_invoice
    from public.invoices
    where source_reading_id = p_reading_id
    limit 1;
    return v_invoice;
  end if;

  select * into v_meter
  from public.meters
  where id = v_reading.meter_id
    and project_id = v_reading.project_id
  for update;

  if not found then raise exception 'METER_NOT_FOUND'; end if;

  select * into v_customer
  from public.customers
  where id = v_reading.customer_id
    and project_id = v_reading.project_id
    and status = 'active'
  for update;

  if not found then raise exception 'CUSTOMER_NOT_FOUND'; end if;

  v_consumption := greatest(coalesce(v_reading.consumption,0),0);

  select (mr.reading_date at time zone v_timezone)::date into v_previous_date
  from private.mizan_previous_billable_reading(
    v_reading.project_id, v_reading.meter_id, v_reading.reading_date
  ) mr;

  v_period_end := coalesce(p_period_end, (v_reading.reading_date at time zone v_timezone)::date);

  if v_previous_date is not null then
    v_period_start := v_previous_date;
  else
    v_period_start := coalesce(
      p_period_start,
      v_customer.connection_date,
      v_meter.installation_date,
      v_period_end
    );
  end if;

  if v_period_start > v_period_end then
    raise exception 'INVALID_BILLING_PERIOD';
  end if;

  v_total_days := greatest(v_period_end - v_period_start, 1);

  v_segment_start := v_period_start;
  v_remaining_consumption := v_consumption;

  while v_segment_start < v_period_end loop
    select * into v_tariff
    from public.tariffs t
    where t.project_id = v_reading.project_id
      and t.customer_type = coalesce(v_customer.customer_type,'residential')
      and t.is_active = true
      and t.effective_from <= v_segment_start
      and (t.effective_to is null or t.effective_to >= v_segment_start)
    order by t.effective_from desc, t.version desc, t.id desc
    limit 1;

    if not found then
      if exists (
        select 1 from public.tariffs t
        where t.project_id = v_reading.project_id
          and t.customer_type = coalesce(v_customer.customer_type,'residential')
          and t.is_active
          and t.effective_to < v_segment_start
      ) then raise exception 'TARIFF_EXPIRED_FOR_PERIOD'; end if;
      raise exception 'ACTIVE_TARIFF_NOT_FOUND_FOR_DATE';
    end if;

    select min(x.effective_from)
      into v_next_tariff_date
    from public.tariffs x
    where x.project_id = v_reading.project_id
      and x.customer_type = coalesce(v_customer.customer_type,'residential')
      and x.is_active = true
      and x.effective_from > v_segment_start
      and x.effective_from <= v_period_end;

    select min(h.effective_from)
      into v_next_household_date
    from private.customer_household_history h
    where h.customer_id = v_customer.id
      and h.effective_from > v_segment_start
      and h.effective_from <= v_period_end;

    -- The reading date is excluded from the charged interval, as before.
    -- A tariff is valid through effective_to, including that business day.
    v_segment_end := least(v_period_end - 1, v_tariff.effective_to);
    if v_next_tariff_date is not null then
      v_segment_end := least(v_segment_end, v_next_tariff_date - 1);
    end if;
    if v_next_household_date is not null then
      v_segment_end := least(v_segment_end, v_next_household_date - 1);
    end if;

    if v_segment_end < v_segment_start then
      v_segment_end := v_segment_start;
    end if;

    v_segment_days := greatest(v_segment_end - v_segment_start + 1, 1);

    -- Consumption is apportioned only when no interval read exists.
    -- The exact cumulative difference remains the source of truth.
    v_segment_consumption := case
      when v_segment_end >= v_period_end - 1 then
        v_remaining_consumption
      else
        v_consumption * v_segment_days::numeric / v_total_days::numeric
    end;

    v_remaining_consumption := greatest(v_remaining_consumption - v_segment_consumption, 0);

    v_household_members := private.mizan_household_members_for_date(v_customer.id, v_segment_start);

    v_allowance_m3 :=
      v_household_members
      * coalesce(v_tariff.base_liters_per_person_per_day,50)
      * v_segment_days / 1000;

    v_included_m3 := least(v_segment_consumption, v_allowance_m3);
    v_tiered_m3 := greatest(v_segment_consumption - v_allowance_m3, 0);

    v_base_fee := round(v_included_m3 * coalesce(v_tariff.base_price_per_m3,0), 0);
    v_tiered_fee := case
      when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id, v_tiered_m3, v_segment_days)
      else 0
    end;

    v_fixed_fee := round(coalesce(v_tariff.fixed_fee,0)
      * v_segment_days / greatest(v_tariff.reference_period_days,1), 0);

    v_current_charge := v_current_charge + v_base_fee + v_tiered_fee + v_fixed_fee;

    v_segments := v_segments || jsonb_build_array(jsonb_build_object(
      'start_date', v_segment_start,
      'end_date', v_segment_end,
      'days', v_segment_days,
      'household_members', v_household_members,
      'tariff_id', v_tariff.id,
      'tariff_version', v_tariff.version,
      'reference_period_days', v_tariff.reference_period_days,
      'allocated_consumption_m3', v_segment_consumption,
      'allowance_m3', v_allowance_m3,
      'included_m3', v_included_m3,
      'tiered_m3', v_tiered_m3,
      'tariff_name', v_tariff.name_ar,
      'base_price_per_m3', v_tariff.base_price_per_m3,
      'base_liters_per_person_per_day', coalesce(v_tariff.base_liters_per_person_per_day, 50),
      'reference_fixed_fee', coalesce(v_tariff.fixed_fee, 0),
      'tariff_brackets', (select coalesce(jsonb_agg(jsonb_build_object(
        'from_m3', tier.from_m3, 'to_m3', tier.to_m3, 'price_per_m3', tier.price_per_m3
      ) order by tier.from_m3), '[]'::jsonb) from public.tariff_tiers tier where tier.tariff_id = v_tariff.id),
      'tier_lines', private.mizan_invoice_tier_snapshot(v_tariff.id,v_tiered_m3,v_segment_days,v_tariff.reference_period_days),
      'base_fee', v_base_fee,
      'tiered_fee', v_tiered_fee,
      'fixed_fee', v_fixed_fee
    ));

    if v_segment_end >= v_period_end - 1 then
      exit;
    end if;

    v_segment_start := v_segment_end + 1;
  end loop;

  -- For a same-day first read, the loop above has no segment. Charge one actual day.
  if jsonb_array_length(v_segments) = 0 then
    select * into v_tariff
    from public.tariffs t
    where t.project_id = v_reading.project_id
      and t.customer_type = coalesce(v_customer.customer_type,'residential')
      and t.is_active = true
      and t.effective_from <= v_period_end
      and (t.effective_to is null or t.effective_to >= v_period_end)
    order by t.effective_from desc, t.version desc, t.id desc
    limit 1;

    if not found then
      if exists (
        select 1 from public.tariffs t
        where t.project_id = v_reading.project_id
          and t.customer_type = coalesce(v_customer.customer_type,'residential')
          and t.is_active
          and t.effective_to < v_period_end
      ) then raise exception 'TARIFF_EXPIRED_FOR_PERIOD'; end if;
      raise exception 'ACTIVE_TARIFF_NOT_FOUND';
    end if;

    v_household_members := private.mizan_household_members_for_date(v_customer.id, v_period_end);
    v_allowance_m3 := v_household_members * coalesce(v_tariff.base_liters_per_person_per_day,50) / 1000;
    v_included_m3 := least(v_consumption,v_allowance_m3);
    v_tiered_m3 := greatest(v_consumption-v_allowance_m3,0);
    v_base_fee := round(v_included_m3 * coalesce(v_tariff.base_price_per_m3,0), 0);
    v_tiered_fee := case when v_tiered_m3 > 0
      then private.mizan_calculate_consumption_fee_for_period(v_tariff.id,v_tiered_m3,1)
      else 0 end;
    v_fixed_fee := round(coalesce(v_tariff.fixed_fee,0) / greatest(v_tariff.reference_period_days,1), 0);
    v_current_charge := v_base_fee + v_tiered_fee + v_fixed_fee;
    v_segments := jsonb_build_array(jsonb_build_object(
      'start_date',v_period_end,'end_date',v_period_end,'days',1,
      'household_members',v_household_members,'tariff_id',v_tariff.id,
      'tariff_version',v_tariff.version,'reference_period_days',v_tariff.reference_period_days,
      'allocated_consumption_m3',v_consumption,'allowance_m3',v_allowance_m3,
      'included_m3',v_included_m3,'tiered_m3',v_tiered_m3,
      'tariff_name',v_tariff.name_ar,
      'base_price_per_m3',v_tariff.base_price_per_m3,
      'base_liters_per_person_per_day', coalesce(v_tariff.base_liters_per_person_per_day, 50),
      'reference_fixed_fee', coalesce(v_tariff.fixed_fee, 0),
      'tariff_brackets', (select coalesce(jsonb_agg(jsonb_build_object(
        'from_m3', tier.from_m3, 'to_m3', tier.to_m3, 'price_per_m3', tier.price_per_m3
      ) order by tier.from_m3), '[]'::jsonb) from public.tariff_tiers tier where tier.tariff_id = v_tariff.id),
      'tier_lines',private.mizan_invoice_tier_snapshot(v_tariff.id,v_tiered_m3,1,v_tariff.reference_period_days),
      'base_fee',v_base_fee,'tiered_fee',v_tiered_fee,'fixed_fee',v_fixed_fee
    ));
  end if;

  v_arrears := private.mizan_receivables_as_of_date(
    v_reading.project_id, v_customer.id, v_period_end
  );

  v_arrears := round(v_arrears, 0);
  v_grand_total := round(v_current_charge + v_arrears, 0);

  select coalesce(sum((s->>'allowance_m3')::numeric),0),
         coalesce(sum((s->>'included_m3')::numeric),0),
         coalesce(sum((s->>'tiered_m3')::numeric),0),
         coalesce(sum((s->>'fixed_fee')::numeric),0)
    into v_allowance_m3, v_included_m3, v_tiered_m3, v_fixed_fee
  from jsonb_array_elements(v_segments) s;

  select jsonb_build_object('authority',coalesce(parent.name_ar,t.name_ar), 'project',p.name_ar, 'district',d.name_ar,
     'organization',o.name_ar,'phone',o.phone,'email',o.email,'address',coalesce(o.address,p.address))
    into v_issuer
    from public.projects p left join public.tenants t on t.id=p.tenant_id
    left join public.tenants parent on parent.id=t.parent_tenant_id
    left join public.organizations o on o.id=p.organization_id
    left join public.districts d on d.id=p.district_id
    where p.id=v_reading.project_id;
  v_due_date := (now() at time zone v_timezone)::date + 30;

  insert into public.invoices(
    project_id,customer_id,meter_id,invoice_number,
    billing_period_start,billing_period_end,
    previous_reading,current_reading,consumption_m3,
    fixed_fee,consumption_fee,total_amount,
    previous_balance,grand_total,amount_paid,balance,status,
    source_reading_id,tariff_id,tariff_version,
    included_consumption_m3,tiered_consumption_m3,
    billing_days,allowance_m3,household_members,fixed_fee_prorated,calculation_snapshot,due_date,print_identity_snapshot
  )
  values(
    v_reading.project_id,v_customer.id,v_meter.id,null,
    v_period_start,v_period_end,
    coalesce(v_reading.previous_reading,0),v_reading.reading_value,v_consumption,
    v_fixed_fee,v_current_charge-v_fixed_fee,v_current_charge,
    v_arrears,v_grand_total,0,v_grand_total,
    case when v_grand_total=0 then 'paid' else 'unpaid' end,
    v_reading.id,
    nullif((v_segments->-1->>'tariff_id'),'')::uuid,
    nullif((v_segments->-1->>'tariff_version'),'')::integer,
    v_included_m3,v_tiered_m3,
    v_total_days,v_allowance_m3,
    case when jsonb_array_length(v_segments)=1 then (v_segments->0->>'household_members')::integer else null end,
    v_fixed_fee,
    jsonb_build_object(
      'engine_version','fair-variable-period-v1',
      'monetary_policy_version','yer-whole-segment-v1',
      'reading_id',v_reading.id,
      'reading_status',v_reading.status,
      'previous_reading',coalesce(v_reading.previous_reading,0),
      'current_reading',v_reading.reading_value,
      'period_start',v_period_start,
      'period_end',v_period_end,
      'billing_days',v_total_days,
      'actual_consumption_m3',v_consumption,
      'segments',v_segments,
      'arrears_as_of',v_period_end,
      'arrears',v_arrears,
      'grand_total',v_grand_total,
      'allocation_method','daily_proration_when_interval_read_is_unavailable'
    ),
    v_due_date,
    jsonb_build_object(
      'issuer_snapshot',v_issuer,
      'customer_snapshot',jsonb_build_object('name',v_customer.name_ar,'number',v_customer.customer_number,
        'address',v_customer.address,'classification',v_customer.customer_type,'household_members',
        private.mizan_household_members_for_date(v_customer.id,(now() at time zone v_timezone)::date)),
      'meter_snapshot',jsonb_build_object('operational_number',v_meter.meter_number,'physical_serial',v_meter.serial_number),
      'tariff_snapshot',v_segments,'due_date',v_due_date
    )
  )
  returning * into v_invoice;

  perform private.mizan_write_audit(
    v_reading.project_id,
    'INVOICE_CREATED_AUTOMATICALLY',
    'invoice',
    v_invoice.id,
    null,
    jsonb_build_object(
      'reading_id',v_reading.id,
      'meter_id',v_meter.id,
      'customer_id',v_customer.id,
      'billing_days',v_total_days,
      'consumption_m3',v_consumption,
      'allowance_m3',v_allowance_m3,
      'grand_total',v_grand_total
    ),
    null,
    'success'
  );

  return v_invoice;
end;
$function$
;
-- public.mizan_assign_asset_number(); owner=postgres; md5=2b4c5b5c165bbd463de8bd7cf2f5a408; chars=340
CREATE OR REPLACE FUNCTION public.mizan_assign_asset_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.asset_code),'') is null then new.asset_code:=public.mizan_next_project_code(new.project_id,'asset','AST-'); end if; return new; end $function$
;
-- public.mizan_assign_customer_number(); owner=postgres; md5=fb86e32bef26c362761161dcb070a0cb; chars=356
CREATE OR REPLACE FUNCTION public.mizan_assign_customer_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.customer_number),'') is null then new.customer_number:=public.mizan_next_project_code(new.project_id,'customer','CUS-'); end if; return new; end $function$
;
-- public.mizan_assign_fault_number(); owner=postgres; md5=8a1f71c80c25f3effda57aff5c0d5841; chars=344
CREATE OR REPLACE FUNCTION public.mizan_assign_fault_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.fault_number),'') is null then new.fault_number:=public.mizan_next_project_code(new.project_id,'fault','FLT-'); end if; return new; end $function$
;
-- public.mizan_assign_field_task_number(); owner=postgres; md5=dcb45360aaba2a0b318f0ef0d3fbd6d6; chars=353
CREATE OR REPLACE FUNCTION public.mizan_assign_field_task_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.task_number),'') is null then new.task_number:=public.mizan_next_project_code(new.project_id,'field_task','TASK-'); end if; return new; end $function$
;
-- public.mizan_assign_invoice_number(); owner=postgres; md5=a795159debf6e87b5a575e1859de2036; chars=352
CREATE OR REPLACE FUNCTION public.mizan_assign_invoice_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.invoice_number),'') is null then new.invoice_number:=public.mizan_next_project_code(new.project_id,'invoice','INV-'); end if; return new; end $function$
;
-- public.mizan_assign_meter_number(); owner=postgres; md5=11940a94265d18b2edf3f2f6c91b7186; chars=344
CREATE OR REPLACE FUNCTION public.mizan_assign_meter_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.meter_number),'') is null then new.meter_number:=public.mizan_next_project_code(new.project_id,'meter','MTR-'); end if; return new; end $function$
;
-- public.mizan_assign_operational_number(); owner=postgres; md5=b50decc506a2dae5301d7c95c5aac3ef; chars=2176
CREATE OR REPLACE FUNCTION public.mizan_assign_operational_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
begin
  if tg_table_name = 'wells' and nullif(trim(new.code), '') is null then
    new.code := public.mizan_next_project_code(new.project_id, 'well', 'WELL-');
  elsif tg_table_name = 'pumps' and nullif(trim(new.code), '') is null then
    new.code := public.mizan_next_project_code(new.project_id, 'pump', 'PUMP-');
  elsif tg_table_name = 'tanks' and nullif(trim(new.code), '') is null then
    new.code := public.mizan_next_project_code(new.project_id, 'tank', 'TANK-');
  elsif tg_table_name = 'assets' and nullif(trim(new.asset_code), '') is null then
    new.asset_code := public.mizan_next_project_code(new.project_id, 'asset', 'AST-');
  elsif tg_table_name = 'customers' and nullif(trim(new.customer_number), '') is null then
    new.customer_number := public.mizan_next_project_code(new.project_id, 'customer', 'CUS-');
  elsif tg_table_name = 'meters' and nullif(trim(new.meter_number), '') is null then
    new.meter_number := public.mizan_next_project_code(new.project_id, 'meter', 'MTR-');
  elsif tg_table_name = 'faults' and nullif(trim(new.fault_number), '') is null then
    new.fault_number := public.mizan_next_project_code(new.project_id, 'fault', 'FLT-');
  elsif tg_table_name = 'maintenance_work_orders' and nullif(trim(new.work_order_number), '') is null then
    new.work_order_number := public.mizan_next_project_code(new.project_id, 'work_order', 'WO-');
  elsif tg_table_name = 'service_interruptions' and nullif(trim(new.interruption_number), '') is null then
    new.interruption_number := public.mizan_next_project_code(new.project_id, 'interruption', 'INT-');
  elsif tg_table_name = 'field_tasks' and nullif(trim(new.task_number), '') is null then
    new.task_number := public.mizan_next_project_code(new.project_id, 'field_task', 'TASK-');
  elsif tg_table_name = 'invoices' and nullif(trim(new.invoice_number), '') is null then
    new.invoice_number := public.mizan_next_project_code(new.project_id, 'invoice', 'INV-');
  end if;
  return new;
end;
$function$
;
-- public.mizan_assign_pump_number(); owner=postgres; md5=3998764de5081e2d3a6e7b8bc6bedc02; chars=327
CREATE OR REPLACE FUNCTION public.mizan_assign_pump_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.code),'') is null then new.code:=public.mizan_next_project_code(new.project_id,'pump','PUMP-'); end if; return new; end $function$
;
-- public.mizan_assign_tank_number(); owner=postgres; md5=d286c0958b269ee23d1987458aef9f28; chars=327
CREATE OR REPLACE FUNCTION public.mizan_assign_tank_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.code),'') is null then new.code:=public.mizan_next_project_code(new.project_id,'tank','TANK-'); end if; return new; end $function$
;
-- public.mizan_assign_well_number(); owner=postgres; md5=1745e7046e9ac36d0789a34df163f195; chars=327
CREATE OR REPLACE FUNCTION public.mizan_assign_well_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.code),'') is null then new.code:=public.mizan_next_project_code(new.project_id,'well','WELL-'); end if; return new; end $function$
;
-- public.mizan_assign_work_order_number(); owner=postgres; md5=d2c13fe04b8b3ed88ce5de0a4d0479e9; chars=363
CREATE OR REPLACE FUNCTION public.mizan_assign_work_order_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$ begin if nullif(trim(new.work_order_number),'') is null then new.work_order_number:=public.mizan_next_project_code(new.project_id,'work_order','WO-'); end if; return new; end $function$
;
-- private.mizan_bill_reviewed_reading(); owner=postgres; md5=d25ea15f8d7fe2303fcdd1e35cd6ea21; chars=549
CREATE OR REPLACE FUNCTION private.mizan_bill_reviewed_reading()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.status in ('void','exception') then
    raise exception 'READING_NOT_BILLABLE' using errcode = '23514';
  end if;
  -- Derive the period from the source reading and tenant timezone, not review time.
  -- The engine locks the reading and reuses an existing source-bound invoice.
  perform private.mizan_issue_invoice_for_reading(new.id, null, null);
  return new;
end;
$function$
;
-- public.mizan_create_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_asset_id uuid, p_well_id uuid, p_pump_id uuid); owner=postgres; md5=f656985d2a5c85bd4ceb049057645d61; chars=2223
CREATE OR REPLACE FUNCTION public.mizan_create_work_order(p_project_id uuid, p_description text, p_type text DEFAULT 'corrective'::text, p_priority text DEFAULT 'medium'::text, p_assigned_to text DEFAULT NULL::text, p_scheduled_date date DEFAULT NULL::date, p_fault_id uuid DEFAULT NULL::uuid, p_asset_id uuid DEFAULT NULL::uuid, p_well_id uuid DEFAULT NULL::uuid, p_pump_id uuid DEFAULT NULL::uuid)
 RETURNS maintenance_work_orders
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
$function$
;
-- public.mizan_create_targeted_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid); owner=postgres; md5=f754a6721b33059f37945d4479ac6fdb; chars=1876
CREATE OR REPLACE FUNCTION public.mizan_create_targeted_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid)
 RETURNS maintenance_work_orders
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
    WHERE id=v_order.id AND p_project_id=p_project_id
    RETURNING * INTO v_order;
  END IF;
  RETURN v_order;
END;
$function$
;
-- public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_to text, p_scheduled_date date); owner=postgres; md5=378de647178110b48cc449fe5283e709; chars=349
CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_to text, p_scheduled_date date DEFAULT NULL::date)
 RETURNS maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  RAISE EXCEPTION 'WORK_ORDER_TEXT_ASSIGNMENT_DISABLED' USING ERRCODE='42501';
END;
$function$
;
-- public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_user_id uuid, p_scheduled_date date); owner=postgres; md5=36eaadda4dfb414999ef8a45828ddf8f; chars=2241
CREATE OR REPLACE FUNCTION public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_user_id uuid, p_scheduled_date date DEFAULT NULL::date)
 RETURNS maintenance_work_orders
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
$function$
;
-- public.mizan_cancel_interruption_evidence_upload_intent(p_intent_id uuid); owner=postgres; md5=df5b6c271120e0f124f01736e00f7ac1; chars=1443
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
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
  if not private.mizan_can_access_project(v_intent.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_intent.status in ('committed','deleted','cleanup_claimed') then raise exception 'EVIDENCE_INTENT_NOT_CANCELLABLE'; end if;
  if v_intent.status not in ('prepared','uploading') then return to_jsonb(v_intent); end if;

  update public.interruption_evidence_upload_intents
  set status = 'cancelled',cancelled_at = now(),updated_at = now()
  where id = v_intent.id
  returning * into v_intent;

  return to_jsonb(v_intent);
end;
$function$
;
-- public.mizan_capture_interruption_meter_reading(p_interruption_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_notes text, p_evidence_phase text, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text); owner=postgres; md5=6b1ad2257ae48fd393d18deb1383f214; chars=5962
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
$function$
;
-- public.mizan_central_admin_activity(p_project_id uuid); owner=postgres; md5=47dd16c52ece4a7edde1d3ea07af98cd; chars=1755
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
      where t.parent_tenant_id=parent_id and t.tenant_type='sub_tenant' and (p_project_id is null or p.id=p_project_id)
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
$function$
;
-- public.mizan_claim_interruption_evidence_upload_cleanup(p_intent_id uuid); owner=postgres; md5=58811721e58c7667da978cfad974de47; chars=4216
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
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  -- Keep the same lock order as create/finalize: interruption first, then intent.
  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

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
$function$
;
-- public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date); owner=postgres; md5=5400d0ed7046999408fd78f0488c2777; chars=7550
CREATE OR REPLACE FUNCTION public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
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
  IF actor IS NULL THEN
    RAISE EXCEPTION 'AUTH_REQUIRED' USING ERRCODE = '42501';
  END IF;
  IF p_project_id IS NULL OR private.mizan_user_role() IS DISTINCT FROM 'project_manager'
    OR private.mizan_can_write_project(p_project_id, 'mizan_project_period_closures', 'insert') IS NOT TRUE
    OR NOT EXISTS (
      SELECT 1 FROM public.projects p
      JOIN public.tenants t ON t.id = p.tenant_id AND t.status = 'active'
      JOIN public.profiles u ON u.id = actor AND u.project_id = p.id AND u.tenant_id = p.tenant_id
      WHERE p.id = p_project_id AND p.status = 'active'
    )
  THEN RAISE EXCEPTION 'PERIOD_CLOSURE_FORBIDDEN' USING ERRCODE = '42501'; END IF;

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
      AND w.closed_at >= starts_at AND w.closed_at < ends_at)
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
    project_id, period_start, period_end, closed_at, closed_by, previous_closure_id, opening_source, closing_result, carry_forward
  ) VALUES (
    p_project_id, p_period_start, p_period_end, observed_at, actor, previous.id,
    CASE WHEN previous.id IS NULL THEN jsonb_build_object('kind','initial_project_period','project_id',p_project_id,'period_start',p_period_start)
      ELSE jsonb_build_object('kind','previous_closure','previous_closure_id',previous.id) END,
    result, continuing
  ) RETURNING * INTO closure;

  PERFORM private.mizan_write_audit(p_project_id, 'PROJECT_PERIOD_CLOSED', 'mizan_project_period_closures', closure.id,
    NULL, jsonb_build_object('period_start',p_period_start,'period_end',p_period_end,'previous_closure_id',previous.id), NULL, 'success');
  RETURN to_jsonb(closure);
END;
$function$
;
-- public.mizan_close_work_order(p_work_order_id uuid, p_notes text); owner=postgres; md5=1b92872fefdb5082c736a9b7a88e56ff; chars=1808
CREATE OR REPLACE FUNCTION public.mizan_close_work_order(p_work_order_id uuid, p_notes text DEFAULT NULL::text)
 RETURNS maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_wo public.maintenance_work_orders; v_role text;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  v_role:=private.mizan_user_role();
  if not (v_role='project_manager' or private.mizan_is_platform_admin()) then raise exception 'WORK_ORDER_CLOSURE_FORBIDDEN'; end if;
  select * into v_wo from public.maintenance_work_orders where id=p_work_order_id for update;
  if v_wo.id is null then raise exception 'WORK_ORDER_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_wo.project_id) then raise exception 'WORK_ORDER_PROJECT_FORBIDDEN'; end if;
  if v_wo.status <> 'completed' then raise exception 'WORK_ORDER_MUST_BE_COMPLETED_BEFORE_CLOSURE'; end if;
  update public.maintenance_work_orders
  set status='closed',
      closed_at=coalesce(closed_at,now()),
      closed_by=coalesce(closed_by,auth.uid()),
      notes=case when p_notes is not null then nullif(trim(p_notes),'') else notes end
  where id=p_work_order_id returning * into v_wo;
  if v_wo.fault_id is not null then
    update public.faults
       set status='closed',
           resolved_at=coalesce(resolved_at,coalesce(v_wo.completed_date,now())),
           resolution_notes=coalesce(nullif(trim(p_notes),''),resolution_notes)
     where id=v_wo.fault_id and status <> 'closed';
  end if;
  perform private.mizan_write_audit(v_wo.project_id,'WORK_ORDER_CLOSED','maintenance_work_order',v_wo.id,null,
    jsonb_build_object('work_order_number',v_wo.work_order_number,'closed_at',v_wo.closed_at,'closed_by',v_wo.closed_by),
    null,'success');
  return v_wo;
end; $function$
;
-- public.mizan_complete_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid); owner=postgres; md5=1f5cc924dea392da0cce43bbe090eecb; chars=2458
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
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by <> auth.uid()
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
$function$
;
-- public.mizan_create_interruption_evidence_upload_intent(p_interruption_id uuid, p_evidence_phase text, p_idempotency_key uuid, p_expected_size bigint, p_expected_content_type text, p_reading_value numeric, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric); owner=postgres; md5=45976866a5f8579957523c45efcb5660; chars=6055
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
$function$
;
-- public.mizan_fail_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid, p_error text); owner=postgres; md5=2a3a5dd2a4023aa63e37c34026185439; chars=1461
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
  for update;
  if v_intent.id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;
  if v_intent.cleanup_claimed_by <> auth.uid()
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
$function$
;
-- public.mizan_finalize_interruption_evidence_upload_intent(p_intent_id uuid); owner=postgres; md5=00b198c871904ad11737a6da2f386d86; chars=4102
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
  where id = p_intent_id;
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
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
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
  where id = p_intent_id;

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
$function$
;
-- public.mizan_get_project_period_closure(p_project_id uuid, p_period_start date); owner=postgres; md5=598cb695304c2f2b8a6f43dd17ca3b46; chars=1169
CREATE OR REPLACE FUNCTION public.mizan_get_project_period_closure(p_project_id uuid, p_period_start date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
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
    'closure', CASE WHEN closure.id IS NOT NULL THEN to_jsonb(closure) END,
    'opening', CASE WHEN previous.id IS NOT NULL THEN jsonb_build_object(
      'previous_closure_id', previous.id, 'period_start', p_period_start, 'state', previous.carry_forward) END
  );
END;
$function$
;
-- public.mizan_log_ai_interaction(p_project_id uuid, p_question text, p_answer text, p_model text, p_success boolean, p_error_message text); owner=postgres; md5=eeeb468ac3b3b28b5b8da4e88d01eefb; chars=1345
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

  if p_project_id is null or not private.mizan_can_access_project(p_project_id) then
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
$function$
;
-- public.mizan_mark_interruption_evidence_upload_started(p_intent_id uuid); owner=postgres; md5=34378eb5f0b713b17b893b74dab83fee; chars=1748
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
  where id = p_intent_id;
  if v_interruption_id is null then raise exception 'EVIDENCE_INTENT_NOT_FOUND'; end if;

  perform 1 from public.service_interruptions where id = v_interruption_id for update;
  select * into v_intent
  from public.interruption_evidence_upload_intents
  where id = p_intent_id
  for update;

  if v_intent.actor_user_id <> auth.uid() then raise exception 'EVIDENCE_INTENT_FORBIDDEN'; end if;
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
$function$
;
-- public.mizan_operational_report(p_project_id uuid, p_period_start date, p_period_end date); owner=postgres; md5=6b3ac56d1b87966254d72bd11d93ee6c; chars=8144
CREATE OR REPLACE FUNCTION public.mizan_operational_report(p_project_id uuid, p_period_start date, p_period_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
end;$function$
;
-- public.mizan_record_work_order_execution(p_work_order_id uuid, p_downtime_hours numeric, p_parts_used text, p_cost numeric, p_notes text); owner=postgres; md5=574a038b8845b109b7ad48b0dce41891; chars=3194
CREATE OR REPLACE FUNCTION public.mizan_record_work_order_execution(p_work_order_id uuid, p_downtime_hours numeric DEFAULT NULL::numeric, p_parts_used text DEFAULT NULL::text, p_cost numeric DEFAULT 0, p_notes text DEFAULT NULL::text)
 RETURNS maintenance_work_orders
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
$function$
;
-- public.mizan_restore_service_interruption(p_interruption_id uuid, p_restart_reading_id uuid, p_coverage_benchmark_lpd numeric); owner=postgres; md5=f75d14d7aec0b9c44982def52ae74835; chars=3131
CREATE OR REPLACE FUNCTION public.mizan_restore_service_interruption(p_interruption_id uuid, p_restart_reading_id uuid DEFAULT NULL::uuid, p_coverage_benchmark_lpd numeric DEFAULT NULL::numeric)
 RETURNS service_interruptions
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_i public.service_interruptions;
  v_r public.water_production_readings;
  v_pump_rate numeric;
  v_duration_hours numeric;
  v_potential numeric;
  v_benchmark numeric;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if not private.mizan_has_permission('maintenance.execute') then
    raise exception 'INTERRUPTION_RESTORE_FORBIDDEN';
  end if;

  select * into v_i from public.service_interruptions where id=p_interruption_id for update;
  if v_i.id is null then raise exception 'INTERRUPTION_NOT_FOUND'; end if;
  if not private.mizan_can_access_project(v_i.project_id) then raise exception 'INTERRUPTION_PROJECT_FORBIDDEN'; end if;
  if v_i.status in ('restored','closed') then raise exception 'INTERRUPTION_ALREADY_RESTORED'; end if;

  if p_restart_reading_id is not null then
    select * into v_r
    from public.water_production_readings
    where id=p_restart_reading_id
      and project_id=v_i.project_id
      and production_meter_id=v_i.production_meter_id;
    if v_r.id is null then raise exception 'RESTART_READING_MISMATCH'; end if;
    if v_r.captured_at < v_i.started_at then raise exception 'RESTART_READING_BEFORE_START'; end if;
  end if;

  select p.flow_rate_m3_h into v_pump_rate
  from public.pumps p
  where p.id=v_i.pump_id and p.project_id=v_i.project_id;

  v_duration_hours := greatest(0,extract(epoch from (coalesce(v_r.captured_at,now())-v_i.started_at))/3600.0);
  if v_pump_rate is not null and v_pump_rate > 0 then
    v_potential := round((v_pump_rate*v_duration_hours)::numeric,3);
  else
    v_potential := null;
  end if;

  v_benchmark := coalesce(p_coverage_benchmark_lpd,v_i.coverage_benchmark_lpd);
  if v_benchmark is not null and v_benchmark > 0 and v_potential is not null then
    v_i.coverage_benchmark_lpd := v_benchmark;
  end if;

  update public.service_interruptions
  set status='restored',
      restored_at=coalesce(v_r.captured_at,now()),
      restored_by=auth.uid(),
      restart_reading_id=coalesce(p_restart_reading_id,restart_reading_id),
      potentially_affected_production_m3=v_potential,
      coverage_benchmark_lpd=v_benchmark,
      coverage_equivalent_person_days=case
        when v_benchmark is not null and v_benchmark > 0 and v_potential is not null
        then round((v_potential*1000.0/v_benchmark)::numeric,2)
        else null
      end
  where id=v_i.id
  returning * into v_i;

  perform private.mizan_write_audit(
    v_i.project_id,'SERVICE_INTERRUPTION_RESTORED','service_interruption',v_i.id,null,
    jsonb_build_object(
      'interruption_number',v_i.interruption_number,
      'restored_at',v_i.restored_at,
      'restart_reading_id',v_i.restart_reading_id,
      'potentially_affected_production_m3',v_i.potentially_affected_production_m3
    ),null,'success'
  );

  return v_i;
end;
$function$
;
-- public.mizan_review_payment(p_payment_id uuid, p_decision text, p_reason text); owner=postgres; md5=70bb4393aeb9a716fabb8f36396dbff0; chars=4176
CREATE OR REPLACE FUNCTION public.mizan_review_payment(p_payment_id uuid, p_decision text, p_reason text DEFAULT NULL::text)
 RETURNS payments
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  pay public.payments%rowtype;
  inv public.invoices%rowtype;
  new_paid numeric;
  new_balance numeric;
  new_status text;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED';
  end if;

  if private.mizan_user_role() is distinct from 'project_manager' then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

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
  where id = p_payment_id
  for update;

  if not found then
    raise exception 'PAYMENT_NOT_FOUND';
  end if;

  if not private.mizan_has_permission('collection.approve')
     or not private.mizan_can_write_project(pay.project_id, 'payments', 'update')
  then
    raise exception 'PAYMENT_APPROVAL_FORBIDDEN';
  end if;

  if pay.recorded_by = (select auth.uid()) then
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
$function$
;
-- public.mizan_update_work_order_status(p_work_order_id uuid, p_status text, p_notes text); owner=postgres; md5=9f7acd34c6d54019199e265017ebb6ed; chars=1516
CREATE OR REPLACE FUNCTION public.mizan_update_work_order_status(p_work_order_id uuid, p_status text, p_notes text DEFAULT NULL::text)
 RETURNS maintenance_work_orders
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_wo public.maintenance_work_orders;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_status not in ('open','in_progress','cancelled','review_required') then
    raise exception 'INVALID_WORK_ORDER_STATUS';
  end if;

  select * into v_wo from public.maintenance_work_orders where id=p_work_order_id for update;
  if v_wo.id is null then raise exception 'WORK_ORDER_NOT_FOUND'; end if;
  if not private.mizan_can_write_project(v_wo.project_id,'maintenance_work_orders','update') then
    raise exception 'WORK_ORDER_UPDATE_FORBIDDEN';
  end if;
  if v_wo.status in ('completed','closed') then
    raise exception 'COMPLETED_WORK_ORDER_IMMUTABLE';
  end if;
  if p_status='in_progress' and nullif(trim(coalesce(v_wo.assigned_to,'')),'') is null then
    raise exception 'WORK_ORDER_MUST_BE_ASSIGNED';
  end if;

  update public.maintenance_work_orders
  set status=p_status,
      notes=case when p_notes is not null then nullif(trim(p_notes),'') else notes end
  where id=p_work_order_id
  returning * into v_wo;

  perform private.mizan_write_audit(
    v_wo.project_id,'WORK_ORDER_STATUS_CHANGED','maintenance_work_order',v_wo.id,null,
    jsonb_build_object('status',p_status),null,'success'
  );
  return v_wo;
end;
$function$
;
-- public.mrx_capture_meter_reading(p_meter_id uuid, p_reading_value numeric, p_reading_date timestamp with time zone, p_reading_method text, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_ai_extracted_value numeric, p_ai_confidence numeric, p_ai_model text, p_notes text, p_client_capture_id uuid, p_detected_meter_number text); owner=postgres; md5=76051ad3f4dcedfa23f4c7fbe97828fa; chars=7527
CREATE OR REPLACE FUNCTION public.mrx_capture_meter_reading(p_meter_id uuid, p_reading_value numeric, p_reading_date timestamp with time zone DEFAULT NULL::timestamp with time zone, p_reading_method text DEFAULT 'photo'::text, p_image_url text DEFAULT NULL::text, p_gps_lat numeric DEFAULT NULL::numeric, p_gps_lng numeric DEFAULT NULL::numeric, p_gps_accuracy numeric DEFAULT NULL::numeric, p_ai_extracted_value numeric DEFAULT NULL::numeric, p_ai_confidence numeric DEFAULT NULL::numeric, p_ai_model text DEFAULT NULL::text, p_notes text DEFAULT NULL::text, p_client_capture_id uuid DEFAULT NULL::uuid, p_detected_meter_number text DEFAULT NULL::text)
 RETURNS meter_readings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_meter public.meters%rowtype; v_previous numeric;
  v_reading_date timestamptz; v_project_id uuid; v_customer_id uuid;
  v_reading public.meter_readings%rowtype; v_expected_serial text; v_detected_serial text; v_business_date date; v_timezone text;
begin
  if (select auth.uid()) is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_reading_value is null or p_reading_value<0 then raise exception 'INVALID_READING_VALUE'; end if;

  select * into v_meter from public.meters where id=p_meter_id for update;
  if not found then raise exception 'METER_NOT_FOUND'; end if;

  v_project_id:=v_meter.project_id;
  v_customer_id:=v_meter.customer_id;
  select coalesce(t.timezone, 'Asia/Aden') into v_timezone
  from public.projects p
  join public.tenants t on t.id = p.tenant_id
  where p.id = v_project_id;
  v_timezone := coalesce(v_timezone, 'Asia/Aden');
  v_expected_serial:=lower(regexp_replace(coalesce(v_meter.serial_number,''),'[^a-zA-Z0-9]+','','g'));
  v_detected_serial:=lower(regexp_replace(coalesce(p_detected_meter_number,''),'[^a-zA-Z0-9]+','','g'));

  if not private.mizan_has_permission('meter.capture')
     or not private.mizan_can_write_project(v_project_id,'meter_readings','insert')
  then raise exception 'METER_CAPTURE_FORBIDDEN'; end if;

  if p_client_capture_id is not null then
    select * into v_reading
    from public.meter_readings
    where client_capture_id=p_client_capture_id and meter_id=p_meter_id
    limit 1;
    if found then return v_reading; end if;
  end if;

  if v_meter.status<>'active' then raise exception 'METER_NOT_ACTIVE'; end if;
  if v_customer_id is null then raise exception 'METER_CUSTOMER_REQUIRED'; end if;
  if v_expected_serial='' then raise exception 'METER_SERIAL_REQUIRED'; end if;

  v_reading_date:=coalesce(p_reading_date,now());
  v_business_date:=(v_reading_date at time zone v_timezone)::date;

  if exists(
    select 1 from public.meter_readings mr
    where mr.meter_id=p_meter_id
      and mr.business_date=v_business_date
      and mr.status not in ('void','exception')
  ) then
    raise exception 'READING_ALREADY_EXISTS_FOR_DATE';
  end if;

  if exists(
    select 1 from public.customers c
    where c.id=v_customer_id
      and c.connection_date is not null
      and v_business_date<c.connection_date
  ) then
    raise exception 'READING_BEFORE_SERVICE_START';
  end if;

  if v_meter.installation_date is not null and v_business_date<v_meter.installation_date then
    raise exception 'READING_BEFORE_METER_INSTALLATION';
  end if;

  select mr.reading_value into v_previous
  from private.mizan_previous_billable_reading(v_project_id,p_meter_id,v_reading_date) mr;
  v_previous := coalesce(v_previous,private.mizan_meter_opening_value(v_project_id,p_meter_id));

  if p_reading_value<v_previous then
    raise exception 'READING_DECREASE_REQUIRES_EXCEPTION';
  end if;

  if p_ai_confidence is not null and (p_ai_confidence<0 or p_ai_confidence>100) then
    raise exception 'INVALID_AI_CONFIDENCE';
  end if;

  if lower(coalesce(p_reading_method,''))='photo' then
    if p_image_url is null or p_ai_extracted_value is null or p_ai_confidence is null or p_ai_model is null then
      raise exception 'PHOTO_OCR_REQUIRED';
    end if;
    if p_ai_confidence<70 then raise exception 'OCR_CONFIDENCE_TOO_LOW'; end if;
    if abs(p_reading_value-p_ai_extracted_value)>0.01 then raise exception 'READING_MUST_MATCH_OCR'; end if;
    if v_expected_serial<>v_detected_serial then raise exception 'METER_IDENTITY_MISMATCH'; end if;
  elsif lower(coalesce(p_reading_method,''))='manual_exception' then
    if not private.mizan_has_permission('meter.exception') then raise exception 'METER_EXCEPTION_FORBIDDEN'; end if;
    if nullif(trim(coalesce(p_notes,'')),'') is null then raise exception 'EXCEPTION_REASON_REQUIRED'; end if;
    if nullif(trim(coalesce(p_image_url,'')),'') is null then raise exception 'EXCEPTION_EVIDENCE_REQUIRED'; end if;
    if p_ai_extracted_value is not null
       or p_ai_confidence is not null
       or p_ai_model is not null
       or nullif(trim(coalesce(p_detected_meter_number,'')),'') is not null
    then raise exception 'MANUAL_EXCEPTION_OCR_METADATA_FORBIDDEN'; end if;
  else
    raise exception 'INVALID_READING_METHOD';
  end if;

  insert into public.meter_readings(
    meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,
    reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,ai_detected_meter_number,
    status,anomaly_flag,anomaly_reason,gps_lat,gps_lng,gps_accuracy,sync_status,reader_name,notes,client_capture_id,quality_review_status
  )
  values(
    p_meter_id,v_project_id,v_customer_id,p_reading_value,v_previous,p_reading_value-v_previous,
    v_reading_date,coalesce(nullif(p_reading_method,''),'photo'),p_image_url,p_ai_extracted_value,
    p_ai_confidence,p_ai_model,p_detected_meter_number,'recorded',false,null,p_gps_lat,p_gps_lng,
    p_gps_accuracy,'synced',(select p.full_name from public.profiles p where p.id=(select auth.uid())),
    p_notes,p_client_capture_id,'pending'
  )
  returning * into v_reading;

  -- Only mizan_sync_meter_after_invoice advances the meter after acceptance.
  -- A pending reading must not become the next capture's fallback.

  -- Only server-assessed routine captures have no human review requirement.
  -- Never acknowledge a flagged capture, including on client-key replay.
  if v_reading.anomaly_flag is false then
    update public.meter_readings
       set quality_review_status = 'confirmed',
           quality_reviewed_at = now(),
           quality_review_note = 'AUTO_CONFIRMED_BY_QUALITY_ENGINE'
     where id = v_reading.id and quality_review_status = 'pending'
     returning * into strict v_reading;
  end if;

  insert into public.audit_logs(
    table_name,record_id,action,user_id,actor_user_id,project_id,entity_type,entity_id,reason,result,before_data,after_data
  )
  values(
    'meter_readings',v_reading.id,'MRX_CAPTURE',(select auth.uid()),(select auth.uid()),v_project_id,
    'meter_reading',v_reading.id,
    case when lower(coalesce(p_reading_method,''))='manual_exception' then p_notes else null end,
    'recorded',
    jsonb_build_object('previous_reading',v_previous,'client_capture_id',p_client_capture_id),
    jsonb_build_object(
      'reading_value',p_reading_value,'reading_method',p_reading_method,'reading_date',v_reading_date,
      'status','recorded','quality_review_status',v_reading.quality_review_status,'ai_confidence',p_ai_confidence,'ai_model',p_ai_model,
      'detected_serial_number',p_detected_meter_number,
      'gps_lat',p_gps_lat,'gps_lng',p_gps_lng,'gps_accuracy',p_gps_accuracy,
      'client_capture_id',p_client_capture_id
    )
  );

  return v_reading;
end;
$function$
;
-- public.mrx_review_meter_reading(p_reading_id uuid, p_decision text, p_note text); owner=postgres; md5=2b2f08773fc27d6a4143a514e8b519b0; chars=2383
CREATE OR REPLACE FUNCTION public.mrx_review_meter_reading(p_reading_id uuid, p_decision text, p_note text DEFAULT NULL::text)
 RETURNS meter_readings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_reading public.meter_readings%rowtype;
  v_status text;
  v_uid uuid := (select auth.uid());
  v_previous_review_status text;
begin
  if v_uid is null then raise exception 'AUTH_REQUIRED'; end if;

  if (private.mizan_user_role() in ('project_manager','platform_admin')) is not true then
    raise exception 'REVIEW_FORBIDDEN' using errcode = '42501';
  end if;

  v_status := lower(trim(coalesce(p_decision,'')));
  if v_status not in ('approved','confirmed','rejected','waived') then
    raise exception 'INVALID_QUALITY_REVIEW_DECISION';
  end if;

  select * into v_reading
  from public.meter_readings
  where id = p_reading_id
    and private.mizan_can_access_project(project_id) is true
  for update;

  if not found then
    raise exception 'REVIEW_FORBIDDEN' using errcode = '42501';
  end if;
  if v_reading.quality_review_status <> 'pending' then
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
$function$
;
-- public.mizan_central_supervisory_report(p_period_start date, p_period_end date, p_project_id uuid, p_district_id uuid); owner=postgres; md5=84b25c8a36bfbd4b3b23a92826ca4062; chars=3471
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

  return query
  select jsonb_build_object(
    'project_id', p.id, 'project_name', p.name_ar, 'district', d.name_ar, 'district_id', p.district_id,
    'design_capacity_m3_day', p.design_capacity, 'days', p_period_end-p_period_start,
    'billed_consumption_m3', (
      select sum(i.consumption_m3) from public.invoices i where i.project_id=p.id and i.status <> 'void'
        and i.billing_period_start >= p_period_start and i.billing_period_end <= p_period_end
    ),
    'operation', public.mizan_operational_report(p.id,p_period_start,p_period_end)
      || jsonb_build_object('maintenance_cost',(
        select case when count(w.cost)=count(*) then sum(w.cost) end
        from public.maintenance_work_orders w where w.project_id=p.id and w.completed_date>=v_start and w.completed_date<v_end
      )),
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
    'period_closed', exists (select 1 from private.mizan_project_period_closures c
      where c.project_id=p.id and c.period_start=p_period_start and c.period_end=p_period_end)
  )
  from public.projects p
  join public.tenants t on t.id=p.tenant_id
  left join public.districts d on d.id=p.district_id
  where t.parent_tenant_id=v_parent and t.tenant_type='sub_tenant' and t.status='active' and p.status='active'
    and (p_project_id is null or p_project_id=p.id) and (p_district_id is null or p_district_id=p.district_id)
  order by p.name_ar,p.id;
end;
$function$
;
-- Part 1B: Drop functions absent before migration; reverse dependency order.
DROP FUNCTION IF EXISTS private.mizan_signal_completed_cycle();
DROP FUNCTION IF EXISTS public.mizan_check_period_closure_readiness(uuid,date);
DROP FUNCTION IF EXISTS public.mizan_check_period_closure_readiness(uuid,date,date);
DROP FUNCTION IF EXISTS private.mizan_guard_fault_restoration(uuid,uuid);
DROP FUNCTION IF EXISTS private.mizan_authorize_period_close(uuid);
DROP FUNCTION IF EXISTS private.mizan_period_end_receivables(uuid,date);
DROP FUNCTION IF EXISTS private.mizan_require_project_manager(text);

-- Part 3: Restore exact expanded ACLs for original list AND all affected private/public routines.
-- Source: pg_proc.proacl, proowner, aclexplode. All baseline ACLs are explicit; all grantors/owners postgres.
-- Reconcile differences only; unexpected non-owner grantors abort rather than cascade.
DO $restore_acl$
DECLARE
  r record;
  g record;
  f oid;
  cur_acl aclitem[];
  target_acl aclitem[];
  role_sql text;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private._mizan_operational_metrics(uuid, date, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_assert_billing_date_open(uuid, timestamp with time zone)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_assess_meter_reading_quality()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_audit_row_change()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_auth_email_changed()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_bill_reviewed_reading()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_bind_invoice_source_reading()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_block_audit_mutation()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_calculate_consumption_fee(uuid, numeric)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_calculate_consumption_fee_for_period(uuid, numeric, integer)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_can_access_project(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_can_manage_project_user(uuid)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_can_write_project(uuid, text, text)', '{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}', 'postgres'),
    ('private.mizan_clear_must_change_password(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_commit_interruption_evidence_intent()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_create_slot(uuid, uuid, text, text, text, uuid)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_current_receivables(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_evidence_project_id(text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_expire_slots(uuid, text, text)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_accepted_production_evidence()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_closed_billing_period()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_committed_interruption_intent()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_invoice_calculation_snapshot()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_measured_tank_level()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_payment_invoice()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_pending_period_receipts()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_pending_readings(uuid, date, date)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_print_identity_snapshot()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_guard_reading_chain()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_has_permission(text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_household_history_sync()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_household_members_for_date(uuid, date)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_interruption_evidence_cleanup_allowed(text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_interruption_evidence_object_metadata(text)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_interruption_evidence_object_version_count(text)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_interruption_evidence_upload_allowed(text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_invoice_tier_snapshot(uuid, numeric, integer, integer)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_is_platform_admin()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_issue_invoice_for_reading(uuid, date, date)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_meter_opening_value(uuid, uuid)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_previous_billable_reading(uuid, uuid, timestamp with time zone)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_profile_email_changed()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_receivables_as_of_date(uuid, uuid, date)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_refresh_email(text, boolean)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_reject_evidence_truncate()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_reject_period_closure_mutation()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_restricted_signup_role(jsonb, jsonb)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_slot_email_changed()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_slot_project_scope(uuid)', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_sync_meter_after_invoice()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_sync_meter_reading_quality_review_status()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_tank_storage_delta(uuid, timestamp with time zone, timestamp with time zone)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_touch_updated_at()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_user_must_change_password()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_user_project_id()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_user_role()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_user_tenant_id()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('private.mizan_validate_production_cycle_observation_order()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_validate_production_measurement_scope()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_validate_production_observation_time()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_validate_profile_role_change()', '{postgres=X/postgres}', 'postgres'),
    ('private.mizan_write_audit(uuid, text, text, uuid, jsonb, jsonb, text, text)', '{postgres=X/postgres}', 'postgres'),
    ('public.get_user_project_id()', '{postgres=X/postgres,service_role=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.handle_new_user()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.is_super_admin()', '{postgres=X/postgres,service_role=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_add_meter_to_customer(uuid, uuid, text, text, integer, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_assign_asset_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_customer_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_fault_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_field_task_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_invoice_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_meter_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_operational_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_pump_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_tank_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_well_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_assign_work_order(uuid, text, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_assign_work_order(uuid, uuid, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_assign_work_order_number()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_cancel_interruption_evidence_upload_intent(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamp with time zone, text, numeric, numeric, numeric, text, text, text, numeric, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_central_admin_activity(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_central_supervisory_report(date, date, uuid, uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_claim_interruption_evidence_upload_cleanup(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_claim_subtenant_user_slot(text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_close_project_period(uuid, date, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_close_work_order(uuid, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_complete_password_change()', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_create_customer_with_meter(uuid, text, text, text, text, text, integer, text, text, text, integer, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_create_invoice(uuid, uuid, uuid, date, date)', '{postgres=X/postgres}', 'postgres'),
    ('public.mizan_create_subtenant(text, text, text)', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_create_tariff_with_tiers(uuid, text, text, numeric, numeric, numeric, integer, jsonb)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_finalize_interruption_evidence_upload_intent(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_get_project_period_closure(uuid, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_list_project_users(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_log_ai_interaction(uuid, text, text, text, boolean, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_manage_project_user_profile(uuid, text, text, boolean)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_mark_interruption_evidence_upload_started(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_mark_work_order_memo_issued(uuid)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_next_project_code(uuid, text, text)', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_operational_report(uuid, date, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_record_payment(uuid, numeric, text, text, text)', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_register_asset(uuid, text, text, text, text, text, text, text, numeric, numeric, date, date)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_register_water_production_meter(uuid, uuid, uuid, text, text, numeric, date, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_report_fault(uuid, text, text, text, uuid, uuid, uuid)', '{postgres=X/postgres}', 'postgres'),
    ('public.mizan_report_fault_with_impact(uuid, text, text, text, uuid, uuid, uuid, boolean, text, timestamp with time zone, text, text, text, uuid, numeric)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_report_service_interruption(uuid, text, text, text, text, text, timestamp with time zone, integer, numeric)', '{postgres=X/postgres}', 'postgres'),
    ('public.mizan_restore_service_interruption(uuid, uuid, numeric)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_review_payment(uuid, text, text)', '{postgres=X/postgres,authenticated=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.mizan_start_pump_operation_cycle(uuid, uuid, timestamp with time zone, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_stop_pump_operation_cycle(uuid, uuid, timestamp with time zone, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mizan_update_service_interruption_status(uuid, text, text)', '{postgres=X/postgres}', 'postgres'),
    ('public.mizan_update_work_order_status(uuid, text, text)', '{postgres=X/postgres}', 'postgres'),
    ('public.mrx_capture_meter_reading(uuid, numeric, timestamp with time zone, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.mrx_review_meter_reading(uuid, text, text)', '{postgres=X/postgres,authenticated=X/postgres}', 'postgres'),
    ('public.next_project_seq_number(text, uuid)', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.next_seq_number(text)', '{postgres=X/postgres,service_role=X/postgres}', 'postgres'),
    ('public.set_meter_reading_business_date()', '{postgres=X/postgres,service_role=X/postgres}', 'postgres')
  ) AS v(sig,raw_acl,owner_name)
  LOOP
    f := to_regprocedure(r.sig);
    IF f IS NULL THEN RAISE EXCEPTION 'MISSING_BASELINE_FUNCTION: %',r.sig; END IF;
    SELECT COALESCE(p.proacl,acldefault('f',p.proowner)) INTO cur_acl
    FROM pg_proc p WHERE p.oid=f AND pg_get_userbyid(p.proowner)=r.owner_name;
    IF NOT FOUND THEN RAISE EXCEPTION 'FUNCTION_OWNER_DRIFT: %',r.sig; END IF;
    target_acl := r.raw_acl::aclitem[];
    IF EXISTS (SELECT 1 FROM aclexplode(cur_acl) a WHERE pg_get_userbyid(a.grantor)<>r.owner_name) THEN
      RAISE EXCEPTION 'UNREVIEWED_GRANTOR: %',r.sig;
    END IF;
    FOR g IN SELECT a.* FROM aclexplode(cur_acl) a
      WHERE NOT EXISTS (SELECT 1 FROM aclexplode(target_acl) b
        WHERE b.grantor=a.grantor AND b.grantee=a.grantee AND b.privilege_type=a.privilege_type)
    LOOP
      role_sql := CASE WHEN g.grantee=0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee)) END;
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM %s RESTRICT',r.sig,role_sql);
    END LOOP;
    SELECT COALESCE(p.proacl,acldefault('f',p.proowner)) INTO cur_acl FROM pg_proc p WHERE p.oid=f;
    FOR g IN SELECT a.* FROM aclexplode(cur_acl) a JOIN aclexplode(target_acl) b
      USING (grantor,grantee,privilege_type) WHERE a.is_grantable AND NOT b.is_grantable
    LOOP
      role_sql := CASE WHEN g.grantee=0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee)) END;
      EXECUTE format('REVOKE GRANT OPTION FOR EXECUTE ON FUNCTION %s FROM %s RESTRICT',r.sig,role_sql);
    END LOOP;
    SELECT COALESCE(p.proacl,acldefault('f',p.proowner)) INTO cur_acl FROM pg_proc p WHERE p.oid=f;
    FOR g IN SELECT b.* FROM aclexplode(target_acl) b
      WHERE NOT EXISTS (SELECT 1 FROM aclexplode(cur_acl) a
        WHERE a.grantor=b.grantor AND a.grantee=b.grantee AND a.privilege_type=b.privilege_type
          AND (a.is_grantable OR NOT b.is_grantable))
    LOOP
      role_sql := CASE WHEN g.grantee=0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee)) END;
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO %s%s',r.sig,role_sql,
                     CASE WHEN g.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END);
    END LOOP;
    SELECT p.proacl INTO cur_acl FROM pg_proc p WHERE p.oid=f;
    IF cur_acl IS NULL OR EXISTS (
      (SELECT * FROM aclexplode(cur_acl) EXCEPT SELECT * FROM aclexplode(target_acl))
      UNION ALL
      (SELECT * FROM aclexplode(target_acl) EXCEPT SELECT * FROM aclexplode(cur_acl))
    ) THEN RAISE EXCEPTION 'FUNCTION_ACL_RESTORE_FAILED: %',r.sig; END IF;
  END LOOP;
END;
$restore_acl$;

-- Part 4: Restore audit_logs table ACL; storage.objects and realtime.messages ACLs are verified, not rewritten.
-- Source: pg_class.relacl with schema-qualified lookup and aclexplode.
-- Baseline audit_logs: {postgres=arwdDxtm/postgres,authenticated=rm/postgres,service_role=arwdDxtm/postgres}
-- MAINTAIN and SELECT were not revoked by the forward migration; preserve them.
GRANT INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
ON TABLE public.audit_logs TO service_role;

DO $verify_table_acl$
DECLARE
  r record;
  current_acl aclitem[];
  expected_acl aclitem[];
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('public.audit_logs','{postgres=arwdDxtm/postgres,authenticated=rm/postgres,service_role=arwdDxtm/postgres}'),
    ('storage.objects','{supabase_storage_admin=a*r*w*d*D*x*t*m*/supabase_storage_admin,service_role=arwdDxtm/supabase_storage_admin,authenticated=arwd/supabase_storage_admin,anon=arwd/supabase_storage_admin,postgres=a*r*w*d*D*x*t*m*/supabase_storage_admin}'),
    ('realtime.messages','{supabase_realtime_admin=arwdDxtm/supabase_realtime_admin,postgres=a*r*wdDxtm/supabase_realtime_admin,dashboard_user=arwdDxtm/supabase_realtime_admin,anon=arw/supabase_realtime_admin,authenticated=arw/supabase_realtime_admin,service_role=arw/supabase_realtime_admin}')
  ) AS v(rel,raw_acl)
  LOOP
    SELECT relacl INTO current_acl FROM pg_class WHERE oid=to_regclass(r.rel);
    expected_acl := r.raw_acl::aclitem[];
    IF current_acl IS NULL OR EXISTS (
      (SELECT * FROM aclexplode(current_acl) EXCEPT SELECT * FROM aclexplode(expected_acl))
      UNION ALL
      (SELECT * FROM aclexplode(expected_acl) EXCEPT SELECT * FROM aclexplode(current_acl))
    ) THEN RAISE EXCEPTION 'TABLE_ACL_DRIFT: %',r.rel; END IF;
  END LOOP;
END;
$verify_table_acl$;

-- Part 5: Restore publication configuration from pg_publication.
ALTER PUBLICATION supabase_realtime SET (publish = 'insert, update, delete, truncate');

DO $verify_publication$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime'
    AND pubinsert AND pubupdate AND pubdelete AND pubtruncate AND NOT puballtables AND NOT pubviaroot)
    OR (SELECT array_agg(schemaname::text||'.'||tablename::text ORDER BY schemaname,tablename)
        FROM pg_publication_tables WHERE pubname='supabase_realtime')
        IS DISTINCT FROM ARRAY['public.invoices','public.meter_readings','public.payments']
  THEN RAISE EXCEPTION 'PUBLICATION_RESTORE_FAILED'; END IF;
END;
$verify_publication$;

-- Final assertions. Verify function deparser text under captured session search_path.
SELECT set_config('search_path', '"\$user", public, extensions', true);
DO $verify_defs$
DECLARE r record; f oid;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('private.mizan_has_permission(text)', 'cc0db2fa7842acfd8ee0e1b02aacb856', 'postgres'),
    ('private.mizan_can_access_project(uuid)', '4a585a61abd35fc6ea7c1bfe2723b5ff', 'postgres'),
    ('private.mizan_can_write_project(uuid, text, text)', '7a808d7254bf345a7eef27bf3d87aa12', 'postgres'),
    ('public.next_seq_number(text)', 'c2637077bb88dc76d0eb14d6755e4afa', 'postgres'),
    ('public.next_project_seq_number(text, uuid)', '70c7ff40920366801b4210fc826ca52d', 'postgres'),
    ('public.mizan_next_project_code(uuid, text, text)', 'e9bb35448a173f07712c4e72890e76a3', 'postgres'),
    ('public.get_user_project_id()', '4fba4845a3ca45391d4d5767f1579cb8', 'postgres'),
    ('public.is_super_admin()', 'dc101b1b923dbff4b20845892364e957', 'postgres'),
    ('private.mizan_interruption_evidence_object_metadata(text)', '342be960044fd08f973bc28ec3726815', 'postgres'),
    ('private.mizan_interruption_evidence_cleanup_allowed(text)', 'f7deb6d47116853983ab9e98d6cdc604', 'postgres'),
    ('private.mizan_issue_invoice_for_reading(uuid, date, date)', '370998eccfd7135089c9803dc20ef289', 'postgres'),
    ('public.mizan_assign_asset_number()', '2b4c5b5c165bbd463de8bd7cf2f5a408', 'postgres'),
    ('public.mizan_assign_customer_number()', 'fb86e32bef26c362761161dcb070a0cb', 'postgres'),
    ('public.mizan_assign_fault_number()', '8a1f71c80c25f3effda57aff5c0d5841', 'postgres'),
    ('public.mizan_assign_field_task_number()', 'dcb45360aaba2a0b318f0ef0d3fbd6d6', 'postgres'),
    ('public.mizan_assign_invoice_number()', 'a795159debf6e87b5a575e1859de2036', 'postgres'),
    ('public.mizan_assign_meter_number()', '11940a94265d18b2edf3f2f6c91b7186', 'postgres'),
    ('public.mizan_assign_operational_number()', 'b50decc506a2dae5301d7c95c5aac3ef', 'postgres'),
    ('public.mizan_assign_pump_number()', '3998764de5081e2d3a6e7b8bc6bedc02', 'postgres'),
    ('public.mizan_assign_tank_number()', 'd286c0958b269ee23d1987458aef9f28', 'postgres'),
    ('public.mizan_assign_well_number()', '1745e7046e9ac36d0789a34df163f195', 'postgres'),
    ('public.mizan_assign_work_order_number()', 'd2c13fe04b8b3ed88ce5de0a4d0479e9', 'postgres'),
    ('private.mizan_bill_reviewed_reading()', 'd25ea15f8d7fe2303fcdd1e35cd6ea21', 'postgres'),
    ('public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid)', 'f656985d2a5c85bd4ceb049057645d61', 'postgres'),
    ('public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid)', 'f754a6721b33059f37945d4479ac6fdb', 'postgres'),
    ('public.mizan_assign_work_order(uuid, text, date)', '378de647178110b48cc449fe5283e709', 'postgres'),
    ('public.mizan_assign_work_order(uuid, uuid, date)', '36eaadda4dfb414999ef8a45828ddf8f', 'postgres'),
    ('public.mizan_cancel_interruption_evidence_upload_intent(uuid)', 'df5b6c271120e0f124f01736e00f7ac1', 'postgres'),
    ('public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamp with time zone, text, numeric, numeric, numeric, text, text, text, numeric, text)', '6b1ad2257ae48fd393d18deb1383f214', 'postgres'),
    ('public.mizan_central_admin_activity(uuid)', '47dd16c52ece4a7edde1d3ea07af98cd', 'postgres'),
    ('public.mizan_claim_interruption_evidence_upload_cleanup(uuid)', '58811721e58c7667da978cfad974de47', 'postgres'),
    ('public.mizan_close_project_period(uuid, date, date)', '5400d0ed7046999408fd78f0488c2777', 'postgres'),
    ('public.mizan_close_work_order(uuid, text)', '1b92872fefdb5082c736a9b7a88e56ff', 'postgres'),
    ('public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid)', '1f5cc924dea392da0cce43bbe090eecb', 'postgres'),
    ('public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric)', '45976866a5f8579957523c45efcb5660', 'postgres'),
    ('public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text)', '2a3a5dd2a4023aa63e37c34026185439', 'postgres'),
    ('public.mizan_finalize_interruption_evidence_upload_intent(uuid)', '00b198c871904ad11737a6da2f386d86', 'postgres'),
    ('public.mizan_get_project_period_closure(uuid, date)', '598cb695304c2f2b8a6f43dd17ca3b46', 'postgres'),
    ('public.mizan_log_ai_interaction(uuid, text, text, text, boolean, text)', 'eeeb468ac3b3b28b5b8da4e88d01eefb', 'postgres'),
    ('public.mizan_mark_interruption_evidence_upload_started(uuid)', '34378eb5f0b713b17b893b74dab83fee', 'postgres'),
    ('public.mizan_operational_report(uuid, date, date)', '6b3ac56d1b87966254d72bd11d93ee6c', 'postgres'),
    ('public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text)', '574a038b8845b109b7ad48b0dce41891', 'postgres'),
    ('public.mizan_restore_service_interruption(uuid, uuid, numeric)', 'f75d14d7aec0b9c44982def52ae74835', 'postgres'),
    ('public.mizan_review_payment(uuid, text, text)', '70bb4393aeb9a716fabb8f36396dbff0', 'postgres'),
    ('public.mizan_update_work_order_status(uuid, text, text)', '9f7acd34c6d54019199e265017ebb6ed', 'postgres'),
    ('public.mrx_capture_meter_reading(uuid, numeric, timestamp with time zone, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text)', '76051ad3f4dcedfa23f4c7fbe97828fa', 'postgres'),
    ('public.mrx_review_meter_reading(uuid, text, text)', '2b2f08773fc27d6a4143a514e8b519b0', 'postgres'),
    ('public.mizan_central_supervisory_report(date, date, uuid, uuid)', '84b25c8a36bfbd4b3b23a92826ca4062', 'postgres')
  ) AS v(sig,expected_md5,owner_name)
  LOOP
    f := to_regprocedure(r.sig);
    IF f IS NULL OR md5(pg_get_functiondef(f)) IS DISTINCT FROM r.expected_md5
      OR NOT EXISTS (SELECT 1 FROM pg_proc WHERE oid=f AND pg_get_userbyid(proowner)=r.owner_name)
    THEN RAISE EXCEPTION 'FUNCTION_DEFINITION_RESTORE_FAILED: %',r.sig; END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM pg_trigger WHERE tgname IN ('mizan_bill_trusted_capture','mizan_invalidate_production'))
     OR EXISTS (SELECT 1 FROM pg_policies WHERE policyname IN ('mizan_read_project_metric_events','mizan_staged_evidence_read_owner'))
     OR EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','private')
       AND p.proname IN ('mizan_require_project_manager','mizan_period_end_receivables','mizan_authorize_period_close','mizan_check_period_closure_readiness','mizan_guard_fault_restoration','mizan_signal_completed_cycle'))
  THEN RAISE EXCEPTION 'NEW_OBJECTS_REMAIN'; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname='private' AND pg_get_userbyid(nspowner)='postgres'
       AND nspacl::text='{postgres=UC/postgres,service_role=U/postgres,authenticated=U/postgres}')
     OR NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname='public' AND pg_get_userbyid(nspowner)='pg_database_owner'
       AND nspacl::text='{pg_database_owner=UC/pg_database_owner,=U/pg_database_owner,postgres=U/pg_database_owner,anon=U/pg_database_owner,authenticated=U/pg_database_owner,service_role=U/pg_database_owner}')
  THEN RAISE EXCEPTION 'SCHEMA_ACL_DRIFT'; END IF;
END;
$verify_defs$;

-- No write to supabase_migrations.schema_migrations; ledger reconciliation is separately governed.
COMMIT;

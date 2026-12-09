begin;
set local lock_timeout = '5s';

-- Resolve the reference geography without modifying existing district assignments.
do $$
declare
  taiz_id uuid;
  district_name text;
begin
  select id into taiz_id from public.regions
  where code = 'TAIZ' or name_ar in ('تعز', 'محافظة تعز')
  order by (code = 'TAIZ') desc nulls last, id limit 1;
  if taiz_id is null then
    insert into public.regions(name_ar,name_en,code) values ('تعز','Taiz','TAIZ') returning id into taiz_id;
  end if;

  foreach district_name in array array[
    'المسراخ','المعافر','المواسط','الشمايتين','صبر الموادم','التعزية','مقبنة',
    'شرعب الرونة','شرعب السلام','جبل حبشي','مشرعة وحدنان','ماوية','خدير','الصلو',
    'حيفان','سامع','الوازعية','موزع','المخا','ذباب','القاهرة','المظفر','صالة'
  ] loop
    insert into public.districts(region_id,name_ar)
    select taiz_id,district_name
    where not exists (select 1 from public.districts d where d.region_id = taiz_id and d.name_ar = district_name);
  end loop;
end;
$$;

-- Central reporting reads only active direct children, with no detail-row grants.
create function public.mizan_central_supervisory_report(
  p_period_start date, p_period_end date, p_project_id uuid default null, p_district_id uuid default null
) returns setof jsonb
language plpgsql stable security definer set search_path = '' as $$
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
$$;
revoke all on function public.mizan_central_supervisory_report(date,date,uuid,uuid) from public,anon;
grant execute on function public.mizan_central_supervisory_report(date,date,uuid,uuid) to authenticated;

-- Keep the operational dashboard response free of financial and subscriber data.
create function public.mizan_operations_dashboard(p_project_id uuid,p_period_start date,p_period_end date)
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare report jsonb;
begin
  if private.mizan_user_role() not in ('operations_maintenance','operations_officer')
    or private.mizan_user_role() is null
  then raise exception 'OPERATIONS_DASHBOARD_FORBIDDEN' using errcode='42501'; end if;
  report := public.mizan_operational_report(p_project_id,p_period_start,p_period_end);
  return (select jsonb_object_agg(entry.key,entry.value) from jsonb_each(report) entry
    where entry.key in ('production_m3','water_balance_has_production','tank_storage_delta_m3','tank_storage_adjusted',
      'open_fault_count','open_maintenance_count','open_service_interruption_count'));
end;
$$;
revoke all on function public.mizan_operations_dashboard(uuid,date,date) from public,anon;
grant execute on function public.mizan_operations_dashboard(uuid,date,date) to authenticated;

create function public.mizan_provision_taiz_subtenant(
  p_tenant_name_ar text, p_tenant_name_en text, p_project_name_ar text, p_project_name_en text,
  p_timezone text, p_funding_source text, p_funding_amount numeric, p_funding_currency text,
  p_donor text, p_beneficiary_count integer, p_design_capacity numeric,
  p_address text, p_established_date date, p_district_id uuid, p_users jsonb
) returns jsonb language plpgsql security invoker set search_path='' as $$
begin
  if auth.uid() is null or private.mizan_user_role() is distinct from 'central_governance'
  then raise exception 'SUBTENANT_PROVISION_FORBIDDEN' using errcode='42501'; end if;
  if p_design_capacity is null or p_design_capacity <= 0 or p_design_capacity >= 'Infinity'::numeric
  then raise exception 'DESIGN_CAPACITY_REQUIRED' using errcode='22023'; end if;
  if not exists (
    select 1 from public.districts d join public.regions r on r.id=d.region_id
    where d.id=p_district_id and (r.code='TAIZ' or r.name_ar in ('تعز','محافظة تعز'))
      and d.name_ar in ('المسراخ','المعافر','المواسط','الشمايتين','صبر الموادم','التعزية','مقبنة',
      'شرعب الرونة','شرعب السلام','جبل حبشي','مشرعة وحدنان','ماوية','خدير','الصلو',
      'حيفان','سامع','الوازعية','موزع','المخا','ذباب','القاهرة','المظفر','صالة')
  ) then raise exception 'TAIZ_DISTRICT_REQUIRED' using errcode='22023'; end if;

  return public.mizan_provision_subtenant(p_tenant_name_ar,p_tenant_name_en,p_project_name_ar,p_project_name_en,
    p_timezone,p_funding_source,p_funding_amount,p_funding_currency,p_donor,p_beneficiary_count,
    p_design_capacity,0,p_address,p_established_date,p_district_id,p_users);
end;
$$;
revoke all on function public.mizan_provision_taiz_subtenant(text,text,text,text,text,text,numeric,text,text,integer,numeric,text,date,uuid,jsonb) from public,anon;
grant execute on function public.mizan_provision_taiz_subtenant(text,text,text,text,text,text,numeric,text,text,integer,numeric,text,date,uuid,jsonb) to authenticated;
create function public.mizan_billed_consumption(p_project_id uuid,p_period_start date,p_period_end date)
returns numeric language plpgsql stable security invoker set search_path='' as $$
begin
  if private.mizan_user_role() is distinct from 'project_manager'
    or not private.mizan_can_access_project(p_project_id)
  then raise exception 'BILLED_CONSUMPTION_FORBIDDEN' using errcode='42501'; end if;
  return (select sum(i.consumption_m3) from public.invoices i
    where i.project_id=p_project_id and i.status <> 'void' and i.billing_period_start>=p_period_start
      and i.billing_period_end<=p_period_end);
end;
$$;
revoke all on function public.mizan_billed_consumption(uuid,date,date) from public,anon;
grant execute on function public.mizan_billed_consumption(uuid,date,date) to authenticated;
-- Read-only administrative metadata scoped to the caller's own child projects.
create function public.mizan_central_admin_activity(p_project_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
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
$$;
revoke all on function public.mizan_central_admin_activity(uuid) from public,anon;
grant execute on function public.mizan_central_admin_activity(uuid) to authenticated;
commit;

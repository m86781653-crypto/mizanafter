-- Supabase SQL Editor: execute SECTION 1 alone first. It is a read-only SELECT.
-- Candidate codes repeat per project. Review the project and UUID of EACH row;
-- a date + code or dependent relationship alone does not prove it is test data.
-- If ANY candidate is real or uncertain, STOP. Do not approve the batch.
-- To execute, paste the reviewed fingerprint into SECTION 2 (leave the default
-- blank to refuse any nonempty batch). Review your backup before approving.
-- The owner must run in the intended project. Use an administrative SQL session.
-- Apply 20261209120000_wave2_infrastructure.sql first for project-scoped receipt numbering.
-- No triggers, RLS or constraints are bypassed. A failure rolls back the batch.

-- SECTION 1 — preview
with
customers as (select * from public.customers where name_ar like 'E2E TEST%' or customer_number like 'E2E TEST%'),
meters as (select * from public.meters m where m.meter_number like 'E2E TEST%' or m.serial_number like 'E2E TEST%' or exists
  (select 1 from customers c where c.id=m.customer_id and c.project_id=m.project_id)),
readings as (select * from public.meter_readings r where r.notes like 'E2E TEST%' or exists
  (select 1 from meters m where m.id=r.meter_id and m.project_id=r.project_id) or exists
  (select 1 from customers c where c.id=r.customer_id and c.project_id=r.project_id)),
invoices as (select * from public.invoices i where i.invoice_number like 'E2E TEST%' or i.notes like 'E2E TEST%' or exists
  (select 1 from readings r where r.id=i.source_reading_id and r.project_id=i.project_id) or exists
  (select 1 from meters m where m.id=i.meter_id and m.project_id=i.project_id) or exists
  (select 1 from customers c where c.id=i.customer_id and c.project_id=i.project_id)),
payments as (select * from public.payments p where p.receipt_number like 'E2E TEST%' or p.notes like 'E2E TEST%' or p.reference_number like 'E2E TEST%' or exists
  (select 1 from invoices i where i.id=p.invoice_id and i.project_id=p.project_id) or exists
  (select 1 from customers c where c.id=p.customer_id and c.project_id=p.project_id)),
tariffs as (select * from public.tariffs where name_ar like 'E2E TEST%'),
tiers as (select t.* from public.tariff_tiers t join tariffs on tariffs.id=t.tariff_id),
faults as (select * from public.faults where description like 'E2E TEST%' or
  (fault_number in ('FLT-000001','FLT-000002') and reported_at >= '2026-09-01 00:00+03' and reported_at < '2026-10-01 00:00+03')),
orders as (select * from public.maintenance_work_orders w where description like 'E2E TEST%' or
  (work_order_number in ('WO-000001','WO-000002') and created_at >= '2026-09-01 00:00+03' and created_at < '2026-10-01 00:00+03') or exists
  (select 1 from faults f where f.id=w.fault_id and f.project_id=w.project_id)),
interruptions as (select * from public.service_interruptions i where description like 'E2E TEST%' or exists
  (select 1 from faults f where f.project_id=i.project_id and (f.id=i.fault_id or f.interruption_id=i.id))),
memos as (select a.* from public.audit_logs a join orders w on w.id=a.entity_id and w.project_id=a.project_id
  where a.action='MAINTENANCE_MEMO_ISSUED' and a.entity_type='maintenance_work_order'),
candidates as (
  select 'payments' table_name,id,project_id,receipt_number identifier,to_jsonb(p) row_data from payments p
  union all select 'invoices',id,project_id,invoice_number,to_jsonb(i) from invoices i
  union all select 'meter_readings',id,project_id,null,to_jsonb(r) from readings r
  union all select 'meters',id,project_id,meter_number,to_jsonb(m) from meters m
  union all select 'customers',id,project_id,customer_number,to_jsonb(c) from customers c
  union all select 'private.customer_household_history',h.id,h.project_id,c.customer_number,to_jsonb(h)
    from private.customer_household_history h join customers c on c.id=h.customer_id and c.project_id=h.project_id
  union all select 'tariffs',id,project_id,name_ar,to_jsonb(t) from tariffs t
  union all select 'tariff_tiers',t.id,a.project_id,null,to_jsonb(t) from tiers t join tariffs a on a.id=t.tariff_id
  union all select 'maintenance_work_orders',id,project_id,work_order_number,to_jsonb(w) from orders w
  union all select 'service_interruptions',id,project_id,interruption_number,to_jsonb(i) from interruptions i
  union all select 'faults',id,project_id,fault_number,to_jsonb(f) from faults f
  union all select 'audit_logs',id,project_id,action,to_jsonb(a) from memos a
)
select table_name,id,project_id,identifier,
  md5((select jsonb_agg(jsonb_build_array(table_name,id,row_data) order by table_name,id)::text from candidates)) as review_fingerprint
from candidates order by project_id,table_name,identifier,id;

-- SECTION 2 — guarded transaction. Run separately after reviewing SECTION 1.
begin;
set local lock_timeout='5s';
set local statement_timeout='2min';
lock table public.customers,private.customer_household_history,public.meters,public.meter_readings,public.invoices,
  public.payments,public.tariffs,public.tariff_tiers,public.faults,public.maintenance_work_orders,
  public.service_interruptions,public.audit_logs,public.project_seq_counters in share row exclusive mode;

create temporary table wave2_purge_candidates on commit drop as
with
customers as (select * from public.customers where name_ar like 'E2E TEST%' or customer_number like 'E2E TEST%'),
meters as (select * from public.meters m where m.meter_number like 'E2E TEST%' or m.serial_number like 'E2E TEST%' or exists
  (select 1 from customers c where c.id=m.customer_id and c.project_id=m.project_id)),
readings as (select * from public.meter_readings r where r.notes like 'E2E TEST%' or exists
  (select 1 from meters m where m.id=r.meter_id and m.project_id=r.project_id) or exists
  (select 1 from customers c where c.id=r.customer_id and c.project_id=r.project_id)),
invoices as (select * from public.invoices i where i.invoice_number like 'E2E TEST%' or i.notes like 'E2E TEST%' or exists
  (select 1 from readings r where r.id=i.source_reading_id and r.project_id=i.project_id) or exists
  (select 1 from meters m where m.id=i.meter_id and m.project_id=i.project_id) or exists
  (select 1 from customers c where c.id=i.customer_id and c.project_id=i.project_id)),
payments as (select * from public.payments p where p.receipt_number like 'E2E TEST%' or p.notes like 'E2E TEST%' or p.reference_number like 'E2E TEST%' or exists
  (select 1 from invoices i where i.id=p.invoice_id and i.project_id=p.project_id) or exists
  (select 1 from customers c where c.id=p.customer_id and c.project_id=p.project_id)),
tariffs as (select * from public.tariffs where name_ar like 'E2E TEST%'),
tiers as (select t.* from public.tariff_tiers t join tariffs on tariffs.id=t.tariff_id),
faults as (select * from public.faults where description like 'E2E TEST%' or
  (fault_number in ('FLT-000001','FLT-000002') and reported_at >= '2026-09-01 00:00+03' and reported_at < '2026-10-01 00:00+03')),
orders as (select * from public.maintenance_work_orders w where description like 'E2E TEST%' or
  (work_order_number in ('WO-000001','WO-000002') and created_at >= '2026-09-01 00:00+03' and created_at < '2026-10-01 00:00+03') or exists
  (select 1 from faults f where f.id=w.fault_id and f.project_id=w.project_id)),
interruptions as (select * from public.service_interruptions i where description like 'E2E TEST%' or exists
  (select 1 from faults f where f.project_id=i.project_id and (f.id=i.fault_id or f.interruption_id=i.id))),
memos as (select a.* from public.audit_logs a join orders w on w.id=a.entity_id and w.project_id=a.project_id
  where a.action='MAINTENANCE_MEMO_ISSUED' and a.entity_type='maintenance_work_order'),
candidates as (
  select 'payments' table_name,id,project_id,receipt_number identifier,to_jsonb(p) row_data from payments p
  union all select 'invoices',id,project_id,invoice_number,to_jsonb(i) from invoices i
  union all select 'meter_readings',id,project_id,null,to_jsonb(r) from readings r
  union all select 'meters',id,project_id,meter_number,to_jsonb(m) from meters m
  union all select 'customers',id,project_id,customer_number,to_jsonb(c) from customers c
  union all select 'private.customer_household_history',h.id,h.project_id,c.customer_number,to_jsonb(h)
    from private.customer_household_history h join customers c on c.id=h.customer_id and c.project_id=h.project_id
  union all select 'tariffs',id,project_id,name_ar,to_jsonb(t) from tariffs t
  union all select 'tariff_tiers',t.id,a.project_id,null,to_jsonb(t) from tiers t join tariffs a on a.id=t.tariff_id
  union all select 'maintenance_work_orders',id,project_id,work_order_number,to_jsonb(w) from orders w
  union all select 'service_interruptions',id,project_id,interruption_number,to_jsonb(i) from interruptions i
  union all select 'faults',id,project_id,fault_number,to_jsonb(f) from faults f
  union all select 'audit_logs',id,project_id,action,to_jsonb(a) from memos a
)

select * from candidates;

do $purge$
declare
  approved_fingerprint constant text := ''; -- Paste the reviewed fingerprint here.
  actual_fingerprint text;
  -- Public candidate labels stay unqualified. Private targets must be explicitly named.
  targets constant text[] := array['audit_logs','payments','invoices','meter_readings','meters',
    'private.customer_household_history','customers',
    'tariff_tiers','tariffs','maintenance_work_orders','service_interruptions','faults'];
  target text;
  target_relation regclass;
  fk record;
  affected bigint;
  expected bigint;
  blocked boolean;
begin
  if not exists (select 1 from pg_temp.wave2_purge_candidates) then
    raise notice 'No matching test data. No changes were made.';
    return;
  end if;
  select md5(jsonb_agg(jsonb_build_array(table_name,id,row_data) order by table_name,id)::text)
    into actual_fingerprint from pg_temp.wave2_purge_candidates;
  if approved_fingerprint is distinct from actual_fingerprint then
    raise exception 'PURGE_REVIEW_REQUIRED: run the read-only preview and approve its exact fingerprint.';
  end if;

  -- A frozen period already includes the underlying financial/operational
  -- transactions. Refuse to invalidate reconciliation with an issued closure.
  lock table private.mizan_project_period_closures in share mode;
  if exists (
    select 1 from pg_temp.wave2_purge_candidates d
    join private.mizan_project_period_closures c using(project_id)
    cross join lateral (select (case d.table_name
      when 'payments' then d.row_data->>'payment_date'
      when 'invoices' then d.row_data->>'issue_date'
      when 'meter_readings' then d.row_data->>'reading_date'
      when 'faults' then d.row_data->>'reported_at'
      when 'service_interruptions' then d.row_data->>'started_at'
      when 'maintenance_work_orders' then d.row_data->>'created_at'
    end)::timestamptz as event_time) event
    where event.event_time >= c.period_start::timestamp at time zone c.timezone
      and event.event_time < c.period_end::timestamp at time zone c.timezone
  ) then raise exception 'PURGE_BLOCKED: a candidate belongs to a closed operating period'; end if;

  -- Inspect actual FK definitions, including composite project keys and newly
  -- installed dependencies. Refuse any unapproved child even for CASCADE/SET NULL.
  for fk in
    select f.conrelid::regclass child, f.confrelid::regclass parent,
           case when n.nspname='public' then child.relname::text
                else format('%I.%I',n.nspname,child.relname) end child_target,
           case when pn.nspname='public' then parent.relname::text
                else format('%I.%I',pn.nspname,parent.relname) end parent_target,
           string_agg(format('c.%I=p.%I',ca.attname,pa.attname),' and ' order by k.ord) matching
    from pg_constraint f
      join pg_class child on child.oid=f.conrelid
      join pg_namespace n on n.oid=child.relnamespace
      join pg_class parent on parent.oid=f.confrelid
      join pg_namespace pn on pn.oid=parent.relnamespace
      cross join lateral unnest(f.conkey,f.confkey) with ordinality k(child_att,parent_att,ord)
      join pg_attribute ca on ca.attrelid=f.conrelid and ca.attnum=k.child_att
      join pg_attribute pa on pa.attrelid=f.confrelid and pa.attnum=k.parent_att
    where f.contype='f'
      and (case when pn.nspname='public' then parent.relname::text
                else format('%I.%I',pn.nspname,parent.relname) end)=any(targets)
    group by f.oid,f.conrelid,f.confrelid,n.nspname,child.relname,pn.nspname,parent.relname
    order by f.conrelid,f.oid
  loop
    execute format('lock table %s in share row exclusive mode',fk.child);
    execute format('select exists (
      select 1 from %s p join pg_temp.wave2_purge_candidates d on d.id=p.id and d.table_name=$1
      join %s c on %s
      where not ($2 and exists (
        select 1 from pg_temp.wave2_purge_candidates k
        where k.table_name=$3 and k.id::text=to_jsonb(c)->>''id''
      )))',fk.parent,fk.child,fk.matching)
      into blocked using fk.parent_target,fk.child_target=any(targets),fk.child_target;
    if blocked then raise exception 'PURGE_BLOCKED: unapproved % row references %',fk.child,fk.parent; end if;
  end loop;

  -- Both ends of these links are approved by the FK guard. Break the fault /
  -- stoppage cycle before ordered deletion.
  update public.faults f set interruption_id=null
    from pg_temp.wave2_purge_candidates d where d.table_name='faults' and d.id=f.id and f.interruption_id is not null;

  foreach target in array targets loop
    select count(*) into expected from pg_temp.wave2_purge_candidates where table_name=target;
    target_relation := (case when strpos(target,'.')=0 then 'public.'||target else target end)::regclass;
    execute format('delete from %s x using pg_temp.wave2_purge_candidates d where d.table_name=$1 and d.id=x.id',target_relation) using target;
    get diagnostics affected=row_count;
    if affected<>expected then
      raise exception 'PURGE_BLOCKED: % expected % direct deletions, got %',target,expected,affected;
    end if;
    raise notice '% deleted: %',target,affected;
  end loop;

  -- Only rebase counters for audited series affected by this purge. Unaffected
  -- infrastructure, asset and production-meter counters retain their state.
  with affected_series as (
    select distinct project_id, case table_name when 'payments' then 'receipt'
      when 'invoices' then 'invoice' when 'meters' then 'meter' when 'customers' then 'customer'
      when 'maintenance_work_orders' then 'work_order' when 'service_interruptions' then 'interruption'
      when 'faults' then 'fault' end seq_name
    from pg_temp.wave2_purge_candidates where project_id is not null
  ),
  surviving as (
    select project_id,'receipt' seq_name,receipt_number code from public.payments union all
    select project_id,'invoice',invoice_number from public.invoices union all
    select project_id,'meter',meter_number from public.meters union all
    select project_id,'customer',customer_number from public.customers union all
    select project_id,'work_order',work_order_number from public.maintenance_work_orders union all
    select project_id,'interruption',interruption_number from public.service_interruptions union all
    select project_id,'fault',fault_number from public.faults
  )
  insert into public.project_seq_counters(id,project_id,seq_name,counter)
  select a.project_id::text||':'||a.seq_name,a.project_id,a.seq_name,
    coalesce(max(substring(s.code from '-([0-9]{1,18})$')::bigint),0)
  from affected_series a left join surviving s using(project_id,seq_name)
  where a.seq_name is not null group by a.project_id,a.seq_name
  on conflict(id) do update set counter=excluded.counter;
end;
$purge$;
commit;

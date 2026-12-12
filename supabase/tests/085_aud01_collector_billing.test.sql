-- AUD-01: the authenticated collector can read the billing projection under
-- RLS, including an unpaid invoice with no receipt, without report access.
begin;
select plan(4);

insert into public.tenants (id, name_ar, tenant_type, status, parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008500', 'AUD central', 'main_tenant', 'active', null),
 ('00000000-0000-4000-8000-000000008501', 'AUD A', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000008500'),
 ('00000000-0000-4000-8000-000000008502', 'AUD B', 'sub_tenant', 'active', '00000000-0000-4000-8000-000000008500');
insert into public.projects (id, name_ar, tenant_id, status) values
 ('00000000-0000-4000-8000-000000008511', 'AUD project A', '00000000-0000-4000-8000-000000008501', 'active'),
 ('00000000-0000-4000-8000-000000008512', 'AUD project B', '00000000-0000-4000-8000-000000008502', 'active');
insert into auth.users (id, aud, role, email, raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008520', 'authenticated', 'authenticated', 'aud-085@test.invalid', '{}');
insert into public.profiles (id, email, full_name, role, tenant_id, project_id, must_change_password) values
 ('00000000-0000-4000-8000-000000008520', 'aud-085@test.invalid', 'AUD collector', 'collection_officer',
  '00000000-0000-4000-8000-000000008501', '00000000-0000-4000-8000-000000008511', false);

insert into public.customers (id, project_id, name_ar) values
 ('00000000-0000-4000-8000-000000008531', '00000000-0000-4000-8000-000000008511', 'Account A'),
 ('00000000-0000-4000-8000-000000008532', '00000000-0000-4000-8000-000000008512', 'Account B');
insert into public.meters (id, project_id, customer_id, meter_number, serial_number, installation_date) values
 ('00000000-0000-4000-8000-000000008541', '00000000-0000-4000-8000-000000008511', '00000000-0000-4000-8000-000000008531', 'AUD-M-A', 'AUD-S-A', '2026-01-01'),
 ('00000000-0000-4000-8000-000000008542', '00000000-0000-4000-8000-000000008512', '00000000-0000-4000-8000-000000008532', 'AUD-M-B', 'AUD-S-B', '2026-01-01');
insert into public.meter_readings (id, project_id, customer_id, meter_id, reading_value, reading_date, status)
select case when meter_number='AUD-M-A' then '00000000-0000-4000-8000-000000008551'::uuid
            else '00000000-0000-4000-8000-000000008552'::uuid end,
       project_id, customer_id, id, 10, '2026-01-31 08:00Z', 'recorded'
from public.meters where id in ('00000000-0000-4000-8000-000000008541','00000000-0000-4000-8000-000000008542');
insert into public.invoices (project_id, customer_id, meter_id, source_reading_id, invoice_number,
  billing_period_start, billing_period_end, issue_date, current_reading, total_amount, grand_total, balance, status)
select project_id, customer_id, meter_id, id, 'AUD-' || right(id::text,4),
       '2026-01-01', '2026-01-31', '2026-01-31 09:00Z', reading_value, 120, 120, 120, 'unpaid'
from public.meter_readings where id in ('00000000-0000-4000-8000-000000008551','00000000-0000-4000-8000-000000008552');

select is((select count(*) from public.invoices where invoice_number in ('AUD-8551','AUD-8552')),
          2::bigint, 'both invoices exist before the RLS check');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008520',true);

select results_eq($q$
  select i.invoice_number::text, c.name_ar::text, m.meter_number::text,
         i.grand_total::numeric, i.balance::numeric, i.status::text
  from public.invoices i
  left join public.customers c on (c.project_id,c.id)=(i.project_id,i.customer_id)
  left join public.meters m on (m.project_id,m.id)=(i.project_id,i.meter_id)
  where i.project_id='00000000-0000-4000-8000-000000008511'
$q$, $q$values ('AUD-8551'::text,'Account A'::text,'AUD-M-A'::text,120::numeric,120::numeric,'unpaid'::text)$q$,
  'collector reads own project invoice, customer and meter before any payment');

select is((select count(*) from public.invoices where project_id='00000000-0000-4000-8000-000000008512'),
          0::bigint, 'RLS hides invoices even when explicitly requesting the sibling project');

select throws_ok($q$
  select public.mizan_operational_report('00000000-0000-4000-8000-000000008511','2026-01-01','2026-02-01')
$q$, '42501', 'REPORT_ACCESS_FORBIDDEN', 'collector cannot read the full report in their own project');

select * from finish();
rollback;

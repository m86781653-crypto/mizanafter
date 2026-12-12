begin;
select plan(10);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008201','Reliability central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008202','Reliability child','sub_tenant','active','00000000-0000-4000-8000-000000008201');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008203','Reliability project','00000000-0000-4000-8000-000000008202','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008204','authenticated','authenticated','g8-082-manager@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000008204','g8-082-manager@test.invalid','Reliability manager','project_manager',
  '00000000-0000-4000-8000-000000008202','00000000-0000-4000-8000-000000008203');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000008204',true);

insert into public.customers(id,project_id,name_ar,connection_date) values
 ('00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008203','Reliability customer','2026-01-01');
insert into public.meters(id,project_id,customer_id,serial_number,installation_date) values
 ('00000000-0000-4000-8000-000000008206','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','BILL082','2026-01-01');
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) values
 ('00000000-0000-4000-8000-000000008207','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008206','2026-01-01 08:00Z',0,0,'recorded'),
 ('00000000-0000-4000-8000-000000008208','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008206','2026-01-04 08:00Z',3,3,'recorded');
insert into public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,created_at,grand_total,total_amount,balance,status,meter_id,source_reading_id,current_reading)
values ('00000000-0000-4000-8000-000000008209','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205',
        'G8-082-OLD','2025-12-01','2025-12-31','2025-12-31 08:00Z','2025-12-31 08:00Z',7.4,7.4,7.4,'unpaid','00000000-0000-4000-8000-000000008206','00000000-0000-4000-8000-000000008207',0);

insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version) values
 ('00000000-0000-4000-8000-000000008210','00000000-0000-4000-8000-000000008203','Rate A','residential',30,17,0,'2026-01-01','2026-01-02',true,1),
 ('00000000-0000-4000-8000-000000008211','00000000-0000-4000-8000-000000008203','Rate B','residential',30,17,0,'2026-01-04',null,true,2);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) values
 ('00000000-0000-4000-8000-000000008210',0,null,1.5),
 ('00000000-0000-4000-8000-000000008211',0,null,2.5);

select is(private.mizan_calculate_consumption_fee_for_period(
 '00000000-0000-4000-8000-000000008210',1,1),2::numeric,'tiered fee rounds half a rial up');
select throws_ok($q$select private.mizan_issue_invoice_for_reading(
 '00000000-0000-4000-8000-000000008208',null,null)$q$,'P0001','TARIFF_EXPIRED_FOR_PERIOD',
 'a later rate does not conceal the intervening day without coverage');
select is((select count(*) from public.invoices where source_reading_id='00000000-0000-4000-8000-000000008208'),
 0::bigint,'expiry leaves no partial invoice');
update public.tariffs set effective_from='2026-01-03' where id='00000000-0000-4000-8000-000000008211';

create temporary table reliability_invoice as
select * from private.mizan_issue_invoice_for_reading('00000000-0000-4000-8000-000000008208',null,null);
select is((select calculation_snapshot->>'monetary_policy_version' from reliability_invoice),
 'yer-whole-segment-v1','invoice snapshots the monetary policy');
select is((select calculation_snapshot->'segments'->0->>'end_date' from reliability_invoice),
 '2026-01-02','the old rate covers its inclusive last charged date');
select is((select calculation_snapshot->'segments'->1->>'start_date' from reliability_invoice),
 '2026-01-03','the successor begins immediately after expiry');
select ok((select fixed_fee=round(fixed_fee,0) and consumption_fee=round(consumption_fee,0)
  and previous_balance=7 and total_amount=fixed_fee+consumption_fee
  and grand_total=previous_balance+total_amount from reliability_invoice),
 'whole-YER rounded lines reconcile with the invoice and carried balance');
select is((select (private.mizan_issue_invoice_for_reading(source_reading_id,null,null)).id from reliability_invoice),
 (select id from reliability_invoice),'retry returns the same issued invoice');
update public.invoices set issue_date='2026-01-04 08:00Z' where id=(select id from reliability_invoice);
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008203','2026-01-01','2026-01-05')
 ->>'period_new_invoiced_amount')::numeric,(select total_amount from reliability_invoice),'period net excludes carried balance');
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008203','2026-01-01','2026-01-05')
 ->>'invoiced_amount')::numeric,(select grand_total from reliability_invoice),'gross period invoice aggregate still includes arrears');

select * from finish();
rollback;

begin;
select plan(18);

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

insert into public.customers(id,project_id,name_ar,connection_date,household_members) values
 ('00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008203','Reliability customer','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date) values
 ('00000000-0000-4000-8000-000000008206','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','BILL082','2026-01-01');
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) values
 ('00000000-0000-4000-8000-000000008207','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008206','2026-01-01 08:00Z',0,0,'recorded'),
 ('00000000-0000-4000-8000-000000008208','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205','00000000-0000-4000-8000-000000008206','2026-01-04 08:00Z',3,3,'recorded');
insert into public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,grand_total,total_amount,balance,status,meter_id,source_reading_id,current_reading)
values ('00000000-0000-4000-8000-000000008209','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008205',
        'G8-082-OLD','2025-12-01','2025-12-31','2025-12-31 08:00Z',7.4,7.4,7.4,'unpaid','00000000-0000-4000-8000-000000008206','00000000-0000-4000-8000-000000008207',0);

insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version) values
 ('00000000-0000-4000-8000-000000008210','00000000-0000-4000-8000-000000008203','Rate A','residential',30,17,0,'2026-01-01','2026-01-02',true,1),
 ('00000000-0000-4000-8000-000000008211','00000000-0000-4000-8000-000000008203','Rate B','residential',30,17,0,'2026-01-03',null,true,2);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) values
 ('00000000-0000-4000-8000-000000008210',0,100,1.5),
 ('00000000-0000-4000-8000-000000008210',100,null,4.5),
 ('00000000-0000-4000-8000-000000008211',0,null,2.5);

create temporary table g8b_invoice as
select * from private.mizan_issue_invoice_for_reading('00000000-0000-4000-8000-000000008208',null,null);
select is((select print_identity_snapshot #>> '{customer_snapshot,name}' from g8b_invoice),
 'Reliability customer','the invoice stores issue-time customer identity');
select is((select print_identity_snapshot #>> '{issuer_snapshot,authority}' from g8b_invoice),
 'Reliability central','the issuing authority is captured through the parent relationship');
select is((select print_identity_snapshot #>> '{meter_snapshot,physical_serial}' from g8b_invoice),
 'BILL082','physical identity survives later meter changes');
select ok((select jsonb_array_length(print_identity_snapshot #> '{tariff_snapshot,0,tier_lines}')=1
 and (print_identity_snapshot->>'due_date')::date=due_date from g8b_invoice),
 'the print snapshot includes priced tier allocations and the recorded due date');
update public.customers set name_ar='Changed after issue' where id='00000000-0000-4000-8000-000000008205';
select is((select print_identity_snapshot from public.invoices where id=(select id from g8b_invoice)),
 (select print_identity_snapshot from g8b_invoice),'editing a source entity leaves historical identity intact');
select throws_ok($q$update public.invoices set print_identity_snapshot=null where id=(select id from g8b_invoice)$q$,
 '55000','INVOICE_PRINT_IDENTITY_IMMUTABLE','snapshot cannot be erased');

select is((select jsonb_array_length(print_identity_snapshot #> '{tariff_snapshot,0,tariff_brackets}') from g8b_invoice),2,
 'the snapshot retains all tariff brackets including unused tiers');
select is((select (print_identity_snapshot #>> '{tariff_snapshot,0,allowance_m3}')::numeric from g8b_invoice),0.1::numeric,
 'baseline allowance uses the actual two-day segment');
select is((select (print_identity_snapshot #>> '{tariff_snapshot,0,fixed_fee}')::numeric from g8b_invoice),1::numeric,
 'fixed fee is rounded after proration across two days of a 30-day tariff');
select throws_ok($q$update public.invoices set calculation_snapshot='{}' where id=(select id from g8b_invoice)$q$,
 '55000','INVOICE_CALCULATION_IMMUTABLE','the calculation snapshot cannot be rewritten');
update public.tariff_tiers set price_per_m3=99 where tariff_id='00000000-0000-4000-8000-000000008210';
select is((select calculation_snapshot #>> '{segments,0,tariff_brackets,0,price_per_m3}' from public.invoices where id=(select id from g8b_invoice)),
 '1.5','later rates do not change the issued calculation snapshot');

update public.invoices set status='void',issue_date='2026-01-04 08:00Z'
 where id='00000000-0000-4000-8000-000000008209';
update public.invoices set issue_date='2026-01-04 08:00Z' where id=(select id from g8b_invoice);
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008203','2026-01-04','2026-01-05')
 ->>'period_new_invoiced_amount')::numeric,(select total_amount from g8b_invoice),'void invoice is excluded from net new billings');

insert into public.tanks(id,project_id,code,capacity_m3,full_water_height_m,created_at) values
 ('00000000-0000-4000-8000-000000008215','00000000-0000-4000-8000-000000008203','G8B-TANK',100,5,'2026-01-01');
insert into public.wells(id,project_id,code,name_ar) values
 ('00000000-0000-4000-8000-000000008216','00000000-0000-4000-8000-000000008203','G8B-WELL','G8B well');
insert into public.pumps(id,project_id,well_id,code) values
 ('00000000-0000-4000-8000-000000008217','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008216','G8B-PUMP');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('00000000-0000-4000-8000-000000008218','00000000-0000-4000-8000-000000008203',
  '00000000-0000-4000-8000-000000008216','00000000-0000-4000-8000-000000008217','G8B-PROD','G8B-PROD-SERIAL');
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by) values
 ('00000000-0000-4000-8000-000000008221','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008218',
  '00000000-0000-4000-8000-000000008216','00000000-0000-4000-8000-000000008217',0,'2026-01-04 09:00+03','start','00000000-0000-4000-8000-000000008204'),
 ('00000000-0000-4000-8000-000000008222','00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008218',
  '00000000-0000-4000-8000-000000008216','00000000-0000-4000-8000-000000008217',50,'2026-01-04 10:00+03','stop','00000000-0000-4000-8000-000000008204');
insert into public.pump_operation_cycles(project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by) values
 ('00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008216',
  '00000000-0000-4000-8000-000000008217','00000000-0000-4000-8000-000000008218',
  '2026-01-04 09:00+03','2026-01-04 10:00+03','00000000-0000-4000-8000-000000008221','00000000-0000-4000-8000-000000008222',50,'completed','00000000-0000-4000-8000-000000008204','00000000-0000-4000-8000-000000008204');

set local role authenticated;
select ok(not has_table_privilege('authenticated','private.tank_level_readings','SELECT'),
 'tank records are private even to authenticated users');
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008203','2026-01-04','2026-01-05')
 ->>'tank_storage_adjusted')::boolean,false,'missing boundary reads do not assume zero');
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008215',
 '2026-01-05 00:00+03','00000000-0000-4000-8000-000000008219',null,2);
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000008203','00000000-0000-4000-8000-000000008215',
 '2026-01-04 00:00+03','00000000-0000-4000-8000-000000008220',20);
select is((select current_level_m3 from public.tanks where id='00000000-0000-4000-8000-000000008215'),
 40::numeric,'backdated direct volume does not regress the latest calibrated volume');
select is((select tank_storage_delta_m3 from public.mizan_water_balance
  where project_id='00000000-0000-4000-8000-000000008203' and period_date='2026-01-04'),
 20::numeric,'project-day view computes positive storage change');
select is((public.mizan_operational_report('00000000-0000-4000-8000-000000008203','2026-01-04','2026-01-05')
 ->>'water_balance_adjusted_gap_m3')::numeric,27::numeric,'report calculates production minus recorded consumption minus stored volume');
select throws_ok($q$select public.mizan_list_tank_level_readings('00000000-0000-4000-8000-000000008299')$q$,
 '42501','TANK_LEVEL_FORBIDDEN','list denies a project outside authenticated scope');
reset role;
select * from finish();
rollback;

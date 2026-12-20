-- Local pgTAP contract. Reuse the measured production chain from contract 091.
begin;
select plan(13);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009101','Balance central','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000009102','Balance child','sub_tenant','active','00000000-0000-4000-8000-000000009101');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000009103','Balance project','00000000-0000-4000-8000-000000009102','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009104','authenticated','authenticated','g8-091-manager@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000009104','g8-091-manager@test.invalid','Balance manager','project_manager',
  '00000000-0000-4000-8000-000000009102','00000000-0000-4000-8000-000000009103');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009104',true);

insert into public.customers(id,project_id,name_ar,connection_date,household_members) values
 ('00000000-0000-4000-8000-000000009105','00000000-0000-4000-8000-000000009103','Balance customer','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date) values
 ('00000000-0000-4000-8000-000000009106','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009105','BILL091','2026-01-01');
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) values
 ('00000000-0000-4000-8000-000000009107','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009105','00000000-0000-4000-8000-000000009106','2026-01-01 08:00Z',0,0,'recorded'),
 ('00000000-0000-4000-8000-000000009108','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009105','00000000-0000-4000-8000-000000009106','2026-01-04 08:00Z',3,3,'recorded');

insert into public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,
 issue_date,grand_total,total_amount,balance,status,meter_id,source_reading_id,current_reading)
 values ('00000000-0000-4000-8000-000000009109','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009105','NRW-A','2026-01-03','2026-01-04','2026-01-04 08:00Z',100,100,100,'unpaid','00000000-0000-4000-8000-000000009106','00000000-0000-4000-8000-000000009108',3);
insert into public.tanks(id,project_id,code,capacity_m3,full_water_height_m,created_at) values
 ('00000000-0000-4000-8000-000000009115','00000000-0000-4000-8000-000000009103','NRW-TANK',100,5,'2026-01-01');
insert into public.wells(id,project_id,code,name_ar) values
 ('00000000-0000-4000-8000-000000009116','00000000-0000-4000-8000-000000009103','NRW-WELL','NRW well');
insert into public.pumps(id,project_id,well_id,code) values
 ('00000000-0000-4000-8000-000000009117','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009116','NRW-PUMP');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('00000000-0000-4000-8000-000000009118','00000000-0000-4000-8000-000000009103',
  '00000000-0000-4000-8000-000000009116','00000000-0000-4000-8000-000000009117','NRW-PROD','NRW-PROD-SERIAL');
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by) values
 ('00000000-0000-4000-8000-000000009121','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009118',
  '00000000-0000-4000-8000-000000009116','00000000-0000-4000-8000-000000009117',0,'2026-01-04 09:00+03','start','00000000-0000-4000-8000-000000009104'),
 ('00000000-0000-4000-8000-000000009122','00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009118',
  '00000000-0000-4000-8000-000000009116','00000000-0000-4000-8000-000000009117',50,'2026-01-04 10:00+03','stop','00000000-0000-4000-8000-000000009104');
insert into public.pump_operation_cycles(project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by) values
 ('00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009116',
  '00000000-0000-4000-8000-000000009117','00000000-0000-4000-8000-000000009118',
  '2026-01-04 09:00+03','2026-01-04 10:00+03','00000000-0000-4000-8000-000000009121','00000000-0000-4000-8000-000000009122',50,'completed','00000000-0000-4000-8000-000000009104','00000000-0000-4000-8000-000000009104');
reset role;
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009131','Second child','sub_tenant','active','00000000-0000-4000-8000-000000009101'),('00000000-0000-4000-8000-000000009132','Separate main','main_tenant','active',null);
insert into public.projects(id,name_ar,status,tenant_id) values
 ('00000000-0000-4000-8000-000000009133','Unmeasured','active','00000000-0000-4000-8000-000000009131'),('00000000-0000-4000-8000-000000009134','External','active','00000000-0000-4000-8000-000000009132');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009130','authenticated','authenticated','central091@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id) values
 ('00000000-0000-4000-8000-000000009130','central091@test.invalid','Central','central_governance','00000000-0000-4000-8000-000000009101');
set local request.jwt.claim.sub='';
update public.projects set design_capacity=100, operational_capacity=80
where id='00000000-0000-4000-8000-000000009103';
-- Resolved faults count toward reported incidents without opening additional work orders.
insert into public.faults (project_id,fault_number,reported_at,status) values
 ('00000000-0000-4000-8000-000000009103','TRACE-A','2026-01-02 21:00Z','resolved'),
 ('00000000-0000-4000-8000-000000009103','TRACE-END','2026-01-04 21:00Z','resolved'),
 ('00000000-0000-4000-8000-000000009134','TRACE-OUT','2026-01-03 22:00Z','resolved');
insert into public.maintenance_work_orders(project_id,work_order_number,type,status,created_at) values
 ('00000000-0000-4000-8000-000000009103','TRACE-WO','corrective','open','2026-01-01 10:00Z'),
 ('00000000-0000-4000-8000-000000009134','TRACE-OUT-WO','corrective','open','2026-01-01 10:00Z');

set local role authenticated;
set local request.jwt.claim.sub='00000000-0000-4000-8000-000000009130';
select is((select count(*) from public.mizan_central_supervisory_report('2026-01-03','2026-01-05',
 '00000000-0000-4000-8000-000000009134')),0::bigint,'P1-06 outside project has no supervisory source');
select is((select array_agg(fault_number) from public.faults where fault_number like 'TRACE-%'
 and reported_at>='2026-01-03 00:00+03' and reported_at<'2026-01-05 00:00+03'),
 array['TRACE-A'],'P1-06 only the authorized fault inside the half-open Aden window');
select is((select array_agg(work_order_number) from public.maintenance_work_orders where work_order_number like 'TRACE-%'
 and created_at<'2026-01-05 00:00+03' and status in ('open','in_progress','review_required')),
 array['TRACE-WO'],'P1-06 open carry-in order visible, foreign order hidden');
select is((select sum(production_m3) from public.pump_operation_cycles
 where project_id='00000000-0000-4000-8000-000000009103' and status='completed'
 and stopped_at>='2026-01-03 00:00+03' and stopped_at<'2026-01-05 00:00+03'),
 50::numeric,'P1-06 completed pump source visible within project and period');
select is((select count(*) from public.invoices where invoice_number='NRW-A'),0::bigint,
 'P1-06 central role cannot inspect individual invoices');
select throws_ok($$select public.mizan_governed_report('00000000-0000-4000-8000-000000009103','2026-01-03','2026-01-05')$$,
 '42501','REPORT_ACCESS_FORBIDDEN','P1-06 central role cannot bypass invoice projection via governed report');
select ok((select r->'operation' @> '{"fault_count":1,"open_maintenance_count":1,"period_new_invoiced_amount":100}'
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05','00000000-0000-4000-8000-000000009103') r),
 'P1-06 project totals match the fault, open order and billing period');
select ok((select r @> '{"design_capacity_m3_day":100,"days":2,"capacity_utilization_percent":25,"operation":{"production_m3":50,"has_production_measurement":true}}'
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05','00000000-0000-4000-8000-000000009103') r),
 'P1-02 measured production over two days yields 25 percent of design');
select is((select operational_capacity from public.projects where id='00000000-0000-4000-8000-000000009103'),
 80::numeric,'P1-02 operational declaration remains independent');
select ok((select r->'operation' @> '{"has_production_measurement":false}' and r->'capacity_utilization_percent'='null'::jsonb
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05','00000000-0000-4000-8000-000000009133') r),
 'P1-02 absent measurements cannot establish zero utilization');

set local request.jwt.claim.sub='00000000-0000-4000-8000-000000009104';
select throws_ok($$select public.mizan_central_supervisory_report('2026-01-03','2026-01-05')$$,
 '42501','SUPERVISORY_REPORT_FORBIDDEN','P1-06 local manager denied portfolio');
select ok(public.mizan_governed_report('00000000-0000-4000-8000-000000009103','2026-01-03','2026-01-05')
 #> '{report_snapshot,details,invoices}' @> '[{"invoice_number":"NRW-A","total_amount":100}]',
 'P1-06 authorized manager sees invoice source in the scoped report');
select throws_ok($$select public.mizan_governed_report('00000000-0000-4000-8000-000000009134','2026-01-03','2026-01-05')$$,
 '42501','REPORT_ACCESS_FORBIDDEN','P1-06 manager denied foreign source');
select * from finish();
rollback;

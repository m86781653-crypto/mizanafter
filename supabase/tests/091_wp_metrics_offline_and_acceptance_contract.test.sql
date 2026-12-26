begin;
select plan(12);

-- SEC-N01: effective privileges and resolution.
SELECT ok(not exists (
  select 1 from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid=p.pronamespace
  where n.nspname in ('public','private') and p.prosecdef
    and (not coalesce(p.proconfig @> array['search_path=""'],false)
         or has_function_privilege('anon',p.oid,'EXECUTE')
         or (has_function_privilege('service_role',p.oid,'EXECUTE') and not coalesce((
     p.oid in (
       'public.get_user_tenant_id()'::regprocedure,
       'public.is_main_tenant_user()'::regprocedure,
       'public.is_tenant_manager()'::regprocedure,
       'public.validate_meter_reading_invariants()'::regprocedure
     )
     and p.proowner='postgres'::regrole
     and p.proacl @> array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and p.proacl <@ array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and not has_function_privilege('authenticated',p.oid,'EXECUTE')
   ),false)))
), 'Every definer has an empty path, denies anonymous execution and permits only the recorded service exceptions');

-- G8-P1-TICKET-01; PR183_CLOSURE_2026-12-22.md:18-26.
-- The approved service exceptions must match the exact recorded ACL and owner.
SELECT is((select count(*) from pg_catalog.pg_proc p
  where p.prosecdef and coalesce(p.proconfig @> array['search_path=""'],false)
    and not has_function_privilege('anon',p.oid,'EXECUTE')
    and p.oid in (
       'public.get_user_tenant_id()'::regprocedure,
       'public.is_main_tenant_user()'::regprocedure,
       'public.is_tenant_manager()'::regprocedure,
       'public.validate_meter_reading_invariants()'::regprocedure
     )
     and p.proowner='postgres'::regrole
     and p.proacl @> array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and p.proacl <@ array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and not has_function_privilege('authenticated',p.oid,'EXECUTE')
), 4::bigint, 'Four recorded historical service grants match their exact approved boundary');

-- Existing RLS (022, 068) and invoker dependencies. New signatures fail this gate.
SELECT ok(not exists (
  select 1 from pg_catalog.pg_proc p where p.pronamespace='private'::regnamespace
  and (has_function_privilege('anon',p.oid,'EXECUTE')
    or has_function_privilege('service_role',p.oid,'EXECUTE')
    or (has_function_privilege('authenticated',p.oid,'EXECUTE') and p.oid not in (
      'private._mizan_operational_metrics(uuid,date,date)'::regprocedure,
      'private.mizan_can_access_project(uuid)'::regprocedure,
      'private.mizan_can_write_project(uuid,text,text)'::regprocedure,
      'private.mizan_clear_must_change_password(uuid)'::regprocedure,
      'private.mizan_current_receivables(uuid)'::regprocedure,
      'private.mizan_evidence_project_id(text)'::regprocedure,
      'private.mizan_has_permission(text)'::regprocedure,
      'private.mizan_interruption_evidence_cleanup_allowed(text)'::regprocedure,
      'private.mizan_interruption_evidence_upload_allowed(text)'::regprocedure,
      'private.mizan_is_platform_admin()'::regprocedure,
      'private.mizan_tank_storage_delta(uuid,timestamp with time zone,timestamp with time zone)'::regprocedure,
      'private.mizan_user_must_change_password()'::regprocedure,
      'private.mizan_user_project_id()'::regprocedure,
      'private.mizan_user_role()'::regprocedure,
      'private.mizan_user_tenant_id()'::regprocedure
    )))
), 'No additional private execution beyond the protected dependency set');

select is((select count(*) from pg_catalog.pg_proc p where p.pronamespace='private'::regnamespace
  and has_function_privilege('authenticated',p.oid,'EXECUTE')),15::bigint,'DEC-RM-10 retains exactly fifteen dependencies');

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

set local role authenticated;

select ok(public.mizan_operational_report('00000000-0000-4000-8000-000000009103','2026-01-03','2026-01-05')
 @> '{"has_tank_measurement":false,"system_input_m3":null,"nrw_m3":null,"nrw_percent":null}',
 'Missing boundary observations cannot produce a loss estimate');
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009115',
 '2026-01-05 00:00+03','00000000-0000-4000-8000-000000009119',null,2);
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009115',
 '2026-01-03 00:00+03','00000000-0000-4000-8000-000000009120',20);

select ok(public.mizan_operational_report('00000000-0000-4000-8000-000000009103','2026-01-03','2026-01-05')
 @> '{"has_tank_measurement":true,"has_consumption_measurement":true,"has_production_measurement":true,
      "production_m3":50,"tank_storage_delta_m3":20,"system_input_m3":30,"billed_consumption_m3":3,
      "nrw_m3":27,"nrw_percent":90,"water_balance_adjusted_gap_m3":27}',
 'Tank gain reduces input, billed volume yields 27 m3 and 90% NRW');
select ok(public.mizan_operational_report('00000000-0000-4000-8000-000000009103','2026-02-01','2026-03-01')
 @> '{"has_production_measurement":false,"has_consumption_measurement":false,"nrw_m3":null,"nrw_percent":null}',
 'Missing production and consumption stay unknown');
reset role;
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009131','Second child','sub_tenant','active','00000000-0000-4000-8000-000000009101'),('00000000-0000-4000-8000-000000009132','Separate main','main_tenant','active',null);
insert into public.projects(id,name_ar,status,tenant_id) values
 ('00000000-0000-4000-8000-000000009133','Unmeasured','active','00000000-0000-4000-8000-000000009131'),('00000000-0000-4000-8000-000000009134','External','active','00000000-0000-4000-8000-000000009132');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009130','authenticated','authenticated','central091@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id) values
 ('00000000-0000-4000-8000-000000009130','central091@test.invalid','Central','central_governance','00000000-0000-4000-8000-000000009101');
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009130',true);
select ok((select r->'portfolio_summary' @>
 '{"project_count":1,"nrw_project_count":1,"production_m3":50,"system_input_m3":30,"billed_consumption_m3":3,
   "nrw_m3":27,"nrw_percent":90,"period_new_invoiced_amount":100,"approved_collected_amount":0,
   "collection_efficiency_percent":0,"current_outstanding_amount":100,"open_maintenance_count":0,"open_service_interruption_count":0}'
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05','00000000-0000-4000-8000-000000009103') r),
 'Project filter also scopes portfolio water, cash, receivables and operations');
select ok((select count(*)=2 and bool_and(r ? 'operation' and r->'portfolio_summary' @>
 '{"project_count":2,"nrw_project_count":1,"period_new_invoiced_amount":100,"nrw_m3":null,"nrw_percent":null}')
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05') r),
 'Only direct children contribute, missing evidence blocks portfolio loss, detail rows remain available');
select is((select count(*) from public.mizan_central_supervisory_report('2026-01-03','2026-01-05','00000000-0000-4000-8000-000000009134')),
 0::bigint,'An outside project cannot return summary or detail');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009104',true);
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009115','2026-01-04 00:00+03','00000000-0000-4000-8000-000000009135',0);
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009103','00000000-0000-4000-8000-000000009115','2026-01-06 00:00+03','00000000-0000-4000-8000-000000009136',50);
select ok(public.mizan_operational_report('00000000-0000-4000-8000-000000009103','2026-01-04','2026-01-06')
 @> '{"system_input_m3":0,"nrw_m3":null,"nrw_percent":null}', 'Measured zero input is distinct from missing measurements and never divides by zero');
reset role;
-- Complete the second project with distinct production and net invoicing.
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000009134','authenticated','authenticated','g8-091-b-manager@test.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000009134','g8-091-b-manager@test.invalid','Balance manager','project_manager',
  '00000000-0000-4000-8000-000000009131','00000000-0000-4000-8000-000000009133');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009134',true);

insert into public.customers(id,project_id,name_ar,connection_date,household_members) values
 ('00000000-0000-4000-8000-000000009135','00000000-0000-4000-8000-000000009133','Balance customer','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date) values
 ('00000000-0000-4000-8000-000000009136','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009135','BILL091B','2026-01-01');
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,consumption,status) values
 ('00000000-0000-4000-8000-000000009137','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009135','00000000-0000-4000-8000-000000009136','2026-01-01 08:00Z',0,0,'recorded'),
 ('00000000-0000-4000-8000-000000009138','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009135','00000000-0000-4000-8000-000000009136','2026-01-04 08:00Z',3,3,'recorded');

insert into public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,
 issue_date,grand_total,total_amount,balance,status,meter_id,source_reading_id,current_reading)
 values ('00000000-0000-4000-8000-000000009139','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009135','NRW-B-A','2026-01-03','2026-01-04','2026-01-04 08:00Z',200,200,200,'unpaid','00000000-0000-4000-8000-000000009136','00000000-0000-4000-8000-000000009138',3);
insert into public.tanks(id,project_id,code,capacity_m3,full_water_height_m,created_at) values
 ('00000000-0000-4000-8000-000000009145','00000000-0000-4000-8000-000000009133','NRW-B-TANK',100,5,'2026-01-01');
insert into public.wells(id,project_id,code,name_ar) values
 ('00000000-0000-4000-8000-000000009146','00000000-0000-4000-8000-000000009133','NRW-B-WELL','NRW-B well');
insert into public.pumps(id,project_id,well_id,code) values
 ('00000000-0000-4000-8000-000000009147','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009146','NRW-B-PUMP');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('00000000-0000-4000-8000-000000009148','00000000-0000-4000-8000-000000009133',
  '00000000-0000-4000-8000-000000009146','00000000-0000-4000-8000-000000009147','NRW-B-PROD','NRW-B-PROD-SERIAL');
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by) values
 ('00000000-0000-4000-8000-000000009151','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009148',
  '00000000-0000-4000-8000-000000009146','00000000-0000-4000-8000-000000009147',0,'2026-01-04 09:00+03','start','00000000-0000-4000-8000-000000009134'),
 ('00000000-0000-4000-8000-000000009152','00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009148',
  '00000000-0000-4000-8000-000000009146','00000000-0000-4000-8000-000000009147',40,'2026-01-04 10:00+03','stop','00000000-0000-4000-8000-000000009134');
insert into public.pump_operation_cycles(project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by) values
 ('00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009146',
  '00000000-0000-4000-8000-000000009147','00000000-0000-4000-8000-000000009148',
  '2026-01-04 09:00+03','2026-01-04 10:00+03','00000000-0000-4000-8000-000000009151','00000000-0000-4000-8000-000000009152',40,'completed','00000000-0000-4000-8000-000000009134','00000000-0000-4000-8000-000000009134');

set local role authenticated;

select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009145',
 '2026-01-05 00:00+03','00000000-0000-4000-8000-000000009149',null,2);
select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009133','00000000-0000-4000-8000-000000009145',
 '2026-01-03 00:00+03','00000000-0000-4000-8000-000000009150',20);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000009130',true);
select ok((select count(*)=2 and bool_and(r->'portfolio_summary' @>
 '{"project_count":2,"nrw_project_count":2,"production_m3":90,"system_input_m3":50,
   "billed_consumption_m3":6,"nrw_m3":44,"nrw_percent":88,
   "period_new_invoiced_amount":300,"current_outstanding_amount":300}')
 from public.mizan_central_supervisory_report('2026-01-03','2026-01-05') r),
 'Portfolio adds both projects and weights NRW by input instead of averaging percentages');
select * from finish();
rollback;

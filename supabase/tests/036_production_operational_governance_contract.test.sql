BEGIN;
select plan(30);
select has_column('public','faults','causes_service_interruption','fault records interruption decision');
select has_column('public','faults','interruption_id','fault links interruption');
select has_column('public','service_interruptions','fault_id','interruption links fault');
select has_column('public','service_interruptions','reported_at','report time preserved');
select has_column('public','service_interruptions','started_at_source','start source preserved');
select has_column('public','service_interruptions','start_time_reason','manual start reason exists');
select has_column('public','service_interruptions','stop_reading_id','stop evidence linked');
select has_column('public','service_interruptions','restart_reading_id','restart evidence linked');
select has_column('public','service_interruptions','potentially_affected_production_m3','derived production impact exists');
select has_column('public','service_interruptions','coverage_equivalent_person_days','theoretical coverage exists');
select has_function('public','mizan_report_fault_with_impact','governed fault/impact RPC exists');
select has_function('public','mizan_capture_interruption_meter_reading','governed interruption evidence RPC exists');
select has_function('public','mizan_restore_service_interruption','governed restoration RPC exists');
select has_function('public','mizan_maintenance_report','arbitrary-period maintenance report exists');
select has_function('public','mizan_register_asset','governed asset registration exists');
select is(has_table_privilege('anon','public.faults','INSERT'),false,'anon cannot insert faults');
select is(has_table_privilege('authenticated','public.faults','INSERT'),false,'authenticated cannot directly insert faults');
select is(has_table_privilege('authenticated','public.service_interruptions','INSERT'),false,'authenticated cannot directly insert interruptions');
select is(has_table_privilege('authenticated','public.maintenance_work_orders','INSERT'),false,'authenticated cannot directly insert work orders');
select is(has_table_privilege('authenticated','public.assets','INSERT'),false,'authenticated cannot directly insert assets');
select is(has_function_privilege('authenticated','public.mizan_report_service_interruption(uuid,text,text,text,text,text,timestamptz,integer,numeric)','EXECUTE'),false,'legacy interruption report RPC is retired');
select is(has_function_privilege('authenticated','public.mizan_update_service_interruption_status(uuid,text,text)','EXECUTE'),false,'legacy interruption status RPC is retired');
select is(has_function_privilege('authenticated','public.mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)','EXECUTE'),false,'legacy fault RPC is retired');
select is(has_function_privilege('authenticated','public.mizan_update_fault_status(uuid,text,text)','EXECUTE'),false,'legacy fault status RPC is retired');
select is(has_function_privilege('authenticated','public.mizan_update_work_order_status(uuid,text,text)','EXECUTE'),false,'legacy work-order status RPC is retired');
select is(has_function_privilege('authenticated','public.mizan_monthly_maintenance_report(uuid,date)','EXECUTE'),false,'legacy monthly report RPC is retired');
select ok(position('operations_maintenance' in coalesce((select pg_get_constraintdef(oid) from pg_constraint where conrelid='private.subtenant_user_slots'::regclass and conname='subtenant_user_slots_role_check'),'')) > 0,'provisioning slots include all four operational roles');
-- §10.7. Old signatures must stay inaccessible even through inherited grants.
-- A dropped overload is safe. A name-only check would also reject its successor.
SELECT ok(NOT EXISTS (
  SELECT 1
  FROM (VALUES
    ('mizan_create_invoice(uuid,uuid,uuid,numeric,date,date)'),
    ('mizan_create_invoice(uuid,uuid,uuid,date,date)'),
    ('mizan_record_payment(uuid,numeric,text,text,text)'),
    ('mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)'),
    ('mizan_update_fault_status(uuid,text,text)'),
    ('mizan_update_work_order_status(uuid,text)'),
    ('mizan_update_work_order_status(uuid,text,text)'),
    ('mizan_report_service_interruption(uuid,text,text,text,text,text,timestamptz,integer,numeric)'),
    ('mizan_update_service_interruption_status(uuid,text,text)'),
    ('mizan_monthly_maintenance_report(uuid,date)'),
    ('mizan_create_customer_with_meter(uuid,text,text,text,text,text,integer,date,text,text,text,integer,text)'),
    ('mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text)'),
    ('mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text)'),
    ('mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text)'),
    ('mizan_create_subtenant(text,text,text)'),
    ('mizan_provision_subtenant_auto(uuid,text,text,text,text,text,text,numeric,text,text,integer,numeric,numeric,text,date,uuid,jsonb)')
  ) AS retired(signature)
  CROSS JOIN (VALUES ('anon'),('authenticated')) AS caller(role_name)
  WHERE has_function_privilege(caller.role_name::name, to_regprocedure('public.' || retired.signature), 'EXECUTE')
), 'Retired operational signatures are absent or deny both client roles');

SELECT ok(NOT EXISTS (
  SELECT 1 FROM (VALUES
    ('mizan_assign_work_order(uuid,uuid,date)'),
    ('mizan_record_payment(uuid,numeric,text,text,text,uuid)'),
    ('mizan_report_fault_with_impact(uuid,text,text,text,uuid,uuid,uuid,boolean,text,timestamptz,text,text,text,uuid,numeric)'),
    ('mizan_restore_service_interruption(uuid,uuid,numeric)'),
    ('mizan_close_work_order(uuid,text)'),
    ('mizan_maintenance_report(uuid,date,date)'),
    ('mizan_create_customer_with_meter(uuid,text,text,text,text,text,integer,text,text,text,integer,text)'),
    ('mizan_submit_verified_production_capture(text,text)'),
    ('mizan_provision_taiz_subtenant(text,text,text,text,text,text,numeric,text,text,integer,numeric,text,date,uuid,jsonb)')
  ) AS successor(signature)
  WHERE has_function_privilege('authenticated',to_regprocedure('public.' || successor.signature),'EXECUTE') IS NOT TRUE
     OR has_function_privilege('anon',to_regprocedure('public.' || successor.signature),'EXECUTE') IS NOT FALSE
), 'Governed successors exist and keep the authenticated versus anonymous boundary');

-- This compatibility overload intentionally remains executable, but cannot assign.
SET LOCAL ROLE authenticated;
SELECT throws_ok($$SELECT public.mizan_assign_work_order(
  '00000000-0000-4000-8000-000000000001'::uuid, 'legacy'::text, NULL::date)$$,
  '42501','WORK_ORDER_TEXT_ASSIGNMENT_DISABLED','Text assignment fails before looking up a work order');
RESET ROLE;

select * from finish();
ROLLBACK;

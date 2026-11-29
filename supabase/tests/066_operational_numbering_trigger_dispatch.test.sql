BEGIN;
SELECT plan(23);

SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.wells'::regclass AND t.tgname='mizan_assign_well_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_well_number()')), 'wells trigger remains bound to typed well routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.pumps'::regclass AND t.tgname='mizan_assign_pump_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_pump_number()')), 'pumps trigger remains bound to typed pump routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.tanks'::regclass AND t.tgname='mizan_assign_tank_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_tank_number()')), 'tanks trigger remains bound to typed tank routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.assets'::regclass AND t.tgname='mizan_assign_asset_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_asset_number()')), 'assets trigger remains bound to typed asset routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.customers'::regclass AND t.tgname='mizan_assign_customer_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_customer_number()')), 'customers trigger remains bound to typed customer routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.meters'::regclass AND t.tgname='mizan_assign_meter_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_meter_number()')), 'meters trigger remains bound to typed meter routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.faults'::regclass AND t.tgname='mizan_assign_fault_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_fault_number()')), 'faults trigger remains bound to typed fault routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.maintenance_work_orders'::regclass AND t.tgname='mizan_assign_work_order_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_work_order_number()')), 'work-order trigger remains bound to typed routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.service_interruptions'::regclass AND t.tgname='mizan_assign_interruption_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_operational_number()')), 'service-interruption trigger remains bound to generic routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.field_tasks'::regclass AND t.tgname='mizan_assign_field_task_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_field_task_number()')), 'field-task trigger remains bound to typed routine');
SELECT ok(EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid='public.invoices'::regclass AND t.tgname='mizan_assign_invoice_number' AND NOT t.tgisinternal AND t.tgfoid=to_regprocedure('public.mizan_assign_invoice_number()')), 'invoice trigger remains bound to typed routine');

SELECT ok(
  position('to_jsonb(NEW)' IN pg_get_functiondef('public.mizan_assign_operational_number()'::regprocedure)) > 0
  AND position('jsonb_populate_record' IN pg_get_functiondef('public.mizan_assign_operational_number()'::regprocedure)) > 0
  AND position('NEW.' IN pg_get_functiondef('public.mizan_assign_operational_number()'::regprocedure)) = 0
  AND position('interruption_number' IN pg_get_functiondef('public.mizan_assign_operational_number()'::regprocedure)) > 0,
  'generic routine dispatches via JSONB and contains no table-specific NEW.field dereference'
);

WITH inserted AS (
  INSERT INTO public.wells(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000000909','00000000-0000-4000-8000-000000000903','DBV numbering well') RETURNING code
)
SELECT ok((SELECT code ~ '^WELL-[0-9]{6}$' FROM inserted), 'well number is generated with the established WELL prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.pumps(id,project_id,well_id) VALUES ('00000000-0000-4000-8000-000000000910','00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000905') RETURNING code
)
SELECT ok((SELECT code ~ '^PUMP-[0-9]{6}$' FROM inserted), 'pump number is generated with the established PUMP prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.tanks(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000000911','00000000-0000-4000-8000-000000000903','DBV numbering tank') RETURNING code
)
SELECT ok((SELECT code ~ '^TANK-[0-9]{6}$' FROM inserted), 'tank number is generated with the established TANK prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.assets(id,project_id,asset_code,name_ar) VALUES ('00000000-0000-4000-8000-000000000912','00000000-0000-4000-8000-000000000903',null,'DBV numbering asset') RETURNING asset_code
)
SELECT ok((SELECT asset_code ~ '^AST-[0-9]{6}$' FROM inserted), 'asset number is generated with the established AST prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.customers(id,project_id,customer_number,name_ar) VALUES ('00000000-0000-4000-8000-000000000913','00000000-0000-4000-8000-000000000903',null,'DBV numbering customer') RETURNING customer_number
)
SELECT ok((SELECT customer_number ~ '^CUS-[0-9]{6}$' FROM inserted), 'customer number is generated with the established CUS prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number) VALUES ('00000000-0000-4000-8000-000000000914','00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000913',null,'DBV-METER-SERIAL-066') RETURNING meter_number
)
SELECT ok((SELECT meter_number ~ '^MTR-[0-9]{6}
WITH inserted AS (
  INSERT INTO public.faults(id,project_id,fault_number) VALUES ('00000000-0000-4000-8000-000000000915','00000000-0000-4000-8000-000000000903',null) RETURNING fault_number
)
SELECT ok((SELECT fault_number ~ '^FLT-[0-9]{6}$' FROM inserted), 'fault number is generated with the established FLT prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.maintenance_work_orders(id,project_id,work_order_number) VALUES ('00000000-0000-4000-8000-000000000916','00000000-0000-4000-8000-000000000903',null) RETURNING work_order_number
)
SELECT ok((SELECT work_order_number ~ '^WO-[0-9]{6}$' FROM inserted), 'work-order number is generated with the established WO prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.service_interruptions(id,project_id,interruption_number,interruption_type,interruption_class,severity,status,reported_by)
  VALUES ('00000000-0000-4000-8000-000000000917','00000000-0000-4000-8000-000000000903',null,'service_stop','unplanned','medium','open','00000000-0000-4000-8000-000000000904')
  RETURNING interruption_number
)
SELECT ok((SELECT interruption_number ~ '^INT-[0-9]{6}$' FROM inserted), 'service-interruption number is generated without dereferencing absent NEW fields');
WITH inserted AS (
  INSERT INTO public.field_tasks(id,project_id,task_number) VALUES ('00000000-0000-4000-8000-000000000918','00000000-0000-4000-8000-000000000903',null) RETURNING task_number
)
SELECT ok((SELECT task_number ~ '^TASK-[0-9]{6}$' FROM inserted), 'field-task number is generated with the established TASK prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.invoices(id,project_id,customer_id,meter_id,invoice_number,billing_period_start,billing_period_end,current_reading)
  VALUES ('00000000-0000-4000-8000-000000000919','00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000913','00000000-0000-4000-8000-000000000914',null,'2026-01-01','2026-01-31',100)
  RETURNING invoice_number,source_reading_id
)
SELECT ok((
  SELECT invoice_number ~ '^INV-[0-9]{6}$'
    AND source_reading_id='00000000-0000-4000-8000-000000000920'
  FROM inserted
), 'invoice number is generated and bound to its matching recorded meter-reading source');

SELECT * FROM finish();
ROLLBACK;
 FROM inserted), 'meter number is generated with the established MTR prefix and six-digit sequence');
INSERT INTO public.meter_readings(
  id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,reading_method,status
) VALUES (
  '00000000-0000-4000-8000-000000000920',
  '00000000-0000-4000-8000-000000000914',
  '00000000-0000-4000-8000-000000000903',
  '00000000-0000-4000-8000-000000000913',
  100,50,50,'2026-01-31T12:00:00+03:00','manual','recorded'
);
WITH inserted AS (
  INSERT INTO public.faults(id,project_id,fault_number) VALUES ('00000000-0000-4000-8000-000000000915','00000000-0000-4000-8000-000000000903',null) RETURNING fault_number
)
SELECT ok((SELECT fault_number ~ '^FLT-[0-9]{6}$' FROM inserted), 'fault number is generated with the established FLT prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.maintenance_work_orders(id,project_id,work_order_number) VALUES ('00000000-0000-4000-8000-000000000916','00000000-0000-4000-8000-000000000903',null) RETURNING work_order_number
)
SELECT ok((SELECT work_order_number ~ '^WO-[0-9]{6}$' FROM inserted), 'work-order number is generated with the established WO prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.service_interruptions(id,project_id,interruption_number,interruption_type,interruption_class,severity,status,reported_by)
  VALUES ('00000000-0000-4000-8000-000000000917','00000000-0000-4000-8000-000000000903',null,'service_stop','unplanned','medium','open','00000000-0000-4000-8000-000000000904')
  RETURNING interruption_number
)
SELECT ok((SELECT interruption_number ~ '^INT-[0-9]{6}$' FROM inserted), 'service-interruption number is generated without dereferencing absent NEW fields');
WITH inserted AS (
  INSERT INTO public.field_tasks(id,project_id,task_number) VALUES ('00000000-0000-4000-8000-000000000918','00000000-0000-4000-8000-000000000903',null) RETURNING task_number
)
SELECT ok((SELECT task_number ~ '^TASK-[0-9]{6}$' FROM inserted), 'field-task number is generated with the established TASK prefix and six-digit sequence');
WITH inserted AS (
  INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end)
  VALUES ('00000000-0000-4000-8000-000000000919','00000000-0000-4000-8000-000000000903','00000000-0000-4000-8000-000000000913',null,'2026-01-01','2026-01-31')
  RETURNING invoice_number
)
SELECT ok((SELECT invoice_number ~ '^INV-[0-9]{6}$' FROM inserted), 'invoice number is generated with the established INV prefix and six-digit sequence');

SELECT * FROM finish();
ROLLBACK;

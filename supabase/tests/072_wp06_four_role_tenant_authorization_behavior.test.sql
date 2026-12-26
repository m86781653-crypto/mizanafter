BEGIN;
SELECT plan(62);

-- Disposable synthetic tenants/projects/users. All fixture rows and role changes
-- are contained in this transaction and removed by the final ROLLBACK.
INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000801','WP06 Tenant A','WP06 Tenant A','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000000802','WP06 Tenant B','WP06 Tenant B','main_tenant','active',NULL);

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES
 ('00000000-0000-4000-8000-000000000811','WP06 Project A','00000000-0000-4000-8000-000000000801','active'),
 ('00000000-0000-4000-8000-000000000812','WP06 Project B','00000000-0000-4000-8000-000000000802','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000821','authenticated','authenticated','wp06-pm@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000822','authenticated','authenticated','wp06-reader@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000823','authenticated','authenticated','wp06-collector@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000824','authenticated','authenticated','wp06-maintenance@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id,project_id)
VALUES
 ('00000000-0000-4000-8000-000000000821','wp06-pm@test.invalid','WP06 Project Manager','project_manager',false,'00000000-0000-4000-8000-000000000801','00000000-0000-4000-8000-000000000811'),
 ('00000000-0000-4000-8000-000000000822','wp06-reader@test.invalid','WP06 Meter Reader','meter_reader',false,'00000000-0000-4000-8000-000000000801','00000000-0000-4000-8000-000000000811'),
 ('00000000-0000-4000-8000-000000000823','wp06-collector@test.invalid','WP06 Collection Officer','collection_officer',false,'00000000-0000-4000-8000-000000000801','00000000-0000-4000-8000-000000000811'),
 ('00000000-0000-4000-8000-000000000824','wp06-maintenance@test.invalid','WP06 Operations Maintenance','operations_maintenance',false,'00000000-0000-4000-8000-000000000801','00000000-0000-4000-8000-000000000811');

INSERT INTO public.pumps (id,project_id,code)
VALUES
 ('00000000-0000-4000-8000-000000000831','00000000-0000-4000-8000-000000000811','WP06-PUMP-A'),
 ('00000000-0000-4000-8000-000000000832','00000000-0000-4000-8000-000000000812','WP06-PUMP-B');

INSERT INTO public.customers (id,project_id,customer_number,name_ar)
VALUES
 ('00000000-0000-4000-8000-000000000841','00000000-0000-4000-8000-000000000811','WP06-CUST-A','WP06 Customer A'),
 ('00000000-0000-4000-8000-000000000842','00000000-0000-4000-8000-000000000812','WP06-CUST-B','WP06 Customer B');

INSERT INTO public.payments (id,project_id,receipt_number,amount)
VALUES
 ('00000000-0000-4000-8000-000000000851','00000000-0000-4000-8000-000000000811','WP06-PAY-A',1),
 ('00000000-0000-4000-8000-000000000852','00000000-0000-4000-8000-000000000812','WP06-PAY-B',1);

INSERT INTO public.field_tasks (id,project_id,task_number,task_type,status,priority)
VALUES
 ('00000000-0000-4000-8000-000000000861','00000000-0000-4000-8000-000000000811','WP06-TASK-A','reading','assigned','medium'),
 ('00000000-0000-4000-8000-000000000862','00000000-0000-4000-8000-000000000812','WP06-TASK-B','reading','assigned','medium');

SET LOCAL ROLE anon;
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id IN ('00000000-0000-4000-8000-000000000831','00000000-0000-4000-8000-000000000832')),0,'anon cannot read pumps');
SELECT throws_ok($q$SELECT count(*) FROM public.customers WHERE id IN ('00000000-0000-4000-8000-000000000841','00000000-0000-4000-8000-000000000842')$q$,'42501',NULL,'anon cannot read customers');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id IN ('00000000-0000-4000-8000-000000000851','00000000-0000-4000-8000-000000000852')),0,'anon cannot read payments');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id IN ('00000000-0000-4000-8000-000000000861','00000000-0000-4000-8000-000000000862')),0,'anon cannot read field_tasks');
RESET ROLE;

SET LOCAL ROLE authenticated;

-- project_manager: project.read on own project, no cross-project visibility;
-- project.manage/customer.manage permit scoped operational writes. Payment duties
-- are separated: project managers approve, while collection officers record.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000821',true);
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000831'),1,'project_manager reads own-project pumps');
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000832'),0,'project_manager cannot read cross-project pumps');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000841'),1,'project_manager reads own-project customers');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000842'),0,'project_manager cannot read cross-project customers');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000851'),1,'project_manager reads own-project payments');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000852'),0,'project_manager cannot read cross-project payments');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000861'),1,'project_manager reads own-project field tasks');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000862'),0,'project_manager cannot read cross-project field tasks');
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000000811'::uuid),'project_manager authorization helper accepts assigned project');
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000000812'::uuid),'project_manager authorization helper rejects another tenant project');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'pumps','insert'),'project_manager can manage pumps in assigned project');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'customers','insert'),'project_manager can manage customers in assigned project');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','insert'),'project_manager cannot record payments');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','update'),'project_manager can review payments in assigned project');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'field_tasks','insert'),'project_manager can create field tasks in assigned project');

-- meter_reader: read-only project visibility; no writes to the four tested tables.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000822',true);
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000831'),1,'meter_reader reads own-project pumps');
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000832'),0,'meter_reader cannot read cross-project pumps');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000841'),1,'meter_reader reads own-project customers');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000842'),0,'meter_reader cannot read cross-project customers');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000851'),1,'meter_reader reads own-project payments');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000852'),0,'meter_reader cannot read cross-project payments');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000861'),1,'meter_reader reads own-project field tasks');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000862'),0,'meter_reader cannot read cross-project field tasks');
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000000811'::uuid),'meter_reader authorization helper accepts assigned project');
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000000812'::uuid),'meter_reader authorization helper rejects another tenant project');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'pumps','insert'),'meter_reader cannot manage pumps');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'customers','insert'),'meter_reader cannot manage customers');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','insert'),'meter_reader cannot record payments');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'field_tasks','insert'),'meter_reader cannot create field tasks');

-- collection_officer: read-only visibility plus collection.record for payments only.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000823',true);
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000831'),1,'collection_officer reads own-project pumps');
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000832'),0,'collection_officer cannot read cross-project pumps');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000841'),1,'collection_officer reads own-project customers');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000842'),0,'collection_officer cannot read cross-project customers');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000851'),1,'collection_officer reads own-project payments');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000852'),0,'collection_officer cannot read cross-project payments');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000861'),1,'collection_officer reads own-project field tasks');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000862'),0,'collection_officer cannot read cross-project field tasks');
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000000811'::uuid),'collection_officer authorization helper accepts assigned project');
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000000812'::uuid),'collection_officer authorization helper rejects another tenant project');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'pumps','insert'),'collection_officer cannot manage pumps');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'customers','insert'),'collection_officer cannot manage customers');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','insert'),'collection_officer can record payments in assigned project');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','update'),'collection_officer cannot approve payments');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'field_tasks','insert'),'collection_officer cannot create field tasks');

-- operations_maintenance: project.read and maintenance permissions do not imply
-- write access to pumps, customers, payments, or field_tasks.
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000824',true);
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000831'),1,'operations_maintenance reads own-project pumps');
SELECT is((SELECT count(*)::integer FROM public.pumps WHERE id='00000000-0000-4000-8000-000000000832'),0,'operations_maintenance cannot read cross-project pumps');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000841'),1,'operations_maintenance reads own-project customers');
SELECT is((SELECT count(*)::integer FROM public.customers WHERE id='00000000-0000-4000-8000-000000000842'),0,'operations_maintenance cannot read cross-project customers');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000851'),1,'operations_maintenance reads own-project payments');
SELECT is((SELECT count(*)::integer FROM public.payments WHERE id='00000000-0000-4000-8000-000000000852'),0,'operations_maintenance cannot read cross-project payments');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000861'),1,'operations_maintenance reads own-project field tasks');
SELECT is((SELECT count(*)::integer FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000862'),0,'operations_maintenance cannot read cross-project field tasks');
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000000811'::uuid),'operations_maintenance authorization helper accepts assigned project');
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000000812'::uuid),'operations_maintenance authorization helper rejects another tenant project');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'pumps','insert'),'operations_maintenance cannot manage pumps');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'customers','insert'),'operations_maintenance cannot manage customers');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'payments','insert'),'operations_maintenance cannot record payments');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000811'::uuid,'field_tasks','insert'),'operations_maintenance cannot create field tasks');

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

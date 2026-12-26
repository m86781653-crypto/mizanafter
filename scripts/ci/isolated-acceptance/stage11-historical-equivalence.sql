BEGIN;
SELECT plan(6);

-- Synthetic tenant/project/user fixtures; all changes are rolled back.
INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000701','WP05 Tenant A','WP05 Tenant A','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000000702','WP05 Tenant B','WP05 Tenant B','main_tenant','active',NULL);

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES
 ('00000000-0000-4000-8000-000000000711','WP05 Project A','00000000-0000-4000-8000-000000000701','active'),
 ('00000000-0000-4000-8000-000000000712','WP05 Project B','00000000-0000-4000-8000-000000000702','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000721','authenticated','authenticated','wp05-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000722','authenticated','authenticated','wp05-b@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000723','authenticated','authenticated','wp05-reader@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000724','authenticated','authenticated','wp05-collector@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000725','authenticated','authenticated','wp05-maintenance@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000726','authenticated','authenticated','wp05-central@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id,project_id)
VALUES
 ('00000000-0000-4000-8000-000000000721','wp05-a@test.invalid','WP05 Project A User','project_manager',false,'00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000711'),
 ('00000000-0000-4000-8000-000000000722','wp05-b@test.invalid','WP05 Project B User','project_manager',false,'00000000-0000-4000-8000-000000000702','00000000-0000-4000-8000-000000000712'),
 ('00000000-0000-4000-8000-000000000723','wp05-reader@test.invalid','WP05 Meter Reader','meter_reader',false,'00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000711'),
 ('00000000-0000-4000-8000-000000000724','wp05-collector@test.invalid','WP05 Collection Officer','collection_officer',false,'00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000711'),
 ('00000000-0000-4000-8000-000000000725','wp05-maintenance@test.invalid','WP05 Operations Maintenance','operations_maintenance',false,'00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000711'),
 ('00000000-0000-4000-8000-000000000726','wp05-central@test.invalid','WP05 Central Governance','central_governance',false,'00000000-0000-4000-8000-000000000701','00000000-0000-4000-8000-000000000711');

INSERT INTO public.field_tasks (id,project_id,task_number,task_type,status,priority)
VALUES
 ('00000000-0000-4000-8000-000000000731','00000000-0000-4000-8000-000000000711','WP05-A-001','reading','assigned','medium'),
 ('00000000-0000-4000-8000-000000000732','00000000-0000-4000-8000-000000000712','WP05-B-001','reading','assigned','medium');


-- The historical 15 B policies were defined on these exact tables.
WITH expected(tab) AS (SELECT unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']))
SELECT is((SELECT count(*) FROM expected e WHERE
 (SELECT count(*) FROM pg_policies p WHERE p.schemaname='public' AND p.tablename=e.tab AND p.cmd='UPDATE' AND p.permissive='PERMISSIVE')=1
 AND EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public' AND p.tablename=e.tab AND p.cmd='UPDATE'
 AND p.roles=ARRAY['authenticated']::name[] AND p.qual ~ 'mizan_can_write_project' AND p.with_check ~ 'mizan_can_write_project')
 AND NOT EXISTS(SELECT 1 FROM pg_policies p WHERE p.schemaname='public' AND p.tablename=e.tab AND p.cmd='ALL' AND p.permissive='PERMISSIVE')
),15::bigint,'all 15 historical B update control surfaces survive');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000000721';
WITH changed AS (UPDATE public.field_tasks SET priority='high' WHERE id='00000000-0000-4000-8000-000000000731' RETURNING id) SELECT is((SELECT count(*) FROM changed),1::bigint,'own task update allowed');
WITH changed AS (UPDATE public.field_tasks SET priority='high' WHERE id='00000000-0000-4000-8000-000000000732' RETURNING id) SELECT is((SELECT count(*) FROM changed),0::bigint,'foreign task update filtered');
SELECT throws_ok($$UPDATE public.field_tasks SET project_id='00000000-0000-4000-8000-000000000712' WHERE id='00000000-0000-4000-8000-000000000731'$$,'42501',NULL,'own task cannot be moved to another project');
RESET ROLE;
SELECT is((SELECT project_id FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000731'),'00000000-0000-4000-8000-000000000711'::uuid,'rejected move retains original project');
SELECT is((SELECT priority FROM public.field_tasks WHERE id='00000000-0000-4000-8000-000000000732'),'medium','foreign task unchanged');
SELECT * FROM finish();
ROLLBACK;

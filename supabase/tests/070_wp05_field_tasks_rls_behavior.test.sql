BEGIN;
SELECT plan(27);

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

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname='public' AND tablename='field_tasks'
     AND roles && ARRAY['anon','public']::name[]),
  0,
  'field_tasks has no anon or PUBLIC RLS policies'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname='public' AND tablename='field_tasks'
     AND left(policyname, 13) = 'mizan_tenant_'),
  0,
  'no legacy mizan_tenant_* policy remains on field_tasks'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname='public' AND tablename='field_tasks'
     AND policyname IN ('sel_ftasks','ins_ftasks','upd_ftasks','del_ftasks')
     AND roles=ARRAY['authenticated']::name[]),
  4,
  'the four canonical field-task policies target authenticated only'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname='public' AND tablename='field_tasks'),
  4,
  'field_tasks has exactly four policies and no parallel permissive policy'
);

SELECT ok(
  EXISTS (SELECT 1 FROM pg_policies
          WHERE schemaname='public' AND tablename='field_tasks'
            AND policyname='sel_ftasks'
            AND qual ILIKE '%mizan_can_access_project%'
            AND qual ILIKE '%mizan_has_permission%'
            AND qual ILIKE '%project.read%'
            AND qual ILIKE '%central_governance%'),
  'field-task reads require project access and project.read permission'
);

SELECT is(
  (SELECT count(*)::integer FROM pg_policies
   WHERE schemaname='public' AND tablename='field_tasks'
     AND roles=ARRAY['authenticated']::name[]
     AND (
       (policyname='ins_ftasks' AND cmd='INSERT' AND with_check ILIKE '%mizan_can_write_project%')
       OR (policyname='upd_ftasks' AND cmd='UPDATE'
           AND qual ILIKE '%mizan_can_write_project%'
           AND with_check ILIKE '%mizan_can_write_project%')
       OR (policyname='del_ftasks' AND cmd='DELETE' AND qual ILIKE '%mizan_can_write_project%')
     )),
  3,
  'field-task writes use the canonical project-scoped authorization helper'
);

SET LOCAL ROLE anon;
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id IN ('00000000-0000-4000-8000-000000000731','00000000-0000-4000-8000-000000000732')),
  0,
  'anon cannot read field-task rows'
);
RESET ROLE;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000721',true);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE project_id='00000000-0000-4000-8000-000000000711'),
  1,
  'Project A authenticated user can read its own project task'
);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000732'),
  0,
  'Project A authenticated user cannot read Project B task'
);

SELECT lives_ok(
  $$INSERT INTO public.field_tasks (id,project_id,task_number,task_type,status,priority)
    VALUES ('00000000-0000-4000-8000-000000000733','00000000-0000-4000-8000-000000000711','WP05-A-WRITE-001','reading','assigned','medium')$$,
  'authorized project_manager can insert a field task in its assigned project'
);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000733'),
  1,
  'authorized project_manager insert persists the expected task'
);

SELECT lives_ok(
  $$UPDATE public.field_tasks SET priority='high'
    WHERE id='00000000-0000-4000-8000-000000000733'$$,
  'authorized project_manager can update a field task in its assigned project'
);
SELECT is(
  (SELECT priority FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000733'),
  'high',
  'authorized project_manager update persists the changed priority'
);

SELECT ok(
  NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000711'::uuid,'field_tasks','delete'),
  'project_manager is not granted field-task deletion by the current permission matrix'
);
SELECT lives_ok(
  $$DELETE FROM public.field_tasks
    WHERE id='00000000-0000-4000-8000-000000000733'$$,
  'project_manager DELETE statement is safely filtered by RLS without an error'
);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000733'),
  1,
  'project_manager DELETE does not remove the task; the row remains'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000723',true);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000731'),
  1,
  'meter_reader can read its assigned project task'
);
SELECT ok(
  NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000711'::uuid,'field_tasks','delete'),
  'meter_reader cannot delete field tasks'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000724',true);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000731'),
  1,
  'collection_officer can read its assigned project task'
);
SELECT ok(
  NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000711'::uuid,'field_tasks','delete'),
  'collection_officer cannot delete field tasks'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000725',true);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000731'),
  1,
  'operations_maintenance can read its assigned project task'
);
SELECT ok(
  NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000000711'::uuid,'field_tasks','delete'),
  'operations_maintenance cannot delete field tasks'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000726',true);
SELECT is(private.mizan_user_role(),'central_governance',
  'central governance identity resolves from the authenticated profile');
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000731'),
  0,
  'central_governance cannot read field tasks even when project scope is assigned'
);

RESET ROLE;
-- Simulate a valid operational role that no longer has project.read. The role
-- catalog change is fixture-only and is reverted by the enclosing ROLLBACK.
DELETE FROM public.mizan_role_permissions
WHERE role_code='operations_maintenance'
  AND permission_code='project.read';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000725',true);
SELECT is(private.mizan_has_permission('project.read'),false,
  'operations_maintenance without project.read is denied that permission');
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE id='00000000-0000-4000-8000-000000000731'),
  0,
  'authenticated operational role without project.read cannot read field tasks'
);

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000722',true);
SELECT is(
  (SELECT count(*)::integer FROM public.field_tasks
   WHERE project_id='00000000-0000-4000-8000-000000000712'),
  1,
  'Project B authenticated user can read its own project task'
);

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

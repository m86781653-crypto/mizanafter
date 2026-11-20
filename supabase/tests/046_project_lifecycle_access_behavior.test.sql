BEGIN;
SELECT plan(13);

-- Deterministic fixtures; the transaction is rolled back at the end.
INSERT INTO public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000301','Lifecycle Main A','Lifecycle Main A','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000000302','Lifecycle Sub A','Lifecycle Sub A','sub_tenant','active','00000000-0000-4000-8000-000000000301'),
 ('00000000-0000-4000-8000-000000000303','Lifecycle Main B','Lifecycle Main B','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000000304','Lifecycle Sub B Archived','Lifecycle Sub B Archived','sub_tenant','archived','00000000-0000-4000-8000-000000000303'),
 ('00000000-0000-4000-8000-000000000305','Lifecycle Main C Archived','Lifecycle Main C Archived','main_tenant','archived',NULL);

INSERT INTO public.projects (id,name_ar,tenant_id,status)
VALUES
 ('00000000-0000-4000-8000-000000000311','Lifecycle active project A','00000000-0000-4000-8000-000000000302','active'),
 ('00000000-0000-4000-8000-000000000312','Lifecycle archived project A','00000000-0000-4000-8000-000000000302','archived'),
 ('00000000-0000-4000-8000-000000000313','Lifecycle active project B','00000000-0000-4000-8000-000000000304','active'),
 ('00000000-0000-4000-8000-000000000314','Lifecycle archived project B','00000000-0000-4000-8000-000000000304','archived'),
 ('00000000-0000-4000-8000-000000000315','Lifecycle active project C','00000000-0000-4000-8000-000000000305','active');

INSERT INTO auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
VALUES
 ('00000000-0000-4000-8000-000000000321','authenticated','authenticated','lifecycle-sub-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000322','authenticated','authenticated','lifecycle-main-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000323','authenticated','authenticated','lifecycle-archived-sub-b@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000324','authenticated','authenticated','lifecycle-platform-admin@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000326','authenticated','authenticated','lifecycle-archived-main-c@test.invalid',now(),now(),now(),'{}'::jsonb);

INSERT INTO public.profiles (id,email,full_name,role,must_change_password,tenant_id)
VALUES
 ('00000000-0000-4000-8000-000000000321','lifecycle-sub-a@test.invalid','Lifecycle Sub A User','project_manager',false,'00000000-0000-4000-8000-000000000302'),
 ('00000000-0000-4000-8000-000000000322','lifecycle-main-a@test.invalid','Lifecycle Main A User','project_manager',false,'00000000-0000-4000-8000-000000000301'),
 ('00000000-0000-4000-8000-000000000323','lifecycle-archived-sub-b@test.invalid','Lifecycle Archived Sub B User','project_manager',false,'00000000-0000-4000-8000-000000000304'),
 ('00000000-0000-4000-8000-000000000324','lifecycle-platform-admin@test.invalid','Lifecycle Platform Admin','super_admin',false,NULL),
 ('00000000-0000-4000-8000-000000000326','lifecycle-archived-main-c@test.invalid','Lifecycle Archived Main C User','project_manager',false,'00000000-0000-4000-8000-000000000305');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000311'),true,'active subtenant user can access own active project');
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000312'),false,'active subtenant user cannot access archived project');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000322',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000311'),true,'active main tenant retains central access to active subtenant project');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000323',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000313'),false,'archived subtenant user cannot access active project');
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000314'),false,'archived subtenant user cannot access archived project in archived tenant');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000326',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000315'),false,'archived main tenant user cannot access active project');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000313'),false,'subtenant user cannot access another tenant project');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000324',true);
SELECT is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000312'),true,'platform admin retains explicit governance access to archived project');

-- Exercise the actual RLS policy as authenticated, not only the helper.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
SELECT is((SELECT count(*)::int FROM public.projects WHERE id='00000000-0000-4000-8000-000000000311'),1,'authenticated user reads own active project through RLS');
SELECT is((SELECT count(*)::int FROM public.projects WHERE id='00000000-0000-4000-8000-000000000312'),0,'authenticated user cannot read archived project through RLS');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000323',true);
SELECT is((SELECT count(*)::int FROM public.projects WHERE id='00000000-0000-4000-8000-000000000313'),0,'authenticated archived subtenant user cannot read active project through RLS');

SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000326',true);
SELECT is((SELECT count(*)::int FROM public.projects WHERE id='00000000-0000-4000-8000-000000000315'),0,'authenticated archived main tenant user cannot read active project through RLS');

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

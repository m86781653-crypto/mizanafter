begin;
select plan(9);

-- Isolated fixtures: the entire test transaction is rolled back.
insert into public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000401','RLS Main A','RLS Main A','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000402','RLS Sub A','RLS Sub A','sub_tenant','active','00000000-0000-4000-8000-000000000401'),
 ('00000000-0000-4000-8000-000000000403','RLS Main B','RLS Main B','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000404','RLS Sub B Archived','RLS Sub B Archived','sub_tenant','archived','00000000-0000-4000-8000-000000000403');

insert into public.projects (id,name_ar,tenant_id,status)
values
 ('00000000-0000-4000-8000-000000000411','RLS active project A','00000000-0000-4000-8000-000000000402','active'),
 ('00000000-0000-4000-8000-000000000412','RLS archived project A','00000000-0000-4000-8000-000000000402','archived'),
 ('00000000-0000-4000-8000-000000000413','RLS project B under archived tenant','00000000-0000-4000-8000-000000000404','active');

insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values
 ('00000000-0000-4000-8000-000000000421','authenticated','authenticated','rls-project-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000422','authenticated','authenticated','rls-platform-admin@test.invalid',now(),now(),now(),'{}'::jsonb);

insert into public.profiles (id,email,full_name,role,must_change_password,tenant_id,project_id)
values
 ('00000000-0000-4000-8000-000000000421','rls-project-a@test.invalid','RLS Project A User','project_manager','false','00000000-0000-4000-8000-000000000402','00000000-0000-4000-8000-000000000411'),
 ('00000000-0000-4000-8000-000000000422','rls-platform-admin@test.invalid','RLS Platform Admin','super_admin','false',null,null);

insert into public.customers (id,project_id,customer_number,name_ar)
values
 ('00000000-0000-4000-8000-000000000431','00000000-0000-4000-8000-000000000411','RLS-A-1','RLS customer A'),
 ('00000000-0000-4000-8000-000000000432','00000000-0000-4000-8000-000000000413','RLS-B-1','RLS customer B');

set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000421',true);
select is((select count(*) from public.customers where id='00000000-0000-4000-8000-000000000431'),1::bigint,
  'project A user can read own project customer through table RLS');
select is((select count(*) from public.customers where id='00000000-0000-4000-8000-000000000432'),0::bigint,
  'project A user cannot read project B customer through table RLS');
select is((with changed as (
  update public.customers set name_ar='forbidden cross-project update'
  where id='00000000-0000-4000-8000-000000000432' returning 1
) select count(*) from changed),0::bigint,
  'project A user cannot modify project B customer through table RLS');
select is((with changed as (
  update public.projects set name_ar=name_ar || ' unauthorized'
  where id='00000000-0000-4000-8000-000000000413' returning 1
) select count(*) from changed),0::bigint,
  'project A user cannot modify project B through project UPDATE policy');
select is((with changed as (
  update public.projects set name_ar=name_ar || ' unauthorized'
  where id='00000000-0000-4000-8000-000000000412' returning 1
) select count(*) from changed),0::bigint,
  'project A user cannot modify an archived project through project UPDATE policy');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000422',true);
select is((select count(*) from public.customers where id='00000000-0000-4000-8000-000000000432'),1::bigint,
  'platform admin retains cross-project customer read access');
select is((with changed as (
  update public.projects set name_ar=name_ar || ' admin-reviewed'
  where id='00000000-0000-4000-8000-000000000412' returning 1
) select count(*) from changed),1::bigint,
  'platform admin retains authorized access to update an archived project');
select is((select private.mizan_can_access_project('00000000-0000-4000-8000-000000000413')),false,
  'archived tenant denies project access even when project status is active');

reset role;
select * from finish();
rollback;

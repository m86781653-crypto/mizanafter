begin;
select plan(14);

-- Deterministic fixtures, fully rolled back at the end of the test.
insert into public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000301','Lifecycle Main A','Lifecycle Main A','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000302','Lifecycle Sub A','Lifecycle Sub A','sub_tenant','active','00000000-0000-4000-8000-000000000301'),
 ('00000000-0000-4000-8000-000000000303','Lifecycle Main B','Lifecycle Main B','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000304','Lifecycle Sub B Archived','Lifecycle Sub B Archived','sub_tenant','archived','00000000-0000-4000-8000-000000000303');

insert into public.projects (id,name_ar,tenant_id,status)
values
 ('00000000-0000-4000-8000-000000000311','Lifecycle active project A','00000000-0000-4000-8000-000000000302','active'),
 ('00000000-0000-4000-8000-000000000312','Lifecycle archived project A','00000000-0000-4000-8000-000000000302','archived'),
 ('00000000-0000-4000-8000-000000000313','Lifecycle active project B','00000000-0000-4000-8000-000000000304','active');

insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values
 ('00000000-0000-4000-8000-000000000321','authenticated','authenticated','lifecycle-sub-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000322','authenticated','authenticated','lifecycle-main-a@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000323','authenticated','authenticated','lifecycle-archived-sub-b@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000324','authenticated','authenticated','lifecycle-platform-admin@test.invalid',now(),now(),now(),'{}'::jsonb);

insert into public.profiles (id,email,full_name,role,must_change_password,tenant_id)
values
 ('00000000-0000-4000-8000-000000000321','lifecycle-sub-a@test.invalid','Lifecycle Sub A User','project_manager',false,'00000000-0000-4000-8000-000000000302'),
 ('00000000-0000-4000-8000-000000000322','lifecycle-main-a@test.invalid','Lifecycle Main A User','project_manager',false,'00000000-0000-4000-8000-000000000301'),
 ('00000000-0000-4000-8000-000000000323','lifecycle-archived-sub-b@test.invalid','Lifecycle Archived Sub B User','project_manager',false,'00000000-0000-4000-8000-000000000304'),
 ('00000000-0000-4000-8000-000000000324','lifecycle-platform-admin@test.invalid','Lifecycle Platform Admin','super_admin',false,null);


-- Additional fixtures exercise actual table RLS, not only the authorization helper.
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
 ('00000000-0000-4000-8000-000000000421','rls-project-a@test.invalid','RLS Project A User','project_manager',false,'00000000-0000-4000-8000-000000000402','00000000-0000-4000-8000-000000000411'),
 ('00000000-0000-4000-8000-000000000422','rls-platform-admin@test.invalid','RLS Platform Admin','super_admin',false,null,null);

insert into public.customers (id,project_id,customer_number,name_ar)
values
 ('00000000-0000-4000-8000-000000000431','00000000-0000-4000-8000-000000000411','RLS-A-1','RLS customer A'),
 ('00000000-0000-4000-8000-000000000432','00000000-0000-4000-8000-000000000413','RLS-B-1','RLS customer B');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000311'),true,
  'active subtenant user can access own active project');
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000312'),false,
  'active subtenant user cannot access archived project');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000322',true);
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000311'),true,
  'active main tenant retains central access to active subtenant project');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000323',true);
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000313'),false,
  'archived subtenant user cannot access active project');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000321',true);
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000313'),false,
  'subtenant user cannot access another tenant project');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000324',true);
select is(private.mizan_can_access_project('00000000-0000-4000-8000-000000000312'),true,
  'platform admin retains explicit governance access to archived project');


-- Diagnostic only: expose any surviving policy dependency on revoked legacy helpers.
select diag(coalesce((
  select string_agg(
    format('%I.%I policy=%I command=%s roles=%s using=%s check=%s',
      p.schemaname, p.tablename, p.policyname, p.cmd, p.roles::text,
      coalesce(p.qual, '<null>'), coalesce(p.with_check, '<null>')),
    E'\n' order by p.schemaname, p.tablename, p.policyname
  )
  from pg_policies p
  where p.schemaname = 'public'
    and p.tablename in (
      select distinct legacy.tablename
      from pg_policies legacy
      where legacy.schemaname = 'public'
        and (concat_ws(' ', legacy.qual, legacy.with_check) like '%get_user_project_id(%'
          or concat_ws(' ', legacy.qual, legacy.with_check) like '%is_super_admin(%')
    )
), 'No legacy-helper policies found.'));

-- Switch to the real API role so PostgreSQL evaluates table policies.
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

-- WP-SYNC-01: exercise the nine-argument RPC with real project-scoped FKs.
begin;
select plan(10);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008801','Central 088','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008802','Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000008801'),
 ('00000000-0000-4000-8000-000000008803','Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000008801');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008804','Project A','00000000-0000-4000-8000-000000008802','active'),
 ('00000000-0000-4000-8000-000000008805','Project B','00000000-0000-4000-8000-000000008803','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000008806','authenticated','authenticated','pm088@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000008807','authenticated','authenticated','om088@example.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('00000000-0000-4000-8000-000000008806','pm088@example.invalid','PM A','project_manager','00000000-0000-4000-8000-000000008802','00000000-0000-4000-8000-000000008804'),
 ('00000000-0000-4000-8000-000000008807','om088@example.invalid','OM A','operations_maintenance','00000000-0000-4000-8000-000000008802','00000000-0000-4000-8000-000000008804');
insert into public.tanks(id,project_id,name_ar,capacity_m3) values
 ('00000000-0000-4000-8000-000000008808','00000000-0000-4000-8000-000000008804','Tank A',100),
 ('00000000-0000-4000-8000-000000008809','00000000-0000-4000-8000-000000008805','Tank B',100);
insert into public.assets(id,project_id,asset_code,name_ar) values
 ('00000000-0000-4000-8000-000000008810','00000000-0000-4000-8000-000000008805',null,'Asset B');

select ok(p.prosecdef and p.proconfig @> array['search_path=""'],
 'security definer and empty search path on the canonical signature')
from pg_proc p where p.oid='public.mizan_create_targeted_work_order(uuid,text,text,text,text,date,uuid,text,uuid)'::regprocedure;

select ok(has_function_privilege('authenticated',p.oid,'execute')
 and not has_function_privilege('anon',p.oid,'execute')
 and not has_function_privilege('service_role',p.oid,'execute'),
 'execute is restricted to the authenticated application role')
from pg_proc p where p.oid='public.mizan_create_targeted_work_order(uuid,text,text,text,text,date,uuid,text,uuid)'::regprocedure;

set local role authenticated;
set local request.jwt.claim.sub='00000000-0000-4000-8000-000000008806';
select is((public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008804','088 valid','inspection','medium',null,null,null,
 'tank','00000000-0000-4000-8000-000000008808')).tank_id,
 '00000000-0000-4000-8000-000000008808'::uuid,'PM receives the linked tank in the returned row');

select throws_ok($$select public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008804','088 asset','inspection','medium',null,null,null,
 'asset','00000000-0000-4000-8000-000000008810')$$,
 '23503',null,'cross-project asset rejected during INSERT');
select throws_ok($$select public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008804','088 tank','inspection','medium',null,null,null,
 'tank','00000000-0000-4000-8000-000000008809')$$,
 '23503',null,'cross-project tank rejected during the second write');
select throws_ok($$select public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008805','088 foreign','inspection','medium',null,null,null,
 'tank','00000000-0000-4000-8000-000000008809')$$,
 '42501','WORK_ORDER_CREATE_FORBIDDEN','PM cannot target another project');
select throws_ok($$select public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008804','088 name','inspection','medium','name',null,null,
 'tank','00000000-0000-4000-8000-000000008808')$$,
 '42501','WORK_ORDER_ASSIGNMENT_RPC_REQUIRED','free-text assignment remains disabled');

set local request.jwt.claim.sub='00000000-0000-4000-8000-000000008807';
select throws_ok($$select public.mizan_create_targeted_work_order(
 '00000000-0000-4000-8000-000000008804','088 OM','inspection','medium',null,null,null,
 'tank','00000000-0000-4000-8000-000000008808')$$,
 '42501','WORK_ORDER_CREATE_FORBIDDEN_MANUAL','OM cannot create a manual work order');

-- Count without RLS filtering so hidden partial rows also fail the test.
reset role;
select is((select count(*) from public.maintenance_work_orders wo where wo.project_id in
 ('00000000-0000-4000-8000-000000008804','00000000-0000-4000-8000-000000008805')),
 1::bigint,'only one order persisted across both projects');
select is((select wo.tank_id from public.maintenance_work_orders wo
 where wo.project_id='00000000-0000-4000-8000-000000008804' and wo.description='088 valid'),
 '00000000-0000-4000-8000-000000008808'::uuid,'no partial order or overwritten target after failures');
select * from finish();
rollback;

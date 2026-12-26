-- Local disposable database only. Tests exact signatures under real SQL role impersonation and rollback.
BEGIN;
SELECT plan(24);
insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000009001','Central 090','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000009002','Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000009001'),
 ('00000000-0000-4000-8000-000000009003','Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000009001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000009004','Project A','00000000-0000-4000-8000-000000009002','active'), ('00000000-0000-4000-8000-000000009005','Project B','00000000-0000-4000-8000-000000009003','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data)
select id,'authenticated','authenticated',id::text||'@example.invalid','{}'
from unnest(array['00000000-0000-4000-8000-000000009006','00000000-0000-4000-8000-000000009007','00000000-0000-4000-8000-000000009008','00000000-0000-4000-8000-000000009009','00000000-0000-4000-8000-000000009030','00000000-0000-4000-8000-000000009031']::uuid[]) as u(id);
insert into public.profiles(id,email,full_name,role,tenant_id,project_id)
select id,id::text||'@example.invalid',name,role_name,tenant_id,project_id
from (values
 ('00000000-0000-4000-8000-000000009006'::uuid,'Reader','meter_reader','00000000-0000-4000-8000-000000009002'::uuid,'00000000-0000-4000-8000-000000009004'::uuid),
 ('00000000-0000-4000-8000-000000009007','Manager A','project_manager','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004'),
 ('00000000-0000-4000-8000-000000009008','Manager B','project_manager','00000000-0000-4000-8000-000000009003','00000000-0000-4000-8000-000000009005'),
 ('00000000-0000-4000-8000-000000009009','Collector','collection_officer','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004')
,('00000000-0000-4000-8000-000000009030','Admin','platform_admin','00000000-0000-4000-8000-000000009001',null)
,('00000000-0000-4000-8000-000000009031','Operator','operations_maintenance','00000000-0000-4000-8000-000000009002','00000000-0000-4000-8000-000000009004')
) as p(id,name,role_name,tenant_id,project_id);


INSERT INTO public.customers(id,project_id,name_ar,connection_date,household_members) VALUES
 ('00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009004','Synthetic A','2026-01-01',1),
 ('00000000-0000-4000-8000-000000009012','00000000-0000-4000-8000-000000009005','Synthetic B','2026-01-01',1);
UPDATE public.profiles SET must_change_password=false WHERE id='00000000-0000-4000-8000-000000009007';
UPDATE public.profiles SET must_change_password=true WHERE id='00000000-0000-4000-8000-000000009008';
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT is(private.mizan_user_tenant_id(),'00000000-0000-4000-8000-000000009002'::uuid,'manager A helper derives own tenant');
SELECT is(private.mizan_user_project_id(),'00000000-0000-4000-8000-000000009004'::uuid,'manager A helper derives own project');
SELECT is(public.get_user_project_id(),'00000000-0000-4000-8000-000000009004'::uuid,'public project helper agrees with actor');
SELECT is(private.mizan_user_role(),'project_manager','role derived from profile');
SELECT is(public.is_super_admin(),false,'operational manager is not platform admin');
SELECT is(private.mizan_user_must_change_password(),false,'own password state only');
SELECT ok(private.mizan_has_permission('project.read'),'manager has established read permission');
SELECT ok(NOT private.mizan_has_permission('governance.users.manage'),'manager has no central user permission');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000009004','meters','insert'),'own meter write authorized');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000009005','meters','insert'),'foreign meter write denied');
SELECT throws_ok($$SELECT private.mizan_clear_must_change_password('00000000-0000-4000-8000-000000009008')$$,'P0001','UNAUTHORIZED','cannot clear another actor password state');
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009008','Unapproved change',NULL,NULL)$$,'42501','FORBIDDEN','manager cannot use central user administration');
SELECT throws_ok($$SELECT public.mizan_add_meter_to_customer('00000000-0000-4000-8000-000000009005','00000000-0000-4000-8000-000000009012','ST10FOREIGN')$$,'42501','METER_WRITE_FORBIDDEN','manager cannot add meter to foreign project');
SELECT throws_ok($$SELECT public.mizan_add_meter_to_customer('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009012','ST10FOREIGN')$$,'22023','CUSTOMER_PROJECT_SCOPE_INVALID','manager cannot bind foreign customer to own project');
SELECT ok(public.mizan_add_meter_to_customer('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','ST10OWN') IS NOT NULL,'manager can add own meter through approved RPC');
SELECT is((SELECT count(*) FROM public.meters WHERE serial_number='ST10OWN'),1::bigint,'own meter persisted once');
SELECT is(public.mizan_list_reporting_cycles('00000000-0000-4000-8000-000000009004'),'[]'::jsonb,'empty own history is empty catalogue');
SELECT throws_ok($$SELECT public.mizan_list_reporting_cycles('00000000-0000-4000-8000-000000009005')$$,'42501','REPORT_ACCESS_FORBIDDEN','foreign history catalogue denied');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009008';
SELECT is(private.mizan_user_tenant_id(),'00000000-0000-4000-8000-000000009003'::uuid,'manager B helper derives own tenant');
SELECT is(private.mizan_user_project_id(),'00000000-0000-4000-8000-000000009005'::uuid,'manager B helper derives own project');
SELECT is(private.mizan_user_must_change_password(),true,'foreign rejected change did not clear password state');
SELECT is((SELECT count(*) FROM public.meters WHERE serial_number='ST10OWN'),0::bigint,'foreign manager cannot read newly created meter');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009030';
SELECT is(public.is_super_admin(),true,'platform administrator helper returns true for platform actor');
SET LOCAL request.jwt.claim.sub='';
SET LOCAL request.jwt.claims='{}';
SELECT ok(private.mizan_user_tenant_id() IS NULL AND private.mizan_user_role() IS NULL AND NOT private.mizan_has_permission('project.read'),'no actor fails closed in identity and permission helpers');
RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

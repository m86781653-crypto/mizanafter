-- Stage 11C: central profile-management scope, rollback-only.
BEGIN;
SELECT plan(10);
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



-- Synthetic DB fixtures only; not capture throughput or field acceptance.
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('00000000-0000-4000-8000-000000009050','Central stage11 foreign','main_tenant','active',null);
UPDATE public.tenants SET parent_tenant_id='00000000-0000-4000-8000-000000009050' WHERE id='00000000-0000-4000-8000-000000009003';
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000009051','authenticated','authenticated','stage11-central-a@example.invalid','{}'),
 ('00000000-0000-4000-8000-000000009052','authenticated','authenticated','stage11-central-b@example.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id) VALUES
 ('00000000-0000-4000-8000-000000009051','stage11-central-a@example.invalid','Synthetic Central A','central_governance','00000000-0000-4000-8000-000000009001'),
 ('00000000-0000-4000-8000-000000009052','stage11-central-b@example.invalid','Synthetic Central B','central_governance','00000000-0000-4000-8000-000000009050');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009051';
SELECT is(public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009006','Synthetic renamed reader',NULL,true)->>'status','success','own central may update child-project reader profile');
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009008','Forbidden',NULL,NULL)$$,'42501','FORBIDDEN_TARGET_SCOPE','central cannot change unrelated tenant profile');
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009030','Forbidden',NULL,NULL)$$,'42501','TARGET_ROLE_FORBIDDEN','central cannot modify platform administrator');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009052';
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009006','Forbidden',NULL,NULL)$$,'42501','FORBIDDEN_TARGET_SCOPE','second central cannot change first central child');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009009';
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009006','Forbidden',NULL,NULL)$$,'42501','FORBIDDEN','collector cannot change peer profile');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009031';
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009006','Forbidden',NULL,NULL)$$,'42501','FORBIDDEN','operator cannot change peer profile');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009006';
SELECT throws_ok($$SELECT public.mizan_manage_project_user_profile('00000000-0000-4000-8000-000000009006','Forbidden',NULL,NULL)$$,'42501','FORBIDDEN','reader cannot self-change governed profile');
RESET ROLE;
SELECT is((SELECT full_name FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'),'Synthetic renamed reader','authorized update retained; unauthorized updates did not persist');
SELECT is((SELECT full_name FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009008'),'Manager B','foreign profile unchanged');
SELECT is((SELECT count(*) FROM public.audit_logs WHERE reason='central_governance_identity_profile_update' AND record_id='00000000-0000-4000-8000-000000009006' AND actor_user_id='00000000-0000-4000-8000-000000009051'),1::bigint,'exactly one authorized audit record');
SELECT * FROM finish();
ROLLBACK;

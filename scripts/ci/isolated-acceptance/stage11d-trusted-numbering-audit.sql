-- Stage 11D: trusted sequencing and audit bodies, synthetic local transactions only.
BEGIN;
SELECT plan(11);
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


-- The diagnostic below reports actual legacy-body outcome; it never counts a legacy failure as PASS.
DO $probe$ BEGIN
 PERFORM public.next_seq_number('ST11D-LEGACY-PROBE');
 RAISE NOTICE 'ST11D_LEGACY_SEQUENCE_BODY SQLSTATE=00000';
EXCEPTION WHEN OTHERS THEN RAISE NOTICE 'ST11D_LEGACY_SEQUENCE_BODY SQLSTATE=% MESSAGE=%',SQLSTATE,SQLERRM;
END $probe$;
SELECT is(public.next_project_seq_number('ST11DSEQ','00000000-0000-4000-8000-000000009004'),'ST11DSEQ-PRO-0001','legacy project sequence starts at one for project A');
SELECT is(public.next_project_seq_number('ST11DSEQ','00000000-0000-4000-8000-000000009004'),'ST11DSEQ-PRO-0002','legacy project sequence increments for project A');
SELECT is(public.next_project_seq_number('ST11DSEQ','00000000-0000-4000-8000-000000009005'),'ST11DSEQ-PRO-0001','legacy project sequence has independent project B counter');
INSERT INTO public.wells(project_id,code,name_ar) VALUES ('00000000-0000-4000-8000-000000009004','W-020','Synthetic well');
SELECT is(public.mizan_next_project_code('00000000-0000-4000-8000-000000009004','well','ignored'),'W-021','governed numbering advances historical maximum');
SELECT is(public.mizan_next_project_code('00000000-0000-4000-8000-000000009004','well','ignored'),'W-022','governed numbering advances project counter');
SELECT is(public.mizan_next_project_code('00000000-0000-4000-8000-000000009005','well','ignored'),'W-001','governed numbering project B independent');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT set_config('stage11d.audit',private.mizan_write_audit('00000000-0000-4000-8000-000000009004','ST11D_INTERNAL_TEST','synthetic','00000000-0000-4000-8000-000000009085','{"state":"before"}','{"state":"after"}','synthetic test','success')::text,true) IS NOT NULL AS audit_ready \gset
SELECT is((SELECT actor_user_id FROM public.audit_logs WHERE event_id=current_setting('stage11d.audit')::uuid),'00000000-0000-4000-8000-000000009007'::uuid,'audit helper captures actor');
SELECT is((SELECT project_id FROM public.audit_logs WHERE event_id=current_setting('stage11d.audit')::uuid),'00000000-0000-4000-8000-000000009004'::uuid,'audit helper captures project');
SELECT is((SELECT before_data FROM public.audit_logs WHERE event_id=current_setting('stage11d.audit')::uuid),'{"state":"before"}'::jsonb,'audit retains before state');
SELECT is((SELECT after_data FROM public.audit_logs WHERE event_id=current_setting('stage11d.audit')::uuid),'{"state":"after"}'::jsonb,'audit retains after state');
SELECT is((SELECT result FROM public.audit_logs WHERE event_id=current_setting('stage11d.audit')::uuid),'success','audit result preserved');
SELECT * FROM finish();
ROLLBACK;

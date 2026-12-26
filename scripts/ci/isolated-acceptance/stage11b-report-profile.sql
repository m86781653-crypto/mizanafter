-- Disposable synthetic fixture; rollback-only.
BEGIN;
SELECT plan(2);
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
INSERT INTO public.customers(project_id,name_ar,connection_date,household_members)
 SELECT p.id,'Dense fixture '||n,'2026-01-01',4 FROM public.projects p CROSS JOIN generate_series(1,250) n
 WHERE p.id IN ('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009005');
INSERT INTO public.meters(project_id,customer_id,serial_number,installation_date)
 SELECT project_id,id,'DENSE-'||id,'2026-01-01' FROM public.customers
 WHERE name_ar LIKE 'Dense fixture %';
INSERT INTO public.meter_readings(project_id,customer_id,meter_id,reading_date,reading_value,previous_reading,consumption,status,reading_method)
 SELECT m.project_id,m.customer_id,m.id,timestamptz '2026-01-01 08:00Z'+n*interval '1 day',n*10,(n-1)*10,10,'recorded','manual'
 FROM public.meters m CROSS JOIN generate_series(1,6) n WHERE m.serial_number LIKE 'DENSE-%';


-- Plan measurement of report's representative accepted-reading aggregate; no elevated extension loading.
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')->>'reading_count')::int,1500,'profiled report returns correct local rows');
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT count(*),coalesce(sum(coalesce(r.consumption,0)),0)
FROM public.meter_readings r
WHERE r.project_id='00000000-0000-4000-8000-000000009004'
 AND r.reading_date>='2025-12-31 21:00Z' AND r.reading_date<'2026-01-31 21:00Z'
 AND r.quality_review_status in ('not_required','confirmed','accepted','approved');
RESET ROLE;
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009008';
SELECT throws_ok($$SELECT public.mizan_operational_report('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')$$,'P0001','REPORT_PROJECT_FORBIDDEN','profiled path still rejects foreign project');
RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

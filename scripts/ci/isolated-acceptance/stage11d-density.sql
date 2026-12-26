-- Stage 11D new workload: four times Stage 11B density. Synthetic and rollback-only.
BEGIN;
SELECT plan(12);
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
 SELECT p.id,'Dense fixture '||n,'2026-01-01',4 FROM public.projects p CROSS JOIN generate_series(1,1000) n
 WHERE p.id IN ('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009005');
INSERT INTO public.meters(project_id,customer_id,serial_number,installation_date)
 SELECT project_id,id,'DENSE-'||id,'2026-01-01' FROM public.customers
 WHERE name_ar LIKE 'Dense fixture %';
INSERT INTO public.meter_readings(project_id,customer_id,meter_id,reading_date,reading_value,previous_reading,consumption,status,reading_method)
 SELECT m.project_id,m.customer_id,m.id,timestamptz '2026-01-01 08:00Z'+n*interval '1 day',n*10,(n-1)*10,10,'recorded','manual'
 FROM public.meters m CROSS JOIN generate_series(1,6) n WHERE m.serial_number LIKE 'DENSE-%';
SELECT is((SELECT count(*) FROM public.customers WHERE name_ar LIKE 'Dense fixture %'),2000::bigint,'2000 synthetic customers');
SELECT is((SELECT count(*) FROM public.meters WHERE serial_number LIKE 'DENSE-%'),2000::bigint,'2000 synthetic meters');
SELECT is((SELECT count(*) FROM public.meter_readings WHERE project_id IN ('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009005')),12000::bigint,'12000 synthetic readings');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT set_config('stage11d.report',public.mizan_operational_report('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')::text,true) IS NOT NULL AS report_ready \gset
SELECT is((current_setting('stage11d.report')::jsonb->>'customer_count')::int,1000,'local customer count');
SELECT is((current_setting('stage11d.report')::jsonb->>'meter_count')::int,1000,'local meter count');
SELECT is((current_setting('stage11d.report')::jsonb->>'reading_count')::int,6000,'local reading count');
SELECT is((current_setting('stage11d.report')::jsonb->>'recorded_consumption_m3')::numeric,60000::numeric,'local measured consumption');
SELECT throws_ok($$SELECT public.mizan_operational_report('00000000-0000-4000-8000-000000009005','2026-01-01','2026-02-01')$$,'P0001','REPORT_PROJECT_FORBIDDEN','foreign operational report denied');
-- Separate timing output written as TAP diagnostics; repeated authentic invocations.
DO $measure$ DECLARE t timestamptz; v jsonb; i integer; BEGIN
 FOR i IN 1..3 LOOP t:=clock_timestamp(); v:=public.mizan_operational_report('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01');
 IF (v->>'reading_count')::integer<>6000 THEN RAISE EXCEPTION 'Unexpected workload count'; END IF;
 RAISE NOTICE 'STAGE11D LOCAL_REPORT_MS %',round(extract(epoch from clock_timestamp()-t)*1000,3); END LOOP; END $measure$;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009051';
SELECT is((SELECT count(*) FROM public.mizan_central_supervisory_report('2026-01-01','2026-02-01')),1::bigint,'central sees only own project');
SELECT is((SELECT r->'operation' FROM public.mizan_central_supervisory_report('2026-01-01','2026-02-01') r),current_setting('stage11d.report')::jsonb,'central operation equals local report');
SELECT is((SELECT count(*) FROM public.mizan_central_supervisory_report('2026-01-01','2026-02-01','00000000-0000-4000-8000-000000009005')),0::bigint,'foreign project central report excluded');
DO $measure$ DECLARE t timestamptz; n integer; i integer; BEGIN
 FOR i IN 1..3 LOOP t:=clock_timestamp(); SELECT count(*) INTO n FROM public.mizan_central_supervisory_report('2026-01-01','2026-02-01');
 IF n<>1 THEN RAISE EXCEPTION 'Unexpected central workload count'; END IF;
 RAISE NOTICE 'STAGE11D CENTRAL_REPORT_MS %',round(extract(epoch from clock_timestamp()-t)*1000,3); END LOOP; END $measure$;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009052';
SELECT is((SELECT r->>'project_id' FROM public.mizan_central_supervisory_report('2026-01-01','2026-02-01') r),'00000000-0000-4000-8000-000000009005','second central sees only foreign-to-A project');
RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

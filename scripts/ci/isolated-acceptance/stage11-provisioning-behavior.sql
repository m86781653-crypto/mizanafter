-- Disposable synthetic fixture; rollback-only.
BEGIN;
SELECT plan(22);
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


INSERT INTO public.wells(id,project_id,code,name_ar,daily_output_m3) VALUES
 ('00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009004','ST11','Synthetic well',500);
INSERT INTO public.pumps(id,project_id,well_id,code,flow_rate_m3_h) VALUES
 ('00000000-0000-4000-8000-000000009019','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','ST11',10);
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT throws_ok($$SELECT public.mizan_create_customer_with_meter('00000000-0000-4000-8000-000000009005','Stage11 foreign',p_meter_serial_number=>'ST11F')$$,'P0001','CUSTOMER_WRITE_FORBIDDEN','foreign project customer and meter rejected');
SELECT ok(public.mizan_create_customer_with_meter('00000000-0000-4000-8000-000000009004','Stage11 own',p_meter_serial_number=>'ST11OWN') ? 'meter','own customer and meter created together');
SELECT is((SELECT count(*) FROM public.customers c JOIN public.meters m ON m.customer_id=c.id WHERE m.serial_number='ST11OWN' AND c.project_id=m.project_id),1::bigint,'own meter linked to customer in same project');
SELECT throws_ok($$SELECT public.mizan_create_tariff_with_tiers('00000000-0000-4000-8000-000000009005','Stage11 foreign')$$,'P0001','TARIFF_WRITE_FORBIDDEN','foreign tariff denied');
SELECT ok(public.mizan_create_tariff_with_tiers('00000000-0000-4000-8000-000000009004','Stage11 own',p_tiers=>'[{"from_m3":0,"to_m3":null,"price_per_m3":2}]') IS NOT NULL,'own tariff created');
SELECT is((SELECT count(*) FROM public.tariffs t JOIN public.tariff_tiers tt ON tt.tariff_id=t.id WHERE t.name_ar='Stage11 own'),1::bigint,'tier persisted with tariff');
SELECT throws_ok($$SELECT public.mizan_register_asset('00000000-0000-4000-8000-000000009005','Stage11 foreign')$$,'P0001','ASSET_CREATE_FORBIDDEN','foreign asset denied');
SELECT ok((public.mizan_register_asset('00000000-0000-4000-8000-000000009004','Stage11 own asset',p_category=>'equipment')).id IS NOT NULL,'own asset registered');
SELECT throws_ok($$SELECT public.mizan_register_water_production_meter('00000000-0000-4000-8000-000000009005','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019','ST11P','ST11PROD',0,'2026-01-01')$$,'42501','PROJECT_ACCESS_DENIED','foreign production meter registration denied');
SELECT ok(public.mizan_register_water_production_meter('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019','ST11P','ST11PROD',0,'2026-01-01') IS NOT NULL,'own production meter registered');
SELECT is((SELECT count(*) FROM public.mizan_list_subscriber_capture_conflicts()),0::bigint,'own empty reconciliation list');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009008';
SELECT is((SELECT count(*) FROM public.meters WHERE serial_number='ST11OWN'),0::bigint,'foreign meter invisible');
SELECT is((SELECT count(*) FROM public.customers WHERE name_ar='Stage11 own'),0::bigint,'foreign customer invisible');
SELECT is((SELECT count(*) FROM public.tariffs WHERE name_ar='Stage11 own'),0::bigint,'foreign tariff invisible');
SELECT is((SELECT count(*) FROM public.assets WHERE name_ar='Stage11 own asset'),0::bigint,'foreign asset invisible');
SELECT is((SELECT count(*) FROM public.water_production_meters WHERE serial_number='ST11PROD'),0::bigint,'foreign production meter invisible');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009006';
SELECT throws_ok($$SELECT public.mizan_create_customer_with_meter('00000000-0000-4000-8000-000000009004','Stage11 reader',p_meter_serial_number=>'ST11R')$$,'P0001','CUSTOMER_WRITE_FORBIDDEN','reader cannot create customer');
SELECT throws_ok($$SELECT public.mizan_create_tariff_with_tiers('00000000-0000-4000-8000-000000009004','Stage11 reader')$$,'P0001','TARIFF_WRITE_FORBIDDEN','reader cannot create tariff');
SELECT throws_ok($$SELECT public.mizan_register_asset('00000000-0000-4000-8000-000000009004','Stage11 reader')$$,'P0001','ASSET_CREATE_FORBIDDEN','reader cannot create asset');
SELECT throws_ok($$SELECT public.mizan_register_water_production_meter('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019','ST11R','ST11R',0,'2026-01-01')$$,'42501','PRODUCTION_METER_SETUP_FORBIDDEN','reader cannot create production meter');
SELECT throws_ok($$SELECT * FROM public.mizan_list_subscriber_capture_conflicts()$$,'42501','REVIEW_FORBIDDEN','reader cannot list conflicts');
RESET ROLE;
SELECT is((SELECT count(*) FROM public.customers WHERE name_ar IN ('Stage11 foreign','Stage11 reader')),0::bigint,'rejected customer calls left no records');
SELECT * FROM finish();
ROLLBACK;

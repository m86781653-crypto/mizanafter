-- Stage 11D: trusted internal function-body behavior. No additional grants; rollback only.
BEGIN;
SELECT plan(26);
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


-- Owner-only fixtures: never a claim that user clients can call these private signatures.
INSERT INTO public.customers(id,project_id,name_ar,connection_date,household_members) VALUES
 ('00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009004','Synthetic A','2026-01-01',3),
 ('00000000-0000-4000-8000-000000009062','00000000-0000-4000-8000-000000009005','Synthetic B','2026-01-01',7);
UPDATE private.customer_household_history SET effective_to='2026-01-15' WHERE customer_id='00000000-0000-4000-8000-000000009061';
INSERT INTO private.customer_household_history(customer_id,project_id,effective_from,household_members,reason) VALUES
 ('00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009004','2026-01-16',5,'SYNTHETIC_TEST');
INSERT INTO public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,base_price_per_m3,effective_from,is_active,version)
 VALUES ('00000000-0000-4000-8000-000000009063','00000000-0000-4000-8000-000000009004','Synthetic rates','residential',30,0,0,'2026-01-01',true,1);
INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES
 ('00000000-0000-4000-8000-000000009063',0,10,2),('00000000-0000-4000-8000-000000009063',10,NULL,3);
SELECT is(private.mizan_calculate_consumption_fee('00000000-0000-4000-8000-000000009063',8),16::numeric,'legacy internal fee first tier');
SELECT is(private.mizan_calculate_consumption_fee('00000000-0000-4000-8000-000000009063',15),35::numeric,'legacy internal fee spans tiers');
SELECT is(private.mizan_calculate_consumption_fee('00000000-0000-4000-8000-000000009063',0),0::numeric,'legacy zero consumption');
SELECT throws_ok($$SELECT private.mizan_calculate_consumption_fee('00000000-0000-4000-8000-000000009063',-1)$$,'P0001','INVALID_CONSUMPTION','legacy invalid negative consumption');
SELECT throws_ok($$SELECT private.mizan_calculate_consumption_fee(NULL,1)$$,'P0001','TARIFF_REQUIRED','legacy missing tariff rejected');
SELECT is(private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009063',8,15),19::numeric,'15 day scaled tariff spans prorated tiers');
SELECT is(private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009063',15,30),35::numeric,'30 day reference rate');
SELECT is(private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009063',1.25,30),3::numeric,'round once after tier fee');
SELECT is(private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009063',0,15),0::numeric,'zero usage in prorated period');
SELECT throws_ok($$SELECT private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009063',5,0)$$,'P0001','INVALID_BILLING_DAYS','zero day rejected');
SELECT throws_ok($$SELECT private.mizan_calculate_consumption_fee_for_period('00000000-0000-4000-8000-000000009064',5,15)$$,'P0001','TARIFF_REFERENCE_PERIOD_INVALID','missing tariff rejected');
SELECT is(private.mizan_household_members_for_date('00000000-0000-4000-8000-000000009061','2025-12-31'),0,'no household history before connection');
SELECT is(private.mizan_household_members_for_date('00000000-0000-4000-8000-000000009061','2026-01-15'),3,'old household history through inclusive end');
SELECT is(private.mizan_household_members_for_date('00000000-0000-4000-8000-000000009061','2026-01-16'),5,'new household history at next start');
SELECT is(private.mizan_household_members_for_date('00000000-0000-4000-8000-000000009062','2026-01-16'),7,'internal lookup keyed to second customer explicitly');

-- Synthetic closure row gives an exact boundary fixture; actual closure workflow proved previously.
INSERT INTO private.mizan_project_period_closures(project_id,period_start,period_end,closed_at,closed_by,opening_source,closing_result,carry_forward)
 VALUES ('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01',now(),'00000000-0000-4000-8000-000000009007','{}','{}','{}');
SELECT lives_ok($$SELECT private.mizan_assert_billing_date_open('00000000-0000-4000-8000-000000009004','2025-12-31 20:59:59+00')$$,'one second before Aden period opens');
SELECT throws_ok($$SELECT private.mizan_assert_billing_date_open('00000000-0000-4000-8000-000000009004','2025-12-31 21:00:00+00')$$,'55000','OPERATING_PERIOD_CLOSED','Aden opening instant is closed');
SELECT throws_ok($$SELECT private.mizan_assert_billing_date_open('00000000-0000-4000-8000-000000009004','2026-01-31 20:59:59+00')$$,'55000','OPERATING_PERIOD_CLOSED','last second in closed period denied');
SELECT lives_ok($$SELECT private.mizan_assert_billing_date_open('00000000-0000-4000-8000-000000009004','2026-01-31 21:00:00+00')$$,'next period boundary allowed');
SELECT lives_ok($$SELECT private.mizan_assert_billing_date_open('00000000-0000-4000-8000-000000009005','2026-01-15 12:00:00+00')$$,'unrelated open project unaffected');

-- Execute private helper's body as its trusted caller with synthetic actor claims; not direct client grant evidence.
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009051';
SELECT ok(private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009006'),'central helper allows child reader');
SELECT ok(private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009031'),'central helper allows child operator');
SELECT ok(NOT private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009008'),'central helper excludes unrelated child');
SELECT ok(NOT private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009030'),'central helper excludes platform admin');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT ok(NOT private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009006'),'manager lacks central authority');
SET LOCAL request.jwt.claim.sub='';
SET LOCAL request.jwt.claims='{}';
SELECT ok(NOT private.mizan_can_manage_project_user('00000000-0000-4000-8000-000000009006'),'no actor fails closed');
SELECT * FROM finish();
ROLLBACK;

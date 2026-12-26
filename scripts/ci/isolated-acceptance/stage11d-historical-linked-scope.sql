-- Stage 11D: remaining historical linked-table and project/profile surfaces. Rollback only.
BEGIN;
SELECT plan(28);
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


INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id::uuid,'authenticated','authenticated',id||'@example.invalid','{}' FROM (VALUES ('00000000-0000-4000-8000-000000009081'),('00000000-0000-4000-8000-000000009082'),('00000000-0000-4000-8000-000000009083')) s(id);
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id)
SELECT id::uuid,id||'@example.invalid',r,r,'00000000-0000-4000-8000-000000009003','00000000-0000-4000-8000-000000009005'
FROM (VALUES ('00000000-0000-4000-8000-000000009081','meter_reader'),('00000000-0000-4000-8000-000000009082','collection_officer'),('00000000-0000-4000-8000-000000009083','operations_maintenance')) s(id,r);
INSERT INTO public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,base_price_per_m3,effective_from,is_active,version)
 VALUES ('00000000-0000-4000-8000-000000009084','00000000-0000-4000-8000-000000009004','Synthetic rates','residential',30,0,0,'2026-01-01',true,1);
INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES ('00000000-0000-4000-8000-000000009084',0,10,2);
CREATE FUNCTION pg_temp.affected(stmt text) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE n bigint; BEGIN EXECUTE stmt; GET DIAGNOSTICS n=ROW_COUNT; RETURN n; EXCEPTION WHEN insufficient_privilege THEN RETURN 0; END $$;
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'),1::bigint,'linked tariff row exists');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009008';
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'),0::bigint,'foreign manager cannot read linked tariff tier');
SELECT is(pg_temp.affected($$UPDATE public.tariff_tiers SET price_per_m3=3 WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign manager cannot update linked tier');
SELECT throws_ok($$INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES ('00000000-0000-4000-8000-000000009084',10,20,3)$$,'42501',NULL,'foreign manager cannot insert linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign manager cannot delete linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'$$),0::bigint,'foreign manager cannot delete profile');
SELECT is(pg_temp.affected($$DELETE FROM public.projects WHERE id='00000000-0000-4000-8000-000000009004'$$),0::bigint,'foreign manager cannot delete project');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009081';
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'),0::bigint,'foreign reader cannot read linked tariff tier');
SELECT is(pg_temp.affected($$UPDATE public.tariff_tiers SET price_per_m3=3 WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign reader cannot update linked tier');
SELECT throws_ok($$INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES ('00000000-0000-4000-8000-000000009084',10,20,3)$$,'42501',NULL,'foreign reader cannot insert linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign reader cannot delete linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'$$),0::bigint,'foreign reader cannot delete profile');
SELECT is(pg_temp.affected($$DELETE FROM public.projects WHERE id='00000000-0000-4000-8000-000000009004'$$),0::bigint,'foreign reader cannot delete project');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009082';
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'),0::bigint,'foreign collector cannot read linked tariff tier');
SELECT is(pg_temp.affected($$UPDATE public.tariff_tiers SET price_per_m3=3 WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign collector cannot update linked tier');
SELECT throws_ok($$INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES ('00000000-0000-4000-8000-000000009084',10,20,3)$$,'42501',NULL,'foreign collector cannot insert linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign collector cannot delete linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'$$),0::bigint,'foreign collector cannot delete profile');
SELECT is(pg_temp.affected($$DELETE FROM public.projects WHERE id='00000000-0000-4000-8000-000000009004'$$),0::bigint,'foreign collector cannot delete project');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009083';
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'),0::bigint,'foreign operator cannot read linked tariff tier');
SELECT is(pg_temp.affected($$UPDATE public.tariff_tiers SET price_per_m3=3 WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign operator cannot update linked tier');
SELECT throws_ok($$INSERT INTO public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3) VALUES ('00000000-0000-4000-8000-000000009084',10,20,3)$$,'42501',NULL,'foreign operator cannot insert linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084'$$),0::bigint,'foreign operator cannot delete linked tier');
SELECT is(pg_temp.affected($$DELETE FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'$$),0::bigint,'foreign operator cannot delete profile');
SELECT is(pg_temp.affected($$DELETE FROM public.projects WHERE id='00000000-0000-4000-8000-000000009004'$$),0::bigint,'foreign operator cannot delete project');

RESET ROLE;
SELECT is((SELECT count(*) FROM public.tariff_tiers WHERE tariff_id='00000000-0000-4000-8000-000000009084' AND price_per_m3=2),1::bigint,'linked tier unchanged');
SELECT is((SELECT count(*) FROM public.profiles WHERE id='00000000-0000-4000-8000-000000009006'),1::bigint,'profile retained');
SELECT is((SELECT count(*) FROM public.projects WHERE id='00000000-0000-4000-8000-000000009004'),1::bigint,'project retained');
SELECT * FROM finish();
ROLLBACK;

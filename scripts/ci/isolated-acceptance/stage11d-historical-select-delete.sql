-- Stage 11D: supplement prior UPDATE coverage with actual foreign SELECT/DELETE. Rollback only.
BEGIN;
SELECT plan(122);
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000008901','G8 central','main_tenant','active',NULL),
  ('00000000-0000-4000-8000-000000008902','G8 tenant','sub_tenant','active','00000000-0000-4000-8000-000000008901');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
  ('00000000-0000-4000-8000-000000008903','G8 project','00000000-0000-4000-8000-000000008902','active'), ('00000000-0000-4000-8000-000000008907','G8 other','00000000-0000-4000-8000-000000008901','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
  ('00000000-0000-4000-8000-000000008904','authenticated','authenticated','g8-prod-pm-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000008906','authenticated','authenticated','g8-prod-central-sql@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
  ('00000000-0000-4000-8000-000000008904','g8-prod-pm-sql@test.invalid','Closure manager','project_manager','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903',false),
  ('00000000-0000-4000-8000-000000008906','g8-prod-central-sql@test.invalid','Closure governance','central_governance','00000000-0000-4000-8000-000000008901',NULL,false);
INSERT INTO public.customers(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000008905','00000000-0000-4000-8000-000000008903','Closure customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-METER','G8-PROD-SERIAL','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000008911','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',10,'2024-12-31T10:00:00Z','recorded'),
 ('00000000-0000-4000-8000-000000008912','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,previous_balance,grand_total,balance,status,meter_id,source_reading_id,current_reading) VALUES
  ('00000000-0000-4000-8000-000000008908','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-I-1','2024-12-01','2024-12-31','2024-12-31T10:00:00Z',0,30,30,'unpaid','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008911',10),
  ('00000000-0000-4000-8000-000000008909','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','G8-PROD-I-2','2025-01-01','2025-01-02','2025-01-01T10:00:00Z',30,100,100,'unpaid','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008912',20);

INSERT INTO public.wells(id,project_id,code,name_ar,status)
VALUES ('00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008903','G8-PROD-W','G8 well','operational');
INSERT INTO public.pumps(id,project_id,well_id,code,status)
VALUES ('00000000-0000-4000-8000-000000008921','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008920','G8-PROD-P','operational');
INSERT INTO public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
VALUES ('00000000-0000-4000-8000-000000008922','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921','G8-PROD-M','G8SERIAL');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000008923','authenticated','authenticated','g8-prod-reader@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000008923','g8-prod-reader@test.invalid','Reader','meter_reader','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903');


INSERT INTO public.service_interruptions(
  id, project_id, interruption_number, interruption_type, severity, status,
  started_at, reported_by, well_id, pump_id, production_meter_id, interruption_class, reported_at, started_at_source
) VALUES (
  '00000000-0000-4000-8000-000000008924','00000000-0000-4000-8000-000000008903',
  'G8-PROD-INT','production_stop','medium','open',now(),'00000000-0000-4000-8000-000000008923',
  '00000000-0000-4000-8000-000000008920','00000000-0000-4000-8000-000000008921',
  '00000000-0000-4000-8000-000000008922','unplanned',now(),'reported'
);
UPDATE public.profiles SET role='operations_maintenance' WHERE id='00000000-0000-4000-8000-000000008923';
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id)
VALUES ('00000000-0000-4000-8000-000000008940','B','sub_tenant','active','00000000-0000-4000-8000-000000008901');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES ('00000000-0000-4000-8000-000000008941','B','00000000-0000-4000-8000-000000008940','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id::uuid,'authenticated','authenticated',id||'@example.invalid','{}'
FROM (values ('00000000-0000-4000-8000-000000008942'),('00000000-0000-4000-8000-000000008943'),('00000000-0000-4000-8000-000000008944'),('00000000-0000-4000-8000-000000008945')) s(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,t::uuid,p::uuid,id||'@example.invalid',false
FROM (values
  ('00000000-0000-4000-8000-000000008942','project_manager','00000000-0000-4000-8000-000000008940','00000000-0000-4000-8000-000000008941'),
  ('00000000-0000-4000-8000-000000008943','collection_officer','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903'),
  ('00000000-0000-4000-8000-000000008944','meter_reader','00000000-0000-4000-8000-000000008902','00000000-0000-4000-8000-000000008903'),
  ('00000000-0000-4000-8000-000000008945','platform_admin','00000000-0000-4000-8000-000000008901',null)
) s(id,r,t,p);

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id::uuid,'authenticated','authenticated',id||'@example.invalid','{}'
FROM (values ('00000000-0000-4000-8000-000000008946'),('00000000-0000-4000-8000-000000008947'),('00000000-0000-4000-8000-000000008948')) s(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,'00000000-0000-4000-8000-000000008940','00000000-0000-4000-8000-000000008941',id||'@example.invalid',false
FROM (values ('00000000-0000-4000-8000-000000008946','meter_reader'),('00000000-0000-4000-8000-000000008947','collection_officer'),('00000000-0000-4000-8000-000000008948','operations_maintenance')) s(id,r);

INSERT INTO public.assets(project_id,asset_code,name_ar) VALUES ('00000000-0000-4000-8000-000000008903','ST11C-AS','Synthetic asset');
INSERT INTO public.faults(project_id,fault_number) VALUES ('00000000-0000-4000-8000-000000008903','ST11C-F');
INSERT INTO public.field_tasks(project_id,task_number,task_type,status,priority) VALUES ('00000000-0000-4000-8000-000000008903','ST11C-T','reading','assigned','medium');
INSERT INTO public.kpi_snapshots(project_id,period) VALUES ('00000000-0000-4000-8000-000000008903','2025-01');
INSERT INTO public.maintenance_work_orders(project_id,work_order_number,description) VALUES ('00000000-0000-4000-8000-000000008903','ST11C-WO','Synthetic work order');
INSERT INTO public.notifications(project_id,type,title_ar) VALUES ('00000000-0000-4000-8000-000000008903','info','Synthetic notification');
INSERT INTO public.payments(project_id,customer_id,invoice_id,receipt_number,amount) VALUES ('00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008905','00000000-0000-4000-8000-000000008909','ST11C-PAY',1);
INSERT INTO public.tanks(project_id,code,name_ar) VALUES ('00000000-0000-4000-8000-000000008903','ST11C-TANK','Synthetic tank');
INSERT INTO public.tariffs(project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000008903','Synthetic tariff');


CREATE FUNCTION pg_temp.fixture_count(tab text) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE n bigint; BEGIN EXECUTE format('SELECT count(*) FROM public.%I WHERE project_id=$1',tab) INTO n USING '00000000-0000-4000-8000-000000008903'::uuid; RETURN n; END $$;
CREATE FUNCTION pg_temp.foreign_count(tab text) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN RETURN pg_temp.fixture_count(tab); EXCEPTION WHEN insufficient_privilege THEN RETURN 0; END $$;
CREATE FUNCTION pg_temp.foreign_delete(tab text) RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE n bigint; BEGIN EXECUTE format('DELETE FROM public.%I WHERE project_id=$1',tab) USING '00000000-0000-4000-8000-000000008903'::uuid; GET DIAGNOSTICS n=ROW_COUNT; RETURN n; EXCEPTION WHEN insufficient_privilege THEN RETURN 0; END $$;
SELECT is((SELECT count(*) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t WHERE pg_temp.fixture_count(t)>0),15::bigint,'all 15 tables have populated synthetic fixtures');
SELECT set_config('stage11d.fixture_total',(SELECT sum(pg_temp.fixture_count(t))::text FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t),true) IS NOT NULL AS fixture_ready \gset
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008942';
SELECT is(pg_temp.foreign_count(t),0::bigint,'foreign manager SELECT denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SELECT is(pg_temp.foreign_delete(t),0::bigint,'foreign manager DELETE denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008946';
SELECT is(pg_temp.foreign_count(t),0::bigint,'foreign reader SELECT denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SELECT is(pg_temp.foreign_delete(t),0::bigint,'foreign reader DELETE denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008947';
SELECT is(pg_temp.foreign_count(t),0::bigint,'foreign collector SELECT denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SELECT is(pg_temp.foreign_delete(t),0::bigint,'foreign collector DELETE denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008948';
SELECT is(pg_temp.foreign_count(t),0::bigint,'foreign operator SELECT denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
SELECT is(pg_temp.foreign_delete(t),0::bigint,'foreign operator DELETE denied: '||t) FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t;
RESET ROLE;
SELECT is((SELECT sum(pg_temp.fixture_count(t))::text FROM unnest(ARRAY['assets','customers','faults','field_tasks','invoices','kpi_snapshots','maintenance_work_orders','meter_readings','meters','notifications','payments','pumps','tanks','tariffs','wells']) t),current_setting('stage11d.fixture_total'),'all original fixture rows retained');
SELECT * FROM finish();
ROLLBACK;

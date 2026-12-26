-- CC-01. Local, rollback-only fixtures. No dependency on production data.
BEGIN;
SELECT plan(13);

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('00000000-0000-4000-8000-000000009401','CC01 Main','main_tenant','active',NULL),
 ('00000000-0000-4000-8000-000000009402','CC01 Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000009401'),
 ('00000000-0000-4000-8000-000000009403','CC01 Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000009401');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
 ('00000000-0000-4000-8000-000000009404','CC01 Project A','00000000-0000-4000-8000-000000009402','active'),
 ('00000000-0000-4000-8000-000000009405','CC01 Project B','00000000-0000-4000-8000-000000009403','active');

INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data)
SELECT id,'authenticated','authenticated',id::text||'@example.invalid','{}'
FROM unnest(ARRAY['00000000-0000-4000-8000-000000009406','00000000-0000-4000-8000-000000009407','00000000-0000-4000-8000-000000009408','00000000-0000-4000-8000-000000009409']::uuid[]) u(id);
INSERT INTO public.profiles(id,full_name,role,tenant_id,project_id,email,must_change_password)
SELECT id::uuid,r,r,t::uuid,p::uuid,id||'@example.invalid',false
FROM (VALUES
 ('00000000-0000-4000-8000-000000009406','project_manager','00000000-0000-4000-8000-000000009402','00000000-0000-4000-8000-000000009404'),
 ('00000000-0000-4000-8000-000000009407','operations_maintenance','00000000-0000-4000-8000-000000009402','00000000-0000-4000-8000-000000009404'),
 ('00000000-0000-4000-8000-000000009408','meter_reader','00000000-0000-4000-8000-000000009402','00000000-0000-4000-8000-000000009404'),
 ('00000000-0000-4000-8000-000000009409','platform_admin','00000000-0000-4000-8000-000000009401',NULL)
) u(id,r,t,p);
INSERT INTO public.customers(id,project_id,name_ar,connection_date) VALUES
 ('00000000-0000-4000-8000-000000009410','00000000-0000-4000-8000-000000009404','CC01 Customer A','2025-01-01'),
 ('00000000-0000-4000-8000-000000009411','00000000-0000-4000-8000-000000009405','CC01 Customer B','2025-01-01');
INSERT INTO public.meters(id,project_id,customer_id,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000009412','00000000-0000-4000-8000-000000009404','00000000-0000-4000-8000-000000009410','CC01-A','2025-01-01'),
 ('00000000-0000-4000-8000-000000009413','00000000-0000-4000-8000-000000009405','00000000-0000-4000-8000-000000009411','CC01-B','2025-01-01');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009406';
-- Positive controls: both reporting RPCs must work in A, and RLS must
-- distinguish actual rows. Prepare a valid order for each denied transition.
DO $fixture$
BEGIN
  IF NOT EXISTS (SELECT FROM public.meters WHERE id='00000000-0000-4000-8000-000000009412')
     OR EXISTS (SELECT FROM public.meters WHERE id='00000000-0000-4000-8000-000000009413') THEN
    RAISE EXCEPTION 'CC01_METER_VISIBILITY_MISMATCH';
  END IF;
  PERFORM public.mizan_maintenance_report('00000000-0000-4000-8000-000000009404','2025-01-01','2025-02-01');
  PERFORM public.mizan_reporting_meter_coverage('00000000-0000-4000-8000-000000009404','2025-01-01','2025-02-01');
  PERFORM set_config('cc01.open_id', (public.mizan_create_work_order(
    '00000000-0000-4000-8000-000000009404','CC01 open')).id::text, true);
  PERFORM set_config('cc01.assigned_id', (public.mizan_assign_work_order(
    (public.mizan_create_work_order('00000000-0000-4000-8000-000000009404','CC01 assigned')).id,
    '00000000-0000-4000-8000-000000009407'::uuid, NULL::date)).id::text, true);
  IF current_setting('cc01.open_id')::uuid IS NOT DISTINCT FROM current_setting('cc01.assigned_id')::uuid THEN
    RAISE EXCEPTION 'CC01_ORDER_FIXTURE_INVALID';
  END IF;
END
$fixture$;

SELECT throws_ok($$SELECT public.mizan_maintenance_report(
  '00000000-0000-4000-8000-000000009405','2025-01-01','2025-02-01')$$,
  'P0001','REPORT_PROJECT_FORBIDDEN','§2.4: PM_A cannot read project_B maintenance data');
SELECT throws_ok($$SELECT public.mizan_create_work_order(
  '00000000-0000-4000-8000-000000009405','CC01 foreign order')$$,
  '42501','WORK_ORDER_CREATE_FORBIDDEN','§2.4: PM_A cannot create an order in project_B');

SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009409';
SELECT throws_ok($$SELECT public.mizan_create_work_order(
  '00000000-0000-4000-8000-000000009404','CC01 admin order')$$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','§3.6: Platform Admin cannot create an order');
SELECT throws_ok($$SELECT public.mizan_assign_work_order(
  current_setting('cc01.open_id')::uuid,'00000000-0000-4000-8000-000000009407'::uuid,NULL::date)$$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','§3.6: Platform Admin cannot assign an order');
SELECT throws_ok($$SELECT public.mizan_record_work_order_execution(
  current_setting('cc01.assigned_id')::uuid,1.0,'parts',100,'notes')$$,
  '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','§3.6: Platform Admin cannot record execution');

RESET ROLE;
SELECT is((SELECT count(*) FROM information_schema.columns
  WHERE table_schema='public' AND column_name ILIKE '%password%' AND column_name <> 'must_change_password'),
  0::bigint,'§3.7: no public password columns except must_change_password');
SELECT ok(NOT has_table_privilege('authenticated','public.maintenance_work_orders','INSERT')
  AND NOT has_any_column_privilege('authenticated','public.maintenance_work_orders','INSERT'),
  '§4.6: direct work order INSERT denied at table and column level');
SELECT ok(NOT has_table_privilege('authenticated','public.invoices','UPDATE')
  AND NOT has_any_column_privilege('authenticated','public.invoices','UPDATE'),
  '§4.6: direct invoice UPDATE denied at table and column level');

-- Local synthetic signed evidence; no legacy grant and no real user data.
select case when exists (select from vault.decrypted_secrets where name='mizan_subscriber_evidence_hmac')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_subscriber_evidence_hmac') is not null end as receipt_key \gset
select case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as identity_key \gset
insert into storage.objects(id,bucket_id,name,owner_id)
select '00000000-0000-4000-8000-000000009450','meter-readings',m.project_id||'/'||m.id||'/00000000-0000-4000-8000-000000009414.png','00000000-0000-4000-8000-000000009408'
from public.meters m where m.id='00000000-0000-4000-8000-000000009412';
with envelope as (
 select jsonb_build_object('version',2,'kind','subscriber','key_id','fixture',
  'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000009408',
  'object_id','00000000-0000-4000-8000-000000009450','evidence_sha256',encode(extensions.digest('cc01.capture-synthetic-fixture','sha256'),'hex'),
  'serial','CC01B','observed_reading','10','capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000009414',
  'project_id',m.project_id,'meter_id',m.id,'customer_id',c.id,
  'meter_revision',m.subscriber_capture_revision,'customer_revision',c.subscriber_capture_revision,
  'extension','png','reading_value',10,'reading_date','2025-01-10 08:00Z','reading_method','photo',
  'ai_extracted_value',10,'ai_confidence',95,'ai_model','test','detected_serial','CC01-B'))::text as body
 from public.meters m join public.customers c on c.id=m.customer_id where m.id='00000000-0000-4000-8000-000000009412'
)
select set_config('cc01.capture.body',body,true) is not null,set_config('cc01.capture.mac',encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||body,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelope cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';

-- Meter A with the physical serial of B. A different rejection fails the test.
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009408';
SELECT is(public.mizan_accept_verified_subscriber_capture(current_setting('cc01.capture.body'),current_setting('cc01.capture.mac'))->>'reason',
 'PHYSICAL_IDENTITY_MISMATCH','§5.3: reject the serial of another physical meter');
SELECT is((SELECT count(*) FROM public.meter_readings WHERE client_capture_id='00000000-0000-4000-8000-000000009414'),
 0::bigint,'Wrong physical identity creates no reading');
SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000009406';
SELECT throws_ok($$SELECT public.mizan_reporting_meter_coverage(
  '00000000-0000-4000-8000-000000009405','2025-01-01','2025-02-01')$$,
  '42501','REPORT_ACCESS_FORBIDDEN','§10.5: database denies cross-project meter coverage');
RESET ROLE;
SET LOCAL request.jwt.claim.sub = '';

SELECT is(has_function_privilege('authenticated',
  'public.mizan_report_fault(uuid,text,text,text,uuid,uuid,uuid)'::regprocedure,'EXECUTE'),
  false,'§10.7: authenticated cannot invoke the retired fault RPC');

-- Check exact Storage policy names, commands, modes and role targets.
-- HTTP upload, download and deletion are exercised separately in CC-03.
WITH expected(policyname,cmd,permissive) AS (VALUES
  ('mizan_interruption_evidence_staged_delete','DELETE','PERMISSIVE'),
  ('mizan_interruption_evidence_staged_delete_guard','DELETE','RESTRICTIVE'),
  ('mizan_interruption_evidence_staged_insert_guard','INSERT','RESTRICTIVE'),
  ('mizan_interruption_evidence_staged_update_guard','UPDATE','RESTRICTIVE'),
  ('mizan_meter_readings_evidence_insert','INSERT','PERMISSIVE'),
  ('mizan_meter_readings_evidence_select','SELECT','PERMISSIVE'),
  ('mizan_staged_evidence_read_owner','SELECT','RESTRICTIVE'),
  ('mizan_water_production_evidence_insert','INSERT','PERMISSIVE'),
  ('mizan_water_production_evidence_select','SELECT','PERMISSIVE'),
  ('mizan_subscriber_evidence_immutable_update','UPDATE','RESTRICTIVE'),
  ('mizan_subscriber_evidence_immutable_delete','DELETE','RESTRICTIVE'),
  ('mizan_production_capture_immutable_update','UPDATE','RESTRICTIVE'),
  ('mizan_production_capture_immutable_delete','DELETE','RESTRICTIVE'),
  ('mizan_interruption_identity_conflict_retention','DELETE','RESTRICTIVE')
), actual AS (
  SELECT policyname::text,cmd,permissive,roles,qual,with_check
  FROM pg_catalog.pg_policies WHERE schemaname='storage' AND tablename='objects'
)
SELECT ok(
  NOT EXISTS (SELECT FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relkind='r' AND c.relname<>'spatial_ref_sys' AND NOT c.relrowsecurity)
  AND (SELECT relrowsecurity FROM pg_catalog.pg_class WHERE oid='storage.objects'::regclass)
  AND NOT EXISTS (
    SELECT FROM expected e FULL JOIN actual a USING (policyname,cmd,permissive)
    WHERE e.policyname IS NULL OR a.policyname IS NULL
       OR a.roles IS DISTINCT FROM ARRAY['authenticated']::name[]
       OR (a.cmd IN ('SELECT','DELETE','UPDATE') AND a.qual IS NULL)
       OR (a.cmd IN ('INSERT','UPDATE') AND a.with_check IS NULL)
  ),'§2.5: RLS on public tables and Storage, with authenticated-only evidence policies');

SELECT * FROM finish();
ROLLBACK;

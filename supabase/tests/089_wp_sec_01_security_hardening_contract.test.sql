-- WP-SEC-01. Fixtures are local. Actual SQL roles exercise the RPCs and policies.
BEGIN;
SELECT plan(57);

-- SEC-N01: effective privileges and resolution.
SELECT ok(not exists (
  select 1 from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid=p.pronamespace
  where n.nspname in ('public','private') and p.prosecdef
    and (not coalesce(p.proconfig @> array['search_path=""'],false)
         or has_function_privilege('anon',p.oid,'EXECUTE')
         or (has_function_privilege('service_role',p.oid,'EXECUTE') and not coalesce((
     p.oid in (
       'public.get_user_tenant_id()'::regprocedure,
       'public.is_main_tenant_user()'::regprocedure,
       'public.is_tenant_manager()'::regprocedure,
       'public.validate_meter_reading_invariants()'::regprocedure
     )
     and p.proowner='postgres'::regrole
     and p.proacl @> array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and p.proacl <@ array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and not has_function_privilege('authenticated',p.oid,'EXECUTE')
   ),false)))
), 'Every definer has an empty path, denies anonymous execution and permits only the recorded service exceptions');

-- G8-P1-TICKET-01; PR183_CLOSURE_2026-12-22.md:18-26.
-- The approved service exceptions must match the exact recorded ACL and owner.
SELECT is((select count(*) from pg_catalog.pg_proc p
  where p.prosecdef and coalesce(p.proconfig @> array['search_path=""'],false)
    and not has_function_privilege('anon',p.oid,'EXECUTE')
    and p.oid in (
       'public.get_user_tenant_id()'::regprocedure,
       'public.is_main_tenant_user()'::regprocedure,
       'public.is_tenant_manager()'::regprocedure,
       'public.validate_meter_reading_invariants()'::regprocedure
     )
     and p.proowner='postgres'::regrole
     and p.proacl @> array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and p.proacl <@ array['postgres=X/postgres','service_role=X/postgres']::aclitem[]
     and not has_function_privilege('authenticated',p.oid,'EXECUTE')
), 4::bigint, 'Four recorded historical service grants match their exact approved boundary');

-- Existing RLS (022, 068) and invoker dependencies. New signatures fail this gate.
SELECT ok(not exists (
  select 1 from pg_catalog.pg_proc p where p.pronamespace='private'::regnamespace
  and (has_function_privilege('anon',p.oid,'EXECUTE')
    or has_function_privilege('service_role',p.oid,'EXECUTE')
    or (has_function_privilege('authenticated',p.oid,'EXECUTE') and p.oid not in (
      'private._mizan_operational_metrics(uuid,date,date)'::regprocedure,
      'private.mizan_can_access_project(uuid)'::regprocedure,
      'private.mizan_can_write_project(uuid,text,text)'::regprocedure,
      'private.mizan_clear_must_change_password(uuid)'::regprocedure,
      'private.mizan_current_receivables(uuid)'::regprocedure,
      'private.mizan_evidence_project_id(text)'::regprocedure,
      'private.mizan_has_permission(text)'::regprocedure,
      'private.mizan_interruption_evidence_cleanup_allowed(text)'::regprocedure,
      'private.mizan_interruption_evidence_upload_allowed(text)'::regprocedure,
      'private.mizan_is_platform_admin()'::regprocedure,
      'private.mizan_tank_storage_delta(uuid,timestamp with time zone,timestamp with time zone)'::regprocedure,
      'private.mizan_user_must_change_password()'::regprocedure,
      'private.mizan_user_project_id()'::regprocedure,
      'private.mizan_user_role()'::regprocedure,
      'private.mizan_user_tenant_id()'::regprocedure
    )))
), 'No additional private execution beyond the protected dependency set');
SELECT ok(
  to_regprocedure('public.mizan_update_work_order_status(uuid,text)') IS NULL
  OR NOT has_function_privilege(
    'authenticated',
    'public.mizan_update_work_order_status(uuid,text)',
    'EXECUTE'
  ),
  'Legacy two-arg overload is either absent or non-executable by authenticated'
);

-- SEC-N02: publication and live row checks.
SELECT ok((select pubinsert and pubupdate and not pubdelete and not pubtruncate and not puballtables
  from pg_catalog.pg_publication where pubname='supabase_realtime'),
 'Realtime publishes only inserts and updates');
SELECT ok((select count(*)=3 and bool_and(c.relrowsecurity and t.schemaname='public' and
  t.tablename in ('payments','invoices','meter_readings') and exists (
    select 1 from pg_catalog.pg_policies pol
    where pol.schemaname=t.schemaname and pol.tablename=t.tablename
      and pol.cmd='SELECT' and pol.qual like '%mizan_can_access_project%'))
 from pg_catalog.pg_publication_tables t
 join pg_catalog.pg_class c on c.oid=to_regclass(format('%I.%I',t.schemaname,t.tablename))
 where t.pubname='supabase_realtime'), 'Only three RLS-governed relations are published');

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
INSERT INTO public.interruption_evidence_upload_intents(
  project_id,interruption_id,production_meter_id,evidence_phase,actor_user_id,idempotency_key,
  object_path,expected_size,expected_content_type,reading_value,detected_serial_number,ai_confidence,ai_model,status,expires_at
) VALUES (
  '00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008924',
  '00000000-0000-4000-8000-000000008922','restart','00000000-0000-4000-8000-000000008923',
  '00000000-0000-4000-8000-000000008931',
  '00000000-0000-4000-8000-000000008903/production/00000000-0000-4000-8000-000000008922/interruption/00000000-0000-4000-8000-000000008924/_staged/orphan.png',
  128,'image/png',501,'G8SERIAL',95,'baseline-test','uploading',now()+interval '1 hour'
);
SELECT set_config('sec.intent',(SELECT id::text FROM public.interruption_evidence_upload_intents WHERE idempotency_key='00000000-0000-4000-8000-000000008931'),true);
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata)
SELECT 'meter-readings',object_path,actor_user_id::text,'{"size":128,"mimetype":"image/png"}'
FROM public.interruption_evidence_upload_intents WHERE id=current_setting('sec.intent')::uuid;
select case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as identity_key \gset
with envelope as (
 select jsonb_build_object('version',2,'kind','interruption','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008904',
 'object_id',o.id,'evidence_sha256',repeat('a',64),'serial','G8SERIAL','observed_reading',i.reading_value::text,
 'capture',jsonb_build_object('intent_id',current_setting('sec.intent')))::text body from storage.objects o join public.interruption_evidence_upload_intents i on i.object_path=o.name where i.id=current_setting('sec.intent')::uuid and o.bucket_id='meter-readings'
)
select set_config('sec.peer.body',body,true) is not null,set_config('sec.peer.mac',encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||body,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelope cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';
INSERT INTO public.payments(id,project_id,invoice_id,customer_id,receipt_number,amount,approval_status,recorded_by)
VALUES ('00000000-0000-4000-8000-000000008946','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008909','00000000-0000-4000-8000-000000008905','SEC-089',10,'pending','00000000-0000-4000-8000-000000008943');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status,quality_review_status)
VALUES ('00000000-0000-4000-8000-000000008947','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',999,now(),'recorded','pending');
INSERT INTO public.audit_logs(table_name,record_id,action,actor_user_id,user_id,project_id)
VALUES ('meter_readings','00000000-0000-4000-8000-000000008947','MRX_CAPTURE','00000000-0000-4000-8000-000000008944','00000000-0000-4000-8000-000000008944','00000000-0000-4000-8000-000000008903');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT set_config('sec.wo',(public.mizan_create_work_order('00000000-0000-4000-8000-000000008903','Test assignment')).id::text,true);
SELECT is((public.mizan_assign_work_order(current_setting('sec.wo')::uuid,'00000000-0000-4000-8000-000000008923'::uuid)).status,
 'in_progress','PM can assign the project technician');

SELECT ok(exists(select from public.meter_readings where project_id='00000000-0000-4000-8000-000000008903')
  and exists(select from public.invoices where project_id='00000000-0000-4000-8000-000000008903')
  and exists(select from public.payments where project_id='00000000-0000-4000-8000-000000008903'),
 'Project manager sees all three published relations in the assigned project');

-- SEC-N03: identity, foreign IDs and private entry points.
SELECT throws_ok($$select private.mizan_require_project_manager('test')$$,'42501',null,'No direct call to the internal gate');
SELECT throws_ok($$select public.mizan_central_admin_activity(null)$$,'42501','CENTRAL_ACTIVITY_FORBIDDEN','Local PM cannot request central activity');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008942';
SELECT ok(not exists(select from public.meter_readings where project_id='00000000-0000-4000-8000-000000008903')
  and not exists(select from public.invoices where project_id='00000000-0000-4000-8000-000000008903')
  and not exists(select from public.payments where project_id='00000000-0000-4000-8000-000000008903'),
 'Foreign PM sees no rows on any published relation');
SELECT throws_ok($$select public.mizan_log_ai_interaction('00000000-0000-4000-8000-000000008903','q','a','m')$$,'42501','AI_LOG_PROJECT_FORBIDDEN','No foreign AI audit entry');
SELECT throws_ok($$select public.mizan_assign_work_order(current_setting('sec.wo')::uuid,'00000000-0000-4000-8000-000000008923'::uuid)$$,
 '42501','WORK_ORDER_ASSIGN_FORBIDDEN','Foreign PM cannot assign another project order');
SELECT throws_ok($$select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008947','approved','valid')$$,'42501','REVIEW_FORBIDDEN','Foreign PM cannot review readings');

-- SEC-N04: staged objects and intents.
SELECT is(public.mizan_get_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid),null::jsonb,'Intent hidden from foreign PM');
SELECT throws_ok($$select public.mizan_cancel_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid)$$,
 'P0001','EVIDENCE_INTENT_NOT_FOUND','Foreign PM cannot cancel intent');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT is(public.mizan_get_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid),null::jsonb,'Intent hidden from local peer');
SELECT throws_ok($$select public.mizan_cancel_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid)$$,
 'P0001','EVIDENCE_INTENT_NOT_FOUND','Local peer cannot cancel intent');
SELECT throws_ok($$select public.mizan_claim_interruption_evidence_upload_cleanup(current_setting('sec.intent')::uuid)$$,
 'P0001','EVIDENCE_INTENT_NOT_FOUND','Local peer cannot claim another uploader intent');
SELECT throws_ok($$select public.mizan_mark_interruption_evidence_upload_started(current_setting('sec.intent')::uuid)$$,
 'P0001','EVIDENCE_INTENT_NOT_FOUND','Local peer cannot start another upload');
SELECT throws_ok($$select public.mizan_finalize_verified_interruption_evidence(current_setting('sec.peer.body'),current_setting('sec.peer.mac'))$$,
 '42501','INTERRUPTION_EVIDENCE_FORBIDDEN','Local peer cannot finalize another upload even with a fixture-signed request');
SELECT throws_ok($$select * from public.interruption_evidence_upload_intents$$,'42501',null,'No direct intent access');
SELECT throws_ok($$update public.interruption_evidence_upload_intents set status='cancelled'$$,'42501',null,'No direct intent mutation');
SELECT is((select count(*) from storage.objects where name like '00000000-0000-4000-8000-000000008903/%/_staged/orphan.png'),0::bigint,'Local peer cannot read staged object');
WITH changed AS (update storage.objects set metadata='{}' where name like '00000000-0000-4000-8000-000000008903/%/_staged/orphan.png' returning id)
SELECT is((select count(*) from changed),0::bigint,'Local peer cannot replace staged object');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008923';
SELECT throws_ok($$select public.mizan_log_ai_interaction('00000000-0000-4000-8000-000000008903','q','a','m')$$,
 '42501','AI_LOG_PROJECT_FORBIDDEN','Operator cannot submit Copilot activity for the same project');
SELECT is((select count(*) from storage.objects where name like '00000000-0000-4000-8000-000000008903/%/_staged/orphan.png'),1::bigint,'Uploader sees object');
SELECT is((public.mizan_get_interruption_evidence_upload_intent(current_setting('sec.intent')::uuid)->'intent'->>'status'),'uploading','Owner intent remains intact');

-- SEC-N05: no operational override by a platform administrator.
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008945';
SELECT ok(private.mizan_is_platform_admin(),'Fixture exercises normalized platform role');
SELECT throws_ok($$select public.mizan_review_payment('00000000-0000-4000-8000-000000008946','approved')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_review_payment');
SELECT throws_ok($$select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008947','approved','valid')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mrx_review_meter_reading');
SELECT throws_ok($$select public.mizan_create_work_order('00000000-0000-4000-8000-000000008903','bad')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_create_work_order');
SELECT throws_ok($$select public.mizan_create_targeted_work_order('00000000-0000-4000-8000-000000008903','bad','corrective','medium',null,null,null,null,null)$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_create_targeted_work_order');
SELECT throws_ok($$select public.mizan_assign_work_order(current_setting('sec.wo')::uuid,'00000000-0000-4000-8000-000000008923'::uuid)$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_assign_work_order');
SELECT throws_ok($$select public.mizan_assign_work_order(current_setting('sec.wo')::uuid,'tech'::text)$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_assign_work_order (text)');
SELECT throws_ok($$select public.mizan_close_work_order(current_setting('sec.wo')::uuid)$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_close_work_order');
SELECT throws_ok($$select public.mizan_record_work_order_execution(current_setting('sec.wo')::uuid)$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_record_work_order_execution');
SELECT throws_ok($$select public.mizan_restore_service_interruption('00000000-0000-4000-8000-000000008924')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin barred from mizan_restore_service_interruption');

-- SEC-N06: separation of duties on actual rows.
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008944';
SELECT throws_ok($$select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008947','approved','valid')$$,'42501','REVIEW_FORBIDDEN','Reader cannot approve own reading');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008943';
SELECT throws_ok($$select public.mizan_review_payment('00000000-0000-4000-8000-000000008946','approved')$$,'P0001','PAYMENT_APPROVAL_FORBIDDEN','Collector cannot approve own receipt');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008923';
SELECT is((public.mizan_record_work_order_execution(current_setting('sec.wo')::uuid)).status,'completed','Assigned technician executes');
SELECT throws_ok($$select public.mizan_close_work_order(current_setting('sec.wo')::uuid)$$,'42501','WORK_ORDER_CLOSURE_FORBIDDEN','Technician cannot close own order');
SELECT throws_ok($$select public.mizan_restore_service_interruption('00000000-0000-4000-8000-000000008924')$$,'42501','INTERRUPTION_RESTORE_FORBIDDEN','Technician cannot approve restoration');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT is((public.mizan_close_work_order(current_setting('sec.wo')::uuid)).status,'closed','Separate manager closes completed order');
SELECT is((public.mizan_restore_service_interruption('00000000-0000-4000-8000-000000008924')).status,'restored','Separate manager approves restoration');
SELECT is((select count(*) from public.payments where id='00000000-0000-4000-8000-000000008946' and approval_status='pending'),1::bigint,'Receipt remains pending');
SELECT is((select quality_review_status from public.meter_readings where id='00000000-0000-4000-8000-000000008947'),'pending','Reading remains pending');

-- Role changes do not remove the original capture event or confer self-review.
RESET ROLE;
SET LOCAL request.jwt.claim.sub='';
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status,quality_review_status)
VALUES ('00000000-0000-4000-8000-000000008948','00000000-0000-4000-8000-000000008903','00000000-0000-4000-8000-000000008910','00000000-0000-4000-8000-000000008905',1400,now()+interval '1 day','recorded','pending');
INSERT INTO public.audit_logs(table_name,record_id,action,actor_user_id,user_id,project_id)
VALUES ('meter_readings','00000000-0000-4000-8000-000000008948','MRX_CAPTURE','00000000-0000-4000-8000-000000008904','00000000-0000-4000-8000-000000008904','00000000-0000-4000-8000-000000008903');
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000008904';
SELECT throws_ok($$select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008948','approved','valid')$$,
 '42501','READING_SELF_APPROVAL_FORBIDDEN','Current PM cannot approve an earlier capture by the same user');
SELECT ok(not has_any_column_privilege('authenticated','public.service_interruptions','UPDATE'),
 'Restoration cannot be written directly');
SELECT ok(not has_any_column_privilege('authenticated','public.audit_logs','UPDATE')
 and not has_any_column_privilege('anon','public.audit_logs','UPDATE'),
 'No application role can update audit columns');

-- SEC-N07: exercise real statements under both application roles.
SET LOCAL ROLE authenticated;
SELECT throws_ok($$update public.audit_logs set reason='changed'$$,'42501',null,'authenticated denied update on audit events');
SELECT throws_ok($$delete from public.audit_logs$$,'42501',null,'authenticated denied delete on audit events');
SELECT throws_ok($$truncate public.audit_logs$$,'42501',null,'authenticated denied truncate on audit events');
SET LOCAL ROLE anon;
SELECT throws_ok($$update public.audit_logs set reason='changed'$$,'42501',null,'anon denied update on audit events');
SELECT throws_ok($$delete from public.audit_logs$$,'42501',null,'anon denied delete on audit events');
SELECT throws_ok($$truncate public.audit_logs$$,'42501',null,'anon denied truncate on audit events');
RESET ROLE;
SELECT ok(exists(select from public.audit_logs where record_id='00000000-0000-4000-8000-000000008947' and action='MRX_CAPTURE'),'Capture event survives denied statements');
SELECT * FROM finish();
ROLLBACK;

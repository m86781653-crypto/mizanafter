BEGIN;
SELECT plan(27);

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000007901','G8 central','main_tenant','active',NULL),
  ('00000000-0000-4000-8000-000000007902','G8 tenant','sub_tenant','active','00000000-0000-4000-8000-000000007901');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
  ('00000000-0000-4000-8000-000000007903','G8 project','00000000-0000-4000-8000-000000007902','active'), ('00000000-0000-4000-8000-000000007907','G8 other','00000000-0000-4000-8000-000000007901','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
  ('00000000-0000-4000-8000-000000007904','authenticated','authenticated','g8-pm-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000007906','authenticated','authenticated','g8-central-sql@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
  ('00000000-0000-4000-8000-000000007904','g8-pm-sql@test.invalid','Closure manager','project_manager','00000000-0000-4000-8000-000000007902','00000000-0000-4000-8000-000000007903',false),
  ('00000000-0000-4000-8000-000000007906','g8-central-sql@test.invalid','Closure governance','central_governance','00000000-0000-4000-8000-000000007901',NULL,false);
INSERT INTO public.customers(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000007905','00000000-0000-4000-8000-000000007903','Closure customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000007910','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007905','G8-METER','G8-SERIAL','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000007911','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007910','00000000-0000-4000-8000-000000007905',10,'2024-12-31T10:00:00Z','recorded'),
 ('00000000-0000-4000-8000-000000007912','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007910','00000000-0000-4000-8000-000000007905',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,previous_balance,grand_total,balance,status,meter_id,source_reading_id,current_reading) VALUES
  ('00000000-0000-4000-8000-000000007908','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007905','G8-I-1','2024-12-01','2024-12-31','2024-12-31T10:00:00Z',0,30,30,'unpaid','00000000-0000-4000-8000-000000007910','00000000-0000-4000-8000-000000007911',10),
  ('00000000-0000-4000-8000-000000007909','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007905','G8-I-2','2025-01-01','2025-01-02','2025-01-01T10:00:00Z',30,100,100,'unpaid','00000000-0000-4000-8000-000000007910','00000000-0000-4000-8000-000000007912',20);

INSERT INTO public.wells(id,project_id,code,name_ar,status)
VALUES ('00000000-0000-4000-8000-000000007920','00000000-0000-4000-8000-000000007903','G8-W','G8 well','operational');
INSERT INTO public.pumps(id,project_id,well_id,code,status)
VALUES ('00000000-0000-4000-8000-000000007921','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007920','G8-P','operational');
INSERT INTO public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
VALUES ('00000000-0000-4000-8000-000000007922','00000000-0000-4000-8000-000000007903','00000000-0000-4000-8000-000000007920','00000000-0000-4000-8000-000000007921','G8-M','G8SERIAL');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('00000000-0000-4000-8000-000000007923','authenticated','authenticated','g8-reader@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id) VALUES
 ('00000000-0000-4000-8000-000000007923','g8-reader@test.invalid','Reader','meter_reader','00000000-0000-4000-8000-000000007902','00000000-0000-4000-8000-000000007903');

SELECT is((SELECT allowed_mime_types FROM storage.buckets WHERE id='meter-readings'),ARRAY['image/jpeg','image/png','image/webp'],'only approved image MIME types');
SELECT is((SELECT file_size_limit FROM storage.buckets WHERE id='meter-readings'),10485760::bigint,'10 MiB file cap');
INSERT INTO storage.objects(bucket_id,name,owner_id) VALUES
 ('meter-readings','00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/00000000-0000-4000-8000-000000007932.jpg','00000000-0000-4000-8000-000000007923'),
 ('meter-readings','invalid/project/file.jpg',null);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007923',true);
SELECT lives_ok($q$INSERT INTO storage.objects(bucket_id,name) VALUES
 ('meter-readings','00000000-0000-4000-8000-000000007903/00000000-0000-4000-8000-000000007910/photo.jpg')$q$,'subscriber capture path permitted');
SELECT is((SELECT count(*) FROM storage.objects WHERE name LIKE 'invalid/%'),0::bigint,'malformed path fails closed');
SELECT is((SELECT count(*) FROM storage.objects WHERE name LIKE '%/production/%' AND name LIKE '%7922/00000000-0000-4000-8000-000000007932.jpg'),0::bigint,'reader without production permission cannot read production evidence');
SELECT throws_ok($q$INSERT INTO storage.objects(bucket_id,name) VALUES ('meter-readings','00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/rejected.jpg')$q$,'42501',NULL,'subscriber role cannot upload production evidence');
SELECT throws_ok($q$SELECT public.mizan_list_project_users('00000000-0000-4000-8000-000000007903')$q$,'42501','FORBIDDEN','reader cannot list team');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007904',true);
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000007903'),'active project accessible');
SELECT ok(private.mizan_can_write_project('00000000-0000-4000-8000-000000007903','faults','insert'),'authorized active project writable');
SELECT is(jsonb_array_length(public.mizan_list_project_users('00000000-0000-4000-8000-000000007903')->'users'),2,'project manager reads own team');
SELECT throws_ok($q$SELECT public.mizan_list_project_users('00000000-0000-4000-8000-000000007907')$q$,'42501','FORBIDDEN_PROJECT_SCOPE','project manager cannot read another team');
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000007903','2025-01-01','2025-01-03')->>'current_outstanding_amount')::numeric,100::numeric,'rolled debt counted once');
RESET ROLE;
UPDATE public.profiles SET role='operations_maintenance' WHERE id='00000000-0000-4000-8000-000000007923';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007923',true);
SELECT is((SELECT count(*) FROM storage.objects WHERE name LIKE '%7922/00000000-0000-4000-8000-000000007932.jpg'),1::bigint,'operator reads production evidence through the production policy');
SELECT lives_ok($q$INSERT INTO storage.objects(bucket_id,name,owner_id) VALUES
 ('meter-readings','00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/00000000-0000-4000-8000-000000007933.jpg','00000000-0000-4000-8000-000000007923')$q$,'operator uploads to the production meter path');
SELECT throws_ok($q$INSERT INTO storage.objects(bucket_id,name) VALUES
 ('meter-readings','00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/interruption/00000000-0000-4000-8000-000000007924/_staged/no-intent.jpg')$q$,'42501',NULL,'interruption evidence requires a staged intent');
RESET ROLE;
SELECT case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as fixture_key \gset
WITH e AS (SELECT jsonb_build_object('version',2,'kind','production','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000007923',
 'object_id',(select id from storage.objects where bucket_id='meter-readings' and name='00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/00000000-0000-4000-8000-000000007932.jpg'),'serial','G8SERIAL','observed_reading','100','evidence_sha256',repeat('a',64),
 'capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000007932','project_id','00000000-0000-4000-8000-000000007903','meter_id','00000000-0000-4000-8000-000000007922',
 'pump_id','00000000-0000-4000-8000-000000007921','cycle_id',null::uuid,'phase','start','reading_value',100,
 'captured_at','2000-01-01 00:00Z','extension','jpg','detected_serial','G8SERIAL','ai_confidence',95,'ai_model','fixture'))::text AS body)
SELECT set_config('g8.startenv.body',body,true) is not null,
 set_config('g8.startenv.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
FROM e CROSS JOIN vault.decrypted_secrets v WHERE v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;
SELECT set_config('g8.receipt',public.mizan_submit_verified_production_capture(current_setting('g8.startenv.body'),current_setting('g8.startenv.mac'))::text,true);
SELECT set_config('g8.capture',current_setting('g8.receipt')::jsonb->>'reading_id',true);
SELECT set_config('g8.cycle',current_setting('g8.receipt')::jsonb->>'cycle_id',true);
RESET ROLE;
SELECT case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as fixture_key \gset
WITH e AS (SELECT jsonb_build_object('version',2,'kind','production','key_id','fixture',
 'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000007923',
 'object_id',(select id from storage.objects where bucket_id='meter-readings' and name='00000000-0000-4000-8000-000000007903/production/00000000-0000-4000-8000-000000007922/00000000-0000-4000-8000-000000007933.jpg'),'serial','G8SERIAL','observed_reading','110','evidence_sha256',repeat('a',64),
 'capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000007933','project_id','00000000-0000-4000-8000-000000007903','meter_id','00000000-0000-4000-8000-000000007922',
 'pump_id','00000000-0000-4000-8000-000000007921','cycle_id',current_setting('g8.cycle')::uuid,'phase','stop','reading_value',110,
 'captured_at','2099-01-01 00:00Z','extension','jpg','detected_serial','G8SERIAL','ai_confidence',95,'ai_model','fixture'))::text AS body)
SELECT set_config('g8.stopenv.body',body,true) is not null,
 set_config('g8.stopenv.mac',encode(extensions.hmac(convert_to('mizan-meter-identity-v2|'||body,'UTF8'),
 decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
FROM e CROSS JOIN vault.decrypted_secrets v WHERE v.name='mizan_meter_identity_fixture';
SET LOCAL ROLE authenticated;
SELECT set_config('g8.stop',public.mizan_submit_verified_production_capture(current_setting('g8.stopenv.body'),current_setting('g8.stopenv.mac'))->>'reading_id',true);
RESET ROLE;
SELECT is((SELECT captured_at FROM public.water_production_readings WHERE id=current_setting('g8.capture')::uuid),now(),'server records capture time');
SELECT is((SELECT device_captured_at FROM public.water_production_readings WHERE id=current_setting('g8.capture')::uuid),'2000-01-01 00:00Z'::timestamptz,'device time remains descriptive');
SELECT is((SELECT started_at FROM public.pump_operation_cycles WHERE id=current_setting('g8.cycle')::uuid),now(),'cycle uses official capture time');
SELECT is((SELECT stopped_at FROM public.pump_operation_cycles WHERE id=current_setting('g8.cycle')::uuid),now(),'cycle stop uses server time regardless of device or RPC timestamps');
UPDATE public.profiles SET role='collection_officer' WHERE id='00000000-0000-4000-8000-000000007923';
SET LOCAL ROLE authenticated;
SELECT set_config('g8.payment',(public.mizan_record_payment('00000000-0000-4000-8000-000000007909',40,'cash',null,null,'00000000-0000-4000-8000-000000007930')).id::text,true);
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007904',true);
SELECT public.mizan_review_payment(current_setting('g8.payment')::uuid,'approved');
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007904',true);
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000007903','2025-01-01','2025-01-03')->>'current_outstanding_amount')::numeric,60::numeric,'partial payment leaves the correct rolling balance');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007923',true);
SELECT set_config('g8.earlier_payment',(public.mizan_record_payment('00000000-0000-4000-8000-000000007908',10,'cash',null,null,'00000000-0000-4000-8000-000000007931')).id::text,true);
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007904',true);
SELECT public.mizan_review_payment(current_setting('g8.earlier_payment')::uuid,'approved');
SELECT is((public.mizan_operational_report('00000000-0000-4000-8000-000000007903','2025-01-01','2025-01-03')->>'current_outstanding_amount')::numeric,50::numeric,'approval on the earlier invoice also reduces current receivables');


RESET ROLE;
UPDATE public.projects SET status='archived' WHERE id='00000000-0000-4000-8000-000000007903';
SET LOCAL ROLE authenticated;
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000007903'),'archived project denied');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000007903','faults','insert'),'archived project write denied');
RESET ROLE;
UPDATE public.projects SET status='active' WHERE id='00000000-0000-4000-8000-000000007903';
UPDATE public.tenants SET status='suspended' WHERE id='00000000-0000-4000-8000-000000007902';
SET LOCAL ROLE authenticated;
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000007903'),'suspended project tenant denied');
SELECT ok(NOT private.mizan_can_write_project('00000000-0000-4000-8000-000000007903','faults','insert'),'suspended project tenant write denied');
RESET ROLE;
UPDATE public.tenants SET status='active' WHERE id='00000000-0000-4000-8000-000000007902';
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007906',true);
SELECT ok(private.mizan_can_access_project('00000000-0000-4000-8000-000000007903'),'active parent can supervise child');
RESET ROLE;
UPDATE public.tenants SET status='suspended' WHERE id='00000000-0000-4000-8000-000000007901';
SET LOCAL ROLE authenticated;
SELECT ok(NOT private.mizan_can_access_project('00000000-0000-4000-8000-000000007903'),'suspended parent cannot supervise child');
RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

-- Stage 11D: trusted provisioning and storage helper bodies; no credentials printed or grants changed.
BEGIN;
SELECT plan(21);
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


INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES ('00000000-0000-4000-8000-000000009071','Synthetic C','sub_tenant','active','00000000-0000-4000-8000-000000009001');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES ('00000000-0000-4000-8000-000000009072','Synthetic C','00000000-0000-4000-8000-000000009071','active');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009051';
SELECT is(private.mizan_slot_project_scope('00000000-0000-4000-8000-000000009072'),'00000000-0000-4000-8000-000000009071'::uuid,'central internal scope resolves own child tenant');
SELECT throws_ok($$SELECT private.mizan_slot_project_scope('00000000-0000-4000-8000-000000009005')$$,'42501','FORBIDDEN_PROJECT_SCOPE','central internal scope rejects unrelated child');
SELECT throws_ok($$SELECT private.mizan_create_slot('00000000-0000-4000-8000-000000009071','00000000-0000-4000-8000-000000009072','platform_admin','Synthetic','invalid@example.invalid',NULL)$$,'22023','INVALID_SLOT_INPUT','slot creation rejects invalid operational role');
SELECT set_config('stage11d.slot1',private.mizan_create_slot('00000000-0000-4000-8000-000000009071','00000000-0000-4000-8000-000000009072','meter_reader','Synthetic reader',' ST11D-SLOT@example.invalid ',NULL)->>'id',true) IS NOT NULL AS slot_ready \gset
SELECT is((SELECT email FROM private.subtenant_user_slots WHERE id=current_setting('stage11d.slot1')::uuid),'st11d-slot@example.invalid','email normalized on slot');
SELECT ok((SELECT length(token_hash)=64 FROM private.subtenant_user_slots WHERE id=current_setting('stage11d.slot1')::uuid),'slot hash exists without revealing it');
SELECT is((SELECT slot_id FROM private.mizan_email_reservations WHERE email_normalized='st11d-slot@example.invalid'),current_setting('stage11d.slot1')::uuid,'reservation binds exact synthetic slot');
SELECT throws_ok($$SELECT private.mizan_create_slot('00000000-0000-4000-8000-000000009071','00000000-0000-4000-8000-000000009072','meter_reader','Synthetic second','st11d-slot2@example.invalid',NULL)$$,'23505','SLOT_ROLE_NOT_AVAILABLE','duplicate active role rejected');
UPDATE private.subtenant_user_slots SET expires_at=now()-interval '1 second' WHERE id=current_setting('stage11d.slot1')::uuid;
SELECT set_config('stage11d.slot2',private.mizan_create_slot('00000000-0000-4000-8000-000000009071','00000000-0000-4000-8000-000000009072','collection_officer','Synthetic collector','st11d-active@example.invalid',NULL)->>'id',true) IS NOT NULL AS slot_ready \gset
SELECT lives_ok($$SELECT private.mizan_expire_slots('00000000-0000-4000-8000-000000009071','meter_reader','st11d-slot@example.invalid')$$,'expire helper processes elapsed slot');
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE id=current_setting('stage11d.slot1')::uuid),'expired','elapsed slot expires');
SELECT is((SELECT status FROM private.subtenant_user_slots WHERE id=current_setting('stage11d.slot2')::uuid),'pending','unrelated active slot remains pending');
SELECT lives_ok($$SELECT private.mizan_refresh_email(' ST11D-SLOT@example.invalid ',false)$$,'refresh releases normalized expired reservation');
SELECT is((SELECT count(*) FROM private.mizan_email_reservations WHERE email_normalized='st11d-slot@example.invalid'),0::bigint,'expired reservation removed');
SELECT lives_ok($$SELECT private.mizan_refresh_email('st11d-active@example.invalid',false)$$,'refresh retains active reservation');
SELECT is((SELECT slot_id FROM private.mizan_email_reservations WHERE email_normalized='st11d-active@example.invalid'),current_setting('stage11d.slot2')::uuid,'active reservation unchanged');
SET LOCAL request.jwt.claim.sub='00000000-0000-4000-8000-000000009007';
SELECT throws_ok($$SELECT private.mizan_slot_project_scope('00000000-0000-4000-8000-000000009004')$$,'42501','FORBIDDEN','operational manager cannot use central slot scope');
RESET request.jwt.claim.sub;
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES
 ('meter-readings','stage11d-test/valid.png','00000000-0000-4000-8000-000000009006','{"size":128}'),
 ('meter-readings','stage11d-test/invalid.png','00000000-0000-4000-8000-000000009006','{"size":"not-a-number"}');
SELECT is((SELECT owner_id FROM private.mizan_interruption_evidence_object_metadata('stage11d-test/valid.png')),'00000000-0000-4000-8000-000000009006','metadata returns matching owner');
SELECT is((SELECT object_size FROM private.mizan_interruption_evidence_object_metadata('stage11d-test/valid.png')),128::bigint,'metadata parses numeric byte size');
SELECT is((SELECT object_size FROM private.mizan_interruption_evidence_object_metadata('stage11d-test/invalid.png')),NULL::bigint,'invalid size remains unavailable');
SELECT is((SELECT count(*) FROM private.mizan_interruption_evidence_object_metadata('stage11d-test/missing.png')),0::bigint,'missing metadata no row');
SELECT is(private.mizan_interruption_evidence_object_version_count('stage11d-test/valid.png'),1,'one matching metadata version');
SELECT is(private.mizan_interruption_evidence_object_version_count('stage11d-test/missing.png'),0,'no matching version');
SELECT * FROM finish();
ROLLBACK;

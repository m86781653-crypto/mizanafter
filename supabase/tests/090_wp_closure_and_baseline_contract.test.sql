-- WP-CLOSURE-01 / WP-BASELINE-01. Local rollback-only contract.
begin;
select plan(63);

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

insert into public.customers(id,project_id,name_ar,connection_date,household_members)
values ('00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009004','Customer 090','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date)
values ('00000000-0000-4000-8000-000000009011','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','BILL090','2026-01-01');
insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version)
values ('00000000-0000-4000-8000-000000009012','00000000-0000-4000-8000-000000009004','Rate 090','residential',30,17,0,'2026-01-01',null,true,1);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3)
values ('00000000-0000-4000-8000-000000009012',0,null,2.5);

-- Five observations with identical consumption establish a real IQR baseline.
insert into public.meter_readings(project_id,customer_id,meter_id,reading_date,reading_value,
  previous_reading,consumption,status,reading_method)
select '00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009011',timestamptz '2026-01-01 08:00Z' + n*interval '1 day',
  n*10,(n-1)*10,10,'recorded','manual'
from generate_series(1,5) n;


-- Local-only signed evidence, following receipts.sql. No legacy grant.
select case when exists (select from vault.decrypted_secrets where name='mizan_subscriber_evidence_hmac')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_subscriber_evidence_hmac') is not null end as receipt_key \gset
select case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as identity_key \gset
insert into storage.objects(id,bucket_id,name,owner_id) values
 ('00000000-0000-4000-8000-000000009040','meter-readings',
 '00000000-0000-4000-8000-000000009004/00000000-0000-4000-8000-000000009011/00000000-0000-4000-8000-000000009013.png','00000000-0000-4000-8000-000000009006'),
 ('00000000-0000-4000-8000-000000009041','meter-readings',
 '00000000-0000-4000-8000-000000009004/00000000-0000-4000-8000-000000009011/00000000-0000-4000-8000-000000009015.png','00000000-0000-4000-8000-000000009006');
with cases(label,object_id,capture_id,reading_value,reading_date) as (values
 ('trusted','00000000-0000-4000-8000-000000009040','00000000-0000-4000-8000-000000009013',60,'2026-01-07 08:00Z'),
 ('outlier','00000000-0000-4000-8000-000000009041','00000000-0000-4000-8000-000000009015',160,'2026-01-08 08:00Z')
), envelopes as (
 select cases.label,jsonb_build_object('version',2,'kind','subscriber','key_id','fixture',
   'issued_at',floor(extract(epoch from clock_timestamp())),
   'actor_id','00000000-0000-4000-8000-000000009006','object_id',cases.object_id,
   'evidence_sha256',encode(extensions.digest(cases.label||'-synthetic-fixture','sha256'),'hex'),'serial','BILL090','observed_reading',cases.reading_value::text,
   'capture',jsonb_build_object('capture_id',cases.capture_id,'project_id',m.project_id,'meter_id',m.id,
    'customer_id',c.id,'meter_revision',m.subscriber_capture_revision,'customer_revision',c.subscriber_capture_revision,
    'extension','png','reading_value',cases.reading_value,'reading_date',cases.reading_date,
    'reading_method','photo','ai_extracted_value',cases.reading_value,'ai_confidence',95,'ai_model','fixture',
    'detected_serial','BILL090'))::text as envelope
 from cases cross join public.meters m join public.customers c on c.id=m.customer_id
 where m.id='00000000-0000-4000-8000-000000009011'
)
select set_config('wp.body_'||envelopes.label,envelope,true) is not null,
 set_config('wp.mac_'||envelopes.label,encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||envelope,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelopes cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';

-- Exercise both entry points with real session roles and a foreign project manager.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009030';
select throws_ok($$select public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004','2026-02-01')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin cannot preview a project closure');
select throws_ok($$select public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')$$,
 '42501','PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN','Admin cannot close');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009008';
select throws_ok($$select public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')$$,
 '42501','PERIOD_CLOSURE_FORBIDDEN','Even a manager cannot cross tenants');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select ok(public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004',(now() at time zone 'Asia/Aden')::date + 1)
 @> '{"ready":false,"period_ended":false,"blockers":["PERIOD_NOT_ENDED"],"period_end_receivables":null}',
 'Next Aden midnight is in the future. No projected balance');
select throws_ok($$select public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-01-01',(now() at time zone 'Asia/Aden')::date + 1)$$,
 '22023','PERIOD_NOT_ENDED','Cannot close before Aden midnight');

-- A real MRX capture goes through assessment and billing in one transaction.
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009006';
select set_config('wp.receipt_trusted',public.mizan_accept_verified_subscriber_capture(
 current_setting('wp.body_trusted'),current_setting('wp.mac_trusted'))::text,true) is not null as receipt_ready \gset
select is((select quality_review_status from public.meter_readings
 where id=(current_setting('wp.receipt_trusted')::jsonb->>'reading_id')::uuid
 and current_setting('wp.receipt_trusted')::jsonb->>'status'='accepted'),
 'not_required','Trusted capture has no synthetic manager review');
reset role;
select is((select count(*) from public.invoices i join public.meter_readings r on r.id=i.source_reading_id
 where r.client_capture_id='00000000-0000-4000-8000-000000009013' and r.quality_reviewed_by is null),1::bigint,'One immediate source-bound invoice');
-- Reconstruct a historical issue and a receipt just inside the exclusive boundary.
update public.invoices set created_at='2026-01-07 09:00Z', issue_date='2026-01-07 09:00Z'
 where project_id='00000000-0000-4000-8000-000000009004';
select set_config('wp.invoice',id::text,true),set_config('wp.cut',grand_total::text,true)
 from public.invoices where project_id='00000000-0000-4000-8000-000000009004';
insert into public.payments(id,project_id,customer_id,invoice_id,receipt_number,amount,payment_date,payment_method,approval_status,recorded_by)
 values ('00000000-0000-4000-8000-000000009014','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010',current_setting('wp.invoice')::uuid,'WP090',1,'2026-01-31 20:59:59Z','cash','pending','00000000-0000-4000-8000-000000009009');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009006';
select set_config('wp.receipt_outlier',public.mizan_accept_verified_subscriber_capture(
 current_setting('wp.body_outlier'),current_setting('wp.mac_outlier'))::text,true) is not null as receipt_ready \gset
select is((select quality_review_status from public.meter_readings
 where id=(current_setting('wp.receipt_outlier')::jsonb->>'reading_id')::uuid
 and current_setting('wp.receipt_outlier')::jsonb->>'status'='accepted'),
 'pending','Outlier frozen by quality engine');
reset role;
select set_config('wp.outlier',id::text,true) from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000009015';
select is((select count(*) from public.invoices where source_reading_id=current_setting('wp.outlier')::uuid),
 0::bigint,'No invoice while pending');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select ok(public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004','2026-02-01') @>
 '{"ready":false,"period_ended":true,"pending_readings_count":1,"pending_payments_count":1,
 "blockers":["UNRESOLVED_METER_READINGS","PERIOD_PENDING_RECEIPTS"]}','Both blockers returned together');
select throws_ok($$select public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')$$,
 '42501','UNRESOLVED_METER_READINGS','Cannot strand pending readings');
select is((public.mrx_review_meter_reading(current_setting('wp.outlier')::uuid,'approved','evidence reviewed')).quality_reviewed_by,
 '00000000-0000-4000-8000-000000009007'::uuid,'Manager approval attributed');
select is((select count(*) from public.invoices where source_reading_id=current_setting('wp.outlier')::uuid),
 1::bigint,'Approved anomaly billed exactly once');
select ok(public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01') @>
 '{"ready":false,"pending_readings_count":0,"pending_payments_count":1,"blockers":["PERIOD_PENDING_RECEIPTS"]}',
 'Only receipt still blocks the selected interval');
select throws_ok($$select public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')$$,
 '55000','PERIOD_PENDING_RECEIPTS','Cannot strand pending receipts');
select is((public.mizan_review_payment('00000000-0000-4000-8000-000000009014','approved')).approval_status,'approved','Receipt approved after cutoff');
reset role;

insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,
 previous_reading,consumption,status,reading_method,quality_review_status) values
 ('00000000-0000-4000-8000-000000009016','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009011','2026-01-09 08:00Z',560,160,400,'recorded','manual','pending'),
 ('00000000-0000-4000-8000-000000009017','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009010','00000000-0000-4000-8000-000000009011','2026-01-10 08:00Z',660,160,500,'recorded','manual','pending');
set local role authenticated;
select is((public.mrx_review_meter_reading('00000000-0000-4000-8000-000000009016','waived','signal waived')).quality_review_status,'waived','Waiver recorded');
select is((public.mrx_review_meter_reading('00000000-0000-4000-8000-000000009017','rejected','evidence rejected')).quality_review_status,'rejected','Rejection recorded');
reset role;
select is((select count(*) from public.invoices where source_reading_id in ('00000000-0000-4000-8000-000000009016','00000000-0000-4000-8000-000000009017')),0::bigint,'Neither decision bills');
select throws_ok($$select private.mizan_issue_invoice_for_reading('00000000-0000-4000-8000-000000009016',null,null)$$,
 '23514','READING_NOT_APPROVED','Waiver blocks explicit billing');
select throws_ok($$select private.mizan_issue_invoice_for_reading('00000000-0000-4000-8000-000000009017',null,null)$$,
 '23514','READING_NOT_APPROVED','Rejection blocks explicit billing');

-- Real links, one carried order, one outage and one running cycle.
insert into public.wells(id,project_id,code,name_ar,daily_output_m3) values ('00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009004','WP90','Test',500);
insert into public.pumps(id,project_id,well_id,code,flow_rate_m3_h) values ('00000000-0000-4000-8000-000000009019','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','WP90',10);
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
 values ('00000000-0000-4000-8000-000000009020','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019','WP90','WP90');
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,
 captured_at,capture_phase,captured_by,status) values
 ('00000000-0000-4000-8000-000000009021','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009020','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019',100,'2026-01-28 12:00Z','start','00000000-0000-4000-8000-000000009031','accepted');
insert into public.pump_operation_cycles(id,project_id,production_meter_id,well_id,pump_id,started_at,
 start_reading_id,status,started_by) values ('00000000-0000-4000-8000-000000009022','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009020','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009019','2026-01-28 12:00Z','00000000-0000-4000-8000-000000009021','running','00000000-0000-4000-8000-000000009031');
-- Historical completed production fixture for water-accounting verification.
-- It uses a second pump/meter, so the independently carried running cycle remains open.
insert into public.pumps(id,project_id,well_id,code,flow_rate_m3_h)
 values ('00000000-0000-4000-8000-000000009060','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','WP90B',20);
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number)
 values ('00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060','WP90B','WP90B');
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by,status) values
 ('00000000-0000-4000-8000-000000009062','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060',0,'2026-01-15 06:00Z','start','00000000-0000-4000-8000-000000009031','accepted'),
 ('00000000-0000-4000-8000-000000009063','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060',200,'2026-01-15 16:00Z','stop','00000000-0000-4000-8000-000000009031','accepted');
insert into public.pump_operation_cycles(id,project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by) values
 ('00000000-0000-4000-8000-000000009064','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060','00000000-0000-4000-8000-000000009061','2026-01-15 06:00Z','2026-01-15 16:00Z','00000000-0000-4000-8000-000000009062','00000000-0000-4000-8000-000000009063',200,'completed','00000000-0000-4000-8000-000000009031','00000000-0000-4000-8000-000000009031');
insert into public.tanks(id,project_id,code,capacity_m3,full_water_height_m,created_at)
 values ('00000000-0000-4000-8000-000000009050','00000000-0000-4000-8000-000000009004','WP90-TANK',100,5,'2026-01-01 00:00+03');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select is((public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009050','2026-01-01 00:00+03','00000000-0000-4000-8000-000000009051',20)->>'volume_m3')::numeric,20::numeric,'Opening tank volume recorded through authorized measurement RPC');
select is((public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009050','2026-02-01 00:00+03','00000000-0000-4000-8000-000000009052',35)->>'volume_m3')::numeric,35::numeric,'First closing tank volume recorded');
reset role;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009031';
select set_config('wp.impact',public.mizan_report_fault_with_impact('00000000-0000-4000-8000-000000009004','pump fault',p_pump_id=>'00000000-0000-4000-8000-000000009019',
 p_causes_service_interruption=>true,p_started_at=>'2026-01-29 12:00Z',p_start_time_reason=>'field evidence')::text,true);
select set_config('wp.work',id::text,true) from public.maintenance_work_orders where
 fault_id=(current_setting('wp.impact')::jsonb#>>'{fault,id}')::uuid;
select set_config('wp.outage',current_setting('wp.impact')::jsonb#>>'{interruption,id}',true);
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select set_config('wp.observed',(select (sum(grand_total-previous_balance)-1)::text
 from public.invoices where project_id='00000000-0000-4000-8000-000000009004'),true);
select ok(public.mizan_check_period_closure_readiness('00000000-0000-4000-8000-000000009004','2026-02-01') @>
 jsonb_build_object('ready',true,'blockers','[]'::jsonb,'period_end_receivables',current_setting('wp.cut')::numeric,
 'closure_observed_receivables',current_setting('wp.observed')::numeric),
 'Preview excludes later issue and later approval from historical debt');
select set_config('wp.snapshot',public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-01-01','2026-02-01')::text,true);
select is((current_setting('wp.snapshot')::jsonb#>>'{closing_result,report_snapshot,operation,tank_storage_delta_m3}')::numeric,15::numeric,'First closure certifies measured storage increase');
select is((current_setting('wp.snapshot')::jsonb#>>'{closing_result,report_snapshot,operation,production_m3}')::numeric,200::numeric,'First report counts historical completed production only');
select ok(current_setting('wp.snapshot')::jsonb#>'{closing_result,report_snapshot,operation,data_quality}' @> '{"water_balance_is_comparable":false}'::jsonb
 and current_setting('wp.snapshot')::jsonb#>'{closing_result,report_snapshot,operation,water_balance_adjusted_gap_m3}'='null'::jsonb
 and (current_setting('wp.snapshot')::jsonb#>>'{closing_result,report_snapshot,operation,water_balance_gap_m3}')::numeric=40,
 'First report preserves raw measured gap but refuses adjusted comparison for different observation days');
select ok(current_setting('wp.snapshot')::jsonb->'closing_result' @>
 jsonb_build_object('period_end_receivables',current_setting('wp.cut')::numeric,
 'closure_observed_receivables',current_setting('wp.observed')::numeric,
 'current_outstanding_receivables',current_setting('wp.observed')::numeric),
 'Two distinct clocks frozen and current balance stamped on closure');
select ok(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-02-01')#>'{opening,state}' @>
 jsonb_build_object('work_orders',jsonb_build_array(jsonb_build_object('source_work_order_id',current_setting('wp.work'),'status','open')),
 'interruptions',jsonb_build_array(jsonb_build_object('source_interruption_id',current_setting('wp.outage'),'status','open')),
 'pump_cycles','[{"source_cycle_id":"00000000-0000-4000-8000-000000009022","start_reading_id":"00000000-0000-4000-8000-000000009021","start_reading":100}]'::jsonb),
 'Next period inherits open work, service outage and the running cycle by identity');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009009';
select set_config('wp.later',(public.mizan_record_payment(current_setting('wp.invoice')::uuid,1,'cash',null,null,'00000000-0000-4000-8000-000000009023')).id::text,true);
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select is((public.mizan_review_payment(current_setting('wp.later')::uuid,'approved')).approval_status,'approved',
 'Post-close collection on prior debt permitted');
select ok(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-01-01') @>
 jsonb_build_object('period_end_receivables',current_setting('wp.cut')::numeric,
 'closure_observed_receivables',current_setting('wp.observed')::numeric,
 'current_outstanding_receivables',current_setting('wp.observed')::numeric-1),
 'Only the live amount falls');
select is(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-01-01')->'closure',current_setting('wp.snapshot')::jsonb,
 'Full snapshot and carry-forward remain unchanged');
select is((public.mizan_assign_work_order(current_setting('wp.work')::uuid,'00000000-0000-4000-8000-000000009031'::uuid)).status,'in_progress','Assign carried order');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009031';
select is((public.mizan_record_work_order_execution(current_setting('wp.work')::uuid)).status,'completed','Repair recorded');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select throws_ok($$select public.mizan_restore_service_interruption(current_setting('wp.outage')::uuid)$$,
 '55000','RESTART_EVIDENCE_REQUIRED','Manager cannot restore linked outage without restart evidence');
select throws_ok($$select public.mizan_close_work_order(current_setting('wp.work')::uuid)$$,
 '55000','SERVICE_RESTORATION_REQUIRED','Repair is not service restoration');
select ok(exists(select 1 from public.service_interruptions s join public.faults f on f.id=s.fault_id
 join public.maintenance_work_orders w on w.fault_id=f.id where s.id=current_setting('wp.outage')::uuid
 and s.status='open' and f.status<>'closed' and w.status='completed'),'No partial closure');
-- Execute a new subscriber capture and invoice in the opened second period.
select set_config('wp.before_second_receivables',
 public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-01-01')->>'current_outstanding_receivables',true);
reset role;
insert into storage.objects(id,bucket_id,name,owner_id) values
 ('00000000-0000-4000-8000-000000009042','meter-readings',
 '00000000-0000-4000-8000-000000009004/00000000-0000-4000-8000-000000009011/00000000-0000-4000-8000-000000009033.png','00000000-0000-4000-8000-000000009006');
with cases(label,object_id,capture_id,reading_value,reading_date) as (values
 ('second','00000000-0000-4000-8000-000000009042','00000000-0000-4000-8000-000000009033',170,'2026-02-07 08:00Z')
), envelopes as (
 select cases.label,jsonb_build_object('version',2,'kind','subscriber','key_id','fixture',
   'issued_at',floor(extract(epoch from clock_timestamp())),
   'actor_id','00000000-0000-4000-8000-000000009006','object_id',cases.object_id,
   'evidence_sha256',encode(extensions.digest(cases.label||'-synthetic-fixture','sha256'),'hex'),'serial','BILL090','observed_reading',cases.reading_value::text,
   'capture',jsonb_build_object('capture_id',cases.capture_id,'project_id',m.project_id,'meter_id',m.id,
    'customer_id',c.id,'meter_revision',m.subscriber_capture_revision,'customer_revision',c.subscriber_capture_revision,
    'extension','png','reading_value',cases.reading_value,'reading_date',cases.reading_date,
    'reading_method','photo','ai_extracted_value',cases.reading_value,'ai_confidence',95,'ai_model','fixture',
    'detected_serial','BILL090'))::text as envelope
 from cases cross join public.meters m join public.customers c on c.id=m.customer_id
 where m.id='00000000-0000-4000-8000-000000009011'
)
select set_config('wp.body_'||envelopes.label,envelope,true) is not null,
 set_config('wp.mac_'||envelopes.label,encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||envelope,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelopes cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009006';
select set_config('wp.receipt_second',public.mizan_accept_verified_subscriber_capture(
 current_setting('wp.body_second'),current_setting('wp.mac_second'))::text,true) is not null as receipt_ready \gset
select is(current_setting('wp.receipt_second')::jsonb->>'status','accepted','Second-period capture is accepted');
select is((select consumption from public.meter_readings where id=(current_setting('wp.receipt_second')::jsonb->>'reading_id')::uuid),10::numeric,'Second-period reading uses last accepted meter baseline');
reset role;
select is((select count(*) from public.invoices where source_reading_id=(current_setting('wp.receipt_second')::jsonb->>'reading_id')::uuid),1::bigint,'Second-period capture bills once');
-- Historical clock fixture only (the actual server acceptance timestamp is not modified).
update public.invoices set issue_date='2026-02-07 09:00Z',created_at='2026-02-07 09:00Z'
 where source_reading_id=(current_setting('wp.receipt_second')::jsonb->>'reading_id')::uuid;
select set_config('wp.second_charge',(grand_total-previous_balance)::text,true)
 from public.invoices where source_reading_id=(current_setting('wp.receipt_second')::jsonb->>'reading_id')::uuid;
select ok(current_setting('wp.second_charge',true)::numeric>0,'Second-period increment is positive');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';

select is((public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009050','2026-03-01 00:00+03','00000000-0000-4000-8000-000000009053',30)->>'volume_m3')::numeric,30::numeric,'Second closing tank volume recorded using same asset');
select is((public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-01-01')->>'current_outstanding_receivables')::numeric,
 current_setting('wp.before_second_receivables')::numeric+current_setting('wp.second_charge')::numeric,'Second invoice increases live outstanding by exact charge before collection');
-- A separate collector and manager process the new period's source-bound invoice.
select set_config('wp.second_invoice',(select id::text from public.invoices where source_reading_id=(current_setting('wp.receipt_second')::jsonb->>'reading_id')::uuid),true);
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009009';
select set_config('wp.second_payment',(public.mizan_record_payment(current_setting('wp.second_invoice')::uuid,1,'cash',null,null,'00000000-0000-4000-8000-000000009054')).id::text,true);
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
select is((public.mizan_review_payment(current_setting('wp.second_payment')::uuid,'approved')).approval_status,'approved','Second-period invoice receives separately approved collection');
-- Seed second-period historical production (not a live capture or clock alteration).
reset role;
insert into public.water_production_readings(id,project_id,production_meter_id,well_id,pump_id,reading_value,captured_at,capture_phase,captured_by,status) values
 ('00000000-0000-4000-8000-000000009065','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060',200,'2026-02-07 06:00Z','start','00000000-0000-4000-8000-000000009031','accepted'),
 ('00000000-0000-4000-8000-000000009066','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009061','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060',230,'2026-02-07 16:00Z','stop','00000000-0000-4000-8000-000000009031','accepted');
insert into public.pump_operation_cycles(id,project_id,well_id,pump_id,production_meter_id,started_at,stopped_at,start_reading_id,stop_reading_id,production_m3,status,started_by,stopped_by) values
 ('00000000-0000-4000-8000-000000009067','00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009018','00000000-0000-4000-8000-000000009060','00000000-0000-4000-8000-000000009061','2026-02-07 06:00Z','2026-02-07 16:00Z','00000000-0000-4000-8000-000000009065','00000000-0000-4000-8000-000000009066',30,'completed','00000000-0000-4000-8000-000000009031','00000000-0000-4000-8000-000000009031');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009007';
-- Second consecutive period: verify operational continuity and central projection.
select set_config('wp.second',public.mizan_close_project_period('00000000-0000-4000-8000-000000009004','2026-02-01','2026-03-01')::text,true);
select ok(current_setting('wp.second')::jsonb->'closing_result' @>
 '{"invoice_count":1,"recorded_consumption_m3":10}'::jsonb,'Second snapshot includes new billing and consumption');
select is((current_setting('wp.second')::jsonb#>>'{closing_result,current_outstanding_receivables}')::numeric,
 current_setting('wp.before_second_receivables')::numeric+current_setting('wp.second_charge')::numeric-1,'Second closure retains prior live debt plus new charge less approved collection exactly');
select is((current_setting('wp.second')::jsonb#>>'{closing_result,report_snapshot,operation,tank_storage_delta_m3}')::numeric,-5::numeric,'Second closure certifies storage decrease from first closing boundary');
select is((current_setting('wp.second')::jsonb#>>'{closing_result,report_snapshot,operation,production_m3}')::numeric,30::numeric,'Second report measures only second historical completed production');
select is((current_setting('wp.second')::jsonb#>>'{closing_result,report_snapshot,operation,water_balance_adjusted_gap_m3}')::numeric,25::numeric,'Second balance accounts for production, consumption and negative storage change');
select ok((current_setting('wp.second')::jsonb#>'{closing_result,report_snapshot,operation,nrw_m3}')='null'::jsonb,'Unreconciled billed consumption does not manufacture NRW');
select is(current_setting('wp.second')::jsonb->>'previous_closure_id',current_setting('wp.snapshot')::jsonb->>'id','Second closure links to exact first closure');
select is(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-02-01')#>'{opening,state}',current_setting('wp.snapshot')::jsonb->'carry_forward','Second opening remains exactly the original carry-forward');
select is(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-01-01')->'closure',current_setting('wp.snapshot')::jsonb,'First snapshot remains immutable after second close');
select ok(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-03-01')#>'{opening,state}' @>
 jsonb_build_object('work_orders',jsonb_build_array(jsonb_build_object('source_work_order_id',current_setting('wp.work'),'status','completed')),
 'interruptions',jsonb_build_array(jsonb_build_object('source_interruption_id',current_setting('wp.outage'),'status','open')),
 'pump_cycles','[{"source_cycle_id":"00000000-0000-4000-8000-000000009022","start_reading":100}]'::jsonb),'Third opening preserves still-unresolved operational states, not outdated statuses');
select set_config('wp.secondcert',public.mizan_get_certified_report('00000000-0000-4000-8000-000000009004','2026-02-01','2026-03-01')::text,true);
select is(current_setting('wp.secondcert')::jsonb->>'closure_id',current_setting('wp.second')::jsonb->>'id','Second certified report identifies its own snapshot');
-- A governed AI audit boundary is exercised with synthetic content only;
-- the actual model invocation and output quality are not simulated as a pass.
select set_config('wp.ai_log',public.mizan_log_ai_interaction(
 '00000000-0000-4000-8000-000000009004','local fixture question','local fixture answer','gemini-3.8-flash')::text,true);
select is((select count(*) from public.ai_logs where id=current_setting('wp.ai_log')::uuid),0::bigint,
 'Project manager cannot directly read administrative AI log');
reset role;
select ok(exists(select 1 from public.ai_logs where id=current_setting('wp.ai_log')::uuid
 and project_id='00000000-0000-4000-8000-000000009004' and user_id='00000000-0000-4000-8000-000000009007'
 and input_summary='COPILOT_QUERY' and output_summary='COPILOT_ANSWERED' and success),
 'Governed AI activity retains actor and project attribution without raw question or answer');
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000009008';
select throws_ok($$select public.mizan_log_ai_interaction('00000000-0000-4000-8000-000000009004',
 'foreign fixture question','foreign fixture answer','gemini-3.8-flash')$$,'42501','AI_LOG_PROJECT_FORBIDDEN',
 'Other tenant cannot record AI activity for this project');
reset role;
insert into auth.users(id,aud,role,email,raw_user_meta_data) values ('00000000-0000-4000-8000-000000009032','authenticated','authenticated','central090@example.invalid','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values ('00000000-0000-4000-8000-000000009032','central090@example.invalid','Central governance','central_governance','00000000-0000-4000-8000-000000009001',null);
set local role authenticated;
set local request.jwt.claim.sub='00000000-0000-4000-8000-000000009032';
select is((select v->>'closure_id' from public.mizan_central_supervisory_report('2026-02-01','2026-03-01','00000000-0000-4000-8000-000000009004') v),current_setting('wp.second')::jsonb->>'id','Central oversight reads second closed snapshot');
select is((select v->'operation' from public.mizan_central_supervisory_report('2026-02-01','2026-03-01','00000000-0000-4000-8000-000000009004') v),current_setting('wp.secondcert')::jsonb#>'{report_snapshot,operation}','Central and local certified operation agree');
set local request.jwt.claim.sub='00000000-0000-4000-8000-000000009008';
select throws_ok($$select public.mizan_record_tank_level_reading('00000000-0000-4000-8000-000000009004','00000000-0000-4000-8000-000000009050','2026-03-01 00:00+03','00000000-0000-4000-8000-000000009055',31)$$,'42501','TANK_LEVEL_FORBIDDEN','Other tenant cannot submit a measurement to the tank');
select throws_ok($$select public.mizan_list_tank_level_readings('00000000-0000-4000-8000-000000009004')$$,'42501','TANK_LEVEL_FORBIDDEN','Other tenant cannot inspect historical tank measurements');
select throws_ok($$select public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000009004','2026-02-01')$$,'42501','PERIOD_READ_FORBIDDEN','Other tenant cannot inspect second closure');
reset role;
select * from finish();
rollback;

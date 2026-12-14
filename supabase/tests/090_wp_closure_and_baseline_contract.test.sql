-- WP-CLOSURE-01 / WP-BASELINE-01. Local rollback-only contract.
begin;
select plan(32);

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
select is((public.mrx_capture_meter_reading('00000000-0000-4000-8000-000000009011',60,'2026-01-07 08:00Z',
 p_image_url=>'trusted.jpg',p_ai_extracted_value=>60,p_ai_confidence=>95,p_ai_model=>'fixture',
 p_client_capture_id=>'00000000-0000-4000-8000-000000009013',p_detected_meter_number=>'BILL090')).quality_review_status,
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
select is((public.mrx_capture_meter_reading('00000000-0000-4000-8000-000000009011',160,'2026-01-08 08:00Z',
 p_image_url=>'flagged.jpg',p_ai_extracted_value=>160,p_ai_confidence=>95,p_ai_model=>'fixture',
 p_client_capture_id=>'00000000-0000-4000-8000-000000009015',p_detected_meter_number=>'BILL090')).quality_review_status,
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
reset role;
select * from finish();
rollback;

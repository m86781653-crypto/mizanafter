-- AUD-02/03/06: real capture, decisions, billing and collection. No trigger bypass.
begin;
select plan(21);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008601','Central 086','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008602','Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000008601'),
 ('00000000-0000-4000-8000-000000008603','Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000008601');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008604','Project A','00000000-0000-4000-8000-000000008602','active'), ('00000000-0000-4000-8000-000000008605','Project B','00000000-0000-4000-8000-000000008603','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data)
select id,'authenticated','authenticated',id::text||'@example.invalid','{}'
from unnest(array['00000000-0000-4000-8000-000000008606','00000000-0000-4000-8000-000000008607','00000000-0000-4000-8000-000000008608','00000000-0000-4000-8000-000000008609']::uuid[]) as u(id);
insert into public.profiles(id,email,full_name,role,tenant_id,project_id)
select id,id::text||'@example.invalid',name,role_name,tenant_id,project_id
from (values
 ('00000000-0000-4000-8000-000000008606'::uuid,'Reader','meter_reader','00000000-0000-4000-8000-000000008602'::uuid,'00000000-0000-4000-8000-000000008604'::uuid),
 ('00000000-0000-4000-8000-000000008607','Manager A','project_manager','00000000-0000-4000-8000-000000008602','00000000-0000-4000-8000-000000008604'),
 ('00000000-0000-4000-8000-000000008608','Manager B','project_manager','00000000-0000-4000-8000-000000008603','00000000-0000-4000-8000-000000008605'),
 ('00000000-0000-4000-8000-000000008609','Collector','collection_officer','00000000-0000-4000-8000-000000008602','00000000-0000-4000-8000-000000008604')
) as p(id,name,role_name,tenant_id,project_id);

insert into public.customers(id,project_id,name_ar,connection_date,household_members)
values ('00000000-0000-4000-8000-000000008610','00000000-0000-4000-8000-000000008604','Customer 086','2026-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date)
values ('00000000-0000-4000-8000-000000008611','00000000-0000-4000-8000-000000008604','00000000-0000-4000-8000-000000008610','BILL086','2026-01-01');
insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version)
values ('00000000-0000-4000-8000-000000008612','00000000-0000-4000-8000-000000008604','Rate 086','residential',30,17,0,'2026-01-01',null,true,1);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3)
values ('00000000-0000-4000-8000-000000008612',0,null,2.5);

-- Five observations with identical consumption establish a real IQR baseline.
insert into public.meter_readings(project_id,customer_id,meter_id,reading_date,reading_value,
  previous_reading,consumption,status,reading_method)
select '00000000-0000-4000-8000-000000008604','00000000-0000-4000-8000-000000008610','00000000-0000-4000-8000-000000008611',timestamptz '2026-01-01 08:00Z' + n*interval '1 day',
  n*10,(n-1)*10,10,'recorded','manual'
from generate_series(1,5) n;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008606';
select is((public.mrx_capture_meter_reading(
  p_meter_id=>'00000000-0000-4000-8000-000000008611', p_reading_value=>150, p_reading_date=>'2026-01-08 08:00Z',
  p_image_url=>'086.jpg', p_ai_extracted_value=>150, p_ai_confidence=>95,
  p_ai_model=>'test', p_client_capture_id=>'00000000-0000-4000-8000-000000008613', p_detected_meter_number=>'BILL086'
)).quality_review_status,'pending','outlier waits for review');
reset role;
select ok((select anomaly_flag from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000008613'),
  'server detected anomalous consumption');
select is((select count(*) from public.invoices where project_id='00000000-0000-4000-8000-000000008604'),0::bigint,
  'neither INSERT nor pending MRX capture issued an invoice');
-- Keep the same target UUID for denied callers, regardless of RLS visibility.
select set_config('test086.reading',(select id::text from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000008613'),true);
select throws_ok($q$select private.mizan_issue_invoice_for_reading(current_setting('test086.reading')::uuid,null,null)$q$,
  '23514','READING_NOT_APPROVED','the direct issue path cannot invoice pending readings');

set local role authenticated;
select throws_ok($q$select public.mrx_review_meter_reading(current_setting('test086.reading')::uuid,'approved','review')$q$,
  '42501','REVIEW_FORBIDDEN','reader cannot approve');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008608';
select throws_ok($q$select public.mrx_review_meter_reading(current_setting('test086.reading')::uuid,'approved','review')$q$,
  '42501','REVIEW_FORBIDDEN','a manager from another project cannot approve');
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008607';
select is(private.mizan_can_write_project('00000000-0000-4000-8000-000000008604','meter_readings','update'),
  false,'a manager has no general meter reading write capability');
with changed as (
  update public.meter_readings set quality_review_status='approved'
  where id=current_setting('test086.reading')::uuid returning id
)
select is((select count(*) from changed),0::bigint,'RLS blocks direct approval by the manager');
select is((public.mrx_review_meter_reading(current_setting('test086.reading')::uuid,'approved','verified evidence')).quality_reviewed_by,
  '00000000-0000-4000-8000-000000008607'::uuid,'project manager can approve with attribution');
select throws_ok($q$select public.mrx_review_meter_reading(current_setting('test086.reading')::uuid,'confirmed','again')$q$,
  '55000','READING_NOT_PENDING','a final decision cannot be replayed');
reset role;
select is((select count(*) from public.invoices where source_reading_id=current_setting('test086.reading')::uuid),
  1::bigint,'approval issued exactly one source-bound invoice');
select is((select billing_period_end from public.invoices where source_reading_id=current_setting('test086.reading')::uuid),
  date '2026-01-08','billing uses the reading date, not the review date');

insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,reading_value,
  previous_reading,consumption,status,reading_method) values
 ('00000000-0000-4000-8000-000000008614','00000000-0000-4000-8000-000000008604','00000000-0000-4000-8000-000000008610','00000000-0000-4000-8000-000000008611','2026-01-09 08:00Z',350,150,200,'recorded','photo'),
 ('00000000-0000-4000-8000-000000008615','00000000-0000-4000-8000-000000008604','00000000-0000-4000-8000-000000008610','00000000-0000-4000-8000-000000008611','2026-01-10 08:00Z',550,350,200,'recorded','photo'),
 ('00000000-0000-4000-8000-000000008616','00000000-0000-4000-8000-000000008604','00000000-0000-4000-8000-000000008610','00000000-0000-4000-8000-000000008611','2026-01-11 08:00Z',750,550,200,'recorded','photo');
set local role authenticated;
select lives_ok($q$select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008614','confirmed','checked evidence')$q$,
  'the existing UI confirmation also triggers billing');
select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008615','rejected','invalid evidence') is not null;
select public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008616','waived','no charge') is not null;
reset role;
select is((select count(*) from public.invoices where source_reading_id='00000000-0000-4000-8000-000000008614'),1::bigint,
  'confirmed reading billed once');
select is((select count(*) from public.invoices where source_reading_id in ('00000000-0000-4000-8000-000000008615','00000000-0000-4000-8000-000000008616')),0::bigint,
  'rejection and waiver never dispatch billing');

update public.invoices set status='void' where source_reading_id='00000000-0000-4000-8000-000000008614';
select set_config('test086.invoice',(select id::text from public.invoices where source_reading_id='00000000-0000-4000-8000-000000008614'),true);
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008609';
select throws_ok($q$select public.mizan_record_payment(current_setting('test086.invoice')::uuid,1,'cash',null,null,'00000000-0000-4000-8000-000000008617')$q$,
  '23514','INVOICE_VOID','collector RPC rejects a void invoice');
reset role;
select throws_ok($q$insert into public.payments(project_id,invoice_id,customer_id,receipt_number,amount)
  values ('00000000-0000-4000-8000-000000008604',current_setting('test086.invoice')::uuid,'00000000-0000-4000-8000-000000008610','086-VOID',1)$q$,
  '23514','INVOICE_VOID','table trigger independently rejects a direct insert');
select is((select count(*) from public.payments where project_id='00000000-0000-4000-8000-000000008604'),0::bigint,
  'failed collection leaves no payment');
-- A legitimate pending receipt must not resurrect a subsequently voided invoice.
select set_config('test086.open_invoice',(select id::text from public.invoices
  where source_reading_id=current_setting('test086.reading')::uuid),true);
set local role authenticated;
select is((public.mizan_record_payment(current_setting('test086.open_invoice')::uuid,
  1,'cash',null,null,'00000000-0000-4000-8000-000000008618')).approval_status,
  'pending','an eligible invoice accepts a pending payment');
reset role;
select set_config('test086.payment',(select id::text from public.payments
  where client_payment_id='00000000-0000-4000-8000-000000008618'),true);
update public.invoices set status='void' where id=current_setting('test086.open_invoice')::uuid;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008607';
set local role authenticated;
select throws_ok($q$select public.mizan_review_payment(current_setting('test086.payment')::uuid,'approved')$q$,
  '23514','INVOICE_VOID','approval cannot resurrect a void invoice');
select is((public.mizan_review_payment(current_setting('test086.payment')::uuid,'rejected','invoice voided')).approval_status,
  'rejected','manager can still reject the receipt');
reset role;
select * from finish();
rollback;

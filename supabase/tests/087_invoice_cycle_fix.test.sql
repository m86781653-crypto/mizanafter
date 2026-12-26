begin;
select plan(4);

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('00000000-0000-4000-8000-000000008701','Central 087','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000008702','Tenant A','sub_tenant','active','00000000-0000-4000-8000-000000008701'),
 ('00000000-0000-4000-8000-000000008703','Tenant B','sub_tenant','active','00000000-0000-4000-8000-000000008701');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('00000000-0000-4000-8000-000000008704','Project A','00000000-0000-4000-8000-000000008702','active'), ('00000000-0000-4000-8000-000000008705','Project B','00000000-0000-4000-8000-000000008703','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data)
select id,'authenticated','authenticated',id::text||'@example.invalid','{}'
from unnest(array['00000000-0000-4000-8000-000000008706','00000000-0000-4000-8000-000000008707','00000000-0000-4000-8000-000000008708','00000000-0000-4000-8000-000000008709']::uuid[]) as u(id);
insert into public.profiles(id,email,full_name,role,tenant_id,project_id)
select id,id::text||'@example.invalid',name,role_name,tenant_id,project_id
from (values
 ('00000000-0000-4000-8000-000000008706'::uuid,'Reader','meter_reader','00000000-0000-4000-8000-000000008702'::uuid,'00000000-0000-4000-8000-000000008704'::uuid),
 ('00000000-0000-4000-8000-000000008707','Manager A','project_manager','00000000-0000-4000-8000-000000008702','00000000-0000-4000-8000-000000008704'),
 ('00000000-0000-4000-8000-000000008708','Manager B','project_manager','00000000-0000-4000-8000-000000008703','00000000-0000-4000-8000-000000008705'),
 ('00000000-0000-4000-8000-000000008709','Collector','collection_officer','00000000-0000-4000-8000-000000008702','00000000-0000-4000-8000-000000008704')
) as p(id,name,role_name,tenant_id,project_id);

insert into public.customers(id,project_id,name_ar,connection_date,household_members)
values ('00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008704','Customer 087','2025-01-01',1);
insert into public.meters(id,project_id,customer_id,serial_number,installation_date)
values ('00000000-0000-4000-8000-000000008711','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','BILL087','2025-01-01');
insert into public.tariffs(id,project_id,name_ar,customer_type,reference_period_days,fixed_fee,
  base_price_per_m3,effective_from,effective_to,is_active,version)
values ('00000000-0000-4000-8000-000000008712','00000000-0000-4000-8000-000000008704','Rate 087','residential',30,17,0,'2025-01-01',null,true,1);
insert into public.tariff_tiers(tariff_id,from_m3,to_m3,price_per_m3)
values ('00000000-0000-4000-8000-000000008712',0,null,2.5);

-- Pending close, historical receivables, ledger parity and capture continuity.
-- Synthetic invoice events intentionally differ from the clock of this test.
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,
  reading_value,previous_reading,consumption,status,reading_method) values
 ('00000000-0000-4000-8000-000000008713','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','2025-01-05 08:00Z',10,0,10,'recorded','manual'),
 ('00000000-0000-4000-8000-000000008714','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','2025-01-10 08:00Z',20,10,10,'recorded','manual'),
 ('00000000-0000-4000-8000-000000008715','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','2025-01-20 08:00Z',30,20,10,'recorded','manual'),
 ('00000000-0000-4000-8000-000000008716','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','2025-01-31 20:59:59Z',40,30,10,'recorded','photo');

insert into public.invoices(id,project_id,customer_id,meter_id,source_reading_id,
  invoice_number,billing_period_start,billing_period_end,created_at,issue_date,
  current_reading,previous_balance,total_amount,grand_total,amount_paid,balance,status)
values
 ('00000000-0000-4000-8000-000000008721','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','00000000-0000-4000-8000-000000008713','A-1','2025-01-01','2025-01-05',
  '2025-01-05 08:00Z','2025-01-05 08:00Z',10,0,100,100,50,50,'partial'),
 ('00000000-0000-4000-8000-000000008722','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','00000000-0000-4000-8000-000000008714','A-2','2025-01-05','2025-01-10',
  '2025-01-10 08:00Z','2025-01-10 08:00Z',20,100,40,140,0,140,'unpaid'),
 ('00000000-0000-4000-8000-000000008723','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','00000000-0000-4000-8000-000000008715','A-3','2025-01-10','2025-01-20',
  '2025-01-31 21:00Z','2025-01-31 21:00Z',30,140,40,180,0,180,'unpaid');

-- Both receipts hit the oldest invoice. Only 20 was approved before midnight Aden.
insert into public.payments(project_id,customer_id,invoice_id,receipt_number,amount,
  payment_date,approval_status,approved_at,recorded_by,approved_by) values
 ('00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008721','087-P1',20,'2025-01-22 08:00Z','approved','2025-01-22 09:00Z','00000000-0000-4000-8000-000000008709','00000000-0000-4000-8000-000000008707'),
 ('00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008721','087-P2',30,'2025-01-31 20:30Z','approved','2025-01-31 21:00Z','00000000-0000-4000-8000-000000008709','00000000-0000-4000-8000-000000008707');

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008707';
select throws_ok($q$select public.mizan_close_project_period('00000000-0000-4000-8000-000000008704','2025-01-01','2025-02-01')$q$,
  '42501','UNRESOLVED_METER_READINGS','01: reject close before freezing an unresolved reading');

do $review$
begin
  perform public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008716','approved','verified evidence');
end;
$review$;
reset role;
select ok(exists (
  select 1 from public.invoices i where i.source_reading_id='00000000-0000-4000-8000-000000008716'
    and i.billing_period_end = date '2025-01-31'
    and i.previous_balance = 120 and i.grand_total = 120 + i.total_amount
    and i.calculation_snapshot->>'arrears_as_of' = '2025-01-31'
    and i.created_at >= timestamptz '2025-01-31 21:00Z'
), '02: late review uses 100 + 40 - 20 and excludes February issue and approval events');

-- Pending on the exclusive end boundary cannot block January.
insert into public.meter_readings(id,project_id,customer_id,meter_id,reading_date,
  reading_value,previous_reading,consumption,status,reading_method)
values ('00000000-0000-4000-8000-000000008724','00000000-0000-4000-8000-000000008704','00000000-0000-4000-8000-000000008710','00000000-0000-4000-8000-000000008711','2025-01-31 21:00Z',1000,40,960,'recorded','photo');
set local role authenticated;
select set_config('test087.closed',
  public.mizan_close_project_period('00000000-0000-4000-8000-000000008704','2025-01-01','2025-02-01')::text,true);
reset role;
with snapshot as (select current_setting('test087.closed')::jsonb as doc)
select ok(exists (
  select 1 from snapshot s
  cross join private.mizan_current_receivables('00000000-0000-4000-8000-000000008704') r
  join public.invoices i on i.customer_id=r.customer_id and i.source_reading_id='00000000-0000-4000-8000-000000008716'
  where r.customer_id='00000000-0000-4000-8000-000000008710' and r.balance = 130 + i.total_amount and r.balance <> i.balance
    and (s.doc #>> '{closing_result,outstanding_amount}')::numeric = r.balance
    and jsonb_array_length(s.doc #> '{carry_forward,receivables}') = 1
    and (s.doc #>> '{carry_forward,receivables,0,balance}')::numeric = r.balance
    and (s.doc #>> '{carry_forward,receivables,0,customer_id}')::uuid = r.customer_id
    and (s.doc #>> '{carry_forward,receivables,0,source_invoice_id}')::uuid = i.id
), '04: closing total and carry-forward use the live ledger even when the newest invoice differs');

-- Local synthetic signed evidence; no legacy grant and no real user data.
select case when exists (select from vault.decrypted_secrets where name='mizan_subscriber_evidence_hmac')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_subscriber_evidence_hmac') is not null end as receipt_key \gset
select case when exists (select from vault.decrypted_secrets where name='mizan_meter_identity_fixture')
 then true else vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mizan_meter_identity_fixture') is not null end as identity_key \gset
insert into storage.objects(id,bucket_id,name,owner_id)
select '00000000-0000-4000-8000-000000008750','meter-readings',m.project_id||'/'||m.id||'/00000000-0000-4000-8000-000000008725.png','00000000-0000-4000-8000-000000008706'
from public.meters m where m.id='00000000-0000-4000-8000-000000008711';
with envelope as (
 select jsonb_build_object('version',2,'kind','subscriber','key_id','fixture',
  'issued_at',floor(extract(epoch from clock_timestamp())),'actor_id','00000000-0000-4000-8000-000000008706',
  'object_id','00000000-0000-4000-8000-000000008750','evidence_sha256',encode(extensions.digest('test087-synthetic-fixture','sha256'),'hex'),
  'serial','BILL087','observed_reading','50','capture',jsonb_build_object('capture_id','00000000-0000-4000-8000-000000008725',
  'project_id',m.project_id,'meter_id',m.id,'customer_id',c.id,
  'meter_revision',m.subscriber_capture_revision,'customer_revision',c.subscriber_capture_revision,
  'extension','png','reading_value',50,'reading_date','2025-02-02 08:00Z','reading_method','photo',
  'ai_extracted_value',50,'ai_confidence',95,'ai_model','test','detected_serial','BILL087'))::text as body
 from public.meters m join public.customers c on c.id=m.customer_id where m.id='00000000-0000-4000-8000-000000008711'
)
select set_config('test087.body',body,true) is not null,set_config('test087.mac',encode(extensions.hmac(
 convert_to('mizan-meter-identity-v2|'||body,'UTF8'),decode(v.decrypted_secret,'hex'),'sha256'),'hex'),true) is not null
from envelope cross join vault.decrypted_secrets v where v.name='mizan_meter_identity_fixture';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008706';
do $capture$
begin
  if public.mizan_accept_verified_subscriber_capture(current_setting('test087.body'),current_setting('test087.mac'))->>'status' IS DISTINCT FROM 'accepted' then
    raise exception 'VERIFIED_CAPTURE_NOT_ACCEPTED';
  end if;
end;
$capture$;
-- The newer accepted reading already covers the skipped interval. Even a
-- manager cannot charge it again by approving the superseded reading.
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000008707';
do $overlap$
begin
  perform public.mrx_review_meter_reading('00000000-0000-4000-8000-000000008724','confirmed','late review');
  raise exception 'duplicate interval was accepted';
exception when check_violation then
  if sqlerrm <> 'READING_INTERVAL_ALREADY_BILLED' then raise; end if;
end;
$overlap$;
reset role;
select ok(exists (
  select 1 from public.meter_readings r
  join public.invoices i on i.source_reading_id=r.id
  join public.meter_readings pending on pending.id='00000000-0000-4000-8000-000000008724' and pending.quality_review_status='pending'
  where r.client_capture_id='00000000-0000-4000-8000-000000008725' and r.previous_reading=40 and r.consumption=10
    and i.previous_reading=40 and i.billing_period_start=date '2025-01-31'
), '03: pending 1000 cannot replace accepted 40 for quantity or billing days');

select * from finish();
rollback;

begin;
select plan(8);

select ok(
  to_regprocedure('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)') is not null,
  'governed six-argument payment RPC exists'
);

select ok(
  (select pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
    like '%PAYMENT_IDEMPOTENCY_KEY_REUSED%'),
  'idempotency key reuse with a different payment payload is rejected'
);

select is(
  (
    length(pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure))
    - length(replace(pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure),
      'PAYMENT_IDEMPOTENCY_KEY_REUSED',''))
  ) / length('PAYMENT_IDEMPOTENCY_KEY_REUSED'),
  2,
  'normal replay and concurrent unique-violation recovery both validate the key payload'
);

select ok(
  (select pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
    like '%pay.invoice_id is distinct from inv.id%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.project_id is distinct from inv.project_id%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.recorded_by is distinct from (select auth.uid())%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.amount is distinct from p_amount%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.payment_method is distinct from coalesce(nullif(p_payment_method,%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.reference_number is distinct from p_reference_number%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.notes is distinct from p_notes%'),
  'idempotency replay validates invoice, project, actor and every stored request field'
);

select is(
  (
    length(pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure))
    - length(replace(pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure),
      'PAYMENT_REFERENCE_REUSED',''))
  ) / length('PAYMENT_REFERENCE_REUSED'),
  2,
  'normal and concurrent reference-number replays reject mismatched payment payloads'
);

select ok(
  (select pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
    like '%pay.invoice_id is distinct from inv.id%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.recorded_by is distinct from (select auth.uid())%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.amount is distinct from p_amount%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.payment_method is distinct from coalesce(nullif(p_payment_method,%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%pay.notes is distinct from p_notes%'
    and pg_get_functiondef('public.mizan_record_payment(uuid,numeric,text,text,text,uuid)'::regprocedure)
      like '%PAYMENT_REFERENCE_REUSED%'),
  'reference-number replay validates invoice, actor, amount, method and notes'
);

select is(
  has_function_privilege('authenticated','public.mizan_record_payment(uuid,numeric,text,text,text,uuid)','EXECUTE'),
  true,
  'authenticated retains access to the governed payment RPC'
);


select lives_ok($behavior$
do $test$
declare
  v_main_tenant uuid := '00000000-0000-4000-8000-000000000591';
  v_sub_tenant uuid := '00000000-0000-4000-8000-000000000592';
  v_project uuid := '00000000-0000-4000-8000-000000000593';
  v_customer uuid := '00000000-0000-4000-8000-000000000594';
  v_meter uuid := '00000000-0000-4000-8000-000000000603';
  v_reading_a uuid := '00000000-0000-4000-8000-000000000604';
  v_reading_b uuid := '00000000-0000-4000-8000-000000000605';
  v_invoice_a uuid := '00000000-0000-4000-8000-000000000595';
  v_invoice_b uuid := '00000000-0000-4000-8000-000000000596';
  v_user_a uuid := '00000000-0000-4000-8000-000000000597';
  v_user_b uuid := '00000000-0000-4000-8000-000000000598';
  v_key_a uuid := '00000000-0000-4000-8000-000000000599';
  v_key_b uuid := '00000000-0000-4000-8000-000000000600';
  v_key_c uuid := '00000000-0000-4000-8000-000000000601';
  v_key_d uuid := '00000000-0000-4000-8000-000000000602';
  v_first public.payments%rowtype;
  v_replay public.payments%rowtype;
  v_count integer;
begin
  insert into public.tenants(id,name_ar,name_en,tenant_type,status,parent_tenant_id)
  values
    (v_main_tenant,'Payment Idempotency Test Main','Payment Idempotency Test Main','main_tenant','active',null),
    (v_sub_tenant,'Payment Idempotency Test Child','Payment Idempotency Test Child','sub_tenant','active',v_main_tenant);

  insert into public.projects(id,name_ar,name_en,status,tenant_id)
  values(v_project,'Payment Idempotency Test Project','Payment Idempotency Test Project','active',v_sub_tenant);

  insert into public.customers(id,project_id,customer_number,name_ar)
  values(v_customer,v_project,'IDEMP-TEST-001','Payment Idempotency Test Customer');

  insert into public.meters(id,project_id,customer_id,meter_number,serial_number)
  values(v_meter,v_project,v_customer,'IDEMP-METER-001','IDEMP-SERIAL-001');

  insert into public.meter_readings(
    id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,reading_date,status
  ) values
    (v_reading_a,v_meter,v_project,v_customer,10,0,10,'2026-01-31 12:00:00+00','pending'),
    (v_reading_b,v_meter,v_project,v_customer,20,10,10,'2026-02-28 12:00:00+00','pending');

  insert into public.invoices(
    id,project_id,customer_id,meter_id,invoice_number,billing_period_start,billing_period_end,
    previous_reading,current_reading,grand_total,amount_paid,balance,status
  ) values
    (v_invoice_a,v_project,v_customer,v_meter,'IDEMP-TEST-A','2026-01-01','2026-01-31',0,10,100,0,100,'unpaid'),
    (v_invoice_b,v_project,v_customer,v_meter,'IDEMP-TEST-B','2026-02-01','2026-02-28',10,20,100,0,100,'unpaid');

  insert into auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
  values
    (v_user_a,'authenticated','authenticated','payment-idem-a@test.invalid',now(),now(),now(),'{}'::jsonb),
    (v_user_b,'authenticated','authenticated','payment-idem-b@test.invalid',now(),now(),now(),'{}'::jsonb);

  insert into public.profiles(id,email,full_name,role,must_change_password,tenant_id,project_id)
  values
    (v_user_a,'payment-idem-a@test.invalid','Payment Idempotency Collector A','collection_officer',true,v_sub_tenant,v_project),
    (v_user_b,'payment-idem-b@test.invalid','Payment Idempotency Collector B','collector',true,v_sub_tenant,v_project);

  perform set_config('request.jwt.claim.sub',v_user_a::text,true);

  v_first := public.mizan_record_payment(v_invoice_a,10,'cash',null,'payload A',v_key_a);
  v_replay := public.mizan_record_payment(v_invoice_a,10,'cash',null,'payload A',v_key_a);
  if v_first.id is distinct from v_replay.id then
    raise exception 'TEST_FAILED: same idempotency key did not return the same payment';
  end if;

  select count(*) into v_count from public.payments where client_payment_id=v_key_a;
  if v_count <> 1 then
    raise exception 'TEST_FAILED: same-key replay created % rows',v_count;
  end if;

  begin
    perform public.mizan_record_payment(v_invoice_a,11,'cash',null,'payload A',v_key_a);
    raise exception 'TEST_FAILED: mismatched amount was accepted for an existing idempotency key';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_a,10,'bank_transfer',null,'payload A',v_key_a);
    raise exception 'TEST_FAILED: mismatched payment method was accepted for an existing idempotency key';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_a,10,'cash','DIFFERENT-REF','payload A',v_key_a);
    raise exception 'TEST_FAILED: mismatched reference number was accepted for an existing idempotency key';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_a,10,'cash',null,'different notes',v_key_a);
    raise exception 'TEST_FAILED: mismatched notes were accepted for an existing idempotency key';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_b,10,'cash',null,'payload A',v_key_a);
    raise exception 'TEST_FAILED: cross-invoice idempotency key reuse was accepted';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub',v_user_b::text,true);
  begin
    perform public.mizan_record_payment(v_invoice_a,10,'cash',null,'payload A',v_key_a);
    raise exception 'TEST_FAILED: cross-actor idempotency key reuse was accepted';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_IDEMPOTENCY_KEY_REUSED' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub',v_user_a::text,true);
  v_first := public.mizan_record_payment(v_invoice_a,5,'cash','IDEMP-REF-001','reference payload',v_key_b);
  v_replay := public.mizan_record_payment(v_invoice_a,5,'cash','IDEMP-REF-001','reference payload',v_key_c);
  if v_first.id is distinct from v_replay.id then
    raise exception 'TEST_FAILED: matching reference replay did not return the original payment';
  end if;

  begin
    perform public.mizan_record_payment(v_invoice_a,6,'cash','IDEMP-REF-001','reference payload',v_key_d);
    raise exception 'TEST_FAILED: mismatched amount was accepted for an existing reference number';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_REFERENCE_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_a,5,'bank_transfer','IDEMP-REF-001','reference payload',v_key_d);
    raise exception 'TEST_FAILED: mismatched payment method was accepted for an existing reference number';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_REFERENCE_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_a,5,'cash','IDEMP-REF-001','different reference notes',v_key_d);
    raise exception 'TEST_FAILED: mismatched notes were accepted for an existing reference number';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_REFERENCE_REUSED' then raise; end if;
  end;

  begin
    perform public.mizan_record_payment(v_invoice_b,5,'cash','IDEMP-REF-001','reference payload',v_key_d);
    raise exception 'TEST_FAILED: cross-invoice reference reuse was accepted';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_REFERENCE_REUSED' then raise; end if;
  end;

  perform set_config('request.jwt.claim.sub',v_user_b::text,true);
  begin
    perform public.mizan_record_payment(v_invoice_a,5,'cash','IDEMP-REF-001','reference payload',v_key_d);
    raise exception 'TEST_FAILED: cross-actor reference reuse was accepted';
  exception when sqlstate '22023' then
    if sqlerrm <> 'PAYMENT_REFERENCE_REUSED' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub',v_user_a::text,true);

  select count(*) into v_count from public.payments where project_id=v_project;
  if v_count <> 2 then
    raise exception 'TEST_FAILED: expected exactly two persisted payment rows, found %',v_count;
  end if;
end
$test$;
$behavior$, 'payment replay behavior is idempotent and rejects cross-invoice, cross-actor, and payload mismatches');

select * from finish();
rollback;

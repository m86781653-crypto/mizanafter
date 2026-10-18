-- Behavioral regression test for the real MRX RPC on a clean local Supabase database.
-- The fixture represents a capture and its invoice that committed before the client lost
-- the RPC acknowledgement; the meter is then deactivated before the client retries.
begin;
select plan(3);

insert into public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id)
values
 ('00000000-0000-4000-8000-000000000501','MRX Retry Main A','MRX Retry Main A','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000502','MRX Retry Sub A','MRX Retry Sub A','sub_tenant','active','00000000-0000-4000-8000-000000000501'),
 ('00000000-0000-4000-8000-000000000503','MRX Retry Main B','MRX Retry Main B','main_tenant','active',null),
 ('00000000-0000-4000-8000-000000000504','MRX Retry Sub B','MRX Retry Sub B','sub_tenant','active','00000000-0000-4000-8000-000000000503');

insert into public.projects (id,name_ar,tenant_id,status)
values ('00000000-0000-4000-8000-000000000511','MRX Retry Project','00000000-0000-4000-8000-000000000502','active');

insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values
 ('00000000-0000-4000-8000-000000000521','authenticated','authenticated','mrx-retry-owner@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000522','authenticated','authenticated','mrx-retry-other@test.invalid',now(),now(),now(),'{}'::jsonb);

insert into public.profiles (id,email,full_name,role,must_change_password,tenant_id)
values
 ('00000000-0000-4000-8000-000000000521','mrx-retry-owner@test.invalid','MRX Retry Owner','project_manager',false,'00000000-0000-4000-8000-000000000502'),
 ('00000000-0000-4000-8000-000000000522','mrx-retry-other@test.invalid','MRX Retry Other','project_manager',false,'00000000-0000-4000-8000-000000000504');

insert into public.customers (
  id,project_id,customer_number,name_ar,customer_type,status,connection_date,household_members
)
values (
 '00000000-0000-4000-8000-000000000531',
 '00000000-0000-4000-8000-000000000511',
 'MRX-C-531','MRX Retry Customer','residential','active','2026-01-01',4
);

insert into public.meters (
  id,project_id,customer_id,meter_number,serial_number,meter_type,status,installation_date,last_reading
)
values (
 '00000000-0000-4000-8000-000000000541',
 '00000000-0000-4000-8000-000000000511',
 '00000000-0000-4000-8000-000000000531',
 'MRX-M-541','SERIAL-MRX-541','mechanical','active','2026-01-01',100
);

insert into public.meter_readings (
  id,meter_id,project_id,customer_id,reading_value,previous_reading,consumption,
  reading_date,reading_method,image_url,ai_extracted_value,ai_confidence,ai_model,
  ai_detected_meter_number,status,sync_status,client_capture_id
)
values (
 '00000000-0000-4000-8000-000000000551',
 '00000000-0000-4000-8000-000000000541',
 '00000000-0000-4000-8000-000000000511',
 '00000000-0000-4000-8000-000000000531',
 123,100,23,'2026-10-18T10:00:00Z','photo',
 '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
 123,99,'mrx-retry-test','SERIAL-MRX-541','recorded','synced',
 '00000000-0000-4000-8000-000000000552'
);

-- Represents the invoice atomically committed with the original capture.
insert into public.invoices (
  project_id,customer_id,meter_id,invoice_number,billing_period_start,billing_period_end,
  previous_reading,current_reading,consumption_m3,fixed_fee,consumption_fee,total_amount,
  grand_total,amount_paid,balance,status
)
values (
 '00000000-0000-4000-8000-000000000511',
 '00000000-0000-4000-8000-000000000531',
 '00000000-0000-4000-8000-000000000541',
 'MRX-RETRY-INV-551','2026-01-01','2026-10-18',
 100,123,23,0,23,23,23,0,23,'unpaid'
);

update public.meters
set status='inactive'
where id='00000000-0000-4000-8000-000000000541';

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000521',true);

select is(
  (
    public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000541',
      123,
      '2026-10-18T10:00:00Z',
      'photo',
      '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
      null,null,null,123,99,'mrx-retry-test',null,
      '00000000-0000-4000-8000-000000000552',
      'SERIAL-MRX-541'
    )
  ).id,
  '00000000-0000-4000-8000-000000000551'::uuid,
  'authorized retry returns the committed capture after meter deactivation'
);

select is(
  (select count(*)::integer from public.invoices where source_reading_id='00000000-0000-4000-8000-000000000551'),
  1,
  'retry does not issue a second invoice for the committed capture'
);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000522',true);

do $$
declare
  v_rejected boolean := false;
begin
  begin
    perform public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000541',
      123,
      '2026-10-18T10:00:00Z',
      'photo',
      '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
      null,null,null,123,99,'mrx-retry-test',null,
      '00000000-0000-4000-8000-000000000552',
      'SERIAL-MRX-541'
    );
  exception when others then
    if sqlerrm = 'METER_CAPTURE_FORBIDDEN' then
      v_rejected := true;
    else
      raise;
    end if;
  end;
  if not v_rejected then
    raise exception 'UNAUTHORIZED_EXISTING_CAPTURE_RETRY_WAS_NOT_REJECTED';
  end if;
end $$;

select ok(true, 'current project-write authorization is checked before returning an existing capture');

select * from finish();
rollback;

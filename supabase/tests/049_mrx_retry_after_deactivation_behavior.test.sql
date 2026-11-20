-- Behavioral regression test against the real MRX RPC on a clean local Supabase database.
-- The first call must atomically record one reading and issue one invoice. The meter is then
-- deactivated before retrying the same client capture ID, simulating a lost RPC acknowledgement.
begin;
select plan(9);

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
 ('00000000-0000-4000-8000-000000000521','mrx-retry-owner@test.invalid','MRX Retry Owner','meter_reader',false,'00000000-0000-4000-8000-000000000502'),
 ('00000000-0000-4000-8000-000000000522','mrx-retry-other@test.invalid','MRX Retry Other','meter_reader',false,'00000000-0000-4000-8000-000000000504');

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

insert into public.tariffs (
  id,project_id,name_ar,customer_type,fixed_fee,effective_from,effective_to,is_active,version,
  reference_period_days,base_liters_per_person_per_day,base_price_per_m3
)
values (
 '00000000-0000-4000-8000-000000000561',
 '00000000-0000-4000-8000-000000000511',
 'MRX Retry Test Tariff','residential',0,'2026-01-01',null,true,1,30,50,0
);

insert into public.tariff_tiers (id,tariff_id,from_m3,to_m3,price_per_m3)
values (
 '00000000-0000-4000-8000-000000000562',
 '00000000-0000-4000-8000-000000000561',0,null,1
);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000521',true);

select is(private.mizan_user_role(), 'meter_reader'::text,
  'authorized reading capture uses the governed meter-reader role');

select is(private.mizan_has_permission('meter.capture'), true,
  'the authorized meter reader has the meter capture permission');

select is(private.mizan_can_write_project(
  '00000000-0000-4000-8000-000000000511','meter_readings','insert'
), true, 'the meter reader may write readings to the active project in their tenant');

select is(
  (
    public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000541',
      123,
      '00000000-0000-4000-8000-000000000521',
      '2026-10-18T10:00:00Z',
      'photo',
      '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
      null,null,null,123,99,'mrx-retry-test',null,
      '00000000-0000-4000-8000-000000000552',
      'SERIAL-MRX-541'
    )
  ).client_capture_id,
  '00000000-0000-4000-8000-000000000552'::uuid,
  'initial authenticated MRX capture records the stable client ID'
);

select is(
  (select captured_by_user_id from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000000552'),
  '00000000-0000-4000-8000-000000000521'::uuid,
  'server persists the authenticated creator on the meter reading'
);

select is(
  (
    select count(*)::integer
    from public.invoices
    where source_reading_id = (
      select id from public.meter_readings
      where client_capture_id='00000000-0000-4000-8000-000000000552'
    )
  ),
  1,
  'initial MRX capture atomically issues exactly one source-bound invoice'
);

update public.meters
set status='inactive'
where id='00000000-0000-4000-8000-000000000541';

select is(
  (
    public.mrx_capture_meter_reading(
      '00000000-0000-4000-8000-000000000541',
      123,
      '00000000-0000-4000-8000-000000000521',
      '2026-10-18T10:00:00Z',
      'photo',
      '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
      null,null,null,123,99,'mrx-retry-test',null,
      '00000000-0000-4000-8000-000000000552',
      'SERIAL-MRX-541'
    )
  ).id,
  (
    select id from public.meter_readings
    where client_capture_id='00000000-0000-4000-8000-000000000552'
  ),
  'authorized retry returns the same committed reading after meter deactivation'
);

select is(
  (
    select count(*)::integer
    from public.invoices
    where source_reading_id = (
      select id from public.meter_readings
      where client_capture_id='00000000-0000-4000-8000-000000000552'
    )
  ),
  1,
  'retry after deactivation does not issue a duplicate invoice'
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
      '00000000-0000-4000-8000-000000000521',
      '2026-10-18T10:00:00Z',
      'photo',
      '00000000-0000-4000-8000-000000000511/00000000-0000-4000-8000-000000000541/00000000-0000-4000-8000-000000000552.jpg',
      null,null,null,123,99,'mrx-retry-test',null,
      '00000000-0000-4000-8000-000000000552',
      'SERIAL-MRX-541'
    );
  exception when others then
    if sqlerrm = 'CAPTURE_CREATOR_MISMATCH' then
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

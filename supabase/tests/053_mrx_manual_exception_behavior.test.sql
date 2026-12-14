-- Verify the OCR-unavailable manual exception path against the real MRX RPC.
-- The authorized exception role must preserve human reason/evidence, audit the decision,
-- and issue exactly one invoice; ordinary meter readers must not bypass exception authority.
begin;
select plan(15);

insert into public.tenants (id,name_ar,name_en,tenant_type,status,parent_tenant_id,timezone)
values
 ('00000000-0000-4000-8000-000000000601','MRX Manual Main','MRX Manual Main','main_tenant','active',null,'Asia/Aden'),
 ('00000000-0000-4000-8000-000000000602','MRX Manual Sub','MRX Manual Sub','sub_tenant','active','00000000-0000-4000-8000-000000000601','America/Los_Angeles');

insert into public.projects (id,name_ar,tenant_id,status)
values ('00000000-0000-4000-8000-000000000611','MRX Manual Project','00000000-0000-4000-8000-000000000602','active');

insert into auth.users (id,aud,role,email,email_confirmed_at,created_at,updated_at,raw_user_meta_data)
values
 ('00000000-0000-4000-8000-000000000621','authenticated','authenticated','mrx-manual-authorized@test.invalid',now(),now(),now(),'{}'::jsonb),
 ('00000000-0000-4000-8000-000000000622','authenticated','authenticated','mrx-manual-reader@test.invalid',now(),now(),now(),'{}'::jsonb);

-- WP-SEC-01 requires explicit project membership for local actors.
insert into public.profiles (id,email,full_name,role,must_change_password,tenant_id,project_id)
values
 ('00000000-0000-4000-8000-000000000621','mrx-manual-authorized@test.invalid','MRX Manual Exception Officer','operations_officer',false,'00000000-0000-4000-8000-000000000602','00000000-0000-4000-8000-000000000611'),
 ('00000000-0000-4000-8000-000000000622','mrx-manual-reader@test.invalid','MRX Manual Reader','meter_reader',false,'00000000-0000-4000-8000-000000000602','00000000-0000-4000-8000-000000000611');

insert into public.customers (
 id,project_id,customer_number,name_ar,customer_type,status,connection_date,household_members
) values (
 '00000000-0000-4000-8000-000000000631',
 '00000000-0000-4000-8000-000000000611',
 'MRX-MC-631','MRX Manual Customer','residential','active','2026-01-01',4
);

insert into public.meters (
 id,project_id,customer_id,meter_number,serial_number,meter_type,status,installation_date,last_reading
) values (
 '00000000-0000-4000-8000-000000000641',
 '00000000-0000-4000-8000-000000000611',
 '00000000-0000-4000-8000-000000000631',
 'MRX-MM-641','SERIAL-MRX-MM-641','mechanical','active','2026-01-01',100
);

insert into public.tariffs (
 id,project_id,name_ar,customer_type,fixed_fee,effective_from,effective_to,is_active,version,
 reference_period_days,base_liters_per_person_per_day,base_price_per_m3
) values (
 '00000000-0000-4000-8000-000000000651',
 '00000000-0000-4000-8000-000000000611',
 'MRX Manual Test Tariff','residential',0,'2026-01-01',null,true,1,30,50,0
);

insert into public.tariff_tiers (id,tariff_id,from_m3,to_m3,price_per_m3)
values ('00000000-0000-4000-8000-000000000652','00000000-0000-4000-8000-000000000651',0,null,1);

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);

select is(private.mizan_user_role(),'operations_officer'::text,
 'authorized manual exception uses the operations officer role');
select is(private.mizan_has_permission('meter.capture'),true,
 'manual exception operator also has meter capture authority');
select is(private.mizan_has_permission('meter.exception'),true,
 'manual exception operator has explicit exception authority');
select is(private.mizan_can_write_project(
 '00000000-0000-4000-8000-000000000611','meter_readings','insert'
),true,'manual exception operator can write to the authorized project');

select is((
 public.mrx_capture_meter_reading(
  '00000000-0000-4000-8000-000000000641',123,'2026-10-19T06:30:00Z',
  'manual_exception',
  '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/00000000-0000-4000-8000-000000000661.jpg',
  null,null,null,null,null,null,
  'OCR unavailable; operator visually verified meter serial and display.',
  '00000000-0000-4000-8000-000000000661',
  null
 )
).client_capture_id,'00000000-0000-4000-8000-000000000661'::uuid,
 'authorized manual exception records the stable capture ID');

select is(
 (select business_date from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000000661'),
 '2026-10-18'::date,
 'MRX uses the configured America/Los_Angeles business date instead of the Asia/Aden date'
);

select is(
 (select billing_period_end from public.invoices where source_reading_id=(select id from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000000661')),
 '2026-10-18'::date,
 'invoice period end follows the same configured tenant business date'
);

select ok(exists(
 select 1 from public.meter_readings
 where client_capture_id='00000000-0000-4000-8000-000000000661'
   and reading_method='manual_exception'
   and ai_extracted_value is null and ai_confidence is null and ai_model is null
   and image_url='00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/00000000-0000-4000-8000-000000000661.jpg'
   and notes='OCR unavailable; operator visually verified meter serial and display.'
),'manual capture retains photo and human reason without fabricated OCR metadata');

select is((select count(*)::integer from public.invoices
 where source_reading_id=(select id from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000000661')),
 1,'manual exception issues exactly one invoice tied to the recorded reading');

select ok(exists(
 select 1 from public.audit_logs
 where record_id=(select id from public.meter_readings where client_capture_id='00000000-0000-4000-8000-000000000661')
   and action='MRX_CAPTURE'
   and reason='OCR unavailable; operator visually verified meter serial and display.'
),'manual exception audit record preserves the documented reason');

select is((select last_reading from public.meters where id='00000000-0000-4000-8000-000000000641'),
 123::numeric,'successful manual exception advances the meter baseline');

do $$
declare v_rejected boolean := false;
begin
 begin
  perform public.mrx_capture_meter_reading(
   '00000000-0000-4000-8000-000000000641',124,'2026-10-20T11:00:00Z',
   'manual_exception',null,null,null,null,null,null,null,
   'Evidence must not be omitted.','00000000-0000-4000-8000-000000000662',null
  );
 exception when others then
  if sqlerrm='EXCEPTION_EVIDENCE_REQUIRED' then v_rejected:=true; else raise; end if;
 end;
 if not v_rejected then raise exception 'MANUAL_EXCEPTION_WITHOUT_EVIDENCE_ACCEPTED'; end if;
end $$;

select ok(true,'server rejects manual exception captures without a photo evidence path');

do $$
declare v_rejected boolean := false;
begin
 begin
  perform public.mrx_capture_meter_reading(
   '00000000-0000-4000-8000-000000000641',125,'2026-10-20T12:00:00Z',
   'manual_exception',
   '00000000-0000-4000-8000-000000000602/00000000-0000-4000-8000-000000000641/00000000-0000-4000-8000-000000000664.jpg',
   null,null,null,125,99,'unverified-model',
   'Manual exception cannot carry invented OCR metadata.',
   '00000000-0000-4000-8000-000000000664','SERIAL-MRX-MM-641'
  );
 exception when others then
  if sqlerrm='MANUAL_EXCEPTION_OCR_METADATA_FORBIDDEN' then v_rejected:=true; else raise; end if;
 end;
 if not v_rejected then raise exception 'MANUAL_EXCEPTION_ACCEPTED_UNVERIFIED_OCR_METADATA'; end if;
end $$;

select ok(true,'server rejects fabricated OCR metadata on manual exception captures');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000622',true);

do $$
declare v_rejected boolean := false;
begin
 begin
  perform public.mrx_capture_meter_reading(
   '00000000-0000-4000-8000-000000000641',124,'2026-10-20T10:00:00Z',
   'manual_exception',null,null,null,null,null,null,null,
   'Reader cannot approve exception','00000000-0000-4000-8000-000000000662',null
  );
 exception when others then
  if sqlerrm='METER_EXCEPTION_FORBIDDEN' then v_rejected:=true; else raise; end if;
 end;
 if not v_rejected then raise exception 'METER_READER_BYPASSED_EXCEPTION_AUTHORITY'; end if;
end $$;

select ok(true,'ordinary meter reader cannot submit a manual exception without meter.exception');

select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000621',true);

do $$
declare v_rejected boolean := false;
begin
 begin
  perform public.mrx_capture_meter_reading(
   '00000000-0000-4000-8000-000000000641',90,'2026-10-21T11:00:00Z',
   'manual_exception',null,null,null,null,null,null,null,
   'Lower reading requires an approved reset or rollover procedure.',
   '00000000-0000-4000-8000-000000000663',null
  );
 exception when others then
  if sqlerrm='READING_DECREASE_REQUIRES_EXCEPTION' then v_rejected:=true; else raise; end if;
 end;
 if not v_rejected then raise exception 'LOWER_READING_BYPASSED_UNGOVERNED_CONFLICT_POLICY'; end if;
end $$;

select ok(true,'manual exception does not bypass the unresolved decreasing-reading business rule');

select * from finish();
rollback;

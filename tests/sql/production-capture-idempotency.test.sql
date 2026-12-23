-- Run only on a fresh local disposable database named mizan_cm_prod_* with the
-- prerequisite schema, pgTAP, and dblink in extensions already available.
-- Opt in with SET mizan.cm_prod_disposable = 'on' on the coordinator connection.
-- The local socket must allow trusted connections for the test administrator.
-- Dispose of the database afterwards. Seed rows are committed so workers can
-- see them. No historical migration replay or external Storage access is needed.
begin;

do $guard$
begin
  if left(current_database(), 14) <> 'mizan_cm_prod_'
     or current_setting('mizan.cm_prod_disposable', true) is distinct from 'on'
     or (inet_server_addr() is not null and not (
       inet_server_addr() <<= inet '127.0.0.0/8' or inet_server_addr() = inet '::1'
     )) then
    raise exception 'CM_PROD_DISPOSABLE_DATABASE_REQUIRED';
  end if;
  if to_regprocedure('extensions.dblink_connect(text,text)') is null then
    raise exception 'CM_PROD_LOCAL_DBLINK_REQUIRED';
  end if;
end;
$guard$;

insert into public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) values
 ('b0700000-0000-4000-8000-000000000001','CM root','main_tenant','active',null),
 ('b0700000-0000-4000-8000-000000000002','CM site','sub_tenant','active','b0700000-0000-4000-8000-000000000001'),
 ('b0700000-0000-4000-8000-000000000003','CM external','sub_tenant','active','b0700000-0000-4000-8000-000000000001');
insert into public.projects(id,name_ar,tenant_id,status) values
 ('b0700000-0000-4000-8000-000000000010','CM production','b0700000-0000-4000-8000-000000000002','active'),
 ('b0700000-0000-4000-8000-000000000011','CM other project','b0700000-0000-4000-8000-000000000003','active');
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('b0700000-0000-4000-8000-000000000020','authenticated','authenticated','cm-prod-local@example.test','{}'),
 ('b0700000-0000-4000-8000-000000000021','authenticated','authenticated','cm-prod-other@example.test','{}');
insert into public.profiles(id,email,full_name,role,tenant_id,project_id) values
 ('b0700000-0000-4000-8000-000000000020','cm-prod-local@example.test','CM operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000002','b0700000-0000-4000-8000-000000000010'),
 ('b0700000-0000-4000-8000-000000000021','cm-prod-other@example.test','CM other operator','operations_maintenance',
  'b0700000-0000-4000-8000-000000000003','b0700000-0000-4000-8000-000000000011');
insert into public.wells(id,project_id,code,name_ar,status) values
 ('b0700000-0000-4000-8000-000000000030','b0700000-0000-4000-8000-000000000010','CM-W','CM well','operational');
insert into public.pumps(id,project_id,well_id,code,status) values
 ('b0700000-0000-4000-8000-000000000031','b0700000-0000-4000-8000-000000000010',
  'b0700000-0000-4000-8000-000000000030','CM-P','operational');
insert into public.water_production_meters(id,project_id,well_id,pump_id,meter_number,serial_number) values
 ('b0700000-0000-4000-8000-000000000032','b0700000-0000-4000-8000-000000000010',
  'b0700000-0000-4000-8000-000000000030','b0700000-0000-4000-8000-000000000031','CM-M','CMSERIAL');

insert into storage.objects(bucket_id,name,owner_id,metadata)
select 'meter-readings', 'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/' || id || '.jpg',
 'b0700000-0000-4000-8000-000000000020', '{"size":3,"mimetype":"image/jpeg"}'::jsonb
from (values ('b0700000-0000-4000-8000-000000000040'), ('b0700000-0000-4000-8000-000000000041'),
 ('b0700000-0000-4000-8000-000000000043'), ('b0700000-0000-4000-8000-000000000044')) v(id);
create temporary table cm_replay_check (confirmed boolean not null);
commit;

do $concurrent$
declare
  socket_dir text := trim(split_part(current_setting('unix_socket_directories'), ',', 1));
  dsn text;
  worker text;
  first_pid integer;
  second_pid integer;
  first_result jsonb;
  second_result jsonb;
  observed_wait boolean := false;
  deadline timestamptz;
  request_sql text := $request$
    select public.mizan_submit_production_capture_v2(
      'b0700000-0000-4000-8000-000000000043', 'b0700000-0000-4000-8000-000000000010',
      'b0700000-0000-4000-8000-000000000032', 'b0700000-0000-4000-8000-000000000031',
      null, 'start', 100, '2025-01-01 06:00Z',
      'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/b0700000-0000-4000-8000-000000000043.jpg',
      repeat('a',64), 'CMSERIAL', 95, 'test'
    )
  $request$;
begin
  perform 1 from pg_temp.cm_replay_check;
  if left(socket_dir, 1) is distinct from '/' then
    raise exception 'CM_PROD_LOCAL_SOCKET_REQUIRED';
  end if;
  dsn := format('host=%L port=%L dbname=%L user=%L connect_timeout=5',
    socket_dir, current_setting('port'), current_database(), current_user);
  foreach worker in array array['cm_prod_a', 'cm_prod_b'] loop
    perform extensions.dblink_connect(worker, dsn);
    perform extensions.dblink_exec(worker, 'begin isolation level read committed');
    perform extensions.dblink_exec(worker, 'set local statement_timeout = ''10s''');
    perform extensions.dblink_exec(worker, 'set local role authenticated');
    perform extensions.dblink_exec(worker, 'set local request.jwt.claim.sub = ''b0700000-0000-4000-8000-000000000020''');
  end loop;
  select pid into strict first_pid from extensions.dblink('cm_prod_a', 'select pg_backend_pid()') as t(pid integer);
  select pid into strict second_pid from extensions.dblink('cm_prod_b', 'select pg_backend_pid()') as t(pid integer);
  select payload into strict first_result from extensions.dblink('cm_prod_a', request_sql) as t(payload jsonb);

  if extensions.dblink_send_query('cm_prod_b', request_sql) <> 1 then
    raise exception 'CM_PROD_SECOND_SUBMISSION_NOT_SENT';
  end if;
  deadline := clock_timestamp() + interval '5 seconds';
  while clock_timestamp() < deadline and extensions.dblink_is_busy('cm_prod_b') = 1 loop
    if first_pid = any(pg_blocking_pids(second_pid)) then
      observed_wait := true;
      exit;
    end if;
    perform pg_sleep(0.02);
  end loop;
  perform extensions.dblink_exec('cm_prod_a', 'commit');
  select payload into strict second_result
    from extensions.dblink_get_result('cm_prod_b') as t(payload jsonb);
  perform 1 from extensions.dblink_get_result('cm_prod_b') as t(payload jsonb);
  perform extensions.dblink_exec('cm_prod_b', 'commit');
  perform extensions.dblink_disconnect('cm_prod_a');
  perform extensions.dblink_disconnect('cm_prod_b');

  insert into cm_replay_check
  select observed_wait and (first_result is not distinct from second_result)
    and (select count(*) = 1 from private.production_capture_idempotency
      where owner_user_id = 'b0700000-0000-4000-8000-000000000020'
        and client_capture_id = 'b0700000-0000-4000-8000-000000000043'
        and reading_id = (first_result->>'reading_id')::uuid
        and cycle_id = (first_result->>'cycle_id')::uuid)
    and (select count(*) = 1 from public.water_production_readings
      where image_url = 'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/b0700000-0000-4000-8000-000000000043.jpg')
    and (select count(*) = 1 and bool_and(id = (first_result->>'cycle_id')::uuid
        and start_reading_id = (first_result->>'reading_id')::uuid)
      from public.pump_operation_cycles
      where production_meter_id = 'b0700000-0000-4000-8000-000000000032');

  delete from private.production_capture_idempotency
  where owner_user_id = 'b0700000-0000-4000-8000-000000000020'
    and client_capture_id = 'b0700000-0000-4000-8000-000000000043';
  delete from public.pump_operation_cycles where id = (first_result->>'cycle_id')::uuid;
  delete from public.water_production_readings where id = (first_result->>'reading_id')::uuid;
exception when others then
  foreach worker in array coalesce(extensions.dblink_get_connections(), array[]::text[]) loop
    if worker in ('cm_prod_a', 'cm_prod_b') then
      perform extensions.dblink_disconnect(worker);
    end if;
  end loop;
  raise;
end;
$concurrent$;

begin;
select plan(17);
select ok((select confirmed from pg_temp.cm_replay_check),
 'concurrent identical submissions contend for the key and return one committed reading and cycle');

create temporary table cm_results (kind text primary key, payload jsonb);
grant select, insert on cm_results to authenticated;

create function pg_temp.submit_test_capture(
  capture_id uuid, phase text, reading numeric, hash text default repeat('a',64), cycle uuid default null
) returns jsonb language sql as $fn$
  select public.mizan_submit_production_capture_v2(
    capture_id,'b0700000-0000-4000-8000-000000000010','b0700000-0000-4000-8000-000000000032',
    'b0700000-0000-4000-8000-000000000031',cycle,phase,reading,'2025-01-01 06:00Z',
    'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/' || capture_id || '.jpg',
    hash,'CMSERIAL',95,'test'
  );
$fn$;

select ok(not has_function_privilege('anon',
 'public.mizan_submit_production_capture_v2(uuid,uuid,uuid,uuid,uuid,text,numeric,timestamptz,text,text,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),
 'anonymous callers have no execute grant');
select ok(not has_table_privilege('authenticated','private.production_capture_idempotency','SELECT,INSERT,UPDATE,DELETE'),
 'the authenticated role cannot access the registry');
set local role authenticated;
select set_config('request.jwt.claim.sub','',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100)$$,
 '42501','AUTH_REQUIRED','execute grant still requires an authenticated user');
select set_config('request.jwt.claim.sub','b0700000-0000-4000-8000-000000000021',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100)$$,
 '42501','PROJECT_ACCESS_DENIED','another tenant cannot submit the same scope');
select set_config('request.jwt.claim.sub','b0700000-0000-4000-8000-000000000020',true);
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000042','start',100)$$,
 '22023','PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND','storage object is required before commit');
insert into cm_results values ('start', pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100));
select ok((select payload->>'reading_id' is not null and payload->>'cycle_id' is not null from cm_results where kind='start'),
 'start returns both IDs with optional GPS omitted');
select is(pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100),
 (select payload from cm_results where kind='start'),'exact start replay returns the original result');
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',101)$$,
 '22023','PRODUCTION_CAPTURE_IDEMPOTENCY_MISMATCH','a reused capture ID with a different value is rejected');
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000040','start',100,repeat('b',64))$$,
 '22023','PRODUCTION_CAPTURE_IDEMPOTENCY_MISMATCH','a reused capture ID with a different evidence hash is rejected');
select throws_ok($$select pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000044','start',105)$$,
 '23505','PUMP_ALREADY_RUNNING','cycle transition fails after inserting a new reading for an already running pump');
reset role;
select ok(not exists (
  select 1 from public.water_production_readings
  where image_url = 'b0700000-0000-4000-8000-000000000010/production/b0700000-0000-4000-8000-000000000032/b0700000-0000-4000-8000-000000000044.jpg'
 ) and not exists (
  select 1 from private.production_capture_idempotency
  where owner_user_id = 'b0700000-0000-4000-8000-000000000020' and client_capture_id = 'b0700000-0000-4000-8000-000000000044'
 ) and (select count(*) = 1 and bool_and(
          id = (select (payload->>'cycle_id')::uuid from cm_results where kind = 'start')
          and status = 'running')
        from public.pump_operation_cycles
        where production_meter_id = 'b0700000-0000-4000-8000-000000000032'),
 'transaction rolls back the second reading and reservation and preserves the running cycle');
set local role authenticated;
insert into cm_results
select 'stop', pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000041','stop',125,repeat('a',64),(payload->>'cycle_id')::uuid)
from cm_results where kind='start';
select is((select (payload->>'production_m3')::numeric from cm_results where kind='stop'),25::numeric,'stop preserves cycle production calculation');
select is(pg_temp.submit_test_capture('b0700000-0000-4000-8000-000000000041','stop',125,repeat('a',64),
 (select (payload->>'cycle_id')::uuid from cm_results where kind='start')),
 (select payload from cm_results where kind='stop'),'stop replay works after the cycle has closed');
reset role;
select is((select count(*) from public.water_production_readings r join cm_results x on r.id=(x.payload->>'reading_id')::uuid
  where r.captured_at=now() and r.device_captured_at='2025-01-01 06:00Z'
    and r.gps_lat is null and r.gps_lng is null and r.gps_accuracy is null),
 2::bigint,'Option A preserves server time, device time and absent GPS on both readings');
select is((select count(*) from private.production_capture_idempotency where owner_user_id='b0700000-0000-4000-8000-000000000020'),
 2::bigint,'exact replays and rejected requests do not add registry rows');

-- Exercise the existing interruption caller through its own scoped upload intent.
insert into public.service_interruptions(id,project_id,interruption_number,interruption_type,severity,status,
 started_at,reported_at,reported_by,well_id,pump_id,production_meter_id,interruption_class,started_at_source)
values ('b0700000-0000-4000-8000-000000000050','b0700000-0000-4000-8000-000000000010','CM-INT','production_stop','medium','open',
 '2025-01-01 00:00Z','2025-01-01 00:00Z','b0700000-0000-4000-8000-000000000020','b0700000-0000-4000-8000-000000000030',
 'b0700000-0000-4000-8000-000000000031','b0700000-0000-4000-8000-000000000032','unplanned','reported');
set local role authenticated;
select set_config('cm_prod.intent',public.mizan_create_interruption_evidence_upload_intent(
 'b0700000-0000-4000-8000-000000000050','stop','b0700000-0000-4000-8000-000000000051',
 3,'image/jpeg',125,'CMSERIAL',95,'test')::text,true);
select public.mizan_mark_interruption_evidence_upload_started((current_setting('cm_prod.intent')::jsonb->>'id')::uuid);
reset role;
insert into storage.objects(bucket_id,name,owner_id,metadata)
values ('meter-readings',current_setting('cm_prod.intent')::jsonb->>'object_path',
 'b0700000-0000-4000-8000-000000000020','{"size":3,"mimetype":"image/jpeg"}');
set local role authenticated;
select ok(public.mizan_capture_interruption_meter_reading(
 'b0700000-0000-4000-8000-000000000050',125,'2025-01-01 06:00Z',current_setting('cm_prod.intent')::jsonb->>'object_path',
 null,null,null,null,'stop','CMSERIAL',95,'test')->'reading'->>'capture_phase' = 'check',
 'the existing interruption RPC still creates a check reading');
reset role;
select * from finish();
rollback;

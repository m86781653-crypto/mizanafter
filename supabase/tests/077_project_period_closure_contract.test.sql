BEGIN;
SELECT plan(37);

INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
  ('00000000-0000-4000-8000-000000007701','SECTION6 central','main_tenant','active',NULL),
  ('00000000-0000-4000-8000-000000007702','SECTION6 tenant','sub_tenant','active','00000000-0000-4000-8000-000000007701');
INSERT INTO public.projects(id,name_ar,tenant_id,status) VALUES
  ('00000000-0000-4000-8000-000000007703','SECTION6 project','00000000-0000-4000-8000-000000007702','active'), ('00000000-0000-4000-8000-000000007707','SECTION6 other','00000000-0000-4000-8000-000000007701','active');
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
  ('00000000-0000-4000-8000-000000007704','authenticated','authenticated','section6-pm-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000007713','authenticated','authenticated','section6-collector-sql@test.invalid','{}'),
  ('00000000-0000-4000-8000-000000007706','authenticated','authenticated','section6-central-sql@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id,project_id,must_change_password) VALUES
  ('00000000-0000-4000-8000-000000007704','section6-pm-sql@test.invalid','Closure manager','project_manager','00000000-0000-4000-8000-000000007702','00000000-0000-4000-8000-000000007703',false),
  ('00000000-0000-4000-8000-000000007713','section6-collector-sql@test.invalid','Closure collector','collection_officer','00000000-0000-4000-8000-000000007702','00000000-0000-4000-8000-000000007703',false),
  ('00000000-0000-4000-8000-000000007706','section6-central-sql@test.invalid','Closure governance','central_governance','00000000-0000-4000-8000-000000007701',NULL,false);
INSERT INTO public.customers(id,project_id,name_ar) VALUES ('00000000-0000-4000-8000-000000007705','00000000-0000-4000-8000-000000007703','Closure customer');
INSERT INTO public.meters(id,project_id,customer_id,meter_number,serial_number,installation_date) VALUES
 ('00000000-0000-4000-8000-000000007710','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007705','SEC6-METER','SEC6-SERIAL','2024-12-01');
INSERT INTO public.meter_readings(id,project_id,meter_id,customer_id,reading_value,reading_date,status) VALUES
 ('00000000-0000-4000-8000-000000007711','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007710','00000000-0000-4000-8000-000000007705',10,'2024-12-31T10:00:00Z','recorded'),
 ('00000000-0000-4000-8000-000000007712','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007710','00000000-0000-4000-8000-000000007705',20,'2025-01-01T10:00:00Z','recorded');
INSERT INTO public.invoices(id,project_id,customer_id,invoice_number,billing_period_start,billing_period_end,issue_date,previous_balance,grand_total,balance,status,meter_id,source_reading_id,current_reading) VALUES
  ('00000000-0000-4000-8000-000000007708','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007705','SEC6-I-1','2024-12-01','2024-12-31','2024-12-31T10:00:00Z',0,30,30,'unpaid','00000000-0000-4000-8000-000000007710','00000000-0000-4000-8000-000000007711',10),
  ('00000000-0000-4000-8000-000000007709','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007705','SEC6-I-2','2025-01-01','2025-01-02','2025-01-01T10:00:00Z',30,100,100,'unpaid','00000000-0000-4000-8000-000000007710','00000000-0000-4000-8000-000000007712',20);
INSERT INTO public.payments(id, project_id, customer_id, invoice_id, receipt_number, amount, payment_date, payment_method, approval_status, recorded_by) VALUES
 ('00000000-0000-4000-8000-000000007714','00000000-0000-4000-8000-000000007703','00000000-0000-4000-8000-000000007705','00000000-0000-4000-8000-000000007709','SEC6-R-1',1,'2025-01-01T10:00:00Z','cash','pending','00000000-0000-4000-8000-000000007704');
SELECT ok(NOT has_table_privilege('authenticated','private.mizan_project_period_closures','SELECT,INSERT,UPDATE,DELETE,TRUNCATE') AND NOT has_table_privilege('anon','private.mizan_project_period_closures','SELECT,INSERT,UPDATE,DELETE,TRUNCATE'),'snapshot storage has no direct client grants');
SELECT ok(NOT has_function_privilege('anon','public.mizan_get_project_period_closure(uuid,date)','EXECUTE'),'anonymous read is not granted');
SET LOCAL ROLE anon;
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-02')$q$,'42501','permission denied for function mizan_close_project_period','anonymous close denied');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007706',true);
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-02')$q$,'42501','PERIOD_CLOSURE_FORBIDDEN','central governance cannot close a child project');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007704',true);
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007707','2025-01-01','2025-01-02')$q$,'42501','PERIOD_CLOSURE_FORBIDDEN','manager cannot close another project');
SELECT throws_ok($q$SELECT public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000007707','2025-01-01')$q$,'42501','PERIOD_READ_FORBIDDEN','manager cannot read another project closure');
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-01')$q$,'22023','PERIOD_RANGE_INVALID','empty range rejected');
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-02')$q$,'55000','PERIOD_PENDING_RECEIPTS','close refuses to strand an unresolved receipt');
SELECT throws_ok($q$SELECT public.mizan_review_payment('00000000-0000-4000-8000-000000007714','approved')$q$,'P0001','PAYMENT_SELF_APPROVAL_FORBIDDEN','a manager cannot approve their own receipt');
RESET ROLE;
UPDATE public.payments SET recorded_by='00000000-0000-4000-8000-000000007713' WHERE id='00000000-0000-4000-8000-000000007714';
SET LOCAL ROLE authenticated;
SELECT is((public.mizan_review_payment('00000000-0000-4000-8000-000000007714','rejected','Fixture rejection')).approval_status,'rejected','manager resolves a receipt before close');
SELECT set_config('section6.first', public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-02')::text,true);
SELECT is((current_setting('section6.first')::jsonb)->'carry_forward'->'receivables',jsonb_build_array(jsonb_build_object('customer_id','00000000-0000-4000-8000-000000007705'::uuid,'source_invoice_id','00000000-0000-4000-8000-000000007709'::uuid,'balance',100)),'only latest open invoice balance is carried');
SELECT is(((current_setting('section6.first')::jsonb)->'closing_result'->>'starts_at')::timestamptz,'2024-12-31 21:00Z'::timestamptz,'Aden start includes prior UTC evening');
SELECT is(((current_setting('section6.first')::jsonb)->'closing_result'->>'ends_at')::timestamptz,'2025-01-01 21:00Z'::timestamptz,'Aden end is exclusive');
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-03')$q$,'22023','PERIOD_OVERLAP','overlap rejected');
SELECT throws_ok($q$SELECT public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-03','2025-01-04')$q$,'22023','PERIOD_GAP','gap rejected');
RESET ROLE;
SELECT throws_ok($q$UPDATE private.mizan_project_period_closures SET snapshot_version=2$q$,'55000','PERIOD_CLOSURE_IMMUTABLE','even owner UPDATE rejected');
SELECT throws_ok($q$DELETE FROM private.mizan_project_period_closures$q$,'55000','PERIOD_CLOSURE_IMMUTABLE','even owner DELETE rejected');
SELECT throws_ok($q$UPDATE public.invoices SET balance=60 WHERE id='00000000-0000-4000-8000-000000007709'$q$,'55000','OPERATING_PERIOD_CLOSED','closed invoice balance does not accept direct edits');
SELECT throws_ok($q$DELETE FROM public.invoices WHERE id='00000000-0000-4000-8000-000000007709'$q$,'55000','OPERATING_PERIOD_CLOSED','closed invoice cannot be deleted');
SELECT throws_ok($q$UPDATE public.meter_readings SET reading_date='2025-01-02T10:00:00Z' WHERE id='00000000-0000-4000-8000-000000007712'$q$,'55000','OPERATING_PERIOD_CLOSED','closed reading cannot be moved into an open period');
SELECT throws_ok($q$DELETE FROM public.meter_readings WHERE id='00000000-0000-4000-8000-000000007712'$q$,'55000','OPERATING_PERIOD_CLOSED','closed reading cannot be deleted');
SELECT throws_ok($q$UPDATE public.payments SET notes='edit' WHERE id='00000000-0000-4000-8000-000000007714'$q$,'55000','OPERATING_PERIOD_CLOSED','closed receipt cannot be edited');
SELECT throws_ok($q$DELETE FROM public.payments WHERE id='00000000-0000-4000-8000-000000007714'$q$,'55000','OPERATING_PERIOD_CLOSED','closed receipt cannot be deleted');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007713',true);
SELECT set_config('wave3.payment',(public.mizan_record_payment('00000000-0000-4000-8000-000000007709',40,'cash',null,null,'00000000-0000-4000-8000-000000007715')).id::text,true);
SELECT throws_ok($q$SELECT public.mizan_review_payment(current_setting('wave3.payment')::uuid,'approved')$q$,'P0001','PAYMENT_APPROVAL_FORBIDDEN','collector cannot approve the receipt');
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000007704',true);
SELECT is((public.mizan_review_payment(current_setting('wave3.payment')::uuid,'approved')).approval_status,'approved','manager can approve a new-period collection on the closed invoice');
SELECT is((SELECT balance FROM public.invoices WHERE id='00000000-0000-4000-8000-000000007709'),60::numeric,'approved new receipt reduces the live rolling balance');
SELECT is(public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-01','2025-01-02'),(current_setting('section6.first')::jsonb),'retry returns same immutable snapshot after live mutation');
SELECT is(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000007703','2025-01-01')->'closure',(current_setting('section6.first')::jsonb),'historical result survives subsequent live mutation');
SELECT is(public.mizan_get_project_period_closure('00000000-0000-4000-8000-000000007703','2025-01-02')->'opening'->'state',(current_setting('section6.first')::jsonb)->'carry_forward','next opening uses closing state, not a fresh live read');
SELECT is(public.mizan_close_project_period('00000000-0000-4000-8000-000000007703','2025-01-02','2025-01-03')->>'previous_closure_id',(current_setting('section6.first')::jsonb)->>'id','second close persists predecessor link');
RESET ROLE;
SELECT ok(opening_source IS NOT NULL AND opening_source <> 'null'::jsonb,
  'P0-10 I1: first opening source is neither SQL nor JSON null')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-01' AND period_end='2025-01-02';
SELECT is(opening_source->>'kind', 'initial_project_period',
  'P0-10 I2/I3: first closure identifies the initial project period')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-01' AND period_end='2025-01-02';
SELECT ok(NOT (opening_source ? 'previous_closure_id'),
  'P0-10 I3: first opening source omits the predecessor key')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-01' AND period_end='2025-01-02';
SELECT is(opening_source->>'kind', 'previous_closure',
  'P0-10 I2/I4: second closure identifies a previous closure')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-02' AND period_end='2025-01-03';
SELECT is((opening_source->>'previous_closure_id')::uuid, ((current_setting('section6.first')::jsonb)->>'id')::uuid,
  'P0-10 I4: second opening source points to the first closure UUID')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-02' AND period_end='2025-01-03';
SELECT ok((opening_source->>'previous_closure_id')::uuid IS NOT DISTINCT FROM previous_closure_id::uuid,
  'P0-10 I5: second opening source agrees with the predecessor column')
FROM private.mizan_project_period_closures
WHERE project_id='00000000-0000-4000-8000-000000007703' AND period_start='2025-01-02' AND period_end='2025-01-03';
SELECT is((SELECT count(*) FROM public.audit_logs WHERE project_id='00000000-0000-4000-8000-000000007703' AND action='PROJECT_PERIOD_CLOSED'),2::bigint,'one audit event per period, no duplicate on retry');
SELECT * FROM finish();
ROLLBACK;

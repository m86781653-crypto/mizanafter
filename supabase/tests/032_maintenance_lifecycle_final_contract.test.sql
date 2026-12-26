begin;
select plan(66);

select is(has_function_privilege('authenticated','public.mizan_assign_work_order(uuid,text,date)','EXECUTE'),true,'authenticated can assign through governed RPC');
select is(has_function_privilege('anon','public.mizan_assign_work_order(uuid,text,date)','EXECUTE'),false,'anon cannot assign');
select is(has_function_privilege('authenticated','public.mizan_record_work_order_execution(uuid,numeric,text,numeric,text)','EXECUTE'),true,'authenticated can record execution through governed RPC');
select is(has_function_privilege('anon','public.mizan_record_work_order_execution(uuid,numeric,text,numeric,text)','EXECUTE'),false,'anon cannot record execution');
select is(has_function_privilege('authenticated','public.mizan_close_work_order(uuid,text)','EXECUTE'),true,'authenticated can request governed closure');
select is(has_function_privilege('anon','public.mizan_close_work_order(uuid,text)','EXECUTE'),false,'anon cannot close');
select is(has_function_privilege('authenticated','public.mizan_maintenance_report(uuid,date,date)','EXECUTE'),true,'authenticated can generate arbitrary-period maintenance report');
select is(has_function_privilege('anon','public.mizan_maintenance_report(uuid,date,date)','EXECUTE'),false,'anon cannot generate arbitrary-period maintenance report');
select is(has_function_privilege('service_role','public.mizan_assign_work_order(uuid,text,date)','EXECUTE'),false,'service_role is not an application execution path');
select is(has_function_privilege('service_role','public.mizan_record_work_order_execution(uuid,numeric,text,numeric,text)','EXECUTE'),false,'service_role is not an application execution path');
select is((select count(*)::integer from information_schema.columns where table_schema='public' and table_name='maintenance_work_orders' and column_name='memo_issued_at'),1,'maintenance memo issuance metadata exists');
select is((select count(*)::integer from information_schema.columns where table_schema='public' and table_name='maintenance_work_orders' and column_name='completed_date'),1,'maintenance completion timestamp exists');
select is((select count(*)::integer from information_schema.columns where table_schema='public' and table_name='maintenance_work_orders' and column_name='downtime_hours'),1,'maintenance downtime field exists');
select is((select count(*)::integer from information_schema.columns where table_schema='public' and table_name='maintenance_work_orders' and column_name='closed_at'),1,'maintenance closure timestamp exists');
select is((select count(*)::integer from information_schema.columns where table_schema='public' and table_name='maintenance_work_orders' and column_name='closed_by'),1,'maintenance closure actor exists');
select is((select count(*)::integer from pg_trigger where tgname='mizan_fault_create_work_order' and tgrelid='public.faults'::regclass),1,'fault trigger automatically creates work order');
select is(has_function_privilege('authenticated','public.mizan_update_work_order_status(uuid,text,text)','EXECUTE'),false,'legacy work-order status transition RPC remains retired');
select is(has_function_privilege('service_role','public.mizan_maintenance_report(uuid,date,date)','EXECUTE'),false,'service_role is not used for reporting');


select is(
  (select count(*)::integer from information_schema.tables where table_schema='public' and table_name='interruption_evidence_upload_intents'),
  1,
  'durable interruption evidence intent table exists'
);

select is(
  (select relrowsecurity from pg_class where oid='public.interruption_evidence_upload_intents'::regclass),
  true,
  'durable interruption evidence intent table enforces RLS'
);

select is(has_table_privilege('authenticated','public.interruption_evidence_upload_intents','SELECT'),false,'authenticated cannot read intent rows directly');
select is(has_table_privilege('authenticated','public.interruption_evidence_upload_intents','INSERT'),false,'authenticated cannot insert intent rows directly');
select is(has_table_privilege('authenticated','public.interruption_evidence_upload_intents','UPDATE'),false,'authenticated cannot update intent rows directly');
select is(has_table_privilege('authenticated','public.interruption_evidence_upload_intents','DELETE'),false,'authenticated cannot delete intent rows directly');

select is(
  has_function_privilege('authenticated','public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),
  true,
  'authenticated can create intents only through the governed RPC'
);
select is(
  has_function_privilege('anon','public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),
  false,
  'anonymous users cannot create interruption evidence intents'
);
select is(
  NOT has_function_privilege('authenticated','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE')
  AND has_function_privilege('authenticated','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
  AND NOT has_function_privilege('service_role','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE'),
  true,
  'Verified successor is authenticated-only and mizan_finalize_interruption_evidence_upload_intent is internal'
);
select is(
  has_function_privilege('anon','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  false,
  'anonymous users cannot finalize interruption evidence intents'
);
select is(
  has_function_privilege('service_role','public.mizan_finalize_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  false,
  'the application finalization path does not grant service_role execution'
);

select is(
  NOT EXISTS (
    SELECT 1
    FROM pg_default_acl d
    JOIN pg_namespace n ON n.oid=d.defaclnamespace
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    JOIN pg_roles gr ON gr.oid=a.grantee
    WHERE d.defaclrole='postgres'::regrole
      AND d.defaclobjtype='f'
      AND n.nspname='public'
      AND gr.rolname='service_role'
      AND a.privilege_type='EXECUTE'
  ),
  true,
  'postgres public-schema default function privileges do not grant service_role execution'
);

select is(has_function_privilege('service_role','public.mizan_create_interruption_evidence_upload_intent(uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric)','EXECUTE'),false,'service_role cannot create interruption evidence intents');
select is(has_function_privilege('authenticated','public.mizan_mark_interruption_evidence_upload_started(uuid)','EXECUTE'),true,'authenticated can mark the staged upload as started');
select is(has_function_privilege('service_role','public.mizan_mark_interruption_evidence_upload_started(uuid)','EXECUTE'),false,'service_role cannot mark staged uploads as started');
select is(has_function_privilege('authenticated','public.mizan_get_pending_interruption_evidence_upload(uuid,text)','EXECUTE'),true,'authenticated can retrieve its pending staged upload');
select is(has_function_privilege('service_role','public.mizan_get_pending_interruption_evidence_upload(uuid,text)','EXECUTE'),false,'service_role cannot retrieve pending staged uploads');
select is(has_function_privilege('authenticated','public.mizan_cancel_interruption_evidence_upload_intent(uuid)','EXECUTE'),true,'authenticated can cancel its interruption evidence intent');
select is(has_function_privilege('service_role','public.mizan_cancel_interruption_evidence_upload_intent(uuid)','EXECUTE'),false,'service_role cannot cancel interruption evidence intents');

select is(
  (select count(*)::integer from pg_trigger where tgname='trg_mizan_commit_interruption_evidence_intent' and tgrelid='public.water_production_readings'::regclass),
  1,
  'staged evidence insert has a transaction-bound intent validation trigger'
);

select is(
  (select count(*)::integer from pg_policies
   where schemaname='storage' and tablename='objects'
     and policyname in (
       'mizan_interruption_evidence_staged_insert_guard',
       'mizan_interruption_evidence_staged_update_guard',
       'mizan_interruption_evidence_staged_delete',
       'mizan_interruption_evidence_staged_delete_guard'
     )),
  4,
  'all four staged-object Storage policy guards exist'
);

select is(
  (select count(*)::integer from pg_policies
   where schemaname='storage' and tablename='objects'
     and policyname in (
       'mizan_interruption_evidence_staged_insert_guard',
       'mizan_interruption_evidence_staged_update_guard',
       'mizan_interruption_evidence_staged_delete_guard'
     )
     and permissive='RESTRICTIVE'),
  3,
  'staged-object insert, update, and delete restrictions are restrictive policies'
);

select is(
  (select is_nullable::text from information_schema.columns
   where table_schema='public' and table_name='interruption_evidence_upload_intents' and column_name='expires_at'),
  'YES',
  'intent expiry remains nullable until the owner approves retention'
);
select is(
  (select column_default::text from information_schema.columns
   where table_schema='public' and table_name='interruption_evidence_upload_intents' and column_name='expires_at'),
  null::text,
  'no default retention period is silently assigned'
);

select is(
  NOT has_function_privilege('authenticated','public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text)','EXECUTE')
  AND has_function_privilege('authenticated','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE')
  AND NOT has_function_privilege('service_role','public.mizan_finalize_verified_interruption_evidence(text,text)','EXECUTE'),
  true,
  'Verified successor is authenticated-only and mizan_capture_interruption_meter_reading is internal'
);
select is(
  has_function_privilege('anon','public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text)','EXECUTE'),
  false,
  'anonymous clients cannot capture interruption evidence'
);
select is(
  has_function_privilege('service_role','public.mizan_capture_interruption_meter_reading(uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text)','EXECUTE'),
  false,
  'interruption capture does not add a service_role application path'
);

select is(
  NOT has_function_privilege('authenticated','public.mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text)','EXECUTE')
  AND has_function_privilege('authenticated','public.mizan_submit_verified_production_capture(text,text)','EXECUTE')
  AND NOT has_function_privilege('anon','public.mizan_submit_verified_production_capture(text,text)','EXECUTE')
  AND NOT has_function_privilege('service_role','public.mizan_submit_verified_production_capture(text,text)','EXECUTE'),
  true,
  'Verified successor is authenticated-only and mizan_capture_water_production_reading is internal'
);
select is(
  has_function_privilege('service_role','public.mizan_capture_water_production_reading(uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text)','EXECUTE'),
  false,
  'staged interruption capture does not expose the water-production RPC to service_role'
);

select is(
  (select count(*)::integer from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='private' and p.proname='mizan_commit_interruption_evidence_intent'),
  1,
  'staged evidence trigger routine is private'
);


select is(
  (select count(*)::integer from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='private' and p.proname='mizan_interruption_evidence_object_metadata'),
  1,
  'current Storage metadata resolver exists as a private read-only helper'
);
select is(
  has_function_privilege('authenticated','private.mizan_interruption_evidence_object_metadata(text)','EXECUTE'),
  false,
  'authenticated users cannot call the internal Storage metadata resolver directly'
);
select ok(
  position('archived_at' in pg_get_functiondef('private.mizan_interruption_evidence_object_metadata(text)'::regprocedure)) > 0,
  'Storage metadata resolver accounts for versioned objects when archived_at is available'
);


select is(
  has_function_privilege('authenticated','public.mizan_claim_interruption_evidence_upload_cleanup(uuid)','EXECUTE'),
  true,
  'authenticated maintenance operators can claim eligible staged intents'
);
select is(
  has_function_privilege('anon','public.mizan_claim_interruption_evidence_upload_cleanup(uuid)','EXECUTE'),
  false,
  'anonymous users cannot claim staged evidence cleanup'
);
select is(
  has_function_privilege('service_role','public.mizan_claim_interruption_evidence_upload_cleanup(uuid)','EXECUTE'),
  false,
  'staged cleanup does not grant service_role execution'
);
select is(
  has_function_privilege('authenticated','public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid)','EXECUTE'),
  true,
  'authenticated claimants can complete cleanup reconciliation'
);
select is(
  has_function_privilege('anon','public.mizan_complete_interruption_evidence_upload_cleanup(uuid,uuid)','EXECUTE'),
  false,
  'anonymous users cannot complete cleanup reconciliation'
);
select is(
  has_function_privilege('authenticated','public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text)','EXECUTE'),
  true,
  'authenticated claimants can record cleanup failures for retry'
);
select is(
  has_function_privilege('anon','public.mizan_fail_interruption_evidence_upload_cleanup(uuid,uuid,text)','EXECUTE'),
  false,
  'anonymous users cannot mutate cleanup failure state'
);


select is(
  has_function_privilege('authenticated','public.mizan_get_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  true,
  'authenticated actors can recover their own pending intent by id'
);
select is(
  has_function_privilege('anon','public.mizan_get_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  false,
  'anonymous users cannot recover interruption evidence intents'
);
select is(
  has_function_privilege('service_role','public.mizan_get_interruption_evidence_upload_intent(uuid)','EXECUTE'),
  false,
  'intent recovery does not grant service_role execution'
);

select ok(
  position('water_production_readings' in pg_get_functiondef('private.mizan_interruption_evidence_cleanup_allowed(text)'::regprocedure)) > 0
  and position('service_interruptions' in pg_get_functiondef('private.mizan_interruption_evidence_cleanup_allowed(text)'::regprocedure)) > 0,
  'Storage delete guard rechecks live database references at delete time'
);

select is(
  (select count(*)::integer from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='private' and p.proname='mizan_interruption_evidence_object_version_count'),
  1,
  'Storage version-count helper exists privately'
);
select ok(
  position('mizan_interruption_evidence_object_version_count' in pg_get_functiondef('private.mizan_interruption_evidence_cleanup_allowed(text)'::regprocedure)) > 0,
  'cleanup Storage delete guard requires a single version and blocks implicit historical deletion'
);

select is(
  (select count(*)::integer from pg_constraint
   where conrelid='public.interruption_evidence_upload_intents'::regclass and contype='f'),
  0,
  'intent audit rows do not add foreign-key delete blockers to core operational entities'
);

select ok(
  position('service_interruptions' in pg_get_functiondef('private.mizan_interruption_evidence_upload_allowed(text)'::regprocedure)) > 0
  and position('water_production_meters' in pg_get_functiondef('private.mizan_interruption_evidence_upload_allowed(text)'::regprocedure)) > 0,
  'staged upload policy revalidates the live interruption and active production meter'
);

select * from finish();
rollback;
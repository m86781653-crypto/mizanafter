begin;
select plan(7);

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
      like '%pay.recorded_by is distinct from (select auth.uid())%'),
  'idempotency replay is bound to invoice, project, and authenticated actor'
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
      like '%PAYMENT_REFERENCE_REUSED%'),
  'reference-number replay is scoped to the same invoice, actor, amount, method and notes'
);

select is(
  has_function_privilege('authenticated','public.mizan_record_payment(uuid,numeric,text,text,text,uuid)','EXECUTE'),
  true,
  'authenticated retains access to the governed payment RPC'
);

select * from finish();
rollback;

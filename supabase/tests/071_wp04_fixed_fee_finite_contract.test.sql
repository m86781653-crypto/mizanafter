BEGIN;
SELECT plan(7);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.tariffs'::regclass
      AND conname='tariffs_fixed_fee_nonnegative'
      AND pg_get_constraintdef(oid) ILIKE '%fixed_fee%'
      AND pg_get_constraintdef(oid) ILIKE '%NaN%'
      AND pg_get_constraintdef(oid) ILIKE '%Infinity%'
  ),
  'fixed_fee constraint rejects negative and PostgreSQL numeric special values'
);

SELECT throws_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 NaN tariff','residential','NaN'::numeric)$$,
  '23514',
  'new row for relation "tariffs" violates check constraint "tariffs_fixed_fee_nonnegative"',
  'NaN fixed_fee is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 positive infinity tariff','residential','Infinity'::numeric)$$,
  '23514',
  'new row for relation "tariffs" violates check constraint "tariffs_fixed_fee_nonnegative"',
  'positive Infinity fixed_fee is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 negative infinity tariff','residential','-Infinity'::numeric)$$,
  '23514',
  'new row for relation "tariffs" violates check constraint "tariffs_fixed_fee_nonnegative"',
  'negative Infinity fixed_fee is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 negative tariff','residential',-0.01)$$,
  '23514',
  'new row for relation "tariffs" violates check constraint "tariffs_fixed_fee_nonnegative"',
  'negative finite fixed_fee remains rejected'
);

SELECT lives_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 valid tariff','residential',12.50)$$,
  'finite non-negative fixed_fee remains accepted'
);

SELECT lives_ok(
  $$INSERT INTO public.tariffs (id,name_ar,customer_type,fixed_fee)
    VALUES (gen_random_uuid(),'WP04 null fee tariff','residential',NULL)$$,
  'nullable fixed_fee semantics remain backward compatible'
);

SELECT * FROM finish();
ROLLBACK;

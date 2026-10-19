BEGIN;
SELECT plan(5);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public'
      AND table_name='meter_readings'
      AND column_name='business_date'
      AND data_type='date'
  ),
  'meter readings has the canonical business_date column'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public'
      AND table_name='meter_readings'
      AND column_name='ai_detected_meter_number'
      AND data_type='text'
  ),
  'meter readings persists the detected physical meter identity'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_trigger t
    WHERE t.tgrelid='public.meter_readings'::regclass
      AND t.tgname='trg_meter_reading_business_date'
      AND NOT t.tgisinternal
  ),
  'meter reading business date is maintained by a trigger'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname='public'
      AND tablename='meter_readings'
      AND indexname='ux_meter_readings_meter_business_day'
      AND indexdef LIKE '%UNIQUE INDEX%'
  ),
  'one non-void, non-exception reading per meter business day is enforced by a unique index'
);

SELECT ok(
  pg_get_functiondef('public.set_meter_reading_business_date()'::regprocedure)
    LIKE '%Asia/Aden%'
  AND pg_get_functiondef('public.set_meter_reading_business_date()'::regprocedure)
    LIKE '%business_date%',
  'business date is computed using the configured tenant timezone with Yemen fallback'
);

SELECT * FROM finish();
ROLLBACK;

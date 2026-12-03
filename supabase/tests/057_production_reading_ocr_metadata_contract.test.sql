BEGIN;
SELECT plan(4);

SELECT ok(
  (SELECT count(*)=3
   FROM information_schema.columns
   WHERE table_schema='public'
     AND table_name='water_production_readings'
     AND column_name IN ('ai_detected_serial_number','ai_confidence','ai_model')),
  'production reading table persists OCR identity, confidence, and model'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.water_production_readings'::regclass
      AND conname='water_production_readings_ai_confidence_chk'
      AND pg_get_constraintdef(oid) LIKE '%ai_confidence%'
  ),
  'production OCR confidence has a database range constraint'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname='mizan_capture_water_production_reading'
      AND p.pronargs=13
      AND pg_get_functiondef(p.oid) LIKE '%ai_detected_serial_number%'
      AND pg_get_functiondef(p.oid) LIKE '%ai_confidence%'
      AND pg_get_functiondef(p.oid) LIKE '%ai_model%'
  ),
  'production capture RPC includes OCR metadata in its persistence path'
);

SELECT ok(
  EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname='mizan_capture_water_production_reading'
      AND p.pronargs=13
      AND pg_get_functiondef(p.oid) LIKE '%p_detected_serial_number%'
      AND pg_get_functiondef(p.oid) LIKE '%p_ai_confidence%'
      AND pg_get_functiondef(p.oid) LIKE '%p_ai_model%'
  ),
  'persisted metadata maps to the existing validated OCR RPC parameters'
);

SELECT * FROM finish();
ROLLBACK;

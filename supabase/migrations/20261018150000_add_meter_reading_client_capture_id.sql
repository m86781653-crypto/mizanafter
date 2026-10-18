-- Restore the stable client capture key required by offline/online MRX retries.
-- Existing production installations may already have this column and index; IF NOT EXISTS
-- keeps the migration safe while making the repository's clean migration chain reproducible.
alter table public.meter_readings
  add column if not exists client_capture_id uuid;

create unique index if not exists ux_meter_readings_client_capture_id
  on public.meter_readings(client_capture_id)
  where client_capture_id is not null;

comment on column public.meter_readings.client_capture_id is
  'Stable client-generated capture ID used to make MRX retries idempotent after ambiguous network outcomes.';

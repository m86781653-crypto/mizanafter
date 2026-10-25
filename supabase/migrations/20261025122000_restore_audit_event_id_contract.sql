-- Restore the audit event identifier used by the canonical audit writer.
-- Production has event_id with a generated default and a partial unique index; the clean
-- repository migration chain lacked the column, so invoice issuance failed when audit logging ran.
ALTER TABLE public.audit_logs
  ADD COLUMN IF NOT EXISTS event_id uuid;

ALTER TABLE public.audit_logs
  ALTER COLUMN event_id SET DEFAULT gen_random_uuid();

CREATE UNIQUE INDEX IF NOT EXISTS ux_audit_logs_event_id
  ON public.audit_logs (event_id)
  WHERE event_id IS NOT NULL;

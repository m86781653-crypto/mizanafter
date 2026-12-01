-- Keep the interruption evidence lifecycle on authenticated user sessions.
-- The CI catalog identified a postgres-owned public-schema default EXECUTE grant
-- to service_role. Remove that default for future public functions and revoke the
-- already-materialized grants from the exact lifecycle RPC overloads below.
-- This does not change authenticated grants, function bodies, RLS, Storage, or cleanup behavior.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_create_interruption_evidence_upload_intent(
  uuid,text,uuid,bigint,text,numeric,text,numeric,text,numeric,numeric,numeric
) FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_mark_interruption_evidence_upload_started(uuid)
  FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_get_pending_interruption_evidence_upload(uuid,text)
  FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_cancel_interruption_evidence_upload_intent(uuid)
  FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_finalize_interruption_evidence_upload_intent(uuid)
  FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_capture_interruption_meter_reading(
  uuid,numeric,timestamptz,text,numeric,numeric,numeric,text,text,text,numeric,text
) FROM service_role;

REVOKE EXECUTE ON FUNCTION public.mizan_capture_water_production_reading(
  uuid,numeric,timestamptz,text,text,numeric,numeric,numeric,text,text,numeric,text
) FROM service_role;

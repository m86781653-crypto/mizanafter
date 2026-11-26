-- PACK-01 / M03 — Quality Review and Final Acceptance
-- DRAFT — NOT APPLIED. Design SQL only; not a migration.

-- Preserve existing quality workflow fields:
-- quality_review_status, quality_reviewed_by, quality_reviewed_at, quality_review_note.
-- Existing values: not_required / pending / confirmed / rejected / waived.
-- These values represent quality review disposition, not financial/final acceptance.

-- Review RPC:
-- Keep public.mrx_review_meter_reading(uuid,text,text) signature for current caller compatibility.
-- Replace broad UPDATE authorization:
--   private.mizan_can_write_project(project_id,'meter_readings','update')
-- with an explicit scoped review authorization contract. No broad table UPDATE grant and no
-- unjustified modification of private.mizan_can_write_project().
-- The review action remains limited to anomalous readings, requires a non-empty note,
-- preserves prior state in audit, and must not mutate reading_value / previous_reading / consumption.

-- Final acceptance RPC (proposed signature; not approved):
-- public.mrx_accept_meter_reading(p_reading_id uuid, p_note text, p_acceptance_id uuid)
--
-- SECURITY DEFINER SET search_path = ''; all relations/functions schema-qualified.
-- Require auth.uid() and exact canonical project_manager role + explicit acceptance permission.
-- Derive project_id, meter_id and customer_id from the locked reading row.
-- Validate project active, tenant membership, meter/customer linkage, recorded state,
-- quality disposition not pending/rejected, and reset/epoch consistency.
-- Reject self-acceptance of a manual exception if same actor raised it.
-- Persist an immutable acceptance event and actor/time/reason.
-- Invoke invoice issuance inside the same transaction only after acceptance checks pass.
-- Do not directly update meters.last_reading; invoice AFTER INSERT trigger is the sole writer.
-- Any exception must roll back acceptance event, invoice and meter baseline together.

-- UNRESOLVED OWNER DECISION:
-- Who performs quality Review when final acceptance is reserved for project_manager?
-- The four-role uniqueness invariant allows at most one profile per canonical role per tenant.
-- Do not assume two different project_manager accounts can coexist; do not add a fifth role.
-- Owner must specify whether review is performed by operations_maintenance under a distinct
-- permission, by project_manager with a controlled second-person acceptance model, or another
-- existing approved workflow. No final schema/RPC authorization is settled until this is decided.

-- SQL sketch only:
-- CREATE TABLE <acceptance_event_relation> (... immutable reading_id, project_id, accepted_by,
--   accepted_at, decision, note, invoice_id, epoch_id ...);
-- CREATE FUNCTION public.mrx_accept_meter_reading(...) RETURNS public.invoices
--   LANGUAGE plpgsql SECURITY DEFINER SET search_path='';
--   -- lock reading, validate all scope/identity/state, insert acceptance event,
--   -- PERFORM private.mizan_issue_invoice_for_reading(...), append audit, return invoice.
--
-- Ensure EXECUTE ACL is least-privilege; no anon/public execution; no broad direct DML.

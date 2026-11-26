-- PACK-01 / M03 — Quality Review and Final Acceptance
-- DRAFT — NOT APPLIED. Design contract only; schema and actor policy remain unresolved.

-- Preserve existing quality review fields and meanings:
-- quality_review_status, quality_reviewed_by, quality_reviewed_at, quality_review_note.
-- not_required / pending / confirmed / rejected / waived are quality dispositions only;
-- none of these values means financial/final acceptance.

-- Review action:
-- - Keep the current public.mrx_review_meter_reading(uuid,text,text) caller contract unless
--   a separately approved compatibility plan changes it.
-- - Do not authorize review by general table UPDATE or broaden mizan_can_write_project().
-- - Use a narrowly scoped action permission and derive reading/project/tenant from locked rows.
-- - Review is a distinct workflow event; preserve before/after state and reviewer identity/time.
-- - A reviewer cannot review their own manual exception.
-- - Evidence changes must invalidate prior quality review as current quality triggers require.

-- Final acceptance:
-- - Separate immutable final-acceptance event/state; never overload quality_review_status.
-- - Authorized actor: canonical project_manager, within the reading's verified project/tenant scope.
-- - Lock reading, meter and relevant epoch; derive all ownership from persisted rows.
-- - Require an eligible quality-review decision, valid meter epoch, and no unresolved conflict.
-- - Reject self-acceptance by the manual-exception raiser.
-- - Persist acceptance identity/time/reason exactly once; invoke existing invoice helper only
--   within the same transaction; do not directly update meter baseline.
-- - Any failure rolls back acceptance, invoice, trigger effects and audit in that transaction.

-- CRITICAL OWNER DECISION — no role assignment is assumed:
-- The four-role-per-tenant uniqueness invariant means two distinct project_manager users cannot
-- be assumed. DEC-01..05 specify operations_maintenance as manual-exception raiser and
-- project_manager as final acceptor, but do not establish who is the independent quality reviewer
-- or whether review and acceptance require two different human identities.
-- Do not assign operations_maintenance to review its own exception. Do not add a fifth role.
-- Before executable SQL/pgTAP, owner must choose and document:
--   (a) the permitted existing role/action for independent quality review; and
--   (b) whether distinct workflow stages may be performed by the same project_manager identity,
--       or whether a separate human approver is mandatory and how the four-role model supports it.
-- Until then, tests requiring independent reviewer and final approver identities remain blocked.

-- Final acceptance RPC signature and event table are deliberately unspecified. Do not promote
-- the earlier illustrative mrx_accept_meter_reading signature/table names without schema match.
-- Every SECURITY DEFINER function must use SET search_path = '', qualified refs and least-privilege
-- EXECUTE ACL. The private invoice helper remains non-client-callable.

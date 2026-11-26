-- PACK-01 / M03 — Quality Review and Final Acceptance
-- DRAFT — NOT APPLIED. Design contract only; schema and delegated-identity evidence remain to be verified.

-- OWNER-APPROVED GOVERNANCE RESOLUTION (2026-11-26):
-- 1. Preserve exactly the four canonical operational roles; do not add a fifth role.
-- 2. Never use noncanonical operations_officer as a substitute.
-- 3. Quality Review and Final Acceptance are separate logical workflow stages and
--    separately recorded audit events/states.
-- 4. Final Acceptance is performed by project_manager within the verified project scope.
-- 5. Respect the one-role-per-tenant invariant. Do not assume two project_manager users
--    can coexist in one tenant. A distinct human may act only where an independently
--    delegated user/account is evidenced and authorized under the approved governance policy.
-- 6. Prevent unauthorized self-review/self-acceptance, including the manual-exception raiser.

-- Preserve existing quality review fields and meanings:
-- quality_review_status, quality_reviewed_by, quality_reviewed_at, quality_review_note.
-- not_required / pending / confirmed / rejected / waived are quality dispositions only;
-- none of these values means financial/final acceptance.

-- Review action:
-- - Keep the current public.mrx_review_meter_reading(uuid,text,text) caller contract unless
--   a separately approved compatibility plan changes it.
-- - Do not authorize review by general table UPDATE or broaden mizan_can_write_project().
-- - Use a narrowly scoped action permission and derive reading/project/tenant from locked rows.
-- - Record a separate immutable review event with before/after state, reviewer identity and time.
-- - Reviewer cannot review their own manual exception; enforce against stable user identity,
--   not caller-supplied actor IDs or role labels.
-- - Evidence changes must invalidate prior quality review as current quality triggers require.

-- Final acceptance:
-- - Separate immutable final-acceptance event/state; never overload quality_review_status.
-- - Authorized actor: canonical project_manager, within the reading's verified project/tenant scope.
-- - Lock reading, meter and relevant epoch; derive all ownership from persisted rows.
-- - Require an eligible quality-review decision, valid meter epoch, and no unresolved conflict.
-- - Reject acceptance by the manual-exception raiser and any other prohibited self-approval case.
-- - Persist acceptance identity/time/reason exactly once; invoke existing invoice helper only
--   within the same transaction; do not directly update meter baseline.
-- - Any failure rolls back acceptance, invoice, trigger effects and audit in that transaction.

-- Identity and delegation constraints:
-- - The four-role-per-tenant uniqueness invariant remains authoritative; no duplicate
--   project_manager assignment is assumed or synthesized.
-- - If policy requires distinct reviewer and final acceptor humans, the reviewer identity
--   must be a separately evidenced user/account independently delegated under the existing
--   approved governance policy. The authorization source, scope, expiry/revocation behavior,
--   and effective permission must be verified from the actual schema and governance records.
-- - Do not infer this delegation from a profile row, a role label, a client parameter, or
--   service_role EXECUTE. Do not grant a broad role or table UPDATE as a workaround.
-- - If no valid independent reviewer identity can be proven, keep the workflow blocked at
--   Review/Final Acceptance; do not silently let the exception raiser or acceptor self-review.
-- - Separate workflow records remain mandatory even if policy explicitly permits the same
--   human to perform both stages in a particular non-exception case. That policy case must
--   be proven and tested; it is not a default assumption.

-- Final acceptance RPC signature and event table are deliberately unspecified. Do not promote
-- illustrative signatures/table names without schema match. Every SECURITY DEFINER function
-- must use SET search_path = '', qualified refs and least-privilege EXECUTE ACL.
-- The private invoice helper remains non-client-callable.

# PACK-01 — MRX Draft Engineering Pack

> **DRAFT — NOT APPLIED.** This directory is a design and test-draft artifact only. It is not a Supabase migration directory, is not referenced by CI, and must not be applied to any database.

## Provenance
- Base: `main` at `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.
- Working branch: `fix/pack-01-mrx-drafts`.
- Scope: PACK-01 M01–M05 and draft pgTAP contracts only.
- No production/database changes, Frontend/Edge Function changes, PR, merge, or deployment are authorized by this artifact.

## Files
- `00-source-dependency-audit.md` — source-grounded function, consumer, and trigger dependency review.
- `M01-meter-epoch-and-reset.sql` — epoch/reset/rollover data model draft.
- `M02-capture-and-exception-boundary.sql` — capture vs manual exception authorization and deferred side effects.
- `M03-review-and-final-acceptance.sql` — quality review and distinct final acceptance draft.
- `M04-atomic-invoice-and-meter-advance.sql` — invoice + meter-baseline transaction boundary.
- `M05-correction-and-settlement.sql` — append-only post-acceptance correction/settlement.
- `tests/pack01-authorization-and-atomicity.test.sql` — new pgTAP behavior/security contract draft.
- `tests/pack01-regression-contracts.test.sql` — regression contract draft for existing MRX contracts.

## Mandatory status
All SQL here is intentionally non-deployable design text. No names, columns, permissions, constraints, RPC signatures, triggers, or policies proposed here are approved implementation until matched against the complete current schema, all consumers, and an isolated local Supabase instance using CLI 2.54.1. No test in this folder has been run.

## Hard constraints
- Preserve DEC-01..05 as owner decisions.
- No `operations_officer` substitution. Manual exception authority is `operations_maintenance` + dedicated exception permission only; it must not inherit ordinary capture, review, or acceptance.
- Final acceptance is by `project_manager` within the authorized project scope.
- Preserve the existing four-role model; do not invent a fifth role.
- No direct update/delete of accepted historical readings or approved invoices.
- Capture is durable evidence only. No invoice or meter baseline advancement until final acceptance.
- Preserve current client retry/idempotency semantics, tenant timezone/business-date rules, invoice source-reading binding, tariff/household calculation, audit, and financial history.
- `FIX-01` remains pending `SU-567458`; `FTR-01..05` remain Safe Hold; PR #114/#105 remain prohibited; FIX-02 is not reopened; no V1 transition.
- Production remains Read-Only.

## Exit criteria before migration promotion
1. Full source/call-site inventory completed, including a complete scan of all repository blobs; GitHub code-search indexing was incomplete in this review.
2. All current schema objects, ACLs, RLS policies, triggers, constraints, indexes, and dependencies reconciled against the local clean migration chain and current production evidence.
3. Owner decision resolves distinct reviewer identity vs final approver identity within the four-role-per-tenant uniqueness invariant.
4. M01–M05 SQL is converted into ordered migrations only after the above.
5. Clean local Supabase boot with CLI 2.54.1, full migration chain, targeted pgTAP and regression tests, and client/API compatibility checks.
6. Explicit separate authorization before any database application outside the isolated local test database.

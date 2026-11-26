# PACK-01 — MRX Draft Engineering Pack

> **DRAFT — NOT APPLIED.** Design and test-draft artifacts only. This directory is not a Supabase migration directory, is not referenced by CI, and must not be applied to any database.

## Provenance
- Base: `main` at `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.
- Previous reviewed commit: `a6f709b6b14d2a28116478fed9ebb4f92ad1761e`.
- Scope: PACK-01 M01–M05, source audit, draft pgTAP contracts, owner resolution and local verification runbook.
- This revision changes documentation/drafts only. No application code, Edge Functions, `supabase/migrations/`, tests wired to CI, production database, PR, merge, or deployment is changed.

## Files
- `00-source-dependency-audit.md` — source dependencies, function ACL verification method, triggers and known gaps.
- `M01-meter-epoch-and-reset.sql` — epoch/reset/rollover design boundary.
- `M02-capture-and-exception-boundary.sql` — immutable capture identity and exception authorization.
- `M03-review-and-final-acceptance.sql` — separate quality review and final acceptance under the owner-approved identity policy.
- `M04-atomic-invoice-and-meter-advance.sql` — invoice issuance and meter baseline transaction boundary.
- `M05-correction-and-settlement.sql` — append-only correction/settlement.
- `tests/pack01-authorization-and-atomicity.test.sql` — pgTAP authoring checklist, not executable yet.
- `tests/pack01-regression-contracts.test.sql` — regression checklist, not executable yet.
- `LOCAL-VERIFICATION-RUNBOOK.md` — isolated local environment checks, source inventory and pgTAP execution/log capture.
- `tests/pack01-local-catalog-audit.sql` — ready-to-run, read-only PostgreSQL catalog/ACL/trigger audit for the local database; not pgTAP and not CI-wired.

## Owner-approved review/acceptance resolution (2026-11-26)
- Retain exactly the four canonical operational roles; do not add a fifth role or use `operations_officer`.
- `operations_maintenance` may raise a manual exception with the dedicated permission only; it cannot review its own exception or perform final acceptance.
- Quality `Review` and `Final Acceptance` remain distinct workflow stages and separately auditable events.
- Final acceptance is by `project_manager` within the verified project scope.
- Respect one role per tenant. Do not assume multiple `project_manager` users. A separate human reviewer is permitted only if an independently delegated user/account is evidenced and authorized under the approved governance policy.
- Do not infer delegation from a role label, profile row, client-supplied identity, or service-role execution. If valid independent reviewer authorization cannot be established, block the affected workflow rather than weakening least privilege.
- Whether a same-human exception is permitted in any non-exception workflow is not inferred; it requires explicit policy evidence and tests.

## Non-negotiable constraints
- Preserve PACK01-DEC-01..05.
- Capture must not issue an invoice or advance `meters.last_reading`.
- Accepted readings and approved invoices are immutable; corrections are linked append-only events.
- Preserve invoice source binding, unique source-reading index, tariff/household calculations, business-date/timezone behavior, audit and retry contracts.
- `FIX-01` remains pending `SU-567458`; `FTR-01..05` remain Safe Hold; PR #114/#105 remain prohibited; FIX-02 is not reopened; no V1 transition.
- Production and all non-local environments remain Read-Only.

## Evidence limits and blockers
1. Effective EXECUTE ACL, `private` schema reachability and every caller of `private.mizan_issue_invoice_for_reading` must be established in the isolated local DB; source excerpts alone do not establish reachability.
2. The governance authorization source for an independent reviewer/delegated account, including scope and revocation, must be identified from approved policy and actual schema. No identity is fabricated.
3. The offline conflict resolution requires a new immutable resolution capture identity linked to the original capture; current client source does not prove support.
4. Invoice helper date arguments, trigger side effects and all meter-baseline writers must be validated locally.
5. All object names/columns in M01/M03/M05 remain conceptual placeholders pending schema and consumer matching.
6. Existing pgTAP draft files are checklists, not executable tests. FTR-sensitive stateful tests remain on Safe Hold.

## Exit criteria before promotion
- Complete all-blob source/call-site scan; search-index results are incomplete.
- Verify current function ACLs, effective privileges, schema USAGE, RLS, policies, triggers, indexes, constraints and all baseline writers locally.
- Verify the delegated reviewer policy and prove actor identity separation where required.
- Complete clean local Supabase boot with CLI 2.54.1, full migration chain, targeted pgTAP, regression, negative authorization, retry, offline and API compatibility tests.
- Only then prepare ordered migrations under a separately approved scope. No non-local DB application without separate explicit authorization.

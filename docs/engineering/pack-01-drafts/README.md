# PACK-01 — MRX Draft Engineering Pack

> **DRAFT — NOT APPLIED.** Design and test-draft artifacts only. This directory is not a Supabase migration directory, is not referenced by CI, and must not be applied to any database.

## Provenance
- Base: `main` at `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.
- Review baseline: `fix/pack-01-mrx-drafts` at `b889e8aeacf9f9f883b6e026c59098e72a33cec1`.
- Scope: PACK-01 M01–M05, source audit, and draft pgTAP contracts.
- This revision changes documentation/drafts only. No application code, Edge Functions, migrations, tests wired to CI, production database, PR, merge, or deployment is changed.

## Files
- `00-source-dependency-audit.md` — source dependencies, function ACL verification method, triggers and known gaps.
- `M01-meter-epoch-and-reset.sql` — epoch/reset/rollover design boundary.
- `M02-capture-and-exception-boundary.sql` — immutable capture identity and exception authorization.
- `M03-review-and-final-acceptance.sql` — separate quality review and final acceptance; owner decision gate.
- `M04-atomic-invoice-and-meter-advance.sql` — invoice issuance and meter baseline transaction boundary.
- `M05-correction-and-settlement.sql` — append-only correction/settlement.
- `tests/pack01-authorization-and-atomicity.test.sql` — pgTAP authoring checklist, not executable yet.
- `tests/pack01-regression-contracts.test.sql` — regression checklist, not executable yet.

## Non-negotiable constraints
- Preserve PACK01-DEC-01..05.
- No `operations_officer` substitution.
- `operations_maintenance` may raise a manual exception using the dedicated permission only; no ordinary capture, review of its own exception, or final acceptance.
- Final acceptance is by `project_manager` in the authorized project scope.
- Preserve the four-role model; do not infer that multiple users may hold the same role in one tenant.
- Capture must not issue an invoice or advance `meters.last_reading`.
- Accepted readings and approved invoices are immutable; corrections are linked append-only events.
- Preserve invoice source binding, unique source-reading index, tariff/household calculations, business-date/timezone behavior, audit and retry contracts.
- `FIX-01` remains pending `SU-567458`; `FTR-01..05` remain Safe Hold; PR #114/#105 remain prohibited; FIX-02 is not reopened; no V1 transition.
- Production remains Read-Only.

## Explicit unresolved decisions / evidence
1. Current effective EXECUTE ACL and all callers of `private.mizan_issue_invoice_for_reading` are not established by the source excerpt alone. Run the catalog queries in the audit on the isolated local DB and reconcile every migration ACL.
2. The four-role-per-tenant uniqueness rule prevents assuming two distinct `project_manager` users. Owner must decide the quality-review actor and whether review and final acceptance require distinct human identities. No role assignment is invented here.
3. The offline conflict resolution needs a new immutable resolution capture identity linked to the original capture. Existing IndexedDB store and RPC contract do not currently prove support for that model; Frontend/API/DB work is outside this documentation-only revision.
4. The existing invoice helper's date arguments and trigger side effects must be validated against local schema and business rules before acceptance RPC design is finalized.
5. All object names/columns in M01/M03/M05 remain conceptual placeholders pending full schema and consumer matching.

## Exit criteria before promotion
- Complete all-blob source/call-site scan; search-index results are incomplete.
- Verify current function ACLs, effective privileges, RLS, policies, triggers, indexes, constraints and all baseline writers locally.
- Resolve reviewer/acceptor identity policy and offline resolution identity contract.
- Complete clean local Supabase boot with CLI 2.54.1, full migration chain, targeted pgTAP, regression, negative authorization, retry, offline and API compatibility tests.
- Only then prepare ordered migrations under a separately approved scope. No non-local DB application without separate explicit authorization.

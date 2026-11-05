# MIZAN AI — Baseline Audit & Closure Report
**Report date:** 2026-10-16  
**Status:** OPEN — Production readiness NOT APPROVED  
**Repository:** `m86781653-crypto/mizanafter`  
**Branch reviewed:** `main`  
**Reference HEAD recorded during the audit:** `dc84abdcfd35e72696e9d05a6ce76525e2c7f102`  
**Supabase project reference:** `dofteozulbjwnzofcfmo`

> **Evidence limitation:** This report consolidates the available read-only audit evidence recorded on 16 October 2026. It is not a claim that every check was rerun at the time this file was committed. Findings must be revalidated against the current repository, live database, and actual customer-facing deployment before closure.

## 1. Executive decision

MIZAN AI is **not approved for full production handover** on the evidence available. CI passing is useful but does not establish production security, correct tenant isolation, migration parity, safe financial workflows, offline reliability, or that the deployed customer-facing domain runs the reviewed repository revision.

The immediate priorities are:
1. Resolve and regression-test archived tenant/project access.
2. Restrict and validate PostGIS-related grants and callable functions.
3. establish the identity of the actual production Vercel project/domain and its deployed commit.
4. Resolve the production migration-ledger divergence through a controlled, schema-first reconciliation process.
5. Prevent destructive loss of customer-linked financial history and assess test/E2E data in production.
6. Verify the intended meter-reading review permissions against the approved product reference.

No application, production database, grant, migration-history, or deployment changes were made as part of the recorded audit. SQL inspection and permission probes were read-only/non-destructive.

## 2. Scope and evidence standard

The review covered the evidence available for:
- Git repository and CI workflow configuration.
- Product/reference governance and reference-parity status.
- A read-only production data snapshot.
- Selected authorization, database grants, migration history, financial deletion, OCR persistence, offline behavior, and role-provisioning paths.
- Available Vercel project/deployment metadata.

Finding labels:
- **Observed:** directly present in the inspected code/configuration/data snapshot.
- **Reproduced:** a non-destructive check demonstrated the behavior.
- **Risk / requires validation:** a credible failure mode identified in code, not established as an actual incident.
- **Unknown:** insufficient evidence to assert either success or failure.

This report does not certify complete application security, regulatory compliance, 99% operational reliability, or successful field-pilot performance.

## 3. Source-of-truth and reference governance

### 3.1 Product reference parity remains open

The repository contains:
- `docs/mizanbaseline/MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md`
- `MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md`
- `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.0.md`
- `decisions/2026-10-15-four-operational-roles.md`
- `official-reference-extracts/MIZAN_Decision_Log_Addendum_2026-10-15.md`

The recorded parity audit status is **OPEN**. The Word reference and Markdown representation do not yet have evidence of a formally completed line-by-line parity closure. The crosswalk is a navigation aid, not proof of parity. Until the owner formally closes this discrepancy, use the approved Word reference as the behavioral authority; do not silently substitute the Markdown version or infer requirements.

### 3.2 Four operational roles

The recorded 15 October decision identifies:
- `project_manager`
- `meter_reader`
- `collection_officer`
- `operations_maintenance`

A decision record alone does not prove that role provisioning, UI behavior, RLS/RPC authorization, and production user slots are implemented consistently. Validate all four end-to-end against the approved reference.

### 3.3 Evidence integrity

The previously circulated “50 subscribers field trial” memo is void and must **not** be cited as evidence. Available field testing has been very limited (reported as approximately one or two meters); do not describe MIZAN as having completed a full pilot. The Rural Water Authority Taiz letter supports permission/facilitation or possible adoption subject to success; it is not proof of a completed deployment or successful field trial.

## 4. Repository and CI findings

### 4.1 Recorded repository state

- Recorded HEAD: `dc84abdcfd35e72696e9d05a6ce76525e2c7f102`.
- Comparison with `6899f234fcc4206b7a87823cbf6c350d96765add` showed predominantly reference/documentation changes, not corresponding application or migration fixes.
- Commit reference: https://github.com/m86781653-crypto/mizanafter/commit/dc84abdcfd35e72696e9d05a6ce76525e2c7f102

Recheck HEAD before relying on this baseline; subsequent commits may have changed the state.

### 4.2 CI coverage gaps

Recorded observations:
- Main CI and the database-contract workflow passed for the tested scope.
- The repository contained 35 SQL test files, while the workflow ran 34.
- Missing from the workflow: `supabase/tests/029_governed_tariff_creation_contract.test.sql`.
- `package.json` did not define an `npm test` script.
- CI used `npm install --no-audit --no-fund`; use `npm ci` when a committed lockfile and the workflow design support deterministic installation.

**Interpretation:** passing CI proves only the checks actually run. It does not establish end-to-end UI/auth behavior, live schema parity, or the correctness of untested production workflows.

## 5. Production data snapshot

The following counts are from the recorded read-only snapshot and must be refreshed before cleanup or handover.

| Area | Recorded observation |
|---|---:|
| Tenants | 6 total: 1 active main tenant, 1 active sub-tenant, 4 archived sub-tenants |
| Projects | 5 total; 2 marked active, including one under an archived tenant |
| Profiles | 5 |
| Customers | 17 |
| Meters | 17 |
| Meter readings | 10 |
| Invoices | 10 |
| Payments | 1 |
| Wells / pumps / tanks | 1 / 1 / 1 |
| Production meters | 0 |
| Water production readings | 0 |
| Pump operation cycles | 0 |
| Faults / work orders | 2 / 2 |
| Audit logs | 137 |
| AI logs | 0 |

The Al-Misrakh water project contains subscriber/meter and billing-related records but no recorded water-production readings. The “Northern Rural Water” project was practically empty and its tenant was archived.

The snapshot also identified 10 customers with test/E2E-style names, 10 test-numbered meters, 10 invoices linked to those test customers, one payment linked to a test customer, and 10 meter readings referencing `e2e.invalid` image URLs. The `meter-readings` storage bucket was private and contained two objects at the time of inspection.

**Required handling:** classify these records with the data owner, assess audit and financial implications, take an approved backup, and prepare a reversible archive/cleanup plan. Do not delete or rewrite records directly during an audit.

## 6. Findings and risk register

### P0 — Immediate security or production-identity blockers

#### P0-01 — Archived tenant/project access
**Evidence:** The inspected `private.mizan_can_access_project` logic did not consistently require both tenant and project to be active. A non-destructive probe for a viewer associated with an archived tenant observed `tenant_status = archived`, `archived_project_access = true`, and one operational report row.

**Risk:** archived entities may remain reachable through a reporting path. Treat this as a tenant-isolation/access-control defect until corrected and regression-tested.

**Closure criteria:**
- Enforce active tenant and active project requirements in every relevant authorization branch.
- Add negative tests for archived tenant, archived project, cross-tenant access, direct RPC access, and report access.
- Verify authorized active-tenant paths still work.
- Review related functions and policies for equivalent bypasses.
- Obtain independent verification before production deployment.

#### P0-02 — PostGIS privileges and SECURITY DEFINER functions
**Evidence:** `public.spatial_ref_sys` had RLS disabled and showed SELECT/INSERT/UPDATE/DELETE privileges for `anon` and `authenticated`. Three `public.st_estimatedextent(...)` overloads were SECURITY DEFINER and executable by `anon`.

**Risk:** an unnecessarily broad database permission surface. The evidence does not by itself prove data exfiltration or exploitation.

**Closure criteria:**
- Review required access for each role and revoke unjustified table/function privileges, including relevant PUBLIC/default privileges.
- Review function ownership, search paths, and SECURITY DEFINER behavior.
- Add privilege-contract tests for anonymous and authenticated roles.
- Rerun Supabase Advisor and verify expected application behavior after the approved change.

#### P0-03 — Actual production deployment identity is unverified
**Evidence:** the accessible Vercel project was `mizan-water-insight`, linked to `Mofeed25/mizan-water-insight`, with a recorded production deployment dated 20 September 2026 at commit `9c4ab93ddbc04296602819bbc5598ef04ed44e66`. The expected `mizanafterv1` project or a project linked to `m86781653-crypto/mizanafter` could not be verified within the available access scope; attempts to inspect relevant deployment/team scope returned 404/403.

**Risk:** there is no evidence that the customer-facing production domain is running the reviewed source of truth.

**Closure criteria:**
- The owner identifies the actual production project and customer-facing domain.
- Verify repository linkage, production branch, build settings, environment-variable names (never expose secret values), and deployed commit SHA.
- Confirm the deployed revision corresponds to the approved repository state.
- Do not relink projects or deploy until identity and rollback procedures are confirmed.

### P1 — High-priority correctness, integrity, and operational risks

#### P1-01 — Meter-reading review authorization may not match the intended role
**Evidence:** `mrx_review_meter_reading` calls `private.mizan_can_write_project(project_id, 'meter_readings', 'update')`. The inspected permission mapping appeared to allow `meter_readings` only for `insert` with `meter.capture`. A non-destructive probe returned meter-reader insert=true and update=false.

**Risk:** the intended review workflow may fail for the intended actor. Do not solve this by granting broad UPDATE access without checking the approved product reference.

**Closure criteria:** identify the intended reviewer and permission from the authoritative reference; implement least-privilege authorization; test allowed and denied cases for all four operational roles.

#### P1-02 — Test/E2E-like records in production
See Section 5. These records may contaminate reporting and have financial/audit implications. Confirm ownership and purpose, backup first, then approve a reversible cleanup/archive plan. Do not delete directly.

#### P1-03 — Migration-ledger divergence
**Evidence:** 129 migration files in the repository versus 163 entries in production `supabase_migrations.schema_migrations`; only 16 migration version identifiers matched exactly in the recorded comparison.

**Interpretation:** the migration ledger diverges. This does **not**, by itself, prove every database object differs from the repository.

**Closure criteria:**
1. Obtain a schema-only production dump and securely preserve it.
2. Rebuild the repository schema from a clean local database using the documented migration process.
3. Compare tables, columns, types, constraints, indexes, functions, triggers, RLS policies, grants, extensions, and relevant configuration.
4. Explain every divergence and agree on a recovery/reconciliation plan.
5. Validate on a restored staging copy before any production operation.

**Prohibited before approval:** do not run `db push`, replay migrations against production, or manually rewrite the production migration ledger.

#### P1-04 — Customer deletion may cascade into invoice history
**Evidence:** `src/pages/CustomersPage.tsx` deletes a customer directly, and `invoices_customer_id_fkey` uses `ON DELETE CASCADE`.

**Risk:** deleting a customer may remove linked financial invoice history.

**Closure criteria:** prefer customer deactivation/archival; define retention and audit requirements; add tests proving historical invoices/payments remain intact. Any cleanup must be reviewed and reversible.

#### P1-05 — OCR metadata is validated but not persisted
**Evidence:** `WaterProductionPage.tsx` submits `p_detected_serial_number`, `p_ai_confidence`, and `p_ai_model`; the RPC validates these inputs, but the inspected INSERT into `water_production_readings` does not store them, and the table lacks corresponding columns.

**Risk:** the platform may lose OCR provenance needed to explain or audit a reading.

**Closure criteria:** design and approve persistence for the detected serial number, confidence, model/version, capture time, actor, raw/manual value as applicable, and evidence reference. Add schema and RPC contract tests before deployment.

#### P1-06 — Potential arrears double-counting; not proven as an incident
**Evidence:** `private.mizan_issue_invoice_for_reading` sums prior unpaid balances into `v_arrears` and includes arrears in the new invoice `grand_total`/balance.

**Risk:** old unpaid balances could be counted again if prior invoice balances remain outstanding. No new invoice was generated during this audit, so actual double-counting is **not established**.

**Closure criteria:** in an isolated test environment, test consecutive unpaid periods, partial payments, full payments, and invoice adjustments; document the intended accounting model and prove balances reconcile without duplicate debt.

#### P1-07 — Offline behavior not proven end-to-end
**Evidence:** static inspection of `public/mizan-offline.js` showed app-shell caching for `/` and `/index.html` plus OCR assets. The local-asset fetch path did not clearly cache first-fetched assets; installation may fail if an external OCR asset cannot be downloaded.

**Risk:** offline installation, capture, or synchronization may be incomplete.

**Closure criteria:** test on a real target device/browser with network loss and recovery, including login/session constraints, reading capture, photos, multiple queued records, retries, duplicate prevention, conflict handling, and visible sync status. Do not claim reliable offline operation until this passes without data loss or duplication.

#### P1-08 — SQL contract test omitted from CI
The workflow did not run `supabase/tests/029_governed_tariff_creation_contract.test.sql` although the file existed. Add it to the appropriate test workflow and confirm it executes in CI. Decide explicitly whether a separate `npm test` script is required; do not rely on an absent script.

#### P1-09 — Fourth operational role provisioning is incomplete/unproven
**Evidence:** the role catalog included `operations_maintenance`, but no production profile with that role was observed, and `private.subtenant_user_slots` had no slot for it in the recorded snapshot.

**Closure criteria:** reconcile the four-role decision with tenant slot limits, provisioning flows, UI role assignment, database authorization, and audit logging. Do not create a production user or expand privileges as part of this audit.

### P2 — Hardening and follow-up

- Supabase Advisor reported 28 foreign keys without supporting indexes. Review existing indexes and query plans before adding any index; prioritize by actual workload and constraints.
- Some tables in the `private` schema lacked RLS, but no direct grants to `anon`/`authenticated` were found on the tables checked. Do not infer public exposure from an RLS warning alone; verify schema usage, grants, ownership, and callable paths.
- Leaked-password protection was reported as disabled. Review the available Supabase Auth setting and enable it if supported and appropriate for the project.
- Advisor showed 29 SECURITY DEFINER functions executable by `authenticated`. The count alone is not a vulnerability. Review each function's purpose, grants, search path, input validation, tenant authorization, and data exposure.

## 7. Closure plan and verification gates

### Gate A — Confirm the baseline
- Refresh repository HEAD, workflow results, production schema snapshot, and deployment metadata.
- Confirm the approved Word product reference and close reference parity with an explicit crosswalk and owner sign-off.
- Record evidence links, timestamps, commands/queries, and outcomes for every check.

### Gate B — Close P0 security and identity blockers
- Fix archived tenant/project authorization in a branch.
- Tighten unjustified PostGIS table/function grants.
- Identify the real production Vercel project/domain and deployed SHA.
- Add regression tests and independent review.
- No production release until the fixes pass and rollback is prepared.

### Gate C — Protect data and accounting
- Produce an approved classification of test/E2E-like production data.
- Protect invoice/payment/audit history and replace destructive customer deletion with archival/deactivation.
- Verify arrears and invoice balance behavior in isolated tests.

### Gate D — Reconcile database safely
- Compare clean migration rebuild with a schema-only production dump.
- Produce an object-by-object discrepancy report.
- Validate the recovery plan on staging; obtain explicit approval before any production reconciliation.

### Gate E — Complete role and field workflows
- Test all four roles against approved permissions, tenant isolation, and separation of duties.
- Verify OCR provenance persistence.
- Execute realistic offline/online synchronization tests on target devices.

### Gate F — Release readiness
- Run full CI including all SQL contract tests, build/type/lint checks, security checks, and agreed end-to-end scenarios.
- Verify production deployment SHA and smoke tests against the intended domain.
- Confirm backup/restore and rollback procedures.
- Obtain owner acceptance of residual risks and a written release decision.

For every gate, record **PASS / FAIL / BLOCKED**, the evidence, reviewer, and date. A finding is not closed merely because code was changed; closure requires passing tests and evidence from the relevant environment.

## 8. Production change-control restrictions

Until the applicable gate is approved:
- Do not modify production data, RLS policies, grants, schema, migration history, or deployment linkage.
- Do not run destructive cleanup, customer deletion, migration replay, or production `db push`.
- Do not widen a role's permissions merely to make a workflow pass.
- Do not treat CI success, a letter of facilitation, or very limited meter testing as proof of complete production readiness.
- Preserve backups, audit logs, and financial history.

## 9. Final readiness statement

**Current decision: NOT APPROVED for full production handover.**

The available evidence indicates actionable access-control, permission-surface, deployment-identity, migration-governance, and data-integrity risks, plus unresolved verification gaps. This decision is intentionally evidence-based: it does not mean every suspected issue is a confirmed incident. Approval requires closure evidence for P0 findings and completion of the applicable P1 release gates.

**Report owner:** MIZAN AI project owner  
**Audit mode:** Read-only/non-destructive review  
**Change status:** No application, production database, grant, migration-ledger, or deployment changes performed by this audit.


## 10. Follow-up repository verification (after initial report creation)

This section records a subsequent read-only check of repository state. It does not imply that production systems were changed or that the original audit was fully rerun.

### 10.1 Workflow omission confirmed on current `main`

The current `.github/workflows/database-contract.yml` contains an explicit step for `supabase/tests/029_water_production_measurement_contract.test.sql`, but no step for the separate existing file `supabase/tests/029_governed_tariff_creation_contract.test.sql`. The governed tariff test file exists in the repository. This confirms that the latter contract is not explicitly invoked by this workflow.

**Next action:** add a dedicated workflow step in a reviewed change and verify the test passes in a clean local Supabase run. Do not treat the presence of the test file as evidence that CI executes it.

### 10.2 Customer deletion path confirmed

The current `src/pages/CustomersPage.tsx` contains a `handleDelete` path that calls `supabase.from('customers').delete().eq('id', id)`. Combined with the previously observed `ON DELETE CASCADE` relationship from invoices to customers, this remains a high-priority data-retention risk until the foreign-key behavior and intended archival workflow are independently rechecked against the current production schema and the UI path is replaced or constrained.

**Next action:** define a reversible deactivation/archive workflow and test that invoice/payment history remains preserved. No deletion or code change was made during this verification.

### 10.3 Offline cache path remains unverified in a real browser

The current `public/mizan-offline.js` caches the app shell and OCR assets during service-worker installation. A same-origin GET cache miss falls through to `fetch(event.request)` without an apparent cache write for that response; navigation responses are handled separately and written to `/index.html`. Static reading alone cannot establish whether the complete user workflow works offline.

**Next action:** perform controlled device/browser tests covering initial installation, loss of connectivity, reading/photo capture, queued submissions, reconnection, retries, and duplicate prevention. No claim of successful end-to-end offline behavior is made.

### 10.4 Development-branch divergence is a release-control blocker

The repository's `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md` identifies `feature/production-operational-governance-final` as the current implementation branch and states that its review PR is separate from `main`. A GitHub compare check between `main` and that branch reported the feature branch as **96 commits behind main and 0 commits ahead** at the time of that check. This is an unusual state that must be reconciled before any merge or deployment decision; do not infer which branch contains the intended releasable implementation from the branch name alone.

**Next action:** identify the intended PR and its head/base SHAs, inspect the complete diff and checks, confirm which branch contains the approved application changes, and determine whether the contract document is stale. Do not merge, rebase, force-push, or deploy based on this audit finding alone.

### 10.5 Scope boundary

These follow-up checks were read-only. They did not change application code, production database state, grants, migration history, or deployment configuration. Findings remain open until the relevant change is reviewed and verified in the appropriate environment.


### 10.6. Pull-request history resolves part of the branch ambiguity

Follow-up metadata inspection found:
- PR #64, `feat: finalize production operational governance and period reporting`, is **merged** into `main` (2026-09-30 16:04 UTC).
- PR #65, `feat: close production operational governance gaps`, is **merged** into `main` (2026-09-30 19:43 UTC).
- PR #65's description says merge was intentionally deferred until migration parity, security, E2E, and production verification were clean, but GitHub metadata confirms the PR was subsequently merged.

This means the delivery-contract sentence saying the review PR is still separate from `main` is stale or was not updated after the merge. The feature branch being 96 commits behind is therefore not, by itself, evidence that the PR changes are absent from `main`; those PRs are merged. The remaining release-control question is whether the merged changes satisfy their stated deferred verification conditions and whether the customer-facing production deployment points to the approved `main` SHA.

**Next action:** update the delivery contract's branch/status section only after confirming the intended active development branch and current release target. Review merged PR checks and production evidence; do not reopen or merge the stale branch just to make its tip match `main`.


### 10.7. Deployment status checks are not the same as production-domain verification

GitHub commit status metadata showed:
- On PR #65's merge commit `6d94de235b905a132c9d629d0b5aaa8651580360`, the `Vercel – mizanafterv1` status was **success**.
- The `Vercel – mizanafter` and `Vercel – mizanafter-gojh` statuses were **failure**; PR discussion records Vercel's `api-deployments-free-per-day` rate-limit error for deployment attempts.
- The later audit-document commit also showed a successful `Vercel – mizanafterv1` status, while the two other project statuses failed.

The connected Vercel tools did not expose the relevant projects/team or resolve the deployment by the status target identifier, so the live production domain, deployment target, and deployed application SHA remain **unverified**. A successful commit status alone is not proof that the domain used by water-project users serves that build.

**Next action:** an authorized owner must verify the production project, domain assignments, Git repository linkage, production branch, and exact deployment commit in Vercel. Confirm whether the rate-limited legacy projects are obsolete or still route live traffic before changing or deleting any project.


### 10.8. Repository mitigations found; production application remains unproven

A targeted inspection of current `main` found repository migrations for two previously recorded findings:
- `20260930210400_harden_postgis_metadata_dml_boundary.sql` revokes client-role privileges on PostGIS metadata tables and `st_estimatedextent` overloads.
- `20260930210600_align_four_operational_role_slots.sql` allows the canonical four operational role values in `private.subtenant_user_slots`.

These are **repository-level mitigations only**. Because the production migration ledger diverges from the repository, the audit cannot assert that either migration has been applied to production. Verify live privileges and role-slot constraints after schema/migration reconciliation; do not replay either migration blindly.

A separate review of `20260930210000_harden_production_measurement_capture_authority.sql` found that the capture RPC accepts and validates detected serial number, OCR confidence, and AI model metadata, but its INSERT into `public.water_production_readings` does not include those fields. The OCR provenance persistence finding therefore remains open in the current repository code, not merely unverified in production.

The existing production-readiness decision remains **NOT APPROVED** until the code-level issue is corrected and tested, and the production-only findings are independently verified against live state.


### 10.9. Dedicated reference-governance closure register created

A separate register is now available at `docs/mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md`. It records the current hierarchy, source inventory, known parity differences, closure work packages RG-01 through RG-06, and acceptance evidence. It does not claim that reference parity is closed.

### 10.10. Canonical execution prompt identity remains unverified

The repository contains `docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md`, and a matching Library copy was found. However, the exact canonical artifact named `MIZAN AI — MASTER EXECUTION PROMPT v2.0` was not located in the repository paths and Library searches reviewed during this pass. The agent execution contract must not be silently declared identical to, or a replacement for, the owner's v2.0 prompt.

**Required action:** locate and identify the canonical v2.0 prompt, or document an explicit owner-approved supersession. Until then, the closure register marks RG-01 BLOCKED / NOT VERIFIED. This is a reference-governance gap, not permission to invent replacement instructions.

### 10.11. Current reference-governance decision

The authority index, product crosswalk, parity audit, extracts, and four-role addendum provide a useful documented baseline, but formal synchronization remains open. The register separates the original owner sources from repository derivatives and current-state evidence. No product, application, database, production-data, grant, migration-ledger, or deployment changes were performed to address this documentation gap.


### 10.12. Canonical source-package inventory and duplicate identity verified

A read-only inspection of the owner's Library ZIP packages confirmed that `MIZAN_CORRECTED_REFERENCE_AND_AUDIT_SET.zip` contains the three official reference DOCX files (Master Reference v0.1, Current System Baseline v0.1, Decision Log v0.1) and a separate fourth artifact, `04_FINAL_AUDIT_VALIDATION_AND_CLOSURE_REPORT.md`. The report is not a fourth official reference.

The three prefixed DOCX files were SHA-256 compared with the unprefixed Library copies; each pair is byte-identical. The inspected Product Reference v1.0 DOCX copies in the Library are also byte-identical to one another. These checks resolve duplicate-copy identity for the inspected Library files but do not establish that the repository's extracted mirrors preserve all Word semantics or that the owner source has been synchronized with D-012.

The separate `MIZAN_AGENT_PACKAGE_v1.0.zip` contains Product Reference v1.0 in DOCX and Markdown, `MIZAN_Agent_Execution_Contract_v1.0.md`, and `START_HERE.md`; it does not contain the exact `MIZAN AI — MASTER EXECUTION PROMPT v2.0`. RG-01 remains blocked/not verified. The execution contract must not be substituted for the missing canonical prompt without an explicit owner decision.

No original Library files or production systems were modified.

### 10.13. Product-reference crosswalk correction — 2026-10-17

The full 25-page owner Library `MIZAN_Master_Product_Reference_v1.0.docx` was read through pages 22–25 and compared with the repository Markdown heading inventory. This identified an error in earlier crosswalk conclusions: DOCX sections 17–19 are present as top-level sections, and the DOCX contains the P0-01–P0-22 and P1-01–P1-15 catalogs as well as the P2 policy. The prior statements that these were absent from the DOCX extraction are withdrawn. Both formats contain gates 0–7 in section 18; DOCX section 15 separately specifies execution stages 0–8 and the 100% completion gate. The crosswalk was corrected in commit `5c7af63cfb8ef4e00e5b574a46e54dc85acf3dc7`. Semantic parity remains OPEN for exact wording, tables, acceptance criteria, and RTL/LTR extraction review. This correction does not certify implementation or production readiness.

### 10.14. Vercel status evidence and scope limitation — 2026-10-17

Read-only inspection of the combined GitHub status for commit `478879c4fd0f2404f7b80a7b455948d05e4e88c4` returned: `Vercel – mizanafter` failure; `Vercel – mizanafter-gojh` failure; `Vercel – mizanafterv1` success. The deployment links reference Vercel scopes `nezarmofeedalsalami-9484s-projects` and `mofeed1`. Calls to inspect deployment details and list deployments returned HTTP 403 because the connected Vercel identity is not authorized for those scopes. Thus, check statuses are verified but failure causes, source commit SHAs, and canonical production identity remain unverified. A red status alone does not establish that the application build failed. No Vercel setting, deployment, domain, or project linkage was changed. The owner must provide authorized access or confirm the canonical project and scope before deployment remediation.

### 10.15. Database-contract workflow coverage — verified 2026-10-17

A read-only reinspection of `.github/workflows/database-contract.yml` at blob `37a30d90585848081ec40a7b2a9e989161f0223a` found 34 explicit `supabase test db` invocations. The repository also contains `supabase/tests/029_governed_tariff_creation_contract.test.sql` (blob `4310ca53eb5e767fee2a422e953d93eb194a2cc5`, declares `plan(12)`), but that file is not invoked by the workflow. This confirms the previously identified CI coverage gap. The workflow does invoke `029_water_production_measurement_contract.test.sql`; the similarly numbered test files must not be confused. `package-lock.json` is present, while `package.json` defines no `test` script. No workflow or application files were changed during this audit. Recommended controlled remediation: add an explicit invocation for the governed tariff-creation contract, then validate the full clean local Supabase chain and review the resulting CI run before treating the gate as closed.


## 10.16. Follow-up engineering checkpoint — 2026-10-17 (read-only verification; PRs remain unmerged)

This section supersedes earlier status snapshots only for the exact commits and workflow runs listed below. It does not close the audit or approve production readiness.

### PR #80 — archived project/tenant access

- PR: https://github.com/m86781653-crypto/mizanafter/pull/80
- Head: `8766499209bfa9fa4da2ba45426ca90421c02a54`; draft/open, not merged.
- `MIZAN CI` run 39041955831: success.
- `database-contract` run 39041956062: success, including the new project lifecycle behavior contract.
- Combined status on this exact commit: `Vercel – mizanafterv1` success; two other Vercel contexts fail. The two non-canonical project contexts are not treated as production evidence; deployment details remain inaccessible.
- Decision: **keep draft pending review against the canonical reference and the access matrix**. CI success supports the proposed fix but does not authorize production migration or prove the live database changed.

### PR #79 — PostGIS ACL and governed tariff contract coverage

- PR: https://github.com/m86781653-crypto/mizanafter/pull/79
- Head: `b6d317e1e10ee9f63cfe9dc95f2a8f90f1a1d411`; draft/open, not merged.
- `MIZAN CI` run 39028936566: success.
- `database-contract` run 39028936642: failure at `033_extension_schema_security_contract.test.sql`; assertions 4–9 fail because API roles retain execution on three `public.st_estimatedextent` overloads.
- Read-only production inspection found the functions owned by `supabase_admin`; the connected migration role `postgres` is not a superuser, and the ACL still grants EXECUTE to PUBLIC, `anon`, and `authenticated`. The logs warn that privileges could not be revoked.
- Decision: **do not merge as a completed security fix**. Keep the assertions intact and investigate a supported ownership/extension ACL remediation. No production grant was changed.

### PR #81 — preserve customer and invoice history

- PR: https://github.com/m86781653-crypto/mizanafter/pull/81
- Head: `cf4ad697f76c40e7bf3afe5e5dfa07a891ad91ac`; draft/open, not merged.
- `MIZAN CI` run 39044832045: success.
- `database-contract` run 39044831892: success, including `047_customer_history_delete_contract.test.sql`.
- The proposed changes remove the direct customer-delete action, remove the customer DELETE policy, and change the invoice-to-customer foreign key from cascade to restrict. The existing suspend/reactivate action remains in the UI.
- Decision: **retain as a candidate fix, but do not merge yet**. Review the exact reference requirements and all deletion/update policies, confirm no approved workflow depends on deletion, and strengthen the contract so it verifies the effective deletion boundary rather than relying only on a policy name. Successful CI is not a substitute for that review.

### Reference authority and unresolved reference gaps

Use the existing authority order in `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md`:
1. Owner Decision Log plus explicit newer owner decisions.
2. `MIZAN_Master_Reference_v0.1.docx` for intended product behavior and boundaries.
3. `MIZAN_Current_System_Baseline_v0.1.docx` for dated observed state, requiring re-verification.
4. `MIZAN_Master_Product_Reference_v1.0.docx` as a supplementary reference.
5. Its Markdown derivative only as a readable mirror until semantic parity is closed.
6. `MIZAN_Agent_Execution_Contract_v1.0.md` for execution discipline, not as a substitute for the missing canonical `MIZAN AI — MASTER EXECUTION PROMPT v2.0`.

Open reference conditions:
- Product Reference DOCX/Markdown semantic parity remains OPEN for exact wording, tables, workflows, acceptance criteria, exceptions, and RTL/LTR presentation.
- D-012 (four operational roles) remains a separate repository addendum until transcribed into the owner-maintained Decision Log or superseded by a formally versioned owner decision.
- The completed canonical MASTER EXECUTION PROMPT v2.0 remains not located/verified; the Agent Execution Contract is not presumed equivalent.
- A code change must be tied to a reference requirement or a verified defect that is necessary to meet the intended behavior. A passing test does not by itself establish reference conformance.

### Current decision

Production readiness remains **NOT APPROVED**. PRs #79, #80, and #81 are drafts and remain unmerged. No production migration, grant change, customer-data deletion, or deployment configuration change was performed in this checkpoint. Next priorities: finish reference-linked review of #80 and #81; diagnose #79 at the extension ownership/privilege boundary; then continue the remaining baseline risks using the same evidence-first process.


### 10.17. Follow-up while this report PR is open — 2026-10-17

- PR #81 was strengthened at commit `8f9a2a3f75cd2c4fa0a7c6bc4fd44d7ef0236a9e`: its customer-delete contract now checks for any permissive DELETE/ALL RLS policy applicable to PUBLIC, `anon`, or `authenticated`, rather than checking only one policy name. `MIZAN CI` is green on this commit; `database-contract` run 39048853760 remained in progress at the latest observation while starting local Supabase. Do not mark the updated contract green until that run completes.
- PR #83 (https://github.com/m86781653-crypto/mizanafter/pull/83) was opened as a separate draft to add the existing governed-tariff creation test to CI without carrying PR #79's failing PostGIS remediation. Its CI result has not yet been verified. This isolates a valid coverage improvement from an unproven security fix.
- The latest Library search for the exact canonical `MIZAN AI — MASTER EXECUTION PROMPT v2.0` returned the Agent Execution Contract v1.0 and unrelated/older artifacts, but did not establish the exact canonical v2.0 prompt. RG-01 remains BLOCKED / NOT VERIFIED. Do not substitute a similarly named file.
- These are incremental report updates, not closure. PR #82 remains a draft documentation PR; the report must be reviewed and its own checks completed before merge.


### 10.18. Regression findings from newly added contracts — 2026-10-17

- PR #81's clean-chain run 39048853760 failed its strengthened test 047. The test exposed that dropping only the specifically named `mizan_tenant_delete` policy is insufficient in a fresh migration chain: the migration log said that policy name did not exist, while the effective-policy assertion still found a permissive customer DELETE/ALL policy. The migration was revised at head `f59e9e2571f99e3857ba0efee560b8d6509048e6` to remove all permissive customer DELETE/ALL policies applicable to PUBLIC, `anon`, or `authenticated`, regardless of legacy name. This is a candidate correction only; the CI run for the revised head has not yet been verified. Keep PR #81 draft.
- PR #83's first CI run 39049003879 failed at the newly enabled existing tariff contract, assertion 3: `tariff creation RPC pins an empty search_path`. The migration defines `SET search_path = ''`, but the test used a brittle substring against `pg_get_functiondef` formatting. The test was updated at head `4aab4656012d80fdc48fb2d36980eefe62b64243` to inspect the function's `proconfig` setting instead. This correction is not yet CI-verified. Do not merge PR #83 until the full clean-chain run passes; if the corrected assertion still fails, inspect actual `proconfig` and migration state rather than weakening the security contract.
- PR #82 (this report update) is still draft. Its latest recorded report content is on the PR branch; any further changes must be recorded there and rechecked before the final handover report.


### 10.19. Reference-led discovery: periods, accounting, reporting, and AI — 2026-10-17

Scope of this checkpoint: read-only inspection of the authoritative product reference on `main`, selected current source files on `main`, and the live Supabase schema/table inventory for project `dofteozulbjwnzofcfmo`. No production writes or migrations were performed.

#### Controlling product requirements verified in `MIZAN_Master_Product_Reference_v1.0.md`
- Section 5 (full operating cycle): opening state must be sourced and include continuing operational conditions, quantities, balances, open cases, and relevant asset state; events and computable results update during the cycle; close fixes a historical period result; continuing states roll into the next opening; unresolved cases remain open; non-continuing items do not roll forward.
- Accounting separation: water operations/usage accounting and financial accounting are conceptually separate, linked where operational activity creates a financial effect.
- Section 6 (information model): preserve source, event/record/verification/approval times when different; avoid duplicate independent truth; important results must retain traceability to their source and transformation.
- Section 7 (intelligence and automation): select deterministic rules for known rules, statistical algorithms for known calculations, predictive models only with suitable data, and generative models for language/document/image tasks. Preserve evidence, extracted values, verification status, model/version/context, and human review where applicable. AI confidence alone is not approval.
- Section 11 (reporting): every important number needs a definition, period, context, source, calculation method, and quality status; a closed-period report must not change just because current state changes.
- Workflow specifications 15–17 require a traceable period report, closure with classification of ended/continuing/open states, and a next-period opening linked to prior results.
- P0-07 through P0-10 require live state updates, historical immutability, period close, and traceable opening state; P0-13 requires correct entitlement/payment/balance; P0-20 requires end-to-end testing from opening through close and next period. Quality gate 3 requires that full-cycle proof.

#### Live-schema observations (inventory metadata; not a full behavioral proof)
- `public.invoices` exists with `billing_period_start/end`, `previous_balance`, `grand_total`, `amount_paid`, `balance`, tariff version, and `calculation_snapshot`; inventory reports 10 rows.
- `public.payments` exists with invoice/customer links, amount, approval state, recorded/approved/rejected actor/time fields and client payment idempotency field; inventory reports 1 row.
- `public.meter_readings` includes source reading, AI extraction/confidence/model, anomaly and quality-review fields; inventory reports 10 rows.
- `public.kpi_snapshots` exists with period/start/end, production/consumption/NRW/revenue/collection/outstanding balance and completeness fields; inventory reports 0 rows.
- `public.ai_logs` exists with operation/model/prompt version/input/output summary/confidence/duration/success/error/project fields; inventory reports 0 rows at this inspection.
- Production measurement tables `water_production_meters`, `water_production_readings`, and `pump_operation_cycles` exist but each showed 0 rows in the inspected inventory. The source UI `src/pages/WaterProductionPage.tsx` calls local OCR and passes detected serial, confidence and model parameters to `mizan_capture_water_production_reading`; the inspected production table inventory for `water_production_readings` has no corresponding detected-serial/confidence/model columns. This is a confirmed schema/source mismatch requiring a controlled follow-up, not proof of every possible AI capability being absent.
- `src/pages/CustomersPage.tsx` contains direct deletion of `customers`; PR #81 proposes to block this and preserve financial history but remains unmerged.

#### Critical live Supabase advisor observation
The Supabase table inventory/advisor reported RLS disabled on four tables: `public.spatial_ref_sys`, `private.subtenant_user_slots`, `private.admin_password_reset_tokens`, and `private.customer_household_history`. It classified this as critical and warned that the API roles may be able to access these tables. This must be independently checked against effective grants, schema exposure, and intended access before remediation. Do not blindly apply `ENABLE ROW LEVEL SECURITY`: the advisor explicitly warns that enabling RLS without appropriate policies can block legitimate access. No remediation was applied in this checkpoint.

#### Accounting behavior remains unproven
The current inventory and existing tariff test prove the presence of tariff calculation and invoice/payment structures, not that period close/open, arrears, partial payments, adjustments, duplicate prevention, and historical report immutability work end to end. The prior audit records a potential arrears double-counting path in `private.mizan_issue_invoice_for_reading`, but no incident was proven. Required next step is to inspect the exact live function definition and run isolated tests for consecutive unpaid periods, partial/full payment, adjustment, idempotent re-issue, and reconciliation before making a behavioral claim.

#### AI/analytics behavior remains unproven
The existence of `ai_logs`, OCR fields on `meter_readings`, and `kpi_snapshots` is evidence of schema provisions only. Zero rows in `ai_logs` and `kpi_snapshots` at this inspection do not prove that all AI/analytics code is absent; they do mean the inspected data does not demonstrate recorded AI operations or generated KPI snapshots. Follow up by tracing the source callers, RPC definitions, writes, readers, authorization scope, evidence provenance, evaluation/quality controls, and links from alerts/analysis to actions and outcomes.

Classification for these items remains: requirement present in reference; schema/code components partially present; end-to-end implementation and behavior NOT VERIFIED. This section records a read-only checkpoint and does not close any finding.


### 10.20. Live function-definition trace — invoice arrears and production OCR provenance — 2026-10-17

Read-only SQL inspection of live Supabase project `dofteozulbjwnzofcfmo`; no writes or migrations performed.

#### Invoice arrears: concrete logic risk found
Live function `private.mizan_issue_invoice_for_reading(p_reading_id uuid, p_period_start date, p_period_end date)` contains all of the following:
- Returns an existing invoice if one already has the same `source_reading_id` (idempotency for the same source reading).
- Computes `v_arrears` as the sum of positive `balance` values across all invoices for the customer/project where `status <> 'paid'`.
- Sets `v_grand_total := v_current_charge + v_arrears`.
- Inserts the new invoice with `previous_balance = v_arrears`, `grand_total = v_grand_total`, `amount_paid = 0`, and `balance = v_grand_total`.

This code path creates a concrete double-counting risk across consecutive unpaid invoices: because an earlier invoice's balance already includes arrears carried into that invoice, summing every unpaid invoice balance can include the same older debt more than once in a later invoice. This is a code-level finding; it has not been confirmed with a write-based behavioral test against production, and no production data was changed. Do not call it a reproduced production incident. Next safe step: create a deterministic isolated database test/fixture with rollback in CI covering (a) two consecutive unpaid invoices, (b) three consecutive unpaid invoices, (c) partial payment followed by next invoice, (d) fully paid prior invoice, and (e) retry of the same source reading. Assert both invoice totals and total customer liability reconcile to original charges minus actual payments, with no duplicated arrears. Do not patch the live function until the test defines the intended accounting behavior and passes on the current implementation as a failing regression test.

#### Production reading OCR provenance: confirmed write omission
Live `public.mizan_capture_water_production_reading(..., p_detected_serial_number, p_ai_confidence, p_ai_model)` validates that confidence is 70–100, model is nonblank, and detected serial matches the registered production meter. However, the function's INSERT into `public.water_production_readings` writes reading/time/phase/image/GPS/captured_by/notes and does not persist the detected serial, confidence, or model values. This confirms a live function/schema provenance gap for this path. The next step is to trace table columns, caller contract, audit log coverage, and reference requirements, then prepare a migration/test in a branch; no live change is authorized by this finding alone.

#### Period lifecycle objects
The inspected live schema inventory includes invoices with billing-period dates and calculation snapshot, payments, KPI snapshots, production readings, and pump operation cycles. The targeted function inventory did not identify a dedicated period-close or next-period-opening function by name. This is not sufficient to conclude that period close/open behavior is wholly absent; verify all migrations, triggers, scheduled jobs, and application-level orchestration before making that claim.

#### Classification
- Invoice arrears: **specific code-level risk identified; end-to-end behavior not yet reproduced in an isolated test**.
- Production OCR provenance: **write omission confirmed in live function definition**.
- Period close/open: **not yet verified**.
- AI/analytics end-to-end orchestration: **not yet verified**.


### 10.21. Follow-up trace: payment approval, pump cycles, and period-object inventory — 2026-10-17

Read-only inspection of live Supabase function definitions and `information_schema`; no production writes performed.

#### Payment recording and approval path
- Two live overloads of `public.mizan_record_payment` exist, including a newer signature with `p_client_payment_id uuid`. Both use an invoice row, authorization checks, reject non-positive amounts, count pending payments when determining available invoice balance, and insert a payment as pending.
- The newer overload obtains an advisory transaction lock scoped to invoice ID, checks `client_payment_id` for retry idempotency, and then inserts the pending payment. The older overload has a separate signature and remains present. The intended application call target and whether the older overload is still needed must be confirmed before any cleanup.
- `public.mizan_review_payment` requires `collection.approve`, checks project update authorization, prevents self-approval, only processes pending payments, requires a reason for rejection, and on approval updates invoice `amount_paid`, `balance = max(grand_total - amount_paid, 0)`, and status (`paid` if balance zero, otherwise `partial`). This confirms a code path for approval-based invoice balance updates; end-to-end concurrency and reconciliation tests remain unverified.

#### Production cycle path
- `public.mizan_capture_water_production_reading` validates authentication, `water.production.capture`, nonnegative reading, allowed capture phase, OCR confidence (70–100), nonempty model, and meter serial match. It inserts a row into `water_production_readings` with the reading, time, phase, image/GPS, actor and notes, but not detected serial, AI confidence, or AI model.
- `public.mizan_start_pump_operation_cycle` creates a running cycle from a valid pending start reading and rejects a second running cycle for the same pump.
- `public.mizan_stop_pump_operation_cycle` validates a pending stop reading, computes production from the stop/start meter values, updates the cycle to completed, and marks both readings accepted.
- This is evidence of a pump-cycle production measurement workflow, not evidence of a period close/open ledger or a complete water balance between production, distribution, and customer consumption.

#### Period lifecycle inventory
The live base-table name scan returned `invoices`, `payments`, `kpi_snapshots`, `pump_operation_cycles`, `ai_logs`, and maintenance work orders among matching names; it returned no base table whose name contains `period`, `close`, `opening`, or `settle`. This name-based scan does not rule out period orchestration in functions, triggers, application code, or external scheduled jobs. A full source/migration/trigger/job trace is still required before concluding whether close/open is absent.

#### Accounting risk status refined
The invoice issuance function's arrears sum across all non-paid invoice balances, then embeds that sum in a new invoice's previous balance, grand total and balance. The code path is confirmed. The repeated-arrears scenario remains a concrete risk, not yet a reproduced test result. No live data was changed.


#### Production OCR evidence cleanup path in the UI
In `src/pages/WaterProductionPage.tsx`, the UI uploads an image, successfully calls `mizan_capture_water_production_reading` (which inserts a database reading row), and then calls the start/stop cycle RPC. The surrounding catch handler removes the uploaded image from Storage whenever any later step throws. Therefore, if the reading insert succeeds but the subsequent cycle start/stop call fails, the database reading can remain while its referenced image is deleted. This is a source-code control-flow finding; it has not been reproduced in production. It requires an isolated failure-path test and a reversible correction that preserves evidence or explicitly rolls back the reading/cycle transaction. No production data or storage objects were changed.


### 10.22. Continuation checkpoint — reference P0 lifecycle and PR status refresh — 2026-10-17

#### Exact controlling requirements re-read from `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md`
The following requirements are explicit:
- P0-07: update current state when reliable information becomes available, without waiting for period close.
- P0-08: do not rewrite established historical results merely because current state changes.
- P0-09: close a period by fixing its results and identifying continuing states.
- P0-10: build the next period's opening from continuing results with traceable sources.
- P0-13: correct entitlement, collection, and balance where linked to an operational event.
- P0-20: end-to-end test the full cycle from opening through close and the following period.
- P0-21: material AI actions require human review or a suitable alternative control.
- P0-22: every critical result must be traceable to its source and key inputs.
These are product requirements, not proof that implementation exists.

#### Current PR states retrieved from GitHub
All five reviewed PRs remain open, unmerged, and draft:
- #79 `b6d317e1…`: `MIZAN CI` passed; `database-contract` failed on PostGIS ACL assertions 4–9. The PR description states the proposed ACL remediation is not working. Decision: do not merge; retain assertions and investigate the extension owner/privilege boundary.
- #80 `87664992…`: both `MIZAN CI` and `database-contract` passed. The access-control change remains draft pending review against the authoritative access matrix and the actual clean-room behavior test. Not applied to production.
- #81 `f59e9e25…`: both CI workflows passed. The proposed change disables customer deletion, removes the authenticated DELETE policy, and changes invoice FK deletion behavior to RESTRICT. Remains draft pending migration/test/UI diff review. Not applied to production.
- #82 `ce9caee2…`: both CI workflows passed. The audit report remains a draft; this does not mean its findings are closed.
- #83 `4aab4656…`: both CI workflows passed. It isolates tariff test coverage from the failing PostGIS remediation in #79. Remains draft pending final workflow/diff review.

#### Accounting and period implementation status
- Live invoice issuance code computes prior arrears from the balance of all invoices with status other than `paid`, then adds that sum to the next invoice's current charge and writes it to the new invoice's `previous_balance`, `grand_total`, and `balance`. This is a code-level repeated-arrears risk; no isolated behavioral test has yet been run. No production data was modified.
- Live payment approval code updates `amount_paid`, `balance`, and invoice status upon approval. This is evidence of an implemented path, not proof of full cross-period reconciliation.
- The inspected live schema contains no base table named for period/close/open/settlement. Name inventory alone cannot prove lifecycle orchestration absent.
- No write-based tests have been run against production. Any behavioral proof must use isolated CI fixtures/transactions and must not mutate customer data in production.

#### Next verification gate
Before implementing an accounting correction, add a deterministic regression test in the repository's existing database-contract test harness that uses isolated fixtures and rolls back. The expected accounting contract must be derived from the approved product reference and the existing tariff/invoice rules; where the reference does not define a financial policy, mark it as an owner decision rather than inventing one. Required cases: repeated invoice issuance for one reading, consecutive unpaid invoices, partial payment followed by another invoice, full payment followed by another invoice, and rejected/pending payments. Verify total liability and invoice balances reconcile without counting the same debt twice.
For period close/open, continue searching application source, migrations, triggers, and scheduled jobs before claiming presence or absence. For AI, trace caller -> RPC -> persisted evidence -> authorized consumer/report -> review/action -> outcome, and classify each link separately.


### 10.23. Source trace of operational reporting and AI Copilot — 2026-10-17

Read-only source inspection on `main`; no production writes or schema changes.

#### Reporting and water-balance lineage
- `supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql` defines `public.mizan_water_balance` using completed `pump_operation_cycles` grouped by Yemen local date (`Asia/Aden`) and consumption from `meter_readings` with quality statuses `not_required`, `confirmed`, `accepted`, or `approved`. Its gap is production minus recorded meter consumption.
- The same migration replaces `public.mizan_operational_report(project_id, period_start, period_end)` to use Asia/Aden boundaries and meter readings for recorded consumption, aligning its consumption source with the view.
- The report returns period-scoped production, consumption, invoice counts/amounts, approved collections, readings/anomalies, faults, maintenance, and service interruptions. `current_outstanding_amount` intentionally sums current balances of all non-paid invoices for the project, without filtering those invoices by the requested report period. Consumers must preserve the distinction between a period metric and a current-state metric.
- The report's `water_balance_is_comparable` is based on existence of production and qualifying consumption records; this is an availability indicator, not a proof that both datasets cover equivalent physical/time scopes or that the gap represents leakage.
- `supabase/tests/034_governed_operational_reporting_contract.test.sql` verifies RPC existence, security-invoker behavior, access grants, source query patterns, and Yemen timezone boundary. It does not test numeric reconciliation across known fixture values or closed-period immutability.

#### AI Copilot actual behavior
- `supabase/functions/mizan-copilot/index.ts` authenticates the user, validates project access, retrieves current project metadata, counts of active customers/meters, up to 1,000 meter readings, open faults/interruption lists (up to 20 each), wells, and calls `mizan_operational_report` for the current calendar year in Yemen time.
- It assembles those values into a JSON context and sends the user's question plus that context to Google Gemini model `gemini-3.8-flash`, with instructions to answer in Arabic from supplied data, not invent figures/names/causes, say when data is insufficient, make no changes, and not label the production-consumption gap as confirmed leakage.
- It logs the question/answer through `mizan_log_ai_interaction`. The database logging RPC writes operation/model/input summary/output summary/success/error/user/project; confidence and duration are currently passed as NULL by that RPC.
- `supabase/tests/037_ai_audit_write_path_contract.test.sql` verifies the AI logging RPC and privilege boundary. It does not verify model answer accuracy, source citations, prompt-injection resistance, numerical reconciliation, evaluation benchmarks, or follow-up action/outcome.
- This establishes an implemented AI question-answering/summary path grounded in a selected live data context. It does not establish a predictive forecasting model, optimization engine, automated decision engine, or an end-to-end AI recommendations-to-outcomes loop. No such capability is asserted without further evidence.

#### Evidence classification
- Yemen-local reporting boundaries and the current water-balance data sources: **present in source; contract-tested at structural/query-pattern level; numerical behavior still needs fixture tests**.
- AI Copilot context assembly, Gemini call, and logging path: **present in source; authorization/logging contract exists; answer quality and numerical fidelity not yet verified**.
- Historical closed-period snapshots and next-period opening/roll-forward: **not established by this trace**.
- KPI snapshots table exists in the live schema inventory, but the inspected Copilot and reporting code uses the live report RPC; a snapshot-generation/consumption lifecycle was not established here.


---

### 10.24. Current release-gate checkpoint — 2026-10-19

This is a dated evidence update, **not an audit-closure declaration**. All production inspection in this section was read-only. No production data, schema, grants, migration history, or deployment configuration was changed.

#### MRX durable capture and synchronization

- PR [#96](https://github.com/m86781653-crypto/mizanafter/pull/96), current head `68cded6dd52c25e2471dcd031399f66ba6019aca`, remains open and unmerged.
- [MIZAN CI run 39262225671](https://github.com/m86781653-crypto/mizanafter/actions/runs/39262225671): passed; seven Chromium runtime tests passed against the existing sync module and real browser IndexedDB.
- [Database-contract run 39262225572](https://github.com/m86781653-crypto/mizanafter/actions/runs/39262225572): passed on the clean local Supabase migration chain, including MRX retry-after-deactivation, meter business-date, and audit-event contracts.
- The approved Vercel context `mizanafterv1` reports success for this PR head. This is a PR-associated status and is not by itself proof that this SHA is the live production deployment.
- The test suite now covers committed RPC response loss/reload retry, lost storage-upload response, persistent meter-state rejection without fabricated success, IndexedDB transaction-abort behavior, and automatic retry after reconnection. These tests use mocked Supabase HTTP behavior; they are not a disposable-Supabase integration test of actual invoice side effects.

#### Production migration-history reconciliation — read-only

- Repository `main`: 132 timestamped SQL migration files.
- Linked production project `dofteozulbjwnzofcfmo`: 163 migration-history rows; latest recorded version `20261001152927`.
- A filename-normalized inventory matched 90 repository filenames to live history names, leaving 42 repository filenames and 73 live history names unmatched by that normalization. This is an inventory, not proof of semantic equivalence or proof that any migration is safe to replay; several live names encode renamed/reconstructed migrations.
- The live schema contains `meter_readings.business_date`, `meter_readings.client_capture_id`, `meter_readings.ai_detected_meter_number`, and `audit_logs.event_id`. PR #96 adds forward migrations/tests to make the relevant clean-chain contracts reproducible. Those migrations have **not** been applied to production.
- Issue [#87](https://github.com/m86781653-crypto/mizanafter/issues/87) remains a release blocker. Do not run `db push`, repair migration history, or replay pending migrations until a complete object/definition/ACL comparison and a reviewed reconciliation plan exist.

#### PostGIS privilege boundary — release-blocking

Fresh read-only checks show that `public.spatial_ref_sys`, `public.geography_columns`, and `public.geometry_columns` are owned by `supabase_admin`, with RLS disabled and effective SELECT/INSERT/UPDATE/DELETE privileges for both `anon` and `authenticated`. The three `public.st_estimatedextent` overloads remain `SECURITY DEFINER`, owned by `supabase_admin`, and executable by both client roles.

The SQL session is `postgres`, not superuser, and not a member of `supabase_admin`. PR #97's ordinary-role REVOKE approach was closed after clean-database CI demonstrated it could not remove these owner-granted privileges. Issues [#84](https://github.com/m86781653-crypto/mizanafter/issues/84) and [#85](https://github.com/m86781653-crypto/mizanafter/issues/85) require a supported, authorized Supabase/platform-owner remediation path. Do not merge a repeated SQL-only variant or claim the exposure is fixed.

#### Offline conflict and chronology integrity — unresolved P0

The master product reference requires offline capture → sync → conflict verification → approval, and says that a significant conflict must not silently overwrite another version. The current `mirrorSync.ts` path has only `pending | syncing | synced | failed`; RPC errors become generic failed queue items, and the operator UI exposes retry but not a distinct governed conflict-resolution action.

Source review also identified a code-supported chronology risk that has not been reproduced against production data: if an older offline reading falls between two already-valid reading dates and its value is at least the earlier reading, the MRX RPC can validate it against the earlier value and then unconditionally write that older reading/date to `meters.last_reading`/`last_reading_date`. The unique meter/business-day index does not alone prevent this across different days. This is not a claim of an observed production incident. The correct treatment of legitimate backdated readings affects consumption and invoice periods, so the policy must be approved before changing the RPC; issue [#89](https://github.com/m86781653-crypto/mizanafter/issues/89) remains open.

#### Authentication security plan constraint

A fresh Supabase Security Advisor read at 2026-10-19 13:47 UTC still reports:
- `auth_leaked_password_protection`: WARN; leaked-password protection disabled.
- `rls_disabled_in_public`: ERROR for `public.spatial_ref_sys`.
- `extension_in_public`: WARN for PostGIS installed in `public`.
- `anon_security_definer_function_executable`: WARN for all three `st_estimatedextent` overloads.
- `authenticated_security_definer_function_executable`: WARN count 29; each finding requires function-by-function review rather than blanket revocation.

Read-only Supabase project metadata confirms the organization plan is `free`. Supabase's current [password-security documentation](https://supabase.com/docs/guides/auth/password-security) states leaked-password protection is available on Pro and above and is configured in Auth settings, not by SQL migration. This setting cannot be safely marked fixed by a code change under the current plan; the release decision must record the limitation or an authorized owner must change the platform plan/configuration.

#### Production meter-summary cross-check — read-only

Compared each meter's `last_reading` and `last_reading_date` with its latest non-void/non-exception reading. The query returned 10 meters with valid readings and **0 summary mismatches**. This establishes no mismatch in that point-in-time sample; it does not disprove the out-of-order insertion risk described above or replace an isolated regression test.

#### Current release decision

**Do not declare 100% completion and do not merge/deploy PR #96 yet.** Branch CI is green, but production readiness remains blocked by:
1. migration/schema-history reconciliation and a reviewed non-destructive rollout plan;
2. owner-level remediation and verification of the PostGIS exposed objects/functions;
3. an owner-approved stale/out-of-order reading conflict policy, with tests for current meter state, consumption, invoices, retry, and evidence retention;
4. isolated real-RPC integration evidence for the actual reading + invoice transaction;
5. direct confirmation of the live production deployment SHA and required authentication-security settings.

The branch changes and this report update do not alter the production database.

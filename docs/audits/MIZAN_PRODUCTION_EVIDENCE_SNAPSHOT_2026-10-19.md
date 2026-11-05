# MIZAN Production Evidence Snapshot — 2026-10-19

## Scope and safety boundary

This is a read-only evidence snapshot for the production-delivery audit. It records direct GitHub and Supabase observations and does not authorize production changes. No database DDL/DML, migration, Vercel configuration, merge, or deployment was performed for this report.

- Repository: `m86781653-crypto/mizanafter`
- Main commit observed: `879facc0f26bc2efb94f2040db88b8e2bdb5ecdb`
- Supabase project: `dofteozulbjwnzofcfmo`
- Check time from database query: `2026-10-19 18:21:16.928041+00`
- PR #96: open, not merged; head `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4`; mergeable flag reported true at query time.

## CI and deployment evidence

For main commit `879facc0f26bc2efb94f2040db88b8e2bdb5ecdb`:
- MIZAN CI completed successfully: https://github.com/m86781653-crypto/mizanafter/actions/runs/39161289914
- database-contract completed successfully: https://github.com/m86781653-crypto/mizanafter/actions/runs/39161289925
- Combined GitHub status showed `Vercel – mizanafterv1` success. Two other Vercel status contexts were failures and are not approved deployment targets.

For PR #96 head `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4`, prior retrieved workflow evidence showed MIZAN CI and database-contract successful, but the PR remains open and its changes must not be treated as deployed to production.

## Live migration inventory comparison

Direct Supabase query reported 163 rows in `supabase_migrations.schema_migrations`, with maximum version `20261001152927`.

GitHub recursive tree for main reported 132 SQL files under `supabase/migrations/`.

A deterministic filename normalization (remove timestamp prefix, lowercase, remove punctuation) produced:
- 91 normalized filename matches between repository files and live migration names.
- 41 repository files with no normalized name match in the live inventory.
- 61 live migration records with no normalized name match in repository files.
- Multiple live records normalize to the same name, including:
  - `critical_table_privilege_minimization`
  - `enforce_subtenant_operational_roles`
  - `lock_down_security_definer_function_execution`
  - `harden_profile_role_immutability_for_clients`
  - `enforce_operational_rpc_write_boundaries`
  - `bind_invoice_to_mrx_reading`
  - four production/interruption/PostGIS hardening names with repeated historical entries.

These are inventory/name-level observations only. They do **not** prove that a particular SQL body is absent, present, equivalent, or safe to replay. A migration-by-migration content and schema-effect reconciliation is still required before any migration action.

## Live security advisor findings

Supabase Security Advisor observed at `2026-10-19T18:21:51.558Z`:
- ERROR `rls_disabled_in_public`: `public.spatial_ref_sys` has RLS disabled (count 1).
- WARN `extension_in_public`: PostGIS is installed in `public` (count 1).
- WARN `anon_security_definer_function_executable`: three `public.st_estimatedextent` signatures are executable by `anon` as SECURITY DEFINER functions.
- WARN `authenticated_security_definer_function_executable`: 29 findings for SECURITY DEFINER functions executable by authenticated users; each requires review against intended RPC exposure and authorization logic.
- INFO `rls_enabled_no_policy`: `public.project_seq_counters` and `public.seq_counters` have RLS enabled but no policies. Confirm intended access through grants/RPCs before changing.

Direct privilege query independently confirmed these three signatures are SECURITY DEFINER and executable by both `anon` and `authenticated`:
- `public.st_estimatedextent(text,text)`
- `public.st_estimatedextent(text,text,text)`
- `public.st_estimatedextent(text,text,text,boolean)`

Supabase Security Advisor remediation references:
- https://supabase.com/docs/guides/database/database-linter?lint=0013_rls_disabled_in_public
- https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public
- https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable
- https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable
- https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy

## Performance advisor findings

Supabase Performance Advisor reported:
- 28 foreign keys without a covering index.
- 50 indexes flagged as unused.

These are advisory observations, not automatic authorization to add/drop indexes. Validate workload, query plans, FK columns, write overhead, and index usage window before any schema change.

Reference:
- https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys
- https://supabase.com/docs/guides/database/database-linter?lint=0005_unused_index

## Production-delivery gates still open

1. **PostGIS exposure and ownership:** resolve the extension-supported remediation path; do not move/drop/recreate PostGIS or use CASCADE without a documented supportable plan, dependency inventory, backup, rehearsal, and rollback.
2. **Migration reconciliation:** match migration versions, names, SQL content, resulting schema objects, constraints, grants, policies, triggers, and data effects. Do not replay migrations based on filename-only comparison.
3. **Customer/invoice financial history:** inspect the actual FK definition and deletion pathways; prove intended retention behavior and test it on a disposable database before proposing a production migration.
4. **Tenant/project authorization:** verify helper definitions and authorization behavior for inactive projects/tenants using isolated regression tests and live read-only evidence.
5. **Offline reading capture and idempotency:** PR #96 remains unmerged; independently review the diff, CI evidence, conflict policy, retry/ambiguous-RPC behavior, and production rollout sequence.
6. **Period close and carry-forward:** business rules must be grounded in the approved MIZAN product/execution reference. No financial or operational semantics should be inferred.
7. **Credential protection and remaining advisor findings:** recheck live Auth configuration and triage each SECURITY DEFINER finding by intended caller, function body, grants, search_path, ownership, and authorization checks.

## Completion rule

The production audit is not complete. No production changes are recommended solely from this snapshot. Each gate must be closed with a traceable requirement, reviewed implementation, isolated regression evidence, migration/recovery plan where relevant, and direct post-deployment verification after an explicitly authorized rollout.


## Additional direct checks — 2026-10-19 18:xx UTC

### Effective grants on PostGIS catalog and sequence tables

A read-only `has_table_privilege` query for `anon`, `authenticated`, `authenticator`, `service_role`, `postgres`, and `supabase_admin` returned:

- `public.spatial_ref_sys`: RLS disabled; both `anon` and `authenticated` have SELECT, INSERT, UPDATE, and DELETE privileges. `authenticator` has SELECT. This elevates the finding beyond an RLS-only linter warning: direct client-role DML privileges are confirmed.
- `public.project_seq_counters` and `public.seq_counters`: RLS enabled and no policies reported by Advisor; the same query found no SELECT/INSERT/UPDATE/DELETE table privileges for `anon`, `authenticated`, or `authenticator`. These two Advisor entries are informational in this snapshot and should not be “fixed” by adding broad policies. Verify intended access through narrowly scoped owner/RPC paths.

### Live RPC definition drift

The live `private.mizan_can_access_project(uuid)` definition does not require an active project in either ordinary tenant access path; the direct-tenant branch also does not require the tenant to be active. This differs from `20261017170000_require_active_project_tenant_for_access.sql` on main, which adds active-project and active-tenant checks. The live function body was read directly; no function was modified.

### Financial deletion behavior

The live `public.invoices` table has both:
- `fk_invoices_project_customer`: `FOREIGN KEY (project_id, customer_id) REFERENCES customers(project_id, id)`
- `invoices_customer_id_fkey`: `FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE`

The second constraint is the destructive path targeted by the main-branch migration `20261017180000_preserve_customer_financial_history.sql`. The production migration ledger's maximum version remains `20261001152927`, so the newer migration is not recorded as applied under its repository version. The actual constraint, not merely the migration ledger, confirms the cascade remains.

### MRX schema/runtime observations

Direct catalog queries confirmed these columns exist in production:
- `meter_readings.client_capture_id uuid`
- `meter_readings.business_date date`
- `meter_readings.ai_detected_meter_number text`
- `audit_logs.event_id uuid DEFAULT gen_random_uuid()`

The expected partial unique indexes also exist:
- `ux_meter_readings_client_capture_id` on `meter_readings(client_capture_id)` where non-null
- `ux_audit_logs_event_id` on `audit_logs(event_id)` where non-null

These live objects are evidence of schema state, not proof that the corresponding repository migrations were applied through the migration runner. Their existence alongside a migration ledger that ends on 2026-10-01 is another reason to reconcile schema state and migration history separately.

### MRX retry ordering

The live `public.mrx_capture_meter_reading(...)` body currently checks `v_meter.status <> 'active'` before looking up an existing `p_client_capture_id`. PR #96's migration `20261018160000_recover_idempotent_meter_capture_after_deactivation.sql` moves the existing-capture lookup before the mutable meter-status check, after authentication, meter lookup, and authorization. This is a plausible targeted fix for a lost acknowledgement after deactivation, but it is not deployed and must remain subject to review of concurrency/idempotency, authorization invariants, and the local database/browser regression tests.

No production changes were made during these checks.


## Independent PR #96 review — 2026-10-19

An independent code review of the proposed MRX retry and schema-restoration migrations identified a business-date consistency gap:

- `public.mrx_capture_meter_reading` computes its duplicate-day guard using hard-coded `Asia/Aden`.
- `public.set_meter_reading_business_date()` computes the persisted `business_date` using the tenant-configured timezone with `Asia/Aden` fallback.
- These rules differ if a tenant is configured with a timezone other than `Asia/Aden`. A behavioral regression test for a non-default tenant timezone is required before merge.

The live read-only query currently returns five projects whose effective timezone is `Asia/Aden`. Therefore, this is a demonstrated code-path inconsistency for non-default tenant configuration, **not evidence of a current live project using a different timezone**.

A read-only preflight query over live meter readings found zero duplicate `(meter_id, recomputed business_date)` groups under the current effective timezone. This is useful current-state evidence only; it does not prove that a clean-database migration backfill or a different snapshot cannot produce duplicate keys. The new migration's backfill followed by creation of `ux_meter_readings_meter_business_day` still needs a disposable production-like rehearsal.

A review comment was added to PR #96 (comment ID 6274418226) with these findings. Formal `REQUEST_CHANGES` could not be submitted because GitHub disallows requesting changes on the repository owner's own pull request. PR #96 remains open and must not be merged on the basis of the existing green checks alone.

## Audit status

The direct checks in this report are read-only. No production DDL/DML, migration application, application deployment, or Vercel configuration change was performed. Completion remains blocked on the P0 security and data-integrity gates, full migration/schema reconciliation, the reviewed MRX fixes and regression coverage, and post-deployment verification after an explicitly authorized rollout.


## Follow-up validation of PR heads and deployment contexts — 2026-10-19 18:45 UTC

### PR #96 current head

- PR #96 remains open and unmerged.
- Head: `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4`.
- Base: `681e7ca1044ac6a5b4b04f48415d189a0526e2af`; current `main` is `879facc0f26bc2efb94f2040db88b8e2bdb5ecdb`.
- GitHub compare reports the PR head is 69 commits ahead and 1 commit behind main. The one commit behind is the main-branch commit `879facc`, which adds `20261018150000_add_meter_reading_client_capture_id.sql`; the same migration content also exists in the PR head, so that specific file has identical content hashes. The branch relationship still needs to be reconciled before merge; do not infer absence of other merge conflicts from this one file.
- MIZAN CI: success for this exact PR head: https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734052
- database-contract: success for this exact PR head: https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734385
- Commit status for this PR head shows the approved `Vercel – mizanafterv1` context as success. Two other contexts, `mizanafter` and `mizanafter-gojh`, are failed; they are not approved deployment targets and must not drive production decisions.
- The PR's added browser runtime suite routes requests to a mocked `test.supabase.co` backend. This is valuable deterministic fault-injection coverage, but it is not a live Supabase end-to-end test. The separate database-contract suite runs the RPC against local Supabase; neither proves a production rollout.

### PR #98 current head

- PR #98 remains open and draft, unmerged.
- Current head: `a6d79e565478ee743617b12b211e26adb631280c`.
- MIZAN CI: success: https://github.com/m86781653-crypto/mizanafter/actions/runs/39303611328
- database-contract: success: https://github.com/m86781653-crypto/mizanafter/actions/runs/39303611182
- The report file was fetched again at this exact head and its latest MRX review section was verified present.
- CI success validates the repository workflow for this documentation branch; it does not close any production-delivery gate.

### Current live MRX schema cross-check

At the latest direct read:
- `meter_readings.client_capture_id`, `business_date`, and `ai_detected_meter_number` exist.
- `audit_logs.event_id` exists with default `gen_random_uuid()`.
- `ux_meter_readings_client_capture_id`, `ux_meter_readings_meter_business_day`, and `ux_audit_logs_event_id` exist.
- The live migration ledger still has 163 rows and latest version `20261001152927`.
- The live schema also has the business-date trigger and audit immutability trigger.

This confirms that the live schema contains objects not represented by a matching recent migration ledger entry. It does not establish which out-of-band process created them or prove SQL equivalence. The correct response remains a complete migration-history/schema reconciliation, not replaying the files blindly.

### Production status

No production database change, migration, merge, or deployment was performed as part of this follow-up. Production readiness remains **not established** because the security findings, financial deletion path, authorization drift, and migration-history reconciliation remain unresolved.


## SECURITY DEFINER execution-surface inventory — direct catalog query

A direct catalog query enumerated public-schema SECURITY DEFINER functions executable by `anon` and/or `authenticated`:

- 29 function signatures were returned.
- 26 application RPCs are executable by `authenticated` but not `anon`; each has `search_path=""` in `proconfig` in this snapshot.
- Three `public.st_estimatedextent` overloads are executable by both `anon` and `authenticated`; they are C-language extension functions and do not have a per-function `search_path` setting in `proconfig`.
- This inventory is not itself proof that the 26 application RPCs are vulnerable. Their function bodies, permission checks, tenant/project scoping, grants, and intended exposure require function-by-function review. Do not revoke all SECURITY DEFINER grants indiscriminately because the application uses authenticated RPCs as governed write paths.

## Report-branch validation status

At the latest check after updating the report branch to `80234f4bd567efe6ccac568acd8975f0d1d134c7`:
- MIZAN CI completed successfully: https://github.com/m86781653-crypto/mizanafter/actions/runs/39305330646
- database-contract was still in progress: https://github.com/m86781653-crypto/mizanafter/actions/runs/39305330632

The database-contract result must be rechecked before this documentation change can be described as fully green. The report branch is documentation-only; no production changes were made.


## Fresh production verification — financial-history deletion gate and CI status

### Critical mismatch: repository migration versus live database

Read-only production queries confirm:

- Live constraint `public.invoices.invoices_customer_id_fkey` is `FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE`.
- The repository migration `supabase/migrations/20261017180000_preserve_customer_financial_history.sql` explicitly changes this constraint to `ON DELETE RESTRICT` and removes permissive customer DELETE policies for client roles.
- The corresponding repository test `supabase/tests/047_customer_history_delete_contract.test.sql` expects no applicable permissive customer DELETE policy and verifies the FK delete action is `r` (RESTRICT).
- The live `public.customers` policy inventory still includes permissive `mizan_tenant_delete` for `authenticated`, with `private.mizan_can_write_project(project_id, 'customers', 'delete')`.
- Live production contains 10 invoices associated with 10 distinct non-null customer IDs.

This is direct evidence that the live production behavior does not match the intended migration/test contract for preserving customer financial history. A customer deletion path is authorized by a live RLS policy and the invoice FK is cascading. Do not execute a customer deletion to test this. Treat this as a P0 data-integrity gate and resolve only through the approved, reviewed migration/reconciliation process after a backup and restore rehearsal.

### Current Security Advisor and Performance Advisor snapshot

At the latest direct advisor query:
- Security: `public.spatial_ref_sys` still has RLS disabled (ERROR); PostGIS remains installed in `public` (WARN); three `public.st_estimatedextent` SECURITY DEFINER overloads remain executable by `anon` (WARN); 29 SECURITY DEFINER function signatures are flagged as executable by `authenticated` (WARN). These findings require individual intent/privilege review; the count alone does not prove every function is vulnerable.
- Performance: 28 unindexed foreign-key findings are reported, including multiple foreign keys on `faults` and `invoices`. Index changes must be based on query/workload and write-cost review, then validated with query plans and safe migration tests; do not blindly create all suggested indexes.

### Latest CI on the documentation/audit branch

For commit `781f47b886d712e8e530dd808c057bf415ff426d`, both workflows have now completed successfully:
- MIZAN CI: https://github.com/m86781653-crypto/mizanafter/actions/runs/39305529345
- database-contract: https://github.com/m86781653-crypto/mizanafter/actions/runs/39305529365

These checks apply to the audit documentation branch. They do not establish that the live database has applied migration `20261017180000`, and they do not close the live financial-history mismatch.

### Explicitly not performed

No production DDL/DML, customer deletion, migration application, merge, deployment, or Vercel configuration change was performed. The next safe step is a disposable restore/rehearsal of the approved migration chain and an exact schema/history reconciliation before proposing any production rollout.


## Fresh production verification — migration ledger drift and active-project authorization

Direct read-only checks at 2026-10-19 19:06 UTC establish the following:

### Migration history versus repository

- Production `supabase_migrations.schema_migrations` contains 163 rows; its latest recorded version is `20261001152927`.
- On current `main` (`879facc0f26bc2efb94f2040db88b8e2bdb5ecdb)), later migration files include:
  - `20261017170000_require_active_project_tenant_for_access.sql`
  - `20261017180000_preserve_customer_financial_history.sql`
  - `20261018150000_add_meter_reading_client_capture_id.sql`
- Those versions are not present in the live migration ledger. The live schema nevertheless contains `meter_readings.client_capture_id`, so the column's presence must not be treated as proof the corresponding migration was recorded or fully reconciled.

### Archived-project authorization mismatch

The current live definition of `private.mizan_can_access_project(uuid)` was fetched directly with `pg_get_functiondef`. Its tenant-membership branch checks project ID and matching tenant ID but does **not** require `p.status = 'active'`; its central/subtenant branch checks tenant and parent tenant active status but also does **not** require `p.status = 'active'`.

By contrast, repository migration `20261017170000_require_active_project_tenant_for_access.sql` explicitly requires `p.status = 'active'` and active tenant status in the direct tenant branch, and `p.status = 'active'` plus active child and parent tenants in the central/subtenant branch.

Live RLS policies on `public.projects` call `private.mizan_can_access_project(id)` for SELECT and UPDATE. Production currently has three archived projects, and one active project attached to an archived subtenant. The function definition therefore demonstrates a material authorization-contract drift: the live function does not itself enforce the repository's archived-project restriction. This finding is about the SQL predicate and RLS wiring; no authenticated impersonation or destructive access test was performed.

### Financial-history protection mismatch reaffirmed

Production still has `invoices_customer_id_fkey ... ON DELETE CASCADE` and the permissive `mizan_tenant_delete` policy on `public.customers`. The repository migration `20261017180000_preserve_customer_financial_history.sql` changes the FK to `ON DELETE RESTRICT` and removes permissive customer DELETE policies. Production has 17 customers, 10 invoices, and 1 payment at this snapshot. No customer deletion was attempted.

### Required next action and safety boundary

These findings are consistent with a material production migration-history/schema drift, but do not prove the exact out-of-band sequence that created it. Do not blindly apply all migrations from `main`: first rehearse a backup restore, reconcile each migration with the live schema and data, verify ordering/dependencies, and run authorization and financial-history contract tests on a disposable production-like database. Only then prepare a reviewed rollout with explicit authorization. No production DDL/DML, migration application, merge, or deployment was performed in this audit step.


## Follow-up verification — CI completion, production reading invariants, and open code-review issue

### CI completion on the current audit-report commit

For report commit `335404602e5dcc768a73e2480d457589a1aabd5a`, GitHub Actions reported:
- MIZAN CI: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39308488330
- database-contract: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39308488603

These validate the repository workflow on that report commit; they do not apply the unmerged application migrations to production. PR #98 remains open and unmerged at the last API check.

### Read-only check of live meter-reading uniqueness preconditions

Direct production queries returned:
- 10 total meter readings.
- 0 rows with a null `business_date`.
- 0 rows with a null `ai_detected_meter_number`.
- No duplicate `(meter_id, business_date)` groups among rows whose status is neither `void` nor `exception`.
- Both `ux_meter_readings_meter_business_day` and `ux_meter_readings_client_capture_id` already exist in the live schema.
- All six live tenants currently report `timezone = 'Asia/Aden'`.

This means the present live rows do not show duplicate business-day groups for the proposed unique index predicate. It does not prove that the complete migration chain is safe to replay, or that repository migration history matches how these live objects were created.

### Code-review finding in open PR #96: timezone contract is inconsistent

On PR #96 head `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4`, migration `20261019120000_restore_meter_business_date_contract.sql` defines the trigger to derive `business_date` from the project tenant's configured timezone, falling back to `Asia/Aden`. In the same PR, replacement RPC `mrx_capture_meter_reading` computes its duplicate-date guard using hard-coded `Asia/Aden`; the live invoice issuer `private.mizan_issue_invoice_for_reading(uuid,date,date)` also derives reading dates using hard-coded `Asia/Aden`.

All current production tenants are configured as `Asia/Aden`, so this inspection does not establish a present-day date mismatch in production. It does establish inconsistent timezone rules between the new trigger contract and the MRX/invoice functions if a tenant uses another timezone. Do not silently patch only the capture RPC: the billing-period calculations and their tests must be reviewed together, with a dedicated non-`Asia/Aden` timezone behavior test, before treating configurable timezone as supported.

### Current safe disposition

No production DDL/DML, migration application, merge, deployment, or customer deletion was performed. The confirmed P0 financial-history mismatch and project-access authorization drift remain release blockers. CI success does not close those production gaps.


## CI/status recheck — PR #96 application branch and latest PR #98 report branch

### PR #96 (application-code changes)

Current PR #96 head is `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4`, still open and unmerged. Its GitHub check results include:
- `quality`: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734052/job/118186936598
- `postgres-contract`: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734385/job/118186940561
- Cloudflare `Workers Builds: mizanafter`: failure — https://dash.cloudflare.com/95afb113992b5e125e87ab51ed62509d/workers/services/view/mizanafter/production/builds/5fab5517-1908-4368-8918-9c9b76f7a0a3

The available GitHub check summary does not expose the Cloudflare build's underlying error text; the failure cause is therefore not established by this evidence. The Vercel check for the approved `mizanafterv1` deployment target succeeded for this PR, while checks referencing other Vercel projects are not treated as production-target evidence. Do not merge PR #96 while a relevant required build check is failing or its requirement status is unresolved.

### PR #98 (audit report branch)

After the latest report update to `be61ed5effbd4397a74750ac6ce9f86ceb945386`, checks were still running at the latest poll:
- `quality`: in progress — https://github.com/m86781653-crypto/mizanafter/actions/runs/39310968432/job/118260116070
- `postgres-contract`: in progress — https://github.com/m86781653-crypto/mizanafter/actions/runs/39310968434/job/118260117335
- Cloudflare Workers build: in progress.

Previously completed CI runs on the earlier audit commit succeeded, but those results do not substitute for the checks on `be61ed5`. PR #98 remains open and unmerged.

### Release gate status

No release/merge is justified by the current evidence. The confirmed live authorization and financial-history mismatches remain open; PR #96 additionally has an unresolved Cloudflare build failure, and the latest PR #98 checks had not completed. No production changes were made.


## Continuation check — 2026-10-19, latest directly queried states

### PR #96 current checks

Re-querying the PR and its exact head `2a782e0b9a39c568d46c3eaacdbf29c5eb1e62e4` confirms PR #96 is still open and unmerged. Current check results for that head:
- `quality`: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734052/job/118186936598
- `postgres-contract`: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39289734385/job/118186940561
- Approved Vercel context `mizanafterv1`: success, according to the PR's recorded checks.
- Cloudflare `Workers Builds: mizanafter`: failure — https://dash.cloudflare.com/95afb113992b5e125e87ab51ed62509d/workers/services/view/mizanafter/production/builds/5fab5517-1908-4368-8918-9c9b76f7a0a3

The GitHub check annotation has no build-error text. The available tools in this session do not expose Cloudflare Workers Builds logs or a connected Cloudflare account token, so the actual failure line cannot be retrieved here. The build must be opened in Cloudflare Dashboard → Worker `mizanafter` → Deployment / Build History → the build UUID above, and its actual error reviewed before any code/configuration change. Cloudflare's official documentation describes this route and its build-log diagnostics: https://developers.cloudflare.com/workers/ci-cd/builds/troubleshoot/ . No speculative configuration change was made.

### PR #98 audit branch current checks

PR #98 remains open and unmerged at head `f1ca0d1a32513353cf44e1dd5f442b85e846e76e`. On that exact commit, `postgres-contract` passed, `quality` passed, and Vercel Preview Comments completed successfully; the Cloudflare Workers build failed. Therefore the audit documentation commit itself has a Cloudflare failure as well, and must not be described as fully green.

### Production schema recheck

Direct read-only production queries again confirmed:
- Migration ledger: 163 rows, latest version `20261001152927`.
- `public.invoices.invoices_customer_id_fkey`: `ON DELETE CASCADE`.
- `public.customers`: permissive DELETE policy `mizan_tenant_delete`, whose USING expression calls `private.mizan_can_write_project(project_id, 'customers', 'delete')`.

These are still inconsistent with the repository's intended financial-history protection migration. No production DDL/DML, deletion, migration application, merge, or deployment occurred in this continuation.


## Owner deployment-scope clarification and latest MRX verification — 2026-10-19

The project owner explicitly confirmed that `mizanafterv1` on Vercel is the only configured/approved deployment target and that Cloudflare is not configured by the owner. Accordingly, Cloudflare Workers build checks are not authoritative release gates for this project and must not be used as a reason to block the approved Vercel path. This does **not** override required source quality, database contract, security, migration-safety, or production verification gates. No Cloudflare configuration changes are authorized or planned.

### MRX tenant-timezone consistency fix proposed in PR #96

PR #96 now includes migration `20261019130000_use_tenant_timezone_for_mrx_billing.sql`, contract test `supabase/tests/054_mrx_tenant_timezone_consistency.test.sql`, and an expanded manual-exception behavior test using `America/Los_Angeles` with a timestamp that crosses the `Asia/Aden` business-date boundary. The fix aligns MRX duplicate-day checks and invoice-period date derivation with the tenant timezone used by `set_meter_reading_business_date`.

On exact head `4dff0f9bff9893cca144e0255640296b320e720d`:
- MIZAN CI: success — https://github.com/m86781653-crypto/mizanafter/actions/runs/39314650650
- database-contract: success, including the new timezone consistency test — https://github.com/m86781653-crypto/mizanafter/actions/runs/39314650593
- Vercel Preview Comments check: success. This is not evidence of a production deployment.
- Cloudflare Workers build: failure, non-authoritative under the owner's deployment-scope clarification.

PR #96 remains open and unmerged. These CI results verify the branch tests, not production rollout. The confirmed live migration-ledger drift, archived-project authorization mismatch, and customer financial-history deletion mismatch remain unresolved in production. No production DDL/DML, migration application, merge, or deployment occurred.


### Merge-base reconciliation required

At the latest check, current `main` is `879facc0f26bc2efb94f2040db88b8e2bdb5ecdb`, one commit ahead of the base SHA reported by PR #96 (`681e7ca1044ac6a5b4b04f48415d189a0526e2af`). The intervening main commit is `fix: restore MRX client capture id in clean schema`. PR #96's CI success is valid for its tested head only; it is not a substitute for reconciling the branch with current main and rerunning CI. Do not merge/deploy the stale-base PR until this reconciliation is completed and verified.


## Direct live Supabase comparison — 2026-10-19 continuation

### Observed live database facts

Read-only queries against Supabase project `dofteozulbjwnzofcfmo` returned:
- Migration ledger: 163 entries; maximum recorded version `20261001152927`.
- `public.mrx_capture_meter_reading`: one function overload.
- `public.tenants.timezone`: present.
- Invoice foreign keys include:
  - `invoices_customer_id_fkey`: `FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE`.
  - `invoices_project_id_fkey`: `FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE`.
  These are different relationships; only the customer FK is directly contradicted by the reviewed customer-financial-history requirement. Do not treat every cascade as interchangeable or remove the project FK without a separate approved design.
- `public.customers` has an authenticated DELETE policy `mizan_tenant_delete` using `private.mizan_can_write_project(project_id, 'customers', 'delete')`.
- Live `private.mizan_can_access_project(uuid)` does not check `projects.status = 'active'` in its same-tenant branch and does not check the project's status in the central/subtenant branch. The existing source migration `20261017170000_require_active_project_tenant_for_access.sql` adds active-project and active-tenant checks.
- The existing source migration `20261017180000_preserve_customer_financial_history.sql` removes permissive client DELETE policies on customers and changes `invoices_customer_id_fkey` to `ON DELETE RESTRICT`. The observed live policy/FK still contradict those source requirements.

### Migration reconciliation caveat

The current `main` tree contains 132 SQL migration files; the live Supabase ledger has 163 rows. Repository filenames and live ledger version IDs are not a one-to-one comparison: many live rows use actual application timestamps while their `name` values encode a different migration filename timestamp. A naive version-string diff is therefore not a valid migration plan. The specific function/FK/policy comparisons above are direct schema evidence; the complete migration-history reconciliation remains a separate required task. No migration was applied to production.

### Current-main replay of MRX changes

A new branch, `fix/mrx-idempotent-online-capture-retry-main-sync`, was created directly from current `main` (`879facc0f26bc2efb94f2040db88b8e2bdb5ecdb`). The 20 changed files from the previously tested MRX branch were replayed as one commit; the existing `20261018150000_add_meter_reading_client_capture_id.sql` blob was confirmed identical and was not overwritten. PR #99 is open: https://github.com/m86781653-crypto/mizanafter/pull/99 . On exact PR #99 head `1c76e310cfa8da9a4310d6e0b448537f92c5f2f1`, MIZAN CI and database-contract both completed successfully. Database-contract includes successful customer-history deletion, project-lifecycle access, idempotent MRX retry, retry-after-deactivation, business-date, audit-event, manual-exception, and tenant-timezone tests. The Cloudflare check failed but is non-authoritative under the owner's explicit deployment scope. PR #99 remains open and unmerged; these clean-database CI results do not mean the live Supabase schema is repaired.

### Vercel scope limitation

The connected Vercel project search did not return `mizanafterv1`, and the deployment query for that exact app returned no records. A scoped lookup using the Vercel team ID surfaced by the connection returned `403 forbidden` for scope `mofeed-s-projects` (not authorized). An unscoped project lookup returned `404 not_found`; neither result proves the owner's project is absent. This connection currently cannot verify the approved project. Do not inspect, deploy, or substitute any other Vercel project. Production deployment remains unverified, and no deployment was triggered.


### Controlled release gate — do not apply live migrations yet

The existing repository migrations `20261017170000_require_active_project_tenant_for_access.sql` and `20261017180000_preserve_customer_financial_history.sql` are the reviewed reference fixes for the two directly observed live-schema mismatches. Both corresponding contract/behavior tests passed on PR #99's clean local Supabase CI run, but the live function, customer DELETE policy, and invoice-customer FK still contradict those migrations. The live migration ledger uses application-version IDs that differ from many repository migration filename timestamps; therefore, a generic `supabase db push`, blind migration repair, or marking migrations applied without matching live DDL is not an approved safe action. Before any production DDL:
1. Produce a full per-object schema diff for these two migrations and every prerequisite they depend on.
2. Establish the canonical mapping between all live ledger rows and repository migration files; preserve the live ledger as evidence.
3. Rehearse the exact targeted SQL/transaction against a production-like clone and test customer-delete rejection, existing invoice/payment readability, tenant/project isolation, and rollback behavior.
4. Verify backup/PITR availability and a tested recovery procedure.
5. Obtain explicit release authorization and use the documented controlled Supabase migration path only after all gates pass.

No production DDL/DML or migration-history repair was performed in this continuation.


## Additional direct security-advisor evidence — 2026-10-19

Supabase Security Advisor observed:
- Three `public.st_estimatedextent` overloads remain `SECURITY DEFINER` and executable by `anon`, `authenticated`, and `PUBLIC`.
- `public.spatial_ref_sys` has RLS disabled and is directly readable by `anon` and `authenticated`.
- The advisor also reports 29 `SECURITY DEFINER` functions callable by authenticated users. This broad category requires per-function authorization review; it is not a basis for blanket revocation because some public RPCs are intentionally governed by explicit authorization.

Direct SQL privilege checks confirmed all three `st_estimatedextent` overloads are executable by browser roles and PUBLIC. The current source tree contains `20260930230000_revoke_postgis_estimatedextent_client_execution.sql`, but its intended effect is not reflected in live privileges. The existing source tree also has earlier PostGIS catalog-revocation migrations, while the live catalog remains readable. This is a live/schema drift finding, not evidence that the migration text itself was executed successfully in production.

To close a test gap, PR #99 now adds `supabase/tests/055_postgis_api_surface_contract.test.sql` and wires it into database-contract CI. The test asserts that all three overloads and `spatial_ref_sys` are not exposed to browser roles/PUBLIC. CI for the updated head is pending at the time of this report update. No live grants, RLS settings, or functions were changed.


Vercel access correction: a scoped lookup for the owner's named target was attempted using the available team scope and returned a 403 authorization error. No further Vercel calls were made after the connector explicitly instructed that re-authentication or a properly scoped token is required. This is a connection authorization limitation, not evidence that another project should be used.


## Additional provisioning-role and PostGIS contract findings — 2026-10-19

### Provisioning role mismatch

Read-only production inspection confirmed:
- `public.mizan_provision_subtenant` requires exactly four distinct roles: `project_manager`, `meter_reader`, `collection_officer`, `operations_maintenance`.
- `public.mizan_claim_subtenant_user_slot` inserts `v_slot.role` into `public.profiles.role`.
- Live `profiles_role_allowed_chk` excludes `operations_maintenance`, while the separate `profiles_role_check` and `private.subtenant_user_slots.subtenant_user_slots_role_check` include it.

This is a constraint inconsistency in the live database. PR #99 now proposes `20261019143000_align_profile_role_constraint_with_provisioning.sql` and test `056_profile_role_provisioning_alignment.test.sql`. The migration preserves the currently observed allowlist and adds the one role required by the existing provisioning contract. CI for this addition is pending; do not deploy before it passes.

### PostGIS final-state test failure and proposed reassertion

The first execution of `055_postgis_api_surface_contract.test.sql` failed all four assertions on PR #99 head `cf7bd34c2b4d84d565a9fe606c2403bd1bd9d320`. CI logs show the existing PostGIS revocation migrations emitted `WARNING (01006): no privileges could be revoked`, and the post-migration test still observed the API functions/catalog as exposed. The root grant lifecycle is not yet conclusively established. PR #99 now adds `20261019142000_reassert_postgis_client_acl_after_full_chain.sql` after the current migration chain, retaining test 055 as the release gate. This is a proposed source change, not a verified fix until the new head's database-contract run passes.

Current branch head `40f22a0a7d979b805e1c2353bfa787648628214b` has new MIZAN CI/database-contract runs queued. No production schema/data changes or deployment have been made.


### Public-schema default function privileges

A direct read-only query of `pg_default_acl` found a default ACL for owner role `supabase_admin`, schema `public`, object type functions, granting `EXECUTE` by default to `anon`, `authenticated`, and `service_role`. This is a separate default-privilege concern because future public-schema functions created by that role may inherit client execution. The live migration ledger contains `lock_down_public_default_privileges`, but the corresponding migration file is absent from the current repository tree, and the actual live default ACL remains permissive. The scope/owner of that migration cannot be inferred from its ledger name alone. Do not globally revoke default privileges until the role-specific migration authority and required RPC grants are tested; treat this as a separate security remediation gate.


## Latest Supabase Advisor snapshot — 2026-10-19

The live Supabase Advisor currently reports:
- **Security ERROR:** `public.spatial_ref_sys` is exposed in the public schema with RLS disabled.
- **Security WARN:** leaked-password protection is disabled in Supabase Auth.
- **Security WARN:** three `public.st_estimatedextent` SECURITY DEFINER overloads are executable by `anon`.
- **Security WARN:** 29 SECURITY DEFINER functions are executable by authenticated users; each requires intent-aware review, not blanket revocation.
- **Performance INFO:** 28 foreign keys without covering indexes and 50 indexes reported unused. These are candidates for workload-aware review; no index was added or removed based solely on the advisor output.
- **Security INFO:** `public.seq_counters` and `public.project_seq_counters` have RLS enabled without policies. Direct grants should be reviewed alongside their intended private-RPC-only access model.

Leaked-password protection is an Auth configuration setting; the current connected Supabase toolset does not expose a read/update action for that setting. It remains unverified/configuration-blocked here and was not changed.


## Water-production OCR metadata persistence gap — 2026-10-19

Direct source inspection confirmed that `src/pages/WaterProductionPage.tsx` calls `mizan_capture_water_production_reading` with `p_detected_serial_number`, `p_ai_confidence`, and `p_ai_model`. The current live table `public.water_production_readings` has no corresponding persistence columns, and the live RPC validates these parameters but omits them from its INSERT. Therefore OCR identity/confidence/model are validated but not persisted for water-production readings.

PR #100 proposes:
- nullable `ai_detected_serial_number`, `ai_confidence`, and `ai_model` columns (nullable to preserve historical rows);
- a range check for non-null confidence;
- a same-signature replacement of the RPC that persists the validated values;
- database-contract test 057, wired into CI.

PR #100: https://github.com/m86781653-crypto/mizanafter/pull/100 . Its quality check passed; database-contract was still running at the time of this update. No live schema or data changes were performed.

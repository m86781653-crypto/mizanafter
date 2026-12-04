# MIZAN AI — Known Issues and Deferred Verification

**Status:** Working register for delivery planning. Items below are not all confirmed product defects.  
**Branch:** `docs/delivery-closure-pack`  
**Last updated:** 2026-12-04

## 1. CI startup / AWS ECR issue

- **Classification:** Requires Further Evidence / Deferred.
- **Description:** An AWS ECR-related CI startup issue was previously reported in the project workstream and deferred. This session did not re-run CI, inspect fresh runner logs, or establish a current root cause.
- **Impact:** CI startup and Database Contract evidence may remain incomplete until the relevant run and logs are available.
- **Not established:** Current recurrence, exact failure mechanism, whether the issue is infrastructure-side or workflow-side, and whether it affects other workflows.
- **Next evidence:** A fresh failed/successful run URL, job and step logs, timestamps, runner context, and the relevant ECR authentication/pull diagnostics.
- **Restriction:** No workflow changes, credential changes, or CI rerun were performed in this session.

## 2. Database contract execution blocked by ECONNREFUSED in the agent environment

- **Classification:** Blocked / Requires Further Evidence.
- **Observed evidence:** A prior attempt to call the Supabase SQL execution tool returned `ECONNREFUSED` while connecting to the project's PostgreSQL endpoint over IPv6. The Supabase project metadata query separately reported project status `ACTIVE_HEALTHY`.
- **Interpretation boundary:** The connection error establishes that this execution attempt could not establish the database connection. It does not establish that the production database is unhealthy or that the application is unavailable.
- **Impact:** No database contract result can be claimed from that attempt. The contract suite remains unverified by this execution path.
- **Next evidence:** A supported, owner-approved database test environment and a successful connectivity diagnostic that does not write to Production. Resume local/disposable database contract execution only after the connection path is understood.
- **Restriction:** Further `execute_sql` attempts are paused per owner decision. No retries or production writes were performed in this round.

## 3. Contracts requiring fixtures (Class B)

- **Classification:** Skipped — requires fixtures.
- **Inventory reported by the preceding static inspection:** 9 contract files classified as requiring test fixtures or behavior setup:
  - `017_tariff_engine_contract.test.sql`
  - `021_fair_variable_period_billing.test.sql`
  - `042_permission_resolution_contract.test.sql`
  - `046_project_lifecycle_access_behavior.test.sql`
  - `049_mrx_retry_after_deactivation_behavior.test.sql`
  - `053_mrx_manual_exception_behavior.test.sql`
  - `058_operations_maintenance_profile_role.test.sql`
  - `059_payment_idempotency_payload_scope.test.sql`
  - `066_operational_numbering_trigger_dispatch.test.sql`
- **Impact:** These contracts have no passing/failing execution result from the attempted round. Static classification is not behavioral verification.
- **Next evidence:** Run only in a disposable, isolated local test database with deterministic fixtures, full rollback/cleanup controls, and review of each test's called routines and side effects.
- **Restriction:** None of these Class B contracts were executed against Production.

## 4. Deferred A3 migration and contract 067

- **Classification:** Explicitly deferred / Out of Scope for this round.
- **Migration:** The A3 RLS migration remains deferred and was not applied or modified.
- **Contract:** `067_a3_rls_policy_catalog_contract.test.sql` was explicitly excluded from the requested test execution.
- **Impact:** The A3 policy catalog and its behavioral/security expectations are not validated by this work.
- **Next evidence:** A separately approved A3 execution and verification plan, including migration-state preconditions, isolated database validation, authorization tests, rollback strategy, and owner approval.
- **Restriction:** No A3 migration, policy, grant, or related production configuration was changed.

## 5. Production UI smoke test (Round 3b)

- **Classification:** Unverified / Blocked.
- **Description:** Opening `mizanafterv1`, signing in, and verifying Pumps, Wells, and Camera could not be evidenced in this session. The exact deployed URL and an authenticated browser session were not established.
- **Impact:** Production availability, sign-in behavior, role-specific visibility, and camera state remain unverified by this smoke test.
- **Next evidence:** Exact production URL and owner-approved ordinary-user browser session; inspect existing data only and stop before any action that could mutate state.
- **Restriction:** No production records were created, modified, or deleted.

## 6. Acceptance and delivery status

- The UAT checklist is a proposed test record, not evidence of execution or customer acceptance.
- Backup existence is not proof of successful restore; restore testing remains pending unless separately evidenced.
- CI success, code presence, and static SQL inspection do not establish production behavior.
- No certification or compliance claim is made for OWASP ASVS, OWASP Top 10, NIST SSDF/CSF, or WCAG 2.2.
- Project requirement §6 remains **OPEN**.
- Gate G remains **Blocked / Out of Scope**.
- No merge, deployment, production mutation, or PR #128 action was performed in this round.


## 7. CRITICAL-KI-01 — Production Supabase MCP database authentication unavailable

- **Classification:** Critical / Blocked / Requires Further Evidence.
- **Affected production surface:** `public.field_tasks` RLS. The original core-schema migration created permissive policies for `anon, authenticated` with unconditional `USING (true)` / `WITH CHECK (true)`. The approved corrective migration removes policies targeting `anon` or `PUBLIC` and recreates four authenticated, project/permission-scoped policies: `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, and `del_ftasks`. This is a serious exposure risk if the legacy policy set remains effective in Production. **The current Production policy catalog has not been read, so deployed state and actual exposure remain Unverified.**
- **Ready corrective artifact:** `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` is present at branch `docs/delivery-closure-pack`, baseline commit `ac692fbe6bb3024743fa082d8c9f2ab09093c952`. Isolated CI evidence: Database Contract run `47417213622` completed successfully at that SHA, including test 070 (8 assertions) and test 071 (7 assertions). This is local CI evidence only, not proof of Production application or security.
- **Observed blocker:** Production project `dofteozulbjwnzofcfmo` reports `ACTIVE_HEALTHY`, but Supabase MCP database paths fail authentication: `execute_sql` returned PostgreSQL `28P01: password authentication failed for user "postgres"`; the alternate database metadata/list path returned `28P01: password authentication failed for user "supabase_read_only_user"`. No database query route succeeded. This establishes an MCP database credential/session authorization failure, not database-service unavailability.
- **Impact:** Production state of `field_tasks` RLS and `tariffs_fixed_fee_nonnegative` remains Unverified. The migration has not been applied to Production and Production behavioral tests have not run. Do not report closure.
- **Safe recovery procedure:** (1) Reauthorize/refresh the Supabase MCP OAuth/database connection for the existing project; do not place database passwords in repository files. (2) Run read-only `pg_policies` and `pg_constraint` snapshots; preserve complete outputs and a reviewed rollback reference in `docs/evidence/rollback_reference_field_tasks_20261205.md`, then commit/push that evidence before DDL. (3) Verify migration history, actual table columns, and preflight data. (4) Apply only migration `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` in one explicit transaction; abort on any preflight or DDL error. (5) Re-read policies/constraint and execute least-privilege, project-scoped checks as `anon` and real `authenticated` identities, each inside explicit rollback-only transactions; never use `service_role` to prove authorization. (6) Record exact environment, timestamps, outputs, limitations, and evidence commit.
- **Boundaries:** Do not touch `main`, PR #128, deferred A3 migration, or contract 067. Keep §6 **OPEN** and Gate G **Blocked / Out of Scope**. No Production DDL/DML was executed in the blocked attempt; no test rows were created.

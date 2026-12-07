# MIZAN AI — Known Issues and Deferred Verification

**Status:** Working register for delivery planning. Items below are not all confirmed product defects.  
**Branch:** `main`
**Last updated:** 2026-12-07 (Asia/Riyadh)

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

## 4. A3 Migration and §6 Production closure

| Item | Current status | Production recorded version | Acceptance and source |
|---|---|---|---|
| A3 Migration | **CLOSED / PASS** | `20261207165728` | **28/28** criteria reported by the owner; commit `0ffd9f854b199111e5a08cfa50c27e831701072d`; 19 policy tables, WP-05/06/07 protections and 8/8 user links |
| §6 — Operational Cycle & Period Closure | **CLOSED / PASS** | `20261207174402` | **29/29** criteria reported by the owner; commit `54c3ecec4e574869bd0c523b71b58d7ce0fc2316` |

These results refer to Supabase Production project `dofteozulbjwnzofcfmo`. The recorded versions are ledger identifiers, distinct from repository filenames. The legacy A3 migration `20261201120000` and contract `067` remain historical artifacts. See the [delivery pack](../DELIVERY_PACK.md#production-migrations-audit) and the [release readiness runbook](G7_RELEASE_READINESS_AND_RUNBOOK.md).

### G7 hardening, platform constraint and recovery

- **CLOSED — Auth Hook and Provisioning RPC exposure.** The owner reported application of `20261207223000_g7_security_hardening.sql` as Production version `20261207185627`, preservation of 8/8 user links and 98 public policies, an explicit Auth admin grant, and the restricted nine-argument Provisioning RPC.
- **Owner-Accepted Platform-Managed Constraint — PostGIS on Supabase Free.** `supabase_admin` controls `public.spatial_ref_sys` and `st_estimatedextent`. Retain the owner disposition and residual ACL evidence. This item is tracked as a platform constraint, with no claim that extension grants were removed.
- **Implemented in source — PostgREST / Realtime / Storage.** Candidate `7ae62a5ca9c69ee5b338ea1d813dc79d19e4fe1c` fixes the water-balance projection, publication-aligned subscriptions and evidence cleanup error handling. Live Vercel SHA and authenticated verification remain pending.
- **Prepared — backup/DR and field handover.** RPO **24h** and RTO **2h** are owner-approved. The scheduled encrypted logical backup and isolated restore drill are defined in Git; activation and recovery evidence are open. المسراخ and النشمة may enter the G8 test round after the Vercel redeployment is confirmed; UAT and acknowledgement remain pending. [Operational procedure](G7_RELEASE_READINESS_AND_RUNBOOK.md#backup-restore-and-rporto)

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
- §6 is **CLOSED / PASS** as recorded in section 4. G7 and G8 are **Not Passed**. The [current gate matrix](G7_RELEASE_READINESS_AND_RUNBOOK.md#g7-acceptance-matrix) tracks the outstanding operational evidence and approvals.
- Gate G remains **Blocked / Out of Scope**.
- The current documentation update performs no deployment or Production database access. Subsequent sections retain the findings and scope of their original dated checks.


## 7. CRITICAL-KI-01 — Production field_tasks RLS and fixed_fee remediation

- **Classification:** Critical / OPEN / Requires Further Evidence. Production application remains pending a separate owner decision.
- **Production baseline evidence:** `docs/evidence/rollback_reference_field_tasks_20261205.md` records the read-only catalog snapshot captured before this correction. It showed four authenticated permissive `mizan_tenant_*` policies on `public.field_tasks`, and the existing validated constraint `CHECK (COALESCE(fixed_fee, 0::numeric) >= 0::numeric)`. The snapshot is not a post-change Production state.
- **Corrective artifact:** `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` on `docs/delivery-closure-pack` now removes all existing policies on `public.field_tasks` (and only that table) inside `BEGIN; ... COMMIT;` before creating exactly four canonical authenticated policies. This removes the observed `mizan_tenant_*` identities and any anon/PUBLIC or other parallel permissive policies from that table.
- **Read policy:** `sel_ftasks` requires project access, excludes `central_governance`, and requires `project.read`. INSERT/UPDATE/DELETE continue to use the project-scoped `private.mizan_can_write_project` helper with action-specific arguments. The four-role permission catalog/helper implementation is unchanged.
- **fixed_fee:** the preflight aborts on negative or non-finite values; the replacement CHECK preserves NULL and rejects negative finite values, NaN, Infinity, and -Infinity.
- **Compatibility contract:** `supabase/tests/014_update_write_boundary_contract.test.sql` now inspects `upd_ftasks` for the field-task UPDATE assertion; the `mizan_can_write_project` USING/WITH CHECK checks remain unchanged.
- **Behavioral evidence added/retained:** test 070 has 27 rollback-only assertions using synthetic authenticated users, including the four operational roles, central governance, and an `operations_maintenance` fixture whose `project.read` mapping is temporarily removed inside the test transaction, plus project isolation and actual project-manager INSERT/UPDATE. DELETE is tested as denied for all four operational roles under the current permission matrix; the test executes a DELETE statement under the authenticated project_manager session and verifies the row remains; no delete grant is added or assumed.. Existing test 071 has seven rollback-only assertions for the fixed-fee domain. No `service_role` is used to prove user permissions.
- **CI status:** Initial Database Contract run `47525803505` failed at the pre-existing contract 014 because it referenced the retired `mizan_tenant_update` policy name for `field_tasks`; contract 014 was corrected to target `upd_ftasks` without weakening its assertions. The next attempt (`47526305823`) passed contract 014 but test 070 exposed an invalid synthetic profile role rejected by `profiles_role_allowed_chk`; the test fixture was corrected to temporarily remove `project.read` from the valid `operations_maintenance` permission mapping inside the enclosing rollback-only transaction. MIZAN CI run `47526305821` succeeded on HEAD `057ac72676234739e9eff25ae6f8a56f67eaee3b`. Database Contract run `47526800183` reached test 070 and showed that project_manager does not have `field_tasks.delete` in the current matrix (the delete statement correctly left the row unchanged). Test 070 now asserts the current denial for project_manager and the other three operational roles instead of incorrectly expecting deletion. Both workflows must be re-run on the updated final HEAD; record final IDs/outcomes after completion. CI is isolated local evidence only.
- **Impact / limits:** the migration has not been applied to Production. No Production data was read or changed during this correction. Whether the Production preflight would pass remains unverified because no Production tariff rows were queried.
- **Next action:** complete isolated CI, review the final diff and test logs, then submit the corrected migration and evidence to the owner for a separate Production-application decision. No application is authorized by this entry.
- **Protected boundaries:** do not touch `main`, PR #128, deferred A3, or contract 067. Keep §6 **OPEN** and Gate G **Blocked / Out of Scope**. No merge, deployment, or Production mutation is included.


## 8. WP-05 Production application update — 2026-12-05

- **Classification:** Production schema change applied; catalog controls verified; migration-history version parity has a documented deviation.
- **Authorization and scope:** Owner explicitly authorized only migration `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql` against project `dofteozulbjwnzofcfmo` through Supabase MCP. No other migration was applied.
- **Preflight evidence:** Required tables and all four authorization helper functions were present. A read-only aggregate preflight returned `rejected_fixed_fee_count = 0`; no tariff rows or tenant/user records were retrieved or displayed.
- **Application evidence:** Supabase MCP `apply_migration` returned `success: true`. The submitted SQL is the committed migration content and executes its DDL within its explicit transaction. No manual patch or out-of-band SQL mutation was performed.
- **Post-application catalog evidence:** Read-only catalog query confirmed: zero `mizan_tenant_*` policies on `public.field_tasks`; zero policies targeting `anon` or `PUBLIC`; exactly `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, and `del_ftasks`, each targeting `authenticated`. `public.tariffs.tariffs_fixed_fee_nonnegative` exists, its `pg_get_constraintdef` is `CHECK (((fixed_fee IS NULL) OR ((fixed_fee >= (0)::numeric) AND ((fixed_fee)::text <> ALL (ARRAY['NaN'::text, 'Infinity'::text, '-Infinity'::text])))))`, and `convalidated = true`.
- **Migration-history deviation:** The migration list and direct catalog query show the applied migration name recorded under version `20261205143507`, not the requested literal version `20261204110000`. The migration name matches the intended file, but literal version parity is **not verified / deviation**. Do not edit `schema_migrations` manually or fabricate a version record. Resolve through the supported migration-history governance path if exact version parity is mandatory.
- **CRITICAL-KI-01:** The specific WP-05 catalog remediation is **Applied and catalog-verified**, but keep the issue **OPEN** pending resolution/owner disposition of migration-version parity and any separately required post-change behavioral assurance. This evidence does not establish end-user runtime behavior.
- **Protected boundaries:** No user/tenant rows, PII, keys, credentials, or secrets were extracted or displayed. No `service_role` was used to prove user authorization. No changes to `main`, PR #128, deferred A3, or contract 067. The rollback reference `docs/evidence/rollback_reference_field_tasks_20261205.md` remains untouched. §6 remains **OPEN**; Gate G remains **Blocked / Out of Scope**; G7 and G8 are not passed. No merge or deployment.
- **CI and documentation follow-up:** Final Database Contract and MIZAN CI runs on the final documentation HEAD are pending recording in this entry.


## 9. CRITICAL-KI-01 — migration-history reconciliation review addendum (2026-12-05)

- **Classification:** Critical / OPEN / Requires Further Evidence. This addendum supersedes any earlier wording in this register that described WP-05 Production application or migration-history parity as pending application.
- **Repository authority reviewed:** `docs/audits/MIZAN_MIGRATION_HISTORY_NAME_RECONCILIATION_2026-10-17.md` is a diagnostic inventory, not an applied-state equivalence determination. It records many-to-many normalized name matches and explicitly states that name matching does not prove SQL-body identity or semantic equivalence, and that an unmatched filename does not prove a migration is unapplied. It leaves history reconciliation BLOCKED until repository files and live records are reviewed against SQL definitions, deployment records, and schema state.
- **Supported-path finding:** The reviewed audit explicitly prohibits using `supabase db push`, replaying historical files, or editing migration history as shortcuts. The repository's `.github/workflows/database-contract.yml` validates migration filename timestamp/order and runs the migration chain in an isolated local Supabase environment, including isolation of deferred A3; it does not document or implement a Production migration-ledger reconciliation procedure. No repository-approved procedure was identified that resolves this specific version/name pair. The prior audit's generic requirement for explicit per-item statuses (applied-equivalent, applied-renamed, pending-approved, unresolved) is a review framework, not authorization to alter the live ledger.
- **Observed Production history:** The prior read-only Supabase MCP migration-history listing/catalog query recorded name `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite` under version `20261205143507`, rather than filename timestamp/version `20261204110000`. The name matches the intended migration artifact; exact version parity remains a **Deviation / Requires Further Evidence**. No conclusion is drawn that the body was not applied.
- **Production catalog evidence retained:** WP-05 application returned success. Read-only post-application catalog checks found exactly four `public.field_tasks` policies — `sel_ftasks`, `ins_ftasks`, `upd_ftasks`, `del_ftasks` — all targeting `authenticated`; zero `mizan_tenant_*` policies; zero policies targeting `anon` or `PUBLIC`; and validated constraint `public.tariffs.tariffs_fixed_fee_nonnegative` with NULL allowed and negative/non-finite values rejected. Aggregate-only preflight returned zero rejected fixed_fee values. No PII, tenant/user rows, credentials, keys, or secrets were extracted.
- **Evidence boundary:** These checks verify the catalog state and application response only. They do not prove ordinary authenticated-user runtime behavior in Production, establish SQL-body equivalence from migration history alone, or authorize ledger repair. CI runs are isolated test evidence, not Production behavioral evidence.
- **Disposition / next action:** Keep CRITICAL-KI-01 **OPEN**. Obtain an owner-approved migration-governance decision identifying the supported reconciliation method and evidence required for this exact pair. Any future operation that writes to Production migration history requires separate explicit authorization and must not be a manual ledger edit or fabricated record. Separately define safe authenticated behavioral assurance if required by the acceptance criteria.
- **Protected boundaries:** No Production DDL/DML, migration application, or migration-ledger mutation was performed in this review. No changes to `main`, PR #128, deferred A3, or contract 067; no `service_role` authorization proof; rollback reference `docs/evidence/rollback_reference_field_tasks_20261205.md` unchanged. §6 remains **OPEN**; Gate G remains **Blocked / Out of Scope**; G7 and G8 are **Not Passed**.
- **CI follow-up:** The previously recorded runs `47532115020` (Database Contract) and `47532115008` (MIZAN CI) succeeded on the prior HEAD `9c21548dafe9a767c345a5659ca401225cdc5c5a`. They do not validate this documentation update; record fresh final runs against the new final HEAD.


## 13. RESOLVED-KI-01: field_tasks RLS (Migration Record Mismatch)

**Status:** RESOLVED — Owner Accepted Exception  
**Date Resolved:** 2026-12-05  
**Applied in Production:** Yes (verified via `pg_policies` and `pg_constraint`)  
**Migration Record Version:** `20261205143507`  
**Migration File Name:** `20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql`  
**Verification Reference:** CI Database Contract Run `47541390656` (success) and MIZAN CI Run `47541390645` (success).  
**Owner Decision:** Version mismatch is accepted as documentation-only. Applied policies match the intended file content within the recorded catalog verification scope. No `migration repair` or manual `schema_migrations` edit was performed; the owner accepted the migration-history deviation as unnecessary ledger risk for no functional benefit.  
**Reference:** Per `docs/audits/MIZAN_MIGRATION_HISTORY_NAME_RECONCILIATION_2026-10-17.md`, unjustified modification of migration history is prohibited.

**Closure boundary:** This closes the tracked migration-record mismatch by explicit owner exception. It does not convert catalog evidence or isolated CI into proof of ordinary authenticated-user behavior in Production, and it does not close §6, Gate G, G7, or G8. Historical CRITICAL-KI-01 entries above record the status and evidence available at their respective dates and are superseded by this owner disposition. No Production ledger mutation, migration repair, DDL/DML, or additional migration was performed for this closure.


## DEFERRED-KI-02: RAG Pipeline

**Status:** Deferred to Post-Delivery Sprint  
**Reason:** Requires owner decisions on source documents, ownership, retention, citations, quality metrics.  
**Current State:** Copilot works with direct RLS-scoped data sources (WP-07 Verified).  
**Target:** Post-delivery stabilization sprint.

## 14. PENDING-PROD-MIGRATION — WP-07 tenant metadata SELECT RLS (2026-12-05)

- **Classification:** PENDING-PROD-MIGRATION / Unverified — Production verification blocked by PostgreSQL 28P01.
- **Migration artifact:** supabase/migrations/20261205183000_wp07_tenant_metadata_select_rls.sql exists on docs/delivery-closure-pack and creates policy sel_tenants_copilot_scope on public.tenants for authenticated tenant-scope reads.
- **Production disposition:** Not proven applied. Under the required default rule, classify as PENDING-PROD-MIGRATION (verification blocked by 28P01), not Applied. No Production MCP execute_sql, list_tables, or alternate direct database access was attempted in this round. No CI result is used as evidence of Production application.
- **Potential impact:** The presence and effective definition of sel_tenants_copilot_scope are not confirmed in Production. Copilot tenant metadata scoping may therefore be incomplete in Production until the migration is applied and verified; do not claim complete tenant isolation from the repository artifact or CI alone.
- **Required follow-up (separate authorized Production window):** restore read-only MCP authentication; inspect migration history with the approved read-only query; if the WP-07 version is absent, obtain separate explicit migration-application authorization before any application; if present, verify the catalog policy definition read-only and update this status. This entry does not authorize migration application.
- **Evidence boundary:** Repository Git establishes the migration artifact. Prior Migration Audit records and the 28P01 connection blocker establish why current Production verification is unavailable. Neither proves absence from the live catalog. Default status is pending unless proven otherwise.

## 15. Production migration inventory — WP-05 / WP-06 / WP-07 / A3 (2026-12-05)

| Migration / artifact | Production status | Evidence classification | Notes |
|---|---|---|---|
| 20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql | Applied | Verified — prior Production catalog verification; owner accepted version mismatch under RESOLVED-KI-01 | Recorded at version 20261205143507; no ledger repair. Catalog verification scope only, not ordinary-user runtime proof. |
| 20261205120000_wp06_payment_role_permission_alignment.sql | Unverified / assumed not applied | Requires Further Evidence | Migration artifact exists in Git. No Production application proof in reviewed evidence. Keep distinct from test 072_wp06_four_role_tenant_authorization_behavior.test.sql, which is a CI contract/test, not a Production migration. |
| 20261205183000_wp07_tenant_metadata_select_rls.sql | PENDING-PROD-MIGRATION | Unverified — verification blocked by 28P01 | See §14. The sel_tenants_copilot_scope Production policy is not confirmed. |
| 20261201120000_a3_rls_migration_apply_and_verify.sql | Deferred | Explicit owner decision / Out of Scope | Not applied in this round. Contract 067 remains untouched and excluded. |

- CI migration-chain execution is isolated local test evidence; it does not change or certify Production migration state.
- No migration was applied, no DDL/DML was executed, and no supabase_migrations.schema_migrations read or write was attempted in this round.

# PACK-01 source dependency audit — reviewed revision

> **DRAFT — NOT APPLIED.** Pinned repository source review; no database queried or changed in this review.

## 1. Baseline and evidence limits
- Repository: `m86781653-crypto/mizanafter`
- Source baseline: `main` SHA `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.
- Previous review target: `a6f709b6b14d2a28116478fed9ebb4f92ad1761e`.
- Recursive tree: 328 blobs, not truncated; 147 SQL migrations and 77 TS/JS-family files.
- GitHub code search returned `incomplete_results=true`; no claim of exhaustive caller inventory is made.
- Directly fetched files are identified below. Production equivalence and effective ACLs are not established by repository source.

## 2. Invoice helper — confirmed source facts
Latest inspected definition:
- `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql`
- `private.mizan_issue_invoice_for_reading(uuid,date,date)`
- `RETURNS public.invoices`, PL/pgSQL, `SECURITY DEFINER`, `SET search_path = ''`.
- Fully qualified `public.*` / `private.*` references in the inspected body.

Body behavior:
1. Locks the source reading `FOR UPDATE`; errors if missing.
2. Resolves tenant timezone through project → tenant, default `Asia/Aden`.
3. Returns existing invoice for `source_reading_id` when present.
4. Locks meter and active customer and checks project linkage.
5. Uses persisted reading consumption.
6. Determines billing period and prior reading date.
7. Calculates tariff/household-history segments, allowances, tiered usage, fixed fees, arrears and total.
8. Inserts invoice with `source_reading_id`, tariff/version data and `calculation_snapshot`.
9. Writes invoice audit via `private.mizan_write_audit`.
10. Returns invoice.

**Security conclusion:** The inspected function body does not itself check `auth.uid()`, canonical role, or project permission. This is not proof of exposure: PostgreSQL EXECUTE ACL, schema USAGE, ownership, caller chain and effective privileges determine reachability. Those ACLs have not been established here. Keep this helper private to trusted server-side routines; never grant it to `authenticated`, `anon`, or `PUBLIC`.

## 3. Exact EXECUTE-privilege verification path (local only)
Run the read-only catalog queries in `LOCAL-VERIFICATION-RUNBOOK.md` against the isolated local Supabase DB after the complete migration chain has been applied. Do not use production for this test.

The runbook verifies:
- Function identity/signature, owner, SECURITY DEFINER, configured `search_path`, raw ACL and effective EXECUTE for `anon`, `authenticated`, `service_role`, `postgres`.
- Expanded explicit/default ACL including PUBLIC.
- `private` schema USAGE.
- Role membership and all same-name overloads.
- Trigger definitions and trigger-function security settings.
- Dependencies/callers where catalog dependencies can identify them, plus text search for dynamic/nested callers.
- Meter baseline writers and source consumers.

A `SECURITY DEFINER` caller can invoke a helper without the end-user having direct EXECUTE, so enumerate callers and verify each caller's identity/scope/ownership checks. Do not grant helper execution to clients to make the new RPC work.

## 4. Confirmed direct references and consumers
| Source | Confirmed use | Limitation |
|---|---|---|
| `20260928212000_billing_integrity_followup.sql` | Defines capture RPC; inserts reading, updates meter, calls invoice helper. | Historical definition, superseded later. |
| `20261025120000_recover_idempotent_meter_capture_after_deactivation.sql` | Replaces capture RPC; preserves auth/permission → idempotent retry lookup → inactive-meter check ordering and helper call. | Later migration supersedes it. |
| `20261025123000_use_tenant_timezone_for_mrx_billing.sql` | Latest inspected capture definition and invoice helper definition. | Full current catalog/production state not verified. |
| `src/lib/mirrorSync.ts` | Calls capture RPC and maps manual capture to `manual_exception`. | Legacy/parallel client consumer; no client edit authorized. |
| `src/lib/mrxOfflineQueue.ts` | Calls capture RPC; `resolveConflictMRXCapture` currently changes reading payload and method but reuses original `client_capture_id`. | Direct source fact; requires API/DB identity redesign. |
| `src/pages/ReadingsPage.tsx` | Calls `mrx_review_meter_reading`; queues and syncs captures. | Frontend consumer; unchanged. |
| `src/lib/mirrorMeterManual.ts`, `src/lib/mirrorMeterVision.ts` | Save helpers intentionally reject independent persistence and direct users to MRX. | Only these files inspected. |
| `supabase/tests/053_mrx_manual_exception_behavior.test.sql` | Uses legacy `operations_officer`; expects immediate invoice/meter advancement. | Conflicts with DEC-01 and DEC-05. |
| `supabase/tests/048_mrx_idempotent_retry_state_order.test.sql` | Asserts authorization/retry ordering. | Must be revised to stage capture and acceptance. |
| `supabase/tests/049_mrx_retry_after_deactivation_behavior.test.sql` | Expects invoice and baseline update during capture. | Must be split between capture and acceptance. |
| `supabase/tests/028_meter_reading_quality_review_contract.test.sql` | Covers quality review fields/RPC/triggers. | Preserve quality semantics; acceptance is a separate state. |
| `src/pages/BillingPage.tsx` | Reads invoices/payments and records payment; no direct invoice helper call found in inspected file. | Not a complete UI call-site scan. |

### Offline conflict resolution — corrected design requirement
The current `resolveConflictMRXCapture`:
- loads the conflict by original `client_capture_id`;
- calls `queueMRXCapture({...conflict, reading_value: verifiedReading, reading_method: 'manual_exception', ...})`;
- therefore overwrites the IndexedDB row under the same key and sends the changed payload under the same server idempotency key.

This violates immutable idempotency semantics. The corrected design is:
1. Original `client_capture_id` and payload are immutable and retained as the conflict/source record.
2. A resolution is a new capture/command with a **new** `client_capture_id` (new idempotency identity), plus an immutable `supersedes_capture_id`/original-reading reference and resolution reason/evidence.
3. Keep both records in offline storage; do not overwrite or delete the source conflict when creating the resolution.
4. Server persists the linkage and enforces uniqueness/idempotency on the new identity; it verifies project/meter scope and that the source conflict is eligible for resolution.
5. Only `operations_maintenance` with `meter.exception` may submit the manual-exception resolution. The original `meter_reader` identity cannot be silently converted into an exception actor.
6. This requires a future coordinated Frontend + RPC + schema change. It is specified here only; no application file or RPC signature is modified in this docs-only pack.

## 5. Trigger and side-effect chain
### `public.meter_readings`
- `trg_meter_reading_business_date`: BEFORE INSERT / UPDATE OF `reading_date, project_id`; calls `public.set_meter_reading_business_date()`.
- `trg_meter_reading_quality`: BEFORE INSERT / UPDATE of reading/evidence/status inputs; calls `private.mizan_assess_meter_reading_quality()`.
- `trg_meter_reading_quality_review_status`: BEFORE INSERT / UPDATE of anomaly/source evidence; calls `private.mizan_sync_meter_reading_quality_review_status()`.
- Additional touch/audit triggers were reported in earlier production evidence, but exact current definitions/order were not fully fetched in the repository-only pass. Local catalog inspection is mandatory.

### `public.invoices`
- BEFORE INSERT trigger `mizan_bind_invoice_source_reading` → `private.mizan_bind_invoice_source_reading()`; binds source reading and reading-derived fields.
- AFTER INSERT trigger `mizan_sync_meter_after_invoice` → `private.mizan_sync_meter_after_invoice()`; advances `meters.last_reading` and `last_reading_date`.
- `invoices_source_reading_uidx`: unique partial index on non-null `source_reading_id`.

### `public.meters`
The inspected capture body directly updates last-reading fields; invoice AFTER INSERT trigger also updates them. PACK-01 target is one baseline writer: invoice insert after final acceptance. Confirm all writers before implementing.

### Transaction boundary
Current capture RPC statements and their triggers execute within the same PostgreSQL transaction. A future acceptance RPC can preserve atomicity by validating/locking the reading and meter, persisting acceptance, invoking the existing invoice helper, and allowing invoice triggers/audit to execute in that same transaction. No direct meter update should be duplicated in the acceptance RPC.

## 6. Owner-approved Review / Final Acceptance resolution (2026-11-26)
The owner has now resolved the previous open policy question:
- Exactly the four canonical operational roles remain. No fifth role and no `operations_officer` substitution.
- `operations_maintenance` raises a manual exception with the dedicated permission only; it does not gain ordinary `meter.capture`, review of its own exception, or final acceptance.
- Quality `Review` and `Final Acceptance` are separate logical stages and separately recorded/audited events.
- Final acceptance is by canonical `project_manager` within the verified project/tenant scope.
- The one-role-per-tenant invariant remains in force. Do not assume two `project_manager` users can exist in one tenant.
- A distinct human reviewer may be used only where a separate user/account is independently delegated under the approved governance policy. The actual delegation source, scope, expiry/revocation, identity binding and effective permission must be proven from approved policy and live local schema/catalog before executable authorization is designed.
- Do not infer delegation from profile presence, a role label, caller-supplied actor ID, or service-role EXECUTE. If valid independent authorization cannot be proven, block the affected review/acceptance path; do not weaken least privilege.
- Separate stage records remain mandatory even if an approved policy explicitly permits the same human to perform both stages in a permitted non-exception case. No same-human exception is presumed.

**Status:** Owner policy decision = Resolved. Technical realization and evidence of delegated reviewer mechanism = Requires Further Evidence. This is not authorization to change role grants, add users/accounts, or modify production.

## 7. Other design blockers
1. Resolve exact role normalization and effective permission lookup; do not rely on role labels alone.
2. Replace review's broad `mizan_can_write_project(...,'meter_readings','update')` gate with a narrowly scoped action authorization only after validating helper semantics and current grants. Do not broaden table UPDATE.
3. Keep quality disposition (`not_required/pending/confirmed/rejected/waived`) distinct from final acceptance.
4. Verify helper EXECUTE ACL, schema USAGE, all callers and SECURITY DEFINER call chain using the runbook.
5. Existing retry lookup returns by client key/meter without proving payload equality. Add canonical payload fingerprint or equivalent immutable comparison only after matching the schema and all client payload fields.
6. Confirm invoice date arguments, source-reading binding, meter sync trigger and all other meter baseline writers locally.
7. Confirm M01 epoch model and M05 correction/settlement against actual schema and consumers before naming any relation/column.
8. Confirm approved governance mechanism for independent reviewer delegation; do not invent a new permission model.

## 8. Status
- Helper body and listed direct references: **Verified from repository source**.
- Helper EXECUTE reachability/effective ACL: **Requires Further Evidence**.
- Offline queue overwrite behavior: **Verified from source; fix requires coordinated future implementation**.
- Listed trigger functions and invoice unique index: **Verified from migration source**.
- Exhaustive all-blob caller/trigger/writer scan: **Requires Further Evidence**.
- Owner Review/Final Acceptance policy: **Resolved by owner decision (2026-11-26)**.
- Technical delegated-reviewer path and production equivalence: **Unverified / Requires Further Evidence**.

## 9. PACK-01 local replay evidence — Workflow #1159 (2026-11-26)

**Evidence provenance and limits**
- **Observed — workflow log:** GitHub Actions run #1159 (45857166248), workflow PACK-01 Isolated Catalog Audit, branch test/pack-01-catalog-audit, HEAD 5fba3c6f98a9e1e9b3c34e5fa8a5e760b4ddc9a6; completed/success. Evidence applies only to that isolated test-branch checkout.
- **Verified — local migration replay:** Supabase CLI 2.54.1; Docker-backed local stack started; supabase db reset --local completed and reported Finished supabase db reset. Replay reached migration 20261027130000_align_reference_admin_rls_helper.sql. No seed file was present. This is not production evidence.
- **Verified — local catalog:** private.mizan_issue_invoice_for_reading(uuid,date,date) was owned by postgres, SECURITY DEFINER, search_path empty; effective EXECUTE was false for anon, authenticated and service_role, true for postgres. Expanded ACL showed postgres=X/postgres only; no PUBLIC/client grant was shown.
- **Verified — local catalog:** private schema USAGE was false for anon and true for authenticated, service_role and postgres. Schema USAGE alone does not grant function EXECUTE.
- **Verified — local catalog:** public.mizan_create_invoice(uuid,uuid,uuid,date,date) was SECURITY DEFINER and its body calls the private invoice helper. Its effective EXECUTE ACL was not part of the targeted helper ACL query; wrapper reachability and authorization remain **Requires Further Evidence**.
- **Verified — local catalog:** targeted function-text scan showed mrx_capture_meter_reading, mizan_create_invoice and the private invoice helper. The capture routine checks meter.capture, additionally checks meter.exception for manual_exception, inserts the reading, directly updates meters.last_reading/last_reading_date, and calls the invoice helper. This confirms the current local migration-replay path still couples capture to baseline advance and invoice issuance.
- **Verified — local catalog:** seven enabled non-internal triggers were returned on the three target tables: three on meter_readings, three on invoices, and one on meters. Invoice triggers include BEFORE INSERT source-reading binding and AFTER INSERT meter synchronization. This is a scoped local inventory, not a complete production/application trigger inventory.
- **Verified — local catalog:** the index query returned 30 rows across meter_readings, meters and invoices. Relevant unique indexes: ux_meter_readings_client_capture_id (non-null client key), ux_meter_readings_meter_business_day (meter/business_date excluding exception/void), invoices_source_reading_uidx (non-null source_reading_id), and ux_meters_project_serial_number (non-null serial number per project). These constraints do not implement Meter Epoch or correction/settlement.
- **Verified — local catalog:** pg_depend returned no direct dependency rows for the helper, while stored PL/pgSQL text scan found callers. Empty pg_depend output is inconclusive for PL/pgSQL call graphs.
- **Observed — workflow log:** repository rg scan executed over src, supabase and docs and its step completed successfully. Detailed output was not retrievable because hidden .local-audit-logs/ was not uploaded. Exact match inventory and exhaustive caller coverage remain **Requires Further Evidence**.
- **Verified — local pgTAP:** 13 explicitly allowlisted tests completed with exit code 0 and PASS, totaling 92 assertions: 013, 014, 015, 022, 023, 030, 035, 041, 042, 043, 061, 065_api_role_maintain, and 065_reference_admin_rls_helper. Results apply only to the disposable local DB built by this run.
- **Observed — workflow log:** artifact upload reported No files were found with the provided path .local-audit-logs/; no artifact was published. Workflow success does not mean artifact capture succeeded.
- **Requires Further Evidence:** production equivalence/current production ACLs; complete source and Edge caller inventory; wrapper mizan_create_invoice ACL/authorization; all meter-baseline writers; triggers beyond the targeted local query; delegated reviewer mechanism; M01 epoch/reset model; M05 correction/settlement/ledger consumers.

**Safety boundary:** No production database was queried or changed by this local workflow. No FTR-sensitive tests 028, 048, 049, 053, or PostGIS test 033 were run. FIX-01/SU-567458 and FTR-01..05 Safe Hold remain unchanged. No M01–M05 draft is promoted to a migration.


## Workstream disposition — owner decision (2026-11-26)

<escape>**Stopped by Owner Decision.**</escape> PACK-01 follow-on work is stopped at the owner's direction. No further audit expansion, draft refinement, migration promotion, implementation, test execution, PR creation, merge, or deployment is authorized by this stop notice. Retain all prior source findings, local Workflow #1159 evidence, limitations, and unresolved items as historical records without deletion or retroactive reinterpretation. The branch and its M01–M05 drafts remain at their present state until the owner issues a subsequent explicit decision defining whether and how work may resume. This disposition is a stop state, not a completion, acceptance, or readiness finding.

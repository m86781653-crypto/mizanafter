# PACK-01 source dependency audit — reviewed revision

> **DRAFT — NOT APPLIED.** Pinned repository source review; no database queried or changed in this review.

## 1. Baseline and evidence limits
- Repository: `m86781653-crypto/mizanafter`
- Source baseline: `main` SHA `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.
- Review target: branch commit `b889e8aeacf9f9f883b6e026c59098e72a33cec1`.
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
Run these read-only catalog queries against the isolated local Supabase DB after the complete migration chain has been applied. Do not use production for this test.

### A. Function identity, owner, SECURITY DEFINER, configured search_path and raw ACL
```sql
SELECT
  p.oid::regprocedure AS function_identity,
  n.nspname AS schema_name,
  pg_get_userbyid(p.proowner) AS owner_name,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  p.proacl AS explicit_acl,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') AS service_role_can_execute,
  has_function_privilege('postgres', p.oid, 'EXECUTE') AS postgres_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading';
```

### B. Expand explicit/default ACL (including PUBLIC grantee)
```sql
SELECT
  p.oid::regprocedure AS function_identity,
  CASE WHEN x.grantee = 0 THEN 'PUBLIC'
       ELSE pg_get_userbyid(x.grantee) END AS grantee,
  x.privilege_type,
  x.is_grantable
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
CROSS JOIN LATERAL aclexplode(
  COALESCE(p.proacl, acldefault('f', p.proowner))
) AS x
WHERE n.nspname = 'private'
  AND p.proname = 'mizan_issue_invoice_for_reading'
ORDER BY grantee;
```

### C. Schema reachability and all function overloads/callers
```sql
SELECT
  has_schema_privilege('anon', 'private', 'USAGE') AS anon_private_usage,
  has_schema_privilege('authenticated', 'private', 'USAGE') AS authenticated_private_usage,
  has_schema_privilege('service_role', 'private', 'USAGE') AS service_role_private_usage;
```
Also inspect every migration occurrence of the exact signature and every `GRANT/REVOKE EXECUTE` affecting it; search all tracked source blobs (not GitHub code-search alone) for the helper name, dynamic SQL references, wrappers and trigger functions. Record inherited role membership and effective ACLs. A `SECURITY DEFINER` caller can invoke a helper without the end-user having direct EXECUTE, so enumerate its callers and verify each caller's identity/scope/ownership checks. Do not grant helper execution to clients to make the new RPC work.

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

Do not merely call `crypto.randomUUID()` and overwrite the old IndexedDB row: a new key without durable source linkage/audit is insufficient.

## 5. Trigger and side-effect chain
### `public.meter_readings`
- `trg_meter_reading_business_date`: BEFORE INSERT / UPDATE OF `reading_date, project_id`; calls `public.set_meter_reading_business_date()`.
- `trg_meter_reading_quality`: BEFORE INSERT / UPDATE of reading/evidence/status inputs; calls `private.mizan_assess_meter_reading_quality()`.
- `trg_meter_reading_quality_review_status`: BEFORE INSERT / UPDATE of anomaly/source evidence; calls `private.mizan_sync_meter_reading_quality_review_status()`.
- Additional touch/audit triggers are reported in earlier production evidence, but their exact current definitions and ordering were not fully fetched in this repository-only pass. Local catalog inspection is mandatory.

### `public.invoices`
- BEFORE INSERT trigger `mizan_bind_invoice_source_reading` → `private.mizan_bind_invoice_source_reading()`; binds source reading and reading-derived fields.
- AFTER INSERT trigger `mizan_sync_meter_after_invoice` → `private.mizan_sync_meter_after_invoice()`; advances `meters.last_reading` and `last_reading_date`.
- `invoices_source_reading_uidx`: unique partial index on non-null `source_reading_id`.

### `public.meters`
The inspected capture body directly updates last-reading fields; invoice AFTER INSERT trigger also updates them. PACK-01 target is one baseline writer: invoice insert after final acceptance. This must be confirmed by a complete scan of all writers before implementing.

### Transaction boundary
Current capture RPC statements and their triggers execute within the same PostgreSQL transaction. A future acceptance RPC can preserve atomicity by validating/locking the reading and meter, persisting acceptance, invoking the existing invoice helper, and allowing invoice triggers/audit to execute in that same transaction. No direct meter update should be duplicated in the acceptance RPC.

## 6. Role and review/acceptance separation
- Owner decision: `operations_maintenance` raises manual exceptions using dedicated `meter.exception`, without `meter.capture`, self-review or self-acceptance.
- Owner decision: final acceptance is by `project_manager` in project scope.
- The repository has a four-role invariant test; the uniqueness behavior must be read from the exact schema/index and tested locally.
- **Do not assume two distinct `project_manager` users can exist in one tenant.** Distinct workflow states do not by themselves guarantee distinct human actors.
- A safe draft must preserve separate Review and Final Acceptance states, prohibit the exception raiser from reviewing/accepting their own exception, and block final acceptance until a review decision exists. However, the identity authorized to perform Review and the distinct-human requirement are not settled by DEC-01..05 in the evidence reviewed here.
- Do not assign Review to `operations_maintenance` by assumption: the same actor may have raised the exception. Do not invent a fifth role or weaken the four-role constraint. Record an owner decision before finalizing grants and tests.

## 7. Other design blockers
1. Resolve exact role normalization and effective permission lookup; do not rely on role labels alone.
2. Replace review's broad `mizan_can_write_project(...,'meter_readings','update')` gate with a narrowly scoped action authorization only after validating helper semantics and current grants. Do not broaden table UPDATE.
3. Keep quality disposition (`not_required/pending/confirmed/rejected/waived`) distinct from final acceptance.
4. Verify helper EXECUTE ACL, schema USAGE, all callers and SECURITY DEFINER call chain using the queries above.
5. Existing retry lookup returns by client key/meter without proving payload equality. Add canonical payload fingerprint or equivalent immutable comparison only after matching the schema and all client payload fields.
6. Confirm invoice date arguments, source-reading binding, meter sync trigger and all other meter baseline writers locally.
7. Confirm M01 epoch model and M05 correction/settlement against actual schema and consumers before naming any relation/column.

## 8. Status
- Helper body and listed direct references: **Verified from repository source**.
- Helper EXECUTE reachability/effective ACL: **Requires Further Evidence**.
- Offline queue overwrite behavior: **Verified from source; fix requires coordinated future implementation**.
- Listed trigger functions and invoice unique index: **Verified from migration source**.
- Exhaustive all-blob caller/trigger/writer scan: **Requires Further Evidence**.
- Current production ACL/trigger equivalence: **Unverified**.

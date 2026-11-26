# PACK-01 source dependency audit

> **DRAFT — NOT APPLIED.** Repository source review only; no database was queried or changed in this task.

## 1. Baseline and coverage

- Repository: `m86781653-crypto/mizanafter`
- Base ref: `main`
- Verified base SHA: `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`
- Recursive Git tree: 328 blobs, not truncated; 147 SQL migrations and 77 TS/JS-family files.
- The GitHub code-search endpoint returned zero results with `incomplete_results=true` for each target identifier. Therefore that search is **not** evidence of no further call sites.
- Files below were fetched directly at the pinned SHA. This is a focused source inventory, not yet a proven exhaustive scan of every blob's content.

## 2. Authoritative invoice helper

### Definition
The latest definition found in the inspected migration chain is:

- `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql`
- Function: `private.mizan_issue_invoice_for_reading(uuid, date, date)`
- `RETURNS public.invoices`
- `LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''`
- Uses fully qualified `public.*` and `private.*` references.

The body:
1. Locks the target `public.meter_readings` row `FOR UPDATE`; raises `READING_NOT_FOUND` if absent.
2. Resolves the tenant timezone from project → tenant, defaulting to `Asia/Aden`.
3. Returns the existing invoice if `invoices.source_reading_id = p_reading_id` already exists.
4. Locks the matching meter and active customer; validates their project linkage.
5. Derives consumption from the stored reading's `consumption`.
6. Determines the prior reading date and billing period in the tenant timezone.
7. Segments the period across effective tariff and household-history changes; computes allowance, included/tiered consumption, fixed fee, arrears and grand total.
8. Inserts one invoice with `source_reading_id`, tariff/version fields, period values and a detailed `calculation_snapshot`.
9. Writes `INVOICE_CREATED_AUTOMATICALLY` through `private.mizan_write_audit`.
10. Returns the invoice row.

### Important boundaries / questions
- The helper itself does not perform an explicit `auth.uid()`, role, or project-write permission check in the inspected body. Its intended caller is the protected capture RPC, but the exact EXECUTE ACL and all indirect call paths must be verified from the complete ACL inventory before retaining or changing this trust boundary.
- The helper checks idempotency by source-reading ID, and the unique partial index `invoices_source_reading_uidx` is created by `20260926162000_bind_invoice_to_mrx_reading.sql`. Preserve both application-level replay and database uniqueness.
- Invoice insertion invokes `private.mizan_bind_invoice_source_reading()` before insert and `private.mizan_sync_meter_after_invoice()` after insert (see trigger chain below). The latter advances `meters.last_reading`; do not also update that baseline in the acceptance RPC.
- Invoice math and history are non-trivial. Do not replace the helper with a simplified invoice path or reimplement its tariff/household calculations in a new RPC.

## 3. Call sites and consumers confirmed in fetched source

| Location | Use | Evidence / implication |
|---|---|---|
| `supabase/migrations/20260928212000_billing_integrity_followup.sql` | Defines a version of `public.mrx_capture_meter_reading`; calls `private.mizan_issue_invoice_for_reading` after inserting a `recorded` reading and after updating `meters.last_reading`. | Direct server-side call site. |
| `supabase/migrations/20261025120000_recover_idempotent_meter_capture_after_deactivation.sql` | Replaces capture RPC and retains the helper call; retry lookup occurs after auth/permission checks and before inactive-meter rejection. | Later capture definition and retry ordering. |
| `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql` | Replaces capture RPC to use tenant timezone and defines the latest helper body. | Latest inspected function definition and direct call site. |
| `src/lib/mirrorSync.ts` | Calls `mrx_capture_meter_reading`; maps MANUAL to `manual_exception`; comment says invoice issuance is atomic with capture. | Legacy/parallel offline sync consumer; must be reconciled in later frontend work, not modified in this pack. |
| `src/lib/mrxOfflineQueue.ts` | Calls `mrx_capture_meter_reading`; conflict resolution re-queues the same `client_capture_id` with a changed reading value and `manual_exception`. | Important idempotency-payload conflict: same key + changed payload can replay the original reading. Must be resolved with a new immutable resolution identity linked to the original, not silently reusing the old key. |
| `src/pages/ReadingsPage.tsx` | Calls `mrx_review_meter_reading`; queues new captures through `addPendingReading` and `syncPendingReadings`; UI displays quality review status. | Frontend consumer; no frontend changes authorized in this pack. |
| `src/lib/mirrorMeterManual.ts` | Manual save helper intentionally throws and states persistence must use MRX with `meter.exception`. | No independent manual write path in this file. |
| `src/lib/mirrorMeterVision.ts` | Declares MRX as authoritative persistence; save helper intentionally throws. | No independent server persistence path in this file. |
| `supabase/tests/053_mrx_manual_exception_behavior.test.sql` | Tests manual exception using noncanonical `operations_officer`, expects immediate invoice and meter advancement. | Existing contract conflicts with owner DEC-01/DEC-05; redesign required, not permission expansion. |
| `supabase/tests/048_mrx_idempotent_retry_state_order.test.sql` | Asserts auth → permission → existing capture → inactive guard → insert order and helper invocation. | Must be updated for the staged capture/acceptance lifecycle while preserving retry safety. |
| `supabase/tests/049_mrx_retry_after_deactivation_behavior.test.sql` | Behavior test expects capture to issue one invoice and advance the meter immediately. | Must be split into capture-persistence and final-acceptance behavior. |
| `supabase/tests/028_meter_reading_quality_review_contract.test.sql` | Asserts review RPC, quality review fields and trigger behavior. | Preserve these quality-review semantics; add a distinct final-acceptance contract. |
| `src/pages/BillingPage.tsx` | Reads invoices/payments and records payments; no invoice-creation RPC call in the fetched file. | Billing UI consumes invoice records, not the issuance helper directly. |

### Inventory limitation
The repository tree is complete, but code-search indexing is incomplete and a content scan of all 328 blobs was not completed. Therefore “all call sites” remains **Requires Further Evidence**. The table lists all direct references confirmed in the fetched source files, not a claim that no other indirect or dynamic call exists.

## 4. Trigger dependency chain established from migration source

### `public.meter_readings`
- `trg_meter_reading_business_date` — BEFORE INSERT OR UPDATE OF `reading_date, project_id`; calls `public.set_meter_reading_business_date()`; computes `business_date` using the project tenant timezone.
- `trg_meter_reading_quality` — BEFORE INSERT OR UPDATE OF reading/evidence/status columns; calls `private.mizan_assess_meter_reading_quality()`; computes anomaly evidence and `reading_quality`.
- `trg_meter_reading_quality_review_status` — BEFORE INSERT OR UPDATE OF anomaly/source evidence columns; calls `private.mizan_sync_meter_reading_quality_review_status()`; sets `pending` or `not_required`, clearing previous review fields when evidence changes.
- Additional audit/touch triggers exist in the broader production evidence record, but their exact current definitions and ordering were not re-read in this repository-only task; verify locally before finalizing trigger order.

### `public.invoices`
- `mizan_bind_invoice_source_reading` — BEFORE INSERT; calls `private.mizan_bind_invoice_source_reading()`; resolves the matching reading and sets `source_reading_id`, `previous_reading`, and `consumption_m3`.
- `mizan_sync_meter_after_invoice` — AFTER INSERT; calls `private.mizan_sync_meter_after_invoice()`; updates `public.meters.last_reading` and `last_reading_date` from the inserted invoice/source reading.
- `invoices_source_reading_uidx` — unique partial index on non-null `source_reading_id`.

### `public.meters`
- The inspected MRX capture body currently updates `last_reading` and `last_reading_date` directly.
- Invoice AFTER INSERT trigger also updates these values. This creates two writers in the present capture → invoice chain. PACK-01 must remove the capture-side update and make the invoice insert the sole baseline-advance event, but only after confirming there are no other meter-baseline writers and no hidden side effects.

### Transaction implication
PostgreSQL executes the RPC's statements and its triggers in one transaction. In the present flow, capture insert, direct meter update, invoice insert, source binding, invoice-trigger meter update and audit all roll back together if the RPC raises. The new design should preserve this atomic property while moving the transaction boundary from “capture” to “final acceptance”.

## 5. Existing permission and role evidence
- `20260925214200_reconstruct_governed_database_objects.sql` seeds `public.mizan_role_permissions`; historical entries include broad `meter.capture` and `meter.exception` for legacy roles and `project_manager`.
- The current owner decisions override use of the legacy `operations_officer` role as a substitute.
- Current canonical role constraints are covered by `supabase/tests/060_four_operational_role_invariant.test.sql`.
- Do not assume permission catalog rows alone establish current effective access. Resolve current role normalization, effective permission resolution, project scope and function EXECUTE ACL locally.

## 6. Existing draft-level design blockers
1. Exact canonical profile/role mapping and effective permissions must be reconciled against the final migration chain.
2. `mrx_review_meter_reading` currently requires `private.mizan_can_write_project(project_id,'meter_readings','update')`; current owner direction forbids broadening this to a general UPDATE grant.
3. `quality_review_status` is a quality disposition, not final acceptance. A new final-acceptance state must not overload `confirmed` or `waived`.
4. The four-role-per-tenant unique index may make two different `project_manager` human identities impossible within one tenant. Owner decision is required on who performs quality review vs final acceptance, without inventing a fifth role.
5. Existing MRX conflict resolution reuses a stable capture ID after changing the payload; it must be redesigned as a linked correction/replacement identity.
6. Current invoice helper has no explicit authorization check in its body; validate that it remains private-only and reachable solely through the intended authorized acceptance path.

## 7. Status
- Function body and principal direct capture call sites: **Verified from repository source**.
- ReadingsPage and offline queue consumers: **Verified from fetched source**.
- Trigger chain above: **Verified for the listed triggers from migration source**.
- Exhaustive all-blob caller/trigger inventory: **Requires Further Evidence**.
- Current production function/ACL/trigger equivalence: **Unverified in this read-only repository round**.

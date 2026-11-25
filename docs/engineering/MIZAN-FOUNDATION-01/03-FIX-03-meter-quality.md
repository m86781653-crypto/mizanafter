# FIX-03 — Meter Quality, Review & Final Acceptance

**Status:** Design candidate — Not Ready. **Priority:** P0.  
**Protected state:** `FTR-01..05 = Safe Hold`. No execution authorized.

## Required lifecycle

`Capture → Validation/Sync → Quality Assessment → Review → Final Acceptance → Meter State Update → Invoice`

Capture, quality assessment, review, final acceptance, meter-state update and invoice issuance are distinct lifecycle stages. Successful capture/sync is not final acceptance.

## Role separation

- `meter_reader`: capture evidence.
- `project_manager`: governed review/final acceptance when authorized.
- `operations_maintenance`: operational exceptions only within approved permissions.
- `collection_officer`: payment recording, not reading approval.

Do not broaden roles simply to make an existing path pass. Exact permissions require reconciliation against role catalog, RPC guards and RLS.

## Invariants

1. Waiver requires explicit approval, reviewer identity, reason and timestamp; preserve the failed quality observation.
2. A decreasing reading requires a separate reset/exception path, documented reason and authorized approval.
3. Final acceptance is an explicit transition; never infer it from capture, OCR confidence, sync or quality review.
4. `meters.last_reading` changes only after final acceptance.
5. Acceptance, meter update, applicable invoice and audit event are atomic or leave no partial success.
6. Meter replacement/reset creates a new epoch linked to prior epoch and physical identity evidence.
7. FTR-01..05 remain blocked from invoicing and automatic meter-state advancement until separately resolved by owner-approved criteria.
8. Preserve original capture/evidence; append correction and decision events.
9. Retries cannot duplicate acceptance, invoice or meter-state effects.
10. Preserve event/capture, server receipt, review and acceptance timestamps distinctly.

## Evidence status

Prior project evidence recorded that `mrx_capture_meter_reading` updated `meters.last_reading` and invoked invoice issuance in the capture flow; `mrx_review_meter_reading` changed quality/review state without proving a separate final-acceptance lifecycle. Prior production evidence indicated invoice issuance could precede independently evidenced final acceptance. Role analysis recorded permission mismatches. Test 053 was recorded as inconsistent with the target design.

These are prior findings, not fresh behavioral tests in this package. No tests were run. Current production behavior requires independent verification.

## Future acceptance evidence

- Positive/negative capture and review authorization by role.
- Review and final acceptance are separate transitions.
- Meter state is unchanged before acceptance and changes exactly once after it.
- Invoice is absent before acceptance and created exactly once at the approved boundary.
- Injected failures prove atomicity across acceptance, meter update, invoice and audit.
- Decreasing reading, reset and meter-epoch scenarios preserve history.
- FTR-01..05 do not invoice or advance meter state.
- Duplicate/replayed acceptance is rejected or returns the original result idempotently.
- Regression covers reports, offline sync and billing.

## Open dependencies

Confirm final-acceptance actor/dual control, invoice boundary and exception disposition where not already defined; reconcile role permissions and test 053 before implementation. This specification does not reopen FIX-01/FIX-02.

**Prior disposition:** Partially Implemented / Not Ready. Not retested in this package.

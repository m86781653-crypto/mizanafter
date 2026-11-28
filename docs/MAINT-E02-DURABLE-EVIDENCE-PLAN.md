# MAINT-E02 — Durable Evidence Upload Lifecycle & Controlled Cleanup

**Status:** Implementation present on the isolated engineering branch; database-contract verification, concurrency acceptance, Storage integration acceptance, and field UAT remain open. **Not deployed, not merged, not accepted.**

## 1. Owner decisions and immutable boundaries

Owner-approved design:
- Durable Upload Intent + Atomic Finalization + Controlled Cleanup.
- Automatic cleanup may be designed, but no deletion is activated without a separate explicit owner approval.
- No historical Storage object may be deleted without conclusive per-object reference evidence and separate authorization.
- Retention duration remains undecided pending operational and field-retention requirements.

Current implementation deliberately preserves these boundaries:
- `expires_at` has no default and remains NULL; no intent is eligible for cleanup.
- No cron, scheduled job, queue trigger, or automatic invocation is configured.
- Cleanup endpoint requires an authenticated user and project permission; it does not use `service_role`.
- Cleanup is limited to exact object paths represented by new staged-intent rows. Historical paths are outside its scope.
- No production database, Storage, Auth, permissions, secrets, or services were accessed or changed.
- No migration was applied to any database; no Edge Function was deployed.

## 2. Baseline and traceability

| Item | Verified value |
|---|---|
| Repository | `m86781653-crypto/mizanafter` |
| Work branch | `delivery/isolated-engineering-fixes-20261126` |
| Source and migration snapshot SHA | `3ecb0fb6ee23b89768c92421f6ecb86f0069e995` |
| Documentation update commit | `955d195f64502cbfa8656aa4017accf8a5795fe4` |
| Main SHA | `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46` |
| Compare at source snapshot | 136 commits ahead, 0 behind; one subsequent documentation-only commit is recorded above |
| Application CI | Run `46153125103`, push, completed/success on exact source/migration snapshot SHA `3ecb0fb6ee23b89768c92421f6ecb86f0069e995`; subsequent change is documentation-only |
| Evidence date | 2026-11-28 |
| Environment | GitHub source and CI only; no production access |

The main branch SHA remained unchanged at the time of this record. The branch has not been merged and no deployment was performed.

## 3. E02-0 — Repository inventory

### E02-0-F01 — Upload is not represented by a durable intent

- **Component:** Maintenance frontend / Storage / interruption capture RPC.
- **Requirement:** A retry after an ambiguous upload or RPC response must recover the same operation without duplicate evidence or unsafe deletion.
- **Evidence:** `src/pages/MaintenancePage.tsx`; `src/lib/interruption-evidence-lifecycle.ts`; repository revision shown above.
- **Method:** Read-only source inspection.
- **Observed:** The prior flow uploaded to `meter-readings` and then called `mizan_capture_interruption_meter_reading`; no durable upload-intent record existed in that client path.
- **Limit:** This proves the inspected repository behavior, not the live Storage inventory or the existence of external cleanup processes.
- **Classification:** Verified Finding.
- **Impact:** A lost response can leave an uploaded object without a committed interruption-reading link; the client cannot identify the upload by a durable operation ID.
- **Recommendation:** Use an actor-scoped durable intent and an atomic finalization transaction.

### E02-0-C01 — Existing database finalization is transactional for reading/link writes

- **Component:** PostgreSQL interruption capture RPC.
- **Evidence:** `supabase/migrations/20260930210100_harden_interruption_evidence_function.sql` and subsequent migration definitions.
- **Method:** Read-only function-body inspection.
- **Observed:** The interruption RPC locks the interruption row, invokes the production-reading RPC, then writes the stop/restart reading link in the same database transaction.
- **Limit:** Existing code does not establish that the Storage object bytes are retrievable; the prior client upload occurs outside the database transaction.
- **Classification:** Verified Control with a remaining cross-service lifecycle gap.
- **Impact:** Database reading/link atomicity exists, but upload/Storage lifecycle is not atomic with the database transaction.

### E02-0-S01 — Storage policies are shared across three runtime paths

- **Component:** Supabase Storage bucket `meter-readings`.
- **Evidence:** Repository-wide scan of 147 migration files; matching Storage policy definitions are in:
  - `20260925233200_meter_readings_storage.sql`
  - `20260929231500_water_production_evidence_storage.sql`
  - `20260930195500_harden_interruption_evidence_storage_boundary.sql`
- **Method:** Read-only source scan for `storage.objects` and `storage.buckets`.
- **Observed:** Existing Storage policies are shared by the Maintenance interruption path, ordinary Water Production evidence, and offline MRX evidence.
- **Limit:** Migration source is not proof of the effective live policy set or current bucket settings.
- **Classification:** Verified Finding for repository policy definitions; live state Requires Further Evidence.
- **Impact:** Any policy change must be scoped to the new `_staged` path and preserve legacy path behavior.

### E02-0-R01 — Runtime client inventory

- **Component:** Frontend and offline sync.
- **Evidence:** Read-only scan of 66 TypeScript/JavaScript source files.
- **Observed runtime clients:**
  1. `src/pages/MaintenancePage.tsx` — interruption evidence upload.
  2. `src/pages/WaterProductionPage.tsx` — ordinary water-production evidence upload.
  3. `src/lib/mirrorSync.ts` — offline MRX meter-reading upload.
- **Classification:** Verified Finding.
- **Impact:** The new policy guards are restricted to the staged interruption path; Water Production and offline MRX paths are not intentionally changed.
- **Limit:** Behavioral regression against a live Storage service has not been run.

### E02-0-U01 — Live schema and object inventory

- **Component:** Production PostgreSQL and Storage.
- **Evidence:** No production connection or query was performed, by instruction.
- **Result:** Current live schema drift, effective policies, bucket file-size/MIME settings, object inventory, actual orphan files, and external cleanup processes remain Unverified.
- **Recommendation:** Validate only in an isolated non-production Supabase environment. Do not infer live state from migrations.

## 4. Implementation packages

| Package | Scope | Current state | Remaining evidence |
|---|---|---|---|
| E02-1 | Intent table, idempotency, actor/project checks, staged path, Storage RLS guards, capture trigger, finalization RPC | Implemented in branch migrations | Clean migration-chain execution and SQL contracts |
| E02-2 | Maintenance UI recovery, same-tab retry identity, Storage API info check, atomic finalize | Implemented in source | CI passed; Storage integration and field E2E remain |
| E02-3 | Cleanup claim/complete/fail RPCs and user-scoped Edge Function | Implemented as dormant code | Deno typecheck, isolated Storage delete integration, owner retention policy |
| E02-4 | Unit and database contract tests | Unit tests included in CI; SQL tests added | SQL contract workflow and independent-session concurrency tests |
| E02-5 | Retention and cleanup activation | Not activated | Operational retention decision and separate explicit owner approval |

### E02-1 — Database and Storage controls

Added migration sequence:
- `20261128160000_durable_interruption_evidence_upload_intents.sql`
- `20261128170000_enforce_intent_finalization_in_interruption_rpc.sql`
- `20261128180000_harden_intent_expiry_and_upload_gate.sql`
- `20261128190000_resolve_current_storage_object_metadata.sql`
- `20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql`
- `20261128210000_preserve_cleanup_reference_conflict_state.sql`
- `20261128220000_make_cleanup_claim_retry_idempotent.sql`
- `20261128230000_add_owned_evidence_intent_lookup.sql`
- `20261128240000_recheck_references_at_storage_delete.sql`
- `20261128250000_block_multiversion_staged_cleanup.sql`
- `20261128260000_preserve_intent_audit_without_operational_delete_fks.sql`
- `20261128270000_revalidate_interruption_before_staged_upload.sql`

Key controls:
- Intent rows are not directly readable or writable by `authenticated`; access is through scoped RPCs.
- Upload is permitted only after intent status becomes `uploading`.
- Staged paths use the dedicated `_staged` segment; restrictive policies do not intentionally narrow non-staged Water Production or MRX paths.
- The capture trigger requires a transaction-local marker set only by the governed interruption capture RPC. The interruption row/link update and intent commit occur in that same transaction.
- Storage metadata lookup handles schemas with and without `archived_at`, selecting the current object version.
- Storage metadata is read-only; object deletion is only through the Storage API.
- Storage DELETE is denied unless a valid cleanup claim exists, exactly one Storage metadata version exists, and no known database reference exists at policy evaluation time.
- Intent audit rows do not add foreign-key delete blockers to core project/interruption/meter/reading/profile records; governed RPCs validate those relationships, and the Storage upload policy revalidates the live interruption and active meter.
- No retention value is assigned; `expires_at` remains NULL.

### E02-2 — Maintenance client

- Added `src/lib/interruption-evidence-upload.ts` to resume a verified pending upload, retry the same in-flight file against its original intent, or cancel a superseded intent without deleting its object.
- Updated `src/pages/MaintenancePage.tsx` to create/mark/upload/finalize through the new RPC sequence.
- The authenticated Storage `info` API verifies object retrieval and size before finalization; the database also checks current Storage metadata, owner, and expected size.
- Water Production and offline MRX client upload code was not modified.
- No error path performs Storage deletion.

### E02-3 — Dormant cleanup design

- Added claim, complete, and fail RPCs for staged intent cleanup.
- Added `supabase/functions/mizan-interruption-evidence-cleanup/index.ts`.
- Added explicit `verify_jwt = true` in `supabase/config.toml`.
- The worker accepts only an intent ID; the path comes from the database claim.
- It uses the authenticated user's Storage API permissions; no `service_role` key/path.
- It calls Storage `info` and deletes only the exact current version ID when versioning is enabled. It refuses a current delete marker and fails closed when the versioning state cannot be confirmed.
- The claim and Storage DELETE policy require exactly one Storage metadata version and recheck database references. Multi-version paths are blocked for manual review; no prior version is deleted by the worker.
- No schedule or trigger invokes the worker.
- Since `expires_at` remains NULL, all current intents are ineligible for cleanup.
- No historical Storage object is enumerated or deleted.

## 5. Verification evidence and limitations

### Application CI

- **Run:** `46152048395`
- **SHA:** `6f32630b38ad778e4451b4b0dc9a9d60281bf368`
- **Result:** completed / success.
- **Bun:** 56 passed, 0 failed.
- **Playwright/Chromium:** 11 passed.
- **TypeScript:** success.
- **ESLint:** 0 errors; 119 warnings.
- **Production build:** success.
- **Static contract checks:** success.

This CI does not prove database migration execution, PostgreSQL concurrency safety, Storage API behavior, Deno Edge Function type correctness, field operation, or production readiness.

### Storage object versioning

Supabase's current documentation describes object versioning as Public Alpha. With versioning enabled, deleting by path creates a delete marker and retains earlier versions; deleting a specific `versionId` permanently deletes only that version. The worker therefore uses `info` to identify the current version, refuses delete markers, and the database refuses claims when more than one metadata version exists. The actual `meter-readings` bucket versioning status remains Unverified because no live Storage settings were read.

Public references:
- https://supabase.com/docs/guides/storage/buckets/object-versioning
- https://supabase.com/docs/guides/storage/management/delete-objects
- https://supabase.com/docs/guides/storage/schema/design

### Database contract tests

- `supabase/tests/032_maintenance_lifecycle_final_contract.test.sql` now contains 56 assertions for the intent table, RLS/ACLs, triggers, staged Storage policies, retention default, cleanup RPC ACLs, version-aware metadata helper, and delete-time reference guard.
- **Execution status:** Not run.
- The existing `.github/workflows/database-contract.yml` supports manual `workflow_dispatch`; it does not run on pushes to this isolated delivery branch.
- No workflow changes were made to force execution.

### Not executed

- No live or isolated database migration run.
- No two-session PostgreSQL concurrency test.
- No Storage upload/info/remove integration test.
- No Deno typecheck for the new Edge Function.
- No field UAT.
- No backup/restore test for this feature.
- No production reads or writes.

## 6. Risks, blockers, and required evidence

1. **Database migration chain — Blocked:** manually run the existing Database Contract workflow on branch `delivery/isolated-engineering-fixes-20261126`; review the complete migration and SQL contract output.
2. **Concurrency — Requires Further Evidence:** run independent PostgreSQL sessions racing finalize vs cleanup claim, duplicate stop/restart captures, and repeated claims in an isolated test project.
3. **Storage integration — Requires Further Evidence:** verify upload gate, object info, delete claim RLS, failed delete, successful delete, and ambiguous delete response using the Storage API in an isolated environment.
4. **Edge Function — Requires Further Evidence:** run Deno typecheck and authenticated integration tests. Do not deploy yet.
5. **Retention — Blocked by owner policy:** determine retention only after operational/field requirements are documented.
6. **Cleanup activation — Blocked:** separate explicit owner approval is required after all cleanup tests pass. No activation is included in the current branch work.
7. **Legacy compatibility — Requires Further Evidence:** regression-test ordinary Water Production and offline MRX upload/acknowledgement paths against the staged-path guards.

## 7. Acceptance criteria

MAINT-E02 is not closed until all of the following are evidenced:
- Clean migration-chain execution and all 52 SQL contract assertions passing.
- Independent-session concurrency tests proving no committed reading references a deleted object and no cleanup claim can race a finalization.
- Storage API integration tests for upload, info, delete authorization, and ambiguous outcomes.
- Deno typecheck and authenticated Edge Function tests.
- Regression of Maintenance, Water Production, offline MRX, OCR, and offline sync.
- Field/UAT evidence for stop and restart evidence recovery.
- Owner-approved retention duration.
- Separate explicit owner approval before enabling any cleanup schedule or invoking cleanup at scale.

## 8. Rollback and release boundaries

- No merge, PR, migration application, Edge Function deployment, scheduling, or release has occurred.
- Rollback must preserve intent/audit rows and must not delete Storage objects.
- Before any deployment, review the complete additive migration chain as a unit; do not revert one dependent migration independently.
- Any production application, cleanup activation, merge, or deployment requires its own explicit approval.
- Finance remains gated until Maintenance acceptance or an explicit owner decision authorizing a documented exception.

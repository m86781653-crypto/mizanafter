# FIX-04 — Offline Identity & Conflict Resolution

**Status:** Design candidate — Requires Further Evidence. **Priority:** P0. No execution authorized.

## Scope
Existing paths only: `mirrorSync.ts`, `mirrorOfflineDb.ts`, `mrxOfflineQueue.ts`, Auth/session flows and `mrx_capture_meter_reading`. No parallel offline subsystem.

## Invariants
1. Bind every queued capture to capture-time user identity and tenant/project.
2. Sign-out/account switch must never submit prior-user work under the next user's `auth.uid()`.
3. Revalidate identity, membership, role, project and meter authorization at sync time.
4. Preserve event time separately from local creation, server receipt, review and sync times.
5. Client capture ID is an immutable idempotency key: exact retry returns original outcome; changed payload under same key is rejected.
6. Conflict resolution creates a new linked event/key; never mutate the original payload under the same key.
7. Delete local evidence only after durable server acknowledgement and durable local synced-state persistence.
8. Enforce project-scoped Storage authorization server-side; client project ID is not authorization.

## Source observations
The inspected `mirrorSync.ts` PendingReading interface has project/meter/customer/client IDs but no explicit `createdByUserId`; sync uses the currently authenticated Supabase client. The inspected `mrxOfflineQueue.ts` MRXCapture interface has project/client-capture IDs but no explicit capture-owner field in the interface shown; it uses IndexedDB database `mizan-mrx`.

Prior analysis recorded a possible risk where changed payload reuses `client_capture_id`, while server idempotency may return the existing capture. Full RPC/UI call-chain verification remains required. These source observations do not prove cross-user submission, data exposure or a production incident.

## Target protocol
Persist an immutable envelope (capture ID, owner, tenant/project, entity IDs, payload fingerprint/version, event time, local time and evidence references). Quarantine prior-owner items on sign-out/account change. Sync only current-owner items after server-side authorization. Exact key/payload retries return the original outcome; altered payload conflicts. Resolution uses a new linked key/event with actor, reason and time. Persist acknowledgement and synced state before deleting local evidence.

## Conflict behavior
| Case | Required behavior |
|---|---|
| Exact retry | Original outcome; no duplicate effect |
| Same key, changed payload | Reject; preserve original |
| Stale reading | Preserve; governed review/exception |
| Identity/project changed | Quarantine |
| Missing evidence | Recoverable failure |
| Membership revoked | Reject sync; preserve evidence |
| Timeout after server commit | Retry same key; return original |
| Account switch | Never submit under new identity |

## Future acceptance
Test restart durability; shared-device two-user isolation; sign-out/account-switch; authorization recheck; exact retry; altered-payload rejection; new linked resolution key; upload-timeout recovery; evidence retention; cross-project Storage denial; Arabic RTL status clarity.

Open questions: canonical queue per workflow, session hooks, server payload-fingerprint behavior, conflict UI key generation and local-device protection. No code or DB change is included.
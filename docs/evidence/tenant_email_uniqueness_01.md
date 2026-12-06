# TENANT-EMAIL-UNIQUENESS-01

Baseline `cde9fa9f87b7d855bb7ba0a0b0f6e27bf8c70390`. This evidence covers isolated local Supabase and Chromium. Production and deployment are outside the package.

## Migration and ownership

The new migration `20261206190000_tenant_email_reservations.sql` updates the reservation catalogue from Slot, Auth and Profile writes. Its key is the normalized email. The upsert serializes competing transactions on that key. Auth never takes a Slot row lock through the reservation helper. Claim and slot administration take the Slot row lock before refreshing email ownership. Bulk provisioning walks keys in normalized order and uses a single transaction. The old provisioning signature delegates to the canonical four-user signature.

The migration replaces the two absolute Slot constraints with active-role and active-email indexes. The global token hash constraint remains. Historical conflicts across ownership sources mark reservations for reconciliation. Existing same-tenant normalized Slot collisions move into `quarantined`, with the previous state preserved privately. Authorization paths block unresolved keys and role reuse. No account or token is replaced by the backfill.

Existing operational profile writes and password-change handling still run. Direct Profile email changes and managed Auth email changes, including staged changes, are rejected. The administrator list does not return tokens. Only successful issuance and reissuance include the new token in their response. An authenticated user with no Profile can redeem a rotated token on the onboarding page.

The existing Claim function body and ACL remain intact. Contract 075 uses maintenance fixtures only in its rollback transaction. All Claim assertions still execute with the client roles and their previous expectations.

## Acceptance evidence

| Case | Evidence |
| --- | --- |
| T01–T03 | Contract 076 verifies normalization, rejection within one user batch, cross-tenant reservation collisions and rollback of the four-user transaction. |
| T04–T05 | `scripts/ci/test-tenant-email-concurrency.py` verifies a lock wait and a single owner for Slot/Slot and Auth/Slot races. |
| T06 | `scripts/ci/test-tenant-email-rollback.sh` replays the migration with a historical collision and verifies successful application, quarantine and refusal of a new owner. |
| T07 | Contract 076 verifies persisted expiry during issue or revoke and reuse of a role and free email. Persistence on a rejected direct Claim remains open. |
| T08–T10 | Contract 076 verifies that an Auth identity retains the reservation, idempotent closing, rotation, rejection of the old token and same-scope reissue. |
| T11 | The concurrency script verifies Claim versus concurrent revoke. Concurrent reissue follows the same Slot lock, but that interleaving was not independently exercised. |
| T12–T14 | Contracts 074–076 verify Profile, Slot and audit writes, rejection cases and F-ONB-06. |
| T15–T18 | Contracts 039, 043 and 076 verify password-state compatibility, email immutability, scope denial, restricted roles and reads without tokens. |
| T19 | Chromium verifies uniform rendered onboarding and recovery messages and LOGIN-F08. Direct Auth HTTP parity remains open. |
| T20 | The rollback rehearsal restores legacy constraints and historical statuses and confirms that Claim remains schema-qualified. |

The direct local Auth probes used synthetic fixture identities. With an invalid onboarding token, signup returned HTTP 422 for an existing email and 500 for an unknown email. Incorrect password sign-in returned 400 in both cases. Recovery returned 500 and 200 on this local stack, respectively. Only statuses and response field names were inspected. These results do not establish production behavior.

Claim currently raises an exception for an expired token. PostgreSQL rolls back changes made by a failed statement. An expiry update in that Claim transaction could not persist while keeping the exact direct RPC error required by contract 075. The migration therefore preserves invalid-token rejection and writes lifecycle expiry during successful issue, revoke and reissue transactions. The rejected-Claim persistence requirement needs a separately committed operation or an approved RPC response change.

## Rollback

Freeze the affected writers before using the [rollback reference](rollback_reference_tenant_email_uniqueness_01.sql). The rollback checks for historical Slot duplicates that would prevent restoration of absolute uniqueness. If it detects any, keep the protections in place and reconcile history before retrying. The rehearsal executes rollback and migration SQL inside one disposable outer transaction. It verifies that the existing Claim definition still uses `extensions.digest`. A3, contract 067, WP-05/06/07 and Phase 2 are outside the package. §6 stays OPEN. Gate G stays Blocked / Out of Scope.

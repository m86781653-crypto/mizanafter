# TENANT-EMAIL-UNIQUENESS-01

Baseline `cde9fa9f87b7d855bb7ba0a0b0f6e27bf8c70390`. This evidence covers isolated local Supabase and Chromium. Production and deployment are outside the package.

## Migration and ownership

The new migration `20261206190000_tenant_email_reservations.sql` updates the reservation catalogue from Slot, Auth and Profile writes. Its key is the normalized email. The upsert serializes competing transactions on that key. Auth never takes a Slot row lock through the reservation helper. Claim and slot administration take the Slot row lock before refreshing email ownership. Bulk provisioning walks keys in normalized order and uses a single transaction. The old provisioning signature delegates to the canonical four-user signature.

The migration replaces the two absolute Slot constraints with active-role and active-email indexes. The global token hash constraint remains. Historical conflicts across ownership sources mark reservations for reconciliation. Existing same-tenant normalized Slot collisions move into `quarantined`, with the previous state preserved privately. Authorization paths block unresolved keys and role reuse. No account or token is replaced by the backfill.

Existing operational profile writes and password-change handling still run. Direct Profile email changes and changes to a managed Auth identity’s effective email are rejected. The follow-up migration limits the Auth update guard to the email column and returns immediately when its value is unchanged. Recovery and sign-in bookkeeping bypass the guard. The administrator list does not return tokens. Only successful issuance and reissuance include the new token in their response. An authenticated user with no Profile can redeem a rotated token on the onboarding page.

The existing Claim function body and ACL remain intact. Contract 075 uses maintenance fixtures only in its rollback transaction. All Claim assertions still execute with the client roles and their previous expectations.

## Acceptance evidence

| Case | Evidence |
| --- | --- |
| T01–T03 | Contract 076 verifies normalization, rejection within one user batch, cross-tenant reservation collisions and rollback of the four-user transaction. |
| T04–T05 | `scripts/ci/test-tenant-email-concurrency.py` verifies a lock wait and a single owner for Slot/Slot and Auth/Slot races. |
| T06 | `scripts/ci/test-tenant-email-rollback.sh` replays the migration with a historical collision and verifies successful application, quarantine and refusal of a new owner. |
| T07 | Contract 076 verifies persisted expiry during issue, reissue, revoke and the authorized administrative list, including release of an unowned reservation. Direct Claim rejects expiry and leaves the transaction unchanged. |
| T08–T10 | Contract 076 verifies that an Auth identity retains the reservation, idempotent closing, rotation, rejection of the old token and same-scope reissue. |
| T11 | The concurrency script verifies Claim versus concurrent revoke and Claim versus concurrent reissue. |
| T12–T14 | Contracts 074–076 verify Profile, Slot and audit writes, rejection cases and F-ONB-06. |
| T15–T18 | Contracts 039, 043 and 076 verify password-state compatibility, email immutability, scope denial, restricted roles and reads without tokens. |
| T19 | Chromium verifies uniform public signup, recovery and login messages, including LOGIN-F08. The local HTTP probe asserts permitted status codes, no 500 in the tested paths, no unauthorized invited Auth row and 200 for both recovery cases. |
| T20 | The rollback rehearsal restores legacy constraints and historical statuses and confirms that Claim remains schema-qualified. |

## EMAIL-T07 and EMAIL-T19 acceptance follow-up

Migration `20261206193000_email_acceptance_boundaries.sql` stores expiry in the authorized project list. Issue, reissue and revoke already stored it in successful transactions. At the owner's direction, Claim retains SQLSTATE `42501` and `ONBOARDING_TOKEN_INVALID` for an expired token, as contract 075 requires. A rejected Claim cannot commit an expiry write inside the transaction it aborts. Contracts 074 and 075 and the Claim definition were left intact.

GoTrue translated a predictable invitation rejection in its insert trigger to HTTP 500. The follow-up adds a before-user-created hook that returns a structured 422 for missing or invalid proof on an invited address, and for invalid invitation metadata or unresolved email ownership. The insert trigger remains the atomic enforcement point. The hook is preflight. GoTrue runs it before its insert transaction, so a concurrent invitation change after preflight can still reach the fail-closed insert check. The HTTP acceptance results below cover the enumerated inputs, not arbitrary backend failures.

The previous recovery 500 came from refused SMTP connectivity. The isolated stack now enables its local Mailpit sink and starts it with Auth. The local GoTrue version returned:

| Request | HTTP result |
| --- | --- |
| Existing signup, unknown invalid token, invited invalid token, invited missing token | 422 for each |
| Valid invited signup, ordinary signup with no reservation | 200 for each |
| Recovery for an existing managed email and an unknown email | 200 for both |
| Wrong-password login for an existing or unknown email | 400 for both |
| Correct-password login for the existing managed email | 200 |

No tested request returned 500. Only statuses are printed. Direct GoTrue may distinguish duplicate from fresh signup (422 versus 200 in this Auth configuration); the public application shows the same notice for an unconfirmed success, duplicate with `identities: []`, and rejected registration. These are local results using synthetic identities only.

Run the real HTTP probe with `node scripts/ci/test-email-auth-http.mjs` and pass the isolated stack's public key as `MIZAN_LOCAL_PUBLISHABLE_KEY`. The probe pins the endpoint to loopback and creates and cleans up its synthetic fixtures. Start the stack with the hook enabled and the local SMTP sink included. The HTTP probe does not rely on the browser mocks.

## Rollback

Disable the Auth hook and freeze the affected writers before using the [rollback reference](rollback_reference_tenant_email_uniqueness_01.sql). The rollback checks for historical Slot duplicates that would prevent restoration of absolute uniqueness. If it detects any, keep the protections in place and reconcile history before retrying. The rehearsal executes rollback and migration SQL inside one disposable outer transaction. It verifies that the existing Claim definition still uses `extensions.digest`. A3, contract 067, WP-05/06/07 and Phase 2 are outside the package. §6 stays OPEN. Gate G stays Blocked / Out of Scope.

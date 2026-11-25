# Future Test, Acceptance & Rollback Plan

Planning only. No tests executed and no implementation authorized by this document.

Future packages require an owner-approved scope, current main SHA, dependency/compatibility analysis, approved environment, test data strategy, and reviewed backup/restore and rollback plans. Production remains read-only unless a separate change authorization names the exact operation and environment.

## Governance and four-role acceptance

1. Provisioning contract: prove an authorized central_governance actor can create a child tenant/project and exactly four distinct role slots using one entry per canonical role; verify transaction rollback on malformed/duplicate role/email payloads.
2. Account lifecycle: prove provisioning creates no auth.users identity, profile or active seat; each human claims only their own unexpired one-time token.
3. Token negative tests: wrong email, wrong tenant, wrong role, expired token, replay, revoked token, malformed token, concurrent claim and token leakage through logs/API/UI.
4. Existing identity conflict: test a user with an existing profile in the same tenant, another tenant, archived tenant and central tenant. No role/tenant reassignment may occur without an explicit approved transfer policy.
5. Completeness: verify exactly one slot/profile per required role after approved completion; test missing/duplicate roles and concurrent provisioning. Distinguish uniqueness from all-four presence.
6. UI: ProjectsPage wording must say slots/tokens, not automatically created accounts/passwords. UsersPage must distinguish pending, claimed, expired and missing slots without returning raw tokens.
7. Scoped user management: positive and negative tests for central governance parent/child scope, project mismatch, archived/inactive tenant, wrong role, profile mutation fields and audit event integrity.
8. Copilot: test each of four local roles, central_governance parent scope, cross-tenant denial, inactive project/tenant, missing profile, and separately approve/test the platform_admin bypass.
9. Legacy compatibility: test all aliases and remaining non-canonical role consumers before any deprecation/removal. Do not remove roles based only on zero current profile count.
10. Run RLS/RPC authorization tests under real JWT contexts, not only SQL owner context. Include BOLA/IDOR, privilege escalation and cross-tenant negative cases.

## FIX-03 role/authorization acceptance

- Resolve the current MRX manual_exception permission conjunction: mrx_capture_meter_reading currently requires meter.capture before the branch and meter.exception inside it; the canonical meter_reader and operations_maintenance roles split those grants. The approved design must preserve segregation of duties and not silently broaden permissions.
- Resolve the review path: mrx_review_meter_reading requests meter_readings UPDATE through mizan_can_write_project, whose current meter_readings branch allows INSERT only. Test the authorized reviewer and all unauthorized roles.
- Preserve FTR-01..05 Safe Hold. Do not run state-changing capture, acceptance, invoice or meter-update tests until the owner separately authorizes the relevant gate and test environment.
- Prove separate review/final acceptance, meter state only after acceptance, invoice only at approved boundary, atomicity, audit lineage and evidence preservation.

## FIX-04 acceptance

- Queue records bind immutable capture owner, tenant, project and device context.
- Sign-out/account-switch isolation and shared-device negative tests.
- Server authorization recheck on replay/sync.
- Immutable idempotency; conflict resolution creates a new linked capture identity where required.
- Durable acknowledgement before local evidence deletion; retry/recovery and offline clock-skew tests.

## Full operating-cycle acceptance

Trace opening state through live operation; keep production, distribution and consumption distinct; reconcile events, measurements, evidence, invoices, collections, maintenance and reports; close and preserve historical results; carry forward only continuing states/quantities/balances; keep unresolved items open; prove next opening provenance. No calculation or carry-forward rule may be invented.

## Rollback and release controls

- Inventory changed artifacts and downstream compatibility before implementation.
- Define rollout/compatibility window, owner approval gates and rollback authority.
- Prove backup/restore and recovery in an isolated environment.
- Preserve accepted evidence and historical records; define compensating actions for committed events.
- Verify schema, constraints, permissions, RPCs, Edge Functions, queues, reports and audit continuity.
- No irreversible legacy-role deletion; prefer staged deprecation and separately approved forward migration only after full dependency and data inventory.
- No merge/deploy until independent release approval and all release blockers are verified.

## Evidence pack

Exact repository SHAs and diffs; production migration/schema reconciliation; role/profile/slot inventory; RPC and Edge Function source hashes; positive and negative authorization test results; E2E/UI evidence; offline recovery; performance/accessibility; backup/restore; rollback rehearsal; owner decision record and acceptance.

No code, schema, permission, account or production-data change is made by this plan.

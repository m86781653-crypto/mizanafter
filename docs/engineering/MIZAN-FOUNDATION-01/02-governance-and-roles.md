# Governance, Four Roles & Onboarding Specification

**Status:** Design candidate; owner review required. No implementation authorized.

## Target model

Each child water-project tenant has exactly four operational roles:

| Role | Responsibility boundary |
|---|---|
| `project_manager` | Project configuration and governed reviews/approvals assigned by the approved permission model |
| `meter_reader` | Capture readings and field evidence; capture is not final acceptance |
| `collection_officer` | Record collections/payments; recording is distinct from approval |
| `operations_maintenance` | Maintenance, faults, interruptions, restoration and execution evidence within approved permissions |

Platform Administrator is a technical platform role. `central_governance` is a separate oversight scope, not a fifth child-project operator. Exact permission grants must be reconciled against role catalog, RPC checks, RLS, UI and production behavior; this document creates no grants.

## Central governance scope

The Production Delivery Contract states that central governance manages project users through scoped database RPCs. DEC-OWNER-13 adopts that contract as controlling for this subject and requires reconciliation with `UsersPage.tsx`, `mizan-copilot`, and related RPCs. The earlier DEC-01 “provisioning only” reading must not be applied as an absolute limitation here.

Existing paths identified in project evidence:
- Tenant provisioning: `mizan_provision_subtenant`.
- User listing/management: `mizan_list_project_users`, `mizan_manage_project_user_profile`.
- Copilot: `supabase/functions/mizan-copilot/index.ts`.
- Slot claim/onboarding path: `mizan_claim_subtenant_user_slot` and Auth flow.

Prior code/catalog review recorded central-governance permission checks and active child-tenant scoping on these paths. This package did not run behavioral authorization tests; exact path semantics and runtime conformance remain Requires Further Evidence.

## Required provisioning sequence

1. Authorized central-governance actor requests child-tenant provisioning through the existing governed RPC.
2. Server validates identity, governance permission, tenant scope and request integrity.
3. Provisioning initializes the four role definitions/slots using the existing mechanism (RPC, setup slots and onboarding tokens where applicable).
4. Slot initialization does not create, activate or assign a real user account or seat.
5. A human claims an intended slot through the existing onboarding path; server validates token, invitee identity, expiry, tenant and role binding.
6. User administration remains scoped through the Delivery Contract's governed RPC path and is auditable.
7. Token expiry, replay, revocation, replacement and role transfer require verified lifecycle rules; do not infer missing behavior.

## Mandatory controls

- Credentials/initial passwords are never stored in MIZAN application tables.
- Onboarding tokens must be short-lived, single-purpose and bound to intended scope; replay resistance must be proven.
- Do not expose tokens/credentials in logs, Copilot context or broad user-list responses.
- Do not create or activate accounts/seats under this authorization.
- Do not remove legacy roles before inventorying profiles, catalog entries, constraints, policies, RPCs, triggers, views, frontend checks, integrations and historical records, followed by explicit owner approval.

## Reconciliation and acceptance

| Surface | Required evidence | Current status |
|---|---|---|
| Provisioning RPC | Role-slot initialization, transactionality, idempotency, permission guard, audit | Requires Further Evidence |
| User list/manage RPCs | Actor/tenant/object authorization and negative tests | Requires Further Evidence |
| UsersPage.tsx | UI actions match server authorization; no direct governed writes | Source path known; behavior not tested here |
| mizan-copilot | Context is tenant-bound and least-privilege | Requires Further Evidence |
| Onboarding claim | Token binding, expiry, one-time use, replay resistance | Requires Further Evidence |
| Role catalog/profile constraints | Four-role invariant and legacy compatibility | Production/schema evidence required |

Future acceptance must prove four role identities are initialized idempotently; no account/seat is auto-created; claims bind the intended identity/tenant/role; cross-tenant and unauthorized operations fail; UI, Edge Function, RPC and database authorization agree; legacy roles are dispositioned only after approved impact analysis.

No code, schema, permission or account change is included.

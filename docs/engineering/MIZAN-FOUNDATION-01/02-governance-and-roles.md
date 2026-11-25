# Governance, Four Roles & Onboarding Specification

**Status:** Read-only reconciliation completed; design candidate with verified findings and open blockers. No application/schema changes authorized or performed.
**Repository baseline:** `main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`
**Production read-only snapshot:** Supabase project `dofteozulbjwnzofcfmo`, observed 2026-11-25; PostgreSQL 17.11.0.003, project status ACTIVE_HEALTHY.

## 1. Target model

Each child water-project tenant has exactly four operational roles:

| Role | Intended responsibility boundary | Current production permission evidence |
|---|---|---|
| `project_manager` | Project configuration and governed reviews/approvals | `project.read`, `project.manage`, `customer.manage`, `billing.manage`, `collection.approve`, `maintenance.manage`, `data.exception`, `audit.read`, `water.production.read`, `water.production.review` |
| `meter_reader` | Capture readings and field evidence; capture is not final acceptance | `project.read`, `meter.capture` |
| `collection_officer` | Record collections/payments; recording is distinct from approval | `project.read`, `collection.record` |
| `operations_maintenance` | Maintenance, faults, interruptions, restoration and execution evidence within approved permissions | `project.read`, `maintenance.manage`, `maintenance.execute`, `meter.exception`, `water.production.capture`, `water.production.read` |

The Production Delivery Contract and owner decisions define this four-role target. Platform Administrator is a technical platform role; `central_governance` is a separate oversight scope, not a fifth child-project operator. The permission list above is a read-only production snapshot, not an approval of every permission as a final least-privilege design.

## 2. Branch and repository reconciliation

The current default `main` ref was re-read and resolved to `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`.

### Branches containing four-role work

- `fix/fourth-role-profile-constraint-2026-10-24` (PR #105): open, Draft, unmerged; comparison against current main reports 4 commits ahead / 135 behind. Its profile-role migration and test files were fetched from both the branch and `main`; their blob SHAs are identical. Therefore those exact file contents are already present on main despite PR #105 remaining unmerged. Do not merge, cherry-pick or reuse the PR as a unit.
- `fix/four-operational-role-invariant-2026-10-26` (PR #112): PR is merged (2026-10-26); its comparison ref reports 6 ahead / 8 behind, reflecting branch divergence after merge. Its four-role unique-index migration and test files have the same blob SHAs on `main`. The merged PR is history, not an independent source to merge again.
- No conclusion is made about every other repository branch; only these role-relevant branches were compared.

### Main files directly inspected

- `src/pages/ProjectsPage.tsx`
- `src/pages/UsersPage.tsx`
- `src/pages/OnboardingPage.tsx`
- `supabase/functions/mizan-copilot/index.ts`
- Role migrations: `20260929231000_four_operational_roles_provisioning.sql`, `20260929232500_central_governance_fourth_operational_role_scope.sql`, `20260930210600_align_four_operational_role_slots.sql`, `20261024150000_allow_operations_maintenance_profile_role.sql`, `20261025125000_reconcile_subtenant_onboarding_claim_rpc.sql`, `20261026120000_align_four_operational_role_invariant.sql`.
- Supporting migrations include central governance role setup, scoped user administration, profile role constraints, legacy provisioning removal and profile/tenant isolation.

## 3. Production schema and data evidence (read-only)

Direct Supabase reads confirmed:

1. The production profile check constraints include the four canonical roles **and** the other historical/platform role values (16 accepted values in total). The constraint does not itself enforce that child-tenant profiles are limited to the four roles.
2. `profiles_required_role_per_tenant_uidx` is a valid unique partial index on `(tenant_id, role)` for the four canonical roles. It enforces **at most one** profile per canonical role per tenant; it does not enforce that all four exist.
3. `mizan_role_catalog` contains 16 role codes. Five are marked legacy (`tenant_manager`, `super_admin`, `collector`, `maintenance_tech`, `read_only`); other non-canonical operational role codes remain present and non-legacy in the catalog. The helper `private.mizan_user_role()` maps only `super_admin`→`platform_admin`, `collector`→`collection_officer`, `maintenance_tech`→`technician`, and `read_only`→`viewer`. It does not normalize every historical role.
4. The current tenant snapshot contains one active main tenant, one active child tenant with one project, and four archived child tenants with one project each. The active child tenant has profiles and claimed slots for `project_manager`, `meter_reader`, and `collection_officer`; no `operations_maintenance` profile or slot was present in the queried production snapshot. One `viewer` profile exists under an archived child tenant. No user/account or slot was created by this audit.
5. The production migration ledger includes entries corresponding to the profile-role allowlist and four-role unique-index migrations. The live constraints/index were independently inspected; this is stronger than relying on ledger names alone, but it is not an end-to-end onboarding test.

**Finding GOV-PROD-01 — Active tenant is missing the fourth role slot/profile.**  
Classification: Verified Finding (read-only catalog/data snapshot). Scope: the one active child tenant returned by the production query. Impact: current live state does not satisfy the four-role presence target. No account/seat or slot was created. Resolution requires an explicit, separately scoped owner decision and onboarding authorization; the existing Safe Hold and account/seat restrictions remain in force.

**Finding GOV-PROD-02 — Database invariant is not an exact-four invariant.**  
Classification: Verified Finding (constraint/index definitions). The profile allowlist permits additional roles; the unique partial index limits duplicates only for the four canonical roles. New provisioning RPC validation requires four distinct canonical roles, but this does not retroactively make every existing tenant complete or prevent all other role values from being persisted through every possible path.

## 4. Provisioning and onboarding path

The current production `mizan_provision_subtenant` SECURITY DEFINER RPC:

- Requires an authenticated actor, `central_governance`, `governance.tenant.manage`, and an active main tenant.
- Validates exactly four user-slot payloads, one distinct entry for each canonical role, and distinct email addresses.
- Creates the child tenant and project, then inserts four rows in `private.subtenant_user_slots`.
- Generates random onboarding tokens, stores token hashes, and returns raw tokens with a 72-hour expiry.
- Does **not** insert rows into `auth.users` and does not itself create four real accounts.

The production `mizan_claim_subtenant_user_slot(text)` RPC requires `auth.uid()`, a pending unexpired token, and an Auth email matching the slot email; it writes the profile, marks the slot claimed and writes an audit event. It uses `ON CONFLICT (id) DO UPDATE` for profiles, replacing email/name/role/project/tenant fields. The consequences when an already-profiled Auth identity claims a different tenant/role slot have not been behaviorally tested and require explicit identity-transfer rules.

The old deployed Edge Functions `provision-subtenant` (v6) and `admin-manage-project-user` (v4) return HTTP 410-style disabled responses. The active governed route is the authenticated RPC/onboarding path; do not revive the old service-role provisioning path.

## 5. Central governance scope and current implementation

DEC-OWNER-13 adopts `MIZAN-PRODUCTION-DELIVERY-CONTRACT.md` as the controlling scope for `central_governance` and requires reconciliation with `UsersPage.tsx`, `mizan-copilot` and related RPCs. This supersedes a blanket application of the older “provisioning only” reading for this subject.

Production permission snapshot for `central_governance` includes:
`audit.read`, `governance.tenant.manage`, `governance.portfolio.read`, `governance.financing.read`, `governance.users.provision`, `governance.users.manage`, `governance.control.read`, `project.read`, and `water.production.read`.

The live `mizan_list_project_users` and `mizan_manage_project_user_profile` RPCs require authentication, `central_governance`, `governance.users.manage`, and active child-tenant scope under the caller's parent tenant. Listing returns only profile rows in the four canonical roles. Management updates identity fields/phone/password-change flag and writes audit data; it does not change the user's role or tenant assignment.

`UsersPage.tsx` calls these RPCs, presents four role cards and provides identity-profile edits. It reads claimed profiles, not pending/expired slot records, so it cannot distinguish “slot prepared but not claimed” from “no slot exists” in its current list response.

`ProjectsPage.tsx` calls `mizan_provision_subtenant` with the four roles and displays onboarding tokens. Some UI copy says four accounts are automatically created or describes ready passwords; this is inaccurate. The RPC creates tenant/project and role slots/tokens only. The modal text elsewhere correctly describes user self-registration and slot claiming. This inconsistency should be corrected in the application source, but no UI edit is included in this read-only reconciliation.

The active deployed `mizan-copilot` Edge Function is version 9. Its fetched deployed source recognizes the four canonical child roles and checks that the child tenant is active and belongs to the caller's active main tenant for `central_governance`. The local operator path requires matching profile tenant and project. A separate `platform_admin` branch bypasses these checks by design comment; the intended governance scope of that bypass needs owner/security acceptance. Source inspection is not a behavioral authorization test.

## 6. Verified permission/RPC incompatibilities

**Finding GOV-RPC-01 — Manual exception permission conjunction is unsatisfied by the canonical role set.**  
The live `mrx_capture_meter_reading` requires `meter.capture` before branching on reading method; its `manual_exception` branch additionally requires `meter.exception`. The canonical role grants show `meter_reader` has `meter.capture` but not `meter.exception`, while `operations_maintenance` has `meter.exception` but not `meter.capture`. Neither role has both. Other non-canonical/legacy roles do have both capabilities. This is a verified code/catalog mismatch, not a behavioral test or proof of exploitation. It intersects FIX-03 and the owner-approved segregation-of-duties model; do not resolve by silently adding a permission or changing the RPC.

**Finding GOV-RPC-02 — Quality-review RPC's write helper rejects UPDATE by design of the current helper.**  
The live `mrx_review_meter_reading` calls `private.mizan_can_write_project(project_id,'meter_readings','update')`. The live helper's `meter_readings` branch returns true only for `operation='insert'` with `meter.capture`. The review RPC therefore has no passing path for the four canonical roles through this helper; project_manager's `water.production.review` is not consulted by this MRX review path. This is a verified source-level authorization inconsistency; behavioral tests were not run. It is a FIX-03 dependency and must remain blocked from ad-hoc permission changes.

## 7. Legacy-role impact boundary

No legacy role was removed or rewritten. Current catalog, constraints, role-permission mappings, helper aliases and historical profiles remain part of the compatibility surface. Before any removal, a complete inventory must cover:
- Profile rows by tenant/project and Auth identity references.
- Role catalog, permissions and helper normalization.
- Profile constraints, indexes, triggers and provisioning/claim functions.
- RLS policies and every SECURITY DEFINER/RPC authorization branch.
- Frontend role unions, route/menu gates and component checks.
- Edge Functions, reports, Storage access, offline queues and external integrations.
- Audit/history references and migration/rollback compatibility.

The current read-only snapshot found one `viewer` profile in an archived child tenant; it does not establish that other legacy roles have no historical consumers. Removal or remapping requires a separate owner decision and a migration/compatibility/rollback proposal.

## 8. Mandatory controls and acceptance

- No account, Auth identity, active seat or production slot is created by this work.
- No automatic profile/account creation during tenant provisioning.
- Onboarding tokens must be one-time, time-limited, identity-bound, non-replayable and not exposed in logs or broad user listings; verify these properties with negative tests.
- Preserve tenant/project isolation in RPCs, RLS and Edge Functions; UI gates are not authorization.
- Resolve GOV-RPC-01 and GOV-RPC-02 only through an approved FIX-03-aligned design and separately authorized implementation.
- Prove exactly four role slots per newly provisioned tenant and a controlled completion workflow for existing tenants; uniqueness alone is insufficient.
- Prove pending/claimed/expired/revoked states in the user-administration UI without exposing raw tokens.
- Test cross-tenant, wrong-role, wrong-email, expired-token, replay, existing-profile conflict, archived-tenant and inactive-project cases.
- Prove all four role capabilities and negative authorization against live-equivalent schema, then E2E in an isolated environment.
- Legacy-role disposition requires full impact inventory and owner approval.

No code, schema, permission, account or production-data change was made in this reconciliation.

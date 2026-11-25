# Traceability Matrix & Open Conflicts

**Repository baseline:** main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46  
**Production snapshot:** Supabase dofteozulbjwnzofcfmo, read-only inspection 2026-11-25, PostgreSQL 17.11.0.003.  
**Status:** Updated with direct repository and production evidence; not requirement closure or release approval.

## Requirement/component/evidence matrix

| ID | Requirement | Components / paths | Evidence | Status / limit |
|---|---|---|---|---|
| FND-01 | Four child operational roles | role catalog, profile constraints, unique index, provisioning | Owner decision, Delivery Contract, main migrations, live catalog/constraints | Target implemented in provisioning/index model; existing active tenant incomplete; exact-four presence not enforced globally |
| FND-02 | Central governance scoped user administration | UsersPage, mizan_provision_subtenant, mizan_list_project_users, mizan_manage_project_user_profile, Copilot | Delivery Contract, direct main/deployed Edge/RPC reads, live grants and function bodies | Source controls verified; behavioral authorization and platform-admin bypass acceptance remain unverified |
| FND-03 | Slots/onboarding without automatic account creation | ProjectsPage, slot table, onboarding tokens, claim RPC, Auth | Direct UI/RPC/production schema reads | Provisioning creates slots/tokens, not Auth accounts; pending-slot UI and existing-profile conflict need further evidence |
| FND-04 | Existing active tenant has four roles | profiles and private slots | Live grouped profile/slot counts | Verified Finding: active child tenant has three canonical roles and no operations_maintenance slot/profile |
| FND-05 | No duplicate canonical role per tenant | profiles_required_role_per_tenant_uidx | Main migration and live index definition | Verified Control: at most one of each canonical role per tenant; does not require all four |
| FND-06 | Legacy roles remain safe until approved disposition | role catalog, constraints, aliases, permissions, profiles | Live catalog, constraints, role permission mappings, profile counts | Requires Further Evidence; no removal or mapping authorized |
| FND-07 | MRX exception role is usable without privilege expansion | mrx_capture_meter_reading, role permissions | Live function body and live permission catalog | Verified Finding: canonical roles do not satisfy current combined meter.capture + meter.exception checks |
| FND-08 | Quality review is authorized for intended reviewer | mrx_review_meter_reading, mizan_can_write_project | Live function/helper bodies | Verified Finding: helper allows meter_readings insert only, while review requests update; behavioral tests not run |
| FIX03-01 | Capture distinct from review/final acceptance | mrx_capture_meter_reading, mrx_review_meter_reading, readings UI | Prior FIX-03 evidence plus fresh live function reads | Partially Implemented / Not Ready; capture updates meter and issues invoice; final acceptance mismatch remains |
| FIX03-02 | Meter state/invoice only after acceptance | meter state, invoice RPC, audit | Prior production evidence and fresh capture body | Design target; current capture body updates meter and invokes invoice issuance before separate final acceptance |
| FIX03-03 | FTR-01..05 Safe Hold | capture/acceptance/invoice | Explicit owner direction | Safe Hold; no execution or bypass |
| FIX04-01 | Queue bound to capture owner/project | mirrorSync, mirrorOfflineDb, mrxOfflineQueue | Prior source interface inspection | Owner field absent in inspected interfaces; no incident proven |
| FIX04-02 | Immutable idempotency/conflict | client IDs and capture RPC | Prior code analysis | Full RPC/UI verification required |
| CYCLE-01 | Full cycle opening-to-next-opening | production, pumps, tanks, distribution, consumption, billing, maintenance, reports | Product/Delivery references | Scope defined; end-to-end implementation unverified |
| CYCLE-02 | Production ≠ assumed consumption/distribution | production cycles and reporting | Delivery Contract | Contract requirement verified; runtime semantics require tests |
| CYCLE-03 | Historical close and explicit carry-forward | reporting/close/opening paths | Product and Agent references | Target behavior; implementation path not established |

## Branch reconciliation

| Ref | Current GitHub status | Comparison to main | Role-specific evidence |
|---|---|---|---|
| fix/fourth-role-profile-constraint-2026-10-24 / PR #105 | Open, Draft, unmerged | 4 ahead / 135 behind | Profile-role migration and test blobs are identical to files fetched from main; PR branch itself must not be merged or reused |
| fix/four-operational-role-invariant-2026-10-26 / PR #112 | PR merged 2026-10-26 | Branch ref reports 6 ahead / 8 behind | Four-role unique-index migration and test blobs match main; already merged history, no repeat merge |

Only the named role-related branches were checked. No whole-branch inventory claim is made.

## Production read-only evidence

- Project status ACTIVE_HEALTHY; PostgreSQL 17.11.0.003.
- Profile constraints accept 16 role values, including the four canonical roles and legacy/platform/other role values.
- The unique partial index covers the four canonical roles and enforces no duplicates, not completeness.
- Role catalog contains 16 roles; five are marked legacy. Other non-canonical roles remain present and non-legacy.
- One active main tenant and one active child tenant/project were observed, plus four archived child tenants/projects. The active child has profiles and claimed slots for project_manager, meter_reader and collection_officer only. One viewer profile exists in an archived child.
- Production migration ledger includes entries corresponding to both the operations_maintenance profile allowlist and four-role unique-index changes; live schema objects were independently read.
- Live role permissions, RPC bodies, RLS policies and deployed Edge Function sources were read. No write, test, merge or deployment was performed.

## Verified findings and observations

### GOV-PROD-01 — Fourth role missing in active child tenant
**Classification:** Verified Finding.  
**Component:** profiles, private.subtenant_user_slots.  
**Evidence:** Live grouped counts by tenant/role/status.  
**Result:** The only active child tenant has three canonical role profiles and three claimed slots; no operations_maintenance profile or slot was present.  
**Limit:** Snapshot only; no historical audit of how the omission occurred.  
**Impact:** Active tenant does not meet the four-role presence target.  
**Recommendation:** Owner-authorized onboarding/slot-completion plan, without creating an account or seat until separately approved.

### GOV-PROD-02 — Current database invariant is not exact-four
**Classification:** Verified Finding.  
**Component:** profile check constraints and profiles_required_role_per_tenant_uidx.  
**Evidence:** Live definitions.  
**Result:** Check constraints permit 16 role values; unique index limits duplicates among the four canonical roles only.  
**Limit:** Does not prove all insertion paths can bypass role validation; it proves the named constraints/index alone do not impose exact-four membership.  
**Impact:** Legacy/non-canonical roles remain in schema compatibility surface; index does not ensure presence.  
**Recommendation:** Design a tenant-aware invariant and controlled legacy disposition; no schema change authorized.

### GOV-RPC-01 — Manual exception capability mismatch
**Classification:** Verified Finding (source/catalog).  
**Component:** mrx_capture_meter_reading, mizan_has_permission, mizan_role_permissions.  
**Evidence:** Live function definition and permission mapping.  
**Result:** Function checks meter.capture before branching, then requires meter.exception for manual_exception. meter_reader has capture only; operations_maintenance has exception only.  
**Limit:** No role-switched behavioral test was run.  
**Impact:** The canonical four-role model has no role with both permissions; other non-canonical roles do.  
**Recommendation:** Resolve within owner-approved FIX-03 segregation-of-duties design; do not silently grant another permission.

### GOV-RPC-02 — Quality review authorization mismatch
**Classification:** Verified Finding (source-level).  
**Component:** mrx_review_meter_reading, private.mizan_can_write_project.  
**Evidence:** Live function definitions.  
**Result:** Review asks helper for meter_readings/update; helper returns true only for meter_readings/insert with meter.capture.  
**Limit:** Source-level control-flow analysis; no behavioral test.  
**Impact:** Four-role reviewer path is not established by current helper; project_manager's water.production.review is not used by this MRX review function.  
**Recommendation:** Keep blocked for FIX-03 design/authorization reconciliation.

### GOV-UI-01 — Provisioning copy overstates account creation
**Classification:** Verified Finding (source text vs RPC behavior).  
**Component:** src/pages/ProjectsPage.tsx, mizan_provision_subtenant.  
**Evidence:** Direct main source and live RPC body.  
**Result:** Some UI descriptions say four accounts/passwords are created automatically, while the RPC creates role slots and onboarding tokens; Auth account creation is self-service in OnboardingPage.  
**Limit:** Text/source inspection; no browser E2E.  
**Impact:** Operator-facing wording can misrepresent account lifecycle.  
**Recommendation:** Correct copy and align pending/claimed status display in a separately authorized code change.

### GOV-UI-02 — Pending slots not represented by user-list RPC
**Classification:** Observation.  
**Component:** UsersPage, mizan_list_project_users.  
**Evidence:** Direct source/function reads.  
**Result:** RPC returns profiles only; UsersPage maps those profiles into four role cards and does not read slot status/expiry.  
**Impact:** A prepared but unclaimed slot is not distinguishable from an absent slot in this view.  
**Recommendation:** Design a least-privilege status view that never returns raw onboarding tokens.

### GOV-ONB-01 — Existing profile conflict semantics
**Classification:** Requires Further Evidence.  
**Component:** mizan_claim_subtenant_user_slot.  
**Evidence:** Live function body.  
**Result:** After email/token checks, ON CONFLICT (id) DO UPDATE replaces role, project and tenant as well as profile fields.  
**Limit:** No behavioral test of an Auth identity with an existing profile in another tenant; related triggers/identity policy need complete analysis.  
**Impact:** Identity transfer/reassignment semantics are not established.  
**Recommendation:** Decide whether existing identities may ever change tenant/role through slot claim; add negative tests and explicit audit/consent requirements before implementation.

### GOV-COPILOT-01 — Deployed role scope
**Classification:** Verified Control (source only).  
**Component:** deployed mizan-copilot v9.  
**Evidence:** Supabase deployed function source.  
**Result:** Recognizes the four canonical local roles with exact project/tenant match and validates central_governance parent/child scope. A separate platform_admin path bypasses those checks by explicit code branch.  
**Limit:** No invocation/negative authorization tests; platform_admin bypass still needs explicit security acceptance.  
**Recommendation:** Keep deployed source unchanged; test all branches in isolated environment under approved plan.

## Conflict register

| ID | Conflict | Evidence | Disposition |
|---|---|---|---|
| FND-C01 | DEC-01 provisioning-only reading vs Delivery Contract user-management scope | DEC-OWNER-13 adopts Delivery Contract for this scope; live user RPCs and Copilot exist | Delivery Contract governs scope; runtime correctness still requires tests |
| FND-C02 | Delivery Contract section 12 names feature/production-operational-governance-final as current development branch | Live GitHub default ref is main at baseline SHA; named feature branch is not the default | Contract branch statement is historical/stale unless owner updates it |
| FND-C03 | Product Reference DOCX/Markdown semantic parity | Authority Index, crosswalk and parity audit leave parity open | Keep sources distinct; no equivalence claim |
| FND-C04 | Owner Decision Log synchronization | D-012 is a repository addendum; original DOCX remains owner-maintained | Synchronization remains open |
| FND-C05 | Legacy role entries vs four-role target | Live catalog/constraints/permissions and one archived viewer profile | No removal/mapping without full impact inventory and owner approval |
| FND-C06 | MRX manual exception and review authorization differ from canonical four-role permissions | GOV-RPC-01/02 | Block for FIX-03-aligned owner-approved design |
| FND-C07 | Provisioning UI wording vs actual slot-only RPC behavior | GOV-UI-01 | Correct via separately authorized source change |
| FND-C08 | Pending slot visibility and existing-profile claim conflict | GOV-UI-02/GOV-ONB-01 | Requires design decision and negative tests |
| FND-C09 | Unmerged branches/PRs differ from main | PR #105 open Draft; PR #112 merged; exact role files already in main | Do not merge/cherry-pick branch contents; use current main only |
| FND-C10 | Current active child tenant missing operations_maintenance slot/profile | GOV-PROD-01 | Requires separately approved onboarding completion; no account/seat creation in this work |

## Evidence provenance and limitations

- GitHub reads: current main SHA and role-specific files listed in 02-governance-and-roles.md; branch comparisons and PR #105/#112 state were read from GitHub.
- Supabase reads: project status, migration ledger, table definitions, profile constraints, unique index, role catalog, role permissions, profile/slot counts, selected RPC function definitions and RLS policies.
- Supabase deployed Edge Function reads: mizan-copilot v9, provision-subtenant v6, admin-manage-project-user v4.
- No SQL write, DDL, DML, migration, account/slot creation, test, PR, merge or deployment occurred.
- A catalog/source read does not prove runtime behavior. No E2E, authorization negative test, production outage test or client UAT was performed.

## Explicitly unverified

- Exact role authorization behavior for every UI/RPC/Edge path under real JWTs.
- Whether every non-canonical role has any remaining production, integration, reporting, offline or historical consumer.
- Whether slot claim may safely update an already-profiled Auth identity.
- Whether the active child tenant's missing fourth role can be provisioned without violating onboarding policy or operational readiness.
- Complete exact-four enforcement across every insertion/update path.
- Current final acceptance, invoice and meter-state behavior under tests.
- Offline queue isolation on shared devices.
- Full operating cycle, close, carry-forward and next opening in production.
- Production report and water-balance conformance.

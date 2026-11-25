# Traceability Matrix & Open Conflicts

**Baseline:** `main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`  
**Status:** Initial reconciliation; not requirement closure.

## Requirement/component/evidence matrix

| ID | Requirement | Components / paths | Evidence | Status / limit |
|---|---|---|---|---|
| FND-01 | Four child operational roles | role catalog, profile constraints, provisioning | Owner decision, Delivery Contract, prior PR review | Target approved; production conformance unverified |
| FND-02 | Central governance scoped user administration | UsersPage, `mizan_provision_subtenant`, `mizan_list_project_users`, `mizan_manage_project_user_profile`, Copilot | Delivery Contract read; prior code/catalog review | Requires authorization and behavioral evidence |
| FND-03 | Slots/onboarding without automatic account creation | slot table, onboarding tokens, claim RPC, Auth | Owner direction; prior RPC inventory | Transaction/token lifecycle requires evidence |
| FIX03-01 | Capture distinct from review/final acceptance | `mrx_capture_meter_reading`, `mrx_review_meter_reading`, readings UI | Prior code/production evidence | Partially Implemented / Not Ready; not retested |
| FIX03-02 | Meter state/invoice only after acceptance | meter state, invoice RPC, audit | Prior evidence indicates lifecycle mismatch | Design target; future transactional proof required |
| FIX03-03 | FTR-01..05 Safe Hold | capture/acceptance/invoice | Explicit owner direction | Safe Hold; no execution |
| FIX04-01 | Queue bound to capture owner/project | mirrorSync, mirrorOfflineDb, mrxOfflineQueue | Source interfaces read | Owner field absent in inspected interfaces; no incident proven |
| FIX04-02 | Immutable idempotency/conflict | client IDs and capture RPC | Prior code analysis | Full RPC/UI verification required |
| CYCLE-01 | Full cycle opening-to-next-opening | production, pumps, tanks, distribution, consumption, billing, maintenance, reports | Product/Delivery references | Scope defined; end-to-end implementation unverified |
| CYCLE-02 | Production ≠ assumed consumption/distribution | production cycles and reporting | Delivery Contract | Contract requirement verified; runtime semantics require tests |
| CYCLE-03 | Historical close and explicit carry-forward | reporting/close/opening paths | Product and Agent references | Target behavior; implementation path not established |

## Conflict register

| ID | Conflict | Evidence | Disposition |
|---|---|---|---|
| FND-C01 | DEC-01 provisioning-only reading vs Delivery Contract user-management scope | DEC-OWNER-13 explicitly adopts Delivery Contract for this scope | Reconcile code to contract; do not assume code is conformant |
| FND-C02 | Delivery Contract section 12 names `feature/production-operational-governance-final` as current development branch | Live GitHub default ref is `main` at baseline SHA | Contract branch statement is a dated claim; do not treat that branch as current baseline |
| FND-C03 | Product Reference DOCX/Markdown semantic parity | Authority Index, crosswalk and parity audit leave parity open | Keep sources distinct; no equivalence claim |
| FND-C04 | Owner Decision Log synchronization | D-012 is a repository addendum; original DOCX remains owner-maintained | Synchronization remains open |
| FND-C05 | Legacy role entries vs four-role target | Prior catalog/PR evidence | No removal/mapping without complete impact inventory and owner approval |
| FND-C06 | Capture-side meter/invoice effects vs final-acceptance target | Prior FIX-03 evidence | Design target recorded; fresh behavior proof required |
| FND-C07 | Offline owner identity/idempotency | Current source interfaces and prior RPC analysis | Requires further evidence |
| FND-C08 | Close/carry-forward mechanics | Product/Agent references define target; complete runtime path not established | Discover and prove; neither assume implemented nor absent |
| FND-C09 | Unmerged branches/PRs differ from main | Prior selected branch comparisons only | This package uses main; no whole-branch inventory claim |

## Evidence provenance and limitations

Direct repository reads in this package used GitHub `main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`, including README, Authority Index, Governance Closure Register, Parity Audit, Agent Execution Contract, Product Reference Markdown, Production Delivery Contract, `mirrorSync.ts` and `mrxOfflineQueue.ts`.

Other implementation details referenced above are explicitly prior project evidence, not newly re-fetched or retested. No production database query or runtime test was performed.

## Explicitly unverified

- Production schema/migration state vs repository baseline.
- Four role slots and actual accounts per active tenant.
- Central governance UI/Edge/RPC/database authorization behavior.
- Current final acceptance, invoice and meter-state behavior.
- Offline queue isolation on shared devices.
- Full operating cycle, close, carry-forward and next opening in production.
- Production report and water-balance conformance.

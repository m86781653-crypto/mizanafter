# MIZAN AI — G1 DR / OPEN Disposition Proposal v0.1

**Prepared:** 2026-11-13  
**Status:** PROPOSAL ONLY — NOT OWNER-APPROVED  
**Purpose:** Identify which unresolved product-definition/evidence items prevent G1 closure and which may be explicitly deferred to a later specification or gate.  
**Authority:** Existing G1 DR/OPEN register, owner-approved 2026-11-13 clarification supplement, Master Product Reference v1.0, and the 37-row P0/P1 traceability matrix.  
**Boundary:** This document does not close, cancel, redefine, or approve any DR/OPEN item. It requests owner decisions on the proposed dispositions.

## 1. Decision rules

1. A DR/OPEN item blocks G1 when its unresolved meaning prevents a P0/P1 requirement from having an unambiguous scope, accountable authority, or testable acceptance boundary.
2. Detailed values, thresholds, formulas, or domain taxonomies may be deferred only when the underlying product boundary and safety constraints are already explicit, the deferral is recorded, and the owner approves the deferral.
3. A technical implementation check (for example, actual RLS enforcement) belongs to G2 or later; the target permission model and acceptance boundary must still be sufficiently clear in G1.
4. No owner, deadline, threshold, tariff, formula, or role permission is invented in this proposal.
5. “Defer” means defer the detailed specification to the named later stage, not omit the requirement or authorize implementation without it.
6. OPEN-08 and OPEN-09 remain **Unverified** until their source is found or the owner explicitly cancels/redefines them.

## 2. DR items

| ID | Current known status / scope | Related requirements | Proposed G1 treatment | Evidence or owner decision still required |
|---|---|---|---|---|
| DR-01 | Partially Resolved; Peacebuilding/Early Warning retained strategically; no operational use cases/sources/responsibilities yet | P1-04, P1-11, P1-12, P1-15; candidate P0-21/22 only where consequential AI is later approved | **Defer operational specification** to a separately scoped product specification; non-blocking if owner confirms it is not an active G1 operational workflow | Owner confirmation that no operational Peacebuilding/Early Warning workflow is included in the current release scope; later use-case/source/responsibility approval |
| DR-02 | Requires Further Evidence; Taiz boundaries and administrative divisions | P0-03; potentially P0-01/02 if geography defines access boundaries | **Conditional G1 blocker** only if these boundaries define current tenant/project jurisdiction or authorization; otherwise defer geographic catalogue | Authoritative boundary source/version and owner confirmation of whether geography controls access or is descriptive metadata |
| DR-03 | Partially Resolved; Central Tenant target boundary clarified; detailed permission mapping and enforcement not verified | P0-01, P0-02, P0-19; P1-06, P1-15 | **Target model can proceed; detailed permission matrix is a G1 blocker** for affected scopes; enforcement test is G2 | Owner-approved action/permission matrix distinguishing tenant administration from child-tenant oversight; G2 later verifies enforcement |
| DR-04 | Partially Resolved; four child-tenant operational roles identified; detailed permissions remain open | P0-01, P0-02, P0-19; P1-15 | **G1 blocker** for final authorization requirements because role-to-action boundaries are not yet testable | Owner-approved role/action matrix for view, create, update, approve, export, and administrative actions; identify any role-specific exceptions |
| DR-05 | Partially Resolved; no default tariff; tariff source/scope/validity required; values/formulas/exceptions remain open | P0-03, P0-06, P0-13, P0-22; P1-03, P1-05 | **Core tariff authority and calculation rules block G1** for any tariff-based entitlement workflow; tariff schedules may be deferred by project if no project tariff is yet approved | Approved tariff source, applicability, validity, calculation method, rounding/unit/currency rules where relevant, and exception decision; do not populate a default |
| DR-06 | Partially Resolved; entitlement, collection, settlement conceptually separated; detailed lifecycle/exceptions open | P0-13, P0-14, P0-18, P0-22; P1-05, P1-15 | **Core collection/settlement lifecycle blocks G1** for financial acceptance; detailed provider-specific reconciliation may be deferred if explicitly out of current scope | Owner-approved lifecycle states, authorization/approval points, partial/duplicate/reversal/adjustment handling, evidence and settlement boundary |
| DR-07 | Partially Resolved; central indicator dictionary framework approved; individual indicator definitions remain open | P1-03, P1-05, P1-06, P1-10; P0-22 for critical results | **Defer individual indicator catalogue** to reporting/analytics specification; non-blocking if core P0 source/provenance remains defined | Owner-approved priority list of indicators and definitions before each is used for formal reporting or decisions |
| DR-08 | Partially Resolved; data governance framework approved; domain owners, retention, detailed access rules remain open | P0-01, P0-02, P0-04, P0-14, P0-15, P0-16, P0-17, P0-22; P1-10, P1-13, P1-14, P1-15 | **Minimum accountability/source/access boundaries block G1; detailed retention schedules may be deferred** if owner explicitly accepts interim policy and no conflicting legal requirement applies | Data-domain owner assignments, source-of-truth decisions, sensitive-data classification/access boundary, retention/archival/deletion authority, export and recovery responsibility |
| DR-09 | Partially Resolved; period and closure rules, late events, continuing cases and reopening details remain open | P0-07, P0-08, P0-09, P0-10, P0-20; P1-05, P1-15 | **G1 blocker** for the complete operating-cycle acceptance boundary | Owner-approved closure preconditions, result freeze, authorized reopening, late-arriving event handling, carry-forward and continuing-case rules |
| DR-10 | Deferred; technical architecture, infrastructure, hosting and deployment | P0-16, P0-17, P1-09, P1-10, P1-13; implementation mapping later | **Defer to G2/G3**; not a G1 product-definition blocker unless a technical choice changes a product requirement | G2 verified baseline and G3 target architecture/hosting decisions; no technical assumption is approved here |

## 3. OPEN items

| ID | Current known status / scope | Related requirements | Proposed G1 treatment | Evidence or owner decision still required |
|---|---|---|---|---|
| OPEN-04 | Partially Specified; baseline entry for existing projects | P1-01; P0-03/P0-22 where baseline values are consequential | **Defer detailed onboarding template**; minimum source attribution and known/unknown distinction remain required | Owner-approved minimum baseline fields and source/evidence rule before onboarding workflow acceptance |
| OPEN-05 | Partially Specified; stages for new projects | P1-01, P1-02 | **Defer detailed stage catalogue** if no stage transition is used as a release/financial authorization | Owner-approved stages, evidence and completion conditions before implementing stage-based controls |
| OPEN-06 | Requires Further Evidence; authority/provenance of measurement sources | P0-03, P0-04, P0-06, P0-22 | **G1 blocker** for affected measurement workflows | Authoritative source hierarchy, source identity, capture/record/verification times, and owner of measurement approval |
| OPEN-07 | Partially Specified; meter identity, replacement and historical continuity | P0-03, P0-04, P0-06, P0-22; WF-05 | **G1 blocker** for meter-reading acceptance because identity affects attribution and result validity | Owner-approved meter identity rule, replacement event, continuity/history handling, and identity verification boundary |
| OPEN-08 | Unverified; original definition/source not established | No reliable requirement link | **Do not define or implement; owner disposition required** | Find original source; if unavailable, owner explicitly cancels or redefines. Remains Unverified until then |
| OPEN-09 | Unverified; original definition/source not established | No reliable requirement link | **Do not define or implement; owner disposition required** | Find original source; if unavailable, owner explicitly cancels or redefines. Remains Unverified until then |
| OPEN-10 | Partially Specified; asset taxonomy | P1-03, P1-05; WF-08 | **Defer detailed taxonomy**; retain generic asset lifecycle/evidence requirements | Owner-approved asset classes and required attributes before asset-specific reporting/maintenance rules are implemented |
| OPEN-11 | Partially Specified; fault, outage and partial-restoration states | P1-04, P1-05; WF-08/WF-09 | **Defer detailed state catalogue** if current requirements preserve event, scope, start/return time and history | Owner-approved outage/fault state transitions and partial-restoration semantics before operational automation |
| OPEN-12 | Partially Specified; abnormal-condition definitions | P1-04; WF-10 | **Defer domain rule catalogue**; no thresholds may be invented | Owner-approved abnormality classes, source data, contextual conditions, explanation and review path before alert rules are activated |
| OPEN-13 | Partially Resolved; multi-level alert framework approved; thresholds/deadlines/channels remain open | P0-18, P0-22; P1-04, P1-10, P1-15 | **Framework is sufficient for G1 at concept level; operational thresholds and escalation are deferred** until each alert class is approved | Owner-approved severity/priority mapping, thresholds, response deadlines, channels, destination and accountable recipient |
| OPEN-14 | Partially Specified; offline operation coverage and local durability rules | P0-11, P0-12, P0-18; P1-09, P1-10 | **G1 blocker** for defining which critical field operations must work offline and what “saved” means | Owner-approved offline operation list, local evidence requirements, pending/synced/rejected states, retry and recovery semantics |
| OPEN-15 | Partially Resolved; no automatic LWW for operational/financial data; conflict versions preserved and audited human resolution required for material cases | P0-11, P0-12, P0-18, P0-22; P1-10, P1-15 | **G1 blocker for critical operational/financial conflict classes; defer lower-impact classes** with owner approval | Data-class conflict matrix, materiality/severity classification, authorized resolver, merge/reject/retry outcomes and audit record |
| OPEN-16 | Partially Specified; AI/RAG sources, scope, review and evaluation | P0-05, P0-21, P0-22; P1-11, P1-12 | **Defer detailed AI/RAG specification** until each AI use case is approved; baseline rule that AI is not source of truth remains binding | Approved AI use cases, authorized data sources, tenant scope, evidence/provenance, review/override, evaluation and stop controls |
| OPEN-17 | Partially Resolved; indicator dictionary entries/formulas | P1-03, P1-05, P1-06, P1-10; P0-22 for critical outputs | **Defer individual entries** with DR-07; no indicator is used for formal decisions without definition | Indicator-by-indicator definition, calculation, source, unit, period, aggregation, quality and owner |
| OPEN-18 | Partially Specified; period closure preconditions and evidence | P0-08, P0-09, P0-10, P0-20; P1-05 | **G1 blocker** for period-cycle acceptance | Owner-approved close prerequisites, completeness checks, unresolved-case treatment, snapshot/result evidence and close authorization |
| OPEN-19 | Partially Resolved; exceptional reopening approved in principle; late-arriving and continuing-case rules open | P0-08, P0-09, P0-10, P0-14, P0-20; P1-05, P1-15 | **G1 blocker** for post-close integrity; detailed case classes can be staged only after owner-approved base rules | Rules for late events, continuing cases, prior-period correction, carry-forward and downstream recalculation; preserve previous closed result |
| OPEN-20 | Partially Resolved; aggregated visibility boundaries | P0-01, P0-02, P0-19; P1-06 | **G1 blocker** for authorization scope of aggregated views | Owner-approved who-can-see-what matrix, aggregation level, drill-down authority and prohibited cross-project disclosure |
| OPEN-21 | Partially Resolved; Central Tenant authority and child-tenant boundary | P0-01, P0-02, P0-19; P1-06, P1-15 | **G1 blocker** for final authority matrix; actual technical enforcement remains G2 | Owner-approved permission/action matrix consistent with OC-05; confirm Central Tenant retains current tenant administration and has oversight-only child-project access |
| OPEN-22 | Partially Specified; traceability scope and retention | P0-14, P0-22; P1-10, P1-13, P1-15 | **Minimum traceability scope is defined by P0-22/WF-20; detailed retention periods may be deferred** with owner approval | Owner-approved record classes, retention/archival periods, legal/contractual constraints, export and audit retrieval requirements |
| OPEN-23 | Partially Resolved; water safety/risk framework; domain thresholds remain open | P0-04, P0-06, P0-21, P0-22; P1-03, P1-04 | **Defer domain thresholds and response rules** until authoritative water/health/engineering references are approved; risk evidence linkage remains required | Applicable authoritative standards, risk classes, measurement methods, responsible reviewers and response authority |
| OPEN-24 | Partially Specified; energy data and impact on water service | P1-02, P1-03, P1-05, P1-10; WF-22 | **Defer detailed energy data model/indicators** unless a current project relies on energy metrics for an operational decision | Owner-approved scope, energy sources, units, time basis, pump/service relationship and cost treatment |

## 4. Proposed G1 blocker summary

The following subjects are proposed as G1 blockers because they directly affect P0 acceptance boundaries:

- **Authorization and scope:** DR-03, DR-04, DR-08 minimum controls, OPEN-20, OPEN-21.
- **Measurement truth and evidence:** OPEN-06, OPEN-07.
- **Financial correctness:** DR-05, DR-06.
- **Offline and conflict integrity:** OPEN-14, OPEN-15 for critical operational/financial data.
- **Period integrity and end-to-end cycle:** DR-09, OPEN-18, OPEN-19.

This is a proposed classification for owner review, not an approved gate decision.

## 5. Proposed deferrals

Subject to explicit owner approval, the following detailed specifications may be deferred without changing the baseline P0/P1 requirement statements:

- Strategic Peacebuilding/Early Warning operationalization (DR-01).
- Geographic boundary catalogue, where it does not define authorization or current project jurisdiction (DR-02).
- Detailed indicator catalogue (DR-07 / OPEN-17).
- Technical architecture/hosting (DR-10).
- Project onboarding templates and stage catalogues (OPEN-04/05).
- Detailed asset taxonomy and fault/outage state catalogues (OPEN-10/11).
- Abnormality/alert thresholds, deadlines and channels (OPEN-12/13).
- Detailed AI/RAG use-case specification, while preserving baseline AI safety/provenance requirements (OPEN-16).
- Detailed traceability retention periods (OPEN-22).
- Water-risk thresholds and response rules (OPEN-23).
- Energy data details (OPEN-24).

OPEN-08 and OPEN-09 are not ordinary deferrals: they remain Unverified and require source discovery or an explicit owner cancellation/redefinition decision.

## 6. Owner decisions requested

The owner is requested to:

1. Approve, reject, or amend the proposed G1 blocker classification in §4.
2. Approve, reject, or amend each proposed deferral in §5.
3. Confirm the accountable business owner/authority for each DR/OPEN item; no named owner is asserted by this proposal.
4. Decide whether OPEN-08 and OPEN-09 are retained pending source discovery, cancelled, or redefined.
5. Confirm that detailed implementation enforcement is deferred to G2 while target permission and business acceptance boundaries are finalized in G1.

Until these decisions are recorded, **G1-04 remains OPEN** and G1 cannot be declared passed.

## 7. Non-authorization statement

This proposal does not authorize implementation, database changes, permission changes, production changes, merge, or deployment. It is a documentation-only decision request.

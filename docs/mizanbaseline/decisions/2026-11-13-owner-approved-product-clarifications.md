# MIZAN AI — Owner-Approved Product Clarifications (Supplement)
 
**Record date:** 2026-11-13  
**Status:** Owner-approved clarifications recorded from the explicit approval in the MIZAN AI project conversation.  
**Authority boundary:** This is a dated supplemental decision record. It is not a numbered D-013 decision and does not silently amend the owner-maintained Decision Log v0.2 DOCX. The owner source remains unchanged; formal incorporation into a future Decision Log version requires a separately versioned owner source and mirror update.  
**Scope:** Product/operating constraints relevant to G1 reference and requirement reconciliation.  
**Not authorized by this record:** Application changes, database/schema/RLS/Storage changes, production changes, PR merge, or deployment.

## 1. Relationship to the canonical references

This supplement is subordinate to the owner-approved reference hierarchy in `MIZAN_REFERENCE_AUTHORITY_INDEX_v1.1.md`. It records explicit owner clarifications approved on 2026-11-13 for the subjects below. It does not replace the Master Reference, Master Product Reference, Current System Baseline, or Decision Log v0.2. Where the supplement narrows an open subject, apply only the stated scope; do not infer unstated thresholds, formulas, roles, permissions, or implementation details.

## 2. Approved clarifications

### OC-01 — Peacebuilding / Early Warning

- Retain Peacebuilding/Early Warning within the strategic product vision.
- Do not operationalize it until use cases, data sources, responsibilities, and operating boundaries are specified and approved.
- Treat any future operational specification as a separate scoped specification.
- Evidence boundary: the Master Reference contains a general early-warning concept; the inspected text does not explicitly name “peacebuilding”. The Product Reference does not define peacebuilding as a standalone workflow.
- Disposition: DR-01 is partially resolved at strategic level; operational definition remains open.

### OC-02 — Multi-level alerts

- Establish a multi-level alert framework.
- Keep **severity** distinct from **response priority**.
- Preserve, at minimum, source, evidence, event time, detection/record time where available, state, and responsible party.
- Do not assign final thresholds, response deadlines, escalation channels, or notification destinations without a separately approved rule set.
- Disposition: OPEN-13 is partially resolved at framework level; operational parameters remain open.

### OC-03 — Offline synchronization conflicts

- Do not apply Last Write Wins automatically to operational or financial records.
- Preserve conflicting versions and their source/timing metadata.
- Do not silently discard or overwrite a conflicting version.
- Define conflict rules by data type and impact/severity.
- Route materially consequential conflicts to an appropriately authorized human.
- Preserve an auditable reconciliation record.
- Disposition: OPEN-15 is partially resolved at policy level; data-type rules and authorization details remain open.

### OC-04 — Closed-period reopening and late events

- Do not silently modify a closed period.
- Reopening is exceptional and requires an authorized role, reason, date/time, and actor identity.
- Preserve the prior closed result and its history.
- Rules for late-arriving events and continuing cases remain open for explicit specification.
- Disposition: OPEN-19 is partially resolved; detailed carry-forward and late-event rules remain open.

### OC-05 — Central Tenant boundary

- Preserve the Central Tenant's existing tenant-creation and tenant-management functions within its current authority.
- Within child tenants/projects, Central Tenant is limited to oversight, supervision, and governance.
- Central Tenant must not exercise operational permissions inside child tenants.
- Do not expand or modify its permissions without explicit owner approval.
- Keep child-project operational roles separate from the Central Governance oversight scope.
- Disposition: DR-03 / OPEN-21 is partially resolved at the target-boundary level. Actual enforcement and detailed permission mapping remain unverified and belong to later authorized implementation verification.

### OC-06 — Water safety and risks

- Retain water safety and water-risk handling within product scope.
- Link each material risk to evidence, source, time, location, and affected scope where available.
- Separate detection, assessment, approval, and response.
- Do not invent health or engineering thresholds; thresholds require an authoritative reference and review.
- Disposition: OPEN-23 is partially resolved at framework level; domain-specific thresholds and response rules remain open.

### OC-07 — Tariff, entitlement, collection, and settlement

- Do not create a default tariff.
- Every tariff must have an approved source, applicable scope, and validity period.
- Entitlement calculations must be reproducible, explainable, and verifiable.
- Keep entitlement, collection, and settlement conceptually distinct.
- Link material transactions and calculations to their supporting evidence.
- Prevent duplicate effects caused by retries or synchronization.
- Exemptions, penalties, adjustments, and settlement exceptions require further owner approval.
- Disposition: DR-05 and DR-06 are partially resolved at policy level; values, formulas, exception rules, and detailed acceptance criteria remain open.

### OC-08 — Central indicator dictionary

The approved dictionary framework must cover:
- stable identifier;
- name and definition;
- purpose and scope;
- calculation method, numerator, and denominator where applicable;
- source and supporting evidence;
- unit and time period;
- aggregation rules;
- data quality and freshness;
- version and owner;
- access permissions and exceptions; and
- acceptance tests.

No indicator values, formulas, thresholds, or final dictionary entries are approved by this framework alone.

Disposition: DR-07 is partially resolved at framework level; indicator-specific definitions remain open.

### OC-09 — Data governance framework

The approved framework must address:
- accountable owner for each data domain;
- source of truth;
- lifecycle;
- quality, completeness, and freshness;
- view, edit, and export permissions;
- change logging;
- retention, archiving, and deletion.

The presence of RLS is not, by itself, proof of correct authorization. Domain owners, retention periods, detailed access rules, and enforcement evidence remain to be established.

Disposition: DR-08 is partially resolved at framework level; detailed assignments and enforcement remain open.

### OC-10 — Unresolved OPEN-08 and OPEN-09

- Do not define either item without an authoritative source.
- Keep both classified as **Unverified**.
- Do not link either item to product functions or implementation requirements without evidence.
- Search for the original source. If none is found, request an explicit owner decision to cancel or redefine each item.
- Disposition: OPEN-08 and OPEN-09 remain Unverified.

## 3. Requirement traceability references

The following are candidate links to the Product Reference P0/P1 catalog for G1 traceability. They identify where the clarifications may affect requirements; they do not assert that the linked requirements are implemented or that the mapping is a complete requirement crosswalk.

| Clarification | Candidate P0 links | Candidate P1 links |
|---|---|---|
| OC-01 Peacebuilding / Early Warning | P0-21, P0-22 | P1-04, P1-11, P1-12, P1-15 |
| OC-02 Multi-level alerts | P0-18, P0-22 | P1-04, P1-10, P1-15 |
| OC-03 Offline conflicts | P0-11, P0-12, P0-18, P0-22 | P1-10, P1-15 |
| OC-04 Closed-period reopening | P0-07, P0-08, P0-09, P0-10, P0-14, P0-20, P0-22 | P1-05, P1-15 |
| OC-05 Central Tenant boundary | P0-01, P0-02, P0-19 | P1-06, P1-15 |
| OC-06 Water safety and risks | P0-04, P0-06, P0-21, P0-22 | P1-03, P1-04, P1-15 |
| OC-07 Tariff / entitlement / collection | P0-03, P0-04, P0-06, P0-13, P0-14, P0-18, P0-22 | P1-03, P1-05, P1-15 |
| OC-08 Indicator dictionary | P0-22 | P1-03, P1-05, P1-06, P1-10, P1-15 |
| OC-09 Data governance | P0-01, P0-02, P0-04, P0-14, P0-15, P0-16, P0-17, P0-22 | P1-10, P1-13, P1-14, P1-15 |
| OC-10 OPEN-08 / OPEN-09 | No reliable link established | No reliable link established |

Before treating these links as the final traceability matrix, verify each mapping against the complete requirement wording and its acceptance criterion in the owner Product Reference DOCX. Do not infer links for OC-10.

## 4. Change-control requirements

1. Preserve this supplement as a dated record.
2. Do not rewrite D-001–D-012 or assign D-013 by inference.
3. A future numbered Decision Log update must identify the exact approved text, source version, date, supersession scope, and mirror parity evidence.
4. Product behavior not specified here remains open; do not fill gaps with implementation assumptions.
5. These clarifications are not proof of current application, database, RLS, API, or production conformance.

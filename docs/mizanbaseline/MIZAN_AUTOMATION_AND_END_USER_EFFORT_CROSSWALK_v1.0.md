# MIZAN AI — Automation and End-User Effort Crosswalk v1.0

**Prepared:** 2026-11-14  
**Stage:** G1 — References and Requirements  
**Status:** Documentary analysis; no implementation conformance assessed.  
**Authority:** Owner Master Product Reference v1.0; Decision Log v0.2; owner direction dated 2026-11-14; owner-ratified P0/P1 matrix v0.2.  
**Purpose:** Make the approved automation and low-user-effort intent visible across requirement traceability without silently changing the owner-ratified 37 acceptance criteria.

## 1. Executive finding

Automation and reducing end-user work are established product principles, not optional UX enhancements:

- Product Reference §7 selects the simplest suitable mechanism and calls for automation as part of the operating workflow, not an isolated AI feature.
- Product Reference §9 requires short, clear field operations with little typing.
- Product Reference §12 states that automation is appropriate where rules are clear and impact is safe, while human decisions remain for cases requiring judgment.
- Decision Log D-003, D-007, and D-010 support authorized reuse of information, automation of clear/verifiable work, and avoidance of repeated data entry.
- The owner's direction dated 2026-11-14 explicitly reinforces automation and minimizing end-user work.

**Traceability finding:** The current P0/P1 matrix contains relevant requirements for low-typing UX, data reuse, automatic state propagation, calculations, reports, synchronization, and AI assistance. However, it does not define a single cross-workflow measure for how much manual work is eliminated or how much repeated data entry is avoided. P1-07 addresses low typing in field UX, but does not alone measure end-to-end user effort or reuse across workflows.

Classification: **Observation / Requires Further Evidence** — the principle is present in authoritative sources, while end-to-end measurable acceptance coverage is not explicit in the current 37-row matrix. This is not evidence that automation is absent from the implementation.

## 2. Governing rules

1. **Default to automation for clear, deterministic, safe work.** Use approved business rules and deterministic mechanisms before introducing AI.
2. **Reuse before re-entry.** If the system already holds a valid, authorized, sufficiently fresh value or evidence item, the workflow should reuse it rather than ask the user to provide it again.
3. **Capture once, propagate safely.** A verified event or measurement should update the authorized dependent states and outputs required by the approved workflow, with traceable provenance.
4. **Minimize interaction cost.** Prefer short task flows, defaults only when authorized, contextual selection, scanning/photo/evidence capture, and simple readings where the source workflow permits them.
5. **Make automation observable.** The user should be able to distinguish completed, pending, failed, and human-review-required outcomes; failures must not appear successful.
6. **Keep exceptions safe.** Uncertain, conflicting, consequential, or unresolved cases must be routed through approved validation, authorization, or human judgment rather than silently guessed.
7. **Use AI selectively.** AI is not a substitute for deterministic rules, authoritative records, or accountable decisions. Preserve source, evidence, confidence/uncertainty where applicable, review/control, and resulting action.
8. **Respect offline operation.** Local capture and later synchronization must preserve records, source/time context, duplicate protection, and conflict handling.

## 3. Source-to-requirement crosswalk

The following links identify where the approved requirements can carry automation-related verification. They do not add requirements, amend the ratified criteria, or establish implementation.

| Automation / effort dimension | Authoritative source | Existing P0/P1 links | What must be evidenced later |
|---|---|---|---|
| Reuse authorized information instead of re-entry | D-003, D-010; Product Reference §§2, 9 | P0-03, P0-04, P0-14, P0-22; P1-01, P1-03, P1-05, P1-06 | A value/evidence item captured once is reused in permitted downstream workflows without re-entry, with freshness, scope, provenance, and permission checks |
| Automate clear business rules and calculations | D-007; Product Reference §§7, 12 | P0-06, P0-07, P0-09, P0-10, P0-13, P0-18; P1-03, P1-04, P1-05 | Approved rule-driven validation, calculations, state transitions, carry-forward, and report generation produce reproducible results and preserve exception paths |
| Short field workflows and little typing | Product Reference §9; P1-07 | P0-03, P0-04, P0-06, P0-11; P1-07 | Representative field tasks can be completed with minimal manual text entry, while retaining required evidence, context, and validation |
| Capture once and propagate current state | Product Reference §§2, 5, 6; WF-03, WF-04 | P0-04, P0-07, P0-14, P0-20, P0-22 | An approved event updates relevant current state and dependent results without duplicate manual recording; history and source links remain intact |
| Offline capture and safe synchronization | Product Reference §9; WF-12, WF-13 | P0-11, P0-12, P0-18; P1-09, P1-10 | Offline work remains durable; retry is idempotent; conflicts are visible and safely reconciled; user effort is not increased by avoidable re-entry |
| Automated reporting and indicator production | Product Reference §§10, 11; WF-15, WF-18 | P0-22; P1-03, P1-05, P1-06, P1-10 | Reports/indicators are generated from authorized source data with definitions, periods, freshness, and drill-down rather than manually reassembled |
| AI-assisted understanding and explanation | Product Reference §7; D-006, D-007; WF-14 | P0-05, P0-21, P0-22; P1-11, P1-12 | AI is used only where appropriate; source facts are distinguished from inference; consequential outcomes retain required human review or alternative controls |
| Exception handling and human judgment | D-007; Product Reference §§7, 8, 12 | P0-02, P0-06, P0-12, P0-13, P0-18, P0-19, P0-21 | Exceptions, conflicts, unauthorized actions, and uncertain/high-impact cases are escalated to the authorized person with enough context to decide once, without repeating already available information |

## 4. Coverage limits and unresolved details

- The P0/P1 matrix v0.2 remains the owner-ratified acceptance baseline for 37 requirements. This crosswalk does not rewrite it.
- P1-07 directly covers low-typing field UX, but it does not by itself establish end-to-end automation or reduced manual effort across all workflows.
- D-010 and D-007 provide governing principles, but no universal numeric target for reduced typing, clicks, task duration, or automation percentage is specified in the owner sources.
- No numerical target is introduced here. Baseline measurement and owner-approved targets must be developed from observed workflows and representative users.
- Tariffs, formulas, thresholds, exception policies, role permissions, and other unresolved business rules must not be automated by assumption.
- A workflow being present in the product reference or code does not prove that its automation works in practice.

## 5. Measurement plan for later authorized baseline and acceptance work

For each representative workflow, establish a measured baseline before setting targets. At minimum, collect:

1. **Manual entry burden:** number and type of fields manually typed, selected, scanned, or captured as evidence.
2. **Repeated-entry burden:** count of facts/evidence the user is asked to enter again despite already existing in an authorized, reusable source.
3. **Task effort:** observed steps/actions and elapsed time to complete the workflow, under documented user/device/network conditions.
4. **Automation coverage:** number of eligible deterministic steps completed automatically versus steps requiring user action; eligibility rules must be defined per workflow.
5. **Exception burden:** frequency and handling effort of validation failures, conflicts, retries, and human-review escalations.
6. **Correction burden:** user corrections caused by stale, duplicated, missing, or incorrectly propagated information.
7. **Outcome integrity:** correctness, evidence linkage, authorization, auditability, and recovery success for the same workflow.

Report results by workflow and user role. Do not combine unlike workflows into a single misleading percentage. Do not set targets until the baseline, eligible-step denominator, sampling method, and data source are agreed. Any new binding acceptance target requires owner approval and versioned traceability.

## 6. G1 disposition

- Automation and low-user-effort principles: **Verified in owner source references**.
- Related P0/P1 traceability: **Present, distributed across existing rows**.
- Dedicated end-to-end user-effort acceptance measure: **Not explicit in the current 37-row matrix**.
- Current implementation automation coverage: **Unverified / not assessed in G1**.
- Behavioral evidence and measured user-effort baseline: **Deferred to the appropriate authorized baseline/requirements-conformance work after G1**.
- This document does not close G1 or authorize G2.

## 7. Safety and change boundary

This is a documentation-only crosswalk. It does not authorize application code, database, RLS, Storage, API, service, production, CI configuration, merge, release, or deployment changes. Any implementation plan must first identify the actual workflow, source rule, root cause or opportunity, affected data and permissions, failure/exception behavior, tests, acceptance evidence, and rollback plan, and must receive the required explicit approval.

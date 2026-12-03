# MIZAN AI — P0/P1 Requirement Traceability Matrix v0.2

**Prepared:** 2026-11-14  
**Supersedes:** v0.1 for current owner-ratification status; v0.1 is retained as the original pre-ratification draft.  
**Authority:** MIZAN Master Product Reference v1.0 owner-maintained DOCX (25 pages), §14 “Verifiable Reference Requirements”, §17 “Reference Requirements Catalogue”, supported by the relevant product foundations and workflow acceptance tables.  
**Status:** Source-mapped; all 37 proposed acceptance-evidence criteria in this v0.2 matrix are owner-ratified by explicit approval dated 2026-11-14. See `decisions/2026-11-14-owner-ratification-P0-P1-acceptance-criteria.md`.  
**Scope:** G1 requirement-to-source-to-acceptance traceability only. This matrix does not assess implementation conformance.

## 1. Method and interpretation

1. The requirement statements in the “Requirement” column reproduce the meaning and identifiers of the owner source catalogue P0-01–P0-22 and P1-01–P1-15.
2. “Source anchors” identify the authoritative section and, where applicable, workflow acceptance scenario in the owner Product Reference v1.0 DOCX. Page references below refer to the 25-page source copy inspected in the owner Library.
3. “Proposed acceptance evidence” translates the stated requirement and its cited source acceptance language into observable test evidence. It is a verification proposal, not a new product rule or a claim that a test has passed.
4. Where the source does not specify thresholds, formulas, role names, deadlines, or detailed business rules, this matrix does not invent them. Those details remain subject to the applicable DR/OPEN item and owner decision.
5. The Product Reference §14 requires acceptance coverage to include, as applicable: positive and negative tests, permissions, offline operation, duplicates, conflicts, synchronization, historical effect, next-period transition, source/evidence, and traceability.
6. Status in this matrix is **Source mapped — implementation status not assessed** for every row. No row is classified Implemented, Partially Implemented, or Not Implemented.

## 2. P0 requirements

| ID | Requirement (owner source) | Source anchors | Proposed acceptance evidence derived from source |
|---|---|---|---|
| P0-01 | Isolate data for each operating context according to the current authorization relationship. | §8 Governance/Isolation (pp. 7–8); §13 Capabilities; WF-18 Multi-level visibility; D-012 and owner Central Tenant clarification. | With authorized test identities, prove allowed access within the assigned context and denied reads/writes across unrelated tenant/project contexts at data/service boundaries; retain the role/context and result evidence. |
| P0-02 | Prevent unauthorized reading or modification at data and service levels, not only in the interface. | §8 Governance; §12 Governing principles; §18 Quality Gate 2 (p. 24). | Attempt unauthorized read and mutation through direct service/API/data paths, not only hidden UI controls; prove denial and absence of unintended state change. |
| P0-03 | Require correct project/site/time context before approving a consequential operation. | §6 Information/Data Model (context, event, time); §14 requirement format; WF-03, WF-05, WF-06. | Submit an otherwise valid consequential event with missing, mismatched, or invalid project/site/time context; prove it cannot be approved as valid and that the reason/context is retained. Exact validation rules remain domain-specific. |
| P0-04 | Preserve evidence and link it to the information when evidence is required. | §6 Evidence and traceability; §7 Evidence extraction; WF-05, WF-08, WF-20, WF-21. | For an evidence-required event, trace the original evidence to the captured/extracted information, verification decision, resulting state, and later review; prove the source artifact is not silently detached or replaced. |
| P0-05 | Separate source, reading, and derived result; do not treat AI as an automatic source of truth. | §6 Layers of knowledge; §7 AI and automation; §12 Governing principles; WF-05, WF-14. | Demonstrate distinct provenance for source evidence, extracted/entered reading, validation result, calculated output, and AI suggestion; prove an AI suggestion cannot silently become an approved fact. |
| P0-06 | Apply appropriate validation before approving an important measurement or result. | §6 Measurement identity and time; §7 Evidence extraction; WF-03, WF-05, WF-06, WF-10. | Exercise valid, invalid, anomalous, and incomplete measurement cases; prove required identity/context checks and review states occur before approval. Domain thresholds are not supplied by this criterion. |
| P0-07 | Update current state when reliable information becomes available, without waiting for period closure. | §2 Live operation; §5 During the cycle; WF-03, WF-04, WF-08, WF-09. | Approve a reliable in-period event and prove the relevant current state and dependent live result update before period close, with event/source linkage. |
| P0-08 | Do not rewrite established historical results because current state changes. | §5 Closure and historical results; §11 Present versus history; WF-15, WF-16; owner-approved clarification OC-04 (2026-11-13) for exceptional reopening controls. | Change a current-state fact after a period result is established; prove the historical period result remains stable. Any exceptional reopening/correction must follow the owner-approved authority, reason, date, actor, and preservation-of-prior-result controls; late-arriving and continuing-case rules remain subject to DR-09 / OPEN-19. |
| P0-09 | Close a period by fixing its results and identifying continuing states. | §5 Closure/Carry-forward; WF-16 Period close. | Execute closure with completed results, open cases, and continuing balances; prove a closed period result is retained and each item is classified as ended, continuing, or requiring follow-up. |
| P0-10 | Build the next period opening state from continuing results with traceable sources. | §5 Opening/Carry-forward; WF-17 Next-period opening. | Create the next-period opening state and trace each carried-forward value/case to the prior closure result; prove ended items are not carried forward as active state. |
| P0-11 | Prevent loss of field-work data when connectivity is interrupted. | §9 Offline UX; §12 Governing principles; WF-12 Offline operation. | Interrupt connectivity during a permitted field operation; prove the local record/evidence remains available, its pending-sync state is clear, and recovery/retry does not lose the record. |
| P0-12 | Provide safe synchronization and explicit handling of duplicates and conflicts. | §6 Time/source; §9 Offline UX; §14 acceptance test types; WF-13 Conflict and synchronization. | Replay duplicate submissions and create divergent local/server versions; prove duplicate effects are prevented, conflict states are visible, both source versions are retained where material, and no important version is silently overwritten. |
| P0-13 | Preserve correctness of entitlement, collection, and balance where linked to an operating process. | §5 separation of operational and financial accounting; WF-06 Consumption/entitlement; WF-07 Payment/collection. | Test full and partial payment, repeated submission, invalid amounts, and relevant exceptions; reconcile entitlement, collected amount, and resulting balance from their approved source rules. Tariff values/formulas remain governed by DR-05/06. |
| P0-14 | Provide sufficient traceability for high-impact changes. | §6 Traceability; §8 Accountability; WF-14, WF-16, WF-19, WF-20. | For a high-impact change, retrieve actor, authority/context, time, reason where required, prior/new state, linked evidence, and downstream result without relying on undocumented manual reconstruction. |
| P0-15 | Do not expose secrets or sensitive data through the interface or inappropriate operational logs. | §8 Governance/Security; §9 Error handling; §12 Governing principles. | Inspect authorized and unauthorized UI/API responses, logs, and error paths using controlled test secrets/sensitive values; prove they are not exposed beyond the approved scope. |
| P0-16 | Make database migrations safe and verifiable without corrupting the meaning of existing data. | §12 Governing principles; §14 acceptance/definition of nonconformance; §15 execution and repair method; §18 Quality Gate 1. | For each proposed migration, provide pre/post schema and data checks, compatibility assessment, preserved business meaning, failure/rollback plan, and test evidence in a non-production environment before any production authorization. |
| P0-17 | Make backup and restore demonstrable before production acceptance. | §8 Data governance; §10 Reliability/recovery; §15 release method; §18 Quality Gate 7. | Produce a dated backup and a successful restore exercise in an isolated environment; reconcile restored data and record recovery evidence, scope, and limitations. |
| P0-18 | Ensure failures do not create false success or lose context. | §9 Error correction; §12 Governing principles; §14 definition of nonconformance; WF-11, WF-12, WF-13. | Force validation, network, authorization, and downstream failures; prove no false-success state or duplicate effect is produced and that the user can identify outcome, retained data, and next action. |
| P0-19 | Perform negative tests for permissions, identity, and project isolation. | §8 Governance/Isolation; §18 Quality Gate 2; WF-18. | Execute negative tests across identities, roles, projects, and service operations; preserve request/context/result evidence showing denied access and no unauthorized state mutation. |
| P0-20 | Test the end-to-end cycle from opening through closure and the next period. | §3 End-to-end scenarios; §5 Full operating cycle; WF-01 through WF-22 as applicable; §18 Quality Gate 3. | Run a representative end-to-end scenario from known opening state through events, evidence, validation, decisions/actions, live state, period result, closure, carry-forward, and next opening; reconcile the full chain. |
| P0-21 | Provide human review or an appropriate alternative control for every consequential AI behavior. | §7 AI trust/evaluation/agentic actions; §8 AI governance; WF-14. | For each consequential AI use case, identify impact, evidence, autonomy level, and applicable human review point or alternative control; prove model confidence alone cannot authorize the consequential outcome, and retain evidence of the human decision or alternative control and its result. |
| P0-22 | Make every critical result traceable to its source and primary inputs. | §6 Traceability; §7 assistant provenance; §11 “every important number”; WF-20 Full traceability. | Select critical results and trace each through source, time/context, inputs, transformations/calculation, validation, current/historical state, and related decision/action; identify any broken link. |

## 3. P1 requirements

| ID | Requirement (owner source) | Source anchors | Proposed acceptance evidence derived from source |
|---|---|---|---|
| P1-01 | Maintain a clear baseline for existing projects and track the evolution of new projects. | §3 Existing/new project scenarios; WF-01 Existing project entry; WF-02 New project. | For an existing project, produce a source-attributed baseline and distinguish known/unknown information; for a new project, trace stage progression with evidence and distinguish planned, implemented, and operational capacity/state. |
| P1-02 | Distinguish design, operational, and actual capacity when available. | §3 New project scenario; §6 Project/asset context; WF-02, WF-03. | Present the three capacity concepts separately when source data exists; show source, date/context, and prevent planned/design values from being represented as measured actual output. |
| P1-03 | Provide operational, financial, and asset indicators with defined source and period. | §10 Water sustainability/assets; §11 Reporting and analysis; WF-04, WF-06, WF-08, WF-15, WF-18. | For each published indicator, expose definition, scope, period, source, method, unit, and data-quality state; reconcile the displayed value to its source inputs. Indicator-specific definitions remain subject to DR-07. |
| P1-04 | Detect and classify abnormal conditions with an explanation. | §7 Detection and alerts; WF-10 Abnormal condition; WF-11 Smart alert. | Use a known abnormal case and a normal control case; prove classification is linked to context/history and includes an intelligible reason and follow-up state. Do not invent thresholds. |
| P1-05 | Provide status, period, maintenance, and collection reports within project scope. | §11 Periodic reporting; WF-08 Maintenance; WF-15 Period report; WF-16 Period close; WF-18. | Generate each in-scope report for a defined project/period; reconcile totals and records to source data, preserve historical period results, and enforce the caller's scope. |
| P1-06 | Provide aggregated multi-project visibility with drill-down to source according to authorization. | §4 Administrative principle; §8 Isolation; §11 Aggregation-to-source; WF-18. | For an authorized aggregated view, trace a selected value to project/event/source; repeat with an unauthorized identity and prove the project/source is not disclosed. |
| P1-07 | Provide an Arabic RTL field experience requiring little typing. | §9 Arabic-first and field-first UX; §18 Quality Gate 4. | Execute representative field tasks in Arabic RTL on target mobile conditions; verify readable labels/errors, correct direction/layout, and completion with limited typing under realistic field-user observation. |
| P1-08 | Meet WCAG 2.2 accessibility on primary workflows. | §9 Accessibility; §18 Quality Gate 6. | Evaluate primary workflows against applicable WCAG 2.2 success criteria using automated and manual keyboard/screen-reader/contrast/focus checks; document exceptions and test evidence. |
| P1-09 | Provide suitable performance on constrained networks and devices. | §9 Low-resource devices/networks; §10 Performance; §18 Quality Gate 6. | Measure key task response and resource use on representative low-end devices and constrained/intermittent networks; document measured conditions, results, and failure/degraded behavior. No numeric target is invented here. |
| P1-10 | Monitor data freshness, synchronization errors, performance, and costs. | §7 AI cost; §10 Reliability and sustainability, including per-tenant infrastructure/AI/usage cost visibility and separation of internal platform cost from tenant charges; §18 Quality Gate 6. | Demonstrate operational measurements for freshness, sync success/failure, latency/error rates, recovery, and infrastructure, AI, and usage costs per tenant; prove an operator can identify stale or failed processing and the platform owner can distinguish internal platform cost from tenant charges under the approved commercial model. Do not infer or invent commercial rates or charge formulas. |
| P1-11 | Provide an AI assistant connected to authorized context and sources when within product scope. | §7 AI assistant; §8 Governance/AI; WF-18, WF-20. | Ask representative questions across authorized and unauthorized scopes; prove answers distinguish recorded facts, inference, and recommendation and provide source/context for important claims. |
| P1-12 | Continuously evaluate AI quality and human correction rates. | §7 Trust/evaluation; §8 AI governance; WF-14. | Maintain versioned evaluation cases and report quality/error and human-correction outcomes by relevant task/model version; prove changes can be compared over time. |
| P1-13 | Maintain an incident response and service recovery guide. | §8 Enterprise security; §10 Reliability/recovery; §15 Stop/release conditions; §18 Quality Gate 7. | Provide an approved operational guide covering detection, triage, roles/escalation, containment, recovery, communication, evidence preservation, and post-incident review; exercise a recovery scenario. |
| P1-14 | Support secure export of required data/reports and continuity when changing provider. | §8 Data governance (export and provider continuity); §11 Reporting; §15 final delivery. | Export an authorized dataset/report in a documented usable format; verify completeness/integrity and access controls; demonstrate that the owner can retain and use the exported data without depending solely on the current provider. |
| P1-15 | Document decisions, changes, and versions of important rules. | §8 Accountability; §19 Reference/change governance; D-001–D-012 and dated owner supplements. | For each important rule/decision change, retain owner/authority, date, version, rationale/scope, supersession relationship, affected requirements, and approval evidence; prove older decisions remain historically retrievable. |

## 4. Traceability coverage and status

| Measure | Result |
|---|---|
| P0 requirements enumerated and source-mapped | 22 / 22 |
| P1 requirements enumerated and source-mapped | 15 / 15 |
| Total P0/P1 requirement rows | 37 / 37 |
| Rows with a proposed source-derived verification criterion | 37 / 37 |
| Implementation conformance assessed | 0 / 37 |
| Acceptance tests executed under this G1 activity | 0 |
| Owner ratification of all proposed criteria | APPROVED — 37 / 37 (2026-11-14) |

**Interpretation:** Source-to-requirement mapping coverage is complete for the enumerated P0/P1 catalogue in this matrix. The owner explicitly ratified all 37 criteria on 2026-11-14; the dated approval supplement defines the exact scope and exclusions. This is not proof of implementation, test coverage, independent human assurance, or product readiness.

## 5. Owner clarification cross-reference

The owner-approved clarifications dated 2026-11-13 should be reviewed against the following candidate requirement groups. The links below are traceability references, not assertions that the requirement is implemented:

| Clarification | Candidate P0 | Candidate P1 | Review note |
|---|---|---|---|
| OC-01 Peacebuilding / Early Warning | P0-21, P0-22 | P1-04, P1-11, P1-12, P1-15 | Strategic scope only; no operational use case or AI workflow inferred. |
| OC-02 Multi-level alerts | P0-18, P0-22 | P1-04, P1-10, P1-15 | Framework approved; thresholds/deadlines/channels remain open. |
| OC-03 Offline conflicts | P0-11, P0-12, P0-18, P0-22 | P1-10, P1-15 | No automatic LWW for operational/financial data; detailed class rules remain open. |
| OC-04 Closed-period reopening | P0-07, P0-08, P0-09, P0-10, P0-14, P0-20, P0-22 | P1-05, P1-15 | Late-arriving and continuing-case rules remain open. |
| OC-05 Central Tenant boundary | P0-01, P0-02, P0-19 | P1-06, P1-15 | Target authority boundary approved; enforcement remains unverified. |
| OC-06 Water safety and risks | P0-04, P0-06, P0-21, P0-22 | P1-03, P1-04, P1-15 | No health/engineering thresholds inferred. |
| OC-07 Tariff / entitlement / collection | P0-03, P0-04, P0-06, P0-13, P0-14, P0-18, P0-22 | P1-03, P1-05, P1-15 | Values, formulas, and exceptions remain open. |
| OC-08 Indicator dictionary | P0-22 | P1-03, P1-05, P1-06, P1-10, P1-15 | Framework approved; indicator definitions remain open. |
| OC-09 Data governance | P0-01, P0-02, P0-04, P0-14, P0-15, P0-16, P0-17, P0-22 | P1-10, P1-13, P1-14, P1-15 | Framework approved; owners, retention, and detailed controls remain open. |
| OC-10 OPEN-08 / OPEN-09 | None established | None established | Remain Unverified; no requirement linkage without source. |

## 6. Remaining G1 work

This matrix closes the specific action to create and obtain owner ratification of the 37-row P0/P1 source-to-acceptance traceability artefact. It does not close G1. Remaining work:

1. Independent human review of all 37 owner-ratified acceptance criteria against the owner source; the recorded second-pass review is assistant-led and is not independent human assurance.
2. Complete DR/OPEN disposition: identify blocking versus explicitly deferred items, accountable owner, and required evidence; keep OPEN-08/OPEN-09 Unverified.
3. Resolve the Decision Log v0.2 source/mirror parity limitation or obtain explicit owner acceptance of the limitation.
4. Submit the consolidated G1 pack and evidence for explicit G1 closure approval; the P0/P1 criteria themselves are already owner-ratified.
5. Only after formal G1 closure, request authorization to enter G2.

**Gate result remains G1 OPEN / NOT PASSED.** No implementation, production, merge, or deployment status is inferred by this matrix.

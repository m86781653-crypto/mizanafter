# MIZAN AI — Human Oversight, Automation and Operational Accountability Proposal v0.1

**Status:** DISCUSSION DRAFT — NON-BINDING; OWNER DECISION REQUIRED BEFORE ADOPTION  
**Date:** 2026-11-07  
**Scope:** Proposed supplement to the existing product and operating references. This document does not amend the Master Reference, Product Reference, Decision Log, role model, requirements catalogue, or execution contract.  
**Purpose:** Translate the existing principles of safe automation, human review, accountable decisions, intervention, measurement, status management and learning into a reviewable operating-control model.

## 1. Why this proposal exists

The current references already establish the following:
- The operating loop moves from reality and event capture through validation, context, analysis, automation/review/human decision, action, outcome, current-state update and learning.
- Automation is preferred for clear, repeatable and verifiable work; human judgment or accountability is required where the case is uncertain or consequential.
- AI output is not automatically authoritative.
- Important decisions and actions must be traceable to evidence and outcomes.
- The Product Reference includes workflows for anomaly detection, alerts, maintenance, AI-human disagreement, return of higher-level decisions to projects, and full traceability.

What is not yet sufficiently specified is the operational control layer connecting those principles: risk classification, decision authority, permitted action, review/approval, escalation, intervention, post-action measurement, closure/reopening and governed learning.

This proposal makes that gap explicit. It does not claim that the current system implements any of these controls.

## 2. Proposed end-to-end control loop

Use the following as a business-level lifecycle, not as a prescribed technical architecture:

1. **Event detected or reported** — identify the real-world event, source, time, place, project and affected service/asset/person where relevant.
2. **Evidence captured and preserved** — retain original evidence, extracted information, source provenance and timestamps; distinguish observed facts from AI extraction, inference and recommendation.
3. **Validation and context** — check identity, completeness, consistency, authority, recency and relevant operating context.
4. **Risk and consequence classification** — assess potential impact, reversibility, uncertainty, affected parties, financial/service/safety consequences and scope of authority.
5. **Disposition selected** — classify the case as:
   - deterministic automation permitted;
   - automation with human review;
   - human decision/approval required;
   - stop, contain or escalate because authority/evidence is insufficient.
6. **Authorization checked** — confirm that the actor (person or agent) has the required permission for this specific action and scope. A recommendation is not an authorization.
7. **Action executed or declined** — record who/what acted, under which authority, with which inputs/rules/model version, and whether the action succeeded.
8. **Outcome measured** — compare the observed result with the intended result and relevant baseline; record side effects, unresolved issues and evidence.
9. **Status updated** — update the current operational state without erasing history; keep unresolved work open and assign ownership.
10. **Close, reopen or escalate** — close only when the acceptance condition is evidenced; reopen when the outcome fails, new evidence changes the assessment, or a related adverse event occurs.
11. **Governed learning** — use outcomes, overrides, complaints, errors and escalations to improve rules, workflows, training or models through controlled review and versioning. Do not allow unreviewed feedback to silently change policies or model behavior.

## 3. Proposed disposition and autonomy classes

These classes are proposed for owner review. They are not new product permissions and must be mapped to actual MIZAN workflows only after approval.

| Class | Typical characteristics | Proposed default | Examples for discussion |
|---|---|---|---|
| A — Deterministic, low consequence | Clear rule; validated inputs; repeatable; reversible or low impact | Automate within explicit limits; log inputs, rule and result; provide exception path | Arithmetic, completeness checks, duplicate detection, routine status calculation, draft report preparation |
| B — Uncertain or exception-bearing | Incomplete/conflicting evidence, unusual pattern, low confidence, identity mismatch, or exception to normal rules | Hold the consequential result; route to a qualified reviewer; preserve alternatives and reasons | Uncertain OCR reading, unusual consumption, conflicting offline/online records, anomaly requiring context |
| C — Material operational or financial consequence | Changes service, money, customer entitlement, asset state, official records or closed-period meaning | Human authorization before execution; separate proposer/reviewer/approver where proportionate; verify outcome | Adjustments, write-offs, refunds, material invoice corrections, service-affecting maintenance decisions, period close exceptions |
| D — Safety, rights, security or authority boundary | Potential harm, water-safety concern, privacy/security incident, suspected fraud, unauthorized request, or unclear mandate | Stop/contain where safe; escalate to the designated accountable authority; no autonomous final decision | Suspected unsafe water, serious service risk, suspected unauthorized access, high-impact action outside delegated scope |

**Important:** The examples are illustrative only. They do not establish MIZAN policy, tariff rules, water-safety thresholds, financial approval limits, or role permissions.

## 4. Decision and authorization separation

The reference model should distinguish these separate acts:

- **Detection:** a system or person identifies a possible event or condition.
- **Assessment:** evidence and context are evaluated.
- **Recommendation:** a rule, model or person proposes what should happen.
- **Decision:** an accountable human or formally delegated policy determines the disposition where human judgment or authority is required.
- **Authorization:** permission is verified for the specific action, resource, amount, project and time scope.
- **Execution:** the authorized action is performed.
- **Verification:** the actual outcome is checked against the intended outcome.

No stage should be inferred from another. In particular:
- AI confidence is not approval.
- A user's ability to view or edit information is not necessarily authority to approve a consequential decision.
- A human reviewer must have enough evidence, context, competence and time to exercise meaningful oversight.
- An agent must not expand its own tools, permissions, thresholds or delegated scope.
- The person or body accountable for the decision remains identifiable even when execution is automated.

## 5. Proposed human intervention controls

For cases requiring human intervention, the workflow should support the applicable actions below:
- approve;
- reject;
- modify or correct;
- request additional evidence;
- return for rework;
- defer pending a stated condition;
- escalate to a higher or specialist authority;
- override a recommendation with a recorded reason;
- stop or suspend an automated process;
- reopen a previously closed case when new evidence or a failed outcome warrants it.

For every consequential intervention, preserve:
- case and event reference;
- evidence reviewed;
- AI/rule output and version, if used;
- decision and reason;
- identity and authority of the decision-maker;
- timestamp and relevant deadline;
- action authorized;
- outcome and subsequent verification.

A reviewer must not be reduced to a rubber stamp. The interface and process should make uncertainty, evidence, alternatives, consequences and the right to reject or escalate visible.

## 6. Escalation triggers and ownership

Escalation should be triggered by defined conditions rather than by vague labels such as “important”. Candidate triggers include:
- missing, contradictory, stale or unverifiable evidence;
- uncertainty beyond an approved threshold;
- identity or project-context mismatch;
- material impact on water service, water safety, money, rights or historical records;
- an action outside the actor's authority or delegated scope;
- repeated failure, repeated override or unresolved exception;
- a complaint, appeal or report of harm;
- missed review deadline or unassigned case;
- suspected security, privacy or integrity incident.

Every escalation path needs an owner, receiving authority, urgency/severity, expected response time, fallback when the owner is unavailable, and a safe interim state. Exact role-to-escalation mappings and response-time targets require owner approval; they must not be inferred from the four role names alone.

## 7. Outcome measurement and closure

Before executing a material action, identify the intended outcome and how it will be verified. Depending on the workflow, record:
- baseline/current state;
- expected result and acceptance condition;
- measurement source and time window;
- responsible verifier;
- actual result;
- unintended effects or residual risk;
- whether the case is resolved, partially resolved, failed or still under observation.

A case should not be marked resolved merely because an action was submitted or a record was created. For example, a maintenance task is not successful solely because a work order was closed; the service/asset outcome must be checked where the workflow requires it.

## 8. Status lifecycle and audit history

A proposed generic status vocabulary is:
- detected;
- evidence pending;
- validating;
- classified;
- automated;
- awaiting review;
- awaiting decision/authorization;
- escalated;
- authorized;
- in progress;
- outcome pending verification;
- resolved/closed;
- rejected/cancelled;
- reopened.

These are conceptual states, not prescribed database enum values or UI labels. Each workflow should use only the states it needs and define valid transitions, transition authority, required evidence, and timeout behavior. Status changes must append to history rather than overwrite prior decisions or outcomes.

## 9. Learning without uncontrolled self-modification

Learning should be evidence-based and governed:
- collect review corrections, overrides, rejected recommendations, false positives/negatives, appeals, incidents, outcome failures and user feedback;
- analyze patterns by workflow, context, model/rule version and relevant operating conditions;
- distinguish an isolated correction from evidence that a rule or model needs change;
- test proposed changes against representative and adverse cases;
- obtain the appropriate owner approval before changing business rules, thresholds, permissions or consequential model behavior;
- version the change, record its rationale and effective date, monitor post-change outcomes, and retain a rollback/reversal route.

Operational feedback may inform improvement; it must not silently rewrite historical facts, grant permissions, alter tariffs, change decision thresholds or retrain/deploy a model without governance.

## 10. Responsibility model — what remains open

The existing Decision Log D-012 establishes exactly four operational roles per child water-project tenant:
- `project_manager`
- `meter_reader`
- `collection_officer`
- `operations_maintenance`

It separately identifies Platform Administrator as a technical role and Central Governance as a distinct oversight scope. It does **not** provide a complete approval/decision matrix.

Therefore, this proposal deliberately does not assign financial limits, service authority, water-safety authority, override rights, or escalation destinations to any of these roles. A separate owner-approved responsibility matrix is needed before implementation. That matrix should distinguish at least:
- responsible for preparing/recording;
- responsible for technical/operational review;
- accountable for the decision;
- authorized to execute;
- independent verifier where needed;
- escalation recipient.

Avoid assigning incompatible duties to one person where separation is necessary and feasible; where staffing constraints make separation impractical, define compensating controls and an audit trail.

## 11. Minimum workflow specification extension proposed

For each existing workflow, consider adding these fields to the existing six-field workflow specification:
1. risk/consequence class and rationale;
2. permitted automation and explicit boundaries;
3. review trigger and reviewer competence;
4. decision owner and authorization rule;
5. escalation trigger, recipient and fallback;
6. permitted intervention options;
7. post-action outcome measure and acceptance condition;
8. status transitions, deadlines and reopening rule;
9. evidence/audit fields;
10. feedback and governed change route.

This should be tested against all 22 existing workflows. Do not mechanically add every field where it is genuinely inapplicable; record “not applicable” with a reason.

## 12. Fit with the existing reference set

This proposal is intended to complement, not replace:
- Master Reference v0.1, especially Operating Model, Intelligence & Automation, Decision & Governance, and Requirements Model;
- Product Reference v1.0, especially Intelligence/Automation, Governance/Responsibility, workflows 8–11, 14, 19–20, P0-14/P0-21/P0-22, and the evidence/release gates;
- Decision Log D-006 through D-009 and D-012;
- Agent Execution Contract v1.1, which governs agent execution procedure rather than product meaning.

No contradiction with the high-level principles was identified in this desk review. The material gap is operational specificity and allocation of authority, not absence of the overall concept.

## 13. Owner decisions required before adoption

1. Approve, revise or reject the proposed four-class risk/disposition model.
2. Decide which workflow categories require mandatory human authorization, independent review or escalation.
3. Approve the responsibility/approval matrix without changing the four-role rule unless a new explicit decision is made.
4. Decide whether the proposed generic status lifecycle is suitable as a conceptual standard.
5. Approve which outcome measures and closure rules are mandatory across workflows versus workflow-specific.
6. Approve the learning/change-control boundary for rules, thresholds, prompts, tools and models.
7. Decide whether this proposal becomes a separate governing supplement, is incorporated into a future Product Reference revision, or remains guidance only.

Until these decisions are made, this document remains non-binding and must not be treated as implementation authorization.

## 14. Reference basis and limits

- NIST AI Risk Management Framework 1.0 (2023): governance, mapping, measurement and management across the AI lifecycle; emphasizes clear differentiation of human roles and responsibilities in AI decision-making and oversight. https://nvlpubs.nist.gov/nistpubs/ai/NIST.AI.100-1.pdf
- NIST AI RMF Playbook: suggests documenting the degree of human oversight, downstream overrides, complaints, response times, adjudication, escalations and accountable go/no-go decisions. https://airc.nist.gov/docs/AI_RMF_Playbook.pdf
- ISO/IEC 42001:2023: AI management-system requirements include assigned and communicated responsibilities/authorities, risk treatment, performance evaluation and continual improvement. https://www.iso.org/standard/42001
- OWASP AI Agent Security Cheat Sheet: recommends least-privilege tool access, explicit authorization for sensitive operations, and human approval or automated policy gates before irreversible or high-impact tool sequences. https://cheatsheetseries.owasp.org/cheatsheets/AI_Agent_Security_Cheat_Sheet.html
- ISO/IEC FDIS 42105 appeared in the standards search as a draft/final-draft item, not a confirmed published International Standard; it is not treated here as a binding requirement.

These sources inform the proposal; they do not automatically impose certification, legal compliance, or a particular architecture on MIZAN. Yemen-specific operating conditions and the owner's product decisions remain controlling.


## 15. Initial crosswalk against the 22 existing workflows

This is a coverage analysis, not an approved permission matrix. The proposed class indicates where additional controls may be needed; individual events can move to a stricter class when evidence, impact or context warrants it.

| Existing workflow | Proposed control emphasis | Why this needs attention |
|---|---|---|
| 1. Entry of an existing project | A for structured capture; B for uncertain or conflicting baseline evidence; human confirmation of material baseline facts | A baseline becomes the reference point for later comparisons and must preserve known/unknown provenance |
| 2. New project | A for completeness/progress checks; human decision at material stage/readiness gates | AI or automation may assist but cannot manufacture evidence that a stage is complete |
| 3. Water production event | A for calculations after validated measurement; B for suspect/missing readings; C where a decision materially affects operations | The approved production measurement drives dependent operational state |
| 4. Storage/available water | A for deterministic balance calculations; B for unexplained imbalance or inconsistent inputs | Current balance must reconcile to accepted events and retain history |
| 5. Field meter reading | B by default when extraction/identity is uncertain; A only after required identity and reading validation | Preserve original image, extracted value, confidence/context and human correction where needed |
| 6. Consumption and entitlement | A for approved tariff/rule calculations; C for exceptions, corrections or discretionary changes | Calculation and authorization to change a customer's entitlement or amount are separate |
| 7. Payment and collection | A for matching/reconciliation within approved rules; C for refunds, reversals, write-offs or disputed adjustments | Financial execution and exceptions require explicit authority and traceable reconciliation |
| 8. Fault and maintenance | B for triage/diagnosis; C for material service-impacting intervention; verify operational result | Closing a work item is not proof that the fault or service impact was resolved |
| 9. Service interruption and restoration | A for recording/timing/status updates; B/C for cause assessment and consequential service decisions | Distinguish reporting an outage from authorizing an intervention or confirming restoration |
| 10. Abnormal-condition detection | B: alert/review rather than autonomous consequential action | Detection requires context, explanation, false-positive handling and accountable disposition |
| 11. Smart alert | A for routing a valid alert; B/C/D escalation according to consequence | Sending a notification is not the same as resolving the underlying condition |
| 12. Offline work | A for durable local capture and safe retry; B for material conflicts | Local save/sync status must remain visible; no silent loss or overwrite |
| 13. Conflict and synchronization | B for conflicting material records; deterministic A only for explicitly safe duplicate/idempotency rules | Preserve both versions and route unresolved semantic conflicts for review |
| 14. AI-human disagreement | B: preserve both outputs and require documented adjudication where the result matters | Corrections and disagreement are evaluation evidence, not grounds for silently changing policy |
| 15. Period report | A for reproducible aggregation; human review before formal issuance where required by the organization | Every figure needs period, definition, source, quality and correction lineage |
| 16. Period close | C for authorization of close and exceptions; A only for validated mechanical preparation | Closing fixes historical results and must not be triggered merely by an automated schedule |
| 17. Next-period opening | A for carry-forward under explicit approved rules; B for missing/inconsistent source balances | Every continuing value must trace to the prior close and exceptions must not be silently resolved |
| 18. Multi-level visibility | A for aggregation after access checks; D/escalation for suspected unauthorized exposure | Aggregation must preserve source context and tenant/project authorization boundaries |
| 19. Decision returned to project | C: record accountable decision, authorization, local execution and measured impact | Higher-level direction must not erase local responsibility or skip outcome verification |
| 20. Full traceability | A for assembling available audit lineage; B/escalation when a material link is missing | A trace report must reveal missing evidence rather than imply completeness |
| 21. Water safety and risk | D for credible high-consequence safety concerns; qualified human assessment and documented follow-up | AI/indicators cannot be presented as a health guarantee or substitute for competent assessment |
| 22. Energy affecting water | A for validated calculations/monitoring; B for anomalies; C for consequential operational changes | Preserve the link between energy, pumping, production, service and cost |

### Crosswalk review conclusion

All 22 workflows can be related to the proposed control loop without adding a new business workflow. The greatest need for explicit human authority appears in financial exceptions, service-affecting decisions, period close, higher-level decisions returned to projects, and water-safety escalation. The greatest need for evidence review appears in field readings, abnormal-condition detection, AI-human disagreement, offline conflicts and maintenance outcomes.

The exact risk class, approver, reviewer, executor, verifier, threshold, response time and escalation destination remain owner decisions. The crosswalk does not assign these to `project_manager`, `meter_reader`, `collection_officer` or `operations_maintenance`.


## 16. Candidate responsibility map for the four approved operational roles

The following is a **candidate functional allocation for owner review**, inferred only from the role names and the operating scenarios. It is not an approved authorization matrix, does not grant permissions, and must not be implemented as access-control policy without explicit owner approval.

| Existing role | Candidate operational responsibility | Candidate review/accountability boundary | Controls that should remain separate |
|---|---|---|---|
| `project_manager` | Coordinate the project's operating priorities, review project-level exceptions, maintain follow-up ownership, and prepare project-level decisions/reports | Candidate accountable owner for routine project-level operational disposition where the owner formally delegates it | Does not automatically gain authority to alter tariffs, write off debt, approve own financial transactions, certify water safety, or override central policy |
| `meter_reader` | Capture field readings and evidence; confirm the intended measuring instrument and context; correct or resubmit readings with traceable reasons | May attest to what was observed and clarify capture context; should not be the sole approver of a consequential disputed reading they submitted | Independent review for material anomalies, identity mismatch, retrospective correction or suspected manipulation |
| `collection_officer` | Record collections and supporting evidence; reconcile receipts against approved obligations; flag arrears, discrepancies and disputes | May attest to receipt/recording and explain reconciliation; should not approve their own refund, write-off or material adjustment | Separate authorization for refunds, write-offs, reversals and disputed financial adjustments |
| `operations_maintenance` | Assess operational/asset faults, record diagnosis and work evidence, carry out authorized maintenance, and report post-work condition | May attest to technical work performed and observed asset/service condition; should not alone approve a high-impact service interruption or certify a specialist safety outcome outside competence | Separate authorization for material service-affecting interventions; competent specialist/authority for water-safety determinations where required |

### Cross-cutting roles and boundaries already stated by D-012

- **Central Governance:** oversight scope across projects; candidate recipient for matters outside project authority, systemic risks and cross-project governance. D-012 does not define its exact approval powers.
- **Platform Administrator:** technical platform role; should not be treated as the business approver for water operations or financial decisions merely because of technical access.
- **External or designated competent authority:** where a decision requires water-quality, public-health, engineering, financial or legal competence not established by the four operational roles, the accountable authority must be explicitly designated. Do not assume a role holder has professional qualification from the role name.

### Separation-of-duties rule proposed for review

For material or hard-to-reverse actions, avoid having the same person originate, approve and independently verify the same action. Where the operating context has too few staff to separate all duties, use an owner-approved compensating control (for example, later independent review, dual evidence, threshold limits, or central oversight) and record why the exception was necessary.

This candidate map is deliberately conservative. It provides a starting point for a responsibility matrix while preserving D-012's four-role limit and leaving actual permission grants, approval thresholds, specialist authorities and escalation routes to explicit owner decisions.

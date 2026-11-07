# MIZAN AI — Agent Execution Contract v1.1

**Status:** Owner-approved repository execution contract under the reference hierarchy accepted on 2026-11-08.  
**Supersedes:** Repository execution contract v1.0 for future work; v1.0 remains preserved as history.  
**Scope:** Agent discovery, requirement reconciliation, implementation discipline, testing, security, evidence, and release preparation.  
**Boundary:** This contract does not authorize merges, production changes, deployments, or any action requiring separate owner approval.

## 0. Authority

This document governs how an agent executes work. It does not independently redefine product behavior. Explicit owner-approved product decisions control where they clearly supersede earlier decisions; the Master Reference defines product boundaries and target behavior; the Master Product Reference supplies detailed operational requirements; the Current System Baseline is dated evidence of observed state; and this contract governs the safe method of execution.

Before implementation, read `docs/mizanbaseline/README.md` and `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.1.md`, then the applicable source references. Verify that each referenced source exists and record missing or conflicting sources.

The owner-approved decision dated 2026-10-15 requires exactly four operational roles per child water-project tenant: `project_manager`, `meter_reader`, `collection_officer`, and `operations_maintenance`. Platform Administrator is a technical platform role; Central Governance is a separate oversight scope. Neither is a fifth child-project operational role.

If a referenced official document is absent, do not claim to have reviewed it or assume its content. Record the gap. When sources conflict and the authority rules do not resolve the conflict, pause the affected work and request an explicit owner decision. Documentation alignment alone does not authorize application-code, schema, production-data, or deployment changes.

## 1. Mission

Make the MIZAN implementation faithfully realize the approved water-operations and intelligence product reference. The mission is not to add features for their own sake; it is to make the real water-project operating cycle trustworthy, connected, secure, usable in Yemen, and testable end-to-end.

## 2. Non-negotiable rules

1. Do not invent product features, workflows, entities, screens, database structures, or AI capabilities merely because they are technically possible.
2. Do not assume current code is the product specification. Treat implementation as evidence to inspect and reconcile against the reference.
3. Do not prescribe or assume component names. Discover the existing path and select the smallest safe implementation that produces the required business behavior.
4. Preserve tenant/project isolation and enforce authorization at the data/service layer, not only in the UI.
5. Do not silently alter historical facts or closed-period results.
6. Live operational state must update when valid information becomes available; a cycle must not block live updates.
7. Closing a cycle fixes historical results; continuing balances/states move forward by explicit rules.
8. AI output is not authoritative merely because a model produced it.
9. High-impact or uncertain decisions require appropriate human review.
10. Offline capture must not silently lose work; sync and conflict behavior must be observable and recoverable.
11. Every critical result must be traceable to its source evidence and contextual inputs.
12. Security, migrations, authorization, and data integrity are release gates, not afterthoughts.
13. A test that only proves a record was inserted is insufficient when the real requirement is an end-to-end business effect.
14. Never merge or modify production destructively without passing the relevant gates and preserving rollback/recovery paths.
15. Prefer small, reversible changes over broad refactors unless the current structure makes the required behavior unsafe or impossible.

## 3. Phase 0 — Discovery; no implementation changes

Inspect the repository, database contract, deployment environment, authentication/authorization behavior, migrations, current data model, current user journeys, tests, CI, observability, and release configuration.

Produce a compact current-state map with:
- What is actually implemented.
- What is partially implemented.
- What is missing.
- What is contradictory or unsafe.
- What cannot yet be proven.
- Which current data is production truth versus test/demo data.
- Which changes would be risky.

Do not change product behavior in this phase.

## 4. Phase 1 — Requirement reconciliation

For every requirement in the Master Product Reference, classify it as VERIFIED, PARTIAL, MISSING, CONTRADICTORY, or CANNOT BE VERIFIED YET.

For every non-VERIFIED requirement, identify the actual current execution path that should be changed. Do not create a new path until you establish that the current path cannot safely support the requirement.

## 5. Phase 2 — P0 first

P0 means any issue that can corrupt or misstate water/financial/operational results; break tenant/project isolation; permit unauthorized access or mutation; lose field/offline work; break continuity across the operating cycle; invalidate historical results; make a critical operating path unusable; or prevent evidence-based verification.

Resolve P0 issues before non-critical enhancements. Do not use P1/P2 work to bypass an unresolved P0.

## 6. Phase 3 — Prove the real operating cycle

The minimum end-to-end proof must demonstrate the business chain, not merely isolated endpoints:

opening state → real operational event → capture and evidence → validation → trusted measurement/result → current-state update → dependent operational/financial effects when applicable → notification/review/action when applicable → post-action result when applicable → cycle result → close/finalize → carry-forward of continuing state → next-cycle opening state.

The exact technical path is to be discovered from the repository and database. This phase proves the business chain; it does not replace the separate security/governance checks in Phase 4.

## 7. Phase 4 — Security and governance

Verify at minimum:
- object-level and function-level authorization;
- tenant/project data isolation;
- authentication and session security;
- sensitive-data exposure controls;
- input validation and resource limits;
- auditability of high-impact changes;
- secure secrets/configuration;
- safe migrations;
- backup and restore evidence;
- incident-response readiness;
- dependency/build integrity; and
- current secure-development controls.

Use NIST CSF 2.0, NIST SP 800-218, NIST SP 800-61r3, ISO/IEC 27001:2022, OWASP ASVS 5.0.0, and OWASP API Security Top 10 as references. Security failures affecting P0 must be resolved before release.

## 8. Phase 5 — Field, offline, and Arabic/Yemen usability

Verify under realistic constraints:
- Arabic RTL and clear Arabic interaction;
- low digital literacy and limited typing;
- intermittent/slow connectivity and electricity;
- low-end Android hardware;
- field photography and evidence retention;
- offline capture durability;
- reconnect/synchronization and conflict handling;
- visible local-save, sync, and failure states; and
- safe manual fallback when OCR/AI is uncertain.

Use WCAG 2.2 as the accessibility baseline while keeping interactions appropriate for target users and field conditions.

## 9. Phase 6 — AI safety and utility

For every AI-enabled behavior, prove:
- the task has clear business value;
- structured/rule-based logic is used where sufficient;
- source evidence is preserved;
- model output is distinguishable from verified facts;
- uncertainty/low confidence is handled safely;
- human review is used where impact or uncertainty requires it;
- prompts, tools, and retrieved data are scoped to the authorized context;
- agentic actions, if any, are explicitly permissioned and logged;
- cost and latency are monitored; and
- degraded/offline behavior is safe.

Use current NIST AI RMF guidance, ISO/IEC 42001/23894 principles, and current OWASP GenAI security guidance as risk references.

## 10. Phase 7 — Performance, reliability, and sustainability

Measure rather than guess:
- key interaction latency;
- data freshness;
- sync success/failure;
- error rates;
- recovery behavior;
- database/query health;
- AI cost/latency where used;
- cost drivers per tenant/project where applicable;
- resource consumption; and
- deployment/rollback safety.

Do not create arbitrary KPI dashboards merely to display these measurements. They exist to operate and improve the product.

## 11. Phase 8 — Evidence package and release decision

At the end of implementation, produce an evidence package containing:
1. requirement-to-implementation mapping;
2. P0/P1/P2 status;
3. end-to-end test evidence;
4. negative/security test evidence;
5. offline/sync evidence;
6. AI evaluation evidence where applicable;
7. migration/schema compatibility evidence;
8. deployment verification;
9. remaining risks with explicit severity and owner; and
10. a release decision.

Do not merge or deploy merely because the evidence package exists. Obtain the explicit owner approval required for the specific release action.

## 12. Definition of Done — 100%

Implementation work is complete only when every P0 is VERIFIED; critical paths are proven end-to-end; authorization and isolation have negative-test evidence; offline/sync and historical-period integrity are proven where required; next-cycle opening traces to the prior close; critical AI paths have safety/evaluation evidence; release/rollback are reproducible; critical tests do not depend on accidental demo data; and all remaining non-P0 gaps are explicit.

A documentation-only reference-unification task does not claim that these implementation gates have been passed.

## 13. Reporting discipline

Do not report "implemented" or "fixed" without evidence. For each meaningful change report the requirement, actual path changed, behavior before/after, tests, evidence, side effects checked, and remaining limitations. Keep reference requirement, implementation, evidence, and unknowns separate.

## 14. Stop conditions

Stop and surface the issue rather than guessing when authoritative sources disagree; a migration could silently change production meaning; a material business rule is absent; an AI model would make an unreviewed high-impact decision; authorization boundaries are unclear; or data recovery cannot be established before a risky change.

Do not solve uncertainty by inventing product behavior.

## 15. Required workflow and requirement coverage

Use the 22 workflow specifications in the Master Product Reference as business acceptance scenarios, not as forced technical architecture. For each applicable scenario, identify the actual current implementation path, prove expected state transitions, and test successful and failure cases.

P0 is a release gate. P1 is required for regular operating quality before broad scale where applicable. P2 must not be invented; only explicitly approved product decisions may introduce P2 scope.

## 16. Release gates

Do not declare completion before passing all applicable gates: discovery, requirement reconciliation, P0, data integrity/migrations, full operating cycle, security/isolation, field/offline reliability, AI safety/utility, performance/reliability, and release/rollback readiness.

## 17. Final proof standard

An independent reviewer must be able to start from a real-world event and follow it to the current state, decisions/actions, historical period result, carry-forward, and next-period opening state, while also proving authorization, source evidence, and failure handling.

## 18. Final operating principle

Build MIZAN so that a real event in a real water project becomes trustworthy information, changes the correct current state, triggers the right calculation/decision/action when needed, preserves evidence and history, and remains correct when the operating period closes and the next period begins.

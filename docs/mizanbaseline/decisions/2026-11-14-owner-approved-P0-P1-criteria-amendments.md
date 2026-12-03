# Owner Approval — Targeted P0/P1 Acceptance-Criteria Amendments

**Approval date:** 2026-11-14  
**Authority:** Explicit owner approval in the MIZAN AI project conversation.  
**Affected artefact:** `MIZAN_P0_P1_REQUIREMENT_TRACEABILITY_MATRIX_v0.2.md`.  
**Relationship:** Read together with `2026-11-14-owner-ratification-P0-P1-acceptance-criteria.md`, which records the initial ratification of all 37 criteria in matrix v0.1.

## 1. Approval event

After the initial ratification of matrix v0.1, the owner reviewed and explicitly approved the proposed targeted treatments to P0-21, P1-10, and P0-08. The approval authorized applying those exact treatments to the consolidated matrix v0.2. This supplement records that later approval; it does not rewrite the historical v0.1 ratification record.

## 2. Approved treatments

### P0-21 — consequential AI controls

Approved criterion:

> For each consequential AI use case, identify impact, evidence, autonomy level, and applicable human review point or alternative control; prove model confidence alone cannot authorize the consequential outcome, and retain evidence of the human decision or alternative control and its result.

Reason: preserve the Product Reference's source-level allowance for a human review point or an appropriate alternative control.

### P1-10 — operational and per-tenant cost observability

Approved criterion:

> Demonstrate operational measurements for freshness, sync success/failure, latency/error rates, recovery, and infrastructure, AI, and usage costs per tenant; prove an operator can identify stale or failed processing and the platform owner can distinguish internal platform cost from tenant charges under the approved commercial model. Do not infer or invent commercial rates or charge formulas.

Reason: explicitly cover per-tenant cost visibility and distinguish internal platform cost from tenant charges without inventing commercial rates or formulas.

### P0-08 — closed-period historical protection

Approved treatment: retain the criterion, expand its source anchors to include owner-approved clarification OC-04 dated 2026-11-13, and state that late-arriving and continuing-case rules remain open under DR-09 / OPEN-19.

## 3. Scope and exclusions

This approval:
- approves only the three targeted treatments above in the P0/P1 acceptance-evidence criteria;
- preserves the total catalogue at 22 P0 and 15 P1 rows (37 total);
- does not add P1-16 or any new numbered requirement;
- does not approve unresolved tariffs, formulas, thresholds, role permissions, alert deadlines/channels, indicator definitions, or other DR/OPEN details;
- does not certify implementation, execute tests, constitute independent human assurance, close G1, or authorize G2;
- does not authorize application/database/production changes, PR merge, release, or deployment.

## 4. Resulting documentary status

- Initial owner ratification: 37/37 criteria in matrix v0.1.
- Owner-approved targeted amendments: P0-21, P1-10, and P0-08.
- Current consolidated matrix: v0.2.
- Implementation assessments: 0/37.
- Acceptance tests executed under G1: 0.
- Independent human assurance: OPEN / NOT EVIDENCED.
- G1: OPEN / NOT PASSED.

This is a dated supplemental owner-approval record, not a numbered Decision Log entry and not D-013.

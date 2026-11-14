# MIZAN Reference Baseline — Start Here

**Purpose:** Canonical entry point for humans and agents working on MIZAN. This file is navigation only; it does not create or override product requirements.

## Required reading order

1. **Authority and conflict rules:** `MIZAN_REFERENCE_AUTHORITY_INDEX_v1.8.md`.
2. **G1 reference and requirements status:** `MIZAN_G1_REFERENCE_REQUIREMENTS_CLOSURE_PACK_v0.11.md`, `MIZAN_P0_P1_REQUIREMENT_TRACEABILITY_MATRIX_v0.2.md`, and `MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.9.md`, plus `MIZAN_G1_DR_OPEN_DISPOSITION_PROPOSAL_v0.1.md`, `decisions/2026-11-14-owner-approved-DR-OPEN-dispositions.md`, and `MIZAN_REFERENCE_PARITY_AUDIT_v1.2.md`, and `MIZAN_P0_P1_SECOND_PASS_SOURCE_ALIGNMENT_REVIEW_v0.2.md`, `MIZAN_P0_P1_REQUIREMENT_TRACEABILITY_MATRIX_v0.2.md`, `MIZAN_P0_P1_ACCEPTANCE_CRITERIA_SOURCE_REVIEW_v1.0.md`, and `decisions/2026-11-14-owner-ratification-P0-P1-acceptance-criteria.md`, `decisions/2026-11-14-owner-approved-P0-P1-criteria-amendments.md`, and `MIZAN_P0_P1_SECOND_PASS_SOURCE_ALIGNMENT_REVIEW_v0.2.md`. The 37 P0/P1 rows are source-mapped; initial owner ratification and the later owner-approved targeted amendments (P0-21, P1-10, P0-08) are recorded separately. The current matrix is v0.2. The assistant-led source-alignment review is not independent human assurance; independent human assurance remains open. DR/OPEN blocker/deferral classifications are owner-approved, while accountable-owner assignments and item-level evidence/decisions remain open. G1 remains OPEN / NOT PASSED.
3. **Dated owner clarifications:** `decisions/2026-11-13-owner-approved-product-clarifications.md` (supplemental record; not a numbered D-013 and not a replacement for the owner Decision Log DOCX).
4. **Owner-approved decisions:** `official-reference-extracts/MIZAN_Decision_Log_v0.2.extract.md` (D-001–D-012). The source is the owner-maintained `MIZAN_Decision_Log_v0.2_CORRECTED.docx` in the owner's Library. The v0.1 DOCX and extract remain preserved as historical records.
5. **Foundational product reference:** `official-reference-extracts/MIZAN_Master_Reference_v0.1.extract.md`. The owner-maintained DOCX remains the source.
6. **Detailed product specification:** `MIZAN_Master_Product_Reference_v1.0.docx` (source) and `MIZAN_Master_Product_Reference_v1.0.md` (repository mirror). See `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.1.md` and `MIZAN_REFERENCE_PARITY_AUDIT_v1.2.md` for the content comparison and its limits.
7. **Observed system state:** `official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.extract.md`, dated 2026-10-03 and historical. For a later but narrower production catalog snapshot, consult `../audits/production-baseline-2026-11-05.md`; it is not a full replacement baseline.
8. **Execution rules:** `MIZAN_Agent_Execution_Contract_v1.1.md`.
9. **Scoped technical documents:** architecture, security, governance, integration, and delivery documents apply only within their declared scope and the authority hierarchy.

## Canonical child-project operational roles

Every child water-project tenant must have exactly these four operational roles:

- `project_manager`
- `meter_reader`
- `collection_officer`
- `operations_maintenance`

Platform Administrator is a technical platform role. Central Governance is a separate oversight scope; neither is a fifth child-project operational role.

## Agent rules

- Read the authority index before interpreting conflicting sources.
- Do not use the withdrawn PR #122 branch or its files/proposals as reference material.
- Do not silently select a convenient source when documents differ.
- Do not claim extracted text is byte-identical to a DOCX source.
- Treat the Current System Baseline v0.1 as dated evidence, not current truth until re-verified.
- Treat code, database, deployment, logs, and tests as evidence of implementation, not authority to redefine the product.
- Record unresolved conflicts and do not implement an unauthorized product decision.
- This documentation baseline does not authorize code, database, production-data, deployment, merge, or release changes.


## Automation and end-user effort

- [Owner direction: Automation and End-User Effort](decisions/2026-11-14-owner-direction-automation-and-end-user-effort.md)
- [Automation and End-User Effort Crosswalk v1.0](MIZAN_AUTOMATION_AND_END_USER_EFFORT_CROSSWALK_v1.0.md)

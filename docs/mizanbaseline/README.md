# MIZAN Reference Baseline — Start Here

**Purpose:** Canonical navigation entry point for any human or AI agent working on MIZAN. This file is navigation only; it creates or overrides no product requirement.

## Mandatory reading sequence

1. **Reference authority and conflict rules:** `MIZAN_REFERENCE_AUTHORITY_INDEX_v1.1.md`.
2. **Owner-designated references:**
   - `official-reference-extracts/MIZAN_Master_Reference_v0.1.extract.md`
   - `MIZAN_Decision_Log_v0.2.md` (D-001–D-012; v0.1 remains preserved). A DOCX rendering of v0.2 is a separate deliverable and must not be confused with the owner Library original v0.1.
   - `official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.extract.md` (dated historical evidence, not current truth without re-verification)
   - Original owner-maintained DOCX files remain the source lineage; extracted text does not preserve all Word formatting.
3. **Supplementary detailed product reference:** `MIZAN_Master_Product_Reference_v1.0.docx`, then `MIZAN_Master_Product_Reference_v1.0.md`. Consult `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.0.md` and `MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md` for verified alignment and remaining limitations.
4. **Execution rules:** `MIZAN_Agent_Execution_Contract_v1.0.md`.
5. **Scoped architecture, governance, and implementation evidence:** only when relevant, applying the authority and conflict rules above.

## Current owner-approved role decision

Every child water-project tenant must have exactly these four operational roles:

- `project_manager`
- `meter_reader`
- `collection_officer`
- `operations_maintenance`

Platform Administrator is a technical platform role. Central Governance is a separate oversight scope. Neither is a fifth child-project operational role. This is a target decision; it does not prove current code or production provisioning conforms.

## Mandatory agent rules

- Do not invent product features, business rules, roles, workflows, technical objects, or acceptance criteria.
- Do not silently select a convenient source when authoritative documents differ.
- Treat the Current System Baseline as dated evidence, not current truth until re-verified.
- Treat code, database, deployment, logs, and tests as evidence of implementation, not authority to redefine the target product.
- Do not claim extracted text is identical to its DOCX source or that the DOCX/Markdown pair has complete semantic parity unless the crosswalk proves the specific scope.
- Record ambiguity as **UNRESOLVED / OWNER DECISION REQUIRED**; stop only the affected decision or implementation.
- The Agent Execution Contract governs discovery and execution. It does not authorize an agent to change product meaning.
- This reference package does not authorize code, database, production-data, merge-to-main, or deployment changes by itself.

## Master Prompt V2 outline

`MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` is an outline, not a verified completed prompt. Do not fill future placeholders or treat the outline as an additional product authority. The Agent Execution Contract is the available execution procedure. Any separate completed Master Prompt V2 remains **NOT VERIFIED** unless its exact source is located.

## Versioning and package rule

- Keep prior versions; do not overwrite source history silently.
- When a source changes, update its repository mirror, crosswalk/parity status, this navigation file, and the agent package together.
- The package's `START_HERE.md` is generated from this file and is a navigation copy, not an independent authority.

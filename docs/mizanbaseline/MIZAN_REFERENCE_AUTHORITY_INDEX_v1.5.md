# MIZAN AI — Reference Authority Index v1.5

**Status:** Consolidated documentation-control index. It creates no product requirements, changes no product behavior, and authorizes no system changes.  
**Date:** 2026-11-07  
**Repository:** `m86781653-crypto/mizanafter`

## Authority by scope

| Subject | Governing source | Binding interpretation |
|---|---|---|
| New or changed product decisions | Owner-approved Decision Log and explicit newer owner decisions | A newer decision supersedes an earlier one only when it explicitly identifies what it supersedes. Preserve history. |
| Product identity, outcomes, boundaries | `MIZAN_Master_Reference_v0.1.docx` | Primary owner-designated product reference. Use its clean extract only as a reading aid. |
| Detailed behavior, workflows, requirements, acceptance | `MIZAN_Master_Product_Reference_v1.0.docx` | Supplementary detailed reference, subordinate to the Master Reference and explicit owner decisions. |
| Product Reference Markdown derivative | Repository Markdown plus source-parity supplement | Engineering reading derivative, not independent authority. Product Crosswalk v1.1 verifies content-level parity with documented normalizations. |
| Current-system observations | `MIZAN_Current_System_Baseline_v0.1.docx` | Historical snapshot only; re-verify before treating as current. Use clean extract as a reading aid. |
| Decision history | Owner `MIZAN_Decision_Log_v0.1.docx`; repository successor v0.2 | Preserve v0.1. v0.2 transcribes D-001–D-011 and adds owner-approved D-012; it is not proof of implementation conformance. |
| Agent execution procedure | `MIZAN_Agent_Execution_Contract_v1.1.md` | Governs agent process, not product meaning. v1.1 updates the authority-index pointer; v1.0 remains preserved. |
| Navigation | README / START_HERE | Navigation only; no requirement authority. |
| Implementation state | Code, database, migrations, tests, deployments, logs | Evidence of what exists; never silently redefines the target product. |

## Source set and derivative mapping

The owner-designated DOCX source set comprises Master Reference v0.1, Current System Baseline v0.1, Decision Log v0.1, and Product Reference v1.0. Three clean text mirrors are provided as repository reading aids. Full source/derivative mapping is recorded in `MIZAN_REFERENCE_SET_CROSSWALK_v1.0.md` and `MIZAN_REFERENCE_SET_AUDIT_v1.0.md`.

## Decision Log lineage

Owner-maintained Decision Log v0.1 records D-001–D-011 and remains preserved. Repository successor v0.2 carries those decisions plus owner-approved D-012 dated 2026-10-15: exactly four operational roles per child water-project tenant — `project_manager`, `meter_reader`, `collection_officer`, `operations_maintenance`. Platform Administrator is technical; Central Governance is a separate oversight scope. Neither is a fifth child-project operational role. The generated v0.2 DOCX cover label is corrected to v0.2. D-012 does not prove implementation conformance.

## Product Reference parity

Content-level DOCX/Markdown parity is VERIFIED WITH DOCUMENTED REPRESENTATION NORMALIZATIONS. See Product Reference Crosswalk v1.1, Source Parity Supplement v1.0, and Parity Audit v1.1. This does not certify live implementation conformance or pixel-level identity of Word and Markdown.

## Master Prompt V2

Only `MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` was located. A separate completed Master Prompt V2 remains NOT VERIFIED. The Agent Execution Contract is distinct; no claim is made that it formally supersedes an unseen prompt.

## Conflict and change boundary

Never resolve a substantive conflict by convenience or timestamp. Identify the statements, impact, and evidence. If authority does not resolve it, classify **UNRESOLVED — OWNER DECISION REQUIRED**. No documentation change authorizes application, schema, production-data, grants, migration-history, merge-to-main, or deployment changes. PR #122 requires explicit owner permission before merge.

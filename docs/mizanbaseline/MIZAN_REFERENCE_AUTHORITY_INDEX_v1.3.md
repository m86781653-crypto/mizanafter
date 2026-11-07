# MIZAN AI — Reference Authority Index v1.3

**Status:** Consolidated documentation-control index. It creates no product requirements, changes no product behavior, and authorizes no system changes.  
**Date:** 2026-11-07  
**Repository:** `m86781653-crypto/mizanafter`

## Authority by scope

| Subject | Governing source | Binding interpretation |
|---|---|---|
| New or changed product decisions | Owner-approved Decision Log and explicit newer owner decisions | A newer decision supersedes an earlier one only when it explicitly identifies what it supersedes. Preserve history. |
| Product identity, outcomes, boundaries | `MIZAN_Master_Reference_v0.1.docx` | Primary owner-designated product reference. Clean repository extract is a reading aid, not a replacement for the DOCX. |
| Detailed behavior, workflows, requirements, acceptance | `MIZAN_Master_Product_Reference_v1.0.docx` | Supplementary detailed reference, subordinate to the Master Reference and explicit owner decisions. |
| Product Reference Markdown derivative | `MIZAN_Master_Product_Reference_v1.0.md` plus source-parity supplement | Engineering reading derivative, not independent authority. Crosswalk v1.1 records verified content coverage and intentional normalizations. |
| Current-system observations | `MIZAN_Current_System_Baseline_v0.1.docx` | Historical snapshot only; re-verify before treating as current. Clean repository extract is a reading aid. |
| Decision history | Owner `MIZAN_Decision_Log_v0.1.docx`; repository successor `MIZAN_Decision_Log_v0.2.md` and generated v0.2 DOCX | Preserve v0.1. v0.2 transcribes D-001–D-011 and adds owner-approved D-012; it is not proof of implementation conformance. |
| Agent execution procedure | `MIZAN_Agent_Execution_Contract_v1.0.md` | Governs agent process, not product meaning. |
| Navigation | README / START_HERE | Navigation only; no requirement authority. |
| Implementation state | Code, database, migrations, tests, deployments, logs | Evidence of what exists; never silently redefines the target product. |

## Decision Log lineage

Owner-maintained Decision Log v0.1 records D-001–D-011 and remains preserved. Repository successor v0.2 carries those decisions plus owner-approved D-012 dated 2026-10-15: exactly four operational roles per child water-project tenant — `project_manager`, `meter_reader`, `collection_officer`, `operations_maintenance`. Platform Administrator is technical; Central Governance is a separate oversight scope. Neither is a fifth child-project operational role. D-012 does not prove implementation conformance. The generated v0.2 DOCX must show version v0.2 on its cover.

## Owner source documents and clean repository extracts

Owner-designated DOCX sources:
- `MIZAN_Master_Reference_v0.1.docx`
- `MIZAN_Current_System_Baseline_v0.1.docx`
- `MIZAN_Decision_Log_v0.1.docx`
- `MIZAN_Master_Product_Reference_v1.0.docx`

For repository reading, use the `*.clean-extract.md` files under `official-reference-extracts/`. They are generated directly from Word paragraph/table text and preserve the source content more cleanly than the earlier extraction mirrors. They remain derivatives, not original DOCX binaries; Word layout and pagination remain source-specific.

## Required reading sequence

1. This index and conflict rules.
2. Owner-designated Master Reference, latest available Decision Log, Product Reference DOCX, and dated Current System Baseline. Use clean extracts as reading aids.
3. Explicit newer owner decisions not yet incorporated into a versioned Decision Log.
4. Product Reference Markdown derivative, source-parity supplement, Crosswalk v1.1, and Parity Audit v1.1.
5. Agent Execution Contract.
6. Relevant architecture, governance, and implementation evidence.

## Conflict and uncertainty

- Never resolve substantive conflicts by choosing the easiest file or newest timestamp.
- Identify exact statements, affected behavior, and evidence.
- If authority does not resolve it, classify **UNRESOLVED — OWNER DECISION REQUIRED** and pause only the affected decision/work.
- Keep target requirements separate from dated observations and implementation evidence.
- A format correction may not change product meaning.
- No documentation change authorizes application, schema, production-data, grants, migration-history, merge-to-main, or deployment changes.

## Master Prompt V2

Only `MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` was located in the reviewed set. A separate completed Master Prompt V2 remains NOT VERIFIED. The Agent Execution Contract is distinct; no claim is made that it is identical to or formally supersedes an unseen prompt.

## Product Reference parity

Content-level DOCX/Markdown parity is **VERIFIED WITH DOCUMENTED REPRESENTATION NORMALIZATIONS**. See Crosswalk v1.1, Source Parity Supplement v1.0, and Parity Audit v1.1. This does not certify live application/database/security/test/deployment conformance or visual identity of Word and Markdown.

## Change boundary

This index does not define new product behavior, technical architecture, database schema, or implementation tasks. Any future product behavior change requires an explicit owner decision recorded in the Decision Log.

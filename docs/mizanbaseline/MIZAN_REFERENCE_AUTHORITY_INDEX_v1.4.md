# MIZAN AI — Reference Authority Index v1.4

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
| Agent execution procedure | `MIZAN_Agent_Execution_Contract_v1.0.md` | Governs agent process, not product meaning. |
| Navigation | README / START_HERE | Navigation only; no requirement authority. |
| Implementation state | Code, database, migrations, tests, deployments, logs | Evidence of what exists; never silently redefines the target product. |

## Source set and repository derivatives

The owner-designated DOCX source set comprises Master Reference v0.1, Current System Baseline v0.1, Decision Log v0.1, and Product Reference v1.0. The three first source files have clean text mirrors generated from source paragraph/table content under `official-reference-extracts/`; these are reading aids, not replacements for the DOCX files.

The full reference-source inventory and derivative mapping is recorded in:
- `MIZAN_REFERENCE_SET_CROSSWALK_v1.0.md`
- `MIZAN_REFERENCE_SET_AUDIT_v1.0.md`

The Product Reference DOCX/Markdown content-level parity and intentional normalizations are recorded in:
- `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.1.md`
- `MIZAN_PRODUCT_REFERENCE_SOURCE_PARITY_SUPPLEMENT_v1.0.md`
- `MIZAN_REFERENCE_PARITY_AUDIT_v1.1.md`

## Decision Log lineage

Owner-maintained Decision Log v0.1 records D-001–D-011 and remains preserved. Repository successor v0.2 carries those decisions plus owner-approved D-012 dated 2026-10-15: exactly four operational roles per child water-project tenant — `project_manager`, `meter_reader`, `collection_officer`, `operations_maintenance`. Platform Administrator is technical; Central Governance is a separate oversight scope. Neither is a fifth child-project operational role. The generated v0.2 DOCX cover label is corrected to v0.2. D-012 does not prove implementation conformance.

## Required reading sequence

1. This index and conflict rules.
2. Owner-designated Master Reference, latest available Decision Log, Product Reference DOCX, and dated Current System Baseline.
3. Explicit newer owner decisions not yet incorporated into a versioned Decision Log.
4. Clean source mirrors as reading aids; Product Reference Markdown derivative, source-parity supplement, crosswalks, and audits.
5. Agent Execution Contract.
6. Relevant architecture, governance, and implementation evidence.

## Conflict and uncertainty

- Never resolve a substantive conflict by choosing the easiest file or newest timestamp.
- Identify exact statements, affected behavior, and evidence.
- If authority does not resolve it, classify **UNRESOLVED — OWNER DECISION REQUIRED** and pause only the affected decision/work.
- Keep target requirements separate from dated observations and implementation evidence.
- A format correction may not change product meaning.
- No documentation change authorizes application, schema, production-data, grants, migration-history, merge-to-main, or deployment changes.

## Master Prompt V2

Only `MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` was located in the reviewed set. A separate completed Master Prompt V2 remains NOT VERIFIED. The Agent Execution Contract is distinct; no claim is made that it is identical to or formally supersedes an unseen prompt.

## Implementation boundary

Reference consolidation does not certify live application, database, RLS, storage, test, or deployment conformance. That is a separate engineering verification program. PR #122 remains owner-controlled and must not be merged without explicit permission.

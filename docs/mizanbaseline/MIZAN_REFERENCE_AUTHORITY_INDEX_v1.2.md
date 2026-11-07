# MIZAN AI — Reference Authority Index v1.2

**Status:** Consolidated documentation-control index. This index does not create product requirements, change product behavior, or authorize system changes.  
**Date:** 2026-11-07  
**Repository:** `m86781653-crypto/mizanafter`

## Purpose

This index identifies which existing source governs each subject, how derivatives are treated, and what to do when evidence or references disagree. Authority is scoped by subject; the reading sequence is not a single linear ranking.

## Authority by scope

| Subject / scope | Governing reference | Binding interpretation |
|---|---|---|
| New or changed product decisions | Owner-approved Decision Log, including explicit newer owner decisions | A newer decision supersedes an earlier one only when it explicitly identifies what it supersedes. Preserve earlier decisions and history. |
| Product identity, intended outcomes, and boundaries | `MIZAN_Master_Reference_v0.1.docx` | Primary owner-designated reference for the target product. Its repository text extract is a reading aid, not a replacement for the DOCX source. |
| Detailed product behavior, workflows, requirements, and acceptance outcomes | `MIZAN_Master_Product_Reference_v1.0.docx` | Supplementary detailed product reference. It is subordinate to the owner-designated Master Reference and explicit owner decisions; it must not silently redefine them. |
| Repository-readable derivative of detailed product reference | `MIZAN_Master_Product_Reference_v1.0.md` plus `MIZAN_PRODUCT_REFERENCE_SOURCE_PARITY_SUPPLEMENT_v1.0.md` | Engineering-readable derivative and source-parity notes. The DOCX remains the owner source. Crosswalk v1.1 records verified content coverage and intentional format normalization. |
| Dated observed system state | `MIZAN_Current_System_Baseline_v0.1.docx` | Historical snapshot only. It is not proof of current state without re-verification and does not define future product behavior. |
| Agent discovery, implementation, testing, evidence, and release procedure | `MIZAN_Agent_Execution_Contract_v1.0.md` | Governs how an agent works. It does not independently redefine product behavior or supersede owner product decisions. |
| Navigation and reading order | `README.md` in this directory | Navigation only. It creates or overrides no product requirement. A package `START_HERE.md` is a generated copy, not a separate authority. |
| Code, database, migrations, deployments, logs, and tests | Actual repository/system evidence | Evidence of what exists or has been verified; never silently substitutes for the target product definition. |

## Decision Log version lineage

- Owner-maintained `MIZAN_Decision_Log_v0.1.docx` records D-001 through D-011 and remains preserved.
- D-012 is the explicit owner-approved decision dated 2026-10-15 requiring exactly four operational roles per child water-project tenant: `project_manager`, `meter_reader`, `collection_officer`, and `operations_maintenance`.
- A versioned v0.2 successor has been prepared as a transcription of v0.1 plus D-012. The v0.1 source is not overwritten. The v0.2 Markdown mirror is in this repository; the v0.2 DOCX is a separate generated artifact and must be stored with the owner reference set before it is treated as the canonical DOCX copy.
- Platform Administrator is a technical platform role; Central Governance is a separate oversight scope. Neither is a fifth child-project operational role.
- D-012 defines target product/authorization acceptance criteria. It does not prove current code, database constraints, RLS/RPCs, UI visibility, or production provisioning conform.

## Official source files and repository extracts

The owner-designated source DOCX files are:
- `MIZAN_Master_Reference_v0.1.docx`
- `MIZAN_Current_System_Baseline_v0.1.docx`
- `MIZAN_Decision_Log_v0.1.docx` (historical v0.1; see the separately versioned v0.2 successor)
- `MIZAN_Master_Product_Reference_v1.0.docx`

Repository extracts are available under `official-reference-extracts/`. They are text extractions, not byte-identical copies; Word layout and table formatting may not be preserved. When exact wording, table structure, or RTL/LTR rendering matters, inspect the source DOCX. Product Reference content-level parity with its Markdown derivative is recorded in Crosswalk v1.1; this does not certify implementation conformance.

## Required reading sequence

1. This index and the conflict rules.
2. Owner-designated source references: Master Reference, latest available Decision Log version, Product Reference, and dated Current System Baseline. Treat extracts as reading aids.
3. Explicit newer owner decisions not yet incorporated into a versioned Decision Log.
4. Product Reference Markdown derivative, its source-parity supplement, Crosswalk v1.1, and Parity Audit v1.1.
5. Agent Execution Contract.
6. Scoped architecture, governance, and implementation evidence only when relevant.

## Conflict and uncertainty handling

- Do not resolve substantive product conflicts by choosing the easiest file to edit or the newest timestamp.
- Identify the exact conflicting statements, affected behavior, and evidence.
- If the authority rules do not resolve a substantive conflict, classify it **UNRESOLVED — OWNER DECISION REQUIRED** and pause only the affected decision or implementation.
- Keep target requirements separate from dated observations and current implementation evidence.
- A transcription or format-alignment correction may not change product meaning.
- No documentation change authorizes application-code, schema, production-data, grants, migration-history, merge-to-main, or deployment changes.
- Report claims with their evidence; do not infer implementation conformance from document consistency.

## Master Prompt V2 outline status

`MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` is an outline, not a verified completed execution prompt. Do not fill its future technical placeholders or treat the outline as an additional product authority. The separately versioned Agent Execution Contract is the available execution procedure. The existence, contents, and status of any separate completed Master Prompt V2 remain **NOT VERIFIED**; do not claim it was located or formally superseded.

## Product Reference parity status

Product Reference DOCX/Markdown content-level parity is **VERIFIED WITH DOCUMENTED REPRESENTATION NORMALIZATIONS**. See:
- `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.1.md`
- `MIZAN_PRODUCT_REFERENCE_SOURCE_PARITY_SUPPLEMENT_v1.0.md`
- `MIZAN_REFERENCE_PARITY_AUDIT_v1.1.md`

This result is not evidence that the live application, database, security controls, tests, or deployment conform to the target product.

## Change boundary

This is a documentation-control index. It does not define new product behavior, technical architecture, database schema, or implementation tasks. Any future change to product behavior requires an explicit owner decision recorded in the Decision Log.

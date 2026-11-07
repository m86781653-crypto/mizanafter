# MIZAN Reference Set Crosswalk v1.0

**Date:** 2026-11-07  
**Scope:** Owner-designated reference sources, repository reading derivatives, decision-log lineage, and agent execution instructions.  
**Status:** CONTENT COVERAGE VERIFIED; SOURCE AUTHORITY AND LIMITS DOCUMENTED.

## 1. Owner source inventory and clean mirrors

| Owner source | Source structure inspected | Repository reading derivative | Verification |
|---|---|---|---|
| `MIZAN_Master_Reference_v0.1.docx` | 78 paragraphs; 1 table with 8 capability rows | `official-reference-extracts/MIZAN_Master_Reference_v0.1.clean-extract.md` | Every non-empty source paragraph and table-cell text appears in the clean mirror; zero missing items in the programmatic coverage check |
| `MIZAN_Current_System_Baseline_v0.1.docx` | 33 paragraphs; 2 tables | `official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.clean-extract.md` | Every non-empty source paragraph and table-cell text appears in the clean mirror; zero missing items in the programmatic coverage check |
| `MIZAN_Decision_Log_v0.1.docx` | 10 paragraphs; 1 table with D-001–D-011 | `official-reference-extracts/MIZAN_Decision_Log_v0.1.clean-extract.md` | Every non-empty source paragraph and table-cell text appears in the clean mirror; zero missing items in the programmatic coverage check |

The earlier `*.extract.md` mirrors are preserved as historical artifacts. The `*.clean-extract.md` versions were generated from DOCX paragraph and table text and are the preferred repository reading copies. They do not reproduce Word pagination, page geometry, or exact visual layout. The original DOCX remains the source.

## 2. Detailed Product Reference

| Source | Derivative / control record | Result |
|---|---|---|
| `MIZAN_Master_Product_Reference_v1.0.docx` | `MIZAN_Master_Product_Reference_v1.0.md` | Content-level semantic parity verified with documented representation normalizations |
| Same | `MIZAN_PRODUCT_REFERENCE_SOURCE_PARITY_SUPPLEMENT_v1.0.md` | Preserves cover principle, global-reference rationale, implementation boundary, and transformations |
| Same | `MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.1.md` | Maps all 19 sections, 39 tables, 22 workflows, 37 P0/P1 IDs, gates, and references |
| Same | `MIZAN_REFERENCE_PARITY_AUDIT_v1.1.md` | Records verification evidence and explicit non-equivalence boundaries |

See Product Reference Crosswalk v1.1 for the detailed table inventory and all representation differences.

## 3. Decision Log lineage

- Owner-maintained v0.1 DOCX contains D-001–D-011 and remains unchanged.
- Repository v0.2 Markdown preserves D-001–D-011 and adds owner-approved D-012 dated 2026-10-15.
- Generated v0.2 DOCX contains the same D-001–D-012 table. Its cover version label is verified as `v0.2` (not v0.1). The DOCX includes a version note distinguishing the successor from the original v0.1.
- The v0.2 Markdown has one table header and D-001–D-012; no duplicate header row remains in the repository copy.
- D-012 specifies exactly four operational roles per child water-project tenant: `project_manager`, `meter_reader`, `collection_officer`, and `operations_maintenance`. Platform Administrator and Central Governance are not additional child-project operational roles.
- The v0.2 successor is a repository/generated artifact. It does not mean the owner Library v0.1 file was overwritten or that the application conforms.

## 4. Execution procedure and prompt status

- `MIZAN_Agent_Execution_Contract_v1.1.md` is the current distinct agent execution-procedure document; v1.0 remains preserved as its historical predecessor. The contract does not redefine product meaning.
- `MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` is an outline. A separate completed Master Prompt V2 was not located in the inspected source set. Do not fill the outline's future placeholders or claim that the Agent Execution Contract is the same artifact or formally supersedes an unseen prompt.
- `README.md`, package `START_HERE.md`, and the Authority Index are navigation/governance aids, not independent product requirements.

## 5. Source and derivative rules

1. Owner-designated DOCX files remain source lineage.
2. Clean extracts are repository reading aids; do not describe them as byte-identical DOCX files.
3. The Product Reference Markdown is a derivative; its content-level parity scope and intentional normalizations are stated in Crosswalk v1.1.
4. Decision Log v0.2 is a versioned successor; never overwrite v0.1.
5. Current System Baseline is historical evidence as of its source date, not proof of current production state.
6. Code, database, migrations, tests, and deployments prove implementation state only; they do not silently change product requirements.

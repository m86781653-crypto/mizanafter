# MIZAN AI — Reference Authority Index v1.8

**Status:** Owner-approved reference structure accepted 2026-11-08, with dated owner-clarification supplement recorded 2026-11-13 and DR/OPEN disposition classification approved 2026-11-14.  
**Scope:** Documentation authority, interpretation, source precedence, and conflict handling.  
**Repository:** `m86781653-crypto/mizanafter`  
**This index does not:** certify implementation conformance or authorize code, database, production-data, deployment, merge, or release actions.

## 1. Purpose

This index establishes one coherent reference set for MIZAN. It preserves the distinction between product intent, explicit owner decisions, detailed product requirements, observed system state, and agent execution rules. It is a navigation and interpretation authority; it does not replace the source documents themselves.

## 2. Authority model

Apply these rules together rather than treating every document as interchangeable:

1. **Explicit owner-approved decisions** control the specific subject they address. A newer decision supersedes an earlier one only to the extent it explicitly identifies what it changes or replaces. Current numbered record: `official-reference-extracts/MIZAN_Decision_Log_v0.2.extract.md`, sourced from owner-maintained `MIZAN_Decision_Log_v0.2_CORRECTED.docx`. Preserve v0.1 as historical. The dated 2026-11-13 supplement `decisions/2026-11-13-owner-approved-product-clarifications.md` records additional owner-approved clarifications for its stated scope; it is not numbered D-013, does not silently amend v0.2, and must be formally incorporated only through a separately versioned owner Decision Log source. The 2026-11-14 supplement `decisions/2026-11-14-owner-approved-DR-OPEN-dispositions.md` approves the DR/OPEN G1 blocker/deferral classification only; it does not resolve item-level evidence gaps, assign owners, close G1, or authorize G2.
2. **Master Reference v0.1** defines foundational product intent, boundaries, and owner-level target model: `official-reference-extracts/MIZAN_Master_Reference_v0.1.extract.md`. The owner-maintained DOCX remains the original source.
3. **Master Product Reference v1.0** provides detailed operational/product specification, including 22 workflows, the P0/P1 requirements catalog, quality gates, and global/Yemen reference mapping. Its owner DOCX is the source; `MIZAN_Master_Product_Reference_v1.0.md` is the repository mirror. It must remain consistent with the Master Reference and explicit owner decisions.
4. **Current System Baseline v0.1** records dated system state as of 2026-10-03: `official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.extract.md`. It is historical evidence, not a current-state assertion. The separately dated production catalog snapshot `docs/audits/production-baseline-2026-11-05.md` is a later, scoped technical observation, not a replacement for the full System Baseline.
5. **Agent Execution Contract v1.1** governs how an agent discovers, reconciles, implements, tests, documents, and prepares release: `MIZAN_Agent_Execution_Contract_v1.1.md`. It is subordinate to product intent and decisions; it does not invent or supersede product requirements.
6. **Scoped architecture, governance, security, integration, and production-delivery documents** apply only within their stated scope and only when consistent with items 1–5.
7. **Code, database schema/catalog, deployments, logs, and tests** are evidence of what exists or has been verified. They do not silently redefine target product behavior.

If owner-level sources conflict and the explicit decision history does not resolve the conflict, pause the affected decision and request owner clarification. Do not silently resolve substantive product conflicts by choosing the newest filename or easiest-to-edit copy.

## 3. Canonical reference set

| Layer | Canonical document | Purpose | Status |
|---|---|---|---|
| Entry point | `README.md` | Navigation and required reading order | Current |
| Owner decisions | Decision Log v0.2 + dated 2026-11-13 supplement | D-001–D-012 plus scoped supplemental owner clarifications | v0.2 remains current numbered record; supplement is separately dated and non-numbered |
| Foundational product | Master Reference v0.1 | Product purpose, boundaries, target model | Owner source; extract mirror |
| Detailed product | Master Product Reference v1.0 | 15 foundations, 22 workflows, P0/P1, gates 0–7 | Owner DOCX + synchronized Markdown mirror |
| Observed system | Current System Baseline v0.1 | Dated system-state evidence | Historical |
| Execution | Agent Execution Contract v1.1 | Safe execution and proof discipline | Current repository contract |
| G1 gate evidence | `MIZAN_G1_REFERENCE_REQUIREMENTS_CLOSURE_PACK_v0.13.md` + `MIZAN_P0_P1_REQUIREMENT_TRACEABILITY_MATRIX_v0.2.md` + `MIZAN_P0_P1_SECOND_PASS_SOURCE_ALIGNMENT_REVIEW_v0.2.md` + 2026-11-14 owner approval supplements + `MIZAN_G1_DR_OPEN_DISPOSITION_PROPOSAL_v0.1.md` + `MIZAN_REFERENCE_PARITY_AUDIT_v1.3.md` + `MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v2.1.md` | Reference/requirement status, owner-ratified P0/P1 criteria, assistant-led second-pass source alignment, approved DR/OPEN classification, documented parity limitation, unresolved accountability/evidence, and gate decision | Current G1 evidence; OPEN / NOT PASSED |
| Technical evidence | Dated audits/baselines | Scoped observations and evidence | Time-bounded |

The three owner-designated foundational references remain the Master Reference, Current System Baseline, and Decision Log. The Master Product Reference and Agent Execution Contract are complementary detailed/operational instruments, not replacements for those three.

## 4. Decision Log and four operational roles

Decision Log v0.2 preserves D-001 through D-011 and adds D-012. Each child water-project tenant must have exactly these four operational roles:
- `project_manager` — مدير المشروع
- `meter_reader` — قارئ العدادات
- `collection_officer` — المحصل
- `operations_maintenance` — مسؤول التشغيل والصيانة

Platform Administrator is a technical platform role, not a fifth child-project operational role. Central Governance is a separate oversight scope, not an additional child-project operational role. D-012 defines target acceptance criteria; it does not prove current application or production permissions implement them.

## 5. Execution prompt identity

The inspected Library contains `MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx`, whose content explicitly says its sections will be developed in a later final version. It is an outline, not a completed execution prompt. No completed owner-approved Master Execution Prompt v2.0 was verified in the inspected Library/package/repository sources.

Under the owner-approved reference structure accepted on 2026-11-08, the canonical repository execution instrument is `MIZAN_Agent_Execution_Contract_v1.1.md`. This designation does not rename the outline, claim it is complete, or claim Contract v1.1 is the missing v2.0 prompt.

## 6. Mirror and source rules

- Original owner DOCX files remain source documents in the owner's Library.
- Repository extracts/mirrors are readable derivatives, not byte-identical DOCX copies.
- The v0.1 Decision Log extract remains historical. The current decision mirror is v0.2.
- Product Reference DOCX/Markdown content parity was checked for 15 foundations, 22 workflows, 37 P0/P1 requirements, P2 policy, eight quality gates, nine-domain standards/context mapping, and section 19 governance rules. The Markdown mirror includes the restored standards/context table and full section 19 rules.
- Formatting, pagination, and visual RTL/LTR rendering are not claimed to be identical. The owner DOCX remains the source if a later discrepancy is found.
- Any future source change requires a new mirror comparison and updated crosswalk/audit record.

## 7. Conflict handling and change control

- Record the exact documents, versions, sections, and statements that conflict.
- Classify differences as extraction/formatting, editorial, clarification, substantive requirement change, or unresolved owner decision.
- Preserve prior decisions and source versions. Do not silently overwrite history.
- A substantive product change requires an explicit owner decision recorded in the Decision Log or a dated owner-approved supplement pending formal incorporation into a versioned Decision Log source.
- A technical implementation choice that does not change product behavior belongs in engineering documentation, not in a silent product-reference rewrite.
- If an absent reference could materially change the affected work, pause and record the gap.
- Documentation-only alignment does not authorize implementation, production, deployment, or merge actions.

## 8. Verification and evidence boundaries

The crosswalk and parity audit document source/mirror comparisons. They do not prove that application code, database schema, authorization, production data, deployment, or operations conform to target requirements.

For implementation claims, use VERIFIED, PARTIAL, MISSING, CONTRADICTORY, or CANNOT BE VERIFIED YET. Never infer implementation from a requirement's presence in documentation.

## 9. Historical documents

- Decision Log v0.1 and its extract remain preserved as historical records.
- The separate D-012 addendum remains as provenance; the current decision record is v0.2.
- Agent Execution Contract v1.0 remains preserved as the prior repository contract.
- Authority Index, crosswalk, parity audit, and closure register v1.0 remain historical audit artifacts.
- The closed and withdrawn PR #122 branch is invalid and is not a source for this reference set. Do not use its files or proposals.

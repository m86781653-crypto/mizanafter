# MIZAN Product Reference v1.0 — Source Parity Supplement

**Purpose:** Preserve the small set of source-document statements and editorial transformations that must be read alongside `MIZAN_Master_Product_Reference_v1.0.md`. This file is a documentation-control supplement only. It creates no new product requirement and does not modify the owner DOCX.

## 1. Source-cover statements retained for traceability

The owner DOCX cover identifies:
- Product: MIZAN AI.
- Descriptor: the main reference for product, operations, intelligence, governance, and execution.
- Version: Master Product Reference v1.0.
- Source-date boundary: guidance current through 3 October 2026.
- Product-reference status: product/business reference; it does not prescribe a specific technical architecture; the build agent must discover the current implementation before changing it.
- Central principle: الواقع → الحدث → الدليل → البيانات → التحقق → النتيجة → الحالة → القرار/الإجراء → الأثر → التاريخ/الفترة → الاستمرارية.

The Markdown derivative's current header intentionally narrows its authority to a supplementary detailed reference, subordinate to the owner-designated Master Reference and explicit owner decisions. This is a governance correction, not a change to the product behavior described by the DOCX. The source-date boundary is retained in the Markdown reference basis.

## 2. Global-reference rationale retained

The owner DOCX explains why the reference uses multiple standards families: MIZAN combines small/rural water services, field operations, operational and financial data, AI, and multi-level authorization; no single standard covers all these dimensions. The nine-domain table is reproduced in the Markdown derivative at the beginning of the document. The rationale is recorded here to retain the source explanation alongside that relocated table.

## 3. Workflow-library completion rule

The owner DOCX repeats the same two-cell rule in its first 15 workflow tables:

- Test of completion: evidence.
- Rule: behavior must have evidence that can be revisited; merely describing it as “working” is insufficient.

The Markdown derivative normalizes these 15 identical repetitions into one general acceptance rule in section 14. This is a deliberate deduplication: all 22 workflow-specific purpose, start, input, required behavior, output, and acceptance-criterion fields remain represented individually in section 16. No unique workflow-specific acceptance criterion is replaced by the general rule.

## 4. Source implementation note retained

The owner DOCX closes its implementation method with this instruction in substance: the reference defines the required behavior; the build agent discovers the current implementation, selects a safe implementation method, makes changes, and tests the complete chain; the reference must not be converted directly into a list of screens, tables, or functions.

The Markdown derivative expresses the same boundary in its header, sections 4 and 15, and the separate Agent Execution Contract. This supplement records the source wording's role as a boundary statement rather than a new implementation requirement.

## 5. Verified structural inventory

The owner Product Reference DOCX was inspected as a Word document, not inferred from its filename:
- 414 paragraphs and 39 tables.
- 19 numbered top-level sections.
- 15 repeated evidence-rule tables.
- One 9-domain global standards/Yemen-context table.
- 22 workflow specification tables, each with six fields: purpose, start, inputs, required behavior, outputs, acceptance criterion.
- One quality-gate table with gates 0–7.
- P0-01–P0-22, P1-01–P1-15, and the P2 policy.
- 29 numbered reference sources.

The repository Markdown derivative contains corresponding sections 1–19, all 22 workflow specifications and their six fields, the nine-domain table, the P0/P1/P2 catalog, quality gates 0–7, and sources 1–29. The 15 repeated evidence rules are represented once as described above.

## 6. Format and order differences

The following are intentional representation differences, not unresolved product-behavior conflicts:
1. The nine-domain global-reference table is placed near the beginning of Markdown for discoverability; in the owner DOCX it appears after the core product sections.
2. Word workflow tables are represented as Markdown headings and labeled fields.
3. The 15 identical evidence-rule tables are normalized into one shared rule.
4. Markdown adds repository status/scope metadata to clarify its subordinate authority and relationship to the Agent Execution Contract.
5. Word page layout, table geometry, and mixed RTL/LTR visual line wrapping are not expected to be pixel-identical in Markdown. The Arabic/Latin tokens and requirement IDs must remain textually intact.

## 7. Non-equivalence boundary

This supplement does not certify:
- that the current application, database, security policies, tests, or production deployment implement these requirements;
- that any unseen or separate Master Prompt V2 has been located or superseded;
- that an exact visual reproduction of Word pagination or table layout is possible or required.

The owner DOCX remains the source file. The Markdown file plus this supplement is the repository reading derivative. Any product meaning conflict must be escalated to the owner and recorded as a decision; it must not be silently resolved by editing the derivative.

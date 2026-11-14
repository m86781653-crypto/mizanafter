# MIZAN Reference Parity Audit v1.3

**Audit date:** 2026-11-14  
**Supersedes:** v1.2 for the current Decision Log v0.2 source/mirror comparison; v1.2 remains historical.  
**Scope:** Controlled source-to-mirror content comparison for the corrected Decision Log v0.2, retaining all earlier reference-set and Product Reference findings.  
**Status:** Decision Log v0.2 content-level comparison repeated against the correct repository mirror. The owner accepted this content-level parity standard on 2026-11-14, expressly acknowledging that exact DOCX binary, Word layout, and visual/RTL parity are not claimed. G1-03 is closed within this limited scope.

## 1. Canonical source and correct repository mirror

- **Owner source:** Library file `MIZAN_Decision_Log_v0.2_CORRECTED.docx`, owner-maintained. SHA-256 of the materialized source bytes inspected for this comparison: `6b085239748ab10ac0fefaa133a3893aa1484852ed033ab6925c17b9204bfe9a`.
- **Repository mirror:** `docs/mizanbaseline/official-reference-extracts/MIZAN_Decision_Log_v0.2.extract.md`. Git blob SHA after the source-wording restoration: `c5a91d140e93b143ea54783fe71929b388ec9c55`.
- **Historical metric:** v1.2 recorded 351 source tokens, 441 mirror tokens, and 51 source-only token occurrences. The normalization/tokenization procedure for that historical metric was not sufficiently captured to reproduce it exactly from the record.
- **Correction to the audit method:** A similarly named Library Markdown file is not the repository mirror and must not be used for this parity check.

## 2. Controlled re-read and comparison — 2026-11-14

The owner DOCX was read directly from the Library and inspected programmatically:
- 11 non-empty paragraphs;
- one table containing 13 rows and 5 columns;
- decision rows D-001 through D-012.

The correct repository mirror was fetched from the PR #123 branch. The comparison used Unicode NFKC normalization, lowercase normalization, and a documented Unicode word-token expression over the complete extracted source text and mirror text.

| Measure | Result |
|---|---:|
| Source tokens | 497 |
| Mirror tokens | 698 |
| Source-only token occurrences | 3 |
| Mirror-only token occurrences | 204 |

The three source-only token occurrences are extraction/token-boundary artifacts in D-012: Arabic conjunction `و` is attached to the following role identifiers in the DOCX extraction (`وmeter_reader`, `وcollection_officer`, `وoperations_maintenance`), while Markdown code formatting separates the conjunction and identifier. They do not represent omitted role names or decision content.

The 204 mirror-only occurrences are attributable to explicit provenance/limits metadata and the D-012 interpretation notes added to make the repository transcription auditable. These additions do not replace or modify owner source decisions.

The repository mirror was updated on this date to restore the source's Arabic status/date fields, exact purpose wording, change-rule heading/text, and version-note wording. The D-001–D-012 decision table remains present.

## 3. Result and limitations

**Content-level result:** No substantive omission was identified in the source purpose, D-001–D-012 decision rows (decision/rationale/impact/domain), change rule, or v0.2 version note in this controlled comparison.

**Historical metric treatment:** The former 51 source-only-token result remains preserved as a historical measurement, but it is not directly comparable to the controlled 2026-11-14 result because its exact tokenization procedure was not recorded. The controlled result narrows the observed residual to three known RTL/token-boundary artifacts. This does not retroactively prove the old metric's exact cause.

**Not established:** byte-identical DOCX/Markdown parity, Word pagination/layout, visual rendering, or full visual RTL parity. The owner DOCX remains authoritative.

**G1 disposition:** On 2026-11-14, the owner explicitly accepted the documented content-level comparison and its residual limitations. G1-03 is therefore **CLOSED — OWNER ACCEPTANCE RECORDED**, strictly for this limited parity criterion. The owner decision is recorded in `decisions/2026-11-14-owner-acceptance-Decision-Log-v0.2-content-parity.md`. No byte/layout/visual RTL parity is certified, and no G1 closure or G2 authorization is implied.

## 4. Other reference-set results retained

- Master Reference v0.1 and Current System Baseline v0.1 remain text-extract comparisons, not byte/layout parity claims.
- Product Reference v1.0 semantic crosswalk v1.1 remains limited to the enumerated foundations, workflows, P0/P1 catalogue, P2 policy, quality gates, standards/context mapping, and governance section.
- The owner Product Reference and foundational DOCX sources remain authoritative.
- This audit does not establish implementation conformance.

## 5. Change boundary

The Decision Log repository mirror was changed only to restore source wording and metadata. No owner Library DOCX, application code, database schema, production data, grants, RLS, migrations, CI configuration, hosting, or deployment configuration was changed. PR #123 remains documentation-only, open, and unmerged.


## 6. Owner acceptance record — 2026-11-14

The owner accepted the documented content-level comparison as the parity standard for the Decision Log v0.2 repository text mirror and expressly accepted the limitations listed in §3. The owner-maintained corrected DOCX remains authoritative. See `decisions/2026-11-14-owner-acceptance-Decision-Log-v0.2-content-parity.md`. This closes G1-03 only; all other G1 conditions remain independently applicable.

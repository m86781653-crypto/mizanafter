# MIZAN AI — Reference Authority Index v1.0

**Status:** Documentation-control index prepared under the owner's instruction to unify existing references; submitted for review with this documentation-only change. It creates no product requirement and authorizes no system change.  
**Decision date:** 2026-10-15  
**Repository:** `m86781653-crypto/mizanafter`

## Purpose
Define how MIZAN documentation is interpreted when documents disagree. This index does not replace the product owner's official reference files, and it does not claim that files absent from this repository have been reviewed.

## Authority by scope

Authority is scoped by the subject being interpreted. The numbered reading order is not a single ranking in which a historical baseline can override the target product definition.

| Scope | Governing source | Interpretation rule |
|---|---|---|
| New or changed product decisions | Official owner Decision Log and explicit newer owner decisions | A newer decision supersedes an earlier one only when it explicitly identifies what it supersedes. Repository addenda remain separately identified until incorporated into a versioned successor. |
| Target product identity, boundaries, and core behavior | `MIZAN_Master_Reference_v0.1.docx` | Primary owner-designated product reference. |
| Detailed product behavior, workflows, requirement catalog, acceptance outcomes | `MIZAN_Master_Product_Reference_v1.0.docx` | Supplementary detail subordinate to the owner-designated references and explicit owner decisions; it cannot silently change the Master Reference. |
| Repository-readable product derivative | `MIZAN_Master_Product_Reference_v1.0.md` | Engineering-readable derivative of the DOCX. It is not an independent authority; unresolved semantic differences must remain visible in the crosswalk. |
| Dated observed system state | `MIZAN_Current_System_Baseline_v0.1.docx` and its labeled extract | Historical snapshot only. It is not current truth without re-verification and does not define future product behavior. |
| Agent discovery, implementation, testing, evidence, and release procedure | `MIZAN_Agent_Execution_Contract_v1.0.md` | Governs execution method; it does not independently redefine product behavior or override owner product decisions. |
| Navigation and reading sequence | `docs/mizanbaseline/README.md` | Navigation only; it creates or overrides no requirement. The package's `START_HERE.md` is a generated navigation copy, not a separate authority. |
| Implementation and deployment evidence | Code, database schema, migrations, deployments, logs, and tests | Evidence of what exists or was verified; never silently substitutes for target requirements. |

## Required reading sequence

1. This authority index and conflict rules.
2. Owner-designated official references: Master Reference, Decision Log (latest available version), and dated Current System Baseline. Read repository extracts as extracts; consult the owner-maintained DOCX when exact wording or layout matters.
3. Explicit newer owner decisions/addenda not yet incorporated into a versioned Decision Log.
4. Product Reference DOCX, then its Markdown derivative and the crosswalk/parity audit.
5. Agent Execution Contract.
6. Scoped architecture, governance, and implementation evidence only when relevant.

## Four-role operational decision
Each child water-project tenant must be provisioned with these four operational roles:
- `project_manager` — مدير المشروع
- `meter_reader` — قارئ العدادات
- `collection_officer` — المحصل
- `operations_maintenance` — مسؤول التشغيل والصيانة

The Platform Administrator is a technical platform role, not a fifth project-operational role. Central Governance is a separate oversight scope, not an additional child-project operational role.

## Required reference files and mirror status
The owner-designated official source files are:
- `MIZAN_Master_Reference_v0.1.docx`
- `MIZAN_Current_System_Baseline_v0.1.docx`
- `MIZAN_Decision_Log_v0.1.docx`

The original DOCX binaries are maintained in the owner's ChatGPT Library and were not present in the repository inventory reviewed for this change. To make their content available to repository-based agents, extracted-text mirrors have now been added:
- `docs/mizanbaseline/official-reference-extracts/MIZAN_Master_Reference_v0.1.extract.md`
- `docs/mizanbaseline/official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.extract.md`
- `docs/mizanbaseline/official-reference-extracts/MIZAN_Decision_Log_v0.1.extract.md`

These are explicitly labeled text extractions, not original DOCX files or byte-identical copies; Word layout and table formatting may not be fully preserved. The original Library documents remain the authoritative source files. The extracted mirrors should be rechecked against the originals after any source revision, and no claim of exact formatting/content parity should be made without comparison.

The repository's `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.docx` and its Markdown counterpart must also be content-compared before they are treated as equivalent.

## Conflict handling
- Do not resolve a substantive product conflict by silently choosing whichever document is easiest to edit.
- Record the conflict, identify the affected behavior, and request an explicit owner decision if this index and the available authoritative sources do not resolve it.
- Keep current-state observations separate from target requirements.
- Do not change application code, database schema, production data, or deployment state merely to resolve a documentation conflict.
- A pull request containing reference-alignment changes must state the files changed, the conflict resolved, the evidence checked, and any remaining unverified items.

## Reference verification checkpoint — 2026-10-17

The following documentation-only checks have since been completed and recorded in the crosswalk and parity audit:

- The owner Product Reference DOCX and repository Markdown have corresponding top-level sections 1–19.
- Section 17 in both formats contains the P0-01–P0-22 and P1-01–P1-15 catalogs and the P2 policy. Mixed Arabic/Latin identifier reversal in extracted text is an extraction/rendering issue, not evidence that the identifiers are absent from the DOCX.
- Section 18 in both formats contains quality/release gates 0–7. These must be distinguished from the separate execution stages 0–8 and 100% completion gate in DOCX section 15.
- Eight duplicated goal labels in the repository Markdown gate descriptions were corrected to match the source DOCX wording. The owner DOCX was not modified; no gate meaning was changed.
- The Product Reference crosswalk remains **OPEN** for complete semantic comparison of workflows, tables, exact wording, acceptance criteria, exceptions, and RTL/LTR presentation.
- Decision D-012 (four operational roles) remains a separate repository addendum pending transcription into the owner-maintained Decision Log DOCX or issuance of a formally versioned successor. It does not authorize production changes by itself.
- The completed owner-approved MIZAN AI — MASTER EXECUTION PROMPT v2.0 remains not located/verified. The similarly named Library outline is not a completed execution specification, and the Agent Execution Contract v1.0 is a distinct artifact.

These findings establish specific verified documentation facts only. They do not establish application, database, authorization, or production-deployment conformance. No application code, production database, production data, grants, migration history, or deployment state was changed during this checkpoint.
## Deployment-check visibility note — 2026-10-17

The combined GitHub status for documentation commit `478879c4fd0f2404f7b80a7b455948d05e4e88c4` reports three Vercel contexts: `Vercel – mizanafter` = failure, `Vercel – mizanafter-gojh` = failure, and `Vercel – mizanafterv1` = success. The status links point to deployments under Vercel scopes `nezarmofeedalsalami-9484s-projects` and `mofeed1`. Attempts to retrieve deployment details/listings were denied with HTTP 403 for both scopes. Therefore, the check states are visible but the causes, deployment source SHAs, and whether the failed projects are customer-facing aliases are not verified. Do not infer application build failure from these statuses alone, and do not change Vercel project links, domains, or deployment configuration without the account owner establishing authorized scope and confirming the canonical production project.

### Follow-up status snapshot

For the subsequent documentation commit `7ce35d76a98f3723cd46d8c0caa110fce8339859`, the combined status snapshot is `Vercel – mizanafter` = failure, `Vercel – mizanafter-gojh` = failure, and `Vercel – mizanafterv1` = pending at the time checked. This newer snapshot supersedes the earlier success observation for `mizanafterv1` on the previous commit; it is not a stable final deployment result. Vercel detail access remains blocked by HTTP 403 for the relevant scopes, so causes and source identities are still unknown.

## CI contract coverage checkpoint — 2026-10-17

The current `.github/workflows/database-contract.yml` was read directly. It contains 34 explicit SQL test invocations and does not invoke `supabase/tests/029_governed_tariff_creation_contract.test.sql`, which exists in the repository and declares 12 assertions. The workflow does invoke the distinct `029_water_production_measurement_contract.test.sql`. `package-lock.json` exists; `package.json` has no `test` script. This is a confirmed CI coverage omission, not proof that the tariff function is vulnerable or failing. No workflow changes were made; remediation requires adding the missing test to CI and verifying a successful clean-chain run.


## Master Prompt V2 outline status

`MIZAN_PLATFORM_2026_MASTER_PROMPT_V2_Outline.docx` is an outline artifact, not a verified completed execution prompt. Do not fill its future technical placeholders or treat it as an additional product authority. The separately versioned Agent Execution Contract is the available execution procedure. The existence, contents, and status of any other completed Master Prompt V2 artifact remain **NOT VERIFIED**; do not claim that one was located or superseded.

## Remaining parity limitation

The product DOCX/Markdown mirror has been aligned for the verified missing standards/context table and the complete section 19 rules. This does not certify sentence-by-sentence parity across all sections, table rendering, footnotes, or RTL/LTR layout. The crosswalk records what was checked and what remains unverified. No unresolved difference may be silently adjudicated by an agent.

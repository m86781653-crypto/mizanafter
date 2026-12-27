# MIZAN AI — Evidence Archive

## Structure

```text
docs/evidence/<stage>/
  report.md
  conformance-matrix.csv
  closure36.csv
  function-evidence.csv
  SHA256SUMS.txt
docs/evidence/SHA256SUMS.txt (aggregated, all stages)
docs/PROJECT_STATE.md (current state — FIRST READ)
```

Historical exceptions are documented below; do not fabricate missing files. Earlier source names such as open36.csv are preserved rather than passed off as closure36.csv. Continuations have their own folders.

## Policy (from 11F-V onward)

Every stage MUST:
- Add docs/evidence/<stage>/report.md + matrices + SHA256SUMS.
- Update docs/PROJECT_STATE.md.
- Commit message: "docs(evidence): stage XX".
- Redact secrets/production IDs/PII before commit.
- If an important artifact is absent, record MISSING; never invent a replacement. If an existing destination differs, stop and record CONFLICT_IN_EXISTING. Never overwrite earlier evidence.
- Regenerate the stage and aggregate checksum manifests after redaction; retain existing evidence unchanged. Verify the diff is restricted to authorized documentation. Do not trigger tests, deployment or production access as a documentation-only action without appropriate authorization.
- Record the actual branch and verified parent/current Git commit reference; a commit cannot contain its own SHA. Use Git to resolve the resulting HEAD.

## Redaction Rules

Before each transfer:
- Remove production IDs, tokens, passwords and secrets.
- Remove PII (personal email, telephone, individual names) unless synthetic.
- Remove sensitive production paths or hosts.
- Preserve technical results, numbers and matrices.
- Test-user passwords are permissible only when clearly identified as synthetic; never transfer a real credential.
- If safe redaction is impossible, withhold the file and document why.
- Scan every transferred file after redaction. If a secret pattern remains, redact again or stop and record SECRET_REMAINS.

Do not transfer:
- Database dumps.
- Credentials or service keys.
- Complete production catalogs without security review.
- Large unjustified binaries.
- Private checkpoints and private candidate bodies in this retroactive migration; retain in owner-controlled storage.

If total added files exceed 10 MB, document SIZE_EXCEEDED and do not push without authorization.

## Authority

Repository = Source of Truth.
ChatGPT library = optional backup.

## Verification

From repository root:

```sh
(cd docs/evidence && sha256sum -c SHA256SUMS.txt)
```

The aggregate manifest uses paths relative to docs/evidence/ and includes stage manifests, README and retained legacy evidence; it excludes itself. Inside each new stage directory: `sha256sum -c SHA256SUMS.txt`. The historical source manifests, when present, are stored separately as source-SHA256SUMS.txt; they refer to original package contents and pre-redaction bytes, not to the resulting archive. Private-only manifests are not published; the generated per-stage manifests cover transferred bytes.

## First Read (new agents)

1. docs/PROJECT_STATE.md
2. docs/evidence/README.md (this file)
3. docs/evidence/<latest-stage>/report.md

## 11F-DOC migration provenance

Library inventory: Mizan ai develop, 2026-12-27. Existing repository evidence retained unchanged (MERGE MODE); target folders did not exist at verified base 6b7510e138051a5719fbc945c3e7dc3c6ce6ed8a. Source artifacts were materialized from Library; separately provided files that also occurred in evidence ZIPs matched byte-for-byte. Only reports, matrices, limited related inventories and source manifests were selected. No test execution or production access occurred. The public evidence ZIPs and private checkpoints themselves are not transferred.

| Stage | Report | Conformance | closure36 | Alternate open36 | Function evidence | Original manifest |
|---|---|---|---|---|---|---|
| 11F-L | PRESENT | MISSING | MISSING | MISSING | PRESENT | PRESENT; archive members verified 21; mismatch 0; unresolved 0 |
| 11F-M | PRESENT | PRESENT | MISSING | PRESENT | PRESENT | PRESENT; archive members verified 22; mismatch 0; unresolved 0 |
| 11F-N | PRESENT | PRESENT | MISSING | PRESENT | PRESENT | PRESENT; archive members verified 14; mismatch 0; unresolved 0 |
| 11F-O | PRESENT | PRESENT | MISSING | PRESENT | PRESENT | PRESENT; archive members verified 16; mismatch 0; unresolved 0 |
| 11F-P | PRESENT | PRESENT | MISSING | PRESENT | PRESENT | PRESENT; archive members verified 36; mismatch 0; unresolved 0 |
| 11F-Q | PRESENT | PRESENT | MISSING | PRESENT | PRESENT | PRESENT; archive members verified 103; mismatch 0; unresolved 0 |
| 11F-R | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT; archive members verified 12; mismatch 0; unresolved 0 |
| 11F-S | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT; archive members verified 38; mismatch 0; unresolved 0 |
| 11F-T | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT in private checkpoint only; 19 members verified; not transferred |
| 11F-T-cont | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT in private checkpoint only; 17 members verified; not transferred |
| 11F-U | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT; archive members verified 12; mismatch 0; unresolved 0 |
| 11F-U-cont | PRESENT | PRESENT | PRESENT | MISSING | PRESENT | PRESENT in private checkpoint only; 25 members verified; not transferred |

Source-only omissions: 11F-L conformance-matrix and closure36/open36 are MISSING from the discovered report and evidence ZIP. 11F-M through 11F-Q contain open36.csv, not closure36.csv. 11F-M and 11F-Q merge inventory and 11F-Q gates are included as discovered. 11F-T, 11F-T-cont and 11F-U-cont original manifests are private-only; they were verified within the checkpoints and not republished.

Redactions: 693 occurrences of the privileged-role literal, 3 email-like strings; no displayed values. The role-name redaction is conservative to meet the owner’s literal-pattern rule, including technical names/reference paths. No CSV row/column counts changed. Source checksum manifests refer to original bytes only.

All newly transferred files and their Library source filenames (ZIP member when applicable):

- 11F-L: report.md ← MIZAN-stage11fl-report.md; function-evidence.csv ← MIZAN-stage11fl-evidence.zip!MIZAN-stage11fl-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fl-evidence.zip!SHA256SUMS.txt
- 11F-M: report.md ← MIZAN-stage11fm-report.md; conformance-matrix.csv ← MIZAN-stage11fm-conformance-matrix.csv; open36.csv ← MIZAN-stage11fm-open36.csv; function-evidence.csv ← MIZAN-stage11fm-evidence.zip!MIZAN-stage11fm-function-evidence.csv; merge-inventory.csv ← MIZAN-stage11fm-evidence.zip!MIZAN-stage11fm-merge-inventory.csv; source-SHA256SUMS.txt ← MIZAN-stage11fm-evidence.zip!SHA256SUMS.txt
- 11F-N: report.md ← MIZAN-stage11fn-report.md; conformance-matrix.csv ← MIZAN-stage11fn-conformance-matrix.csv; open36.csv ← MIZAN-stage11fn-open36.csv; function-evidence.csv ← MIZAN-stage11fn-evidence.zip!MIZAN-stage11fn-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fn-evidence.zip!SHA256SUMS.txt
- 11F-O: report.md ← MIZAN-stage11fo-report.md; conformance-matrix.csv ← MIZAN-stage11fo-conformance-matrix.csv; open36.csv ← MIZAN-stage11fo-open36.csv; function-evidence.csv ← MIZAN-stage11fo-evidence.zip!MIZAN-stage11fo-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fo-evidence.zip!SHA256SUMS.txt
- 11F-P: report.md ← MIZAN-stage11fp-report.md; conformance-matrix.csv ← MIZAN-stage11fp-conformance-matrix.csv; open36.csv ← MIZAN-stage11fp-open36.csv; function-evidence.csv ← MIZAN-stage11fp-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fp-evidence.zip!SHA256SUMS.txt
- 11F-Q: report.md ← MIZAN-stage11fq-report.md; conformance-matrix.csv ← MIZAN-stage11fq-conformance-matrix.csv; open36.csv ← MIZAN-stage11fq-open36.csv; function-evidence.csv ← MIZAN-stage11fq-function-evidence.csv; gates.csv ← MIZAN-stage11fq-gates.csv; merge-inventory.csv ← MIZAN-stage11fq-merge-inventory.csv; source-SHA256SUMS.txt ← MIZAN-stage11fq-evidence.zip!SHA256SUMS.txt
- 11F-R: report.md ← MIZAN-stage11fr-report.md; conformance-matrix.csv ← MIZAN-stage11fr-conformance-matrix.csv; closure36.csv ← MIZAN-stage11fr-closure36.csv; function-evidence.csv ← MIZAN-stage11fr-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fr-evidence.zip!SHA256SUMS
- 11F-S: report.md ← MIZAN-stage11fs-report.md; conformance-matrix.csv ← MIZAN-stage11fs-conformance-matrix.csv; closure36.csv ← MIZAN-stage11fs-closure36.csv; function-evidence.csv ← MIZAN-stage11fs-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fs-evidence.zip!SHA256SUMS
- 11F-T: report.md ← MIZAN-stage11ft-report.md; conformance-matrix.csv ← MIZAN-stage11ft-conformance-matrix.csv; closure36.csv ← MIZAN-stage11ft-closure36.csv; function-evidence.csv ← MIZAN-stage11ft-function-evidence.csv
- 11F-T-cont: report.md ← MIZAN-stage11ft-cont-report.md; conformance-matrix.csv ← MIZAN-stage11ft-cont-conformance-matrix.csv; closure36.csv ← MIZAN-stage11ft-cont-closure36.csv; function-evidence.csv ← MIZAN-stage11ft-cont-function-evidence.csv
- 11F-U: report.md ← MIZAN-stage11fu-report.md; conformance-matrix.csv ← MIZAN-stage11fu-conformance-matrix.csv; closure36.csv ← MIZAN-stage11fu-closure36.csv; function-evidence.csv ← MIZAN-stage11fu-function-evidence.csv; source-SHA256SUMS.txt ← MIZAN-stage11fu-evidence.zip!SHA256SUMS.txt
- 11F-U-cont: report.md ← MIZAN-stage11fu-cont-report.md; conformance-matrix.csv ← MIZAN-stage11fu-cont-conformance-matrix.csv; closure36.csv ← MIZAN-stage11fu-cont-closure36.csv; function-evidence.csv ← MIZAN-stage11fu-cont-function-evidence.csv

# Conformance Recalculation — 2026-12-19

## Historical Conformance
- Conformance: 50/76 (65.79%)
- Date: 2026-12-14
- Source: G8_P1_BACKLOG.md:75
- Status: PRESERVED — historical record
- Source reconciliation: At the target SHA, G8_P1_BACKLOG.md:75 reads `- **Conformance:** 50/76 (1250/19%).` and line 77 reads `- **Date:** 2026-12-16`. The 65.79% figure is the arithmetic equivalent rounded to two decimal places; the 2026-12-14 date is owner-supplied and NOT VERIFIED by that line. The historical source is unchanged.

## After Reference Crosswalk
- Contract clauses: 76 → 95 (added 19 P0/P1)
- Reference audit: 19 requirements
  * IMPLEMENTED: 3 (P0-08, P0-09, P0-10)
  * PARTIAL: 16 (6 P0 + 10 P1)
  * NOT_IMPLEMENTED: 0
  * NOT_VERIFIED: 0
- Historical Crosswalk evidence boundary: Classification counts were the owner-supplied static Crosswalk results, not verified runtime acceptance.
- Historical test execution status: NOT VERIFIED — pending Codex verification (superseded for TICKET-21 by the owner-approved execution evidence below).

## Updated Conformance — Verified post-PR #159
- Updated Conformance: 53/95 (55.79%) — Verified post-PR #159
- TICKET-21: CLOSED — VERIFIED (P0-08, P0-09, P0-10; 3/3)
- Evidence: PR #159 merged (`7a3ebb610047dac8d27af05520021a4c255b2290`), SQL 077: 37/37 PASS (I1–I5), SQL 090: 32/32 PASS, SQL 093: 35/35 PASS, Playwright period-closure: 1/1 PASS.
- Evidence boundary: Execution results supplied and approved by the owner; PR #159 merge and its reported SQL 077 result verified from GitHub metadata. Independent test re-execution in this documentation round: NOT VERIFIED.
- Historical: 50/76 (65.79%) — PRESERVED

## Proposed Calculations — historical pre-closure scenarios
- Strict: 50/95 = 52.63%
- Moderate: 53/95 = 55.79% (50 + 3 IMPLEMENTED)
- Progressive: 69/95 = 72.63% (if all 16 PARTIAL completed)

## Roadmap
- Previous strict baseline: 50/95 = 52.63%
- Historical milestone (owner-approved verification of 3): 53/95 = 55.79%
- Complete P0 (6): 59/95 = 62.11%
- Complete P1 (10): 69/95 = 72.63%
- Complete original 26 open: 95/95 = 100%

## Note
The 65.79% figure was based on 76-clause contract.
It did not account for 19 reference requirements implemented in code
but not documented in contract. This is a documentation gap, not a code gap.

This note refers to the contract omission; it does not negate the remaining implementation or evidence gaps in the 16 PARTIAL requirements. The pre-closure calculations are retained for traceability; 53/95 is the owner-approved historical post-TICKET-21 conformance; see the latest conformance table below. Future milestones, including 95/95, remain conditional and are not release or delivery approval.

## PostGIS Deferral
- TICKET-22: Harden before delivery
- Not counted in current Conformance
- Finding and deferral are owner-supplied; no production database connection or PostGIS changes were made in this round.

## P0-12 + P0-18 Verification (2026-12-20)

- F1 (Storage 409): VERIFIED — SYNC-01..06 PASS
  * 6/6 audit fields verified
  * No sensitive data in structured logs
  * SHA-256 hashes logged
- F3 (Dashboard): VERIFIED — FAIL-01..07 PASS
  * 4/4 error fields verified
  * console.warn only (no backend message leak)

Evidence boundary: Test execution results are owner-confirmed and reported in PR #161; not independently re-executed in this round. Static evidence: src/lib/mirrorSync.ts:203–224; src/pages/DashboardPage.tsx:61–68. Merged SHA: 1881a9be3e036432ce309127627bff9f9d00b235.

### ISO 27001 A.8.15 Status: PARTIAL

**Application-level:** VERIFIED (PR #161)
- Structured audit logs ✅
- Audit fields: capture_id, project_id, user_id, action, result, timestamp ✅
- No image/secrets in structured logs ✅
- SHA-256 hashes stored ✅

**System-level:** NOT_VERIFIED — TICKET-24
**Security-level:** NOT_VERIFIED — TICKET-25
**Operations-level:** NOT_VERIFIED — TICKET-26

**Full A.8.15 compliance = separate "Logging Infrastructure" project**
— not a PR-level requirement under the owner-approved override. The layer taxonomy is a project governance convention. OBS-161-AUD-01 (lastError) remains Requires Further Evidence — TICKET-27.

- P0-18: VERIFIED (owner-approved scope)
- P0-12: PARTIAL (F1 fixed, F2 pending)
- Owner-approved post-PR #161 conformance: 53/95 → 54/95 (56.84%).
- Historical 50/76 (65.79%) and 53/95 (55.79%) preserved; no full delivery approval implied.

## P0-17 Verification (2026-12-19)

- Status: VERIFIED — Fixture Mechanism
- Evidence (owner-supplied execution results):
  * SYNC-01..06 backup drill — 6/6 PASS
  * restore_seconds=23, recovery_age=25 (within limits)
  * SHA-256 integrity verified
  * AES256.CFB encryption verified
  * stderr hypothesis REJECTED (STDERR_REPLAY_EXIT=0)
- Root cause of previous exit code 1: NOT VERIFIED (reported transient incident; cause not established)
- Closure: P0-17 = CLOSED (fixture mechanism, owner-approved accounting)
- Evidence boundary: Prior-round results supplied by the owner; independent test execution, raw logs, and actual production restore proof are NOT VERIFIED in this docs-only round. Existing contract evidence: scripts/ci/backup-dr.sh:185, 221, 226; docs/g7/03_BACKUP_STRATEGY.md:37.

## Updated Conformance Table — 2026-12-20

| Milestone | Conformance | Status |
|---|---|---|
| Historical | 50/76 (65.79%) | PRESERVED |
| After PR #160 (TICKET-21) | 53/95 (55.79%) | Owner-approved |
| After PR #161 (F1+F3) | 54/95 (56.84%) | Owner-approved; F1 remains partial at P0-12 clause level |
| After P0-17 (documentation) | 55/95 (57.89%) | Owner-approved fixture scope, PR #162 at f2603d3740ef0da18a376bb8d7543330b5ca2544 |
| After P0-07 (§13.1, PR #164) | 56/95 (58.95%) | VERIFIED — Owner-approved (Contractual) |
| After P1-02 (§13.11) and P1-06 (§13.12, PR #167) | 58/95 (61.05%) | VERIFIED — Contractual |
| After P1-15 (§13.19, [Decision Log v0.2](../mizanbaseline/MIZAN_Decision_Log_v0.2.md)) | 59/95 (62.11%) | VERIFIED — Contractual |

- After P1-15: 58/95 (61.05%) -> 59/95 (62.11%), remaining 36 clauses
- Current conformance after PR #174 and local verification: **59/95 (62.11%)**, **36 clauses remaining**. No additional clause qualified for verification.

  **Additional context (2026-12-21, post-PR #175):** Current conformance after PR #175 and migration 20261221001004: **59/95 (62.11%)**, **36 clauses remaining**. No additional clause qualified for verification.
- TICKET-20: P1-15 adds one verified clause. RG-04 records repository synchronization of D-012 within that clause.
- TICKET-19: 3/6 P0s VERIFIED (P0-07, P0-17, P0-18); remaining P0-11 (DEFERRED_NEEDS_ENV), P0-12 F2 (TICKET-23), P0-21 (TICKET-29)
- Reference compatibility: PR #158 and the existing contract establish 95 clauses (76 + 19); the 97-clause description in the request is NOT VERIFIED. No denominator change or full delivery approval.

## P0-11 Classification

- Status: DEFERRED_NEEDS_ENV
- Finding: Offline field preservation (P0-11)
- Discovery: Coverage + Environment gap
- Requirement: Field acceptance on actual Android devices
- Blocker: No physical Android device in current environment (owner-reported)
- Action: Requires owner-provided test device
- Priority: P2 (blocked until device available)
- Evidence boundary: Contract §13.5 remains PARTIAL; field acceptance NOT VERIFIED. This is a discovery/environment classification, not a change to the contractual P0 requirement priority.

## P0-21 Discovery Results (2026-12-20)

- Status in contract: PARTIAL (unchanged)
- Discovery evidence:
  * WaterProduction OCR — mismatchBlocked true (PASS)
  * Maintenance serial — writes [] (rejected, PASS)
  * Copilot — answer false (4 failure scenarios, PASS)
- Test results: 3/3 PASS
- Coverage gap:
  * 32 AI files (212 non-test lines) — not all tested
  * External Gemini / Edge Runtime — not tested
- Reference: TICKET-29 (full AI coverage audit)
- Classification note: 3 critical paths verified; full P0-21 closure requires TICKET-29
- Evidence boundary: Discovery results and inventory counts are owner-supplied; raw execution logs, grep counts and independent test re-execution are NOT VERIFIED in this documentation round.

Contract §13.9 classification: PARTIAL (unchanged).
P0-21 discovery added no verified clause to the 55/95 (57.89%) baseline.

## P0-07 contractual verification (2026-12-20)

- [§13.1 P0-07](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md): VERIFIED — Owner-approved (Contractual). PR #164 at `937d0d4f5248124c7e588d78de077a79efd9bb50` accounts for the one-clause increase.
- Local evidence: LIVE-01..08 (8/8 PASS), 089 SQL Contract (56/56 PASS), P0-07 Reproduce (1/1 PASS)
- Production database objects: APPLIED — VERIFIED (owner evidence, TICKET-30 RESOLVED).
- Production live behavioral test: NOT_VERIFIED
- Registry parity: MISMATCH — TICKET-31 (repo: 20261221001003 vs production: 20261220184241)
- [Rollback plan](ROLLBACK_PLAN_20261221001003.md): DOCUMENTED — NOT EXECUTED.

## TICKET-20 — P1-02 and P1-06 verification

[PR #167](https://github.com/m86781653-crypto/mizanafter/pull/167) merged at `d1d233cfc58c1825b5c2b33d387f26746200a329`. The two clauses add one each to the verified count. The following local results come from the PR. This documentation update did not rerun the tests.

| Check | Passed | PR #167 output | Exit code |
|---|---:|---|---|
| TypeScript | — | `TypeScript EXIT_CODE=0` | 0 |
| Vitest | 4/4 | `Tests  4 passed (4)` | `Vitest EXIT_CODE=0` |
| Bun | 15/15 | `15 pass`, `0 fail` | `Bun EXIT_CODE=0` |
| New pgTAP | 13/13 | `Files=1, Tests=13`, `Result: PASS` | `P1-SQL EXIT_CODE=0` |
| SQL 084 | 16/16 | `Files=1, Tests=16`, `Result: PASS` | `SQL084 EXIT_CODE=0` |
| SQL 091 | 11/11 | `Files=1, Tests=11`, `Result: PASS` | `SQL091 EXIT_CODE=0` |
| SQL 093 | 35/35 | `Files=1, Tests=35`, `Result: PASS` | `SQL093 EXIT_CODE=0` |
| New Playwright | 8/8 | `8 passed (36.0s)` | `P1-UI EXIT_CODE=0` |
| G8 Remediation | 16/16 | `16 passed (1.1m)` | `G8 EXIT_CODE=0` |
| Onboarding | 11/11 | `11 passed (46.0s)` | `Onboarding EXIT_CODE=0` |
| Operational Cycle | 1/1 | `1 passed (26.2s)` | `Operational EXIT_CODE=0` |
| Period Closure | 1/1 | `1 passed (10.4s)` | `Closure EXIT_CODE=0` |

**Total: 131/131 passed.** The total counts 19 unit tests, 75 pgTAP assertions and 37 Playwright tests. Shared suites count once. TypeScript is a separate check.

## PR 170 local results

[PR #170](https://github.com/m86781653-crypto/mizanafter/pull/170) at `e3cf2f436e7cf5681a563d8786661e0935936c05` used local fixtures and mocked browser transport. The following results come directly from the merged PR description. This documentation update did not rerun the tests.

| Clause | Status | Evidence still needed |
|---|---|---|
| [§8.4](CONTRACT_CONFORMANCE_FINAL_2026-12-14.md#pr-170-evidence) | PARTIAL | First and last day agreement across all indicators and details |
| [§7.9](CONTRACT_CONFORMANCE_FINAL_2026-12-14.md#pr-170-evidence) | PARTIAL | Complete output coverage, including live Gemini answers |
| [P1-14](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md) (§13.18) | PARTIAL | Production RLS, complete authorized export and actual transfer to another provider |

**59/95 (62.11%) → 59/95 (62.11%)**. The three PARTIAL clauses add zero to the numerator. 95 − 59 = 36 remaining.

- npm run typecheck · `EXIT_CODE=0`
- npm run build -- --outDir (temporary output) · ✓ built in 5.02s · `EXIT_CODE=0`
- Vitest · tests/unit · Tests  13 passed (13) · `EXIT_CODE=0`
- Bun · focused reporting, Copilot, access and format tests · 34 pass · 0 fail · `EXIT_CODE=0`
- Playwright · reporting-export · 7 passed (49.3s) · `EXIT_CODE=0`
- Playwright · P1-06 and P1-02 · 8 passed (48.3s) · `EXIT_CODE=0`
- Playwright · G8 remediation · 16 passed (1.2m) · `EXIT_CODE=0`
- Playwright · dashboard failure isolation (local fixture server on 4173) · 8 passed (1.6m) · `EXIT_CODE=0`
- Playwright · G8 + Onboarding before portfolio validation · 27 passed (2.0m) · `EXIT_CODE=0`
- bun test src supabase/functions · branch · 104 pass · 8 fail · `EXIT_CODE=1`
- bun test src supabase/functions · archived base, failure summary · 104 pass · 8 fail · `EXIT_CODE=1`

The combined Onboarding run includes G8. The final G8 run repeats that coverage. The full Bun run includes the focused tests. These counts overlap.

**Pre-existing Bun failures on main.** PR #170 compared the branch with the archived base `dbbf0151c9654273c3bd3c2527969e33bc1af572`. The sorted unique names of the eight failed tests matched after removing timings. Seven errors occurred at `src/lib/mirrorSync.ts:319:28` and one assertion failed at `src/lib/meter-reading-lifecycle.test.ts:463:20`. All eight failures predate PR #170. The full suite remained red.


## Unified verification after PRs #172–174

**59/95 (62.11%) unchanged, 36 remaining.** Historical 50/76 (65.79%) preserved. The PR descriptions report overlapping test runs. No totals are combined across runs.

| Merge | Recorded local evidence | Limits |
|---|---|---|
| [#172](https://github.com/m86781653-crypto/mizanafter/pull/172) · `9953dc2f19361bccbedab539b881a819bf2c431b` | TypeScript and build exit 0. Official Bun 104 pass / 8 fail → 115 pass / 0 fail. Vitest 13/13, lifecycle 35/35, expanded Bun 133/133, MRX + SYNC Playwright 22/22. | Unscoped root `bun test` also discovered Playwright files and recorded 133 pass, 12 fail, 12 errors, exit 1. |
| [#173](https://github.com/m86781653-crypto/mizanafter/pull/173) · `e7ae3103206aa219a75d94d204aa9b971bb9cd29` | TypeScript and build exit 0. Vitest 13/13, official Bun 115/115, Edge 8/8, platform UI 1/1. Fixture restore exit 0, 11 s drill and 12 s recovery point age. | Local database startup failed before SQL 091 with missing signing keys, exit 1. P1-13 human escalation, access recovery and service reopening remain NOT VERIFIED. |
| [#174](https://github.com/m86781653-crypto/mizanafter/pull/174) · `f1125fef5faeb6a5c671474a8e09857cb458b068` | TypeScript and build exit 0. Vitest 19 pass / 1 fail → 20/20 after reading the actual 12-file OCR manifest. Official Bun 115/115, P1 Playwright 13/13 and Onboarding 34/34. | 036 was parsed only. P1-01 uses certified closures. Project history before the earliest available closure remains NOT VERIFIED. |

Two merged changes supersede intermediate PR measurements. For §10.3, [SQL_FUNCTION_HISTORY.md](SQL_FUNCTION_HISTORY.md) lists 202 migrations, 351 declarations, 164 distinct signatures and 24 ALTER/DROP actions. After `20261221001004_harden_period_closure_mutation_search_path.sql:4` the textual replay has zero remaining path exceptions. Dynamic references, production catalog and privileges remain NOT VERIFIED. The #174 merge includes route splitting. The base build here produced `index-Dv11MEjB.js` at 412.10 kB.

**Additional context (2026-12-21, post-PR #175):** Production migration 20261221001004 was applied. The production checks cover one trigger function (private.mizan_reject_period_closure_mutation) and its binding. Dynamic references, production catalog integrity, and privileges for other functions remain NOT VERIFIED. Full physical schema parity across historical migrations remains UNVERIFIED. See the [subsequent production checks](#production-migration-20261221001004).

### Database contract · §3.6 and §10.7

[Main run 50815248330](https://github.com/m86781653-crypto/mizanafter/actions/runs/50815248330) at the #174 merge SHA returned `completed` / `failure`. Both `postgres-contract` (156823430700) and `g8-production-baseline` (156823431230) had `"steps":[]`. GitHub reported the same annotation for each job.

> The job was not started because recent account payments have failed or your spending limit needs to be increased. Please check the 'Billing & plans' section in your settings

Log download returned `Forbidden` (CLI exit 1). No SQL test ran or produced an exit code. `.github/workflows/database-contract.yml:137–141` already generates an ephemeral ES256 key. Lines 575–576 invoke `036_production_operational_governance_contract.test.sql` (plan 30). Lines 743–745 invoke `091_platform_admin_role_alignment.test.sql` (plan 18) after local startup succeeds. The latter differs from the metrics test numbered 091. Both database results remain **NOT VERIFIED**. No CI or migration change was made.

**Additional context (2026-12-21, post-PR #175):** pgTAP 036 and 091 CI execution: BLOCKED / NOT VERIFIED. GitHub stopped the jobs before workflow or application code ran. The recorded failure was a billing constraint (see TICKET-18). No workflow change was needed because the failure was environmental, not code-related. (Reference: G8-P2-TICKET-18, G8_P1_BACKLOG.md:200 — GitHub Actions billing blocks CC03-WP06)

**Owner statement and plan (2026-12-21).** The owner attributes the block to payment and billing restrictions affecting accounts in Yemen. GitHub’s annotation above does not specify a country. Once payment access becomes available or free GitHub Actions quota or credits are restored, the owner will subscribe or enable billing as needed and re-run `database-contract.yml` to execute both tests in clean CI. Record the resulting run and individual test outcomes before changing either status.

### Candidate checks

TypeScript and Vite production build exited 0 (`✓ built in 4.52s`). Vitest `tests/unit --globals` reported `20 passed (20)` in five files. Official `npm test` ran `bun test src supabase/functions` and reported `115 pass`, `0 fail`, `555 expect() calls` in 22 files. Both suites exited 0.

### Built accessibility audit

P1-08 · [Playwright audit](../../tests/audit/wcag-built.mjs) of the production build using axe-core 4.14.1 with WCAG A and AA tags through 2.2. Synthetic sessions, mocked API, blocked external traffic and service workers. Each of 22 states was scanned at 1440×960 and 390×844. Route names identify SPA selections or authentication states.

| Run | Scans | critical | serious | moderate | minor | Exit |
|---|---:|---:|---:|---:|---:|---:|
| #174 baseline | 44 | 10 | 32 | 0 | 0 | 1 |
| Candidate | 44 | 0 | 0 | 0 | 0 | 0 |

Coverage included `login`, `login-ready`, `onboarding`, `reset`, `change`, `mfa`, `project_manager/لوحة القيادة`, `project_manager/البنية التحتية`, `project_manager/المشتركين والعدادات`, `project_manager/قراءة العدادات`, `project_manager/الفوترة والتحصيل`, `project_manager/التشغيل والصيانة`, `project_manager/التقارير والتحليلات`, `project_manager/تحليل الفاقد وميزان المياه`, `project_manager/التكلفة والاستدامة`, `project_manager/مستخدمو المشروع`, `project_manager/مساعد ميزان`, `project_manager/الإعدادات`, `project_manager/security`, `central_governance/المشاريع`, `central_governance/التقارير والتحليلات`, `operations_maintenance/لوحة القيادة`.

The changes address button names, password labels, list semantics, target size, contrast and keyboard access to the scrolling comparison table. Each row below represents one affected node per listed viewport. The selectors are from the baseline.

| Route | ruleId | impact | Selector | Width (px) |
|---|---|---|---|---|
| `project_manager/لوحة القيادة` | `color-contrast` | `serious` | `.card-hover.p-5:nth-child(2) > .items-start.justify-between.flex > .flex-1 > .text-xs.text-neutral-400.mt-1` | 1440, 390 |
| `project_manager/لوحة القيادة` | `color-contrast` | `serious` | `.lg\:grid-cols-2.grid-cols-1.grid > .card.p-5:nth-child(2) > .py-4.text-neutral-400` | 390 |
| `project_manager/البنية التحتية` | `color-contrast` | `serious` | `.hover\:text-neutral-700.py-2\.5.rounded-lg:nth-child(2)` | 1440, 390 |
| `project_manager/البنية التحتية` | `color-contrast` | `serious` | `.hover\:text-neutral-700.py-2\.5.rounded-lg:nth-child(3)` | 1440, 390 |
| `project_manager/البنية التحتية` | `color-contrast` | `serious` | `.hover\:text-neutral-700.py-2\.5.rounded-lg:nth-child(4)` | 1440, 390 |
| `project_manager/البنية التحتية` | `color-contrast` | `serious` | `.hover\:text-neutral-700.py-2\.5.rounded-lg:nth-child(5)` | 1440, 390 |
| `project_manager/التشغيل والصيانة` | `color-contrast` | `serious` | `.py-2\.5.rounded-lg.whitespace-nowrap:nth-child(2)` | 1440, 390 |
| `project_manager/مساعد ميزان` | `button-name` | `critical` | `.btn-primary` | 1440, 390 |
| `project_manager/الإعدادات` | `color-contrast` | `serious` | `.text-neutral-500` | 1440, 390 |
| `project_manager/security` | `button-name` | `critical` | `.absolute` | 1440, 390 |
| `project_manager/security` | `color-contrast` | `serious` | `.py-2\.5.rounded-lg.transition-all:nth-child(1)` | 1440, 390 |
| `project_manager/security` | `color-contrast` | `serious` | `li:nth-child(2)` | 1440, 390 |
| `project_manager/security` | `color-contrast` | `serious` | `li:nth-child(3)` | 1440, 390 |
| `project_manager/security` | `color-contrast` | `serious` | `.btn-primary` | 1440, 390 |
| `project_manager/security` | `label` | `critical` | `.pl-10` | 1440, 390 |
| `project_manager/security` | `label` | `critical` | `form > div:nth-child(2) > input` | 1440, 390 |
| `project_manager/security` | `label` | `critical` | `div:nth-child(3) > input` | 1440, 390 |
| `project_manager/security` | `listitem` | `serious` | `li:nth-child(2)` | 1440, 390 |
| `project_manager/security` | `listitem` | `serious` | `li:nth-child(3)` | 1440, 390 |
| `project_manager/security` | `target-size` | `serious` | `.absolute` | 1440, 390 |
| `central_governance/التقارير والتحليلات` | `color-contrast` | `serious` | `.btn-primary` | 1440, 390 |
| `central_governance/التقارير والتحليلات` | `scrollable-region-focusable` | `serious` | `.overflow-x-auto` | 390 |

An exploratory scan before adding MFA, enabled login, security settings and the SPA settling wait returned 2 critical and 24 serious in 38 scans (exit 1). The following observations were unique to that earlier scan and are separate from the comparison above.

| Route | ruleId | impact | Selector | Width (px) |
|---|---|---|---|---|
| `project_manager/قراءة العدادات` | `color-contrast` | `serious` | `.card-hover.p-5:nth-child(1) > .items-start.justify-between.flex > .flex-1 > .text-neutral-500` | 1440 |
| `project_manager/قراءة العدادات` | `color-contrast` | `serious` | `.card-hover.p-5:nth-child(2) > .items-start.justify-between.flex > .flex-1 > .text-neutral-500` | 1440 |
| `project_manager/قراءة العدادات` | `color-contrast` | `serious` | `.space-y-3 > .flex-wrap.justify-between.gap-3 > div > .mt-1.text-neutral-500` | 1440 |
| `project_manager/التشغيل والصيانة` | `color-contrast` | `serious` | `.card-hover.p-5:nth-child(1) > .items-start.justify-between.flex > .flex-1 > .text-neutral-500` | 1440 |
| `project_manager/التشغيل والصيانة` | `color-contrast` | `serious` | `.card-hover.p-5:nth-child(4) > .items-start.justify-between.flex > .flex-1 > .text-neutral-500` | 1440 |
| `project_manager/التشغيل والصيانة` | `color-contrast` | `serious` | `.mt-1\.5` | 1440 |

Manual review is still required. Candidate scans with incomplete checks: `color-contrast` (36), `label-content-name-mismatch` (32), `aria-valid-attr-value` (2). All data-dependent states, dialogs, end-to-end keyboard and assistive technology use and complete WCAG 2.2 AA conformance remain NOT VERIFIED.

### Mobile performance

P1-09 · One Lighthouse 13.9.1 login navigation to the candidate on loopback. Headless Chromium 156.0.0.0, simulated mobile 412×823, 1.75 DPR, 150 ms RTT, 1638.4 Kbps and 4× CPU slowdown. HTTPS requests were blocked.

| LCP (ms) | CLS | TBT (ms) | FCP (ms) | Performance | jsBytes | Exit |
|---:|---:|---:|---:|---:|---:|---:|
| 2109.1526 | 0 | 56 | 756.1525999999999 | 99/100 | 421276 | 0 |

`jsBytes` sums Script resourceSize in the Lighthouse network audit. The sole script was `/assets/index-CU2v4Idp.js` with 123035 transfer bytes. Real authenticated performance and the physical Redmi 9A field check on `https://mizanafterv1.vercel.app` remain **NOT VERIFIED** pending owner measurement. No production database access.

### Reproduction

Use project dependencies and Playwright Chromium. Install tooling outside the checkout. Scan both builds using the same audit script. Run Lighthouse in a second shell with the same tools path while preview runs.

```bash
tools=$(mktemp -d)
npm install --prefix "$tools" --ignore-scripts --no-audit --no-fund axe-core@4.14.1 lighthouse@13.9.1
VITE_SUPABASE_URL=https://test.supabase.co VITE_SUPABASE_ANON_KEY=local-browser-test-key npm run build
node tests/audit/wcag-built.mjs dist "$tools/node_modules/axe-core/axe.min.js"
npm run preview -- --host 127.0.0.1 --port 4198 --strictPort
CHROME_PATH=/usr/bin/chromium "$tools/node_modules/.bin/lighthouse" http://127.0.0.1:4198/ --form-factor=mobile --only-categories=performance --throttling-method=simulate --chrome-flags="--headless --disable-dev-shm-usage --disable-background-networking" --blocked-url-patterns='https://*' --quiet --output=json --output-path="$tools/lighthouse.json"
```

## PR #175 release record — 2026-12-21

[PR #175](https://github.com/m86781653-crypto/mizanafter/pull/175) was squash-merged into `main` at `7bc01b4004263d84d6f7071394227712b6bfb786`. The owner verified Vercel production deployment `dpl_5kdzvxXKYxjViNJxMd3R8LYzaaxU` for project `mizanafterv1`. The production alias [mizanafterv1.vercel.app](https://mizanafterv1.vercel.app) was `READY` with `aliasError: null`.

### Pre-merge browser verification

The local built app used PR head `000124bf54d1aac21c423c67fcdd67316a9f3f00` with synthetic API responses. The full Onboarding suite includes all 16 G8 tests, giving 47 distinct tests across the three runs.

| Playwright suite | Result | Duration | Exit |
|---|---|---|---|
| G8 | 16/16 passed | 13.4s | `EXIT_CODE=0` |
| P1 | 13/13 passed | 11.1s | `EXIT_CODE=0` |
| Onboarding | 34/34 passed | 27.1s | `EXIT_CODE=0` |

### Production migration 20261221001004

The owner supplied the production evidence for Supabase project `dofteozulbjwnzofcfmo`. This documentation round checked the repository file and blob without connecting to production.

- File: `supabase/migrations/20261221001004_harden_period_closure_mutation_search_path.sql`
- Blob SHA: `cc4878dcc7db98b99347a1981a2b7e88ca496ed2`
- Execution result: `{"success":true}` — **7/7 POST-APPLICATION CHECKS PASS**

| Object or field | Production evidence |
|---|---|
| `private.mizan_reject_period_closure_mutation()` | OID `24141` |
| `proconfig` | `["search_path=pg_catalog, public"]` → `["search_path=\"\""]` |
| `prosecdef` | `false` preserved (SECURITY INVOKER) |
| `proacl` | `{postgres=X/postgres}` preserved |
| `mizan_period_closure_immutable` | Bound to OID `24141`, enabled (`O`) |

**Migration history drift (§11.1).** The production registry `supabase_migrations.schema_migrations` increased from 210 to 211 records. The repository contains 202 SQL migration files at the merge commit. The owner reports primarily version-number mismatches. The following mappings are documented.

| Repository migration name | Production registry version |
|---|---|
| `20261221001004_harden_period_closure_mutation_search_path` | `20261221151438` |
| `20261221001003_cc03_realtime_dashboard_signals` | `20261220184241` (previously recorded) |

Physical schema parity across historical migrations remains **UNVERIFIED**. The function checks do not establish full reconciliation or supply the [blocked CI results](#database-contract--36-and-107). Conformance remains **59/95 (62.11%)**, with **36 clauses remaining**. Historical **50/76 (65.79%)** is preserved.

### Deferred UI/UX and responsiveness

**OPEN — deferred to a dedicated round.** The first item is to remove the `نسخة التقرير للنقل (JSON)` button from `التقارير والتحليلات` (`src/pages/ReportsPage.tsx:315` at the #175 merge). This round leaves the UI and P1-14 evidence unchanged.

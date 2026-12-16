# CC-03 Discovery Plan

**Date:** 2026-12-16
**Baseline:** main @ e7546f3ab46c1737ead0c48658ac01cec49956c3
**Branch:** docs/obs-t06-05-and-cc-03-discovery
**Status:** Discovery analysis complete; acceptance execution pending. Documentation only.
**Sources:** [prior CC-03 evidence](CC_03_RELEASE_ACCEPTANCE.md), [final conformance](CONTRACT_CONFORMANCE_FINAL_2026-12-14.md), [test manifest](CANONICAL_TEST_MANIFEST.md), [release readiness](FINAL_RELEASE_READINESS_REPORT.md), [Go/No-Go](../g7/11_GO_NO_GO_CRITERIA.md), [production delivery contract](../MIZAN-PRODUCTION-DELIVERY-CONTRACT.md). Source checks and production evidence are carried forward from the preceding read-only discovery round; no new production tests performed here.

## 6 P0 Gaps

### §12.2 — HTTP Smoke + Runtime SHA
- Current: READY production deployment `dpl_CTgJKohvjVgTUe1vwsBywDW6RAkX` for `mizanafterv1`, deployed SHA `29f42a9f3354eb8c57fd87de9cf5350cc02cdad8`; current baseline differs by documentation-only commit. HTTP and actual browser runtime identity unverified.
- Auto: Vercel API + non-mutating HTTP GET for approved production origins and routes; correlate runtime assets with deployment.
- Browser: app load and protected-route navigation.
- Owner: confirm authoritative origin if necessary.
- Blockers: no fresh HTTP evidence.
- Retain previous §12.2 CONFORMANT status; do not count a new closure for this already conformant clause.

### §11.6 — Password Recovery
- Current: UNVERIFIED.
- Code verified: `src/context/AuthContext.tsx:18–19`, redirectTo derived from `window.location.origin`, calls resetPasswordForEmail and updateUser.
- Test exists: `tests/onboarding/onboarding.spec.ts:83` (mocked account-dependent recovery response).
- Auto: read redirect configuration if authorized and available; run isolated recovery tests.
- Browser: authorized recovery email, link redemption and password update.
- Owner: approve dedicated account, mailbox and password-change scope.
- Blockers: no production redirect allowlist proof, no email delivery or link-redemption evidence.

### §2.5 — Tenant Isolation / Storage
- Current: PARTIAL.
- Evidence: contracts 089, 073, 069; `tests/e2e/operational-cycle.spec.ts:449–457`; prior CC-03 document records private meter-readings bucket and nine Storage policies.
- Auto: isolated role/project/tenant and Storage behavioral matrix.
- Browser: same-project, foreign-project, foreign-tenant and evidence-owner paths.
- Owner: authorize test identities and storage mutation scope in isolated environment.
- Blockers: behavioral matrix incomplete; do not reopen protected CC-01 or modify policies in discovery.

### §11.4 — Production Measurement Chain
- Current: PARTIAL.
- Code flow verified: `src/pages/WaterProductionPage.tsx`: MeterCamera L598/614, OCR L251–252, capture RPC L333, cycle start L382, cycle stop L417; operational-cycle test.
- Auto: isolated fixture-based complete production flow and governed reporting.
- Browser: real camera, OCR, GPS, timestamps and evidence linkage.
- Owner: authorize test device, meter, project and operator.
- Blockers: no recent field execution on deployed release.

### §11.8 — Authenticated E2E Coverage
- Current: PARTIAL.
- Inventory: 45 declarations (5 files), counted statically at baseline; no new runtime run.
- Coverage: 7/7 areas mapped, several partial or mocked.
- Auto: isolated Playwright and SQL contracts; explicitly test customer-status RPC and legacy/offline client retirement.
- Browser: authenticated acceptance across seven areas on approved environment, including offline/reconnect paths.
- Owner: provide authorized test identities, devices and fixtures.
- Blockers: no authenticated browser sessions in discovery; OBS-T06-05 component 2 remains deferred here.

### §11.9 — Independent Blockers
- Current: PARTIAL.
- Reference: `docs/g7/11_GO_NO_GO_CRITERIA.md`, prior CC-03 evidence and final readiness report.
- Auto: reconcile test, backup/restore, deployment and decision evidence.
- Browser: UAT and operational acceptance.
- Owner: confirm applicable scoped waivers and institutional sign-off; historical waivers are not blanket release authorization.
- Blockers: independent verification incomplete.

## E2E Coverage Matrix (§11.8)

| Area | Source coverage | File / lines | Production acceptance |
|------|---------|------|-------|
| Central governance | Exists | operational-cycle:315; onboarding:178; g8-remediation:424 | Unverified |
| Project users | Exists | onboarding:95,136,244; mrx-browser-runtime:406,459,664,698 | Unverified |
| Camera/GPS | Partial | operational-cycle:315; mrx-browser-runtime:634 | Physical GPS unverified |
| Storage | Exists | operational-cycle:449–457; mrx-browser-runtime:216,243,326,634 | Live matrix unverified |
| Billing/collection | Partial | period-closure:25; g8-remediation:287,317,373 | Full collection flow unverified |
| Reporting | Exists | operational-cycle:315; period-closure:25; g8-remediation:441,468 | Unverified |
| Password recovery | Mocked | onboarding:83 | Live recovery unverified |

| File | Static declarations |
|------|---------------------|
| tests/e2e/operational-cycle.spec.ts | 1 |
| tests/e2e/period-closure.spec.ts | 1 |
| tests/mrx-browser/mrx-browser-runtime.spec.ts | 16 |
| tests/onboarding/g8-remediation.spec.ts | 16 |
| tests/onboarding/onboarding.spec.ts | 11 |
| Total | 45 |

Harness files: tests/mrx-browser/harness.ts, harness.html. Fixtures: tests/fixtures/production-meter-start.png, production-meter-stop.png. No separate root e2e/ directory in the baseline tree. Test counts are static declarations; scenarios overlap areas, not additive. Four Playwright configurations use local Vite/harness or mocked endpoints; this does not establish production runtime acceptance.

## Verification Matrix

| Gap | Auto | Browser | Owner | State |
|-----|------|---------|-------|-------|
| §12.2 | Required | Required | As needed | Partial |
| §11.6 | Required | Required | Required | Unverified |
| §2.5 | Required | Required | Required | Partial |
| §11.4 | Required | Required | Required | Partial |
| §11.8 | Required | Required | Required | Partial |
| §11.9 | Required | Required | Required | Partial |

## Execution Plan

- CC03-WP01: Deployment identity & HTTP
- CC03-WP02: Isolated acceptance environment
- CC03-WP03: Authorization & Storage behavioral matrix
- CC03-WP04: Field measurement & authenticated E2E
- CC03-WP05: Password recovery
- CC03-WP06: Independent acceptance gate

## Dependencies and real blockers

Approved origins and fresh HTTP evidence; isolated environment; authorized identities, device and meter fixtures; mailbox and redirect configuration evidence; full behavioral matrix, independent backup/restore and release-blocker evidence, UAT sign-off. Production remains read-only unless separately authorized. No closure implied by this plan.

## Effort

UNVERIFIED — NOT ESTIMATED (insufficient data).

## Radical Fix Assessment

- New confirmed defects in the preceding CC-03 discovery: 0
- Gaps requiring further evidence: 6
- Radical remediation required by verified CC-03 findings: 0
- Separately reported TICKET-07 is deferred to CC-02, not counted as a new CC-03 defect.

If a defect is established, open a ticket; root cause only, no symptom patching. Follow OWASP Top 10:2025, NIST CSF 2.0, ISO 27001:2022, OWASP ASVS 5.0 and NIST SSDF; impact/dependency analysis, rollback and tests required. Escalate if only patching is possible. No compliance certification claimed.

## Out of Scope

- §3.7 (credential values)
- §10.4, §12.1 (Owner decisions)
- §11.1 (CC-04)
- §10.2, §10.3 (TICKET-05)
- TICKET-07 remediation (CC-02)
- Protected WP-DEEP-03, CC-05, CC-01, TICKET-06 implementation, A3, 067, PostGIS, DEC-RM-09 and existing closures.

Conformance retained: 50/76 (1250/19%). No new contract clause closure counted.

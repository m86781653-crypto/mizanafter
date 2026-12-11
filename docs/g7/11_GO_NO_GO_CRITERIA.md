# Go/No-Go Criteria

## Automatic NO-GO (any single FAIL blocks deployment)

- [ ] Any 03_BACKUP_STRATEGY step failed.
- [ ] Any 07_CANARY_E2E_PLAN scenario failed.
- [ ] Any 08_T17_MANUAL_UI_SCRIPT test failed.
- [ ] R2 is malformed.
- [ ] OBS-02 has not been acknowledged by the Owner.
- [ ] On-call coverage has not been confirmed for 72 hours.
- [ ] Production has active users during the deploy window.

## Conditional GO (Owner may accept with documented rationale)

- [ ] track_functions=none means no RPC baseline. Accepting the Greenfield monitoring model requires a recorded decision under 04_MONITORING_PLAN.
- [ ] OBS-02 is unresolved. Record acceptance of the read-only state for project 9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0.

## Required GO (all must be 100% PASS)

- [ ] 09_PRE_DEPLOYMENT_CHECKLIST operational prerequisites complete.
- [ ] 06_COMMUNICATION_PLAN T-24h notification sent.
- [ ] Backup verified and restore-tested.
- [ ] Rollback decision matrix briefed to the on-call engineer.
- [ ] Platform Admin signature recorded.
- [ ] Separate Owner Deployment Approval is signed and recorded below.

## Deployment window

- Target: Friday, 2026-12-18, 02:00–03:00 Aden time.
- Avoid: Sunday–Thursday, 08:00–18:00 Aden time.
- Keep a buffer of at least 30 minutes before the next business activity.

## Final gate (verbal, on record after signatures)

Owner to Platform Admin: “We are go. Confirm rollback readiness.”

Platform Admin: “Rollback ready. Executing 01_DEPLOYMENT_SEQUENCE.”

## Document Approval Signature (RECORDED)

- Name: Mofeed Al-Salami / مفيد السلامي
- Date: 2026-12-12
- Decision: GO-DOC
- Scope: OPS-ROLE-UNIFIED-FIX-DESIGN-01 v2.2 — Documentation Package
- Baseline: EVID-OPS-427 (ZERO) and EVID-OPS-428 (Greenfield)
- Note: The Owner approved all 11 G7 documents as a package for staging preparation. Staging execution is a separate authorization. Production deployment additionally requires the staging canary and T17 passes, verified restore, Platform Admin signature and the signed Owner decision below.

## Deployment Approval Signatures (Dual-Signer)

**Status: PENDING.**

| | Owner | Platform Admin |
|---|---|---|
| Name | Mofeed Al-Salami / مفيد السلامي | Nizar Al-Salami / نزار السلامي |
| Signature | ____________________ | ____________________ |
| Date | ____________ | ____________ |
| Decision | GO-DEPLOY / NO-GO | GO-DEPLOY / NO-GO |

Both signers must record GO-DEPLOY before executing [01_DEPLOYMENT_SEQUENCE](01_DEPLOYMENT_SEQUENCE.md). A NO-GO decision or a missing signature blocks deployment.

### Deployment evidence

- Staging canary report: ____________
- T17 verification: ____________
- Approved recovery evidence: ____________
- Notice delivery and monitoring readiness: ____________

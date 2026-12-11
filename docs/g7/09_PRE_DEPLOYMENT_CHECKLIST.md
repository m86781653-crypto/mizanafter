# Pre-Deployment Checklist

## Documentation

- [x] Owner Document Approval recorded for the 11 G7 documents (Mofeed Al-Salami).
- [x] Deployment log template created ([log](deployment-log-2026-12-12.md)).
- [x] Owner-supplied baseline attached ([EVID-OPS-427](EVID-OPS-427_SUMMARY.md) and [EVID-OPS-428](EVID-OPS-428_SUMMARY.md)).

## Backup

- [x] WAL archiving verified by EVID-OPS-429 (435 archived segments, 0 failures).
- [x] Logical backup taken (EVID-OPS-431), held by the Owner outside Git.
- [ ] Snapshot A (pg_dump) — DEFERRED. The work order count was zero, and R1, R2 and R3 were rehearsed.
- [ ] Snapshot B (PITR checkpoint). PITR is disabled. The Owner accepted the logical backup, WAL archiving and R1/R2/R3 rehearsal for G7.
- [ ] Snapshot C (schema-only) — DEFERRED for the same zero-work-order baseline and rollback rehearsal.
- [ ] Staging restore test passed.

## Staging verification

- [x] G7.C isolated local canary in Chromium: 7/7 PASS.
- [x] G7.C isolated local T17 in Chromium: 6/6 PASS. See the [local verification report](STAGING_CANARY_AND_T17_REPORT.md).

- [x] Firefox deferred to post-deploy monitoring (Owner decision, 2026-12-12).
- Process note: G7.C local full-stack tests were executed prior to explicit staging authorization; local-only, zero production impact.

- [x] 07_CANARY_E2E_PLAN: all seven scenarios PASS on G7.I local staging.
- [x] 08_T17_MANUAL_UI_SCRIPT: all six authorized Chromium cases PASS under the accepted harness scope for T17.1/T17.2.
- [x] Zero new pgTAP regressions against the pre-G6 baseline. Contracts 081, 084 and ACL passed all 34 targeted assertions. The full CLI run retains the same six nonpassing files on both databases. See the [G7.I results](A3_ISOLATION_NOTE.md#g7i-verification).

## Rollback readiness

- [x] R1 present and syntax checked in local G6 rehearsal.
- [x] R2 present and fully commented with the DATA LOSS warning intact.
- [x] R3 present and syntax checked in local G6 rehearsal.
- [x] R1, R2, R3 and R3a rollback SQL verified locally. See [environment readiness](ENV_READINESS.md).
- [x] R2 emergency criteria approved by the Owner (2026-12-12).
- [ ] Backup verification allows R2 execution if needed.

## Communication

- [ ] T-24h notification sent — WAIVED by the Owner.
- [ ] Ops channel members briefed.
- [ ] OBS-02 disclosed in the notification — notification waived by the Owner.
- [ ] On-call rotation confirmed for the 72-hour observation window.

## Notification Channels

- [x] Notification channels waived by the Owner. Email and WhatsApp pre-deployment notifications are waived.
- [x] Backup strategy accepted: WAL archiving (EVID-OPS-429) and logical JSON backup (EVID-OPS-431), held by the Owner.
- [x] Single-signer exception authorized by the Owner. The Platform Admin signature is waived.
- [ ] Email webhook configured — WAIVED by the Owner.
- [ ] WhatsApp group created — WAIVED by the Owner.

## Monitoring

- [x] Dashboard setup documented in [04a](04a_MONITORING_DASHBOARDS_CONFIG.md).
- [x] Alert setup documented in [04b](04b_ALERTS_CONFIG.md).
- [x] Alternate baseline query uses `public.audit_logs.action`.
- [ ] Dashboards live and verified.
- [ ] Automated alerts live and verified by receipt — WAIVED by the Owner.
- [x] Owner will review the audit log hourly for the first 24 hours after deployment.

## Environment

- [ ] Production connection configuration verified in the separately authorized window.
- [x] Local migration runner ready. See [environment readiness](ENV_READINESS.md).
- [ ] Active users and affected write paths checked in the maintenance window.
- [x] Owner revised the deployment window on 2026-12-12. Execute immediately after the G7.L1 commit and a successful pre-flight.
- [ ] Maintenance window announced — WAIVED by the Owner.

## Known-state acknowledgments

- [x] Zero Backfill reconfirmed (0 work orders).
- [x] Production schema recorded as idle since ledger version `20261209200802` (2026-12-09), per the Owner-supplied G7.G evidence.
- [x] OBS-01 (track_functions=none): use logs and audit events for monitoring.
- [x] OBS-02 (archived tenant with active project 9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0): read-only state expected under the approved baseline.
- [x] OBS-03 (viewer in archived tenant): no action.

## Go/No-Go decision

- [ ] Operational prerequisites above complete.
- [x] Owner Document Approval recorded in 11_GO_NO_GO_CRITERIA.md.

## Signatures

- [x] Owner authorization: direct instruction, 2026-12-12.
- [x] Platform Admin signature waived by the Owner.
- [ ] Platform Admin signature on file — WAIVED by the Owner.

See [the recorded authorization](11_GO_NO_GO_CRITERIA.md#deployment-approval-owner-authorization--recorded).

## Production Deployment

- [x] All four migrations applied to production.
- [x] Post-deployment verification Q0–Q7 passed.
- [x] Production migration versions recorded in the [migration register](14_MIGRATION_VERSION_LOG.md).

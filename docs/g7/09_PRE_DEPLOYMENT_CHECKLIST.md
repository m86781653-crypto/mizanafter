# Pre-Deployment Checklist

## Documentation

- [x] Owner Document Approval recorded for the 11 G7 documents (Mofeed Al-Salami).
- [x] Deployment log template created ([log](deployment-log-2026-12-12.md)).
- [x] Owner-supplied baseline attached ([EVID-OPS-427](EVID-OPS-427_SUMMARY.md) and [EVID-OPS-428](EVID-OPS-428_SUMMARY.md)).

## Backup

- [ ] Snapshot A (pg_dump) created and verified restorable.
- [ ] Snapshot B (PITR checkpoint) recorded.
- [ ] Snapshot C (schema-only) saved.
- [ ] Staging restore test passed.

## Staging verification

- [x] G7.C isolated local canary in Chromium: 7/7 PASS.
- [x] G7.C isolated local T17 in Chromium: 6/6 PASS. See the [local verification report](STAGING_CANARY_AND_T17_REPORT.md).

- Firefox status: Deferred to post-deploy manual verification / post-deploy monitoring (Owner decision required).
- Process note: G7.C local full-stack tests were executed prior to explicit staging authorization; local-only, zero production impact.

- [ ] 07_CANARY_E2E_PLAN: all seven scenarios PASS.
- [ ] 08_T17_MANUAL_UI_SCRIPT: all six tests PASS on both browsers.
- [ ] Zero regressions in the existing pgTAP suite.

## Rollback readiness

- [x] R1 present and syntax checked in local G6 rehearsal.
- [x] R2 present and fully commented with the DATA LOSS warning intact.
- [x] R3 present and syntax checked in local G6 rehearsal.
- [ ] Owner has signed off on R2 emergency criteria.
- [ ] Backup verification allows R2 execution if needed.

## Communication

- [ ] T-24h notification sent to PMs and OMs of the three active tenants.
- [ ] Ops channel members briefed.
- [ ] OBS-02 disclosed in the notification.
- [ ] On-call rotation confirmed for the 72-hour observation window.

## Monitoring

- [ ] 04_MONITORING_PLAN dashboards live.
- [ ] Alerts wired to Slack, email and SMS as planned.
- [ ] Audit query verified as an alternate baseline.

## Environment

- [ ] Production connection configuration verified in the separately authorized window.
- [ ] Migration runner ready.
- [ ] Active users and affected write paths checked in the maintenance window.
- [ ] Maintenance window announced and accepted.

## Known-state acknowledgments

- [x] OBS-01 (track_functions=none): use logs and audit events for monitoring.
- [x] OBS-02 (archived tenant with active project 9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0): read-only state expected under the approved baseline.
- [x] OBS-03 (viewer in archived tenant): no action.

## Go/No-Go decision

- [ ] Operational prerequisites above complete.
- [x] Owner Document Approval recorded in 11_GO_NO_GO_CRITERIA.md.
- [ ] Separate Owner Deployment Approval after staging PASS.
- [ ] Platform Admin signature recorded.

After recorded GO-DEPLOY, follow 01_DEPLOYMENT_SEQUENCE.

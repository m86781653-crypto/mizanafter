# Communication Plan — Deployment

Use the [ready-to-copy templates](06a_COMMUNICATION_TEMPLATES.md). The deployment-day timings and send gates are in the [runbook](13_DEPLOYMENT_DAY_RUNBOOK.md).

## T-24h (day before)

Audience: PMs and OMs in the three active tenants.

Channel: Automated email and a manual WhatsApp message from the Owner.

> Scheduled maintenance: <date> 02:00–03:00 Aden time.
> Work order creation and assignment may be temporarily unavailable.
> After maintenance, select a technician from the list when assigning a work order.
> Please report any issues to <contact>.

## T-1h

Audience: On-call engineer, Platform Admin, Owner.

Channel: Manual WhatsApp update from the Owner.

> Deployment starting in 1 hour. All pre-checks have passed.

## T-0 (start)

Audience: Same.

> M1 deployment starting. Updates every 15 minutes.

## During (every 15 minutes or at phase gates)

- “M1 applied. V1.1–V1.5 passed. Continuing to M2.”
- “M2 applied. V2.1–V2.7 passed. Continuing to M3.”
- “M3 applied. V3.1–V3.5 passed. Deployment successful.”
- On failure, give the failed check, confirmed state and recorded containment or rollback decision.

## T+30 minutes (success)

Audience: Affected users and ops.

> Maintenance complete. The new assignment workflow is live. Select a technician from the list when assigning a work order. If you experience issues, contact <contact>.

## T+30 minutes (rollback)

Audience: Affected users and ops.

> Maintenance rolled back. We will reschedule after root cause analysis.

Include the verified recovery state and any confirmed data impact. State “No data loss” only after verification.

## T+72h (end of observation)

Audience: Affected users and ops.

> The 72-hour observation window has closed. Deployment is complete.

Send the closure message after checking incident status and attach any verified exceptions.

## Known issue disclosure (T-24h)

> OBS-02: Active project 9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0 belongs to an archived tenant. The approved baseline expects this project to be read-only after the update. No user action is required.

## Post-deployment log

Maintain `docs/g7/deployment-log-<date>.md` during the separately authorized execution. Record message timestamps, verification results and anomalies.

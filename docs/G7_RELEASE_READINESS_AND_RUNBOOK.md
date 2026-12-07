# G7 Release Readiness and Runbook

**Assessment date:** 2026-12-07 (Asia/Riyadh)
**Release candidate:** `54c3ecec4e574869bd0c523b71b58d7ce0fc2316`
**G7:** Not Passed · **G8:** Not Passed · **Gate G:** Blocked / Out of Scope

This assessment records owner-supplied Production closure results, GitHub evidence and repository procedures. It authorizes no deployment, Production database access, restore, or rollback. The release candidate identifies the application build under review. The documentation update has its own Git SHA.

## G7 acceptance matrix

The product reference calls for a release that can be monitored and rolled back, with independent review, an evidence pack, a rollback plan and clear continuity. The execution contract adds deployment verification, reproducible release and rollback, risk ownership and a release decision. The working delivery criteria and recovery/UAT checks are defined in the [master reference §18](mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md#بوابة-7--الإطلاق), [execution contract §§12–13](mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md#12-phase-9--evidence-package), [production delivery contract](MIZAN-PRODUCTION-DELIVERY-CONTRACT.md), [WP-09](MIZAN_COMPLETION_WORKPLAN_2026-12-04.md#wp-09--operational-readiness-and-delivery-acceptance-read-only--documentation--2026-12-05) and [UAT checklist §§6–8](UAT_CHECKLIST.md#6-backup-restore-and-recovery).

| Criterion | Status | Evidence or outstanding acceptance |
| --- | --- | --- |
| Candidate build, tests and security regression checks | **Met for the candidate** | [MIZAN CI](https://github.com/m86781653-crypto/mizanafter/actions/runs/47878857054), [database-contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/47878865289) and [A3 independent contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/47878857126) passed on the candidate SHA. |
| A3 and §6 Production migration reconciliation | **Met for the reported scope** | Owner records A3 **28/28** and §6 **29/29**. Retain the source SHA and recorded version for each in the release manifest. |
| Evidence pack, risk ownership and independent review | **Partial** | [Delivery Pack](../DELIVERY_PACK.md), [Known Issues](KNOWN_ISSUES.md) and this matrix identify the evidence and gaps. Release owner must assign named owners for open items and an independent reviewer must sign the release evidence and exceptions. |
| Frontend deployment identity and database/application compatibility | **Open** | GitHub reports blocked Vercel deployments for the candidate. Hosting operator must identify the authoritative Production project/domain and deployed SHA; release reviewer must verify frontend/backend pairing. |
| Post-deploy health, integration telemetry and monitoring | **Open** | Operations owner must record authenticated smoke results and baseline/post-deploy health, then demonstrate alert delivery, routing and acknowledgement. |
| Incident response and access recovery | **Partial** | Decision flow below is documented. Operations owner must demonstrate escalation, account recovery and authorized recovery access in a rehearsal. |
| Backup retention, restore and continuity | **Open** | Backup operator must supply artifact/retention evidence and a successful isolated restore within approved RPO/RTO. A backup listing alone supplies no restore result. |
| Rollback and release decision | **Partial** | A3 SQL artifact and its isolated rehearsal are traceable. Full release rollback, including the frontend and §6 data preservation, needs a timed rehearsal with operators and an explicit release decision. |

## Release parity

| Surface | Reference | Observed state |
| --- | --- | --- |
| GitHub application | [`54c3ecec4e574869bd0c523b71b58d7ce0fc2316`](https://github.com/m86781653-crypto/mizanafter/commit/54c3ecec4e574869bd0c523b71b58d7ce0fc2316) | Source and candidate CI identified. |
| Supabase Production `dofteozulbjwnzofcfmo`, A3 | Source `0ffd9f854b199111e5a08cfa50c27e831701072d`; recorded version `20261207165728` | Owner-reported **CLOSED / PASS**, 28/28. Source is the A3 compatibility migration, not the deferred historical migration. |
| Supabase Production `dofteozulbjwnzofcfmo`, §6 | Candidate source SHA above; recorded version `20261207174402` | Owner-reported **CLOSED / PASS**, 29/29. Closure points to the period-closure migration. |
| Vercel frontend | [GitHub combined status for the candidate](https://api.github.com/repos/m86781653-crypto/mizanafter/commits/54c3ecec4e574869bd0c523b71b58d7ce0fc2316/status) | All three contexts (`mizanafter`, `mizanafter-gojh`, `mizanafterv1`) recorded **Deployment was blocked** on 2026-12-07. Live deployment ID, active domain, deployed SHA and backend pairing remain unverified. |

Recorded migration versions identify Production ledger entries; repository filenames identify source SQL. Database closure evidence does not establish the Vercel deployment or field acceptance.

## Release and rollback runbook

1. **Before release:** Assign the release lead, independent reviewer, hosting/database operators and incident contact. Record the approved SHA, deployment and migration identifiers, authoritative domains and environments, current working deployment ID, release window and abort criteria. Attach the validated backup/restore and rollback rehearsal. Hold release for a missing or incompatible deployment mapping, missing recovery evidence, failed critical checks or absent owner approval.
2. **Rehearse in isolation:** Deploy the candidate to an isolated target and execute authenticated sign-in, project isolation, Storage/capture, reported production, payment approval, immutable period closure and opening lineage. Compare expected data and errors against independent fixture values. Rehearse rollback of the frontend to the last compatible build and verify the target schema can continue serving it. Preserve already-closed periods and approved payments in the rehearsal.
3. **Execute only in an authorized release window:** Verify the target identity and recovery point, promote the reviewed frontend artifact, record its deployment ID/SHA/domain, and run the approved least-privilege smoke cases. Observe previously agreed error, latency, authorization and reconciliation thresholds. Record times in UTC with the operating timezone where relevant. On a critical failure, stop progression and invoke incident triage.
4. **Frontend rollback:** Use the approved last working deployment ID after confirming schema/API compatibility. Keep the incident and release records, then repeat authenticated smoke, data reconciliation and alert checks. If no compatible deployment is proven, keep the release stopped for the incident lead and database operator to decide on the recovery path.
5. **A3 database rollback:** The approved [A3 SQL rollback file](../supabase/rollbacks/20261207180000_a3_rls_compatibility_rollback.sql) is Git blob `abc7126c5459f016bb536c5930217c24bab3103f`. Verify with `git hash-object supabase/rollbacks/20261207180000_a3_rls_compatibility_rollback.sql`. It requires the captured pre-apply catalog and installed baseline in `private.a3_compatibility_policy_backup`. In an isolated rehearsal, confirm exact catalog/grant expectations before and after, including the audit INSERT boundary and WP-05/06/07. On lock timeout, drift, missing backup or unexpected grants, stop and retain evidence. A successful script consumes the policy-backup table. This artifact reverses A3 policies only. It provides no §6, data, ledger or frontend rollback. Section §6 recovery requires a separately reviewed data-preserving procedure, with existing immutable closures and lineage reconciled before service resumes.
6. **Complete or abort:** The release lead records the decision, evidence links, residual risks, named owners, communication and handover. Production authorization remains separate from technical or field acceptance.

## Monitoring, logging and incident response

| Signal to baseline and alert on | Responsible function | Evidence to retain |
| --- | --- | --- |
| Vercel deployment outcome, domain routing, HTTP errors and response latency | Hosting operator | Deployment ID/SHA, redacted time series and tested alert destination |
| Supabase Auth, database, Storage and Edge errors/latency; database resource saturation, connection and lock pressure | Database/platform operator | Environment, timestamps, aggregate metrics and alert acknowledgement |
| Authenticated synthetic sign-in and project scope, upload/sync failures, production/report reconciliation, payment and closure outcomes | Application operator | Synthetic case ID, actor role, sanitized correlation ID and result |
| Unexpected cross-project visibility, lost evidence, missing or inconsistent closure/audit lineage | Incident lead and security owner | Severity, affected scope, preserved audit references and containment decision |

Before release, approve thresholds, sampling cadence, retention/access and on-call routing for the named operators. Test delivery and acknowledgement in isolation. For suspected isolation failure, data loss or unreconciled finance, stop the affected release/workflow and escalate immediately to the incident lead. Capture deployment SHA, time, error class and correlation IDs; restrict logs to authorized staff and omit credentials, tokens, personal data and field evidence from the handover record. Compare the last good release, contain the failure, and select rollback or forward recovery using the approved plan. Repeat smoke and reconciliation, record reopening criteria, and assign follow-up owners in the post-incident review.

## Backup, restore and RPO/RTO

- **Inventory:** Obtain the provider backup schedule, latest successful recovery point, PITR availability if configured, retention, encryption/access records and the database/Storage coverage manifest. Include referenced evidence objects and the approved method for recreating Auth/Edge/configuration dependencies. Record artifact identifiers/checksums and access without copying secrets into Git.
- **Targets:** The owner must approve an RPO (maximum tolerable data loss) and RTO (maximum tolerable recovery time) before signing G7. Both targets and achieved measures are **pending**.
- **Isolated rehearsal:** Restore to a segregated target with live integrations and outbound effects disabled. Verify the migration ledger, project/user links, RLS and grants, invoice/payment reconciliation, period closures and predecessor/carry-forward links, and associated Storage objects. Run authenticated operating and negative-isolation smoke with approved test identities.
- **Evidence:** Measure RPO as the gap from simulated interruption to the last recoverable committed point. Measure RTO from the declared incident to restored service passing verification. Record start/end timestamps, reconciled counts, failed checks, exceptions and independent sign-off. Compare with targets before approving continuity. See the [WP-09 rehearsal plan](MIZAN_COMPLETION_WORKPLAN_2026-12-04.md#94-proposed-isolated-restore-and-rollback-rehearsal--not-authorized-or-executed).

## G8 — UAT and handover checklist

G8 requires executed field UAT against an identified release, disposition of defects and exceptions, acceptance by authorized customer representatives and acknowledged knowledge transfer. The following checks are pending independently for each project. Record approved environment/build, operator role, date, expected/observed result, sanitized evidence and defect ID. Use the [UAT acceptance record](UAT_CHECKLIST.md#execution-record) and [WP-09 scenario mapping](MIZAN_COMPLETION_WORKPLAN_2026-12-04.md#95-uat-scenarios-and-traceability).

| Field acceptance check | المسراخ | النشمة |
| --- | --- | --- |
| Sign-in/recovery, authorized project visibility and denied cross-project access | Pending | Pending |
| Daily operations and camera capture, meter identity, production start/stop, evidence and report reconciliation | Pending | Pending |
| Fault/interruption and work order, restoration, invoice/payment approval and reconciled balance | Pending | Pending |
| Period close, fixed historical result after live change, traceable next opening and carry-forward | Pending | Pending |
| Offline capture, reconnect, evidence retention, conflict and duplicate retry behavior | Pending | Pending |
| Report periods and exports, Arabic/RTL, supported devices, accessibility and expected performance | Pending | Pending |
| Operator walkthrough of backup/restore evidence, alerts, incident contacts and rollback, plus training and support transfer | Pending | Pending |
| Critical defects resolved or disposition approved, exceptions recorded, acceptance signed by authorized representative and handover acknowledged | Pending | Pending |

Record one dated acceptance decision per project, the approving role and evidence location, the named support owner, delivered materials, training attendance and acknowledgement. Transfer any credentials through the approved secret-management channel. Keep release authorization in its own decision record.

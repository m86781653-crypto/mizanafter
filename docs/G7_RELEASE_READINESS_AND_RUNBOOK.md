# G7 Release Readiness and Runbook

**Assessment date:** 2026-12-07 (Asia/Riyadh)
**Approved Production release:** `88ffb78267fb9c76c1ae87736d2e5a607b3f2821`
**G7 — Release Readiness:** CLOSED / PASS (Owner Approved)

**G8 — UAT & Handover:** OPEN / Ready for Field Execution

**Gate G — Portfolio / IWA:** Blocked / Out of Scope

This assessment records owner-supplied Production closure results, GitHub evidence and repository procedures. It authorizes no deployment, Production database access, restore, or rollback. The owner approved G7 closure and opened G8 after confirming Production release parity. The approved deployment SHA and the documentation update SHA are recorded separately.

## G7 acceptance matrix

The product reference calls for a release that can be monitored and rolled back, with independent review, an evidence pack, a rollback plan and clear continuity. The execution contract adds deployment verification, reproducible release and rollback, risk ownership and a release decision. The working delivery criteria and recovery/UAT checks are defined in the [master reference §18](mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md#بوابة-7--الإطلاق), [execution contract §§12–13](mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md#12-phase-9--evidence-package), [production delivery contract](MIZAN-PRODUCTION-DELIVERY-CONTRACT.md), [WP-09](MIZAN_COMPLETION_WORKPLAN_2026-12-04.md#wp-09--operational-readiness-and-delivery-acceptance-read-only--documentation--2026-12-05) and [UAT checklist §§6–8](UAT_CHECKLIST.md#6-backup-restore-and-recovery).

| Criterion | Status | Evidence or outstanding acceptance |
| --- | --- | --- |
| Build, tests and security regression evidence | **Passed at the hardening baseline** | [MIZAN CI](https://github.com/m86781653-crypto/mizanafter/actions/runs/47893390004), [database-contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/47893390116/attempts/2) and [A3 independent contract](https://github.com/m86781653-crypto/mizanafter/actions/runs/47893389992) passed on hardening SHA `7ae62a5ca9c69ee5b338ea1d813dc79d19e4fe1c`. |
| A3, §6 and G7 ACL migration reconciliation | **Met for the reported scope** | Owner records A3 **28/28**, §6 **29/29**, G7 ACL closure version `20261207185627`, 8/8 user links and 98 A3 public policies. PostGIS remains an owner-accepted platform-managed constraint. |
| Evidence pack, risk ownership and independent review | **Partial** | [Delivery Pack](../DELIVERY_PACK.md), [Known Issues](KNOWN_ISSUES.md) and this matrix identify the evidence and gaps. Release owner must assign named owners for open items and an independent reviewer must sign the release evidence and exceptions. |
| Frontend deployment identity and database/application compatibility | **Owner confirmed** | Vercel `mizanafterv1.vercel.app` is `READY` for GitHub SHA `88ffb78267fb9c76c1ae87736d2e5a607b3f2821` and paired with Supabase Production `dofteozulbjwnzofcfmo`. |
| Post-deploy health, integration telemetry and monitoring | **Open** | Operations owner must record authenticated smoke results and baseline/post-deploy health, then demonstrate alert delivery, routing and acknowledgement. |
| Incident response and access recovery | **Partial** | Decision flow below is documented. Operations owner must demonstrate escalation, account recovery and authorized recovery access in a rehearsal. |
| Backup retention, restore and continuity | **Partial** | Scheduled encrypted backup and synthetic drill are implemented. The owner approved RPO 24h / RTO 2h. First real-source encrypted archive, restoration evidence and broader service continuity remain pending. |
| Rollback and release decision | **Partial** | A3 SQL artifact and its isolated rehearsal are traceable. Full release rollback, including the frontend and §6 data preservation, needs a timed rehearsal with operators as operational follow-up. The owner has approved the release decision. |

Operational evidence still pending in this matrix is tracked as follow-up. The gate status reflects the owner’s approval; it does not certify that each separate drill has been executed.

## Release parity

| Surface | Reference | Observed state |
| --- | --- | --- |
| GitHub application | [`88ffb78267fb9c76c1ae87736d2e5a607b3f2821`](https://github.com/m86781653-crypto/mizanafter/commit/88ffb78267fb9c76c1ae87736d2e5a607b3f2821) | Owner-confirmed deployed source on `main`. |
| Supabase Production `dofteozulbjwnzofcfmo`, A3 | Source `0ffd9f854b199111e5a08cfa50c27e831701072d`; recorded version `20261207165728` | Owner-reported **CLOSED / PASS**, 28/28. Source is the A3 compatibility migration, not the deferred historical migration. |
| Supabase Production `dofteozulbjwnzofcfmo`, §6 | Source `54c3ecec4e574869bd0c523b71b58d7ce0fc2316`; recorded version `20261207174402` | Owner-reported **CLOSED / PASS**, 29/29. Closure points to the period-closure migration. |
| Supabase Production `dofteozulbjwnzofcfmo`, G7 | [Hardening source](../supabase/migrations/20261207223000_g7_security_hardening.sql); recorded version `20261207185627` | Owner-reported **CLOSED** for Auth Hook and Provisioning RPC exposure, with 8/8 links and 98 policies preserved. |
| Vercel frontend | [`mizanafterv1.vercel.app`](https://mizanafterv1.vercel.app) | **READY**, owner-confirmed on `88ffb78267fb9c76c1ae87736d2e5a607b3f2821` and paired with Production Supabase. |

**PostGIS disposition:** The owner accepted Supabase Free's `supabase_admin` ownership of `public.spatial_ref_sys` and `st_estimatedextent` as a **Platform-Managed Extension Constraint**. Track residual extension privileges in the platform evidence; the application ACL closure applies to Auth Hook and Provisioning.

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

### P1-13 escalation and access recovery rehearsal

Use a synthetic incident in isolation. The incident lead records a UTC timeline, affected scope, last trusted deployment and sanitized evidence references. Stop affected writes for suspected isolation or integrity loss. Route the alert to the security owner and responsible operator above. Record acknowledgement and escalate to the designated alternate if the primary cannot respond. Keep the service contained if the recovery operator or authority cannot be verified.

1. Simulate loss of operator access. Verify the operator through the approved recovery contact, require recorded authorization and recover a named least-privilege account using the provider recovery process. Revoke the old sessions, re-establish MFA and verify both intended access and denial outside the approved scope. Never put passwords, tokens or recovery codes in the record.
2. For a synthetic restore run `DR_MODE=fixture bash scripts/ci/backup-dr.sh`. Record exit code, drill duration and recovery point age. On any integrity, restore or objective failure, keep writes stopped and escalate. A fixture run grants no restore authority. [R2 approval and stop rules](g7/02_R2_EMERGENCY_RUNBOOK.md) still apply.
3. Before reopening, record sign-in, tenant isolation, evidence integrity, payment and closure reconciliation, alert health, revocation of temporary access and the incident lead's decision. On a failed or missing check, keep the affected scope closed. Notify affected operators and assign review actions.

Retain the acknowledgement, authorization, access checks, recovery output and reopening decision separately. A successful fixture exercises the backup and restore path only. Human escalation, account recovery and service reopening require their own witnessed rehearsal.

## Backup, restore and RPO/RTO

**Approved objectives:** RPO **24 hours**, RTO **2 hours**. These are targets. No real-source achieved metric has been recorded by this package.

1. **Configure.** On the repository default branch, set repository secrets `SUPABASE_DB_URL` and `BACKUP_GPG_PASSPHRASE`. The legacy passphrase secret remains a fallback. Set both `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` for Storage backup. Use the approved dump connection with TLS and a role that can read the required database objects. Use a direct connection or Supabase **session** pooler; select the reachable endpoint for the runner. Use a dedicated random passphrase of at least 32 characters, stored separately from archive access. Restrict repository and artifact access; retain older decryption keys for their retained copies.
2. **Run.** [Backup and restore drill](../.github/workflows/backup-dr.yml) is scheduled daily at 01:17 UTC (04:17 Riyadh). Manual dispatch defaults to `fixture`, which ignores repository backup secrets and uses only isolated synthetic data. Manual `backup` uses the configured source. Missing DB URL or passphrase fails backup mode before connecting. Check that a successful run actually produced an archive.
3. **Retain and verify.** The workflow takes a compressed custom-format `pg_dump` of the database schema and data, then wraps it in an authenticated AES-256 GPG archive. Only the encrypted archive is uploaded, for seven days. The drill decrypts the archive, verifies its internal SHA-256 manifest, restores into a socket-only PostgreSQL container with no network, and verifies the migration, project, profile, invoice, payment and closure relations. It uses NOLOGIN role placeholders to replay database grants without copying cluster credentials or role memberships. Source superuser ownership requirements, such as event-trigger ownership, are reproduced only inside the network-isolated disposable cluster. The synthetic case also verifies amounts, predecessor linkage and a restored RLS policy. The archive is retained if encryption succeeded and restore verification later failed.
4. **Measure and respond.** The run summary records a conservative recovery point (dump start), its age at drill completion and elapsed time from decrypt to verified restore. A daily schedule alone cannot prove RPO. Monitor the latest successful archive age against 24h and act on missed/skipped runs, restore failures or retention gaps. Measure service RTO separately from incident declaration through verified application recovery; the database drill is one component. Keep archive and drill references with reviewed timestamps and results.
5. **Complete continuity coverage.** With both Storage secrets configured, the archive includes current `meter-readings` bytes, their object-key and content-type inventory and SHA-256 checksums. The drill verifies the extracted bytes. For full application recovery reconcile the restored Storage catalog, rehydrate the verified bytes through the Storage API, and verify actual evidence access. Platform settings, external secrets, cluster role memberships, custom roles' passwords and provider PITR require separate recovery. Have the operator inventory and recover those separately, identify offsite/long-term retention if needed, and rehearse browser sign-in, Storage evidence, role isolation and operational reconciliation before claiming full recovery readiness. The pinned PostgreSQL 17 Supabase restore image requires source major and extension compatibility; an incompatible source or missing permissions must be resolved before operational acceptance.

## G8 — UAT and handover checklist

**OPEN / Ready for Field Execution.** Use the approved Production deployment and assigned identities. Record each scenario independently with the environment and SHA, actor role and tenant, expected and observed results, sanitized evidence, and any defect or exception. Use the [UAT acceptance record](UAT_CHECKLIST.md#execution-record) and [WP-09 scenario mapping](MIZAN_COMPLETION_WORKPLAN_2026-12-04.md#95-uat-scenarios-and-traceability).

### Central governance — هيئة مياه الريف — تعز

- Verify that the authorized central governance user can provision the approved sub-tenants through the governed Provisioning flow. Validate the parent-child association for **مشروع مياه المسراخ** and **مشروع مياه النشمة** using existing evidence. Exercise creation only for a real authorized provisioning action or in an isolated test environment.
- Verify permitted consolidated supervisory visibility for both sub-tenants and denial of direct writes to their operational and financial workflows. This supervisory check stays within the approved governance scope. **Gate G — Portfolio / IWA remains Blocked / Out of Scope.**

### Sub-tenants — مشروع مياه المسراخ and مشروع مياه النشمة

Each project has an independent operational and financial scope. Run and record the acceptance checks separately.

| Field acceptance check | مشروع مياه المسراخ | مشروع مياه النشمة |
| --- | --- | --- |
| Sign in with assigned roles; verify operational and financial access within the project and denied cross-tenant reads and writes in both directions | Pending | Pending |
| Match the production meter, capture evidence, start and stop pumping, and reconcile measured production with the report | Pending | Pending |
| Trace fault, interruption, work order and service restoration through the operational report | Pending | Pending |
| Trace invoice and payment to approval and balance; verify separation of duties and denial of self-approval | Pending | Pending |
| Verify §6 period closure, immutable historical result after a live change, and traceable carry-forward into the following opening | Pending | Pending |
| Verify offline capture/retry, relevant exports and Arabic/RTL usability on supported field devices | Pending | Pending |
| Walk through support contacts, backup/restore, incident response and rollback; record training and handover evidence | Pending | Pending |

### Production data and formal acceptance

Use approved operational workflows and existing Production evidence. Create records only for authorized real operations. Keep synthetic scenarios, arbitrary test writes and records that cannot safely be removed in an isolated environment, especially invoices, payments and immutable period closures. Sanitize evidence and transfer credentials through the approved secret-management channel.

Close G8 with a formal signed acceptance and handover record from **هيئة مياه الريف — تعز** and the managers of **مشروع مياه المسراخ** and **مشروع مياه النشمة**. Include the dated results for each project, the disposition of defects and exceptions, delivered materials, training acknowledgement and named support ownership. G8 remains open until those approvals are recorded.

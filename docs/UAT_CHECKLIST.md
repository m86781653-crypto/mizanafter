# MIZAN AI — UAT Acceptance Checklist

**Document status:** Draft checklist; not executed and not accepted by the customer.  
**Purpose:** Practical customer acceptance evidence for the existing MIZAN AI deployment.  
**Safety boundary:** Execute only in an owner-approved non-production/UAT environment unless a specific read-only production check is explicitly authorized. Do not create test records in Production.

## Execution record

| Field | Value |
|---|---|
| Environment / URL | To be recorded by the test owner |
| Build / release identifier | To be recorded |
| Test date and timezone | To be recorded |
| Tester / customer representative | To be recorded; do not infer names |
| Test account and role | Record role only; never record passwords, tokens, or secrets |
| Evidence locations | Screenshots, sanitized logs, test IDs, and report references |
| Overall result | Not Run |

For each item, record **Pass / Fail / Blocked / Not Applicable**, evidence reference, actual result, and defect ID if applicable. A checklist item is not Passed merely because the feature or route exists.

## 1. Access, sign-in, and role boundaries

- [ ] Sign in using an approved account; verify successful session establishment and expected landing page.
- [ ] Sign out; verify protected pages require authentication.
- [ ] Verify each customer-approved role sees only its intended navigation items and actions.
- [ ] Verify a user cannot read another project/tenant's records by changing a URL, identifier, or request parameter.
- [ ] Verify unauthorized create, edit, approve, delete, and export actions are denied server-side, not merely hidden in the UI.
- [ ] Verify expired or invalid sessions are handled safely and do not expose protected data.
- [ ] Verify privileged administration functions are available only to the explicitly authorized administrative role.
- [ ] Verify denied actions produce understandable feedback without exposing secrets or internal stack traces.

**Evidence:** role-to-permission matrix, sanitized screenshots, negative authorization test results, and relevant server-side audit evidence.

## 2. Daily operations and core navigation

- [ ] Open the operational dashboard and verify displayed indicators correspond to the selected project and period.
- [ ] Navigate Pumps and verify existing pump records, status, and project association.
- [ ] Navigate Wells and verify existing well records and project association.
- [ ] Open Camera and verify the configured camera view/status is displayed, or that an unavailable camera is reported accurately.
- [ ] Navigate tanks, assets, customers, meters, and maintenance areas that are in the customer's approved scope.
- [ ] Verify search, filters, sorting, pagination, and date/period selection preserve the intended project scope.
- [ ] Verify Arabic/RTL layouts, labels, validation messages, and keyboard navigation on the agreed browsers and screen sizes.
- [ ] Verify empty, loading, error, and permission-denied states are understandable and do not present stale data as current.

**Evidence:** screenshots with environment and timestamp, representative record references, and accessibility observations. Do not expose personal or sensitive data in evidence.

## 3. Water production and consumption cycle

Run this workflow only with approved test fixtures in a non-production environment.

- [ ] Verify the approved project has the expected wells, pumps, and water-production meters configured.
- [ ] Record a test production reading with the approved timestamp, source/provenance, unit, and meter association.
- [ ] Verify validation rejects missing, malformed, out-of-range, or inconsistent readings according to the approved business rules.
- [ ] Verify duplicate submission/retry behavior does not create duplicate production records or double-count volume.
- [ ] Verify the production total for the agreed period is calculated from the accepted readings.
- [ ] Verify consumption readings for the same project and period are associated with the correct meters/customers.
- [ ] Verify production and consumption use compatible units, time boundaries, and timezone rules.
- [ ] Verify loss/waste calculations follow the approved formula and explain the selected period and source values.
- [ ] Verify corrections and approval states are traceable and restricted to authorized roles.
- [ ] Verify reports and dashboard totals reconcile with the underlying approved test records.

**Evidence:** fixture IDs, input/output values, calculation worksheet, audit trail, and expected-versus-actual results. The authoritative formula and business rules must be taken from the approved reference set, not inferred by the tester.

## 4. Offline operation and synchronization

- [ ] Confirm the supported offline scope and expected conflict policy before testing.
- [ ] In a non-production environment, load the approved test dataset and disconnect the client from the network.
- [ ] Verify only explicitly supported operations remain available offline.
- [ ] Create or update only approved offline test fixtures.
- [ ] Reconnect and verify synchronization completes with visible status and no silent data loss.
- [ ] Verify retry/idempotency behavior does not duplicate records.
- [ ] Verify concurrent edits and conflict resolution follow the approved policy.
- [ ] Verify failed synchronization remains visible and can be safely retried.
- [ ] Verify tenant/project ownership and authorization are revalidated on synchronization.
- [ ] Verify no queued operation is applied after the user's access has been revoked, where the approved design requires revalidation.

**Evidence:** offline/online timestamps, sanitized sync logs, fixture IDs, conflict outcomes, and reconciliation results.

## 5. Reports, analytics, and exports

- [ ] Verify report filters (project, period, status, and other approved dimensions) affect results correctly.
- [ ] Reconcile report totals against known test records and independently calculated expected values.
- [ ] Verify role restrictions apply to reports and exports, including direct URL/API access.
- [ ] Verify date ranges, timezone boundaries, units, rounding, and empty periods are handled consistently.
- [ ] Verify exported files match the on-screen filtered dataset and do not include unauthorized project data.
- [ ] Verify report generation failures are visible and do not silently return partial data as complete.
- [ ] Verify sensitive fields are excluded or masked according to the approved access policy.

**Evidence:** report parameters, sanitized export, reconciliation calculation, and role-specific results.

## 6. Backup, restore, and recovery

Perform only in a dedicated non-production environment with an approved backup artifact.

- [ ] Identify the backup timestamp, source environment, retention policy, and artifact integrity evidence.
- [ ] Restore into an isolated target; do not overwrite Production.
- [ ] Verify schema and migration state after restore.
- [ ] Verify representative users, project relationships, operational records, and storage references are consistent.
- [ ] Verify RLS, grants, functions, triggers, and required extensions after restore.
- [ ] Verify application connectivity and critical read workflows against the restored environment.
- [ ] Record measured recovery time and the data recovery point; compare with formally approved RTO/RPO targets.
- [ ] Verify the restored environment is isolated from production integrations and outbound side effects.
- [ ] Record restore failures, missing objects, and reconciliation differences.

**Evidence:** backup identifier/checksum, restore logs, migration inventory, reconciliation results, and measured RTO/RPO. A backup existing is not proof that restore works.

## 7. Security, accessibility, and operational readiness

- [ ] Review authorization behavior against the approved role matrix and relevant OWASP ASVS controls.
- [ ] Verify no secret keys, service-role credentials, or tokens are exposed in browser assets, logs, or exports.
- [ ] Verify security-sensitive operations are audited and audit records are access-controlled.
- [ ] Review relevant OWASP Top 10 risks for the tested flows; record scope and limitations.
- [ ] Check keyboard operation, focus visibility, labels, contrast, and RTL behavior against WCAG 2.2 applicable criteria.
- [ ] Verify monitoring and error reporting for the tested critical workflows.
- [ ] Verify documented rollback/recovery procedures are available to the responsible operators.
- [ ] Verify no unresolved critical/high-severity issue blocks the customer's agreed acceptance criteria.

These checks are evidence activities, not a certification or claim of compliance with OWASP, NIST, or WCAG.

## 8. Acceptance decision

| Acceptance criterion | Result | Evidence / defect |
|---|---|---|
| Critical daily workflows accepted | Not Run | |
| Role and project isolation accepted | Not Run | |
| Water production/consumption reconciliation accepted | Not Run | |
| Offline synchronization accepted | Not Run | |
| Reports and exports accepted | Not Run | |
| Backup restore and recovery accepted | Not Run | |
| Accessibility and supported browsers reviewed | Not Run | |
| Known issues reviewed and exceptions approved | Not Run | |
| Customer acceptance decision recorded | Not Run | |

**Customer decision:** Pending.  
**Accepted exceptions:** None recorded.  
**Release authorization:** Separate approval required; UAT acceptance alone does not authorize deployment.

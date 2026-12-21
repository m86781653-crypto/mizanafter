# MIZAN AI — Production Delivery Contract

## 1. Scope

MIZAN AI is a production platform for governance, measurement, operation and sustainability of rural water services. It is not an ERP system.

The authoritative production Supabase project is `dofteozulbjwnzofcfmo` (MIZAN AI Production).

## 2. Tenant model

- Platform Owner / Platform Administrator
- Central governance tenant: هيئة مياه الريف بمحافظة تعز
- Child tenant: one rural water project per tenant

All operational data is project-scoped. RLS, RPC authorization, Storage policies, reports, search and audit boundaries must preserve tenant isolation.

## 3. Canonical operational roles

Each child project is provisioned with exactly four operational identities:

1. `project_manager` — مدير المشروع
2. `meter_reader` — قارئ العدادات
3. `collection_officer` — المحصل
4. `operations_maintenance` — مسؤول التشغيل والصيانة

The platform administrator is a technical platform role, not a project operator.

Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs.

## 4. Segregation of duties

- Meter readers capture meter evidence; they do not approve financial records.
- Collection officers record payments; approval is controlled separately.
- Operations/maintenance executes field maintenance and interruption evidence.
- Project managers control project configuration and governed approvals.
- Central governance manages project users through scoped database RPCs.
- Direct browser writes to governed operational tables are denied where an authoritative RPC exists.

## 5. Meter identity and evidence

Subscriber meters retain two distinct identities:

- system operational meter number
- physical meter serial number

The physical serial is the field identity used with camera/OCR evidence. A meter reading must remain linked to the correct physical meter.

Production-water meters follow the same distinction. Production evidence requires:

- project/meter-scoped storage path
- photograph
- OCR-derived reading
- OCR confidence
- physical serial identity
- automatic server capture timestamp
- optional GPS evidence

## 6. Water production

Water production is measured independently from subscriber consumption.

The production authority is based on:

`pump_operation_cycles.production_m3`

derived from start/stop production-meter readings.

Production data is not substituted with static `wells.daily_output_m3` values when calculating period production.

## 7. Faults and interruptions

A maintenance fault and an actual service/production interruption are separate records.

When a fault causes an actual interruption:

- report timestamp is preserved
- actual start time is preserved
- an explanation is required when the observed start differs materially from report time
- the interruption is linked to the originating fault

At interruption stop and restart, production-meter evidence can be captured through the governed interruption-evidence RPC. The evidence path is bound to the project, production meter and interruption.

Potential affected production is an estimate based on an available reference production rate and outage duration. It is not labelled as actual water loss.

## 8. Reporting contract

The selected report period is a single start/end date range.

Database reporting functions use an exclusive end boundary internally. The UI converts the user's inclusive end date to the next calendar day without timezone-dependent date arithmetic.

Production, consumption, billing, collection, readings, faults, maintenance and interruptions must use the same selected period semantics.

Operational reporting is the authority for executive KPIs. The water-balance view is security-invoker and uses governed production cycles and valid recorded consumption statuses.

## 9. Analytics and intelligence

MIZAN distinguishes:

- measured production
- recorded consumption
- water-balance gap
- potential affected production
- theoretical coverage equivalent

A water-balance gap is not automatically called final NRW/water loss.

Copilot and dashboards must use the same governed reporting semantics as the operational reports and must not reintroduce legacy production or payment status calculations.

## 10. Security boundary

- No application path uses Supabase `service_role`.
- SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs (`mizan_close_project_period` and `mizan_get_project_period_closure`) use `SET search_path = ''` with schema-qualified application references, as hardened by migration `20261217020000` and approved by the owner on 2026-12-14; this supersedes the earlier pinned `pg_catalog, public` setting from migration `20261207210000`.
- Tenant/project isolation is enforced in the database, not only in the UI.
- Storage paths are project-scoped and evidence-specific.
- Legacy direct operational RPCs are retired when replaced by governed lifecycle RPCs.

**§10.3 production evidence (2026-12-21).** The owner reported 7/7 post-application checks passing for migration `20261221001004`. The trigger function `private.mizan_reject_period_closure_mutation()` now has an empty `search_path`. Its invoker privileges, ACL and trigger binding to OID `24141` were preserved. The [production evidence](g8/CONFORMANCE_RECALCULATION_2026-12-19.md#production-migration-20261221001004) covers this function only.

**§3.6 and §10.7 CI evidence.** pgTAP 091 (platform admin) and 036 (operational governance) remain **BLOCKED / NOT VERIFIED**. [Run 50815248330](https://github.com/m86781653-crypto/mizanafter/actions/runs/50815248330) stopped before any steps due to GitHub Actions billing. The owner will re-run the database contract in clean CI when billing or quota permits.
(Reference: G8-P2-TICKET-18, G8_P1_BACKLOG.md:200 — GitHub Actions billing blocks CC03-WP06)

## 11. Release verification

Before client handoff:

1. Repository migration chain must be reconciled with production migration history/schema.
2. Central governance project loading must use the current authenticated database path.
3. Every active project must have the operational roles required by its contract. Project lifecycle states must be consistent with tenant status.
   - §11.3 (2026-12-14, CC-05). Migration `20261220` resolves OBS-02 by archiving project `cff3879a` under archived tenant `9e7a82a3`. After application, verify the project is archived and no active projects remain under archived tenants. Record deployment evidence separately.
4. Production measurement must pass a complete camera → OCR → evidence → cycle → production flow.
5. Reports must pass boundary tests for the first and last selected dates.
6. Password recovery must be verified against the actual production origin and Supabase redirect configuration.
7. Security and performance advisors must be reviewed after schema changes.
8. Authenticated E2E tests must cover central governance, project users, camera/GPS, storage, billing/collection, reporting and password recovery.
9. Merge and production deployment are prohibited until all release blockers are independently verified.

**Release record (2026-12-21).** [PR #175 and production deployment](g8/CONFORMANCE_RECALCULATION_2026-12-19.md#pr-175-release-record--2026-12-21) are recorded separately from handoff acceptance. For §11.1, repository version `20261221001004` was recorded as `20261221151438` in production. There are 202 repository migration files and 211 production records. Historical physical schema parity remains **UNVERIFIED**.

## 12. Current development branch

The current owner-approved production release branch is `main`.

Historical audit reference: `feature/production-operational-governance-final`.

Its review PR is intentionally separate from `main`. Production deployment must not be treated as updated until the branch is merged and a new production deployment is verified.

## 13. Reference-based clauses (proposed)

Source baseline: `f9f60e9948bf4c62c5d5416c77890df156584f03`. Statuses reproduce the owner-supplied 2026-12-19 Crosswalk static classifications; test declarations are not test execution. Existing historical accounting is preserved.

### §13.1 — P0-07 — تحديث الحالة الحالية عند توفر المعلومة الموثوقة، دون انتظار إغلاق الفترة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L565
- Priority: P0
- Contractual status (§13.1 P0-07): VERIFIED — Owner-approved (Contractual)
- Implementation: [PR #164](https://github.com/m86781653-crypto/mizanafter/pull/164) at `937d0d4f5248124c7e588d78de077a79efd9bb50`. Changes to customers, faults and maintenance work orders signal a private project channel. The dashboard re-reads data with the signed-in user's permissions.
- Local evidence: LIVE-01..08 (8/8 PASS), 089 SQL Contract (56/56 PASS), P0-07 Reproduce (1/1 PASS)
- Production database objects: APPLIED — VERIFIED (2026-12-20; 3 triggers, 1 function with SECURITY DEFINER + search_path="" + auth_exec=false, 1 SELECT policy for authenticated, publication unchanged: 3 tables)
- Production live behavioral test: NOT_VERIFIED
- Registry parity: ACCEPTED AS-IS (repo: 20261221001003 vs production: 20261220184241).
- Registry mismatch accepted (TICKET-31 resolved via Option C — accept + use `--include-all` for future ops). Follow the [TICKET-31 preflight](g8/G8_P1_BACKLOG.md#g8-p2-ticket-31-p0-07-migration-registry-version-mismatch) before any push. The flag does not prevent replay under a different version.
- Evidence source: The owner supplied the production verification and registry versions. This documentation update used no production connection.
- [Rollback plan](g8/ROLLBACK_PLAN_20261221001003.md): DOCUMENTED — NOT EXECUTED. Duration: NOT_MEASURED. Frontend fallback: NOT_TESTED. Data-loss outcome: NOT_VERIFIED.

### §13.2 — P0-08 — عدم إعادة كتابة النتائج التاريخية المثبتة بسبب تغير الحالة الحالية.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L566
- Priority: P0
- Implementation Status: IMPLEMENTED
- Evidence: supabase/migrations/20261207210000_section6_project_period_closure.sql:31 — PERIOD_CLOSURE_IMMUTABLE; supabase/migrations/20261207210000_section6_project_period_closure.sql:36 — mizan_period_closure_immutable
- Test Coverage: supabase/tests/077_project_period_closure_contract.test.sql:52 — even owner UPDATE rejected; supabase/tests/093_wp_deep_reporting_snapshot_contract.test.sql:49 — DEEP-T11 immutable historical cost survives live edit; supabase/tests/090_wp_closure_and_baseline_contract.test.sql:165 — Full snapshot and carry-forward remain unchanged; tests/e2e/period-closure.spec.ts:25 — report UI closes a period and opens the next from the frozen operational and financial state — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Static classification only.

### §13.3 — P0-09 — إغلاق الفترة مع تثبيت نتائجها وتحديد الحالات المستمرة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L567
- Priority: P0
- Implementation Status: IMPLEMENTED
- Evidence: supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:104 — public.mizan_close_project_period; supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:205 — closing_result, carry_forward
- Test Coverage: supabase/tests/077_project_period_closure_contract.test.sql:39 — close refuses to strand an unresolved receipt; supabase/tests/093_wp_deep_reporting_snapshot_contract.test.sql:44 — DEEP-T11 certified report equals saved snapshot; tests/e2e/period-closure.spec.ts:25 — report UI closes a period and opens the next from the frozen operational and financial state — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Static classification only.

### §13.4 — P0-10 — بناء افتتاحية الفترة التالية من النتائج المستمرة مع مصدر قابل للتتبع.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L568
- Priority: P0
- Implementation Status: IMPLEMENTED
- Evidence: supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:221 — public.mizan_get_project_period_closure; supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:249 — previous.carry_forward
- Test Coverage: supabase/tests/077_project_period_closure_contract.test.sql:46 — only latest open invoice balance is carried; supabase/tests/090_wp_closure_and_baseline_contract.test.sql:153 — Next period inherits open work, service outage and the running cycle by identity; tests/e2e/period-closure.spec.ts:25 — report UI closes a period and opens the next from the frozen operational and financial state — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Static classification only.

### §13.5 — P0-11 — منع فقد بيانات العمل الميداني عند انقطاع الاتصال.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L569
- Priority: P0
- Implementation Status: PARTIAL
- Evidence: src/lib/mirrorOfflineDb.ts:66 — idbAddQueueWithPhoto; src/lib/mirrorOfflineDb.ts:108 — idbDeleteOwnedQueueWithPhoto
- Test Coverage: tests/mrx-browser/mrx-browser-runtime.spec.ts:184 — real browser IndexedDB preserves photo and stable id across reload after committed RPC response is lost; tests/mrx-browser/mrx-browser-runtime.spec.ts:396 — real browser IndexedDB abort rolls back queue and photo as one transaction — execution NOT VERIFIED
- Discovery Plan: docs/g8/CC_03_DISCOVERY_PLAN.md:49 — §11.8 — including offline/reconnect paths
- Evidence boundary: Field acceptance on actual devices remains NOT VERIFIED.

### §13.6 — P0-12 — مزامنة آمنة ومعالجة واضحة للتكرار والتعارض.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L570
- Priority: P0
- Implementation Status: PARTIAL
- Evidence: src/lib/mirrorSync.ts:11 — QueueStatus; src/lib/mirrorSync.ts:289 — conflictReason; src/lib/mirrorSync.ts:299 — retry_count
- Test Coverage: tests/mrx-browser/mrx-browser-runtime.spec.ts:216 — real browser IndexedDB recovers after storage commits an upload but its response is lost; tests/mrx-browser/mrx-browser-runtime.spec.ts:371 — online reconnection automatically retries the durable capture with the same id — execution NOT VERIFIED
- Discovery Plan: docs/g8/CC_03_DISCOVERY_PLAN.md:49 — §11.8 — including offline/reconnect paths
- Evidence boundary: Full operational conflict and retry acceptance remains NOT VERIFIED.
- Note: F1 fixed (PR #161), F2 pending (TICKET-23 Docker). F1 evidence: src/lib/mirrorSync.ts:203–224, 235–238; owner-confirmed SYNC-01..06 PASS. F2 remains NOT_VERIFIED.

### §13.7 — P0-17 — النسخ الاحتياطي والاستعادة قابلة للإثبات قبل الاعتماد الإنتاجي.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L575
- Priority: P0
- Implementation Status: VERIFIED — Fixture Mechanism
- Evidence: scripts/ci/backup-dr.sh:185 — pg_dump; scripts/ci/backup-dr.sh:221 — Rehearse from the encrypted artifact; docs/g7/03_BACKUP_STRATEGY.md:37 — Restore Snapshot A to isolated staging
- Test Coverage: scripts/ci/backup-dr.sh:226 — sha256sum --quiet --strict --check SHA256SUMS — execution NOT VERIFIED
- Discovery Plan: docs/g8/CC_03_DISCOVERY_PLAN.md:56 — §11.9 — backup/restore
- Evidence boundary: Script and fixture mechanism verified per owner-supplied 2026-12-19 execution evidence; production recovery proof remains NOT VERIFIED.
- Note: P0-17 CLOSED in owner-approved conformance accounting for the fixture mechanism only; see docs/g8/CONFORMANCE_RECALCULATION_2026-12-19.md, P0-17 Verification.

### §13.8 — P0-18 — حالات الفشل لا تُنتج نجاحًا كاذبًا ولا تفقد السياق.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L576
- Priority: P0
- Implementation Status: VERIFIED
- Evidence: src/lib/mirrorSync.ts:302 — status: rejected ? "rejected" : "failed"; src/pages/SupervisoryReportsPage.tsx:115 — role="alert"
- Test Coverage: tests/mrx-browser/mrx-browser-runtime.spec.ts:306 — real browser IndexedDB retains evidence after a persistent meter-state rejection without fabricating success; src/lib/report-utils.test.ts:12 — fails closed when an API row limit truncates a report dataset — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Selected failure paths only; VERIFIED within the owner-approved F3 scope, not a claim of exhaustive failure-path or production acceptance.
- Additional evidence: F3 fixed (PR #161), 48/48 tests PASS, 4 dashboard paths verified (customers, meters, faults, maintenance_work_orders). src/pages/DashboardPage.tsx:25–34, 55–68; tests/e2e/p0-18-dashboard-silent-zeros-reproduce.spec.ts. Execution results owner-confirmed and reported in PR #161; not independently re-executed.

### §13.9 — P0-21 — كل AI ذي أثر مهم لديه نقطة مراجعة بشرية أو ضابط بديل مناسب.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L579
- Priority: P0
- Implementation Status: PARTIAL
- Evidence: supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:783 — private.mizan_bill_reviewed_reading; supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql:823 — EXECUTE FUNCTION private.mizan_bill_reviewed_reading()
- Test Coverage: supabase/tests/090_wp_closure_and_baseline_contract.test.sql:94 — Manager approval attributed; tests/mrx-browser/mrx-browser-runtime.spec.ts:288 — manual fallback capture syncs through the governed exception method with required human reason and retained photo — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Reading review only; all high-impact AI paths remain NOT VERIFIED.

## A.8.15 Audit Logging Compliance — PARTIAL

Application-level: VERIFIED (PR #161)
- Structured logs with all required fields (6/6)
- No sensitive data in the inspected structured logs
- SHA-256 hashes

System-level: NOT_VERIFIED — TICKET-24
Security-level: NOT_VERIFIED — TICKET-25
Operations-level: NOT_VERIFIED — TICKET-26

Full compliance requires Logging Infrastructure project. OBS-161-AUD-01 (lastError): Requires Further Evidence — TICKET-27. The layer taxonomy is an owner-approved project governance convention, not a formal ISO subdivision.

### §13.10 — P1-01 — خط أساس واضح للمشاريع القائمة ومتابعة تطور المشاريع الجديدة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L583
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: PR #174 · `src/components/ProjectBaseline.tsx` and `src/lib/project-baseline.ts` compare certified periods with project and snapshot identity checks.
- Test Coverage: `tests/unit/project-baseline.test.ts` and `tests/onboarding/group-a.spec.ts` cover missing history, scope rejection and follow-up selection using fixtures.
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Complete pre-operational history and production behavior remain NOT VERIFIED.

### §13.11 — P1-02 — التمييز بين القدرة التصميمية والتشغيلية والفعلية عند توفرها.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L584
- Priority: P1
- Implementation Status: VERIFIED — Contractual
- Evidence: [PR #167](https://github.com/m86781653-crypto/mizanafter/pull/167) merged at `d1d233cfc58c1825b5c2b33d387f26746200a329`. `capacityForPeriod` in `src/lib/supervisory-reports.ts:42` separates the design baseline, declared operational capacity and actual average daily output (measured production divided by days in the Aden reporting period, in m³/day). Utilization is actual output as a percentage of design capacity.
- Test Coverage: `tests/unit/supervisory-capacity.test.ts` (4/4), `tests/sql/p1-06-p1-02.test.sql` and `tests/onboarding/p1-06-p1-02.spec.ts` cover measured output, units, periods and missing values.
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: A confirmed zero measurement displays as `0`. The default operational zero cannot establish a declared value and displays as `—`. Closed reports do not substitute a current operational declaration for a missing historical value (`src/pages/SupervisoryReportsPage.tsx:19`).

### §13.12 — P1-06 — رؤية مجمعة متعددة المشاريع مع نزول للمصدر حسب الصلاحية.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L588
- Priority: P1
- Implementation Status: VERIFIED — Contractual
- Evidence: [PR #167](https://github.com/m86781653-crypto/mizanafter/pull/167) merged at `d1d233cfc58c1825b5c2b33d387f26746200a329`. `PortfolioSources` in `src/pages/SupervisoryReportsPage.tsx:166` links portfolio indicators to an authorized project and period. `readPage` in `src/components/PortfolioSources.tsx:20` reads completed pump cycles, faults and open maintenance orders under user RLS and retains source IDs.
- Test Coverage: `tests/sql/p1-06-p1-02.test.sql` (13/13) and `tests/onboarding/p1-06-p1-02.spec.ts` (8/8) are shared with P1-02. Local pgTAP verifies role and project isolation. Playwright uses mocked responses to check drilldown, denied access, foreign rows and closed periods.
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Central governance sees project billing totals and closure references. Authorized project users can trace net billing to non-void invoices in the governed project report (`src/pages/ReportsPage.tsx:399`). Closed central reports do not query live source records.

### §13.13 — P1-08 — وصولية وفق WCAG 2.2 على المسارات الأساسية.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L590
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: PR #174 keyboard and focus tests plus the [built-route audit](g8/CONFORMANCE_RECALCULATION_2026-12-19.md#built-accessibility-audit).
- Test Coverage: `tests/audit/wcag-built.mjs` · axe-core 4.14.1, 22 states × 2 viewports. Critical 10 → 0, serious 32 → 0.
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Incomplete checks require manual review. Full WCAG 2.2 AA conformance remains NOT VERIFIED.

### §13.14 — P1-09 — أداء مناسب للشبكات والأجهزة المحدودة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L591
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: PR #174 · `src/App.tsx` defers operational routes. `public/mizan-offline.js` bounds concurrent OCR downloads.
- Test Coverage: `tests/unit/offline-install.test.ts` and [local Lighthouse Mobile evidence](g8/CONFORMANCE_RECALCULATION_2026-12-19.md#mobile-performance). Login scored 99/100 with 421276 decoded script bytes.
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Physical Redmi 9A field measurement on `https://mizanafterv1.vercel.app` and performance across real operational workflows remain NOT VERIFIED.

### §13.15 — P1-10 — مراقبة حداثة البيانات وأخطاء المزامنة والأداء والتكاليف.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L592
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: docs/g7/04_MONITORING_PLAN.md:15 — Metrics to watch (72 hours after deployment); docs/g7/04_MONITORING_PLAN.md:24 — mizan_operational_report errors; src/lib/mirrorSync.ts:91 — retry_count
- Test Coverage: NOT VERIFIED — no direct test declaration established in this round
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Deployed freshness, sync, performance and cost monitoring remain NOT VERIFIED.

### §13.16 — P1-12 — تقييم مستمر لجودة AI ومعدلات التصحيح البشري.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L594
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: src/pages/CopilotPage.tsx:127 — msg.source.generated_at; src/lib/copilot-numeric-verification.test.ts:18 — fails closed if any numeric claim is wrong, missing, relabelled, or accompanied by model prose
- Test Coverage: src/lib/copilot-numeric-verification.test.ts:18 — fails closed if any numeric claim is wrong, missing, relabelled, or accompanied by model prose; src/lib/copilot-source-attribution.test.ts:17 — accepts valid provenance and maps source IDs to Arabic labels — execution NOT VERIFIED
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Continuous AI quality and human correction-rate measurements remain NOT VERIFIED.

### §13.17 — P1-13 — دليل استجابة للحوادث واستعادة الخدمة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L595
- Priority: P1
- Implementation Status: PARTIAL
- Evidence: docs/g7/02_R2_EMERGENCY_RUNBOOK.md:3 — When to authorize R2; docs/g7/02_R2_EMERGENCY_RUNBOOK.md:35 — If execution fails, stop.; docs/g7/02_R2_EMERGENCY_RUNBOOK.md:54 — If R2 fails after starting
- Test Coverage: PARTIAL — docs/G7_RELEASE_READINESS_AND_RUNBOOK.md (P1-13 escalation and access recovery rehearsal). Local synthetic drill via `DR_MODE=fixture bash scripts/ci/backup-dr.sh` (EXIT_CODE=0). `Isolated restore verified. Drill duration: 11s; recovery point age at completion: 12s.`
- Discovery Plan: NO DIRECT EVIDENCE
- Evidence boundary: Comprehensive incident and recovery rehearsal remains NOT VERIFIED.

### §13.18 — P1-14 — تصدير آمن للبيانات/التقارير المطلوبة واستمرارية عند تغيير المورد.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L596
- Priority: P1
- Implementation Status: PARTIAL
- Evidence from [PR #170](https://github.com/m86781653-crypto/mizanafter/pull/170) at `e3cf2f436e7cf5681a563d8786661e0935936c05`. The project report checks the signed-in user, reporting role, tenant and project (`src/lib/report-export.ts:6–13`). CSV guards serialized cells and escapes delimiters and quotes (`src/lib/report-utils.ts:43–54`). The versioned `mizan.project-report.v1` JSON download selects explicit fields and retains period, project and closure provenance (`src/lib/report-export.ts:27–89`).
- Local tests in `tests/unit/reporting-export.test.ts:60–106` and `tests/onboarding/reporting-export.spec.ts:90–120` cover scope rejection, formula injection, CSV quoting, JSON round-trip and denial of export for mismatched or forbidden reports. See [PR #170 results](g8/CONFORMANCE_RECALCULATION_2026-12-19.md#pr-170-local-results).
- Discovery Plan: NO DIRECT EVIDENCE
- **NOT VERIFIED** — production RLS, complete authorized export across all required datasets, import into another provider and continuity after migration. The browser tests used local fixtures.

### §13.19 — P1-15 — توثيق القرارات والتغييرات وإصدارات القواعد المهمة.

- Reference: MIZAN_Master_Product_Reference_v1.0.md §17:L597
- Priority: P1
- Implementation Status: VERIFIED — Contractual
- Evidence: [MIZAN Decision Log v0.2](mizanbaseline/MIZAN_Decision_Log_v0.2.md) is the authoritative repository version dated 2026-12-20, owned by Mofeed Alsalami. It records D-001 through D-012, the change rule and the D-012 role boundaries.
- Verification: P1-15-VF-01..04 cover the version header, single decision table, change rule from the v0.1 extract (lines 140–142) and complete D-012 boundaries from the 2026-10-15 addendum (lines 22–26).
- Evidence boundary: [RG-04](mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md#rg-04--synchronize-decision-log-d-012) closes repository synchronization only. Library DOCX parity and operational enforcement of the roles remain NOT VERIFIED by this record.

## Contract Extension — 2026-12-19

- Total clauses: 95 (76 original + 19 reference-based)
- Added: 19 (P0-07 to P0-21, P1-01 to P1-15)
- Rationale: Align contract with MIZAN_Master_Product_Reference_v1.0 §17
- Status: PROPOSED — pending owner approval
- Conformance: 50/76 (historical) → 53/95 (proposed, historical record)

### Historical P0-17 documentation milestone

- Current owner-approved conformance proposed for documentation in this PR: 54/95 (56.84%) → 55/95 (57.89%), including P0-17 fixture mechanism only. Historical 50/76 preserved. No change to the 95-clause denominator or full delivery acceptance.

### Current conformance after Decision Log v0.2

- Contractual conformance: 58/95 (61.05%) → 59/95 (62.11%) with §13.19 P1-15. Remaining: 36 clauses. Full delivery acceptance remains separate.

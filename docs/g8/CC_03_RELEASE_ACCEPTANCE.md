# CC-03 Release Acceptance & Live Verification

Date: 2026-12-16 (Aden). Repository: m86781653-crypto/mizanafter. Baseline: f6588ae48f6d2138f70b51043c5fbafdc0b13955. Production project: dofteozulbjwnzofcfmo. SELECT only; no production writes, settings changes, uploads, email sends, migrations or deployments initiated. Documentation branch only; NO MERGE.

## 0. Pre-flight
GitHub fetch_commit(main) returned f6588ae48f6d2138f70b51043c5fbafdc0b13955; branch search returned {"branches":[],"cursor":null}. Branch created from exact baseline and read back at same SHA. All source paths below refer to that baseline.

## 1. §12.2 — deployment and HTTP
Vercel get_deployment(mizanafterv1.vercel.app, scope mofeed1) returned:
```json
{"id":"dpl_wHvaxFNNQRjMWXn9JrwZxPhqXtLL","name":"mizanafterv1","url":"mizanafterv1-8p1jpnj2z-mofeed1.vercel.app","state":"READY","readyState":"READY","target":"production","source":"git","meta":{"githubCommitRef":"main","githubCommitSha":"f6588ae48f6d2138f70b51043c5fbafdc0b13955"},"alias":["mizanafterv1.vercel.app","mizanafterv1-mofeed1.vercel.app","mizanafterv1-git-main-mofeed1.vercel.app"],"aliasError":null}
```
Selected literal fields, not entire payload. Deployment: https://vercel.com/mofeed1/mizanafterv1/wHvaxFNNQRjMWXn9JrwZxPhqXtLL
mizaninnovation.com lookup: "404: not_found). Deployment not found"; alias lookup: "404: not_found). Alias not found" within mofeed1. These are management API errors, not website HTTP responses; no global absence or outage established.
GET curl results (no redirect following):
| Path | mizaninnovation.com | mizanafterv1.vercel.app |
|---|---|---|
| / | 000 | 000 |
| /login | 000 | 000 |
| /dashboard | 000 | 000 |
| /maintenance | 000 | 000 |
| /reports | 000 | 000 |
Literal errors: "curl: (6) Could not resolve host: mizaninnovation.com"; "curl: (6) Could not resolve host: mizanafterv1.vercel.app"; "curl: (28) Resolving timed out after 8004 milliseconds". Parallel requests do not establish which Vercel path timed out. 000 is curl's no-response marker, not HTTP status. UNVERIFIED_TOOL_LIMITATION. Expected / and /login 200; protected routes 200 SPA or 302/307; 404/5xx fail.
GitHub statuses at baseline: Vercel – mizanafterv1 success; Vercel – mizanafter failure; Vercel – mizanafter-gojh failure.
Push workflow runs: database-contract 49654711533 completed/failure; MIZAN CI 49654711418 completed/failure. Jobs: postgres-contract 152936765600 failure; g8-production-baseline 152936766200 failure; backup-restore-fixture 152936765107 failure; quality 152936765642 failure; period-closure 152936765872 failure. Steps null. Logs attempted for postgres-contract and quality: "GitHub API error 404", "BlobNotFound", "The specified blob does not exist." Current failure cause unverified; historical Billing waiver cannot independently prove these failures are Billing-related.
Prior §12.2 CONFORMANT retained (merge/deployment identity); expanded CC-03 HTTP requirement remains open. Runtime browser bytes not independently verified.

## 2. §11.6 — recovery
AuthContext.tsx:18: `const redirectTo=typeof window!=='undefined'?\`\${window.location.origin}/\`:'/';` (backticks denote template literal); `supabase.auth.resetPasswordForEmail(email,{redirectTo})`. L19: `supabase.auth.updateUser({password})`.
ResetPasswordPage.tsx L17–34 validates length >=8, confirmation and calls updatePassword; L34 replaceState clears URL fragment/query via pathname. No localhost in inspected files. No available Auth configuration read endpoint in Supabase connector for site URL/redirect allowlist. Actual delivery, link redemption and password update not executed; UNVERIFIED_TOOL_LIMITATION.
tests/onboarding/onboarding.spec.ts:83–93 uses page.route('https://test.supabase.co/auth/v1/recover?**') with status 422 and 'Unknown account'; tests generic notice, not live recovery. Status UNVERIFIED.

## 3. §2.5 — Storage
SQL: SELECT id,name,public,file_size_limit,allowed_mime_types FROM storage.buckets WHERE id IN ('meter-readings','interruption-evidence') ORDER BY id;
Result: [{"id":"meter-readings","name":"meter-readings","public":false,"file_size_limit":10485760,"allowed_mime_types":["image/jpeg","image/png","image/webp"]}]
No separate interruption-evidence row; policies explicitly refer to meter-readings. Not evidence of missing interruption functionality.
SQL: SELECT policyname,cmd,permissive,roles,qual,with_check FROM pg_policies WHERE schemaname='storage' AND tablename='objects' ORDER BY policyname;
All 9 rows roles {authenticated}. Full predicates below (NULL as returned).
| policyname | cmd | permissive | qual | with_check |
|---|---|---|---|---|
| mizan_interruption_evidence_staged_delete | DELETE | PERMISSIVE | ((bucket_id = 'meter-readings'::text) AND (split_part(name, '/'::text, 6) = '_staged'::text) AND private.mizan_interruption_evidence_cleanup_allowed(name)) | NULL |
| mizan_interruption_evidence_staged_delete_guard | DELETE | RESTRICTIVE | ((bucket_id <> 'meter-readings'::text) OR ((split_part(name, '/'::text, 6) = '_staged'::text) AND private.mizan_interruption_evidence_cleanup_allowed(name))) | NULL |
| mizan_interruption_evidence_staged_insert_guard | INSERT | RESTRICTIVE | NULL | ((bucket_id <> 'meter-readings'::text) OR (split_part(name, '/'::text, 6) <> '_staged'::text) OR private.mizan_interruption_evidence_upload_allowed(name)) |
| mizan_interruption_evidence_staged_update_guard | UPDATE | RESTRICTIVE | (bucket_id <> 'meter-readings'::text) | (bucket_id <> 'meter-readings'::text) |
| mizan_meter_readings_evidence_insert | INSERT | PERMISSIVE | NULL | ((bucket_id = 'meter-readings'::text) AND (cardinality(storage.foldername(name)) = 2) AND ((storage.foldername(name))[2] ~* '^[0-9a-f-]{36}$'::text) AND private.mizan_can_write_project(private.mizan_evidence_project_id(name), 'meter_readings'::text, 'insert'::text)) |
| mizan_meter_readings_evidence_select | SELECT | PERMISSIVE | ((bucket_id = 'meter-readings'::text) AND (COALESCE((storage.foldername(name))[2], ''::text) <> 'production'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND private.mizan_user_role() <> 'central_governance'::text AND private.mizan_has_permission('project.read'::text)) | NULL |
| mizan_staged_evidence_read_owner | SELECT | RESTRICTIVE | ((bucket_id <> 'meter-readings'::text) OR (split_part(name, '/'::text, 6) <> '_staged'::text) OR ((owner_id = (( SELECT auth.uid() AS uid))::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)))) | NULL |
| mizan_water_production_evidence_insert | INSERT | PERMISSIVE | NULL | ((bucket_id = 'meter-readings'::text) AND ((storage.foldername(name))[2] = 'production'::text) AND ((storage.foldername(name))[3] ~* '^[0-9a-f-]{36}$'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND private.mizan_has_permission('water.production.capture'::text) AND ((cardinality(storage.foldername(name)) = 3) OR (((storage.foldername(name))[4] = 'interruption'::text) AND private.mizan_has_permission('maintenance.execute'::text) AND private.mizan_interruption_evidence_upload_allowed(name)))) |
| mizan_water_production_evidence_select | SELECT | PERMISSIVE | ((bucket_id = 'meter-readings'::text) AND ((storage.foldername(name))[2] = 'production'::text) AND private.mizan_can_access_project(private.mizan_evidence_project_id(name)) AND private.mizan_has_permission('water.production.read'::text)) | NULL |
GET to https://dofteozulbjwnzofcfmo.supabase.co/storage/v1/ with paths object/public/meter-readings/__cc03_nonexistent__, object/meter-readings/__cc03_nonexistent__, object/public/interruption-evidence/__cc03_nonexistent__: all 000; "curl: (6) Could not resolve host: dofteozulbjwnzofcfmo.supabase.co". No POST attempted under strict no-write constraint. Even nonexistent object denial alone would not prove authorization. Authenticated same-project/foreign-project/foreign-tenant upload, read, replacement, deletion and staged owner matrix remains unverified. §2.5 PARTIAL.

## 4. §11.4 — measurement chain
Source: src/pages/WaterProductionPage.tsx L244 setPhoto({ file, previewUrl, capturedAt: metrics?.capturedAt ?? null }); L251–263 recognizeMeterImage with known serial, rejects null/ambiguous reading, stores reading, detected serial and confidence; L275 path projectId/production/meterId/id.extension; L276–279 upload meter-readings, upsert false; L309–315 OCR mismatch and photo guards; L323–331 upload then optional GPS; L333–346 mizan_capture_water_production_reading with p_captured_at: photoSnapshot.capturedAt ?? new Date().toISOString(), p_image_url, GPS, p_detected_serial_number, p_ai_confidence, p_ai_model: 'local-tesseract'; L382–387 start RPC, L417–422 stop RPC, both use readingId. L598,614 MeterCamera onCapture={capture}. src/lib/meter-ocr.ts L55 result fields; L199 serialProven; L210 throws on unproven known serial.
Live SELECT information_schema.columns returned ai_confidence numeric, captured_at timestamp with time zone, device_captured_at timestamp with time zone, image_url text for requested names. Live pg_get_functiondef:
- mizan_capture_water_production_reading(uuid,numeric,timestamp with time zone,text,text,numeric,numeric,numeric,text,text,numeric,text): AUTH_REQUIRED, PRODUCTION_CAPTURE_FORBIDDEN, READING_VALUE_INVALID, CAPTURE_PHASE_INVALID, PRODUCTION_METER_NOT_FOUND, PROJECT_ACCESS_DENIED, PRODUCTION_EVIDENCE_IMAGE_REQUIRED, PRODUCTION_METER_SERIAL_REQUIRED, PRODUCTION_OCR_CONFIDENCE_INVALID (70..100), PRODUCTION_OCR_MODEL_REQUIRED, PRODUCTION_METER_IDENTITY_MISMATCH, PRODUCTION_EVIDENCE_PATH_INVALID, PRODUCTION_EVIDENCE_OBJECT_NOT_FOUND. Literal: `perform 1 from storage.objects o where o.bucket_id = 'meter-readings' and o.name = p_image_url for share;` (whitespace condensed). Insert columns include captured_at,device_captured_at,ai_detected_serial_number,ai_confidence,ai_model; values now(),p_captured_at. Server time governs cycle, device time retained.
- mizan_start_pump_operation_cycle(uuid,uuid,timestamp with time zone,text): inserts public.pump_operation_cycles with start_reading_id and v_reading.captured_at; verifies pending start reading, owner, permission, project and no running pump.
- mizan_stop_pump_operation_cycle(uuid,uuid,timestamp with time zone,text): checks running cycle, project, pending stop reading, meter/pump/user, nondecreasing value and time; `v_production:=v_stop.reading_value-v_start.reading_value;`; updates cycle production_m3 and status='completed'; accepts both readings.
Test source tests/e2e/operational-cycle.spec.ts L315 single scenario; L449–457 foreign upload denial; L460–477 wrong serial/negative probes; L522,568 setInputFiles fixtures; L554,570 OCR 1000/1125; L578–589 one completed cycle, 125, evidence paths; L596–603 denied report 403 and authorized production 125; L625–646 central portfolio isolation. Test assertions are expectations, not new execution results. Physical camera/GPS and timestamp persistence on deployed release remain unverified. §11.4 PARTIAL.

## 5. §11.8 — inventory
GitHub contents/tests and four child directories at baseline enumerated nine files:
| File | static test declarations |
|---|---:|
| tests/e2e/operational-cycle.spec.ts | 1 |
| tests/e2e/period-closure.spec.ts | 1 |
| tests/mrx-browser/mrx-browser-runtime.spec.ts | 16 |
| tests/onboarding/g8-remediation.spec.ts | 16 |
| tests/onboarding/onboarding.spec.ts | 11 |
| tests/mrx-browser/harness.ts | 0 |
| tests/mrx-browser/harness.html | 0 |
| tests/fixtures/production-meter-start.png | N/A fixture |
| tests/fixtures/production-meter-stop.png | N/A fixture |
| Total | 45 |
Counted line-leading test(...) and test.only/skip/fixme/fail(...) declarations in source; no runtime discovery/execution. Historical 43/43 Chromium on earlier worktree is not 45/45 current.
| Area | Source evidence | Live acceptance |
|---|---|---|
| Central governance | operational-cycle L625–646; onboarding L178; g8-remediation L424 | UNVERIFIED_TOOL_LIMITATION |
| Project users | operational-cycle L315; onboarding L95,136,244; MRX L406,459,664,698 | UNVERIFIED_TOOL_LIMITATION |
| Camera/GPS | operational-cycle L522,568; MRX L634; physical GPS not established | PARTIAL |
| Storage | operational-cycle L449–457; MRX L216,243,326 | PARTIAL |
| Billing/collection | period-closure L25; g8-remediation L287,317,373; operational-cycle L645 collection indicator; actual collection transaction coverage not established | PARTIAL |
| Reporting | operational-cycle L591–646; period-closure L25; g8-remediation L441,468 | PARTIAL |
| Password recovery | onboarding L83–93 mocked 422 | UNVERIFIED_TOOL_LIMITATION |
No authenticated production browser sessions or current test run. §11.8 PARTIAL.

## 6. §11.9 — blockers and waivers
docs/g7/11_GO_NO_GO_CRITERIA.md L3–23 lists automatic NO-GO: failed backup strategy, canary E2E, T17 manual UI, malformed R2, unacknowledged OBS-02, no confirmed 72h on-call, active users during deploy. Conditional GO: track_functions=none acceptance and unresolved OBS-02 decision. Required GO: pre-deployment prerequisites, verified/restore-tested backup, rollback briefing, owner authorization. Only owner authorization checkbox checked; unchecked boxes are not proof of failure. L48–51 explicit waivers: T-24h notification, email alerts (hourly audit review compensating), WhatsApp announcements, platform admin second signature. L55–58 records historical staging Canary 7/7, T17 6/6, zero new pgTAP regressions, R1/R2/R3/R3a local, WAL EVID-OPS-429, backup EVID-OPS-431 owner-held. Not independently retested here.
docs/g8/FINAL_RELEASE_READINESS_REPORT.md: local PASS for eight packages on 7136ac worktree; 952/952 pgTAP, 106/106 Bun, 43/43 Chromium (1+1+16+25); no cloud sign-off. DEC-RM-09 cleanup not deployed/enabled. 
docs/g8/RELEASE_NOTES_2026-12-14.md: 4 migrations applied, reference counts 10/10 (39 sampled rows), DB structural smoke 4/4 historical; DEC-RM-10 Option A PostGIS 3 anon exception, 7 internal service_role helpers accepted; target Vercel READY at prior d56ab46608582de90f6b4579749f74ec8d7a18de; reverse-DDL integrity verified, execution not verified; CI deferred Billing (owner estimate ~19 days); HTTP pending; institutional UAT/sign-off separate. Current CI failure cause unverified.
docs/g8/G8_P1_BACKLOG.md:
01 ACCEPTED FOR BACKLOG non-blocking, 7 service_role helpers, 30 days post-launch.
02 ACCEPTED DEFERRED platform tenant provisioning; blockers single/multiple main tenant, ux_one_active_main_tenant, mizan_provision_subtenant guard, tenants_sub_has_parent.
03 ACCEPTED DEFERRED single main tenant Option A; reconsider after 2–3 subtenant field trial.
04 DEFERRED P2 reverse-DDL rehearsal isolated; RB-01 execution not tested.
05 DEFERRED 57 authenticated DEFINER audit including 2 new functions; due CC-01; no independent complete closure established.
06 ACCEPTED DEFERRED post CC-03/04, nonblocking, customer write RPC migration sequence; not implemented.
Other deferred: CI rerun, annual PostGIS review, Vercel team access audit. No new waivers issued. Current independent blocker verification incomplete: live HTTP, CI root cause, recovery, storage/E2E, camera, backup restoration/rehearsal and institutional sign-off evidence outstanding. §11.9 PARTIAL.

## 7. Before / after and exact conformance
Authority: docs/g8/CONTRACT_CONFORMANCE_FINAL_2026-12-14.md L13–22 and L182–261; CC_01_AUTHORIZATION_EVIDENCE.md L77–89 explicitly carries forward 49/76. N=76, N/A=0.
| Clause | Before | After | New closure |
|---|---|---|---|
| §12.2 | CONFORMANT | CONFORMANT retained; additional HTTP open | 0 |
| §11.6 | UNVERIFIED | UNVERIFIED (source only) | 0 |
| §2.5 | PARTIAL | PARTIAL (live catalog) | 0 |
| §11.4 | PARTIAL | PARTIAL (live definitions + source) | 0 |
| §11.8 | PARTIAL | PARTIAL (45 declared tests) | 0 |
| §11.9 | PARTIAL | PARTIAL (waiver inventory + live statuses) | 0 |
Gaps closed in expanded CC-03 scope: 0/6. C=49+0=49; C/(N-N/A)=49/76; exact percentage=1225/19 % (64.473684210526315789... repeating; fraction authoritative, no rounding). No double count of §12.2. Baseline retained, not fresh audit of all 76 clauses.
CC-03 Execution: PARTIAL_TOOL_LIMITATION
Gaps closed: 0/6
Confirmed conformance after CC-03: 49/76 (1225/19 %)
Evidence doc: docs/g8/CC_03_RELEASE_ACCEPTANCE.md
Branch: feat/cc-03-release-acceptance
Ready for review & merge: NO (review possible as partial evidence, acceptance/merge not recommended as closure)
Blockers / Tool limitations: DNS/HTTP, custom domain alias not established in checked scope, Auth config unavailable, live email/browser/camera/GPS unavailable, strict production no-write, current CI failure logs unavailable, outstanding independent blocker/UAT/restore evidence.
No modification to protected files or production. No merge to main. Next: obtain independently authorized non-writing HTTP and Auth config evidence; plan separately authorized isolated or owner field UAT and restore rehearsal; resolve CI evidence and verify all blockers before acceptance.

# MIZAN AI — Contract Conformance Audit — 2026-12-14

**الحكم: PARTIAL — غير جاهز للتسليم المؤسسي بالأدلة المتاحة.**  
المرجع: main @ 94b219e77c1980c3029b0d18990822fdaeb4c356؛ عقد blob 15479ec6d34c9a653755d44815a148dab0aed352؛ Production dofteozulbjwnzofcfmo.  
الفحص المباشر UTC 17:58:55–18:03:53 (20:58–21:03 Aden). قاعدة الإنتاج SELECT فقط؛ لا DDL/DML أو RPC كتابة أو migrations أو إصلاحات أو تشغيل اختبارات مغيرة للبيانات. تغيير المستودع المصرح الوحيد: هذا التقرير.

## 0. منهج الحكم وحدود الإثبات
العقد 12 عنواناً و137 سطراً (دون newline الأخير)، لا يحتوي معرفات فرعية مرقمة؛ اعتمدنا 76 وحدة تحقق ذرية معرفاتها audit-generated، والنص الحرفي مأخوذ من السطور المحددة؛ عند اجتماع متطلبات في سطر واحد يتكرر النص ويحدد عمود المتطلب الجزء المحكوم. سياقات القوائم والشروط مرتبطة بصفوفها. ليست هذه إعادة إصدار للعقد. الأولويات والجهود S/M/L تقدير تدقيقي مقترح، لا قرار مالك. CONFORMANT يعني مطابقة الادعاء المحدد في النطاق المثبت بالكود/الكتالوج/الدليل المحلي الموثق، لا شهادة سلوك إنتاجي لكل المسارات. PARTIAL دليل إيجابي مع حدود تحقق؛ NON-CONFORMANT تعارض حرفي مثبت؛ UNVERIFIED دليل جوهري غير متاح؛ N/A خارج التطبيق. لا يساوي نقص الإثبات غياب التنفيذ. النسبة C/(N الإجمالي ناقص N/A)، دون وزن أو نصف نقاط، وليست نسبة اكتمال المنصة. بنود P0 غير المثبتة منفصلة عن الفجوات المثبتة. لا ادعاء ثغرة مستغلة.

## 1. جرد الملفات
شجرة Git كاملة non-truncated: 581 entry، مرشح الاسم contract/reference/delivery + docs/mizanbaseline + docs/g6 المحدد + docs/g7 + docs/g8، 121 ملفاً فريداً. الأدوار تصنيف تدقيقي حسب وظيفة الملف؛ الإصدار من الاسم حيث يوجد، ولا نخترع إصداراً لم يثبت. الخطوط من النص المسترجع؛ binary لا عدد أسطر له. manifest يشمل 82 عقداً، 81 نشطاً، وليس كل أسماء الاختبارات تحمل كلمة contract؛ الـ58 هنا نتيجة مرشح الجرد لا حصر test suite.

| المسار | الأسطر | الدور | الإصدار |
| --- | --- | --- | --- |
| .github/workflows/a3-rls-independent-contract.yml | 401 | CI عقد | غير مصرح في الاسم |
| .github/workflows/database-contract.yml | 848 | CI عقد | غير مصرح في الاسم |
| DELIVERY_PACK.md | 110 | حزمة التسليم | غير مصرح في الاسم |
| docs/G7_RELEASE_READINESS_AND_RUNBOOK.md | 101 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md | 137 | عقد التسليم | غير مصرح في الاسم |
| docs/audits/MIZAN_P0_SECURITY_DELIVERY_REVIEW_2026-10-17.md | 315 | تدقيق | غير مصرح في الاسم |
| docs/evidence/rollback_reference_field_tasks_20261205.md | 161 | مرجع تراجع | غير مصرح في الاسم |
| docs/evidence/rollback_reference_login_claim_schema_resolution_01.sql | 86 | مرجع تراجع | غير مصرح في الاسم |
| docs/evidence/rollback_reference_tenant_email_uniqueness_01.sql | 285 | مرجع تراجع | غير مصرح في الاسم |
| docs/g6/G6_ACCEPTANCE_TESTS.md | 65 | اختبار/دليل قبول | غير مصرح في الاسم |
| docs/g7/01_DEPLOYMENT_SEQUENCE.md | 73 | وثيقة نشر | غير مصرح في الاسم |
| docs/g7/02_R2_EMERGENCY_RUNBOOK.md | 62 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/03_BACKUP_STRATEGY.md | 45 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/04_MONITORING_PLAN.md | 47 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/04a_MONITORING_DASHBOARDS_CONFIG.md | 87 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/04b_ALERTS_CONFIG.md | 27 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/05_ROLLBACK_TRIGGERS.md | 34 | مرجع تراجع | غير مصرح في الاسم |
| docs/g7/06_COMMUNICATION_PLAN.md | 65 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/06a_COMMUNICATION_TEMPLATES.md | 101 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/07_CANARY_E2E_PLAN.md | 61 | اختبار/دليل قبول | غير مصرح في الاسم |
| docs/g7/08_T17_MANUAL_UI_SCRIPT.md | 58 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/09_PRE_DEPLOYMENT_CHECKLIST.md | 96 | وثيقة نشر | غير مصرح في الاسم |
| docs/g7/10_POST_DEPLOYMENT_VERIFICATION.sql | 83 | اختبار/دليل قبول | غير مصرح في الاسم |
| docs/g7/11_GO_NO_GO_CRITERIA.md | 60 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/12_OWNER_SIGNATURE_STATUS.md | 26 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/13_DEPLOYMENT_DAY_RUNBOOK.md | 143 | وثيقة نشر | غير مصرح في الاسم |
| docs/g7/14_MIGRATION_VERSION_LOG.md | 20 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/15_DEPLOYMENT_LOG.md | 34 | وثيقة نشر | غير مصرح في الاسم |
| docs/g7/A3_ISOLATION_NOTE.md | 22 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/ENV_READINESS.md | 13 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/EVID-OPS-427_SUMMARY.md | 9 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/EVID-OPS-428_SUMMARY.md | 19 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g7/G8_BACKLOG.md | 14 | سجل أعمال مفتوحة | غير مصرح في الاسم |
| docs/g7/STAGING_CANARY_AND_T17_REPORT.md | 42 | اختبار/دليل قبول | غير مصرح في الاسم |
| docs/g7/deployment-log-2026-12-12.md | 24 | وثيقة نشر | غير مصرح في الاسم |
| docs/g8/AUD-01_FIX.md | 32 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g8/CANONICAL_TEST_MANIFEST.md | 124 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g8/DEPLOYMENT_LOG.md | 24 | وثيقة نشر | غير مصرح في الاسم |
| docs/g8/FINAL_RELEASE_READINESS_REPORT.md | 61 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g8/G8_P1_BACKLOG.md | 22 | سجل أعمال مفتوحة | غير مصرح في الاسم |
| docs/g8/RELEASE_NOTES_2026-12-14.md | 42 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| docs/g8/WP_SEC_01_DEFINER_AUDIT.md | 169 | تدقيق | غير مصرح في الاسم |
| docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md | 249 | عقد التنفيذ | v1.0 |
| docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.docx | N/A (60,772 bytes) | مرجع منتج | v1.0 |
| docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md | 637 | مرجع منتج | v1.0 |
| docs/mizanbaseline/MIZAN_PRODUCT_REFERENCE_CROSSWALK_v1.0.md | 167 | مطابقة مرجعية | v1.0 |
| docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md | 74 | ترتيب السلطة | v1.0 |
| docs/mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md | 205 | سجل إغلاق مرجعي | v1.0 |
| docs/mizanbaseline/MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md | 86 | تدقيق تكافؤ | v1.0 |
| docs/mizanbaseline/README.md | 36 | دليل مرجعي | غير مصرح في الاسم |
| docs/mizanbaseline/decisions/2026-10-15-four-operational-roles.md | 23 | قرار | غير مصرح في الاسم |
| docs/mizanbaseline/official-reference-extracts/MIZAN_Current_System_Baseline_v0.1.extract.md | 85 | مستخرج مرجع مالك | v0.1 |
| docs/mizanbaseline/official-reference-extracts/MIZAN_Decision_Log_Addendum_2026-10-15.md | 30 | مستخرج مرجع مالك | غير مصرح في الاسم |
| docs/mizanbaseline/official-reference-extracts/MIZAN_Decision_Log_v0.1.extract.md | 142 | مستخرج مرجع مالك | v0.1 |
| docs/mizanbaseline/official-reference-extracts/MIZAN_Master_Reference_v0.1.extract.md | 149 | مستخرج مرجع مالك | v0.1 |
| docs/reference-mirror-sync-integration.md | 72 | مرجع تشغيل/دليل تسليم | غير مصرح في الاسم |
| scripts/ci/check-contract-manifest.mjs | 84 | تحقق manifest | غير مصرح في الاسم |
| supabase/migrations/20261025121000_restore_meter_business_date_contract.sql | 49 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/migrations/20261025122000_restore_audit_event_id_contract.sql | 12 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/migrations/20261027130000_align_reference_admin_rls_helper.sql | 98 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/migrations/20261128210000_preserve_cleanup_reference_conflict_state.sql | 66 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/migrations/20261128240000_recheck_references_at_storage_delete.sql | 34 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/migrations/20261208180000_g8_contract_gap_closure.sql | 249 | هجرة تنفيذ عقد | غير مصرح في الاسم |
| supabase/tests/013_authorization_surface_contract.test.sql | 129 | اختبار عقد | غير مصرح |
| supabase/tests/014_update_write_boundary_contract.test.sql | 111 | اختبار عقد | غير مصرح |
| supabase/tests/015_privilege_minimization_contract.test.sql | 59 | اختبار عقد | غير مصرح |
| supabase/tests/016_billing_tariff_contract.test.sql | 138 | اختبار عقد | غير مصرح |
| supabase/tests/017_tariff_engine_contract.test.sql | 26 | اختبار عقد | غير مصرح |
| supabase/tests/018_payment_approval_contract.test.sql | 13 | اختبار عقد | غير مصرح |
| supabase/tests/019_central_governance_user_administration_contract.test.sql | 20 | اختبار عقد | غير مصرح |
| supabase/tests/021_subtenant_production_contract.test.sql | 11 | اختبار عقد | غير مصرح |
| supabase/tests/022_authenticated_rls_helper_privilege_contract.test.sql | 37 | اختبار عقد | غير مصرح |
| supabase/tests/024_production_integrity_contract.test.sql | 22 | اختبار عقد | غير مصرح |
| supabase/tests/025_customer_meter_link_date_contract.test.sql | 21 | اختبار عقد | غير مصرح |
| supabase/tests/026_meter_identity_contract.test.sql | 20 | اختبار عقد | غير مصرح |
| supabase/tests/027_meter_reading_quality_engine_contract.test.sql | 98 | اختبار عقد | غير مصرح |
| supabase/tests/028_meter_reading_quality_review_contract.test.sql | 132 | اختبار عقد | غير مصرح |
| supabase/tests/029_governed_tariff_creation_contract.test.sql | 130 | اختبار عقد | غير مصرح |
| supabase/tests/029_water_production_measurement_contract.test.sql | 31 | اختبار عقد | غير مصرح |
| supabase/tests/030_no_service_role_application_contract.test.sql | 58 | اختبار عقد | غير مصرح |
| supabase/tests/031_maintenance_workflow_contract.test.sql | 98 | اختبار عقد | غير مصرح |
| supabase/tests/032_maintenance_lifecycle_final_contract.test.sql | 273 | اختبار عقد | غير مصرح |
| supabase/tests/033_extension_schema_security_contract.test.sql | 23 | اختبار عقد | غير مصرح |
| supabase/tests/034_governed_operational_reporting_contract.test.sql | 17 | اختبار عقد | غير مصرح |
| supabase/tests/035_mizan_security_definer_contract.test.sql | 50 | اختبار عقد | غير مصرح |
| supabase/tests/036_production_operational_governance_contract.test.sql | 29 | اختبار عقد | غير مصرح |
| supabase/tests/037_ai_audit_write_path_contract.test.sql | 12 | اختبار عقد | غير مصرح |
| supabase/tests/038_project_scoped_relationship_contract.test.sql | 27 | اختبار عقد | غير مصرح |
| supabase/tests/039_password_state_authority_contract.test.sql | 25 | اختبار عقد | غير مصرح |
| supabase/tests/040_existing_customer_meter_contract.test.sql | 12 | اختبار عقد | غير مصرح |
| supabase/tests/041_invoker_report_schema_usage_contract.test.sql | 30 | اختبار عقد | غير مصرح |
| supabase/tests/042_permission_resolution_contract.test.sql | 36 | اختبار عقد | غير مصرح |
| supabase/tests/044_payment_recording_lock_contract.test.sql | 18 | اختبار عقد | غير مصرح |
| supabase/tests/045_project_lifecycle_access_contract.test.sql | 43 | اختبار عقد | غير مصرح |
| supabase/tests/047_customer_history_delete_contract.test.sql | 49 | اختبار عقد | غير مصرح |
| supabase/tests/051_meter_business_date_contract.test.sql | 56 | اختبار عقد | غير مصرح |
| supabase/tests/052_audit_event_id_contract.test.sql | 34 | اختبار عقد | غير مصرح |
| supabase/tests/055_postgis_api_surface_contract.test.sql | 34 | اختبار عقد | غير مصرح |
| supabase/tests/057_production_reading_ocr_metadata_contract.test.sql | 50 | اختبار عقد | غير مصرح |
| supabase/tests/061_private_trigger_routine_acl_contract.test.sql | 56 | اختبار عقد | غير مصرح |
| supabase/tests/065_api_role_maintain_acl_contract.test.sql | 53 | اختبار عقد | غير مصرح |
| supabase/tests/065_reference_admin_rls_helper_contract.test.sql | 66 | اختبار عقد | غير مصرح |
| supabase/tests/066_profiles_select_authorization_contract.test.sql | 81 | اختبار عقد | غير مصرح |
| supabase/tests/067_a3_rls_policy_catalog_contract.test.sql | 148 | اختبار تاريخي محمي؛ غير نشط | غير مصرح |
| supabase/tests/068_a3_rls_compatibility_contract.test.sql | 102 | اختبار عقد | غير مصرح |
| supabase/tests/068_wp01_water_balance_availability_contract.test.sql | 55 | اختبار عقد | غير مصرح |
| supabase/tests/071_wp04_fixed_fee_finite_contract.test.sql | 61 | اختبار عقد | غير مصرح |
| supabase/tests/074_claim_prevent_rebinding_contract.test.sql | 69 | اختبار عقد | غير مصرح |
| supabase/tests/077_project_period_closure_contract.test.sql | 74 | اختبار عقد | غير مصرح |
| supabase/tests/078_g7_security_hardening_contract.test.sql | 76 | اختبار عقد | غير مصرح |
| supabase/tests/079_g8_root_cause_remediation_contract.test.sql | 112 | اختبار عقد | غير مصرح |
| supabase/tests/080_g8_production_baseline_upgrade_contract.test.sql | 220 | اختبار عقد | غير مصرح |
| supabase/tests/081_g8_contract_gap_closure_contract.test.sql | 102 | اختبار عقد | غير مصرح |
| supabase/tests/082_g8_reliability_and_accuracy_contract.test.sql | 65 | اختبار عقد | غير مصرح |
| supabase/tests/083_g8_tank_storage_invoice_contract.test.sql | 110 | اختبار عقد | غير مصرح |
| supabase/tests/084_wave4_supervisory_contract.test.sql | 44 | اختبار عقد | غير مصرح |
| supabase/tests/088_wp_sync_01_targeted_work_order_contract.test.sql | 73 | اختبار عقد | غير مصرح |
| supabase/tests/089_wp_sec_01_security_hardening_contract.test.sql | 253 | اختبار عقد | غير مصرح |
| supabase/tests/090_wp_closure_and_baseline_contract.test.sql | 179 | اختبار عقد | غير مصرح |
| supabase/tests/091_wp_metrics_offline_and_acceptance_contract.test.sql | 182 | اختبار عقد | غير مصرح |
| supabase/tests/ops_work_order_acl_contract.test.sql | 48 | اختبار عقد | غير مصرح |

جميع مسارات العقد المطلوبة موجودة. MISSING (في المستودع فقط): MIZAN_Master_Reference_v0.1.docx؛ MIZAN_Current_System_Baseline_v0.1.docx؛ MIZAN_Decision_Log_v0.1.docx. توجد مستخرجاتها النصية تحت official-reference-extracts، لا يثبت ذلك غياب أصول المالك. ملف Product Reference DOCX موجود binary؛ لم يُعد استخلاصه في هذه الجولة. Authority Index:10–18 يحدد سلطة قرارات المالك الصريحة، Master Reference، System Baseline، Product Reference التكميلي، MD المشتق، Execution Contract، ثم وثائق التسليم/المعمارية؛ الكود دليل لا مرجع سلطة. Governance Closure Register وParity Audit يبقيان semantic parity OPEN؛ لا إعادة إعلان G1 closed. D-012 أربعة أدوار؛ نقل القرار للأصل غير مغلق، RG-01 canonical execution prompt v2.0 غير مثبت.

## 2–4. استخراج العقد ومصفوفة الأدلة والمطابقة
مراجع ملفات الواجهة مختصرة باسمها الفريد تحت src/pages أو src/context أو src/lib حسب المسارات الموضحة أدناه؛ mizan-copilot/index.ts تحت supabase/functions. أرقام الاختبارات تحيل لاسم الملف الكامل في الجرد (029_water_production و068_wp01 و068_a3 لتمييز المكرر). Test evidence: الأرقام 952/952 pgTAP، 106/106 Bun، 43/43 Chromium Playwright، 091 منفرداً 11/11 **موثقة في docs/g8/FINAL_RELEASE_READINESS_REPORT.md:3–5,37–61** بتاريخ 2026-12-13 على worktree main 7136ac مع تغييرات؛ manifest في docs/g8/CANONICAL_TEST_MANIFEST.md. لا raw logs مستقلة لكل حالة، ولا إعادة تشغيل في هذه الجولة؛ ذكر اسم الاختبار ربط تغطية من المصدر/manifest بنتيجة التجميع الموثقة، لا إثبات مستقل لنتيجة كل ملف. 43=1 closure+1 operational+16 MRX+25 onboarding. 067 تاريخي محمي خارج المجموعة النشطة. أي تحقق إنتاجي سلوكي غير منفذ هنا. D1–D9 نتائج catalog/قراءة مباشرة، ليست استدعاء وظيفياً.

| ID | القسم | سطر العقد | النص الحرفي | المتطلب | Code evidence | Live evidence | Test evidence (حدود أعلاه) | الحالة | الفجوة | الأولوية |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| §1.1 | Scope | 5 | MIZAN AI is a production platform for governance, measurement, operation and sustainability of rural water services. It is not an ERP system. | منصة حوكمة مياه ريفية | DELIVERY_PACK.md; src/pages/ReportsPage.tsx:221–232 | D3,D9 | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §1.2 | Scope | 7 | The authoritative production Supabase project is `dofteozulbjwnzofcfmo` (MIZAN AI Production). | مشروع الإنتاج المحدد | عقد التسليم:7 | D1 اتصال ناجح بالمشروع المحدد | فحص مباشر | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §2.1 | Tenant model | 11 | - Platform Owner / Platform Administrator | طبقة مالك/مدير المنصة | private.mizan_require_project_manager | D8 فصل الدور | 089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §2.2 | Tenant model | 12 | - Central governance tenant: هيئة مياه الريف بمحافظة تعز | المستأجر المركزي المحدد | ProjectContext.tsx:27–57 | D5 اسم مطابق ونشط | 019 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §2.3 | Tenant model | 13 | - Child tenant: one rural water project per tenant | مشروع واحد لكل مستأجر فرعي | RPC provisioning | D5 ستة مستأجرين فرعيين لكل منهم مشروع واحد | 019 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §2.4 | Tenant model | 15 | All operational data is project-scoped. RLS, RPC authorization, Storage policies, reports, search and audit boundaries must preserve tenant isolation. | نطاق المشروع لكل البيانات التشغيلية | 038:4–18; ProjectContext.tsx:27–57 | D2,D3 وجود الحواجز والأعمدة | 038,089 | 🟡 PARTIAL | لم يتحقق سلوك كل علاقة وكل مسار قراءة وكتابة عبر مستأجرين | P0 |
| §2.5 | Tenant model | 15 | All operational data is project-scoped. RLS, RPC authorization, Storage policies, reports, search and audit boundaries must preserve tenant isolation. | عزل RLS/RPC/Storage والتقارير والبحث والتدقيق | 089:6–48,150–157; ProjectContext.tsx:27–57 | D2,D7,D8 | 089; operational-cycle.spec.ts:393–457 | 🟡 PARTIAL | الكتالوج والاختبار المحلي لا يثبتان جميع مسارات الإنتاج بما فيها البحث والتدقيق | P0 |
| §3.1 | Canonical operational roles | 19 | Each child project is provisioned with exactly four operational identities: | أربع هويات تشغيلية لكل مشروع نشط فعلياً | D-012; provisioning RPC | D5 مشروعان فعالان بأربع هويات لكل منهما؛ انظر 11.3 للحالة المؤرشفة | 019,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.2 | Canonical operational roles | 21 | 1. `project_manager` — مدير المشروع | مدير المشروع | private.mizan_require_project_manager | D5,D8 مدير واحد لكل مشروع فعال | 089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.3 | Canonical operational roles | 22 | 2. `meter_reader` — قارئ العدادات | قارئ العدادات | 042:21–23 | D5,D7 | 042 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.4 | Canonical operational roles | 23 | 3. `collection_officer` — المحصل | المحصل | mizan_review_payment | D5,D7 | 018 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.5 | Canonical operational roles | 24 | 4. `operations_maintenance` — مسؤول التشغيل والصيانة | مسؤول التشغيل والصيانة | mizan_report_fault_with_impact | D5,D7 | 088,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.6 | Canonical operational roles | 26 | The platform administrator is a technical platform role, not a project operator. | مدير المنصة تقني لا مشغل | private.mizan_require_project_manager; migration 20261217020000 | D8 رفض صريح في حارس المدير؛ صلاحيات catalog أوسع | 089 | 🟡 PARTIAL | لم يثبت الرفض لكل RPC تشغيلي | P0 |
| §3.7 | Canonical operational roles | 28 | Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs. | عدم تخزين بيانات اعتماد في جداول التطبيق | AuthContext.tsx:14,17–19; OnboardingPage.tsx:28–31 | D4 لا أسماء أعمدة كلمات مرور سوى must_change_password | 039,074 | 🟡 PARTIAL | أسماء الأعمدة لا تثبت عدم وجود أسرار في قيم أو مسارات أخرى | P0 |
| §3.8 | Canonical operational roles | 28 | Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs. | Supabase Auth ورمز تهيئة محدود المدة | OnboardingPage.tsx:28–31,57–61; mizan_claim_subtenant_user_slot | D8,D9 SHA256 وحالة pending وانتهاء؛ 72 ساعة | 074; onboarding.spec.ts:136,178,244 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §3.9 | Canonical operational roles | 28 | Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs. | عدم كشف كلمات المرور الأولية عبر API | AuthContext.tsx:14; OnboardingPage.tsx:57–61 | D4,D8 | 074; onboarding.spec.ts | 🟡 PARTIAL | لا تدقيق شامل لاستجابات كل API الفعلية | P0 |
| §4.1 | Segregation of duties | 32 | - Meter readers capture meter evidence; they do not approve financial records. | القارئ يلتقط ولا يعتمد مالياً | 042:21–23; mizan_review_payment | D7 صلاحيات القراءة والالتقاط دون اعتماد | 042,018 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §4.2 | Segregation of duties | 33 | - Collection officers record payments; approval is controlled separately. | المحصل يسجل والاعتماد منفصل | mizan_review_payment | D7 collection.record مقابل collection.approve ومنع اعتماد الذات | 018,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §4.3 | Segregation of duties | 34 | - Operations/maintenance executes field maintenance and interruption evidence. | التشغيل والصيانة والأدلة | mizan_capture_interruption_meter_reading; MaintenancePage.tsx:158–159 | D7 صلاحيات التشغيل والتقاط الإنتاج | 088,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §4.4 | Segregation of duties | 35 | - Project managers control project configuration and governed approvals. | المدير يضبط ويعتمد | private.mizan_require_project_manager; mizan_review_payment | D7,D8 | 018,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §4.5 | Segregation of duties | 36 | - Central governance manages project users through scoped database RPCs. | إدارة مستخدمين مركزية بنطاق RPC | 019:3–5; ProjectContext.tsx:27–57 | D7 governance.users.manage/provision | 019,074 | 🟡 PARTIAL | لم يثبت كل مسار إدارة مستخدم عبر مشروع غير مصرح في الإصدار المنشور | P1 |
| §4.6 | Segregation of duties | 37 | - Direct browser writes to governed operational tables are denied where an authoritative RPC exists. | منع الكتابة المباشرة للجداول المحكومة | 014,015,089 | D4 منع I/U/D على سبعة جداول | 014,015,089 | 🟡 PARTIAL | العينة ليست جميع الجداول التي لها RPC حاكم | P0 |
| §5.1 | Meter identity and evidence | 41–44 | Subscriber meters retain two distinct identities: - system operational meter number - physical meter serial number | رقم تشغيلي ورقم تسلسلي منفصلان | 026; meters | D3 العمودان موجودان | 026 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.2 | Meter identity and evidence | 46 | The physical serial is the field identity used with camera/OCR evidence. A meter reading must remain linked to the correct physical meter. | الرقم الفعلي هوية دليل OCR | MeterCamera.tsx; meter-ocr.ts | D3,D7 | 026,057 | 🟡 PARTIAL | لم تثبت كل حالات الالتقاط الميدانية والربط في الإنتاج | P1 |
| §5.3 | Meter identity and evidence | 46 | The physical serial is the field identity used with camera/OCR evidence. A meter reading must remain linked to the correct physical meter. | القراءة مرتبطة بالعداد الصحيح | trg_validate_meter_reading_invariants; 038:4–18 | D3,D7 | 026,038 | 🟡 PARTIAL | وجود الحارس لا يثبت كل حالات الاستبدال والربط وعزل المشروع | P0 |
| §5.4 | Meter identity and evidence | 48 | Production-water meters follow the same distinction. Production evidence requires: | هوية مزدوجة لعداد الإنتاج | WaterProductionPage.tsx:164,249–265 | D3 عمودا الرقم | 029_water_production,057 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.5 | Meter identity and evidence | 50 | - project/meter-scoped storage path | مسار دليل الإنتاج مقيد | WaterProductionPage.tsx:271–279; mizan_capture_water_production_reading | D7 تحقق prefix وobject | 057,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.6 | Meter identity and evidence | 51 | - photograph | الصورة لازمة | WaterProductionPage.tsx:307–345; capture RPC | D3,D7 تحقق الكائن | 057 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.7 | Meter identity and evidence | 52 | - OCR-derived reading | القراءة مشتقة من OCR | WaterProductionPage.tsx:249–265,307–345 | D3,D7 RPC يستقبل القراءة والثقة | 057; operational-cycle.spec.ts:463–480+ | 🟡 PARTIAL | لم يثبت سلسلة OCR الحقيقية دون تجاوز على الإنتاج | P0 |
| §5.8 | Meter identity and evidence | 53 | - OCR confidence | ثقة OCR | WaterProductionPage.tsx:262; capture RPC | D7 تحقق 70–100 | 057 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.9 | Meter identity and evidence | 54 | - physical serial identity | الهوية التسلسلية الفيزيائية | WaterProductionPage.tsx:261; capture RPC | D7 رفض عدم تطابق الرقم المرسل | 057 | 🟡 PARTIAL | الواجهة تستعمل serial_number المسجل إذا لم يستخرج OCR رقماً؛ إثبات الهوية من الصورة غير حاسم | P1 |
| §5.10 | Meter identity and evidence | 55 | - automatic server capture timestamp | توقيت التقاط من الخادم | mizan_capture_water_production_reading | D7 now() مع device_captured_at مستقل | 057,080 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §5.11 | Meter identity and evidence | 56 | - optional GPS evidence | GPS اختياري | WaterProductionPage.tsx:307–345 | D3 حقول GPS قابلة للإرسال | 057; operational-cycle.spec.ts | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §6.1 | Water production | 60 | Water production is measured independently from subscriber consumption. | قياس الإنتاج مستقل عن استهلاك المشترك | 029_water_production; mizan_operational_report | D3 جداول إنتاج مستقلة | 029_water_production,091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §6.2 | Water production | 62–66 | The production authority is based on: `pump_operation_cycles.production_m3` derived from start/stop production-meter readings. | سلطة الإنتاج من دورة البدء والإيقاف | mizan_start_pump_operation_cycle; mizan_stop_pump_operation_cycle | D9 start/stop IDs وproduction_m3 | 029_water_production,091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §6.3 | Water production | 68 | Production data is not substituted with static `wells.daily_output_m3` values when calculating period production. | عدم التعويض بالقيمة الثابتة للبئر | migration 20261217040000:38–64; mizan_operational_report | D8 مصدر completed cycles | 068_wp01,091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.1 | Faults and interruptions | 72 | A maintenance fault and an actual service/production interruption are separate records. | العطل والانقطاع سجلان منفصلان | mizan_report_fault_with_impact | D3,D9 سجلان وربط | 036 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.2 | Faults and interruptions | 74–76 | When a fault causes an actual interruption: - report timestamp is preserved | حفظ توقيت البلاغ | mizan_report_fault_with_impact | D9 v_now | 036 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.3 | Faults and interruptions | 77 | - actual start time is preserved | حفظ بدء الانقطاع الفعلي | mizan_report_fault_with_impact | D9 observed start | 036 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.4 | Faults and interruptions | 78 | - an explanation is required when the observed start differs materially from report time | سبب اختلاف التوقيت الجوهري | mizan_report_fault_with_impact | D9 فرق أكبر من 60 ثانية يتطلب السبب | 036 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.5 | Faults and interruptions | 79 | - the interruption is linked to the originating fault | ربط الانقطاع بالعطل | mizan_report_fault_with_impact | D3,D9 fault_id | 036 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.6 | Faults and interruptions | 81 | At interruption stop and restart, production-meter evidence can be captured through the governed interruption-evidence RPC. The evidence path is bound to the project, production meter and interruption. | التقاط دليل توقف وعودة عبر RPC | mizan_capture_interruption_meter_reading; mizan_restore_service_interruption | D7,D8 ربط دليل توقف وعودة | 036,090 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.7 | Faults and interruptions | 81 | At interruption stop and restart, production-meter evidence can be captured through the governed interruption-evidence RPC. The evidence path is bound to the project, production meter and interruption. | مسار دليل الانقطاع محدد النطاق | interruption-evidence-upload.ts; capture RPC | D7 intent/owner/expiry/prefix | 036,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §7.8 | Faults and interruptions | 83 | Potential affected production is an estimate based on an available reference production rate and outage duration. It is not labelled as actual water loss. | تقدير الإنتاج المتأثر بمعدل ومدة | mizan_restore_service_interruption | D8 تعريف تقدير وتغطية | 036,091 | 🟡 PARTIAL | لم يختبر اختيار معدل المرجع وحالات غيابه ميدانياً في الإصدار الحالي | P1 |
| §7.9 | Faults and interruptions | 83 | Potential affected production is an estimate based on an available reference production rate and outage duration. It is not labelled as actual water loss. | لا تسمية التقدير فاقداً فعلياً | ReportsPage.tsx:254–256; DashboardPage.tsx:94–131 | D3,D8 حقول مستقلة | 091 | 🟡 PARTIAL | لم يراجع كل عنوان ومخرج وتصدير وإجابة Copilot | P1 |
| §8.1 | Reporting contract | 87 | The selected report period is a single start/end date range. | فترة تقرير واحدة | ReportsPage.tsx:30–32,63–73 | D8 تقرير له start/end | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §8.2 | Reporting contract | 89 | Database reporting functions use an exclusive end boundary internally. The UI converts the user's inclusive end date to the next calendar day without timezone-dependent date arithmetic. | نهاية حصرية في DB | migration 20261217040000:18–19,32,38–64 | D8 >= start و< end | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §8.3 | Reporting contract | 89 | Database reporting functions use an exclusive end boundary internally. The UI converts the user's inclusive end date to the next calendar day without timezone-dependent date arithmetic. | تحويل نهاية UI إلى اليوم التالي | report-utils.ts:10–15,31–40; report-utils.test.ts:21–31 | D8 توافق حد RPC | Bun; report-utils.test.ts | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §8.4 | Reporting contract | 91 | Production, consumption, billing, collection, readings, faults, maintenance and interruptions must use the same selected period semantics. | معنى فترة موحد لكل المؤشرات | ReportsPage.tsx:63–73,105; migration 20261217040000:38–64 | D8 حد موحد للتقرير؛ قائمة الانقطاعات overlap مقابل عدد starts | 091 | 🟡 PARTIAL | لم يثبت تعريف موحد لكل مؤشر وتفصيل؛ اختلاف overlap/starts قد يكون مقصوداً لا خطأ مثبتاً | P0 |
| §8.5 | Reporting contract | 93 | Operational reporting is the authority for executive KPIs. The water-balance view is security-invoker and uses governed production cycles and valid recorded consumption statuses. | التقرير التشغيلي سلطة KPI | DashboardPage.tsx:81–84,94–131; ReportsPage.tsx:63–73 | D8 التقرير الحاكم | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §8.6 | Reporting contract | 93 | Operational reporting is the authority for executive KPIs. The water-balance view is security-invoker and uses governed production cycles and valid recorded consumption statuses. | view invoker ودورات وحالات استهلاك معتمدة | mizan_water_balance | D3,D8 security_invoker=true والحالات not_required/confirmed/accepted/approved | 068_wp01,091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.1 | Analytics and intelligence | 99 | - measured production | تمييز الإنتاج المقاس | ReportsPage.tsx:221–232 | D8 | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.2 | Analytics and intelligence | 100 | - recorded consumption | تمييز الاستهلاك المسجل | ReportsPage.tsx:221–232 | D8 | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.3 | Analytics and intelligence | 101 | - water-balance gap | تمييز فجوة الميزان | ReportsPage.tsx:221–232,274–278 | D8 | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.4 | Analytics and intelligence | 102 | - potential affected production | تمييز الإنتاج المحتمل التأثر | ReportsPage.tsx:254–256 | D3,D8 | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.5 | Analytics and intelligence | 103 | - theoretical coverage equivalent | تمييز مكافئ التغطية النظري | mizan_restore_service_interruption | D8 potential*1000/benchmark | 091 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.6 | Analytics and intelligence | 105 | A water-balance gap is not automatically called final NRW/water loss. | عدم تسمية الفجوة NRW النهائي تلقائياً | ReportsPage.tsx:274–278; DashboardPage.tsx:94–131 | D8 gap وstorage-adjusted وNRW منفصلة | 091:84–99,111–127 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §9.7 | Analytics and intelligence | 107 | Copilot and dashboards must use the same governed reporting semantics as the operational reports and must not reintroduce legacy production or payment status calculations. | Copilot ولوحات القيادة بنفس الدلالة دون حساب قديم | mizan-copilot/index.ts:113,124,132,147,214; DashboardPage.tsx:81–131 | D8 مرجع DB موجود | 037,091 | 🟡 PARTIAL | مصدر Edge المنشور فعلياً والاستجابات لم تطابق مباشرة مع SHA | P0 |
| §10.1 | Security boundary | 111 | - No application path uses Supabase `service_role`. | لا مسار تطبيق يستخدم service_role | 030; mizan-copilot/index.ts | D7,D8 grants إدارية لا تثبت استعمال التطبيق | 030,089 | 🟡 PARTIAL | لم يتتبع كل runtime/Edge credential؛ الاستثناء الإداري ليس استعمالاً مثبتاً | P0 |
| §10.2 | Security boundary | 112 | - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. | مصادقة وتفويض SECURITY DEFINER | 035,089:6–48,150–157 | D7 89 public و45 private؛ 3 anon PostGIS؛ حراس نموذجية | 035,089 | 🟡 PARTIAL | لم يختبر كل توقيع وكل دور فعلياً في الإنتاج | P0 |
| §10.3 | Security boundary | 112 | - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. | الدوال الجديدة search_path فارغ وأسماء مؤهلة | migration 20261217020000:5–36 | D7 81/89 public و45/45 private فارغة؛ 5 legacy و3 PostGIS غير فارغة | 089 | 🟡 PARTIAL | لا مطابقة كاملة لتاريخ إنشاء كل توقيع وتأهيل كل مرجع | P1 |
| §10.4 | Security boundary | 112 | - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. | الاحتفاظ بتثبيت pg_catalog, public لدالتي إغلاق الفترة | migration 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:18–19 | D4 كلتا الدالتين search_path فارغ | 089,090 | 🔴 NON-CONFORMANT | النص الحرفي قديم مقارنة بتقوية أمنية أحدث؛ لا ثغرة مثبتة | P1 |
| §10.5 | Security boundary | 113 | - Tenant/project isolation is enforced in the database, not only in the UI. | عزل مشروع/مستأجر داخل DB | private.mizan_can_access_project; 068_a3,089 | D2,D8 | 068_a3,089 | 🟡 PARTIAL | لم يثبت مصفوفة جميع المسارات live | P0 |
| §10.6 | Security boundary | 114 | - Storage paths are project-scoped and evidence-specific. | مسارات Storage خاصة بالمشروع والدليل | WaterProductionPage.tsx:271–279; interruption-evidence-upload.ts | D7 bucket خاص وpolicies scoped | 036,057,089 | 🟢 CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت | - |
| §10.7 | Security boundary | 115 | - Legacy direct operational RPCs are retired when replaced by governed lifecycle RPCs. | إيقاف RPC القديمة بعد الاستبدال | mizan_report_fault; mizan_report_service_interruption | D9 authenticated EXECUTE false للاثنتين والبديل true | 030,089 | 🟡 PARTIAL | لم يحصر كل توقيع legacy وسلوك كل عميل قديم | P0 |
| §11.1 | Release verification | 121 | 1. Repository migration chain must be reconciled with production migration history/schema. | تسوية سلسلة الهجرات مع الإنتاج | 195 ملف migration في الشجرة | D6 204 سجل؛ 18 version +111 name؛ 66 ملف و63 سجل غير مربوطين بهذه المطابقة | 080,089,090,091 | 🟡 PARTIAL | المطابقة الاسمية ليست تكافؤاً بنيوياً؛ لا تفسير كامل لكل alias/قرار | P0 |
| §11.2 | Release verification | 122 | 2. Central governance project loading must use the current authenticated database path. | تحميل مشاريع الحوكمة بالمسار الحالي | ProjectContext.tsx:27–57 | D5,D7,D8 | 019; operational-cycle.spec.ts | 🟡 PARTIAL | لم يختبر تحميل الحوكمة من الواجهة المنشورة | P1 |
| §11.3 | Release verification | 123 | 3. Every active project must have the operational roles required by its contract. | كل مشروع status=active له أدواره | docs/g7/EVID-OPS-428_SUMMARY.md:5–17; docs/g7/11_GO_NO_GO_CRITERIA.md:12–15 | D5 ثلاثة active؛ اثنان تحت مستأجر active لهما أربع هويات؛ الثالث تحت archived بلا مستخدمين؛ D8 يمنع الوصول | 019,089 | 🔴 NON-CONFORMANT | OBS-02 معروفة؛ تناقض حرفي في lifecycle وليس انكشاف بيانات مثبتاً | P1 |
| §11.4 | Release verification | 124 | 4. Production measurement must pass a complete camera → OCR → evidence → cycle → production flow. | اختبار سلسلة إنتاج كاملة | tests/e2e/operational-cycle.spec.ts:315,463–480+ | D3,D7,D9 بنية فقط | Playwright operational-cycle 1/1 موثق محلياً | 🟡 PARTIAL | لا اختبار كاميرا ميداني مؤكد على الإصدار المنشور | P0 |
| §11.5 | Release verification | 125 | 5. Reports must pass boundary tests for the first and last selected dates. | اختبار أول وآخر يوم | report-utils.test.ts:21–31; 091 | D8 الحدود موجودة | Bun و091 موثقان محلياً | 🟡 PARTIAL | لا evidence لكل مؤشر على الحدود في الإنتاج | P0 |
| §11.6 | Release verification | 126 | 6. Password recovery must be verified against the actual production origin and Supabase redirect configuration. | استعادة كلمة المرور على origin الفعلي وإعدادات redirect | AuthContext.tsx:17–19; ResetPasswordPage.tsx:27; onboarding.spec.ts:83 | لم تُقرأ إعدادات Auth الفعلية ولم يرسل بريد | محلي mock؛ production UNVERIFIED | ⚫ UNVERIFIED | لا دليل recovery حقيقي من origin الإنتاج | P0 |
| §11.7 | Release verification | 127 | 7. Security and performance advisors must be reviewed after schema changes. | مراجعة Security/Performance Advisors بعد التغيير | DELIVERY_PACK.md; migration history | لم تستدع Advisors بعد الهجرات في هذه الجولة SELECT-only | UNVERIFIED | ⚫ UNVERIFIED | لا snapshot حديث للـ advisors أو disposition | P0 |
| §11.8 | Release verification | 128 | 8. Authenticated E2E tests must cover central governance, project users, camera/GPS, storage, billing/collection, reporting and password recovery. | E2E authenticated شامل كل الوظائف المحددة | operational-cycle.spec.ts; period-closure.spec.ts; onboarding.spec.ts; MRX browser | D7,D8 بنية لا سلوك منشور | 43/43 محلي موثق؛ لا raw logs؛ recovery mock | 🟡 PARTIAL | لا إثبات مستقل شامل لكل السيناريوهات وGPS/استعادة كلمة المرور على الإصدار | P0 |
| §11.9 | Release verification | 129 | 9. Merge and production deployment are prohibited until all release blockers are independently verified. | التحقق المستقل من blockers قبل الدمج والنشر | docs/g7/11_GO_NO_GO_CRITERIA.md; docs/g8/RELEASE_NOTES_2026-12-14.md:14–19 | PR140 merged؛ CI failed؛ HTTP غير مثبت | 952/106/43 موثقة محلياً | 🟡 PARTIAL | استثناء Billing موثق لكن لا إثبات مستقل شامل لكل blockers/قبول HTTP وUAT | P0 |
| §12.1 | Current development branch | 133–135 | The current implementation branch is: `feature/production-operational-governance-final` | فرع التطوير الحالي كما يسميه العقد | GitHub branch feature/production-operational-governance-final @ 5ae221f12033ba6e01dae8087cb9bdf80760ad18 | N/A DB | GitHub metadata | 🔴 NON-CONFORMANT | اسم فرع تاريخي 2026-09-30؛ المرجع الفعلي main SHA | P2 |
| §12.2 | Current development branch | 137 | Its review PR is intentionally separate from `main`. Production deployment must not be treated as updated until the branch is merged and a new production deployment is verified. | عدم اعتبار الإنتاج محدثاً قبل إثبات الدمج والنشر | PR140; docs/g8/RELEASE_NOTES_2026-12-14.md:14–19 | دمج مؤكد؛ Vercel context success للمستهدف؛ HTTP غير مثبت | smoke production UNVERIFIED | 🟡 PARTIAL | READY وسجل الدمج لا يثبتان استجابة التطبيق ونسخة runtime | P0 |

## 4.1 ملخص وQ1–Q5
| Metric | Value |
| --- | --- |
| Contract clauses analyzed | 76 |
| 🟢 CONFORMANT | 44 (57.89%) |
| 🟡 PARTIAL | 27 (35.53%) |
| 🔴 NON-CONFORMANT | 3 (3.95%) |
| ⚫ UNVERIFIED | 2 (2.63%) |
| ⚪ N/A | 0 (0.00%) |
| Overall Conformance | 57.89% |
| P0 gaps | 20 |
| P1 gaps | 9 |
| P2 gaps | 1 |

- Q1: 57.89% (44/76).
- Q2: P0 partial/nonconformant 20: §2.4, §2.5, §3.6, §3.7, §3.9, §4.6, §5.3, §5.7, §8.4, §9.7, §10.1, §10.2, §10.5, §10.7, §11.1, §11.4, §11.5, §11.8, §11.9, §12.2. P0 UNVERIFIED إضافية: §11.6، §11.7؛ لا P0 NON-CONFORMANT مثبت بهذا الفحص.
- Q3: P1 9: §4.5, §5.2, §5.9, §7.8, §7.9, §10.3, §10.4, §11.2, §11.3.
- Q4: P2 1: §12.1.
- Q5: PARTIAL؛ مطابقة بنيوية واسعة مع فجوات أدلة إطلاق وسلوك، وثلاثة تعارضات حرفية تتطلب قراراً؛ لا توقيع قبول مؤسسي.

## 5. تفصيل الفجوات
### Gap: §2.4 — نطاق المشروع لكل البيانات التشغيلية
- **المتطلب:** All operational data is project-scoped. RLS, RPC authorization, Storage policies, reports, search and audit boundaries must preserve tenant isolation. (L15).
- **الوضع الحالي:** 038:4–18; ProjectContext.tsx:27–57؛ D2,D3 وجود الحواجز والأعمدة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يتحقق سلوك كل علاقة وكل مسار قراءة وكتابة عبر مستأجرين.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبارات مصفوفة العلاقات والنطاق. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §2.5 — عزل RLS/RPC/Storage والتقارير والبحث والتدقيق
- **المتطلب:** All operational data is project-scoped. RLS, RPC authorization, Storage policies, reports, search and audit boundaries must preserve tenant isolation. (L15).
- **الوضع الحالي:** 089:6–48,150–157; ProjectContext.tsx:27–57؛ D2,D7,D8.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** الكتالوج والاختبار المحلي لا يثبتان جميع مسارات الإنتاج بما فيها البحث والتدقيق.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار سلبي وإيجابي لجميع المسارات على بيئة معزولة مطابقة. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §3.6 — مدير المنصة تقني لا مشغل
- **المتطلب:** The platform administrator is a technical platform role, not a project operator. (L26).
- **الوضع الحالي:** private.mizan_require_project_manager; migration 20261217020000؛ D8 رفض صريح في حارس المدير؛ صلاحيات catalog أوسع.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يثبت الرفض لكل RPC تشغيلي.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مصفوفة منع مدير المنصة لكل إجراء مع إثبات السماح التقني. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §3.7 — عدم تخزين بيانات اعتماد في جداول التطبيق
- **المتطلب:** Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs. (L28).
- **الوضع الحالي:** AuthContext.tsx:14,17–19; OnboardingPage.tsx:28–31؛ D4 لا أسماء أعمدة كلمات مرور سوى must_change_password.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** أسماء الأعمدة لا تثبت عدم وجود أسرار في قيم أو مسارات أخرى.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مراجعة تدفق الأسرار والكتابة والسجلات دون إظهار قيم حساسة. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §3.9 — عدم كشف كلمات المرور الأولية عبر API
- **المتطلب:** Credentials are never stored in MIZAN application tables. User onboarding uses Supabase Auth and a short-lived onboarding token; initial passwords are not exposed by application APIs. (L28).
- **الوضع الحالي:** AuthContext.tsx:14; OnboardingPage.tsx:57–61؛ D4,D8.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لا تدقيق شامل لاستجابات كل API الفعلية.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبارات منع كشف الاعتماد في الاستجابات والسجلات. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §4.5 — إدارة مستخدمين مركزية بنطاق RPC
- **المتطلب:** - Central governance manages project users through scoped database RPCs. (L36).
- **الوضع الحالي:** 019:3–5; ProjectContext.tsx:27–57؛ D7 governance.users.manage/provision.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يثبت كل مسار إدارة مستخدم عبر مشروع غير مصرح في الإصدار المنشور.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار scoped RPC لعمليات المستخدمين. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §4.6 — منع الكتابة المباشرة للجداول المحكومة
- **المتطلب:** - Direct browser writes to governed operational tables are denied where an authoritative RPC exists. (L37).
- **الوضع الحالي:** 014,015,089؛ D4 منع I/U/D على سبعة جداول.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** العينة ليست جميع الجداول التي لها RPC حاكم.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** حصر كامل للجدول↔RPC واختبار منح ورفض. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §5.2 — الرقم الفعلي هوية دليل OCR
- **المتطلب:** The physical serial is the field identity used with camera/OCR evidence. A meter reading must remain linked to the correct physical meter. (L46).
- **الوضع الحالي:** MeterCamera.tsx; meter-ocr.ts؛ D3,D7.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم تثبت كل حالات الالتقاط الميدانية والربط في الإنتاج.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبارات mismatch والصور الفعلية. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §5.3 — القراءة مرتبطة بالعداد الصحيح
- **المتطلب:** The physical serial is the field identity used with camera/OCR evidence. A meter reading must remain linked to the correct physical meter. (L46).
- **الوضع الحالي:** trg_validate_meter_reading_invariants; 038:4–18؛ D3,D7.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** وجود الحارس لا يثبت كل حالات الاستبدال والربط وعزل المشروع.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار سلبي للعداد الخاطئ والاستبدال والتزامن. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §5.7 — القراءة مشتقة من OCR
- **المتطلب:** - OCR-derived reading (L52).
- **الوضع الحالي:** WaterProductionPage.tsx:249–265,307–345؛ D3,D7 RPC يستقبل القراءة والثقة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يثبت سلسلة OCR الحقيقية دون تجاوز على الإنتاج.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار كاميرا/OCR/رفض القيم غير الموثقة. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §5.9 — الهوية التسلسلية الفيزيائية
- **المتطلب:** - physical serial identity (L54).
- **الوضع الحالي:** WaterProductionPage.tsx:261; capture RPC؛ D7 رفض عدم تطابق الرقم المرسل.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** الواجهة تستعمل serial_number المسجل إذا لم يستخرج OCR رقماً؛ إثبات الهوية من الصورة غير حاسم.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** حسم سياسة عدم اكتشاف الرقم واختبار رفض/مراجعة موثقة. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §7.8 — تقدير الإنتاج المتأثر بمعدل ومدة
- **المتطلب:** Potential affected production is an estimate based on an available reference production rate and outage duration. It is not labelled as actual water loss. (L83).
- **الوضع الحالي:** mizan_restore_service_interruption؛ D8 تعريف تقدير وتغطية.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يختبر اختيار معدل المرجع وحالات غيابه ميدانياً في الإصدار الحالي.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار حدود المدة ومرجع المعدل وعدم التوفر. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §7.9 — لا تسمية التقدير فاقداً فعلياً
- **المتطلب:** Potential affected production is an estimate based on an available reference production rate and outage duration. It is not labelled as actual water loss. (L83).
- **الوضع الحالي:** ReportsPage.tsx:254–256; DashboardPage.tsx:94–131؛ D3,D8 حقول مستقلة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يراجع كل عنوان ومخرج وتصدير وإجابة Copilot.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** تدقيق تسميات جميع القنوات. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §8.4 — معنى فترة موحد لكل المؤشرات
- **المتطلب:** Production, consumption, billing, collection, readings, faults, maintenance and interruptions must use the same selected period semantics. (L91).
- **الوضع الحالي:** ReportsPage.tsx:63–73,105; migration 20261217040000:38–64؛ D8 حد موحد للتقرير؛ قائمة الانقطاعات overlap مقابل عدد starts.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يثبت تعريف موحد لكل مؤشر وتفصيل؛ اختلاف overlap/starts قد يكون مقصوداً لا خطأ مثبتاً.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مصفوفة دلالة الفترة لكل مصدر ومؤشر مع اختبارات الحدود. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §9.7 — Copilot ولوحات القيادة بنفس الدلالة دون حساب قديم
- **المتطلب:** Copilot and dashboards must use the same governed reporting semantics as the operational reports and must not reintroduce legacy production or payment status calculations. (L107).
- **الوضع الحالي:** mizan-copilot/index.ts:113,124,132,147,214; DashboardPage.tsx:81–131؛ D8 مرجع DB موجود.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** مصدر Edge المنشور فعلياً والاستجابات لم تطابق مباشرة مع SHA.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مطابقة النشر وgolden dataset لكل قناة ورفض fallback قديم. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §10.1 — لا مسار تطبيق يستخدم service_role
- **المتطلب:** - No application path uses Supabase `service_role`. (L111).
- **الوضع الحالي:** 030; mizan-copilot/index.ts؛ D7,D8 grants إدارية لا تثبت استعمال التطبيق.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يتتبع كل runtime/Edge credential؛ الاستثناء الإداري ليس استعمالاً مثبتاً.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** تدقيق مصدر ونشر واتصالات كل التطبيق. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** YES جزئياً G8-P1-TICKET-01 للمساعدات فقط.

### Gap: §10.2 — مصادقة وتفويض SECURITY DEFINER
- **المتطلب:** - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. (L112).
- **الوضع الحالي:** 035,089:6–48,150–157؛ D7 89 public و45 private؛ 3 anon PostGIS؛ حراس نموذجية.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يختبر كل توقيع وكل دور فعلياً في الإنتاج.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مصفوفة EXECUTE+الحارس+اختبارات JWT والأدوار. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** YES جزئياً G8-P1-TICKET-01.

### Gap: §10.3 — الدوال الجديدة search_path فارغ وأسماء مؤهلة
- **المتطلب:** - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. (L112).
- **الوضع الحالي:** migration 20261217020000:5–36؛ D7 81/89 public و45/45 private فارغة؛ 5 legacy و3 PostGIS غير فارغة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لا مطابقة كاملة لتاريخ إنشاء كل توقيع وتأهيل كل مرجع.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** جرد تواقيع وتاريخها ومراجعة البنية دون المساس بالاستثناء. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** YES جزئياً G8-P1-TICKET-01.

### Gap: §10.4 — الاحتفاظ بتثبيت pg_catalog, public لدالتي إغلاق الفترة
- **المتطلب:** - SECURITY DEFINER functions require authentication and authorization. New functions use an empty `search_path` and schema-qualified references. The approved §6 period closure and closure lookup RPCs retain their explicitly pinned `SET search_path = pg_catalog, public` from migration `20261207210000`. (L112).
- **الوضع الحالي:** migration 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:18–19؛ D4 كلتا الدالتين search_path فارغ.
- **التصنيف:** 🔴 NON-CONFORMANT؛ Verified Finding / Deviation.
- **الفجوة:** النص الحرفي قديم مقارنة بتقوية أمنية أحدث؛ لا ثغرة مثبتة.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** قرار صريح لتحديث العقد/تحديد supersession؛ لا عكس التقوية. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §10.5 — عزل مشروع/مستأجر داخل DB
- **المتطلب:** - Tenant/project isolation is enforced in the database, not only in the UI. (L113).
- **الوضع الحالي:** private.mizan_can_access_project; 068_a3,089؛ D2,D8.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يثبت مصفوفة جميع المسارات live.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار وصول متقاطع لكل دور وكيان. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §10.7 — إيقاف RPC القديمة بعد الاستبدال
- **المتطلب:** - Legacy direct operational RPCs are retired when replaced by governed lifecycle RPCs. (L115).
- **الوضع الحالي:** mizan_report_fault; mizan_report_service_interruption؛ D9 authenticated EXECUTE false للاثنتين والبديل true.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يحصر كل توقيع legacy وسلوك كل عميل قديم.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مصفوفة legacy→replacement مع منع التنفيذ. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.1 — تسوية سلسلة الهجرات مع الإنتاج
- **المتطلب:** 1. Repository migration chain must be reconciled with production migration history/schema. (L121).
- **الوضع الحالي:** 195 ملف migration في الشجرة؛ D6 204 سجل؛ 18 version +111 name؛ 66 ملف و63 سجل غير مربوطين بهذه المطابقة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** المطابقة الاسمية ليست تكافؤاً بنيوياً؛ لا تفسير كامل لكل alias/قرار.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** خريطة provenance version/name/hash/effect وقرارات؛ لا إصلاح للسجل يدوياً. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.2 — تحميل مشاريع الحوكمة بالمسار الحالي
- **المتطلب:** 2. Central governance project loading must use the current authenticated database path. (L122).
- **الوضع الحالي:** ProjectContext.tsx:27–57؛ D5,D7,D8.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لم يختبر تحميل الحوكمة من الواجهة المنشورة.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** smoke authenticated للمستأجر المركزي. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.3 — كل مشروع status=active له أدواره
- **المتطلب:** 3. Every active project must have the operational roles required by its contract. (L123).
- **الوضع الحالي:** docs/g7/EVID-OPS-428_SUMMARY.md:5–17; docs/g7/11_GO_NO_GO_CRITERIA.md:12–15؛ D5 ثلاثة active؛ اثنان تحت مستأجر active لهما أربع هويات؛ الثالث تحت archived بلا مستخدمين؛ D8 يمنع الوصول.
- **التصنيف:** 🔴 NON-CONFORMANT؛ Verified Finding / Deviation.
- **الفجوة:** OBS-02 معروفة؛ تناقض حرفي في lifecycle وليس انكشاف بيانات مثبتاً.
- **الأولوية:** P1؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** قرار المالك لتعريف effective active أو تسوية lifecycle مع حفظ التاريخ. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.4 — اختبار سلسلة إنتاج كاملة
- **المتطلب:** 4. Production measurement must pass a complete camera → OCR → evidence → cycle → production flow. (L124).
- **الوضع الحالي:** tests/e2e/operational-cycle.spec.ts:315,463–480+؛ D3,D7,D9 بنية فقط.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لا اختبار كاميرا ميداني مؤكد على الإصدار المنشور.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار قبول ميداني مع أدلة كل خطوة. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.5 — اختبار أول وآخر يوم
- **المتطلب:** 5. Reports must pass boundary tests for the first and last selected dates. (L125).
- **الوضع الحالي:** report-utils.test.ts:21–31; 091؛ D8 الحدود موجودة.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لا evidence لكل مؤشر على الحدود في الإنتاج.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبارات fixtures موحدة تشمل timezone/leap day ومقارنة UI/DB. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.6 — استعادة كلمة المرور على origin الفعلي وإعدادات redirect
- **المتطلب:** 6. Password recovery must be verified against the actual production origin and Supabase redirect configuration. (L126).
- **الوضع الحالي:** AuthContext.tsx:17–19; ResetPasswordPage.tsx:27; onboarding.spec.ts:83؛ لم تُقرأ إعدادات Auth الفعلية ولم يرسل بريد.
- **التصنيف:** ⚫ UNVERIFIED؛ Requires Further Evidence.
- **الفجوة:** لا دليل recovery حقيقي من origin الإنتاج.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اختبار مصرح لحساب قبول وعناوين redirect. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.7 — مراجعة Security/Performance Advisors بعد التغيير
- **المتطلب:** 7. Security and performance advisors must be reviewed after schema changes. (L127).
- **الوضع الحالي:** DELIVERY_PACK.md; migration history؛ لم تستدع Advisors بعد الهجرات في هذه الجولة SELECT-only.
- **التصنيف:** ⚫ UNVERIFIED؛ Requires Further Evidence.
- **الفجوة:** لا snapshot حديث للـ advisors أو disposition.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** جلب التقارير read-only بحدود تفويض مستقلة وتوثيق التوصيات. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.8 — E2E authenticated شامل كل الوظائف المحددة
- **المتطلب:** 8. Authenticated E2E tests must cover central governance, project users, camera/GPS, storage, billing/collection, reporting and password recovery. (L128).
- **الوضع الحالي:** operational-cycle.spec.ts; period-closure.spec.ts; onboarding.spec.ts; MRX browser؛ D7,D8 بنية لا سلوك منشور.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** لا إثبات مستقل شامل لكل السيناريوهات وGPS/استعادة كلمة المرور على الإصدار.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** مصفوفة E2E وربط SHA وبيئة ونتيجة لكل سيناريو. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §11.9 — التحقق المستقل من blockers قبل الدمج والنشر
- **المتطلب:** 9. Merge and production deployment are prohibited until all release blockers are independently verified. (L129).
- **الوضع الحالي:** docs/g7/11_GO_NO_GO_CRITERIA.md; docs/g8/RELEASE_NOTES_2026-12-14.md:14–19؛ PR140 merged؛ CI failed؛ HTTP غير مثبت.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** استثناء Billing موثق لكن لا إثبات مستقل شامل لكل blockers/قبول HTTP وUAT.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** اعتماد سجل استثناءات محدد وإغلاق تحقق ما بعد النشر. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** L (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §12.1 — فرع التطوير الحالي كما يسميه العقد
- **المتطلب:** The current implementation branch is: `feature/production-operational-governance-final` (L133–135).
- **الوضع الحالي:** GitHub branch feature/production-operational-governance-final @ 5ae221f12033ba6e01dae8087cb9bdf80760ad18؛ N/A DB.
- **التصنيف:** 🔴 NON-CONFORMANT؛ Verified Finding / Deviation.
- **الفجوة:** اسم فرع تاريخي 2026-09-30؛ المرجع الفعلي main SHA.
- **الأولوية:** P2؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** تحديث نص العقد بعد اعتماد المالك مع حفظ المرجع التاريخي. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** S (تقديري).
- **مغطى في G8-P1؟** NO.

### Gap: §12.2 — عدم اعتبار الإنتاج محدثاً قبل إثبات الدمج والنشر
- **المتطلب:** Its review PR is intentionally separate from `main`. Production deployment must not be treated as updated until the branch is merged and a new production deployment is verified. (L137).
- **الوضع الحالي:** PR140; docs/g8/RELEASE_NOTES_2026-12-14.md:14–19؛ دمج مؤكد؛ Vercel context success للمستهدف؛ HTTP غير مثبت.
- **التصنيف:** 🟡 PARTIAL؛ Requires Further Evidence.
- **الفجوة:** READY وسجل الدمج لا يثبتان استجابة التطبيق ونسخة runtime.
- **الأولوية:** P0؛ بحسب أثر العزل/المعاملة/القبول أو التوثيق.
- **الإصلاح المقترح:** HTTP smoke + تحقق deployment SHA وauthenticated flows. معيار القبول: نتيجة اختبار/قرار موثق مرتبط بالمتطلب وSHA والبيئة؛ لا كتابة قبل تفويض مستقل؛ عند إصلاح مستقبلي تُراجع التبعيات ويحدد rollback قبل التنفيذ.
- **الجهد:** M (تقديري).
- **مغطى في G8-P1؟** NO.

## 6. المبادئ المعمارية
Source: docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md §12 L248–272. هذه 25 قاعدة حاكمة، وليست إعادة ادعاء تحقق كل 22 workflow أو جميع P0/P1 reference IDs؛ semantic parity مع الأصول مفتوح. حالة كل مبدأ خارج مقام درجة العقد.
| المبدأ | السطر | الحالة | الدليل |
| --- | --- | --- | --- |
| المشكلة قبل الميزة. | 248 | 🟡 PARTIAL | §1.1؛ لا تتبع كامل feature-to-decision |
| النتيجة قبل الشاشة. | 249 | 🟡 PARTIAL | §11.4، §11.8؛ قبول ميداني مفتوح |
| العمل قبل التقرير. | 250 | 🟢 CONFORMANT | §6.2، §8.5؛ المصدر دورة مكتملة |
| الحدث قبل السجل. | 251 | 🟢 CONFORMANT | §7.1–7.5؛ D9 |
| الدليل قبل الادعاء. | 252 | 🟡 PARTIAL | §5.7، §5.9 |
| الحقيقة تدخل مرة وتُستخدم حيث يلزم. | 253 | 🟡 PARTIAL | §6.2، §8.5، §9.7 |
| الحالة الحالية منفصلة عن التاريخ. | 254 | 🟡 PARTIAL | 090، closure snapshot؛ اختبار منشور غير متاح |
| الفترة التشغيلية ليست بوابة تمنع التحديث. | 255 | 🟡 PARTIAL | 090؛ قبول سلوكي شامل غير متاح |
| لا AI بلا دليل ومراجعة مناسبة. | 256 | 🟡 PARTIAL | §9.7 |
| الأتمتة حيث القاعدة واضحة والأثر آمن. | 257 | 🟡 PARTIAL | 090 trusted billing؛ الأثر الفعلي غير مثبت بالكامل |
| القرار البشري للحالات التي تحتاج حكمًا. | 258 | 🟢 CONFORMANT | 090:62–91؛ PM approval وحارس القرار |
| الأقل صلاحية هو الأصل. | 259 | 🟡 PARTIAL | §10، D7 |
| العزل يبدأ من البيانات لا من الواجهة. | 260 | 🟡 PARTIAL | §2.5، §10.5 |
| لا تقرير بلا تعريف ومصدر وزمن. | 261 | 🟡 PARTIAL | §8.4 |
| لا مؤشر بلا غرض تشغيلي أو إداري. | 262 | 🟡 PARTIAL | §9؛ التتبع الشامل للغرض غير مثبت |
| لا تنبيه بلا تفسير وإجراء متوقع. | 263 | ⚫ UNVERIFIED | لا اختبار شامل لسلوك التنبيه |
| لا عملية ميدانية حرجة بلا مسار عمل دون اتصال عند الحاجة. | 264 | 🟡 PARTIAL | WP-OFFLINE-01؛ الاختبار محلي لا يغطي كل العمليات |
| الفشل يجب أن يحافظ على البيانات والسياق. | 265 | 🟡 PARTIAL | offline local؛ قبول حالات الانقطاع الشامل غير مثبت |
| لا تغيير حساس بلا ترحيل آمن وقابل للرجوع. | 266 | 🟡 PARTIAL | reverse-DDL محفوظ؛ التنفيذ غير مثبت |
| لا ميزة جديدة لأنها ممكنة تقنيًا. | 267 | ⚫ UNVERIFIED | لا تتبع كامل للقرار والقيمة لكل ميزة |
| المرجع يصف السلوك، والتنفيذ يكتشف الواقع الحالي. | 268 | 🟡 PARTIAL | authority/parity OPEN |
| اختبار السلسلة أهم من اختبار الخطوة المنفردة. | 269 | 🟡 PARTIAL | §11.4، §11.8 |
| الزمن جزء من الحقيقة. | 270 | 🟢 CONFORMANT | §5.10، §7.2–7.4، §8.2–8.3 |
| الأثر بعد الإجراء جزء من القياس. | 271 | 🟡 PARTIAL | §7.8، §9.4–9.5 |
| الاستدامة جزء من تعريف النجاح وليست مرحلة لاحقة. | 272 | 🟡 PARTIAL | استعادة وUAT غير مثبتين |

## 7. حزمة التسليم
DELIVERY_PACK.md:5,12,27,91,93؛ G7 العام Waves 1–4 OPEN/NOT APPROVED؛ baseline تاريخي معتمد لا ينقل الاعتماد تلقائياً للإصدار الحالي. G7/11_GO_NO_GO_CRITERIA.md يوثق go لنطاق OPS المحدد مع استثناءات/waivers؛ staging canary 7/7 وT17 6/6 موثقان؛ وثائق pending الأقدم لا تعني إلغاء القرار اللاحق. Gate G Portfolio/IWA BLOCKED/OUT OF SCOPE حسب السجل التاريخي، ونجاح portfolio summary محلياً لا يغلق البوابة. G1 parity OPEN؛ G2/G3/G4/G5 لا يصدر حكم اعتماد جديد دون محضر مستقل؛ G6 scoped local PASS موثق؛ G7 العام مفتوح؛ G8 UAT/sign-off مؤسسي مفتوح. G0 لا اعتماد جديد في هذه الجولة.
PostGIS exception DEC-RM-10 Option A محفوظ: spatial_ref_sys خارج التطبيق و3 overloads st_estimatedextent anon ضمن الاستثناء؛ لا تعديل. 7 internal service_role helper grants مقبولة ضمن G8-P1-TICKET-01 (30 يوماً بعد launch) وليست إثبات مسار تطبيق. DEC-RM-09 cleanup disabled. G8-P1 backlog: إعادة CI عند حل Billing، مراجعة PostGIS سنوياً، Vercel team access. RAG DEFERRED-KI-02؛ إغلاق المتابعات التاريخية Copilot runtime/MTR-000001 غير مثبت حديثاً. RPO 24h/RTO 2h أهداف وليست قياس restore؛ reverse-DDL integrity سابقاً verified، execution UNVERIFIED. A3/§6 والإثباتات التاريخية لا تعاد فتحها تلقائياً.
G8-P0 DB: أربع هجرات مثبتة سجلّياً (D6)، frontend HTTP pending evidence. docs/g8/FINAL_RELEASE_READINESS_REPORT.md:7–20 وdocs/g8/RELEASE_NOTES_2026-12-14.md:14–19: 
| الحزمة | الدليل | الحالة المحدودة |
| --- | --- | --- |
| WP-ACCEPTANCE-01A | manifest؛ check-contract-manifest.mjs | local موثق |
| WP-SYNC-01 | 20261217010000:3–56؛ 088 | هجرة مثبتة؛ local موثق |
| WP-SEC-01 | 20261217020000؛ 089/091؛ 124 fingerprints محلية | هجرة مثبتة؛ الاستثناء محفوظ |
| WP-CLOSURE-01 | 20261217030000:6–255؛ 090 | هجرة مثبتة؛ local موثق |
| WP-BASELINE-01 | 20261217030000:256–817,825–901؛ 090 | هجرة مثبتة؛ local موثق |
| WP-METRICS-01 | 20261217040000:95–218؛ 091 | هجرة مثبتة؛ local موثق |
| WP-OFFLINE-01 | src/lib/reading-governance.ts:2–31؛ mirrorSync.ts:76–95,265–307؛ mrxOfflineQueue.ts:200–238,286–313,347–381,422–439 | local موثق؛ runtime قبول غير مثبت |
| WP-ACCEPTANCE-01 | manifest:123؛ workflow:742–744؛ scripts/ci/test-g8-production-baseline.sh:81–97 | local موثق؛ CI/UAT مستقل غير مثبت |

PR140 merged 2026-12-14 16:37:20Z؛ squash d56ab46608582de90f6b4579749f74ec8d7a18de؛ compare مع SHA التدقيق: commit واحد للأعلى، release note فقط. Vercel target mizanafterv1 context success؛ سياقان آخران failure. Release note يثبت alias/READY dpl_9bdLd6QzNQCyVhMAwFPwqcxnRnhi ويذكر تعذر HTTP DNS؛ ليس outage مثبتاً. لا HTTP/Vercel fetch مباشر جديد. GitHub runs 49337153122 database-contract، 49337152878 a3-rls-independent-contract، 49337152727 MIZAN CI: failure؛ jobs failure وlogs/steps null؛ Billing سبب مبلغ من المالك لا مثبت مستقلاً. لا نساوي local PASS بـCI PASS أو نشر READY بـUAT.

## 8. سجل الأدلة المباشرة D1–D9
كل الاستعلامات SELECT على المشروع المحدد. أمثلة إعادة تحقق catalog التالية توضح شكل الفحص، ليست ادعاء إعادة تشغيل إضافية؛ التوقيت أعلاه نافذة الجولة. لا بيانات اعتماد أو بيانات شخصية معروضة.

**D1 — الهوية:** اتصال ناجح بالمشروع. current_setting('transaction_read_only')=off (لا دليل enforcement على الجلسة، لكن جميع الاستدعاءات SELECT فقط). لا writes.

**D2 — RLS:** 35 public ordinary tables؛ 34 تطبيقية RLS=true وanon SELECT=false؛ spatial_ref_sys الاستثناء.
```sql
SELECT c.relname,c.relrowsecurity,has_table_privilege('anon',c.oid,'SELECT') FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r';
```

**D3 — البنية:** meters وwater_production_meters meter_number/serial_number؛ water_production_readings image_url/ai_confidence/ai_detected_serial_number/captured_at/device_captured_at/GPS؛ pump_operation_cycles start/stop IDs/production_m3؛ payments approval/recorded/approved/rejected؛ faults/interruption links/times/potential/coverage. mizan_water_balance security_invoker=true. 9 Storage policies.
```sql
SELECT table_name,column_name,data_type,is_nullable FROM information_schema.columns WHERE table_schema='public' AND table_name IN ('meters','water_production_meters','water_production_readings','pump_operation_cycles','payments','faults','service_interruptions');
SELECT relname,reloptions FROM pg_class WHERE relname='mizan_water_balance';
SELECT policyname,cmd,qual,with_check FROM pg_policies WHERE schemaname='storage' AND tablename='objects';
```

**D4 — حدود ACL:** authenticated INSERT/UPDATE/DELETE=false لكل meter_readings,payments,invoices,water_production_readings,pump_operation_cycles,maintenance_work_orders,audit_logs؛ اسم عمود كلمة المرور الوحيد profiles.must_change_password؛ slots token_hash. عينات RPC authenticated true/anon false؛ دالتا الإغلاق والlookup search_path="".
```sql
SELECT c.relname,has_table_privilege('authenticated',c.oid,'INSERT'),has_table_privilege('authenticated',c.oid,'UPDATE'),has_table_privilege('authenticated',c.oid,'DELETE') FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relname IN ('meter_readings','payments','invoices','water_production_readings','pump_operation_cycles','maintenance_work_orders','audit_logs');
SELECT table_schema,table_name,column_name FROM information_schema.columns WHERE column_name ILIKE '%password%';
SELECT p.oid::regprocedure,p.proconfig FROM pg_proc p WHERE p.proname LIKE '%period%clos%';
```

**D5 — population:** active parent main واحد، هيئة مياه الريف بمحافظة تعز؛ 6 child tenants (2 active،4 archived)، لكل child مشروع واحد؛ 3 projects status active، اثنان parent active ولهما 4 operational roles لكل منهما، الثالث parent archived بلا profiles/slots؛ 3 projects archived. على المشروعين النشطين فعلياً 2 من كل دور إجمالاً، central governance وviewer خارج الأربع؛ slots 4 و16 (تاريخية لا هويات مكررة مثبتة). OBS-02 معروفة لا حادث جديد. استعلامات القراءة تجميع tenants/projects/profiles/slots حسب status/role وtenant_id/project_id دون تعديل.

**D6 — ledger:** repo 195 migration SQL؛ production 204 rows. خوارزمية match exact version أولاً: 18؛ name exact stem أو stem دون version:111؛ 66 repo و63 ledger غير مطابقين بهذه القاعدة فقط. aliases وتاريخ A3 والقرارات قد تفسر الفروق؛ لا استنتاج missing/unauthorized. الأربع الأحدث:
| Repo migration | Production version |
| --- | --- |
| 20261217010000_wp_sync_01_work_order_and_manifest | 20261214143918 |
| 20261217020000_wp_sec_01_security_definer_and_duty_separation | 20261214143939 |
| 20261217030000_wp_closure_and_baseline_governance | 20261214144000 |
| 20261217040000_wp_metrics_offline_and_final_acceptance | 20261214144022 |

```sql
SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version;
```

**D7 — permissions/definers/Storage:** meter reader meter.capture/project.read، collector collection.record/project.read، PM project.manage/collection.approve، OM maintenance.execute/manage وproduction.capture/read، central governance users/manage/provision. platform_admin catalog أوسع لكن حارس PM يمنعه صراحة. public definers 89 (81 empty؛ 3 anon PostGIS)، private 45 (45 empty؛ zero anon). 5 nonempty legacy: rls_auto_enable(pg_catalog)، get_user_tenant_id، is_main_tenant_user، is_tenant_manager، validate_meter_reading_invariants(public). لا دليل أنها جديدة. bucket meter-readings private؛ JPEG/PNG/WebP؛ 10MiB. Capture checks confidence 70–100، serial normalization/mismatch، required image/object/prefix، server now() مستقل عن device capture. Payment review collection.approve ومنع self approval. Interruption intent expiry/owner/metadata. Triggers trg_validate_meter_reading_invariants, mizan_bill_trusted_capture, mizan_bill_reviewed_reading, trg_validate_production_cycle_scope, trg_validate_production_cycle_observation_order, trg_validate_production_observation_time, trg_mizan_guard_accepted_production_evidence, mizan_fault_create_work_order.
```sql
SELECT n.nspname,p.oid::regprocedure,p.proconfig,has_function_privilege('anon',p.oid,'EXECUTE'),has_function_privilege('service_role',p.oid,'EXECUTE') FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','private') AND p.prosecdef;
SELECT id,public,file_size_limit,allowed_mime_types FROM storage.buckets WHERE id='meter-readings';
SELECT tgname,tgenabled FROM pg_trigger WHERE NOT tgisinternal;
```

**D8 — guards/report:** private.mizan_can_access_project requires project AND tenant active؛ private.mizan_require_project_manager rejects platform admin (PLATFORM_ADMIN_OPERATIONAL_ACTION_FORBIDDEN)؛ mizan_claim_subtenant_user_slot SHA256/pending/expiry؛ mizan_restore_service_interruption PM approval + linked evidence؛ theoretical coverage potential*1000/benchmark. Actual water view completed cycles by Aden day and statuses not_required,confirmed,accepted,approved؛ separate gap/adjustment. Canonical operational report >=start and <end. 091 fixture موثق: 50 production−20 storage gain−3 billed=27 NRW، 90% من 30 input؛ 44/50=88% portfolio؛ غياب بيانات لا يتحول لصفر.
```sql
SELECT p.oid::regprocedure,pg_get_functiondef(p.oid) FROM pg_proc p WHERE p.proname IN ('mizan_can_access_project','mizan_require_project_manager','mizan_claim_subtenant_user_slot','mizan_restore_service_interruption','mizan_operational_report');
SELECT pg_get_viewdef('public.mizan_water_balance'::regclass,true);
```

**D9 — lifecycle:** mizan_report_fault ومizan_report_service_interruption authenticated EXECUTE=false، البديل mizan_report_fault_with_impact true؛ تقرير v_now وobserved start؛ فرق >60 ثانية سبب إلزامي، fault_id. mizan_start_pump_operation_cycle وmizan_stop_pump_operation_cycle يربطان start/stop IDs وproduction_m3. Provisioning token expiry 72h.
```sql
SELECT p.oid::regprocedure,has_function_privilege('authenticated',p.oid,'EXECUTE'),pg_get_functiondef(p.oid) FROM pg_proc p WHERE p.proname IN ('mizan_report_fault','mizan_report_service_interruption','mizan_report_fault_with_impact','mizan_start_pump_operation_cycle','mizan_stop_pump_operation_cycle');
```

## 9. خطة الإغلاق المقترحة (تحليل فقط)
P0: حزمة إثبات العزل/الأدوار والـRPC/Storage/الأسرار (§2،3،4،5،10) — matrix سلبي/إيجابي مستقلة، لا تغيير أذونات قبل دليل. حزمة إثبات القياس والتقارير/AI (§5.7،8.4،9.7،11.4،11.5) — golden fixtures وOCR واقعي وperiod boundary وdeployed parity. حزمة release evidence (§11.1،11.6–11.9،12.2) — خريطة الهجرات، Advisors، recovery، HTTP/CI/E2E، backup restore/UAT. تبدأ الأعمال المستقلة فور التفويض دون انتظار Billing. P1: تحديد دلالة active وOBS-02، حسم search_path الوثائقي دون إضعاف الحماية، سياسة serial fallback، scoped governance والتقديرات والتسميات. P2: تحديث فرع العقد بعد القرار. لكل حزمة قبل أي تنفيذ: root cause مؤكد، أثر، dependencies، معايير قبول، اختبار regression وتراجع معتمد. لا migration repair ولا تغيير ACL ولا نشر في هذه الجولة.
حدود: لا تفويض UAT كتابة على الإنتاج، ولا Advisors snapshot جديد، ولا raw logs محلية، ولا استعادة فعلية أو HTTP smoke، ولا مطابقة Edge المنشور، ولا تكافؤ أصلي DOCX جديد. التوصية لا تعيد فتح بوابة مغلقة ولا تستبدل قرار المالك. الملف تقرير conformance لعقد التسليم وليس تدقيق كل متطلب في مرجع المنتج أو شهادة أمن أو قبول عميل.

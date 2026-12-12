# Collection Officer Role — Evidence-Based Analysis

## 1. الملخص

- [موثق] المحصّل واحد من أربعة أدوار تشغيلية لكل مشروع فرعي. يسجّل الدفعات ويُفصل اعتمادها عنه. `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:17–24,30–35`.
- [منفذ] يرتبط `collection_officer` بـ `collection.record` و`project.read`. تسجيل الدفعة ينشئ إيصالاً معلّقاً، ويشترط القرار مديراً غير المسجّل. `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:188–215`، `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:432–466`.
- [معروض] الفوترة والتحصيل هي الوجهة الأولى، والإعدادات هي الوجهة الأخرى. `src/lib/page-access.ts:14`، `src/App.tsx:68–70`.
- [معروض] [منفذ] **AUD-01 مؤكد بتحليل المسار**. تستدعي الفوترة تقريراً يستبعد المحصّل. عند وصول رفضه تفصل شاشة الخطأ المستخدم عن الفواتير وزر التحصيل رغم إتاحة RPC التسجيل. `src/pages/BillingPage.tsx:97–123,418–436`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:96–116`.

**نطاق الدليل** — `main` عند `afdc8bc561b4ea3b321e5bacac4b4419eb77e05a`. قراءة ساكنة للملفات. [منفذ] يصف تعريف SQL، و[معروض] يصف شروط العرض والمعالجات حتى إن حجبها خطأ سابق. [غائب] يخص موضع البحث المذكور. [غير محدد] يخص ما لا تثبته الملفات. لا نتيجة تشغيل أو فحص مباشر لبيئة منشورة.

## 2. المرجعيات (Contract & Docs)

[موثق] **نعم، ورد الاسم في العقد**. يحدد §3 الهوية و§4 المهمة. يخص §8 اتساق فترة التحصيل و§11 تغطية الاختبارات، ولا يخصّص أي منهما للمحصّل حق قراءة التقرير الكامل. `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:17–37,85–94,117–130`.

فيما يلي الأسطر الحرفية المطابقة لـ `collection_officer` و`محصل` و`محصّل` و`تحصيل`، مع توسيع البحث إلى `collector` و`collection` دون تمييز حالة الحروف لتضمين التسمية الإنجليزية.

### [موثق] `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md`

§3 · `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:23`

```text
3. `collection_officer` — المحصل
```

§4 · `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:33`

```text
- Collection officers record payments; approval is controlled separately.
```

§8 · `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:91`

```text
Production, consumption, billing, collection, readings, faults, maintenance and interruptions must use the same selected period semantics.
```

§11 · `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:128`

```text
8. Authenticated E2E tests must cover central governance, project users, camera/GPS, storage, billing/collection, reporting and password recovery.
```

### [موثق] `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md`

§2 · `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:59`

```text
3. **Revenue Engine** — consumption, tariffs, billing, payments, collections, revenue gaps.
```

§3 · `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:77`

```text
| Payments/collection | Strong | Present | Approved financial events + audit | Preserve/adapt |
```

§6 · `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:151`

```text
- Collection officer
```

§8 · `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:193`

```text
3. **Revenue Intelligence** — billing, collection, outstanding balances, revenue gaps.
```

### [موثق] `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md`

§3 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:70`

```text
- الخدمة والتحصيل: خدمة/استخدام → استحقاق → سداد → رصيد.
```

§5 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:97`

```text
- الأحداث والقياسات والاستحقاقات والتحصيل والصيانة وغيرها تحدث بصورة مستمرة. النتائج القابلة للحساب تُحدَّث أثناء الدورة ولا تؤجل إلى نهايتها.
```

§11 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:242`

```text
- يجب أن يستطيع النظام إنتاج نتائج الفترة، التشغيل، الأصول، الصيانة، التحصيل، والاستدامة حسب ما هو داخل نطاق المشروع، دون تكرار نفس الرقم بصيغ متعارضة.
```

§13 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:282`

```text
- إدارة المستفيدين والقياس والاستحقاق والتحصيل.
```

§15 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:316`

```text
- MIZAN منصة ذكاء وتشغيل مائية تُمكّن الجهة من فهم واقع مشاريع المياه، تحديث الحالة أثناء التشغيل، ربط الأدلة بالبيانات والنتائج، دعم التشغيل والصيانة والخدمة والتحصيل، اكتشاف الحالات المهمة، إنتاج تحليل وتقارير، ودعم القرار مع حوكمة وعزل وتتبّع كاملين.
```

§16 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:429–435`

```text
### 7. السداد والتحصيل
- الغرض: تحديث الوضع المالي للخدمة مع الحفاظ على الفصل عن التشغيل
- البداية: حدوث سداد
- المدخلات: الاستحقاق، المبلغ، طريقة السداد، السياق
- السلوك المطلوب: تسجيل السداد وتحديث الرصيد وحالة الاعتماد وفق الصلاحيات
- المخرجات: حالة مالية محدثة
- معيار القبول: اختبار التكرار والسداد الجزئي/غير المكتمل عندما ينطبق.
```

§17 · `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:571`

```text
- P0-13: صحة الاستحقاق والتحصيل والرصيد عند ارتباطها بالعملية التشغيلية.
```

### [غائب] `DELIVERY_PACK.md`

NOT_FOUND: تطابق الألفاظ أعلاه في `DELIVERY_PACK.md` بكامله. [موثق] توجد إشارات إلى تسوية الفواتير عبر `mizan_review_payment` وإلى تطبيق WP-06 في `DELIVERY_PACK.md:17,42,52`. يوضح `docs/MIZAN_COMPLETION_WORKPLAN_2026-12-04.md:108–110` أن توقعاً اختبارياً قديماً أسند التسجيل للمدير وأن WP-06 فصل التسجيل عن المراجعة.

### [موثق] خريطة الأدوار والمرجع الإشرافي

| موضع التعريف | حدود الدور |
|---|---|
| `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:144–156`، §6 | تسع عائلات بالترتيب · Platform administrator، Tenant manager، Project manager، Operations officer، Meter reader، **Collection officer**، Maintenance officer / technician، Data exception officer، Viewer / auditor. التسمية السادسة بالإنجليزية. يفصل النص وصول الواجهة عن سلطة التنفيذ. |
| `docs/mizanbaseline/decisions/2026-10-15-four-operational-roles.md:5–23`، `docs/mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md:37` | القرار D-012 يتجاوز وصف الأدوار الثلاثة السابق. الأربع الخاصة بالمشروع هي مدير المشروع، قارئ العدادات، المحصّل ومسؤول التشغيل والصيانة. الإدارة التقنية والإشراف المركزي خارج هذا العدّ. |
| `docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md:13`، `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md:24`، `docs/mizanbaseline/MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md:24` | ترد هوية `collection_officer` في مرجعيات التنفيذ والسلطة والمطابقة. |
| `docs/governance/tenant-governance-baseline.md:40–45,49–56` | «Collector; collection recording and collection evidence.» تسجيل التحصيل للمحصّل، والاعتماد للمدير مع فصل المنفذين. لا إدارة بيانات أساسية أو تسجيل مشترك أو التقاط أو تصحيح قراءة. |
| `docs/governance/tenant-governance-baseline.md:57–63,127–137` | التقارير المالية والتحصيل محدودة، والتدقيق للأحداث الخاصة أو ذات الصلة. لا بلاغ عطل أو إنشاء أو إسناد أو تنفيذ صيانة أو إنشاء مستخدمين أو تغيير أدوار الغير. يذكر المرجع عزل المشروع وحماية الأدلة. |
| `docs/governance/tenant-governance-baseline.md:114–123`، §5 | Dashboard، سياق الحساب اللازم، الفوترة والتحصيل وسجل المشروع، استثناءات أو مهام التحصيل، الإعدادات وكلمة المرور. منع التقاط قراءة العداد ميدانياً واعتماد المعاملة الذاتية وتغيير التعرفة وإدارة المستخدمين والوصول الشامل للمحفظة. |
| `docs/g7/EVID-OPS-428_SUMMARY.md:3,13` | سجّل المرجع ملفين بهذا الدور ضمن عشرة ملفات في خط الأساس الموثق. [غير محدد] العدد الحالي. |

[غائب] NOT_FOUND: تسمية الدور التقنية في `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md`. يصف §16، السيناريو 7، عملية السداد ومدخلاتها وقبولها في الأسطر 429–435.

## 3. صلاحيات قاعدة البيانات

### الهوية ومسار القرار

- [منفذ] `public.profiles.role` حقل `text NOT NULL` بقيمة أولية `read_only` في تعريف الجدول، وتقيّده قوائم CHECK. `supabase/migrations/20260922131354_002_auth_and_project_isolation.sql:35–42`، `supabase/migrations/20260929230000_water_production_measurement_kernel.sql:13–14`، `supabase/migrations/20261024150000_allow_operations_maintenance_profile_role.sql:7–33`.
- [منفذ] القيم في القيد الأخير هي `platform_admin`، `central_governance`، `project_manager`، `meter_reader`، `collection_officer`، `operations_maintenance`، `operations_officer`، `maintenance_officer`، `technician`، `data_exception_officer`، `viewer`، `tenant_manager`، `collector`، `maintenance_tech`، `read_only`، `super_admin`. يحوّل مساعد SQL الاسم القديم `collector` إلى `collection_officer`. `supabase/migrations/20261024150000_allow_operations_maintenance_profile_role.sql:15–30`، `supabase/migrations/20260927000500_preserve_project_manager_role_identity.sql:1–17`.
- [منفذ] الفهرس الجزئي يفرض حداً أعلى قدره ملف واحد بالدور الحرفي لكل `tenant_id` غير فارغ ضمن الأربعة. لا يثبت وجود ملف لكل دور، ولا يدرج `collector` في شرطه. `supabase/migrations/20261026120000_align_four_operational_role_invariant.sql:11–45`. قيد المشروع الواحد في `supabase/migrations/20261208180000_g8_contract_gap_closure.sql:5–18`.
- [منفذ] يحصل `mizan_has_permission` على الدور من `mizan_user_role()` ويطابق `permission_code = $1`. تعطي صفوف المحصّل `collection.record` و`project.read`. يزيل WP-06 حق التسجيل من المدير ويثبّت الاعتماد له، ويفحص A3 اتجاهي المنح والمنع. `supabase/migrations/20261001019000_fix_permission_resolution_parameter_collision.sql:7–20`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:29–53`، `supabase/migrations/20261205120000_wp06_payment_role_permission_alignment.sql:25–33`، `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:178–182`.
- [منفذ] في فرع المحصّل يتحقق `mizan_can_access_project` من نشاط المشروع والمستأجر وتساوي المستأجر مع مستأجر المستخدم. لا يقارن هذا الفرع `profile.project_id` مباشرة. الواجهة تنتقي معرّف الملف نفسه. `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:7–37`، `src/context/ProjectContext.tsx:34–36,56–79`.

[منفذ] يختبر مسار التهيئة أربعة مستخدمين بأربعة أدوار متميزة وأربعة عناوين بريد مختلفة. تشمل القائمة المحصّل. `supabase/migrations/20261206190000_tenant_email_reservations.sql:412–415`. تُسحب حقوق العميلين المباشرة على جدول ربط الصلاحيات عند تعريفه، ويقرأه المساعد بصفة المعرّف. `supabase/migrations/20260925213200_restore_permission_catalog.sql:2–10`، `supabase/migrations/20261001019000_fix_permission_resolution_parameter_collision.sql:7–20`.

### الجرد النصي الكامل في الهجرات

[منفذ] 44 سطراً في 26 ملفاً تطابق `collection_officer` ضمن `supabase/migrations/*.sql`. وحدة العدّ سطر مصدر، مع جمع الزوجين الواردين على السطر نفسه. يشمل الفهرس التعليقات والنسخ التاريخية. في شروط `NOT IN` المدرجة أدناه يمرّ اسم المحصّل بوصفه قيمة هدف مقبولة. لا تمنح هذه الشروط المتصل حق إدارة المستخدمين.

| # | الهجرة والسطر | الدالة أو الكائن وسياق الذكر |
|---|---|---|
| 1 | `supabase/migrations/20260925212815_enforce_subtenant_operational_roles.sql:2` | فهرس تفرد تاريخي على المستأجر والدور |
| 2 | `supabase/migrations/20260925213200_restore_permission_catalog.sql:15` | mizan_role_permissions · إدراج collection.record وproject.read |
| 3 | `supabase/migrations/20260925213502_bootstrap_security_kernel.sql:13` | private.mizan_user_role · CASE يطبّع collector إلى collection_officer |
| 4 | `supabase/migrations/20260925213502_bootstrap_security_kernel.sql:55` | private.mizan_can_write_project · IN لدور المتصل في فرع payments التاريخي |
| 5 | `supabase/migrations/20260925214200_reconstruct_governed_database_objects.sql:16` | mizan_role_permissions · إعادة إدراج الصلاحيتين |
| 6 | `supabase/migrations/20260925214250_restore_role_catalog.sql:19` | mizan_role_catalog · المحصل، تسجيل التحصيلات، is_legacy=false |
| 7 | `supabase/migrations/20260925233000_govern_profile_roles.sql:9` | profiles_role_allowed_chk · قائمة IN تاريخية من تسع قيم |
| 8 | `supabase/migrations/20260925233000_govern_profile_roles.sql:27` | insert_profile_admin · WITH CHECK، الدور ضمن IN للملف الهدف عند إنشاء ملف |
| 9 | `supabase/migrations/20260925233000_govern_profile_roles.sql:61` | update_own_profile · WITH CHECK، الدور ضمن IN للملف الهدف في فرع مدير المستأجر |
| 10 | `supabase/migrations/20260925235900_service_interruptions_governance.sql:81` | private.mizan_can_write_project · IN لدور المتصل في payments، نسخة سابقة |
| 11 | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:3` | تعليق يحصي ثلاثة أدوار تشغيلية وقت كتابة الملف |
| 12 | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51` | mizan_role_permissions · collection.record |
| 13 | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:52` | mizan_role_permissions · project.read |
| 14 | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:58` | profiles_role_allowed_chk · ANY ضمن قائمة الأدوار |
| 15 | `supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql:7` | private.subtenant_user_slots · CHECK IN لدور الفتحة |
| 16 | `supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql:89` | public.mizan_provision_subtenant · NOT IN يرفض المدخل خارج قائمة الثلاثة |
| 17 | `supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql:174` | public.mizan_provision_subtenant · إدراج في مصفوفة التدقيق provisioned_roles |
| 18 | `supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql:235` | public.handle_new_user · IN لقائمة الأدوار المقيدة في بيانات التسجيل |
| 19 | `supabase/migrations/20260927000500_preserve_project_manager_role_identity.sql:10` | private.mizan_user_role · CASE لتحويل الاسم القديم collector |
| 20 | `supabase/migrations/20260927205223_automate_subtenant_user_provisioning.sql:66` | public.mizan_provision_subtenant_auto · NOT IN لحصر دور المستخدم الجديد |
| 21 | `supabase/migrations/20260927205349_fix_automatic_subtenant_profile_role_assignment.sql:70` | public.mizan_provision_subtenant_auto · NOT IN، نسخة لاحقة لقائمة الثلاثة |
| 22 | `supabase/migrations/20260927215459_central_governance_user_administration.sql:72` | private.mizan_can_manage_project_user · IN على target_profile.role |
| 23 | `supabase/migrations/20260928020000_align_subtenant_operational_role_invariant.sql:2` | تعليق يعدد أدوار التهيئة الثلاثة |
| 24 | `supabase/migrations/20260928020000_align_subtenant_operational_role_invariant.sql:8` | فهرس جزئي · IN لثلاثة أدوار |
| 25 | `supabase/migrations/20260929205750_remove_service_role_user_provisioning.sql:45` | public.mizan_list_project_users · IN لتصفية الملفات المعروضة |
| 26 | `supabase/migrations/20260929205750_remove_service_role_user_provisioning.sql:82` | public.mizan_manage_project_user_profile · NOT IN يرفض هدفاً خارج الأدوار الأربعة |
| 27 | `supabase/migrations/20260929230000_water_production_measurement_kernel.sql:14` | profiles_role_check · ANY، إضافة الدور الرابع مع إبقاء المحصّل |
| 28 | `supabase/migrations/20260929231000_four_operational_roles_provisioning.sql:17` | public.mizan_provision_subtenant · NOT IN لقائمة الأربعة |
| 29 | `supabase/migrations/20260929231000_four_operational_roles_provisioning.sql:32` | public.mizan_provision_subtenant · مصفوفة provisioned_roles في التدقيق |
| 30 | `supabase/migrations/20260929231000_four_operational_roles_provisioning.sql:50` | public.mizan_provision_subtenant_auto · NOT IN لقائمة الأربعة |
| 31 | `supabase/migrations/20260929232500_central_governance_fourth_operational_role_scope.sql:7` | private.mizan_can_manage_project_user · IN على دور الهدف في النطاق الموسع |
| 32 | `supabase/migrations/20260930210600_align_four_operational_role_slots.sql:12` | private.subtenant_user_slots · قيد دور الفتحة ضمن الأربعة |
| 33 | `supabase/migrations/20261024150000_allow_operations_maintenance_profile_role.sql:19` | profiles_role_allowed_chk · ANY يتضمن المحصّل |
| 34 | `supabase/migrations/20261026120000_align_four_operational_role_invariant.sql:20` | DO · كشف تكرار ملفات الأدوار الأربعة قبل الفهرسة |
| 35 | `supabase/migrations/20261026120000_align_four_operational_role_invariant.sql:40` | profiles_required_role_per_tenant_uidx · IN في شرط الفهرس الفريد |
| 36 | `supabase/migrations/20261206190000_tenant_email_reservations.sql:174` | public.handle_new_user · IN، رفض التهيئة المباشرة من بيانات التطبيق |
| 37 | `supabase/migrations/20261206190000_tenant_email_reservations.sql:290` | private.mizan_create_slot · NOT IN على p_role، المحصّل ضمن المقبولين |
| 38 | `supabase/migrations/20261206190000_tenant_email_reservations.sql:413` | public.mizan_provision_subtenant · NOT IN لفحص عناصر p_users |
| 39 | `supabase/migrations/20261206190000_tenant_email_reservations.sql:432` | public.mizan_provision_subtenant · إدراج في provisioned_roles بالتدقيق |
| 40 | `supabase/migrations/20261207001000_fix_handle_new_user_metadata_guard.sql:9` | private.mizan_restricted_signup_role · عضوية قائمة أدوار التسجيل المقيدة |
| 41 | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:179` | DO · تحقق A3 من وجود زوج تسجيل المحصّل واعتماد المدير |
| 42 | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:181` | DO · تحقق A3 من غياب زوج اعتماد المحصّل وتسجيل المدير |
| 43 | `supabase/migrations/20261208090000_g8_root_cause_remediation.sql:432` | public.mizan_list_project_users · IN لتصفية أدوار النتائج |
| 44 | `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:1445` | public.mizan_list_project_users · IN على p.role في النتائج، المتصل تحكمه شروط مستقلة |

[منفذ] خارج سلسلة الهجرات، يحتوي مرجع التراجع `docs/evidence/rollback_reference_tenant_email_uniqueness_01.sql:19,64,75,88,103,107,168,253` على `handle_new_user` بقائمة التسجيل المقيدة، وتعريفين لـ `mizan_provision_subtenant` بفحص `NOT IN` وتسجيل مصفوفة الأدوار. لا يُحسب ضمن 44 سطراً.

### GRANT وREVOKE وRLS

- [غائب] NOT_FOUND: أمر `GRANT ... TO collection_officer` أو `REVOKE ... FROM collection_officer` على جدول أو دالة، أو سياسة `TO collection_officer`، أو شرط مساواة مباشر لهوية المتصل بهذا الاسم في أجسام الدوال، في `supabase/migrations/*.sql`. يبيّن الجرد أعلاه موضعي `IN` التاريخيين للمدفوعات. سجل الصلاحيات التطبيقية مستقل عن دور اتصال PostgreSQL.
- [منفذ] سياستا الملف الشخصي `insert_profile_admin` و`update_own_profile` ذكرتا الاسم في قيود الدور **المستهدف** تحت `TO authenticated`. حُذفت الأولى وأعيد تعريف الثانية لاحقاً. `supabase/migrations/20260925233000_govern_profile_roles.sql:16–35,37–68`، `supabase/migrations/20260926003000_harden_profile_role_immutability_for_clients.sql:4–9`، `supabase/migrations/20260926008000_lock_profile_provisioning_to_control_plane.sql:4–10`.
- [منفذ] أُلغي `INSERT/UPDATE/DELETE` المباشر للدفعات من `anon, authenticated`. يفحص A3 غياب منح الكتابة على الجدول والأعمدة. بالمقابل مُنح `authenticated` تنفيذ دوال التسجيل والمراجعة والتقرير. كل دالة تطبق حارسها الداخلي. `supabase/migrations/20260926153906_payment_approval_workflow.sql:341–351`، `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:184–191`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:2162–2163`، `supabase/migrations/20260930150000_governed_operational_reporting.sql:64–65`.
- [منفذ] يُنشئ A3 سياسات `TO authenticated` ديناميكياً. تعني «نعم عبر RLS» أدناه مرور شرط الصف لمحصّل مصادق عليه ضمن المشروع المتاح مع `project.read`، دون إثبات منح اتصال حي أو وجود بيانات. `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:5–14,236–248,289–303`. [غير محدد] حالة الكتالوج المنشور.

### مصفوفة العمليات

كل صف [منفذ] ما لم يحمل وسمًا آخر. نتائج حراس الصلاحيات مقيدة بالشروط المذكورة، ولا تتضمن ادعاء نجاح الطلب عبر المتصفح.

| العملية | مسموح للمحصّل؟ وما حدودها؟ | الدليل |
|---|---|---|
| قراءة `invoices` | نعم عبر RLS، من مجموعة operational، لا كتابة فاتورة من بوابة المشروع | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:9–12,236–242`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:87–94` |
| قراءة `payments` | نعم عبر RLS، نطاق المشروع بلا شرط `recorded_by = auth.uid()` في التعبير | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:12,236–242` |
| قراءة `customers` | نعم عبر RLS. الإنشاء والتعديل يتطلبان `customer.manage` غير المدرج للمحصّل | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:9,236–242`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:101–110`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52` |
| قراءة `meters` و`meter_readings` | نعم عبر RLS. لا صلاحية تسجيل أو استثناء `meter.capture / meter.exception` ضمن صفوف الدور | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:10–11,236–242`، `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql:34–36,102`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52` |
| قراءة `tariffs` و`tariff_tiers` | نعم عبر RLS، الشرائح عبر تعرفة في المشروع. إنشاء التعرفة عبر `mizan_create_tariff_with_tiers` يتطلب `billing.manage` غير الممنوح | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:12,236–242,269–273`، `supabase/migrations/20260929182000_governed_tariff_creation.sql:55–58`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:96–99`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52` |
| قراءة `notifications` و`field_tasks` | نعم عبر نطاق المشروع. فحص A3 يحفظ سياسة المهام، ولا تربط القراءة بمنفذ معيّن | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:11,135–143,236–242`، `supabase/tests/072_wp06_four_role_tenant_authorization_behavior.test.sql:104–112` |
| قراءة `faults` و`maintenance_work_orders` | نعم عبر RLS في مجموعة control. لا يسمح حارس الكتابة ببلاغ عطل مع صلاحيتَي المحصّل | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:8–9,242–247`، `supabase/migrations/20260930174500_production_operational_governance_meter_derivation.sql:46`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:112–118`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52` |
| قراءة `assets, wells, pumps, tanks, kpi_snapshots` | نعم عبر RLS في مجموعة portfolio لمشروعه دون منح وصول عابر للمستأجرين | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:7–8,242–247`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:14–36` |
| قراءة `water_production_meters` | نعم بفعل بديل `project.read` | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:264–268` |
| قراءة `audit_logs` و`ai_logs` | لا يظهر `audit.read` ضمن منح المحصّل. نص `sel_audit` التاريخي يطلب الإدارة أو صلاحية التدقيق داخل المشروع. نسخة التوافق لا تستبدل SELECT للتدقيق. قراءة الذكاء للإدارة التقنية | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:32–53`، `supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql:360–361`، `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:278–286` |
| تسجيل `mizan_record_payment` | نعم بشروط. `SECURITY DEFINER` يتحقق من الهوية والفاتورة و`collection.record` وحارس إدراج دفعات مشروع الفاتورة والمبلغ | `supabase/migrations/20261209120000_wave2_infrastructure.sql:75–119`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:77–85` |
| اعتماد أو إرجاع `mizan_review_payment` | لا. حارس المدير يرجع `PAYMENT_APPROVAL_FORBIDDEN` قبل فحص `collection.approve` والمنع المستقل للاعتماد الذاتي | `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:412–466` |
| قراءة `mizan_operational_report` | لا. بعد الهوية والمعلمات والفترة والمشروع يقبل فقط `central_governance, project_manager, tenant_manager, data_exception_officer, viewer`. النتيجة للمحصّل داخل المشروع `42501 / REPORT_ACCESS_FORBIDDEN` | `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:96–116` |
| `mizan_operations_dashboard` و`private._mizan_operational_metrics` | لا. الأولى لدورَي التشغيل فقط والثانية لا تدرج المحصّل. M3a يخص المساعد الخاص | `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:74–94`، `supabase/migrations/20261211012500_ops_fix_05a_metrics_error_priority.sql:3–11,20–44` |
| `mizan_maintenance_report` | يمر حارس المشروع والفترة دون قائمة أدوار إضافية في صدر الدالة. `SECURITY INVOKER` يقرأ ما تتيحه حقوق المتصل. سُحب تنفيذ النسخة الشهرية القديمة | `supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql:76–90`، `supabase/migrations/20260930200500_revoke_service_role_operational_reporting.sql:2–3`، `supabase/migrations/20260930182000_retire_legacy_operational_rpc_paths.sql:5` |
| `mizan_water_balance` | منح SELECT لـ `authenticated`. العرض `security_invoker`، والصفوف تتبع المصادر. [غير محدد] حجم ما يظهر للمستخدم | `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:1884–1885`، `supabase/migrations/20261208213000_g8_tanks_iwa_invoice_pdf.sql:184–199` |
| `mizan_central_supervisory_report` و`mizan_central_admin_activity` و`mizan_billed_consumption` | لا. الأولان للحوكمة المركزية والثالث للمدير | `supabase/migrations/20261209160000_wave4_supervisory_reporting.sql:30–44,129–151` |
| `mizan_create_work_order` و`mizan_create_targeted_work_order` | لا. الإنشاء اليدوي للمدير أو مدير المنصة، وإلا `WORK_ORDER_CREATE_FORBIDDEN_MANUAL` | `supabase/migrations/20261211010000_ops_fix_01_manual_work_order_authorization.sql:23–41,99–114` |
| `mizan_assign_work_order` وتنفيذ الأمر | لا. التوقيع النصي معطّل، وUUID للمدير أو مدير المنصة، والمنفّذ المستهدف من التشغيل والصيانة. `mizan_record_work_order_execution` يطلب `maintenance.execute` | `supabase/migrations/20261211011000_ops_fix_02_work_order_assignee_identity.sql:26–64,80–93,119–143`، `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52` |
| الاطلاع على الإقفال وإقفال الفترة | نعم لقراءة `mizan_get_project_period_closure` داخل المشروع مع `project.read`. لا لـ `mizan_close_project_period` الذي يطلب المدير | `supabase/migrations/20261207210000_section6_project_period_closure.sql:52–59,148–174` |
| `mizan_list_project_users` و`mizan_provision_taiz_subtenant` | لا. اسم المحصّل في نتائج الأولى، والجهة المستدعية مدير أو حوكمة بشروط. الثانية للحوكمة | `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:1403–1445`، `supabase/migrations/20261209160000_wave4_supervisory_reporting.sql:103–113` |
| `mizan_complete_password_change` | نعم، تمرّر هوية الجلسة لتصفير `must_change_password` للحساب ذاته | `supabase/migrations/20260927200752_fix_password_change_profile_completion.sql:1–31` |

### مسار الدفعة والدليل الاختباري

1. [منفذ] يقفل التسجيل نطاق الفاتورة، ثم المرجع ضمن المشروع إن وُجد. تطابق المفتاح أو المرجع يسترجع الدفعة بعد مقارنة الفاتورة والمسجّل والمبلغ والطريقة وباقي البيانات. عدم التطابق يولّد `PAYMENT_IDEMPOTENCY_KEY_REUSED` أو `PAYMENT_REFERENCE_REUSED`. `supabase/migrations/20261209120000_wave2_infrastructure.sql:99–115,121–171`.
2. [منفذ] حد التسجيل `max(grand_total − amount_paid − مجموع pending, 0)`. يتولد `RCP-` ويُحفظ الاسم و`recorded_by` و`pending` مع `PAYMENT_RECORDED / pending_approval`. تسوية الفاتورة في مسار اعتماد مستقل. `supabase/migrations/20261209120000_wave2_infrastructure.sql:173–215`، `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:455–466,495–534`.
3. [منفذ] يحمي مشغّل الفترة `payment_date` وتمنع الإيصالات المعلقة إقفال فترتها. توجد حالة تسوية محكومة لفاتورة سابقة. `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:577–620,626–650`.
4. [موثق] يختبر `supabase/tests/072_wp06_four_role_tenant_authorization_behavior.test.sql:96–112` قراءة مضخات وعملاء ودفعات ومهام داخل المشروع ومقابل مشروع آخر، ثم حارس إدراج الدفعة ومنع تحديثها. يستدعي `supabase/tests/a3_rls_authorization.integration.mjs:284–313` تسجيل المحصّل ومراجعة المدير ومحاولة الاعتماد الذاتي عبر RPC. هذه مراجع لسيناريوهات الاختبار. [غير محدد] نتيجة تشغيلها هنا ووصول المستخدم إلى زر الفوترة.

## 4. الوصول إلى الصفحات (UI)

[معروض] الخريطة الكاملة من `src/lib/page-access.ts:1–23`. يطابق المحصّل تحديداً `collection_officer: ['billing','settings']`. يعرض الشريط الجانبي بالترتيب **الفوترة والتحصيل** ثم **الإعدادات**. تسمية الحساب «المحصل». `src/components/Layout.tsx:6–8,28`، `src/context/AuthContext.tsx:8`.

| الصفحة ومعرّفها | المكوّن في الموجّه | مسموحة | الدليل |
|---|---|---|---|
| لوحة القيادة · `dashboard` | `DashboardPage / OperationsDashboard` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:74` |
| المشاريع · `projects` | `ProjectsPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:75` |
| البنية التحتية · `infrastructure` | `InfrastructurePage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:76` |
| المشتركين والعدادات · `customers` | `CustomersPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:77` |
| قراءة العدادات · `readings` | `ReadingsPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:78` |
| الفوترة والتحصيل · `billing` | `BillingPage` | نعم، الوجهة الأولى | `src/lib/page-access.ts:3,14`، `src/App.tsx:79` |
| التشغيل والصيانة · `maintenance` | `MaintenancePage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:80` |
| التقارير والتحليلات · `reports` | `ReportsPage / SupervisoryReportsPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:81` |
| تحليل الفاقد وميزان المياه · `loss-analysis` | `LossAnalysisPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:82` |
| التكلفة والاستدامة · `costs` | `CostsPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:83` |
| مستخدمو المشروع · `users` | `UsersPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:84` |
| مساعد ميزان · `copilot` | `CopilotPage` | لا | `src/lib/page-access.ts:3,14`، `src/App.tsx:85` |
| الإعدادات · `settings` | `SettingsPage` | نعم | `src/lib/page-access.ts:3,14`، `src/App.tsx:86` |

- [معروض] الحماية تشمل اختيار المكوّن. يفحص `handleNavigate` العضوية قبل تسجيل الطلب و`effectivePage` تطابق معرّف المستخدم وعضوية الصفحة قبل `switch`. إذا غاب اختيار صالح يأخذ المحصّل `billing`. تبقى `Layout` خارج مكوّن الصفحة، فتظل الإعدادات وجهة مستقلة عند عرض خطأ الفوترة. `src/App.tsx:68–93`، `src/components/Layout.tsx:28,45`.
- [معروض] مسارات التهيئة، الاسترجاع، تسجيل الدخول، التحدي الثنائي وتغيير كلمة المرور الإلزامي تسبق اختيار صفحة الدور. لا تدخل في عدّ الوجهتين. `src/App.tsx:48–70`. يجلب السياق الملف وقد يطالب بفتحة تهيئة عند غيابه ووجود رمز. `src/context/AuthContext.tsx:14`.
- [معروض] يعرض الرأس اسم المشروع دون قائمة التبديل المركزية. عند فتح الجرس يطلب أحدث عشرة تنبيهات للمشروع ويعرض العنوان والنص والزمن النسبي وعدد غير المقروء في العينة. عند الخطأ يطلب إعادة فتح القائمة. قائمة الحساب تتيح الإعدادات والخروج. `src/components/Layout.tsx:9–45`، `src/context/ProjectContext.tsx:34–36,56–79`.
- [معروض] تعريف المحصّل ضمن قوائم إدارة المستخدمين أو تهيئة المشروع يخص الحساب الهدف. لا يمنحه صفحتي المستخدمين والمشاريع. `src/pages/UsersPage.tsx:13,22,29`، `src/pages/ProjectsPage.tsx:81`، `src/lib/page-access.ts:14`.
- [غائب] NOT_FOUND: مفتاح `collector` القديم في `src/lib/page-access.ts:3–23` أو تطبيع له في جلب الملف `src/context/AuthContext.tsx:14`. إن وصل الاسم القديم حرفياً ففرع الدور غير المفهرس يأخذ `['dashboard']` والوجهة الاحتياطية `dashboard` في `src/App.tsx:68–70`. [غير محدد] وجود هذه الحالة في حساب حي. لا تدخل في جدول الدور القياسي.

## 5. صفحات المحصّل (بطاقات تفصيلية)

### صفحة: BillingPage.tsx

#### أ. الغرض ونقطة الدخول

[غائب] NOT_FOUND: تعليق رأس يحدد الغرض في `src/pages/BillingPage.tsx:1–31`. [معروض] العنوان «الفوترة والتحصيل». يبدأ التبويب بـ `invoices`. يقيّد `canRecordPayment` التسجيل بالمحصّل و`canApprove` و`canManageTariff` بالمدير. `src/pages/BillingPage.tsx:31–49,422–425`. الجداول التالية تصف فرع المحتوى بعد نجاح التحميل، وتحدّد النقطة التي تحجبه في AUD-01.

#### ب. الاستدعاءات ومصادر القراءة

| RPC أو قراءة | متى وما الذي تفعله؟ | الدليل |
|---|---|---|
| `mizan_operational_report` | [معروض] عند التحميل وإعادة الجلب لكل دور يصل للصفحة. يرسل المشروع ويوم اليمن ونهايته الحصرية. يستخدم `current_outstanding_amount` وحده من الاستجابة | `src/pages/BillingPage.tsx:85–104,117,126–130` |
| `mizan_record_payment` | [معروض] عند تسجيل التحصيل أو إعادة المحاولة، يرسل `p_invoice_id, p_amount, p_payment_method, p_reference_number, p_notes=null, p_client_payment_id` | `src/pages/BillingPage.tsx:246–265,302–317,446` |
| `mizan_review_payment` | [معروض] عند اعتماد أو إرجاع المدير مع القرار والسبب. لا يطلقه زر للمحصّل | `src/pages/BillingPage.tsx:37,332–346,439` |
| `mizan_create_tariff_with_tiers` | [معروض] عند حفظ تعرفة المدير وشرائحها. لا يطلقه زر للمحصّل | `src/pages/BillingPage.tsx:38,353–404,422–425` |
| `invoices, payments, tariffs` | [معروض] قراءات جداول بالتوازي مع التقرير، بفلتر المشروع. الفواتير مع اسم ورقم وهاتف المشترك. الدفعات مع اسم ورقم المشترك ورقم الفاتورة وإجماليها ورصيدها. ترتيب تنازلي لكل قائمة، بلا فلتر فترة في هذه الطلبات | `src/pages/BillingPage.tsx:96–104` |
| `tariff_tiers` | [معروض] قراءة لكل تعرفة بعد اجتياز حالات الخطأ الأربع، بترتيب `from_m3` | `src/pages/BillingPage.tsx:105–121` |
| أحداث `meter_readings, invoices, payments` | [معروض] اشتراك Realtime مصادق عليه ومقيّد بالمشروع يعيد `fetchData` عند التغيير مع تنظيف القناة. لا يجلب قائمة قراءات تفصيلية | `src/pages/BillingPage.tsx:177–188` |

#### ج. الحقول في فرع المحتوى [معروض]

| الحقل | المصدر | قابل للتعديل؟ | الدليل |
|---|---|---|---|
| اسم المشروع، عدّادا الفواتير والتحصيل | `currentProject.name_ar` وطولا القائمتين | لا | `src/pages/BillingPage.tsx:422–425,432` |
| إجمالي الفواتير، المبالغ المستحقة | عدد الفواتير وحالة `outstanding` من التقرير. يعيد SQL مجموع أرصدة المشتركين من الفواتير غير الملغاة مع رصيد افتتاحي | لا | `src/pages/BillingPage.tsx:117–119,427–428`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:130`، `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql:1317–1335` |
| المحصّل المعتمد، بانتظار الاعتماد | مجموع `amount` حسب `approval_status` في الدفعات المحمّلة. تُعامل الحالة الخالية كمعلّقة في العرض | لا | `src/pages/BillingPage.tsx:99,196–197,429–430` |
| البحث | `search` يطابق رقم الفاتورة أو اسم العميل أو هاتفه | نعم، محلي | `src/pages/BillingPage.tsx:190–194,434` |
| الفاتورة، المشترك، الفترة، الاستهلاك | `invoice_number, customers.name_ar, billing_days, consumption_m3` | لا | `src/pages/BillingPage.tsx:98,436` |
| المتأخرات، الإجمالي، المتبقي، الحالة | `previous_balance, grand_total, balance, status` | لا | `src/pages/BillingPage.tsx:436` |
| الإيصال، المشترك، المبلغ، المحصّل، الحالة، التاريخ | `receipt_number, customers.name_ar, amount, collector_name, approval_status, payment_date` | لا | `src/pages/BillingPage.tsx:28,99,439` |
| اسم المشترك والمتبقي في النافذة | الفاتورة المحددة عبر `paymentForm.invoice_id` | لا | `src/pages/BillingPage.tsx:443–445` |
| المبلغ، طريقة الدفع، مرجع العملية | `paymentForm` يبدأ بالرصيد ونقدي ومرجع فارغ. الخيارات نقدي ومحفظة إلكترونية وحوالة بنكية وأخرى | نعم ما دام `paymentRetryLocked` غير مفعّل | `src/pages/BillingPage.tsx:29,234–244,445` |
| هوية الفاتورة ومفتاح العملية | معرّف الصف و`crypto.randomUUID()` أو المسودة المستعادة | داخليان بلا حقل تحرير | `src/pages/BillingPage.tsx:160–173,219–244,306–309` |
| الطباعة | رقم وتواريخ وفترة، الجهة والمشترك وتصنيفه وأسرته وعنوانه وهوية العداد والقراءتان والشرائح والرسوم والاستحقاق والمتأخرات والمدفوع والرصيد. عند غياب اللقطة تظهر ملاحظة وتبقى التفاصيل غير الموثقة فارغة | لا | `src/lib/invoice-print.ts:10–28,48–73`، `src/pages/BillingPage.tsx:407–415` |

#### د. الإجراءات [معروض]

| الزر | المعالج | النتيجة | الإتاحة للمحصّل من الكود | الدليل |
|---|---|---|---|---|
| إعادة المحاولة | `fetchData` | يعيد القراءات الأربع ومنها التقرير | نعم في شاشة الخطأ | `src/pages/BillingPage.tsx:97–109,420`، `src/lib/hooks.tsx:114–126` |
| الفواتير / التحصيل | `setTab` | تبديل الجدول | نعم بعد التحميل فقط | `src/pages/BillingPage.tsx:420–439` |
| تحصيل | `openPayment` | يفتح نافذة جديدة أو يستعيد العملية المحفوظة | بعد التحميل إذا `inv.status !== 'paid'`، بلا شرط مستقل لـ `void` في الزر | `src/pages/BillingPage.tsx:36,200–244,436` |
| تسجيل التحصيل / إعادة المحاولة الآمنة | `recordPayment` | يتحقق من المبلغ والمسودة ويرسل الدفعة. عند النجاح يخبر بانتظار المدير ويغلق ويعيد الجلب | داخل النافذة عند عدم الحفظ. [منفذ] التسجيل مشروط، ولا يصل إليه فرع خطأ التحميل | `src/pages/BillingPage.tsx:246–329,420,446`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:111–119,173–209` |
| إلغاء | `setShowPaymentForm(false)` | إغلاق النافذة دون أمر حذف المسودة في الزر | داخل النافذة | `src/pages/BillingPage.tsx:443–447` |
| طباعة / PDF | `printInvoice` | نافذة جديدة ثم `print()`، وتنبيه عند حجب النافذة | لكل صف معروض | `src/pages/BillingPage.tsx:407–415,436` |
| اعتماد / إرجاع، تعرفة جديدة | `reviewPayment / saveTariff` | قرار للدفعة المعلقة غير الذاتية أو إنشاء تعرفة | لا، تخفيها شروط المدير | `src/pages/BillingPage.tsx:36–38,332–346,387–404,422–425,439` |

#### هـ. البيانات المحجوبة وAUD-01

1. [معروض] عند غياب المشروع تظهر «اختر مشروعاً للبدء»، وأثناء الجلب مؤشر انتظار. يرفض الكود نتائج الطلب القديم بعد تغيّر المشروع أو الجيل. `src/pages/BillingPage.tsx:64–94,105,116,418–420`.
2. [منفذ] داخل المشروع المسموح ومع تواريخ مقبولة ومستخدم مصادق عليه، لا يظهر المحصّل في قائمة أدوار التقرير فينتج `REPORT_ACCESS_FORBIDDEN` برمز `42501`. لا يغيّر M3a قائمة التقرير العام. `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:96–116`، `supabase/migrations/20261211012500_ops_fix_05a_metrics_error_priority.sql:3–12,33–44`.
3. [معروض] إذا نجحت قراءات الجداول ووصل رفض التقرير، يخرج التنفيذ قبل طلب الشرائح وقبل `setInvoices / setPayments / setTariffs`. لا يُستعمل البديل `?? 0` عند وجود `report.error`. بعد انتهاء التحميل يظهر `ErrorState` مكان الجداول والنموذج. هنا يتأكد **AUD-01** ساكناً. لا يثبت ذلك أن الجداول أعادت صفراً أو أن تسجيل الدفع رُفض من الخادم. `src/pages/BillingPage.tsx:105–123,418–436`.
4. [معروض] يُطلب جدول التعرفات رغم غياب تبويبه، ويُجلب سياق عميل ضمن العلاقات. [غائب] NOT_FOUND: استعلام مستقل لقائمة المشتركين أو طلب مهام التحصيل أو عرض سجل التدقيق أو استدعاء مباشر لـ `mizan_current_receivables` في `src/pages/BillingPage.tsx:85–124,177–188,306–309,342,387–396,422–447`.

#### و. معالجة الأخطاء [معروض]

ترتيب فحص النتائج بعد `Promise.all` هو الفواتير ثم الدفعات ثم التعرفات ثم التقرير. خطأ الشرائح يتبع المسار نفسه. في حال تعدد الأخطاء المعادة، يظهر أثر أول فحص يرمِي الخطأ. `src/pages/BillingPage.tsx:97–123`. مقتطفات الأسطر 106–109 و122–123 و420 بالترتيب.

```tsx
if(inv.error)throw inv.error;
if(pay.error)throw pay.error;
if(tar.error)throw tar.error;
if(report.error)throw report.error;
```

```tsx
}catch(e){if(isCurrent())setError(e instanceof Error?e.message:'فشل تحميل الفوترة');}
finally{if(isCurrent())setLoading(false);}
```

```tsx
if(error)return <ErrorState message={error} onRetry={fetchData}/>;
```

تعرض الشاشة «حدث خطأ أثناء تحميل البيانات» مع رسالة `Error` أو النص الاحتياطي إن لم يكن الكائن من نوع `Error`. [غير محدد] نص الرسالة الفعلي في متصفح بعينه. `src/lib/hooks.tsx:114–126`، `src/pages/BillingPage.tsx:122`.

عند رفض التسجيل تُعالج أخطاء النموذج داخله. عند الرفض القطعي يحاول المعالج إزالة المسودة وتحرير القفل. تظل إعادة استخدام المفتاح أو المرجع وأخطاء النقل غير محسومة وفق المصنّف. خطأ المراجعة يستعمل خطأ الصفحة، وخطأ التعرفة يستعمل خطأ النموذج. `src/lib/payment-idempotency.ts:42–59`، `src/pages/BillingPage.tsx:319–329,345,403,444`. مقتطفات 328 و345 و403.

```tsx
if (isCurrent()) setFormError(e instanceof Error?e.message:'تعذر تسجيل التحصيل. ستبقى هوية العملية محفوظة لإعادة المحاولة الآمنة.');
}catch(e){if (isCurrent()) setError(e instanceof Error?e.message:'تعذر مراجعة التحصيل');}
}catch(e){if (isCurrent()) setFormError(e instanceof Error?e.message:'تعذر حفظ التعرفة');}
```

#### ز. ملاحظات

- [معروض] مفتاح `sessionStorage` يخص المشروع والمسجّل. تُقارن بيانات المحاولة السابقة ويُمنع الإرسال إذا تعذر حفظ الهوية محلياً. `src/pages/BillingPage.tsx:139–174,246–302`، `src/lib/payment-idempotency.ts:20–39`.
- [معروض] الحد المحلي `invoice.balance`. [منفذ] يطرح حد الخادم الدفعات المعلقة أيضاً. لهذا يمكن أن يجتاز مبلغ الفحص المحلي ويتجاوز المتاح عند وجود دفعة معلقة. `src/pages/BillingPage.tsx:246–256`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:173–186`.

### صفحة: SettingsPage.tsx

#### أ. الغرض ونقطة الدخول

[غائب] NOT_FOUND: تعليق رأس يحدد الغرض في `src/pages/SettingsPage.tsx:1–15`. [معروض] عنوان غير المركزي «إعدادات الحساب». يعرض «معلومات الحساب» و«الأمان وكلمة المرور». التعليق الداخلي `User Profile Card` يخص بطاقة الملف. `src/pages/SettingsPage.tsx:16–18,81–110`.

#### ب. RPC وواجهات المصادقة

| الاستدعاء | عند ماذا؟ | الدليل |
|---|---|---|
| `mizan_complete_password_change` | [معروض] بعد نجاح تغيير كلمة المرور. [منفذ] تحديث علم الإلزام للمستخدم نفسه | `src/pages/SettingsPage.tsx:61–73`، `supabase/migrations/20260927200752_fix_password_change_profile_completion.sql:7–31` |
| `mizan_central_admin_activity` | [معروض] عند تغيّر المشروع أو الصفة المركزية للحوكمة فقط. يعود الأثر قبل طلبه للمحصّل | `src/pages/SettingsPage.tsx:17,33–48` |
| `auth.updateUser` | [معروض] إرسال كلمة المرور الجديدة، واجهة Auth مستقلة عن RPC SQL | `src/pages/SettingsPage.tsx:50–65` |
| `auth.mfa.listFactors / enroll / challengeAndVerify` | [معروض] دخول تبويب الأمان، ثم بدء إعداد TOTP، ثم إرسال رمز التحقق | `src/pages/SettingsPage.tsx:188`، `src/components/AccountMfa.tsx:12–45` |

#### ج. الحقول [معروض]

| الحقل | المصدر | قابل للتعديل؟ | الدليل |
|---|---|---|---|
| الاسم والدور والهاتف عند توفره | `profile.full_name, roleLabels[profile.role], profile.phone` | لا | `src/pages/SettingsPage.tsx:110–117`، `src/context/AuthContext.tsx:8` |
| الإصدار، قاعدة البيانات، المشروع الحالي | نصان ثابتان `1.0.0` و`PostgreSQL + PostGIS` و`currentProject.name_ar` | لا | `src/pages/SettingsPage.tsx:134–141` |
| مصادقة ثنائية، انتهاء الجلسة التلقائي، تقييد IP، استخراج القراءة، كشف الشذوذ | قيم `enabled` الأولية بالترتيب مغلق، مفعّل، مغلق، مفعّل، مفعّل | تبديل حالة محلية فقط | `src/pages/SettingsPage.tsx:122–131,304–320` |
| الحالية والجديدة وتأكيدها | `currentPassword, newPassword, confirmPassword` | نعم، حقول إلزامية | `src/pages/SettingsPage.tsx:157–178` |
| حالة تطبيق المصادقة، QR، رمز من ست خانات | `factor, pending.svg, code` | الرمز وحده عند الإعداد | `src/components/AccountMfa.tsx:7–18,26–28,34–44,48–60` |

#### د. الإجراءات [معروض]

| زر | المعالج | ماذا يفعل؟ | الإتاحة للمحصّل | الدليل |
|---|---|---|---|---|
| معلومات الحساب / الأمان وكلمة المرور | `setTab` | تبديل المحتوى | نعم | `src/pages/SettingsPage.tsx:16–18,81–105` |
| المفاتيح الخمسة | `setOn(!on)` | تغيير حالة المكوّن | نعم محلياً، بلا طلب حفظ في المعالج | `src/pages/SettingsPage.tsx:122–131,304–320` |
| رمز العين | `setShowPasswords` | تغيير إخفاء الحقول الثلاثة معاً | نعم | `src/pages/SettingsPage.tsx:161–171` |
| تغيير كلمة المرور | `handleChangePassword` | فحص ثمانية أحرف على الأقل وحرف لاتيني كبير وآخر صغير ورقم وتطابق التأكيد، ثم Auth ثم RPC | نعم عندما لا تكون `pwdLoading` فعالة، والنتيجة الحية غير محددة | `src/pages/SettingsPage.tsx:50–79,157–181` |
| إغلاق | `setPwdSuccess(false)` | العودة من رسالة النجاح | بعد النجاح | `src/pages/SettingsPage.tsx:145–153` |
| إعداد تطبيق المصادقة / تحقق | `enroll / verify` | إنشاء عامل وعرض QR ثم تحقق بالرمز | عند عدم وجود عامل نشط أو معلّق أو خطأ للإعداد، والتحقق أثناء الإعداد مع تعطيل الزر أثناء الانتظار | `src/components/AccountMfa.tsx:22–45,48–60` |

#### هـ. البيانات المحجوبة

[معروض] لا يطلب المحصّل سجل التدقيق أو سجل الذكاء أو الإشعارات الإدارية من RPC المركزي. لا يظهر تبويب حالة النظام. إشعارات رأس التطبيق مستقلة. [غائب] NOT_FOUND: طلب مركزي يُرسل ثم يُحجب عن المحصّل في `src/pages/SettingsPage.tsx:16–18,33–48,81–105`. قارن `src/components/Layout.tsx:15–25`.

#### و. معالجة الأخطاء

[معروض] مقتطف من `src/pages/SettingsPage.tsx:61–71`.

```tsx
const { error: updateError } = await supabase.auth.updateUser({ password: newPassword });
if (updateError) {
  setPwdError(updateError.message);
  return;
}

const { error: profileError } = await supabase.rpc('mizan_complete_password_change');
if (profileError) {
  setPwdError('تم تغيير كلمة المرور، لكن تعذر إكمال إعداد الحساب. أعد تحميل الصفحة ثم حاول مرة أخرى.');
  return;
}
```

[معروض] فرعا `return` يتجاوزان `setPwdLoading(false)` وتصفير المدخلات، ويبقى زر الإرسال معطلاً في الحالة نفسها. الاستثناء المرمِي يمر عبر `catch` ثم يصل للتصفير. `src/pages/SettingsPage.tsx:59–79,173,179–181`. عند فشل طلب نشاط الحوكمة يستعمل الفرع المركزي وحده `setActivityError(Boolean(error))` في `src/pages/SettingsPage.tsx:33–46`.

[معروض] أخطاء المصادقة الإضافية تُعرض داخل المكوّن بـ `role="alert"`. مقتطفات من `src/components/AccountMfa.tsx:17,29,44,50`.

```tsx
if (result.error) setError('تعذر التحقق من وسائل المصادقة الإضافية.');
} catch { setError('تعذر إعداد تطبيق المصادقة.'); }
} catch { setError('تعذر التحقق من الرمز. جرّب رمزاً جديداً من تطبيق المصادقة.'); }
```

#### ز. ملاحظات

[معروض] الحقل الحالي إلزامي في HTML، لكن حمولة `updateUser` في هذه الصفحة تقتصر على الجديدة. مفتاح MFA العام محلي، وإعداد العامل الفعلي في مكوّن تبويب الأمان له حالته وطلباته الخاصة. `src/pages/SettingsPage.tsx:50–61,122,161,188,304–320`، `src/components/AccountMfa.tsx:12–45`. [غير محدد] تحديات إعادة المصادقة التي تفرضها خدمة Auth خارج هذه الصفحة.

## 6. التناقضات (Contradictions)

**DOC_CONTRADICTION: NONE_FOUND** ضمن تحديد من يسجّل ومن يعتمد في الوثائق المفحوصة. عبارة الأدوار التسعة تخص عائلات المنصة، والأربعة تخص المشروع، والثلاثة نموذج سابق تجاوزه قرار موثّق. يفرّق مرجع الحوكمة بين وصف قائم ونموذج مستهدف. `docs/MIZAN-SYSTEM-BLUEPRINT-v1.md:144–156`، `docs/mizanbaseline/decisions/2026-10-15-four-operational-roles.md:6–21`، `docs/governance/tenant-governance-baseline.md:3–6,40–56`، `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:17–37`.

| الادعاء أو الشرط | مكانه | الدليل المقابل | مكانه |
|---|---|---|---|
| [موثق] المحصّل يسجّل، [معروض] الفوترة وجهته الأولى | `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:33`، `src/App.tsx:68–70` | [منفذ] حارس التقرير يرفضه. [معروض] الطلب إلزامي لإتمام التحميل قبل إظهار زر التسجيل، وهو AUD-01 | `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:104–116`، `src/pages/BillingPage.tsx:97–123,420,436` |
| [موثق] لوحة قيادة ومهام أو استثناءات تحصيل | `docs/governance/tenant-governance-baseline.md:114–121` | [معروض] وجهتان فقط بلا صفحة مستقلة لهاتين الوظيفتين | `src/lib/page-access.ts:3–19`، `src/pages/BillingPage.tsx:422–447` |
| [موثق] تقارير تحصيل محدودة وأحداث تدقيق تخص الفاعل أو تتعلق به | `docs/governance/tenant-governance-baseline.md:60–61` | [معروض] لا صفحة تقارير لهذا الدور، وسجل الإعدادات مركزي. تظهر مؤشرات التحصيل في فرع نجاح الفوترة | `src/lib/page-access.ts:14`، `src/pages/SettingsPage.tsx:33–48,81–104`، `src/pages/BillingPage.tsx:426–430` |
| [موثق] الحد الأدنى من سياق التحصيل | `docs/governance/tenant-governance-baseline.md:114–123` | [منفذ] يمر `project.read` أيضاً في سياسات قراءة الأعطال والصيانة والمضخات للمشروع، مع غياب صفحاتها عن المحصّل | `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql:7–12,236–248`، `src/lib/page-access.ts:14` |
| [معروض] تُملأ قيمة التحصيل بالرصيد | `src/pages/BillingPage.tsx:234–255` | [منفذ] المبلغ المتاح يستبعد المعلّق، وقد يختلف عن المعروض بمقداره | `supabase/migrations/20261209120000_wave2_infrastructure.sql:173–186` |
| [منفذ] تطبيع الاسم القديم `collector` | `supabase/migrations/20260927000500_preserve_project_manager_role_identity.sql:8–16` | [معروض] قراءة الاسم كما ورد وفحص `collection_officer` حرفياً | `src/context/AuthContext.tsx:14`، `src/App.tsx:68–70`، `src/pages/BillingPage.tsx:36` |

## 7. الفجوات (Gaps)

### ما يذكره العقد والمرجع

- [موثق] §4 يسند التسجيل للمحصّل. [منفذ] له مسار تسجيل. [غائب] NOT_FOUND: مسار داخل `BillingPage` يعرض الفواتير ونموذج التحصيل عند رفض التقرير. `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:30–37`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:111–119,192–209`، `src/pages/BillingPage.tsx:105–123,418–447`.
- [موثق] §11 يذكر اختبار الفوترة والتحصيل المصادق عليه. `tests/e2e/period-closure.spec.ts:85–104` يختبر التسجيل والرفض والاعتماد بطلبات RPC، و`src/lib/page-access.test.ts:4–9` يختبر عضوية الفوترة. [غائب] NOT_FOUND: في هذين المقطعين فتح الفوترة بصفة المحصّل مع رفض التقرير ثم التحقق من إمكانية التحصيل. `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:117–128`.
- [موثق] مرجع الحوكمة يسمي دليل التحصيل، واستثناءاته أو مهامه، والتدقيق ذي الصلة. [منفذ] يوجد إيصال ومرجع وحدث تدقيق. [غائب] NOT_FOUND: حقل مرفق تحصيل أو قائمة مهام أو سجل تدقيق للمحصّل ضمن وجهتيه. [غير محدد] هل يتطلب «الدليل» مرفقاً مستقلاً. `docs/governance/tenant-governance-baseline.md:44,61,114–123,132`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:192–215`، `src/pages/BillingPage.tsx:422–447`، `src/pages/SettingsPage.tsx:81–104`.

### ما يفصّله التنفيذ دون نص خاص بالمحصّل في العقد

[غائب] NOT_FOUND: إلزام خاص بالمحصّل باستخدام `sessionStorage` أو مفتاح `client_payment_id` أو طباعة PDF أو استهلاك التقرير الكامل أو إظهار مفاتيح الذكاء في الإعدادات، في `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md`، خصوصاً §§3–4 و8–11. [معروض] هذه تفاصيل في `src/pages/BillingPage.tsx:97–117,139–174,285–309,407–415,436` و`src/pages/SettingsPage.tsx:122–131`. [موثق] اختبار التكرار والسداد الجزئي مذكور وظيفياً في `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:429–435`.

## 8. ما لا يمكن تحديده من الكود (Limits)

[غير محدد] لم تُشغّل الاختبارات أو الواجهة ولم تُفحص قاعدة بيانات. سجل EVID-OPS-428 خط أساس تاريخي. يصف سجل العزل نسخة A3 الموافقة ومسار الاختبار التاريخي. لا يثبت أيّ منهما نتيجة جلسة محصّل حالية. `docs/g7/EVID-OPS-428_SUMMARY.md:3–17`، `docs/g7/A3_ISOLATION_NOTE.md:5–18`.

[غائب] NOT_FOUND: معرّف `AUD-01` حرفياً في `docs/` و`src/` و`supabase/tests/` عند المرجع. يُستخدم هنا بمعنى العطل المسمّى في التكليف، ويستند الإثبات إلى `src/pages/BillingPage.tsx:97–123,420` و`supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:104–116`.

### ثلاثة أسئلة مفتوحة

1. **تحقق سلوكي** — ما أول خطأ معاد ونصه المعروض في جلسة محصّل عند فتح الفوترة لمشروع نشط، وهل تنجح قراءات الجداول الثلاث قبل معالجة رفض التقرير؟ `src/pages/BillingPage.tsx:96–123,418–420`، `src/lib/hooks.tsx:114–126`.
2. **قرار نطاق البيانات** — هل يرى المحصّل إجمالي ذمم المشروع وسجل جميع دفعاته أم نطاق حسابات محدداً؟ `docs/governance/tenant-governance-baseline.md:60,114–123`، `src/pages/BillingPage.tsx:98–102,117,196–197`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:130`.
3. **قرار قبول الدور** — ما الحد المعتمد لدليل التحصيل ومهامه وتدقيقه، وهل يفي به الإيصال والمرجع وحدث التدقيق دون واجهة متابعة مستقلة؟ `docs/governance/tenant-governance-baseline.md:44,61,119–120,132`، `supabase/migrations/20261209120000_wave2_infrastructure.sql:192–215`، `src/pages/BillingPage.tsx:438–447`.

## 9. الخلاصة في جدول

| السؤال | الجواب | الدليل |
|---|---|---|
| ما دوره في العقد؟ | [موثق] تسجيل الدفعات مع فصل الاعتماد | `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md:23,33–35` |
| ما صلاحياته الفعلية؟ | [منفذ] `project.read` و`collection.record` ضمن المشروع. لا يمر حارس الاعتماد أو التقرير الكامل | `supabase/migrations/20260926230000_establish_central_governance_role_model.sql:51–52`، `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:432–458`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:107–116` |
| ما الصفحات التي يراها؟ | [معروض] الفوترة والتحصيل افتراضياً ثم الإعدادات، مع حراسة اختيار الصفحة | `src/lib/page-access.ts:14`، `src/App.tsx:68–70,91–93` |
| ما يعمل فعلاً؟ | [منفذ] منطق إيصال معلّق وتدقيق ومراجعة منفصلة. [معروض] إعدادات الحساب مستقلة. [غير محدد] نجاح حي من البداية إلى النهاية | `supabase/migrations/20261209120000_wave2_infrastructure.sql:188–215`، `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql:455–466,514–534`، `src/pages/SettingsPage.tsx:16–18,81–104` |
| ما لا يعمل في AUD-01؟ | [معروض] لا يصل التحميل إلى القوائم والتحصيل عند رفض التقرير، وتكرّر إعادة المحاولة الطلب نفسه | `src/pages/BillingPage.tsx:97–123,420,436`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:107–116` |
| هل هناك تناقضات؟ | تظهر فروق بين نطاق الحوكمة وخريطة الصفحات، وبين اعتماد الشاشة على التقرير وحارسه. لا تعارض وثائقي مباشر في هوية مسجّل الدفعة | `docs/governance/tenant-governance-baseline.md:55–61,114–123`، `src/lib/page-access.ts:14`، `src/pages/BillingPage.tsx:101–109`، `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql:108–116` |

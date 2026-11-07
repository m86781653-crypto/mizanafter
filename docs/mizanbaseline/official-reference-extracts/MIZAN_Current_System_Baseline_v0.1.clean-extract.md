# MIZAN_Current_System_Baseline_v0.1.docx — clean text mirror

> Generated directly from the owner-maintained DOCX using paragraph and table text. This is a repository reading derivative, not the original binary. The DOCX remains the source for visual formatting and exact layout.

**Source:** `MIZAN_Current_System_Baseline_v0.1.docx`  
**Source lineage date:** 2026-10-15 inspection of owner Library copy

MIZAN AI — Current System Baseline

الحالة الفعلية المعروفة من المراجعات والاختبارات

الإصدار: v0.1

الحالة: مرجع للحاضر — لا يحدد التصميم المستهدف

التاريخ: 3 أكتوبر 2026

## 0. الغرض

هذه الوثيقة تفصل الواقع الحالي للنظام عن Product Model المستهدف. أي معلومة هنا تصف ما تم اكتشافه أو إثباته حتى 3 أكتوبر 2026، ولا تعني أن الوضع الحالي هو التصميم الموصى به.

## 1. النطاق المعروف

- مستودع العمل: m86781653-crypto/mizanafter.
- فرع الاختبار: e2e/isolated-cycle-20261002.
- آخر commit على فرع الاختبار: 425a052af9a62f009d05959433fc9cbfe476f45a.
- main كان عند: 6899f234fcc4206b7a87823cbf6c350d96765add.
- بيئة E2E المستخدمة كانت محلية/معزولة ومؤقتة، وليست Production.

## 2. ما تم إثباته في الاختبار السابق

| المجال | الحالة المثبتة |
| --- | --- |
| التهيئة | وصل E2E السابق بنجاح عبر التهيئة وonboarding والتجهيز. |
| إنتاج المياه | إنشاء عداد إنتاج، قراءة بداية، تشغيل، قراءة نهاية، وحساب production_m3 = 60 م³ تم إثباتها. |
| قراءة المشترك | مسار القراءة وصل فعليًا إلى سجل القراءة وتمكن النظام من إصدار الفاتورة المرتبطة بالقراءة. |
| التحصيل | تم تسجيل دفع pending ثم اعتماده، مع تحديث رصيد/حالة الفاتورة وفق المسار المختبر. |
| الصيانة | مسار عطل → أمر صيانة → تخصيص → تنفيذ → إغلاق وصل فعليًا قبل blocker السابق. |
| التقرير التشغيلي | الوصول إليه فشل في E2E السابق بسبب صلاحية get_user_project_id، ثم تم إثبات إصلاح هذا المسار في اختبار موجه 29/29. |

## 3. مشكلة تم اكتشافها وإصلاحها

المشكلة السابقة كانت permission denied for function get_user_project_id أثناء وصول المسار التشغيلي إلى التقرير. التحليل كشف أن سياسات قراءة قديمة على meter_readings كانت تستخدم public.get_user_project_id()، بينما مسار التفويض الحالي يعتمد على private.mizan_is_platform_admin() وprivate.mizan_can_access_project(project_id). تم تعديل سياسة القراءة ذات الصلة في فرع الاختبار، ثم اجتاز اختبار موجه 29/29.

اختبار الإثبات: Run 37063577646 — Job 111025775699 — 29/29 assertions passed. من ضمنها تنفيذ المسار المتأثر تحت PostgreSQL role authenticated مع مستخدم central_governance والوصول إلى مشروع تابع.

## 4. ما لم يُثبت بعد

- لم يُنفذ E2E كامل جديد من البداية بعد إصلاح blocker السابق؛ لذلك السلسلة الكاملة بعد الإصلاح غير مثبتة حتى الآن.
- لم يُثبت توقيت انعكاس النتائج في الواجهات/Realtime عمليًا بعد الإصلاح.
- لم يُثبت عمليًا كل مسارات الرؤية لجميع الأدوار.
- لم يُثبت وجود سلسلة تشغيلية كاملة وم traceable بين production → tank/distribution → subscriber usage في النموذج الحالي؛ الاختبار السابق أثبت production 60 m³، لكن مستوى الماء في الخزان بقي 50 m³ قبل/بعد، ولم يُثبت انتقال تلقائي للإنتاج إلى مخزون الخزان.
- لا يوجد في التعريفات الحالية دليل على أن إغلاق دورة شهرية للمشروع شرط لانتقال النتائج؛ الموجود المثبت هو دورة تشغيل مضخة، مع فترات تقرير وفوترة منفصلة.
- ملف e2e/cycle-e2e.mjs ليس discovery-neutral بالكامل؛ يحتوي على سلسلة Assertions محددة مسبقًا.

## 5. قيود البيئة والاختبار

- التشغيل الكامل للـE2E مضبوط على workflow_dispatch فقط بحسب آخر تقرير متاح.
- الأدوات المتاحة في سياق الاختبار لا توفر Dispatch مباشر لذلك الـworkflow.
- البيئة المحلية الحالية لا تحتوي Docker لتشغيل Supabase محليًا بالطريقة المعتادة.
- الاختبارات المعزولة السابقة استخدمت GitHub Actions مع Supabase محليًا داخل runner عندما كان ذلك متاحًا.

## 6. الأدلة

| العنصر | القيمة |
| --- | --- |
| Previous E2E Run | 37054498738 — توقف عند مسار mizan_operational_report بسبب permission denied for get_user_project_id. |
| Blocker Repair Run | 37063577646 — success — 29 assertions. |
| Previous Job | 110995753103. |
| Artifact | mizan-isolated-e2e-evidence — محفوظ حسب آخر تقرير. |
| Test Branch | e2e/isolated-cycle-20261002. |
| Latest Test Commit | 425a052af9a62f009d05959433fc9cbfe476f45a. |
| main | 6899f234fcc4206b7a87823cbf6c350d96765add. |

## 7. قاعدة استخدام هذه الوثيقة

هذه الوثيقة تُستخدم كصورة للحاضر ولتحديد الفجوة بين الواقع الحالي والـMaster Reference. لا تُستخدم لتبرير التصميم المستهدف لمجرد أن شيئًا موجود في الكود.

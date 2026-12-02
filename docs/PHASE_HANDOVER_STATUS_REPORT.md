# MIZAN AI — Phase Handover Status Report

**Document date:** 2026-12-02  
**Purpose:** مرحعية تسليم مرحلية للمطورين والمراجعين اللاحقين، وتثبيت آخر نقطة استقرار موثقة وحدود الأدلة.  
**Status:** Documentation handover; not a release approval, production acceptance, or closure of outstanding gates.

## 1. نقطة الاستقرار والبيئة

| العنصر | القيمة المثبتة في سجل التسليم |
|---|---|
| Repository | `m86781653-crypto/mizanafter` |
| Baseline branch | `main` |
| Baseline commit | `9cdda86cefc2863ef59ee3cf9817bd865b839807` |
| Production Supabase project | `dofteozulbjwnzofcfmo` |
| Production frontend URL | https://mizanafterv1.vercel.app/ |
| Vercel deployment الموثق | `dpl_AU7aeKuRiEEEYZugT1sxHFiAoaqA` |
| Deployment commit / target | `9cdda86cefc2863ef59ee3cf9817bd865b839807` / `production` |
| Deployment state عند آخر تحقق مسجل | `READY` |

**حدود هذا التثبيت:** SHA أعلاه هو نقطة الأساس التي أنشئ منها فرع هذا التقرير، وليس ادعاءً بأن `main` لم يتقدم بعد ذلك. حالة Vercel `READY` تثبت حالة نشر Vercel لذلك الـdeployment فقط، ولا تثبت وحدها سلامة كل وظائف التطبيق أو قبولها ميدانياً.

المراجع:
- [PR #126 — الدمج إلى main](https://github.com/m86781653-crypto/mizanafter/pull/126)
- [Vercel deployment inspector](https://vercel.com/mofeed1/mizanafterv1/AU7aeKuRiEEEYZugT1sxHFiAoaqA)
- [Production URL](https://mizanafterv1.vercel.app/)

## 2. ما تم إنجازه والتحقق منه

### 2.1 دمج PR #126

**التصنيف: Verified Control (repository operation).**

سجل الدمج الموثق:
- PR: [#126](https://github.com/m86781653-crypto/mizanafter/pull/126)
- Source branch: `delivery/isolated-engineering-fixes-20261126`
- Source SHA: `22787e28e59d7e37e30170c25f34245161ac10aa`
- Base SHA قبل الدمج: `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`
- Merge commit على `main`: `9cdda86cefc2863ef59ee3cf9817bd865b839807`
- نتيجة GitHub المسجلة: `merged: true`.

هذا يثبت دمج تغييرات PR إلى `main)، ولا يثبت بمفرده تطبيق كل Migration أو اجتياز اختبارات الإنتاج.

### 2.2 منح EXECUTE للدالتين على Production

**التصنيف: Verified Control (SQL privilege check).**

تم تنفيذ الأمرين التاليين مباشرة على مشروع Supabase Production `dofteozulbjwnzofcfmo`:

```sql
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_project_id() TO authenticated;
```

ثم تم التحقق باستعلام قراءة:

```sql
SELECT
  has_function_privilege('authenticated', 'public.is_super_admin()', 'EXECUTE') AS is_super_admin_execute,
  has_function_privilege('authenticated', 'public.get_user_project_id()', 'EXECUTE') AS get_user_project_id_execute;
```

**النتيجة المسجلة:** `true` للدالتين.

**حدود الدليل:** يثبت ذلك امتلاك دور `authenticated` امتياز EXECUTE على الدالتين في وقت التحقق. لا يثبت وحده أن استدعاءاتهما تنجح لكل مستخدم، أو أن تفويض RLS/tenant/project صحيح في جميع المسارات، أو أن واجهات الإنتاج تعمل سلوكياً. ولم يُستخدم `service_role` لإثبات صلاحيات المستخدمين.

### 2.3 اختبار المتصفح بحساب مدير المشروع

**التصنيف: Unverified — لا يوجد دليل تشغيل مباشر محفوظ في سجل التسليم المتاح.**

ورد في طلب التسليم وصف لاختبار بحساب `project_manager` على مشروع مياه مركز المسراخ، يشمل فتح شاشات إنتاج المياه وتشغيل المضخات وتسجيل العداد والتشغيل والصيانة دون خطأ `42501`. لكن سجل التحقق السابق المتاح يوثق صراحةً أن اختبار المتصفح بهذا الحساب لم يُنفذ في تلك الجولة، وأن ظهور المضخات والآبار وعمل الكاميرا لم يتحققا.

لذلك لا يعتمد هذا التقرير نجاح ذلك السيناريو كحقيقة مثبتة. يلزم ربطه بدليل اختبار مؤرخ يحدد البيئة والحساب/الدور والصفحات والإجراءات والنتيجة الفعلية وأي أخطاء مسجلة قبل إعادة تصنيفه إلى Verified.

## 3. الواقع الفني المثبت في الكود والمرجعيات

> هذه خلاصة فحص ملفات المستودع عند commit الأساس أعلاه، وليست بديلاً عن اختبار سلوكي حي أو مطابقة مخطط Production.

### 3.1 الكاميرا — MeterCamera

**التصنيف: Observation (code inspection).**

- المكوّن `src/components/MeterCamera.tsx` ينفذ التقاط الصور عبر واجهات المتصفح، ومنها `navigator.mediaDevices.getUserMedia()`، مع مسار التقاط عبر `ImageCapture` أو `canvas` بحسب الإمكانية.
- في `src/pages/WaterProductionPage.tsx` يستدعى مكوّن الكاميرا عند بدء دورة المضخة وعند التقاط قراءة الإيقاف.
- لا يظهر استدعاء `MeterCamera` داخل نافذة تسجيل عداد إنتاج المياه نفسها؛ لذلك لا يصح وصف تلك النافذة بأنها تتيح التقاط صورة العداد ضمن مسارها الحالي المفحوص.
- صلاحية `water.production.capture` مرتبطة بدور `operations_maintenance` وفق خط أساس الأدوار/الصلاحيات المفحوص.

**حدود الدليل:** فحص مواضع الاستدعاء والتعريفات لا يثبت عمل الكاميرا على جهاز ميداني أو صلاحيات المتصفح أو توافق الجهاز.

مراجع الكود:
- [MeterCamera.tsx](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/src/components/MeterCamera.tsx)
- [WaterProductionPage.tsx](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/src/pages/WaterProductionPage.tsx)
- [Tenant governance baseline](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/governance/tenant-governance-baseline.md)

### 3.2 الاستخراج التلقائي OCR

**التصنيف: Observation (code inspection); field behavior Unverified.**

- التنفيذ المحلي في المتصفح موجود في `src/lib/meter-ocr.ts` ويستخدم Tesseract.js.
- مسار قراءة إنتاج المياه يستدعي `recognizeMeterImage()`، ثم يمرر قيمة القراءة وبيانات الدليل إلى RPC `mizan_capture_water_production_reading`.
- يتضمن مسار الحفظ بيانات مثل `p_reading_value` و`p_image_url` و`p_detected_serial_number` و`p_ai_confidence` و`p_ai_model` و`p_captured_at`.
- توجد Migration لحفظ بيانات OCR الوصفية: `20261025124000_persist_production_reading_ocr_metadata.sql`.
- **ملاحظة توقيت:** `p_captured_at` يرسل من المتصفح باستخدام توقيت العميل، ولا يثبت بذلك أنه timestamp خادمي موثوق.
- **ملاحظة مصدر القيمة:** القراءة المستخرجة قابلة للتعديل اليدوي؛ والمسار المفحوص لا يثبت وجود فصل/تصفير موثوق لمصدر القيمة أو إعادة احتساب ثقة OCR بما يعكس التعديل اليدوي.
- إعداد OCR المفحوص يعتمد لغة `eng`؛ لا يثبت ذلك توفر نموذج OCR عربي أو دقة قراءة الأرقام العربية/الفارسية.

**حدود الدليل:** وجود المكتبة والاستدعاء وحقول RPC يثبت وجود التنفيذ البرمجي، لا دقة OCR على صور ميدانية أو صحة الثقة أو حفظ الدليل فعلياً في Production.

مراجع الكود:
- [meter-ocr.ts](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/src/lib/meter-ocr.ts)
- [WaterProductionPage.tsx](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/src/pages/WaterProductionPage.tsx)
- [OCR metadata migration](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/supabase/migrations/20261025124000_persist_production_reading_ocr_metadata.sql)

### 3.3 العمل دون اتصال Offline

**التصنيف: Observation (code inspection).**

- توجد بنية Offline عامة تستخدم Service Worker وCache API وIndexedDB وطابور مزامنة، ومن ملفاتها `public/mizan-offline.js` و`src/lib/registerOffline.ts` و`src/lib/mirrorOfflineDb.ts` و`src/lib/mrxOfflineQueue.ts`.
- هذا المسار مستخدم في قراءات المشتركين عبر `ReadingsPage`.
- مسار إنتاج المياه في `WaterProductionPage.tsx` يعتمد رفع الصورة واستدعاء RPC مباشرة، ولم يظهر في المسار المفحوص طابور Offline مستقل لقراءات إنتاج المياه أو دورات المضخات.

**النتيجة:** لا يوجد في الأدلة المفحوصة ما يثبت دعماً مكتملاً للعمل دون اتصال لمسار إنتاج المياه. لا ينبغي تعميم دعم Offline في قراءات المشتركين على دورات المضخات.

### 3.4 الإنتاج والاستهلاك وميزان المياه

**التصنيف: Observation (schema/function/UI inspection).**

- إنتاج المياه مسار مستقل يعتمد `water_production_meters` و`water_production_readings` و`pump_operation_cycles`. كمية الدورة المكتملة مشتقة من فرق قراءة الإيقاف والبداية وتحفظ في `production_m3`.
- استهلاك المشتركين مسار منفصل يعتمد `meters` و`meter_readings`، ويرتبط بالفوترة من خلال قراءة المصدر.
- الربط بين الإنتاج والاستهلاك في التقرير تجميعي على مستوى المشروع والفترة، وليس ربطاً فردياً بين عداد إنتاج ومشترك بعينه.
- `public.mizan_operational_report(p_project_id, p_period_start, p_period_end)` وView `public.mizan_water_balance` يعرضان الإنتاج والاستهلاك المسجل وفجوة ميزان المياه ومؤشرات قابلية المقارنة.
- دلالات يوم التشغيل تستخدم `Asia/Aden` في مسار التقرير المفحوص.
- الحساب المعروض هو فجوة ميزان المياه: **الإنتاج − الاستهلاك المسجل**.
- الفجوة ليست بحد ذاتها قياساً نهائياً للفاقد المائي أو NRW؛ ولا يثبت الفحص وجود حساب NRW نهائي مكتمل. كما أن الإنتاج المحتمل المتأثر بالانقطاع قيمة تقديرية وليست فاقداً مقاساً.

**حدود الدليل:** لم تتم في جولة الفحص المرجعية مطابقة مخطط Production الحالي مع جميع migrations، ولم تشغل اختبارات التقرير أو تقارن النتائج ببيانات مشروع حية.

مراجع:
- [Production measurement kernel migration](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/supabase/migrations/20260929230000_water_production_measurement_kernel.sql)
- [Production measurement RPC migration](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/supabase/migrations/20260929230500_water_production_measurement_rpc.sql)
- [Water-balance semantics migration](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/supabase/migrations/20260930210300_fix_water_balance_semantics.sql)
- [Operational reporting alignment migration](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql)
- [Production delivery contract](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md)

### 3.5 المراجعة والاعتماد

**التصنيف: Observation / Requires Further Evidence.**

- في مسار دورة المضخة، يؤدي إيقاف الدورة إلى حساب كمية الإنتاج ووضع الدورة في حالة `completed`، كما تصبح قراءتا البداية والنهاية `accepted` وفق منطق RPC المفحوص.
- توجد صلاحية `water.production.review` في كتالوج الصلاحيات لمدير المشروع.
- لم يثبت في المسار المفحوص وجود سير عمل مستقل متكامل لمراجعة مدير المشروع واعتماده لقراءة الإنتاج أو الدورة بعد الالتقاط؛ الاعتماد الظاهر مرتبط بإتمام دورة المضخة.

**حدود الدليل:** هذه نتيجة فحص للكود والمهاجرات المتاحة، ولا تحسم وجود واجهة/مسار آخر خارج النطاق الذي تمت مراجعته.

## 4. الفجوات المؤجلة وحدود الأدلة

| المعرف | الفجوة / الحد | التصنيف |
|---|---|---|
| E-01 | لم يثبت اختبار الكاميرا عملياً على جهاز ميداني وبحساب `operations_maintenance`. | Unverified |
| E-02 | لم يثبت اختبار OCR ميدانياً من الصورة حتى حفظ القراءة والدليل والتحقق من الهوية والثقة. | Unverified |
| E-03 | لم يثبت اختبار دورة مضخة كاملة بحساب `operations_maintenance` في بيئة ميدانية. | Unverified |
| E-04 | اختبار المتصفح الموصوف بحساب `project_manager` على مشروع مركز المسراخ غير مدعوم بسجل تشغيل مباشر في الأدلة المتاحة؛ لا يعتمد التقرير نجاحه. | Unverified |
| E-05 | لم تشغل اختبارات حية على Production ضمن جولة إعداد هذا التقرير. | Unverified |
| E-06 | لم تتم مطابقة جميع migrations مع مخطط Production الفعلي في هذه الجولة. | Requires Further Evidence |
| E-07 | Migration `20261201120000_a3_rls_migration_apply_and_verify.sql` ما زالت مؤجلة وغير مطبقة وفق سجل التسليم المتاح. | Verified status in prior execution record |
| E-08 | لا يوجد إثبات مكتمل لحساب NRW النهائي أو لسير مراجعة مستقل لإنتاج المياه. | Unverified |

لا يعني غياب اختبار أو دليل أن الوظيفة غير موجودة؛ كما لا يعني وجود الكود أن السلوك صحيح في الإنتاج.

## 5. المرجعيات والمعايير وحدود استخدامها

ترتيب سلطة المرجعيات يتبع `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md`، ويبدأ بقرارات المالك الصريحة ثم الوثائق الرسمية المحددة، مع اعتبار خط أساس النظام دليلاً مؤرخاً لا حقيقة حالية دون إعادة تحقق. `docs/mizanbaseline/README.md` يحدد ترتيب القراءة، ولا ينشئ متطلبات جديدة.

المراجع الحاكمة التي تمت مراجعتها:
- [MIZAN Reference Authority Index v1.0](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md)
- [MIZAN Reference Baseline README](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/mizanbaseline/README.md)
- [MIZAN Production Delivery Contract](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md)
- [Tenant Governance Baseline](https://github.com/m86781653-crypto/mizanafter/blob/9cdda86cefc2863ef59ee3cf9817bd865b839807/docs/governance/tenant-governance-baseline.md)

يراعى في قراءة النتائج:
- **OWASP ASVS / Least Privilege:** وجود الامتياز لا يثبت كفاية التفويض؛ يجب التحقق من نطاق الدور والمستأجر والمشروع وعدم توسيع الصلاحيات.
- **ISO/IEC 25010:** يراعى أثر التغيير على الموثوقية وسلامة البيانات والتوافق، ولا يستنتج الامتثال من فحص توثيقي.
- **IEEE 829:** تحفظ هوية الاختبار والبيئة والإجراء والنتيجة والحدود؛ لا يُسجل اختبار لم ينفذ على أنه ناجح.

هذه الإشارات مبادئ توجيهية للتوثيق والتقييم، وليست إعلان شهادة امتثال أو اجتياز تدقيق معياري.

## 6. القيود والإجراءات التي لم تُنفذ

- لم يُعدّل أي كود تشغيلي أو ملف Migration أو سياسة RLS أو Grant أو RPC أو ACL أو إعداد Docker/AWS/Registry في نطاق هذا التسليم التوثيقي.
- لم تُطبق أي Migration أو DDL على قاعدة بيانات الإنتاج أثناء إعداد هذا التقرير.
- تظل `20261201120000_a3_rls_migration_apply_and_verify.sql` مؤجلة دون تطبيق.
- لم يُستخدم `service_role` لإثبات صلاحيات المستخدمين.
- لا يتضمن هذا التقرير تفويضاً لأي تعديل أو دمج أو نشر لاحق.

## 7. حالة البوابات

| البوابة / المسار | الحالة | التفسير |
|---|---|---|
| §6 | **OPEN** | لم تستكمل أدلة القبول والإغلاق المطلوبة؛ لا يعلن إغلاقها بهذا التقرير. |
| G | **Blocked / Out of Scope** | لا يُعد هذا التسليم المرحلي اعتماداً لبوابة G أو توسعة لنطاقها. |

هذا التقرير لا يغير حالة أي بوابة ولا يمثل قبولاً نهائياً للمنصة أو تسليماً للعميل.

## 8. متطلبات مسار لوحة التحكم المركزي (للمستقبل)

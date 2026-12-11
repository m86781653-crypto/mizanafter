# ميزان — دليل يوم النشر

**النافذة:** الجمعة 18 ديسمبر 2026، 02:00–03:00 بتوقيت عدن.

**التنفيذ مشروط بتوقيعَي GO-DEPLOY:** المالك **مفيد السلامي** ومسؤول المنصة **نزار السلامي**. التوقيعان معلقان. هذا الدليل لا يمنح إذناً بالتنفيذ.

## الجدول الزمني

| بتوقيت عدن | المحطة | المسؤول |
|---|---|---|
| الخميس 17 ديسمبر، 02:00 | إشعار T‑24h بالبريد وواتساب | مفيد |
| الخميس مساءً | تسجيل القرار والتوقيعين | مفيد ونزار |
| الجمعة 01:30 | فحص الجاهزية وتجميد الكتابات المتأثرة | نزار |
| 02:00 | بدء النافذة ثم M1 | مفيد للإشعار، ونزار للتنفيذ |
| بعد نجاح كل بوابة | M2 ثم M3 ثم M3a | نزار |
| قبل 03:00 | التحقق البعدي، قرار استئناف العمل، إشعار النتيجة | مفيد ونزار |
| من الاستئناف إلى T+72h | مراقبة وإغلاق سجل المتابعة | مفيد ونزار |

## الفحص المسبق — 01:30

- [ ] التوقيعان مسجلان، والإشعار أُرسل، والبريد التجريبي وصل، ومجموعة واتساب جاهزة.
- [ ] خطة التعافي المعتمدة قابلة للتنفيذ، والتراجع متاح، ونزار وفريق المناوبة حاضرون.
- [ ] تحقّق نزار من المشروع المقصود وسجل الهجرات. المتوقع أربع هجرات فقط. أي اختلاف يوقف النافذة.
- [ ] أوقف الكتابات المتأثرة وتحقق من غياب الجلسات العاملة على المسار. أكّد أن عدد أوامر الصيانة صفر، والتقط خط أساس P13 قبل M3.
- [ ] لوحات المتابعة وتنبيهات البريد تعمل، وسجل النشر مفتوح لتسجيل الوقت والنتيجة.

```sql
SELECT count(*) AS total_work_orders FROM public.maintenance_work_orders;

SELECT version, name
FROM supabase_migrations.schema_migrations
WHERE version IN ('20261211010000', '20261211011000', '20261211012000', '20261211012500')
ORDER BY version;
```

> 📢 صيانة ميزان الجمعة 18 ديسمبر، من الثانية إلى الثالثة فجراً بتوقيت عدن. قد يتوقف إنشاء أوامر الصيانة وإسنادها مؤقتاً. سنبلغكم هنا عند الانتهاء.

## التنفيذ — هجرة واحدة لكل بوابة

ينفّذ نزار الأوامر بعد التوقيعين. استخدم مسار التنفيذ المؤقت المعتمد لكل بوابة. يجب أن يطابق سجل الهجرات الفعلي وأن يضم الملف التالي فقط ضمن الملفات المعلقة. يأتي `APPROVED_DB_TARGET` من مصدر بيانات الاعتماد المعتمد. شغّل المعاينة أولاً وراجع اسم الملف قبل أمر التطبيق. أوقف التنفيذ عند اختلاف المعاينة أو فشل الأمر أو فشل التحقق.

```sh
# Repeat for each gate, setting GATE_WORKDIR to its approved directory.
supabase --workdir "$GATE_WORKDIR" db push --remote="$APPROVED_DB_TARGET" --skip-vault --dry-run
# Continue only after verifying the preview lists precisely the expected file.
supabase --workdir "$GATE_WORKDIR" db push --remote="$APPROVED_DB_TARGET" --skip-vault
```

> 📢 بدأنا صيانة ميزان الآن. سأبلغكم بالمستجدات هنا. لا حاجة لأي إجراء منكم.

### M1 — إنشاء أوامر الصيانة

**أمر التطبيق:** شغّل الأمر أعلاه فقط عندما تعرض المعاينة `20261211010000_ops_fix_01_manual_work_order_authorization.sql`.

```sql
SELECT version FROM supabase_migrations.schema_migrations WHERE version = '20261211010000';
SELECT strpos(pg_get_functiondef('public.mizan_create_work_order(uuid,text,text,text,text,date,uuid,uuid,uuid,uuid)'::regprocedure),
              'WORK_ORDER_CREATE_FORBIDDEN_MANUAL') > 0 AS manual_guard_present;
```

تحقق بجلسات PM وOM المصرّح بها. ينجح الإنشاء اليدوي للـPM، ويُرفض للـOM بـ`WORK_ORDER_CREATE_FORBIDDEN_MANUAL`، ويُرفض الإسناد النصي عند الإنشاء. تحقق من إنشاء أمر عبر مشغل الأعطال. نفّذ اختبارات الكتابة في معاملات اختبار تُرجع بالكامل، وأعد فحص أن العدد صفر قبل M2. أرسل الرسالة بعد نجاح البوابة.

> ✅ تحققنا من إنشاء أوامر الصيانة. نتابع الآن التحقق من الإسناد.

### M2 — الإسناد بالهوية

**أمر التطبيق:** شغّل الأمر أعلاه فقط عندما تعرض المعاينة `20261211011000_ops_fix_02_work_order_assignee_identity.sql`.

```sql
SELECT version FROM supabase_migrations.schema_migrations WHERE version = '20261211011000';
SELECT column_name, data_type FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'maintenance_work_orders'
  AND column_name = 'assigned_user_id';
SELECT to_regclass('public.idx_mwo_assigned_user') AS assignee_index,
       to_regprocedure('public.mizan_assign_work_order(uuid,uuid,date)') AS uuid_assignment;
SELECT pg_get_constraintdef(oid) AS assignee_fk
FROM pg_catalog.pg_constraint
WHERE conrelid = 'public.maintenance_work_orders'::regclass
  AND contype = 'f' AND pg_get_constraintdef(oid) LIKE 'FOREIGN KEY (assigned_user_id)%';
```

تحقق من قبول إسناد UUID ضمن المشروع، ورفض التوقيع النصي والإسناد والتنفيذ عبر المستأجرين حسب V2. ارجع بيانات الاختبار قبل الانتقال. أرسل الرسالة بعد نجاح البوابة.

> ✅ تحققنا من إسناد أوامر الصيانة. نتابع الآن التحقق من التقارير.

### M3 — صلاحيات التقرير

**أمر التطبيق:** شغّل الأمر أعلاه فقط عندما تعرض المعاينة `20261211012000_ops_fix_05_operational_report_authorization.sql`.

```sql
SELECT version FROM supabase_migrations.schema_migrations WHERE version = '20261211012000';
SELECT strpos(pg_get_functiondef('public.mizan_operational_report(uuid,date,date)'::regprocedure),
              'REPORT_ACCESS_FORBIDDEN') > 0 AS full_report_guard_present;
```

تحقق من رفض التقرير الكامل للفني بـ`42501 / REPORT_ACCESS_FORBIDDEN` ومن تطابق تقرير المدير مع P13. تحقق من الحقول السبعة في لوحة الفني ثم انتقل إلى M3a. أبقِ رسالة اكتمال التقارير معلّقة إلى أن تجتاز M3a.

### M3a — أولوية منع الوصول عبر المشاريع

**أمر التطبيق:** شغّل الأمر أعلاه فقط عندما تعرض المعاينة `20261211012500_ops_fix_05a_metrics_error_priority.sql`.

```sql
SELECT version FROM supabase_migrations.schema_migrations WHERE version = '20261211012500';
WITH f AS (
  SELECT pg_get_functiondef('private._mizan_operational_metrics(uuid,date,date)'::regprocedure) AS def
)
SELECT strpos(def, 'REPORT_PROJECT_FORBIDDEN') > 0
   AND strpos(def, 'REPORT_PROJECT_FORBIDDEN') < strpos(def, 'OPERATIONS_METRICS_FORBIDDEN') AS project_check_first
FROM f;
```

تحقق بجلسة OM من أن طلب مشروع آخر يُرفض بـ`P0001 / REPORT_PROJECT_FORBIDDEN`. قارن المؤشرات السبعة مع تقرير PM للفترة نفسها (P14)، وتحقق من بقاء الحقول المالية خارج لوحة التشغيل. أرسل الرسالة بعد نجاح البوابة.

> ✅ تحققنا من لوحة التشغيل والتقارير. نكمل الفحص الأخير الآن.

## عند الفشل — أوقف التسلسل وسجّل القرار

| النتيجة | الإجراء |
|---|---|
| فشل أمر التطبيق | توقف وأثبت حالة المعاملة والسجل قبل أي خطوة. إذا كان الالتزام قد تم، استخدم صف التراجع الموافق أدناه. |
| خلل سلوكي في M1 | اعزل الكتابات وراجع R1 مع نزار. R1 يعيد سلوك التفويض السابق. |
| فشل M2 أو خلل في إسناد UUID | اعزل الكتابات. R2 للطوارئ فقط، بعد تحقق النسخة القابلة للاستعادة وموافقة مفيد ونزار كتابةً وفق [دليل R2](02_R2_EMERGENCY_RUNBOOK.md). |
| خلل في التقرير بعد M3 | احتوِ الأثر وراجع R3 بعد اعتماد المالك. R3 يعيد التقرير السابق ويزيل الدالة المساعدة. |
| خلل محصور في ترتيب أخطاء M3a | راجع R3a مع المالك ونزار. عند اعتماد تراجع المرحلتين معاً يُنفّذ R3a قبل R3. |

**الاتصال:** المالك مفيد السلامي يتخذ قرار الاستمرار أو التوقف ويرسل رسائل واتساب. مسؤول المنصة نزار السلامي يتحقق من قاعدة البيانات ويشغّل الترحيل أو التراجع المعتمد.

تُرسل رسالة التراجع بعد تأكيد استعادة الحالة. سجّل أي أثر بيانات مُثبت في إشعار البريد.

> ⚠️ أعدنا إعدادات ميزان السابقة. سنشارك موعد الصيانة الجديد هنا.

## التحقق البعدي وT+72h

يشغّل نزار الاستعلامات القرائية ويسجّل نتائج Q1–Q7. بعد نجاح البوابات وإقرار استئناف العمل، يرسل مفيد رسالة النتيجة بالبريد وواتساب.

```sh
psql --no-psqlrc -v ON_ERROR_STOP=1 --dbname="$APPROVED_DB_TARGET" \
  --file=docs/g7/10_POST_DEPLOYMENT_VERIFICATION.sql
```

> ✅ اكتملت صيانة ميزان. يمكنكم متابعة العمل واختيار منفذ أمر الصيانة من القائمة.

راقب أخطاء وزمن RPC وحالات أوامر الصيانة والجلسات لمدة 72 ساعة، وسجّل الحوادث ووقت الاستجابة. أرسل رسالة T+72h بعد تثبيت النتيجة الفعلية. [لوحات المراقبة](04a_MONITORING_DASHBOARDS_CONFIG.md) · [التنبيهات](04b_ALERTS_CONFIG.md) · [قوالب البريد](06a_COMMUNICATION_TEMPLATES.md)

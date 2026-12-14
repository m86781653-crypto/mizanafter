# MIZAN AI — Field UX, Arabic Localization, Accessibility & Clutter Audit

**Date:** 2026-12-14 (Aden local audit date). **Repository:** m86781653-crypto/mizanafter. **Audited source:** main @ 988476166eb384b6723cae2bfe54954bf7018f65. **Scope:** source-only inspection, STRICT READ-ONLY except creation of this report. No database calls, no code edits, no tests invoking application/production, no deployment. **Gate:** G8 field handoff — NEEDS_CLEANUP; not READY. Findings are grouped by actionable issue (not occurrences); cross-references to a shared root cause may occur. Counts are not a WCAG score. This is a source audit with structural visual assessment, not rendered screenshot/DOM/device/assistive-technology verification.

## 1. Reference and methodology

- Product reference docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md:175–194 (Arabic first, field first, offline status, accessibility, error recovery), 196–215 (performance, sustainability, separation of platform cost), 244–272 (evidence, no meaningless indicator/alert, continuity). Agent Execution Contract docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md:147–160 (Arabic/Yemen field usability), 164–176 (measure, not guess).
- WCAG 2.2 final W3C Recommendation: https://www.w3.org/TR/WCAG22/ ; ISO/IEC 40500:2025 https://www.iso.org/standard/91029.html . 2.5.8 (AA) 24×24 CSS px with exceptions including spacing; 2.5.5 (AAA) 44×44 CSS px with exceptions; 44×44 adopted as field design target, not blanket AA requirement. Also 1.3.1, 1.4.3, 2.4.3, 2.4.7, 3.3.1, 3.3.2, 4.1.2 and 4.1.3. No full compliance or certification asserted.
- Nielsen heuristics 2,5,8,9: https://www.nngroup.com/articles/ten-usability-heuristics/ ; ISO 9241-110:2020 https://www.iso.org/standard/75258.html ; ISO 9241-210:2019 https://www.iso.org/standard/77520.html (public abstracts, not full licensed standards); W3C bidirectional markup https://www.w3.org/International/questions/qa-html-dir.html ; offline assets/data https://web.dev/learn/pwa/assets-and-data .
- Repository tree non-truncated; 95 src blobs + public/mizan-offline.js + index.html = 97. All fetched at pinned SHA, matched tree blob SHA. Inspected pages/components/routes/styles and targeted scans of helpers, storage, OCR, printing and errors; test source counted in file coverage but fixture strings not reported as UI. One initial auxiliary batch returned tool error after five files, resumed at next file and completed remaining batches. The source is fully fetched; inspection used targeted lexical extracts (some long JSX lines/output truncated) plus focused follow-up reads. Not a complete enumerated catalog of every renderable string or exhaustive control-flow analysis; conditional data/third-party browser messages, final deployed bundle, actual pixel geometry, screenshots, colors, runtime notification contents, and field devices not verified. Do not claim every possible English string eliminated or all P0s enumerated. No live application credentials, private data or SQL accessed.
- Priority: P0 pre-handoff raw technical messages or misleading control/status; P1 task focus, Arabic simplification, functional field/recovery and important accessibility; P2 later polish. Source-conditional leak paths are distinguished from observed static text; no live exposure claim. Exact excerpts (not entire long JSX lines) and line references at pinned source. Multiple locations grouped under one actionable finding, including repeated symptoms. Protect financial/reading semantics and required authorizations; never remove essential warnings or evidence controls.

## 2. Summary

| Dimension | Standard | Findings | P0 | P1 | P2 | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Arabic-first | W3C i18n / Ref 9 | 10 | 8 | 2 | 0 | NEEDS_CLEANUP |
| Messages AR/EN | Nielsen 8/9 / Ref 9 | 19 | 11 | 8 | 0 | NEEDS_CLEANUP |
| Role focus/clutter | ISO 9241-110 / Ref 9 | 6 | 2 | 4 | 0 | NEEDS_CLEANUP |
| Field/offline | PWA / Ref 9 | 5 | 0 | 5 | 0 | NEEDS_CLEANUP |
| Accessibility/mobile | WCAG 2.2 / ISO 40500 | 8 | 0 | 6 | 2 | NEEDS_CLEANUP |

Total: **48 grouped findings (21 P0, 25 P1, 2 P2)**. Counts of actionable groups, not count of every message. Readiness is not established by source audit; P0 issues need cleanup before handoff plus targeted regression, device and UAT evidence. No fixing performed.

## 3. Actionable matrix (exact source evidence and proposed Arabic text)

### Dimension 1

| ID | Priority | Path:line | Current exact excerpt(s) | Problem / scope | Proposed decision or replacement |
| --- | --- | --- | --- | --- | --- |
| FUX-001 | P0 | src/pages/SettingsPage.tsx:138,282,285,287,290,292 | PostgreSQL + PostGIS; واجهة API; Supabase REST API; الأمان (RLS); Row Level Security + Project Isolation | مصطلحات البنية الداخلية في صفحة الحساب لجميع الأدوار، وفي تبويب النظام للحوكمة؛ لا تخدم المهمة اليومية. | حذف أسماء التقنيات من حساب المستخدم. نقل التفاصيل لتشخيص تقني مقيد عند الحاجة؛ لا تعرض صحة النظام دون قياس. |
| FUX-002 | P0 | src/pages/SettingsPage.tsx:122,124,130 | المصادقة الثنائية (MFA)؛ تقييد الوصول بعنوان IP؛ استخدام OCR/Vision لقراءة العدادات | اختصارات تقنية غير مفسرة بلغة المهمة؛ ترتبط أيضاً بمفاتيح واجهة غير موصولة بإعدادات فعلية (UX-3). | التحقق بخطوتين؛ إزالة تقييد IP من واجهة المستخدم العادي؛ قراءة العداد من الصورة. لا تستبدل المفاتيح الوهمية بمفاتيح توحي بتغيير فعلي. |
| FUX-003 | P0 | src/pages/ReadingsPage.tsx:557 | يتطلب هذا المسار صلاحية meter.exception وتوثيق السبب. لا يسمح بتسجيل قراءة أقل من القراءة السابقة؛ تعارض انخفاض القراءة ينتظر إجراءً معتمداً منفصلاً. | اسم صلاحية داخلي ظاهر في الاستثناء اليدوي. | الإدخال اليدوي متاح للمخولين فقط. اذكر السبب. إذا انخفضت القراءة، اطلب مراجعة مدير المشروع. |
| FUX-004 | P0 | src/pages/ReadingsPage.tsx:546,549 | إدخال يدوي — دون ثقة OCR؛ وثّق سبب تعذر OCR وكيف تحققت من هوية العداد والقراءة. | OCR غير مفسر في سياق القارئ؛ وصف تقني بدل مهمة. | إدخال يدوي؛ اذكر سبب تعذر قراءة الصورة وكيف تحققت من العداد. |
| FUX-005 | P0 | src/pages/ReadingsPage.tsx:479 | تصدير JSON | صيغة تقنية غير واضحة للقارئ، والملف يصدر بيانات مختارة فقط لا الصورة (413–423). | حفظ نسخة من بيانات القراءة؛ اذكر أن النسخة لا تشمل الصورة. لا تسمها نسخة احتياطية كاملة. |
| FUX-006 | P0 | src/pages/ReportsPage.tsx:348,398 | مؤشرات IWA؛ الفارق أعلاه هو فجوة ميزان المياه (الإنتاج − الاستهلاك المسجل) للفترة، وليس تقديراً نهائياً لـ NRW. لا يُعرض NRW كنسبة إلا بعد اكتمال أساس القياس المطلوب. | اسم جهة/اختصار غير مفسر في aria-label والنص؛ يخلط المهمة مع المصطلح. | مؤشرات ميزان المياه؛ الفجوة ليست فاقداً نهائياً. يظهر الفاقد عند اكتمال القياسات اللازمة. أبق تعريف IWA في تفاصيل المراجع إذا لزم. |
| FUX-007 | P0 | src/pages/SettingsPage.tsx:208–209,238–239 | {log.action} (fallback); {log.table_name}; {log.operation}; {log.model \|\| '—'} | عرض قيم إدارية خام في الحوكمة؛ لا يثبت وجود قيمة إنجليزية بعينها في الإنتاج. | ترجمة رموز العمليات وأسماء الكيانات؛ إظهار اسم النموذج التقني فقط في تفاصيل التشخيص، وقيمة غير معروفة = غير محددة. |
| FUX-008 | P0 | src/pages/BillingPage.tsx:493,498; src/pages/CustomersPage.tsx:210; src/pages/ProjectsPage.tsx:188,205; src/pages/DashboardPage.tsx:350,385; src/lib/invoice-print.ts:62 | label={invoiceStatusLabels[inv.status]\|\|inv.status}; {t.customer_type==='residential'?'منزلي':t.customer_type}; meterStatusLabels[meter.status]\|\|meter.status; projectStatusLabels[p.status] \|\| p.status; faultStatusLabels[f.status] \|\| f.status; customerTypeLabels[customer.classification] ?? customer.classification | تسرب قيم enum عند غياب الترجمة، وفئة التعرفة غير المنزلية تعرض مباشرة. هذا مسار مشروط لا إثبات لوجود قيمة بعينها في البيانات. | استخدم قاموس التصنيفات والحالات المعتمد كاملاً مع غير محدد للقيم المجهولة؛ حافظ على الرموز داخلياً. |
| FUX-009 | P1 | src/pages/DashboardPage.tsx:226–229 | الإنتاج المقاس (P)؛ الاستهلاك المفوتر (C)؛ تغيّر الخزانات (ΔS)؛ فجوة الميزان المصححة (P - C - ΔS) | رموز معادلات في العناوين الرئيسية تزيد العبء؛ ليست خطأ حسابياً. | الإنتاج المقاس؛ الاستهلاك المفوتر؛ تغيّر مخزون الخزانات؛ فجوة ميزان المياه بعد التصحيح. انقل المعادلة إلى تعريف المؤشر. |
| FUX-010 | P1 | src/pages/InfrastructurePage.tsx:301; src/pages/SettingsPage.tsx:230; src/pages/ReportsPage.tsx:321–322,455,469; src/pages/SupervisoryReportsPage.tsx:106 | القدرة (kW)؛ المدة (ms)؛ PDF للفترة؛ PDF الصيانة؛ التقارير المتاحة (تصدير CSV)؛ طباعة / PDF | اختصارات وحدات وصيغ ملفات في إجراءات المستخدم، بعضها مفهوم لفني متخصص لكن ليس للجميع. | القدرة (كيلوواط)؛ المدة (مللي ثانية)؛ طباعة تقرير الفترة؛ طباعة تقرير الصيانة؛ تنزيل جدول البيانات (CSV)؛ طباعة التقرير. |

### Dimension 2

| ID | Priority | Path:line | Current exact excerpt(s) | Problem / scope | Proposed decision or replacement |
| --- | --- | --- | --- | --- | --- |
| FUX-011 | P0 | src/pages/ReadingsPage.tsx:102,181,290,369,398 | setQueueSyncError(error instanceof Error ? error.message : 'تعذرت قراءة الطابور أو بدء المزامنة.'); setPageError(err instanceof Error ? err.message : 'فشل تحميل بيانات القراءة'); setFormError(err instanceof Error ? err.message : 'تعذر تحليل صورة العداد'); setFormError(err instanceof Error ? err.message : 'تعذر تسجيل القراءة'); toast.error(err instanceof Error ? err.message : 'تعذر حفظ قرار المراجعة') | تمرير Error.message دون قاموس؛ يمكن إظهار رمز أو خطأ تقني. الشرط instanceof يجعل بعض أخطاء PostgREST تمر إلى البديل فقط، لا جميعها. | رسائل حسب مرحلة العملية: تعذر فتح القراءات. أعد المحاولة؛ تعذر تحليل الصورة. أعد التصوير؛ لم يُحفظ قرار المراجعة. أعد المحاولة. حدّد حفظ القراءة بناءً على حالة الطابور الفعلية. |
| FUX-012 | P0 | src/pages/ReadingsPage.tsx:360–365,468,476; src/lib/mirrorSync.ts:288–306 | التفاصيل: ${latest.lastError}؛ التفاصيل: ${detail}؛ تفاصيل الخطأ: {item.lastError}؛ {item.lastError \|\| 'رُفضت مزامنة القراءة.'} | خطأ خام محفوظ من errorMessage ثم يعرض في toast والقائمة، حتى عند فشل الشبكة. لا ادعاء لظهور SQL بعينه. | حُفظت القراءة والصورة على الهاتف. لم يكتمل الإرسال. لا تدخلها مجدداً. / القراءة تحتاج مراجعة. تواصل مع المدير. سجّل السبب التقني في التشخيص المقيد فقط. |
| FUX-013 | P0 | src/pages/BillingPage.tsx:150,385,402,460,477,501,507 | e instanceof Error?e.message:'فشل تحميل الفوترة'؛ e instanceof Error?e.message:'تعذر تسجيل التحصيل. ستبقى هوية العملية محفوظة لإعادة المحاولة الآمنة.'؛ e instanceof Error?e.message:'تعذر مراجعة التحصيل'؛ e instanceof Error?e.message:'تعذر حفظ التعرفة' | نص خطأ غير مترجم عند تحقق الشرط؛ حالة اعتماد التحصيل قد تكون غير محسومة. العرض عبر ErrorState/formError. | تعذر تحميل الفوترة. أعد المحاولة؛ عند غموض التحصيل: لا تسجل دفعة جديدة. تحقق من المحاولة السابقة. لا تقل لم تُسجل قبل إثبات الرفض. |
| FUX-014 | P0 | src/pages/CustomersPage.tsx:81,153,164,192,252 | err instanceof Error?err.message:'تعذر تحميل بيانات المشتركين والعدادات'؛ err instanceof Error ? err.message : 'فشل حفظ البيانات'؛ 'فشل تحديث الحالة: ' + updError.message | خطأ خام في التحميل والحفظ وتحديث الحالة؛ الأخير غير مشروط. | تعذر تحميل السجلات. أعد المحاولة؛ تعذر حفظ التغييرات. تحقق من السجل قبل إعادة الحفظ. |
| FUX-015 | P0 | src/pages/DashboardPage.tsx:134,194 | setError(err?.message \|\| 'حدث خطأ غير متوقع أثناء تحميل البيانات') | رسالة الخادم تنتقل إلى ErrorState دون تحويل. | تعذر تحميل لوحة القيادة. أعد المحاولة. |
| FUX-016 | P0 | src/pages/InfrastructurePage.tsx:83,207,255,449 | err instanceof Error?err.message:'تعذر تحميل البيانات'؛ err instanceof Error ? err.message : 'تعذر حفظ البيانات' | خطأ خام مشروط في التحميل والنموذج. | تعذر تحميل الأصول. أعد المحاولة؛ تعذر حفظ الأصل. تحقق من البيانات ثم أعد المحاولة. |
| FUX-017 | P0 | src/pages/ReportsPage.tsx:101,118,144 | setError(err instanceof Error ? err.message : 'فشل تحميل البيانات'); if (rpcError) setError(rpcError.message); | تمرير مباشر لخطأ تقرير الصيانة ثم ErrorState. | تعذر تحميل التقرير. تحقق من الفترة ثم أعد المحاولة. |
| FUX-018 | P0 | src/pages/ChangePasswordPage.tsx:64; src/pages/SettingsPage.tsx:63 | setError(updateError.message); setPwdError(updateError.message); | رسالة Auth الخام قد تعرض بالإنجليزية أثناء تغيير كلمة المرور. | تعذر تغيير كلمة المرور. تحقق من الشروط ثم أعد المحاولة. ترجمة الحالات المعروفة مع الحفاظ على عدم كشف الحسابات. |
| FUX-019 | P0 | src/pages/WaterProductionPage.tsx:265,279,469,511 | e instanceof Error ? e.message : 'تعذر تحليل صورة عداد الإنتاج.'؛ تعذر حفظ صورة عداد الإنتاج: ${result.error.message}؛ e instanceof Error ? e.message : 'تعذر حفظ دورة إنتاج المياه.'؛ e instanceof Error ? e.message : 'تعذر تسجيل عداد الإنتاج.' | خطأ Storage مركب في Error ثم يُعرض حرفياً؛ قد تظهر رموز خام. | تعذر رفع الصورة. تحقق من الاتصال وأعد المحاولة؛ عند غموض حفظ الدورة: تحقق من حالة الدورة قبل إعادة الإرسال. |
| FUX-020 | P0 | src/pages/UsersPage.tsx:105,109,166; src/pages/ProjectsPage.tsx:133,243 | throw rpcError؛ setError(e instanceof Error ? e.message : 'فشل تحديث المستخدم.'); setError(err instanceof Error ? err.message : 'حدث خطأ غير متوقع') | مسار عرض Error.message مشروط في إدارة المستخدم/المشروع؛ لا تدّعي أن كل فشل في الإنشاء خام (112–113 ترجمة). | تعذر تحديث المستخدم. تحقق من البيانات والصلاحية ثم أعد المحاولة؛ تعذر إكمال العملية. تحقق من حالة المشروع. |
| FUX-021 | P0 | src/lib/hooks.tsx:40,82,114–124 | setError(err.message); error: err?.message \|\| null; <p className="text-xs text-neutral-400 mb-4">{message}</p> | مكوّن عام يعرض النص الممرر كما هو؛ مسار مشترك مثبت مع الصفحات أعلاه. احتساب مستقل كسبب مشترك لا كعدد مرات ظهوره. | قصر ErrorState على رسالة عربية من طبقة تصنيف مشتركة؛ حفظ التفاصيل للمختصين. لا تحجب الأخطاء المترجمة المفيدة. |
| FUX-022 | P1 | src/pages/ReadingsPage.tsx:91,100 | تعذر قراءة طابور المزامنة المحلي. لم يتم اعتبار الطابور فارغاً؛ تحقق من التخزين المحلي قبل متابعة العمل.؛ تعذرت مزامنة ${result.failed} قراءة. احتفظ النظام بالقراءات المحلية؛ راجع تفاصيل الخطأ وأعد المحاولة بعد معالجة السبب. | الطابور وشرح قرار التنفيذ مصطلحات داخلية؛ الإشارة إلى سلامة البيانات ضرورية. | تعذر فتح القراءات المحفوظة. توقف مؤقتاً وتحقق من مساحة الهاتف. / لم تُرسل ${result.failed} قراءة. القراءات محفوظة؛ أعد المحاولة. |
| FUX-023 | P1 | src/pages/ReadingsPage.tsx:355,567 | تم تسجيل القراءة وحساب الفاتورة تلقائياً. الاعتماد المالي يكون عند التحصيل.؛ عند الحفظ: القراءة تُعتمد، وتُصدر الفاتورة آلياً، وتُرحّل المتأخرات، وتُحدّث بيانات المشترك والمؤشرات ضمن نفس المعاملة. | شرح المعاملة المالية غير ضروري في كل قراءة؛ النص الثاني قد يوحي بأن الحفظ المحلي اعتماد خادمي فوري. | نجاح الخادم: تم تسجيل القراءة. / حذف شرح المعاملة من النموذج، وإبقاء حالة حفظ محلي/إرسال صريحة. |
| FUX-024 | P1 | src/pages/ReadingsPage.tsx:468,556 | لم تُعتمد القراءة ولم تُحذف الصورة. لا تعاود إدخالها ولا تُعد إرسالها تلقائياً؛ يلزم التحقق من القراءة السابقة واتباع إجراء الاستثناء المعتمد.؛ الصورة محفوظة في النموذج وتعذر اعتماد القراءة الآلية. يمكن استخدام الإدخال اليدوي الاستثنائي إذا كنت مخولاً بذلك؛ يتحقق الخادم من الصلاحية قبل التسجيل، ويظل الدليل المصوّر مرتبطاً بالقراءة. | تحذير مهم لكن مطول؛ الشرط canException يعني أن إعادة شرح الصلاحية زائد. | القراءة والصورة محفوظتان. لا تدخلها مجدداً. اطلب مراجعة المدير. / تعذرت قراءة الصورة. أدخل القراءة يدوياً مع السبب أو أعد التصوير. لا تقل محفوظة على الهاتف قبل الحفظ. |
| FUX-025 | P1 | src/components/MeterCamera.tsx:81,452 | تعذر فتح الكاميرا. تأكد من صلاحيات الكاميرا واستخدام اتصال آمن (HTTPS).؛ تم التقاط صورة أصلية عالية الجودة. الصورة الأصلية محفوظة كما التقطت؛ أي نسخة معالجة لاحقاً هي نسخة عمل مشتقة فقط. | HTTPS وتفاصيل النسخة المشتقة غير لازمة؛ كلمة محفوظة في المعاينة قد تلتبس بالحفظ الدائم. | تعذر فتح الكاميرا. اسمح باستخدامها أو جرّب كاميرا الهاتف. / تم التقاط الصورة. راجعها قبل الحفظ. |
| FUX-026 | P1 | src/pages/MaintenancePage.tsx:678,690 | هذه الحقول تمثل حقائق ميدانية لا يستطيع النظام استنتاجها بأمان. الحسابات والتحقق من القيم السالبة يتمان داخل قاعدة البيانات.؛ OCR هو وسيلة استخراج؛ القيمة المؤكدة تبقى تحت مراجعة النظام ولا يصف اختلافها تلقائياً بأنه تلاعب. إذا اكتمل رفع دليل في محاولة سابقة، يمكن استعادته دون إعادة رفعه؛ ولا يُحذف الملف عند غموض نتيجة الحفظ. | تفاصيل قاعدة البيانات والاتهام بالتلاعب غير لازمة في النموذج؛ حفظ دليل المحاولة مهم. | أدخل مدة التوقف والأعمال المنفذة. / تحقق من القراءة المستخرجة. إذا تعذر الحفظ، تحقق من الدليل السابق قبل إعادة الرفع. |
| FUX-027 | P1 | src/pages/CopilotPage.tsx:73,94 | تعذر الوصول إلى مساعد ميزان الخادمي. لم يتم استخدام بديل يحسب المؤشرات محلياً حتى لا تظهر بيانات متعارضة مع مصادر الحقيقة التشغيلية.؛ تعذر إكمال التحليل بسبب خطأ في الاتصال. لم يتم استخدام بيانات بديلة أو احتساب مؤشرات محلياً. | شرح architecture/fallback بدل الخطوة التالية. | تعذر الوصول إلى مساعد ميزان. أعد المحاولة عند عودة الاتصال. لم تُنشأ إجابة من بيانات ناقصة. |
| FUX-028 | P1 | src/pages/BillingPage.tsx:175,185,258,266,349,502 | تعذر الوصول إلى سجل محاولة التحصيل المحفوظ؛ لن تُرسل عملية جديدة حفاظاً على سلامة السجلات المالية.؛ تعذر التحقق من محاولة التحصيل المحفوظة. أُوقفت إعادة الإرسال حفاظاً على سلامة السجل المالي.؛ تعذر حفظ هوية عملية التحصيل محلياً. لم تُرسل العملية؛ تحقق من إعدادات تخزين المتصفح ثم أعد المحاولة.؛ هوية هذه العملية محفوظة. أعد إرسال البيانات نفسها حتى لا ينشأ تحصيل مكرر؛ الحقول مقفلة حتى حسم المحاولة. | تكرار شرح idempotency؛ يجب حفظ تحذير منع التكرار وعدم ادعاء تسجيل مالي. | تعذر التحقق من الدفعة السابقة. لا تسجل دفعة جديدة؛ أعد المحاولة نفسها. / لم تُرسل الدفعة. تحقق من مساحة الهاتف ثم أعد المحاولة. |
| FUX-029 | P1 | src/pages/ReportsPage.tsx:398; src/lib/invoice-print.ts:59 | الفارق أعلاه هو فجوة ميزان المياه (الإنتاج − الاستهلاك المسجل) للفترة، وليس تقديراً نهائياً لـ NRW. لا يُعرض NRW كنسبة إلا بعد اكتمال أساس القياس المطلوب.؛ فاتورة سابقة لحفظ اللقطة التاريخية. تظهر الحقول المحفوظة في الفاتورة فقط، وتُترك الهوية وتفاصيل الشرائح غير الموثقة فارغة. | إشعار الجودة مهم ولا يحذف؛ مصطلح اللقطة التاريخية غير مألوف للمشترك. | الفجوة ليست فاقداً نهائياً؛ تظهر النسبة عند اكتمال القياسات. / هذه فاتورة قديمة؛ بعض التفاصيل غير متاحة. |

### Dimension 3

| ID | Priority | Path:line | Current exact excerpt(s) | Problem / scope | Proposed decision or replacement |
| --- | --- | --- | --- | --- | --- |
| FUX-030 | P0 | src/pages/SettingsPage.tsx:122–131,304–318 | ToggleRow label="المصادقة الثنائية (MFA)" enabled={false}; انتهاء الجلسة التلقائي؛ تقييد الوصول بعنوان IP؛ استخراج القراءة بالذكاء الاصطناعي؛ كشف الشذوذ التلقائي؛ const [on, setOn] = useState(enabled); onClick={() => setOn(!on)} | خمسة مفاتيح تتغير في الواجهة فقط دون حفظ إعداد أو استدعاء خدمة داخل ToggleRow. تبدو إعدادات حقيقية؛ لا يثبت عدم وجود أمان فعلي في مسارات أخرى. | إزالة المفاتيح غير الموصولة نهائياً قبل التسليم. أبق AccountMfa الحقيقي في تبويب الأمان؛ لا تحول الحالة الثابتة إلى ادعاء تحقق. |
| FUX-031 | P0 | src/pages/SettingsPage.tsx:277–292 | تعمل بشكل طبيعي؛ تعمل بشكل طبيعي؛ مفعّل - عزل كامل للمشاريع | عبارات ثابتة تحت تبويب system للحوكمة، لا تعتمد على نتيجة probe. نجاح عرضها ليس صحة تشغيلية. | إزالة بطاقات الصحة الثابتة؛ أو عرض لم يُفحص إذا كانت لوحة مراقبة حقيقية ستُنفذ لاحقاً. |
| FUX-032 | P1 | src/pages/SettingsPage.tsx:93,98,119–140; src/lib/page-access.ts:9,12–14; src/components/Layout.tsx:45 | إعدادات الحساب؛ (isCentral ? tabs : tabs.slice(0, 2)); إعدادات الأمان؛ إعدادات الذكاء الاصطناعي؛ معلومات النظام؛ onNavigate('settings') | القارئ والمحصل يصلان لإعدادات عامة تقنية لا تخص المهمة؛ العمليات تخفي إعدادات من الشريط الجانبي لكن تبقى في قائمة الحساب. إعداد الأمان الفعلي ضرورة وليس تشتيتاً. | قصر حساب الميدان على الاسم والدور وتغيير كلمة المرور والتحقق بخطوتين وتسجيل الخروج. أبق الإدارة المتخصصة في نطاقها. |
| FUX-033 | P1 | src/pages/DashboardPage.tsx:225–247 | ميزان المياه التشغيلي؛ الأداء المالي؛ grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4 | أربع بطاقات قبل مخططين وقبل بنية تحتية؛ تكرار نفس مقاييس الميزان في العناوين والمخطط. تقييم هيكلي لا قياس بصري. | ضع حالة المشروع والأعمال التي تحتاج قراراً أولاً؛ اجمع تعريفات المؤشر والمخطط خلف تفاصيل قابلة للتوسيع. لا تحذف مقاييس التقارير الرسمية. |
| FUX-034 | P1 | src/pages/ReportsPage.tsx:317–322,348,455,469 | تطبيق الفترة؛ PDF للفترة؛ PDF الصيانة؛ مؤشرات IWA؛ التقارير المتاحة (تصدير CSV) | مسارات تصدير متعددة وفترة وأقسام تحليلية في شاشة واحدة؛ تكرار أزرار التصدير قد يعوق التركيز في الهاتف. | إجراء رئيسي واحد لعرض الفترة، وقائمة طباعة/تنزيل واضحة بعد اختيار التقرير. حافظ على الصيغ والتفاصيل. |
| FUX-035 | P1 | src/pages/CostsPage.tsx:2–3; src/lib/page-access.ts:8–9; src/App.tsx:83 | useState('5000'); useState('0.036'); useState('45'); حاسبة تشغيلية لتقدير تكلفة الخدمة واستدامتها.؛ تكلفة الاستضافة؛ الإيراد؛ الفائض؛ ${value} | حاسبة افتراضية من قيم ثابتة، قابلة للوصول برمجياً ضمن allowlist، لا تثبت ظهور رابطها أو أنها Demo فعلية. فصل تكاليف المنصة عن العميل في Ref L215. | ضعها في نطاق التخطيط المالي المخول فقط، أو احجبها عن العميل إن لم تُعتمد. وضّح تقدير افتراضي والعملة والفترة. |

### Dimension 4

| ID | Priority | Path:line | Current exact excerpt(s) | Problem / scope | Proposed decision or replacement |
| --- | --- | --- | --- | --- | --- |
| FUX-036 | P1 | src/pages/ReadingsPage.tsx:457,462–469 | حالة الاتصال؛ value={online ? 'متصل' : 'محلي'}؛ غير مكتملة: {formatNumber(unresolvedQueue.length)}؛ تُعرض أول 5 قراءات | محلي ليس حالة اتصال؛ اتصال الشبكة لا يعني نجاح المزامنة، والقائمة المختصرة لا تظهر كل عناصر الانتظار في هذا القسم. | غير متصل / متصل بالإنترنت؛ حالة مستقلة محفوظ على الهاتف / بانتظار الإرسال / تم الإرسال / يحتاج مراجعة؛ إظهار جميع القراءات عبر توسيع القائمة. |
| FUX-037 | P1 | src/pages/ReadingsPage.tsx:556,561; src/pages/WaterProductionPage.tsx:603,619; src/components/MeterCamera.tsx:370–388 | canException && ((ocrFailed && capturedPhoto && !manualEntry) \|\| (ocrMismatch && capturedPhoto)); الانتقال إلى الإدخال اليدوي الاستثنائي؛ disabled={saving \|\| ocrProcessing \|\| !photo \|\| !reading.trim() \|\| ocrValue === null \|\| mismatch}; كاميرا النظام | بديل الكاميرا موجود؛ الإدخال اليدوي الاستثنائي متاح بنقرة بعد صورة وفشل/عدم تطابق وللمخول فقط، لا عند انعدام الصورة ولا في إنتاج المياه بهذه الشروط. | أعد التصوير / كاميرا الهاتف؛ اختصار زر الإدخال اليدوي للمخول مع سبب وصورة. لا تضف تجاوزاً للهوية أو OCR؛ يلزم قرار منتج لمسار استثناء الإنتاج. |
| FUX-038 | P1 | src/pages/WaterProductionPage.tsx:316–322,451–473,600,616 | let serverWriteConfirmed = false; imagePath = await uploadEvidence(projectId, meterSnapshot.id, photoSnapshot.file); القراءة جاهزة للحفظ | المسار يبدأ رفعاً للشبكة في submit، وعند الإخفاق يعرض خطأ دون حالة حفظ محلي مثبتة في هذا المسار. لا يثبت فقد الصورة عند الانقطاع؛ إعادة تحميل غير مختبرة. | قبل الحفظ: الصورة جاهزة، لم تُرسل بعد. إذا فشل الاتصال: تحقق من نتيجة الحفظ قبل تكرار العملية؛ إن تقرر الحفظ المحلي فاثبته باختبار استعادة. |
| FUX-039 | P1 | src/pages/ReadingsPage.tsx:358,413–435,479–480 | توقفت مزامنة القراءة. يمكنك تصديرها أو حذفها من قسم القراءات المرفوضة.؛ هل تريد حذف هذه القراءة وصورتها من هذا الجهاز؟؛ JSON.stringify({ meterNumber, current, readingDate, readingSource }, null, 2) | اقتراح الحذف بعد الرفض في الرسالة الأولى؛ التصدير لا يشمل الصورة. التأكيد موجود لكن يحتاج إبراز ديمومة الحذف. | القراءة تحتاج مراجعة. احتفظ بالصورة حتى يراجعها المدير. / تأكيد الحذف: سيُحذف سجل القراءة وصورتها من هذا الهاتف؛ النسخة المصدرة لا تشمل الصورة. |
| FUX-040 | P1 | src/pages/SettingsPage.tsx:59–79; src/pages/MaintenancePage.tsx:451–466,679 | setPwdLoading(true); setPwdError(updateError.message); return; setPwdLoading(false); onClick={recordExecution} | فروع return في تغيير كلمة المرور تتجاوز إعادة loading إلى false؛ زر تنفيذ الصيانة لا يحمل disabled في JSX ولا saving في جسم المسار المعروض. عدم تكرار فعلي للمعاملة غير مختبر. | استخدم finally لتحرير حالة التحميل؛ زر تنفيذ واحد مع جارٍ الحفظ ومنع إعادة الإرسال. يلزم اختبار شبكة بطيئة ورفض الخادم. |

### Dimension 5

| ID | Priority | Path:line | Current exact excerpt(s) | Problem / scope | Proposed decision or replacement |
| --- | --- | --- | --- | --- | --- |
| FUX-041 | P1 | src/components/ui/Modal.tsx:13–20,32–45 | document.body.style.overflow = 'hidden'; <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-fade-in">؛ aria-label="إغلاق" | المكوّن المشترك لا يصرح role=dialog/aria-modal/aria-labelledby ولا ينفذ إدارة التركيز أو Escape في جسمه. WCAG 4.1.2/2.4.3؛ اختبار لوحة المفاتيح مطلوب. | دلالة حوار واسم مرتبط، تركيز أولي وحصره ثم إعادته، إغلاق Escape حسب سياق حفظ البيانات. |
| FUX-042 | P1 | src/components/Layout.tsx:28; src/pages/LoginPage.tsx:73; src/pages/ResetPasswordPage.tsx:62,69 | <X size={20}/>؛ <Menu size={22}/>؛ <EyeOff size={20} /> : <Eye size={20} /> | أيقونات أزرار بلا padding أو min-size صريح في المواضع المحددة؛ مرشح حجم لمس دون 24 CSS px، قد تنطبق استثناءات التباعد. لا قياس DOM. | منطقة لمس 44×44 CSS px ميدانية؛ تحقق من الحد الأدنى 24×24 واستثناءات التباعد. |
| FUX-043 | P1 | src/components/MeterCamera.tsx:361–378,429–441,455–462 | className="gap-2 bg-primary text-primary-foreground"؛ className="gap-2"؛ className="gap-2 bg-emerald-600 hover:bg-emerald-700 text-white"؛ className="gap-2 text-destructive border-destructive hover:bg-destructive/10" | الأزرار الحرجة لا تستخدم btn-primary/secondary ولا min-height/padding صريحاً؛ قياس الحجم والتباين الفعلي غير متاح. | استخدام نمط زر ميداني موحد 44×44 على الأقل، وفصل الالتقاط والإلغاء بمسافة مناسبة. |
| FUX-044 | P1 | src/lib/hooks.tsx:103–109,114–124; src/pages/ReadingsPage.tsx:551 | <div className="flex items-center justify-center py-16">؛ <p className="text-sm text-neutral-500">{label}</p>؛ <p className="text-xs text-neutral-400 mb-4">{message}</p>؛ {formError && <div className="p-3 rounded-lg bg-error-50 text-error-700 text-sm flex gap-2"> | LoadingSpinner/ErrorState وموضع formError دون role=status/alert أو aria-live صريح؛ WCAG 4.1.3. لا حكم على الإعلان الفعلي دون قارئ شاشة. | status للتحميل/حفظ غير عاجل؛ alert للأخطاء المناسبة، وربط الحقل بالرسالة؛ لا تكرر الإعلان. |
| FUX-045 | P1 | src/pages/OnboardingPage.tsx:82–86; src/pages/MaintenancePage.tsx:673–676; src/pages/UsersPage.tsx:247–248 | <label className="label-field">البريد الإلكتروني</label><input type="email"؛ <label className="label-field">مدة التوقف الفعلية (ساعات)</label><input؛ <label className="label-field">الاسم الكامل *</label><input | تسميات شقيقة بلا htmlFor/id أو aria-label في الحقول المذكورة؛ WCAG 1.3.1/3.3.2/4.1.2. | ربط كل label بحقل ID فريد؛ اختبار الاسم المنطوق على TalkBack. لا تستبدل التسمية الثابتة بـ placeholder. |
| FUX-046 | P1 | src/components/ui/StatCard.tsx:29; src/components/MeterCamera.tsx:411,416; src/lib/hooks.tsx:122 | text-xs text-neutral-400؛ text-[11px] text-white/95؛ text-[10px] text-white/90؛ text-xs text-neutral-400 | خط صغير ومعلومات ثانوية ذات وزن بصري منخفض، خاصة في الكاميرا والأخطاء. لا نسبة تباين مثبتة من هذه الأصناف دون computed styles. | رفع النص المهم إلى 14–16 CSS px كمستهدف ميداني، وقياس تباين 4.5:1 للنص العادي وفق 1.4.3، واختبار الشمس الفعلية. |
| FUX-047 | P2 | src/index.css:5–7,41–49 | -webkit-tap-highlight-color: transparent; transition: all 0.2s ease; :focus-visible { outline: 2px solid #0ea5e9; outline-offset: 2px; } | حذف تأشير اللمس العام مع انتقالات عامة؛ يوجد تركيز مرئي جيد، لكن لا يثبت التباين/عدم حجبه أو ملاءمة الحركة. | تغذية راجعة للمس واضحة، احترام prefers-reduced-motion والتحقق من التركيز؛ حافظ على focus-visible. |
| FUX-048 | P2 | index.html:9,11 | https://bolt.new/static/og_default.png | صورة مشاركة اجتماعية افتراضية من مزود بناء، ليست عنصراً مرئياً داخل التطبيق. خارج P0 UI. | استبدالها بأصل ميزان معتمد عند نشر الهوية؛ تحقق من معاينة الرابط. |

## 4. Positive controls and field assessment (not counted as findings)

| Path:line | Exact source excerpt | Verified structural control and limit |
| --- | --- | --- |
| index.html:2,6 | <html lang="ar" dir="rtl">; width=device-width, initial-scale=1.0 | Document Arabic/RTL and viewport. Actual bidi behavior with mixed identifiers needs test. |
| src/index.css:9–10,35–39,47–49,60–73 | font-family: 'Cairo Variable', sans-serif; direction: ltr; text-align: right; outline: 2px solid #0ea5e9; px-4 py-2.5 | Cairo font, numeric alignment, focus style, common button/input padding. No measured size/contrast. |
| src/lib/page-access.ts:7–14; src/App.tsx:68–91 | platform_admin: ['projects','settings']; meter_reader: ['readings','settings']; collection_officer: ['billing','settings']; operations_maintenance: ['dashboard','infrastructure','maintenance','settings']; if(allowedPages.includes(p as PageId)) | Role-specific page allowlist, default and navigation guard; not proof of database authorization. |
| src/App.tsx:69,74,81 | profile.role === 'meter_reader' ? 'readings' : profile.role === 'collection_officer' ? 'billing' : profile.role === 'operations_maintenance' ? 'infrastructure' : 'dashboard'; isOperationsDashboard(profile.role) ? <OperationsDashboard/> : <DashboardPage/>; profile.role === 'central_governance' ? <SupervisoryReportsPage/> : <ReportsPage/> | Default role task, operations dashboard separated, central scoped reports component. Actual visible role paths require browser verification. |
| src/components/Layout.tsx:8,28–36 | allowedPages.includes(i.id); aria-current={activePage===i.id?'page':undefined}; aria-expanded={notifOpen}; role="status"; role="alert" | Filtered navigation, current page state, notification loading/failure semantics. |
| src/pages/MaintenancePage.tsx:46–52,58–59 | if (/FORBIDDEN\|ACCESS_DENIED\|permission denied/i.test(message)) return 'ليست لديك صلاحية تنفيذ هذا الإجراء.'; if (/AUTH_REQUIRED/i.test(message)) return 'انتهت جلسة الدخول. سجّل الدخول مجددًا.'; canManageWorkOrders = profile?.role === 'project_manager'; canCaptureEvidence = profile?.role === 'operations_maintenance' | Mapped technical errors (fallback for non-Arabic) and duty-specific UI gates. Preserve; not proof every translated Arabic message safe. |
| src/pages/ReadingsPage.tsx:319–339,346–355,561–562 | const queued = await addPendingReading({; capturedPhoto.file, user.id); تم حفظ القراءة والصورة محلياً. ستتم المزامنة تلقائياً عند عودة الاتصال.; latest?.status === 'synced'; disabled={saving \|\| ocrProcessing \|\| alreadyReadToday | Await durable local queue before network, distinct local versus synced message, disable duplicate clicks at source. Runtime persistence under reload/kill/quota not verified. |
| src/lib/mirrorOfflineDb.ts:14,31–37,44; src/lib/mirrorSync.ts:283–306 | if (!idbAvailable()) return Promise.reject(new Error("IndexedDB غير متاح")); transaction.onerror=()=>reject(transaction.error??new Error("فشلت معاملة التخزين المحلي")); lifecycle: rejected ? "rejected_durable" : "pending" | Critical storage failure propagates, queue preserves durable rejected status. Test on Android needed; not loss-free guarantee. |
| src/components/MeterCamera.tsx:370–388,399,432–449 | كاميرا النظام; capture="environment"; aria-label="معاينة كاميرا عداد المياه"; disabled={disabled \|\| isCapturing \|\| !isStreamReady \|\| !!previewUrl}; alt="معاينة صورة العداد" | Native camera fallback, image preview labels and busy guard. |
| src/lib/meter-image-quality.ts:84–88 | الصورة مظلمة جداً لقراءة موثوقة. حسّن الإضاءة وأعد التصوير.; الصورة غير واضحة بما يكفي لإثبات الأرقام. ثبّت الهاتف وقرّب العداد ثم أعد التصوير. | Actionable Arabic image quality instructions, retain. |
| src/pages/BillingPage.tsx:357–386,503 | p_client_payment_id:clientPaymentId; تم تسجيل التحصيل بانتظار اعتماد المدير.; disabled={saving}; جاري الحفظ... | Idempotency identifier, distinct pending approval, busy guard. No claim end-to-end replay proven this round. |
| src/pages/LoginPage.tsx:23,26,67,72–73; src/components/AccountMfa.tsx:44,50,58 | تعذر إكمال تسجيل الدخول. يرجى المحاولة مرة أخرى.; disabled={loading \|\| resetLoading}; aria-label={showPassword ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور'}; تعذر التحقق من الرمز. جرّب رمزاً جديداً من تطبيق المصادقة.; role="alert" | Generic Arabic sign-in error, loading guard, named password action and actual MFA component. |
| src/pages/ReportsPage.tsx:318–320,368,379; src/components/DashboardMetricChart.tsx:13,20 | aria-label="بداية الفترة"; aria-invalid={!validPeriod}; role="alert"; role="progressbar"; aria-pressed={selected===index}; aria-live="polite" | Accessible names, validation, chart selectable items and status update. Actual screen-reader behavior/appropriate progress semantics not verified. |

### Role focus — structural matrix

| Role | Default route | Allowed source pages | Assessment |
| --- | --- | --- | --- |
| project_manager | dashboard | dashboard,infrastructure,customers,readings,billing,maintenance,reports,loss-analysis,costs,copilot,users,settings | Broad management remit; simplify dashboard/report hierarchy; cost calculator separate approval. |
| meter_reader | readings | readings,settings | Focused primary task; technical queue/error text and generic settings clutter. |
| collection_officer | billing | billing,settings | Focused entry; retain payment reconciliation and approval semantics. Raw errors/settings cleanup. |
| operations_maintenance | infrastructure | dashboard,infrastructure,maintenance,settings | OperationsDashboard selected. Layout:8 hides settings in sidebar, Layout:45 account menu still links settings. Maintenance:58–59 differentiates manager and operator. |
| central_governance | projects | dashboard,projects,reports,loss-analysis,costs,users,copilot,settings | SupervisoryReportsPage for reports. Administrative logs/status require plain labels and verified status. |
| platform_admin (supplementary) | projects | projects,settings | Technical role, no operational pages in allowlist. Not a fifth operational role. |

Evidence: src/lib/page-access.ts:6–18, src/App.tsx:68–93, src/components/Layout.tsx:8,28,45. Allowlist is not a count of actual visible sidebar items; source navigation filtering and actual rendered route access are separate. No authenticated browser interaction executed.

### Conditional/historical items (not counted as current-role findings)

- src/pages/DashboardPage.tsx:393–405: profile?.role === 'tenant_manager' guards literal **Intelligence Engine**, **OCR → Anomaly Detection → Analytics → AI Assistant → Decision Support**, **قراءات OCR**, **OCR منخفض الثقة**. Transitional role still defined at src/lib/page-access.ts:10 and AuthContext.tsx:8 (دور انتقالي); not one of the four current D-012 roles. Remove historical block if owner confirms retirement, otherwise localize to مؤشرات جودة القراءات and explain. No evidence that a current production user sees it. Treat as P0 if exposed; excluded from totals pending reachability.
- src/pages/FaultsOutagesPage.tsx:40,72: setError(f.error.message); setError(i.error.message); e instanceof Error?e.message:'تعذر تسجيل العطل'. Component fetched, not a case in App.tsx:72–88; no proof of active route. If reachable via another component, sanitize; not counted as an active route leak.
- src/lib/mirrorMeterManual.ts:3 and mirrorMeterVision.ts:9–10 contain error strings with mrx_capture_meter_reading, meter.exception, MIZAN/MRX, server-function, Vite. These are internal thrown exceptions; runtime UI reachability not established. No P0 count as direct visible copy. Trace imports before removal.
- src/lib/invoice-print.ts:51 '(Water Consumption Invoice)'; src/lib/maintenance-print.ts:19 '(Maintenance Work Order)', 27 'تشخيص العطل ونطاق العمل والسلامة (HSE)'. Official print templates explicitly bilingual with lang=en/dir=ltr for English title. Do not delete formal bilingual output or safety checklist without owner decision; explain HSE as السلامة والصحة المهنية والبيئة if applicable. Excluded from current UI cleanup counts pending document approval.
- src/pages/ProjectsPage.tsx:254,270,274 examples 'Al-Khalid Water Project', 'USD', 'UNICEF'; src/pages/InfrastructurePage.tsx:426–427 'Grundfos', 'SP30-10'; src/pages/LoginPage.tsx:67 'name@example.com'. Explicit data field examples/brand/model/currency, not default translation defects. Preserve codes and use bidi isolation; do not translate identifiers.
- src/lib/geolocation.ts:10,26–30 Arabic GPS context and remedies are useful; src/lib/evidenceValidation.ts:6 JPEG/PNG/WebP are actual file formats. Avoid deleting useful restrictions. No claim all technical strings are user-facing.
- No literal Demo/Debug/Test button was confirmed in the reviewed active render paths. The five local-only settings toggles and fixed health cards are demonstrably misleading UI regardless of label; this is not proof of overall production health/security. index.html:9,11 default Bolt social metadata is outside normal app view.

## 5. Error-message acceptance rule and release plan

**Proposed only — no code change.** Error layer: map known codes to plain Arabic, generic safe fallback for unknowns, preserve technical evidence in restricted logs, never echo raw error to user. Distinguish: (a) not saved (verified), (b) saved locally, (c) server result unknown, (d) server confirmed, (e) rejected needing review. On payment/reading uncertainty do not invite new duplicate capture, and do not assert no data loss unless state proves it. No weakening role/RPC/evidence/financial protections. 

| Priority/package | Acceptance / verification | Authorization |
| --- | --- | --- |
| P0 localization/error boundaries | Inject known/unknown SQL/Auth/Storage/network error fixtures in isolated environment; verify Arabic text and no raw symbols on each listed surface; payment ambiguity and local queue preserved; translate all enum fallbacks; test all current role screens. | Separate owner-approved code/test change package |
| P0 settings truthfulness | Remove nonfunctional switches and fixed success status; keep real AccountMfa; test all roles and central admin; no changes to actual security config without approval. | Owner approval for scope; separate deployment |
| P1 field UX | On low-end Android test camera denied, OCR fail, mismatch, authorized vs unauthorized manual fallback, local save, airplane mode/reload/reconnect, quota failure, duplicate tap, rejection export/deletion, payment retry; record persisted data and exact visible text. | Owner/authorized field tester and isolated writes as separately approved |
| P1/P2 accessibility | Measure computed 24×24 or spacing exception and 44×44 field target; contrast 4.5:1 normal/3:1 large and non-text where applicable; keyboard, TalkBack labels/focus/dialog/status, RTL mixed identifiers, 320 CSS px/reflow, 200% text, sunlight and low-memory/slow-network performance. | Separate authenticated browser/device tests; no production write in this audit |
| Release gate | Owner reviews changes, regression (build/unit/E2E, role permissions, offline recovery), verified release version and field UAT. Preserve open G8 items from prior conformance report. No certification/overall delivery acceptance here. | Independent merge/deploy/acceptance approvals |

## 6. Coverage manifest

All 97 source-scope files were retrieved and matched pinned tree blob SHA in the audit batches. Manifest below is a reproducibility reference, not claim of exhaustive semantic review of every line or runtime reachability. No test fixtures counted as user-facing. 

| Path | Blob SHA | Bytes |
| --- | --- | --- |
| index.html | bce444020058e51389325ac756caf0d2abc25d3b | 689 |
| public/mizan-offline.js | 9b72f8b98a075b43c694a9f619dd4e897fc96463 | 3875 |
| src/App.tsx | 16ae8dad30292181774b57f1c350ed71195dbe64 | 5398 |
| src/components/AccountMfa.tsx | 438d1ab58d9014a3e8588efe8623da511971fdca | 2925 |
| src/components/DashboardMetricChart.tsx | 46498986ef13d7a997e409ebe751cd55771b0660 | 1311 |
| src/components/Layout.tsx | 13402dc93049e15eeda82d71334426527845d15a | 8466 |
| src/components/MeterCamera.tsx | 159ea767b48409d66880ce3469ac455d32551a04 | 19244 |
| src/components/MizanAiIcon.tsx | 52564d7722a3fbe8a50c10c06f6eb19293bfc997 | 1538 |
| src/components/PeriodClosure.tsx | 9038412b7c8f0d104a0921e97a9bb01f4e024d6b | 9728 |
| src/components/ui/Badge.tsx | dc765d62e2e442c54f02f50dd365645da6834926 | 258 |
| src/components/ui/ConfirmDialog.tsx | 6d14350efb97f1c2c01a7a936004d775631420bb | 849 |
| src/components/ui/EmptyState.tsx | c8c89fc839baa20e1416d2870829c6dd31fd47c1 | 819 |
| src/components/ui/Modal.tsx | 222d0a82d46b325b533bd6127ac3e544e3b8fa8a | 1585 |
| src/components/ui/StatCard.tsx | c23262cc066cbe228df114c9c67363f42d782d6d | 1414 |
| src/config/nav.ts | bc7abd4895f6759fb540b6bc7707ae6819716ce4 | 1042 |
| src/context/AuthContext.tsx | c772083a269cca6a2b6f1baa6f7775d7b69d0a27 | 7780 |
| src/context/ProjectContext.tsx | d6ca6890bd5d79177b513e419b080ba5e7edf2d7 | 4390 |
| src/index.css | b1d4264c731b5c70343e2587bc58ccfe73709db6 | 2235 |
| src/lib/billing-rows.test.ts | df7163ca766901c294f7bbf49e995d2fc7e57e80 | 2268 |
| src/lib/billing-rows.ts | 3983ed218c930a00f509ad9af758f3d7c6d7db67 | 1781 |
| src/lib/copilot-authoritative-data.test.ts | e5d9edb04a2aabca1a9edd9d2196103ac71fd0e0 | 1318 |
| src/lib/copilot-numeric-verification.test.ts | 3a0c72defea7965276ebcdbb5a7414df0746d9af | 2000 |
| src/lib/copilot-source-attribution.test.ts | 7c2f39e02a1da5c343240d60670c8ae7a7373dd9 | 2314 |
| src/lib/copilot-source-attribution.ts | e5686c1982c0002ca531131c413041f3ebfdbd72 | 2489 |
| src/lib/evidenceValidation.ts | 803263e37b43cc1dfe5bfed61da0b235f0a17299 | 744 |
| src/lib/geolocation.ts | 05a199b087fd9b0e2515743787315cba7cb34a8f | 1842 |
| src/lib/hooks.tsx | 8d44654c41fb1a38272fe0e2e5d738d3b4d752c0 | 4484 |
| src/lib/interruption-evidence-lifecycle.test.ts | b2837f43cffe89501d0dd242d2acb0e97e2d6b74 | 8927 |
| src/lib/interruption-evidence-lifecycle.ts | f571c20235083b6c426df24a00076222cf45b845 | 1850 |
| src/lib/interruption-evidence-upload.ts | 0a70c1387a8f9f40fe28a8cdee46fc9d1a72f3c7 | 1971 |
| src/lib/invoice-print.test.ts | ef661b99811b4d5bb9c450ed285c1c654b0aeb5e | 2202 |
| src/lib/invoice-print.ts | 9a1b046bf4de4deefbe352c1b2e40b8320e4f407 | 6646 |
| src/lib/maintenance-print.test.ts | ae421800d91d68dfc89e9e7cd8cf632d110aa32f | 1087 |
| src/lib/maintenance-print.ts | d82e5d35c4c0e1612cb941999210c85725cb1fbb | 3486 |
| src/lib/meter-image-quality.ts | 1a2a434cafb608f8f86450bb34d9e25c2fcd06f2 | 4166 |
| src/lib/meter-ocr-queue.test.ts | e88737e81da3700560dcb54a7241e71a9e071ae2 | 1210 |
| src/lib/meter-ocr-queue.ts | 01d971a29af0e66d8021cc8dc8ca4f34c2b72900 | 955 |
| src/lib/meter-ocr.test.ts | ec427c0e0eac017c761bd08d59e1e72adf9c3cf8 | 2540 |
| src/lib/meter-ocr.ts | 65d24123c703f78c47320efbe7d839f069d7da81 | 15471 |
| src/lib/meter-reading-attempts.ts | 7c5dfea6c7a4f7b5257c81b3464fe3cb2ebe2be6 | 2676 |
| src/lib/meter-reading-deadline.test.ts | 80865c6f2ab23a406ad71dfb60da996326a0cc12 | 805 |
| src/lib/meter-reading-deadline.ts | 3eed44be68306cf796bc8c0917bdea4afb3c3fe3 | 1296 |
| src/lib/meter-reading-lifecycle.test.ts | ade3589cb71a84bb146a3d99995901e39f1ca8dd | 23187 |
| src/lib/meter-reading-lifecycle.ts | 78fa616dc43fd3480516d063f3871e6e599d172f | 1490 |
| src/lib/meter-reading-profile.test.ts | c207c93081b70eceafceb300905961a8fb23d242 | 1548 |
| src/lib/meter-reading-profile.ts | d82a03a2f4f16b73a4265d43c3df78a62a75e5a4 | 2692 |
| src/lib/meterDisplay.ts | 9818ab36b51024b24e73a0d2d8b7b15d3a75d550 | 1832 |
| src/lib/mirrorMeterManual.ts | 236ca6d270706571661611a0b8c7716a6babfa92 | 491 |
| src/lib/mirrorMeterVision.ts | 64e5738ff30856d7360a0875edbaf5d431487101 | 1714 |
| src/lib/mirrorOfflineDb.ts | 4d261c8056a897f4cb7eb47d18a8bc169fd50090 | 10255 |
| src/lib/mirrorSync.ts | 6926211662e670c297209a1b31801ee48bafab7e | 14812 |
| src/lib/mrxOfflineQueue.ts | 8f9c66f729c1e9c7a0c73a610eb4975a81bb6c3c | 19130 |
| src/lib/page-access.test.ts | a50c72d59c6f34fd7f7b592d25241228cc997277 | 935 |
| src/lib/page-access.ts | 677481ac78764b70025923586c2ad57096edcaeb | 1493 |
| src/lib/payment-idempotency.test.ts | 59271cc9a883a0d9d55c8a87ce0a060cd0e25162 | 3221 |
| src/lib/payment-idempotency.ts | 4987685216f12617c19a714f8b9af62d2496de01 | 2411 |
| src/lib/reading-governance.test.ts | dc96bb45e2f6fc41acd4f75c673282dfd7592426 | 1738 |
| src/lib/reading-governance.ts | e9a71e276098a3ddfea3dbf6c0a8973f27f5e00e | 1825 |
| src/lib/realtime-subscription.test.ts | 9b7c72d8fd20dd2dae8832a2b827ca2c7c189d5a | 1153 |
| src/lib/realtime-subscription.ts | eb2240bdec53126ac614c6127d780e4432f89bb5 | 2050 |
| src/lib/registerOffline.ts | 3db9a54dc261546703b697bad649d75711a1e906 | 226 |
| src/lib/report-utils.test.ts | 04ff80f3401394d983b2de6ef35f33b028e68d0f | 3059 |
| src/lib/report-utils.ts | 9b918ee31f652550323fb97ad95ad45483468147 | 2660 |
| src/lib/supabase.ts | 5d73839a3d67a74356ee37cd49f4b60584ed927e | 347 |
| src/lib/supervisory-reports.ts | 94b6983532fe9f366aa9eb8b9fbf3bd26d71dbb4 | 2097 |
| src/lib/taiz-districts.ts | 04d9e3de6083f2e48c4d3c8c768f1ddf8ae6b393 | 1643 |
| src/lib/utils-format.test.ts | 6d3f8d2d176dff2fe7b978a4369c3337e3e2faed | 696 |
| src/lib/utils.ts | afcf83e8886a572240e30474e2e6f5f851dae76e | 6009 |
| src/lib/water-balance-context.test.ts | 3a1ce4985cd5bb29224ada7a8568222f1c430b42 | 2716 |
| src/lib/water-production-reconcile.test.ts | 659fe43c7020e76de235c7ee06321aecf0f5cbd5 | 3210 |
| src/lib/water-production-reconcile.ts | 1a41f4b7157c31ea364516e5bdd160c3800f507f | 1600 |
| src/main.tsx | 147837e16069e83c68418f1c9f083e1d2e48e757 | 362 |
| src/pages/AncillaryAssets.tsx | e55ae0b3b4b2c2a408e36ac68d902cee5ce50fa5 | 7078 |
| src/pages/BillingPage.tsx | 1b7b1109f3feff4507ddedac0599340200dbf69e | 38883 |
| src/pages/ChangePasswordPage.tsx | 4a6d50fa74a0cb8f3da1fc06c5a9fb5296f806ab | 8377 |
| src/pages/CopilotPage.tsx | 1e7bb69996fb4aa2eb84b94e585221652f651b12 | 9171 |
| src/pages/CostsPage.tsx | 48e282cb1718a1d8094d3a7779ad6cc52916362c | 1814 |
| src/pages/CustomersPage.tsx | d721cf9c41fb6de63688845055895f6acdb7c3fc | 20653 |
| src/pages/DashboardPage.tsx | bda817521b8206cbe162072e79130c6947ad53a5 | 24781 |
| src/pages/FaultsOutagesPage.tsx | d6d4bc482894c14f79008e5f86f47a91e5bedb5b | 11107 |
| src/pages/InfrastructurePage.tsx | 9c9c4b0fb0e1fe9a616122c845beb1566d534ef0 | 30141 |
| src/pages/LoginPage.tsx | d4242b4971c31abdd8b0903f78e6102c4a484461 | 6467 |
| src/pages/LossAnalysisPage.tsx | 200770d2b6ff90ca429c0104cace63534dfd05eb | 7059 |
| src/pages/MaintenancePage.tsx | 0a5dc8d7368c9be04ea4d409559e44407b901c3c | 55143 |
| src/pages/OnboardingPage.tsx | 2be24281c8c1eab02c502d73f7e255b8ddb770fc | 5114 |
| src/pages/OperationsDashboard.tsx | 6327adcbcd4f52b12ae7c3f436b036a835b4f77c | 4536 |
| src/pages/ProjectsPage.tsx | 49890185b474363dee77753dc5e28134d991040f | 26366 |
| src/pages/ReadingsPage.tsx | b0955da0ccfc76356c9ece3e88fa5fdcf1a1fae8 | 39744 |
| src/pages/ReportsPage.tsx | 8d2d7bee411170500b1e1bed1a2ecca818fcda1f | 40438 |
| src/pages/ResetPasswordPage.tsx | c11412be3011389dd8750d99e6f9b55f6a0fe099 | 4952 |
| src/pages/SettingsPage.tsx | 3626b4e43bc81467cde2c547809eac740470c024 | 19645 |
| src/pages/SupervisoryReportsPage.tsx | f3eb860eb862990b590d7789f4ecf2e8ffbf8655 | 9475 |
| src/pages/UsersPage.tsx | e281cdf5eb23d46e51ce30e95d126cc9588234d5 | 12564 |
| src/pages/WaterProductionPage.tsx | 5c902c91c73ec100405728db7e4a54d71fa13871 | 35690 |
| src/pages/billing-payment-idempotency.test.ts | 13aaf17ca066f775df39a38aa566e6d0a661d3fb | 3399 |
| src/types/index.ts | 2c6d69334c4cfd461b814b6ac4c246c2287d29ff | 9298 |
| src/vite-env.d.ts | 11f02fe2a0061d6e6e1f271b21da95423b448b32 | 38 |

## 7. Final status

- FIELD UX AUDIT: COMPLETE — executed source-inspection and reporting scope; full visual/device/runtime audit remains UNVERIFIED.
- Total Files Inspected: 97 (95 src + 1 public + 1 index.html; includes test-source coverage).
- Total grouped findings: 48; P0 Pre-Handoff Text/UI Cleanups: 21; P1 UX & Unnecessary Arabic Cleanups: 25; P2: 2.
- Overall Field Readiness: NEEDS_CLEANUP / NOT READY for unconditional field handoff. Not merely aesthetic cleanup: misleading settings/status, raw errors and field accessibility/recovery still need verification.
- Code Files Modified: 0. Production database calls/writes: 0. Only this authorized new documentation file. No manual deploy; [skip ci] is not proof of no automatic deploy.
- Blockers to readiness: P0 remediation and regression, full runtime string inventory and rendered Android/RTL/WCAG/TalkBack/slow-network/offline UAT. No blocker to documentation deposit. No tests run in this round.

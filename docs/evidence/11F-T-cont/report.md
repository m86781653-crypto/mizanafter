# MIZAN AI — استكمال 11F-T من نقطة الحفظ السابقة
2026-12-27 | PARTIAL — scoped security remediation candidate; NOT_READY_FOR_MERGE

## 1. نقطة البداية
استُخدمت نقطة 11F-T الموثقة (261 تأكيدًا نهائيًا و213 ترحيلًا محليًا). لم نعد اختبارات الـ121 أو إعادة بناء السلسلة أو بوابات فاشلة دون تغيير. استخدمنا نسخة منعزلة من قاعدة credential-http-db-v2 التي أنتجها 11F-T، على loopback فقط، مستخدمين اصطناعيين. لا بيانات أو اتصالات إنتاج. الهدف استكمال الدليل الناقص §3.7 و§3.9 ودالة claim من Ticket-05.

## 2. اكتشاف T-F01 — الاحتفاظ غير الضروري برمز دعوة مستهلك
credential-persistence.sh / .sql: صف ربط ناجح واحد؛ رمز raw_user_meta_data في auth.users يطابق SHA256 في private.subtenant_user_slots لسجل claimed فعلي (1/1). تخزين كلمة مرور الحساب بصيغة bcrypt في تلك الحالة (1/1)، ولا token_hash بصيغة غير SHA256 ضمن fixture. فحص أسماء أعمدة public/private/storage: token_hash وcleanup_claim_token وmust_change_password وpath_tokens؛ لا ادعاء أن الاسم وحده يثبت خلو جميع البيانات.
full-app-scan.sh / .sql: 57 جدولًا أساسيًا، 835 صفًا، 0 مطابقة حرفية للرمز المستهلك الواحد داخل JSON النصي للصفوف. log-scan.sh / .py: 0 وقوع حرفي في auth-private.log وrest-private.log وauth-pg-private.log وcredential-http.log السابقين. لا قيم سرية في الأدلة.
النطاق: أثر الاحتفاظ يقع في auth.users المُدار من Supabase لا جدول التطبيق؛ الرمز مستهلك بالفعل، لا دليل سرقة كلمة مرور أو كشف لمستخدم آخر أو استغلال أو إعادة استخدام صالح. هذا تحصين دفاعي، لا متطلب جديد في مقام الـ95. المصادر: 20261206182000_login_claim_schema_resolution_01.sql (الدالة الأصلية)، 20261207001000_fix_handle_new_user_metadata_guard.sql:19–36,43–63 (التحقق قبل قبول الحساب)، src/context/AuthContext.tsx:15 (أفضل محاولة من العميل بعد claim)، src/pages/OnboardingPage.tsx:29,61 (claim/signup). إذا توقف العميل بعد claim قبل updateUser(null)، يبقى الرمز المستهلك دون حاجة. الدليل في fixture الفعلي. التوثيق الرسمي: https://supabase.com/docs/guides/auth/managing-user-data — raw_user_meta_data ومخاطر الاعتماد عليها وصيانة مخطط auth المُدار.

## 3. الرقعة التجريبية والإصلاح
claim-scrub-candidate.sql SHA256 0f96f5e9ef5e024b7dbc2520633a130b1ef18699f966a081f51c89ae2abf3c7c. بناء من المصدر التاريخي المحفوظ دون تعديل الملف المحمي؛ مطابقة تعريف الدالة في الكتالوج قبل التطبيق؛ الإضافة داخل معاملة claim بعد تغيير slot إلى claimed وقبل إنشاء audit: حذف المفتاح onboarding_token فقط من metadata للحساب الحالي إذا كان النص يطابق digest الذي اجتاز التحقق. لا تعديل لباقي البيانات أو ACL/owner/OID/search_path/SECURITY DEFINER/volatility/result. لا تغيير المخرجات أو حقوق الدور ولا اجتياز لرفض المطالبة.
consumed-token-backfill-candidate.sql SHA256 6caebf8f2d23e5bb79b1076ce84a301ac7d07b08aace5b0a6fc993199503e7b6. فقط exact claimed_user_id + email + digest + claimed status. اختبار منفصل transactional، لا تنفيذ في قاعدة حقيقية. لا معرف ترحيل نهائي لأن CLI غير متاح والمراجعة التشغيلية لازمة.
تظل تجربتان محدودتان: كتابة مباشرة لمخطط auth المُدار تحتاج تحقق semantics ودعم المنصة، القفل/التزامن مع Auth وتحديث البريد، updated_at وعمليات refresh وSDK/React، والتحقق من سلامة كل حالات السجل الحقيقي قبل قبول backfill. JWT صادر قبل claim لا يتغير بأثر رجعي ما دام صالحًا؛ الاختبار أثبت أن الرمز لا يسمح بإعادة claim. المستخدم يمكنه تعديل metadata الخاصة به؛ لا نفترض منع إعادة إدخال البيانات النصية عبر Auth، حالة slot تمنع الاستعمال. لا اعتماد للإنتاج، لا دفع للمستودع.

## 4. أوامر الاختبار ونتائجها
- bash stage11ft-cont-work/credential-persistence.sh: تشخيص احتفاظ رمز مستهلك 1/1، 0 تطابق في audit فقط؛ توسعة الفحص أدناه.
- bash stage11ft-cont-work/full-app-scan.sh: 57/835، 0 literal matches.
- bash stage11ft-cont-work/log-scan.sh: 4 ملفات، 0 literal matches.
- bash stage11ft-cont-work/patch-run.sh: 2/2 checks catalog/old consumed fixture؛ 074 protected 5/5، 075 protected 14/14 (إعادة ضرورية لأنها عقود دالة متأثرة).
- bash stage11ft-cont-work/scrub-http-run.sh: 15/15 تأكيد HTTP فعلي و2/2 تأكيد durable DB. اختبار Node مركب واحد، مستخدمان؛ signup/login؛ wrong account denied؛ لا حذف pending؛ حذف عند claim؛ metadata أخرى محفوظة؛ fresh JWT خال من الرمز؛ JWT سابق يحتفظ بنص الرمز لكن لا يسمح بإعادة الاستعمال. محاولتان أوليتان للـfixture فشلتا قبل الاختبار لأن unique active role ثم immutability البريد منع إصلاح fixture المتخيل. ثالثة جديدة استعملت pending slots أصلية وأبقت البريد والأدوار وحولت digest فقط؛ كلا القيدين بقي محميًا. فشل curl readiness مؤقت ثم الخدمة بدأت والاختبار نجح.
- bash stage11ft-cont-work/backfill-matrix.sh: 5/5؛ شروط fixture، full auth row-set and logical JSON values (not bytes)، all slots/profiles unchanged، pending/revoked/expired untouched، repeat idempotent، rollback. نسخة واحدة من exact claimed consumed، حالات اصطناعية؛ اختبر non-target rows كلها، ليس كل أنواع المنصة أو التزامن.
إجمالي 43/43 تأكيدًا نهائيًا (2+19+15+2+5)، 24 جديدًا و19 انحدارًا متأثرًا. تشخيص الأولي وفحص الجداول/السجلات ليسا مضافين للعدد، ولا يجمع مع المتطلبات أو الـ111. لا اختبارات مخفية. أوقفت قواعد البيانات والخدمات. لا حزم DB أو raw runtime logs أو رموز/كلمات مرور ضمن التسليم.

## 5. مراجعة مستقلة وحزم الاعتماد
مراجع مستقل منفصل: ACCEPTED_WITH_FINDINGS للتجربة الخاصة المحدودة؛ مطابقة تعريف الدالة الأصلية والكتالوج، ومواضع التعديل، والاختبارات. فحص exact literal ليس فحصًا للترميزات JWT أو الأسرار الأخرى أو كل الجداول/snapshots/logs أو الملفات الخارجية. التزامن وAuth managed semantics وrefresh وReact/SDK والبراهين التاريخية بقيت. راجع أيضًا المصفوفة الإضافية 5/5 وأقر النطاق؛ تصنيف target يعيد شرط المرشح، وحالة wrong-account copied لا تتضمن assertion وجود منفصلًا، وإعادة التنفيذ تقارن auth فقط. لا إغلاق §§3.7 أو3.9، ولا §4.5. لا اعتماد ذاتي أو ترشيح رسمي غير مستوف. 36/36 OPEN، 59/95 (62.11%). Ticket-05 الدالة mizan_claim_subtenant_user_slot(text) أضيفت الأدلة الفردية فقط، 151 inventory ثابت. لا حذف لـ067 أو ترحيلات الـ205 أو اختبارات. 

## 6. الجاهزية السبعة (نصًا)
1. REFERENCE_CONFORMANCE: PARTIAL — 59/95 دون اعتماد رسمي جديد.
2. FUNCTIONAL_READINESS: PARTIAL — claim candidate verified isolated، S-F01/S-F02 مفتوحان.
3. INTEGRATION_READINESS: PARTIAL — Auth/REST حقيقيان، SDK/UI/AI ومسارات أخرى غير كاملة.
4. SECURITY_READINESS: PARTIAL — تخفيض أثر الاحتفاظ، 151 و067↔068 والتزامن وسجلات كاملة لم تستوف.
5. TECHNICAL_READINESS: PARTIAL — CLI settlement و111 canonical وauthentic historical prestate لم تثبت.
6. FIELD_TRIAL_READINESS: BLOCKED — موارد ميدانية وشروط تقنية.
7. RELEASE_READINESS: BLOCKED — NOT_READY_FOR_MERGE.

## 7. الموانع والقرار
ما زال العقد المتداخل legacy RPC وتوافق baseline S-F01/S-F02 يحتاجان حسم versioned transition لمتطلبات المشروع الجديد والقديم دون إلغاء الاختبارات المحمية. لا تغيير في نتيجة T السابقة للـ111 أو CLI؛ لا تكرار محاولات تركيب غير متاحة ولا إعادة GitHub الفاشل. مرشح الترحيل V2 محفوظ خاص، لا رفع قبل المراجعة والتفويض. لا AI/Offline C إثبات جديد. لا إثبات حزمة إغلاق كاملة ولا اعتبار الأعمال المستقلة كافة مستنفدة. الحفظ مكمل للمرحلة 11F-T لا مرحلة معتمدة جديدة.
PRODUCTION_ACCESS=0; PRODUCTION_WRITES=0; PUSH=0; MERGE=0; DEPLOY=0; RELINK=0; PAID_REQUESTS=0 (ليس تدقيقًا للفواتير).

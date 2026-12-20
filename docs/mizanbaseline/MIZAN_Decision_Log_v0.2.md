# MIZAN AI — Decision Log
سجل القرارات المرجعية

- Version: v0.2
- Status: AUTHORITATIVE
- Date: 2026-12-20
- Owner: Mofeed Alsalami

## القرارات

نُقلت القرارات D-001 إلى D-011 من [مستخرج v0.1](official-reference-extracts/MIZAN_Decision_Log_v0.1.extract.md#L23-L139). جُمعت الأسطر في خلايا ووُحّدت صيغة المعرّفات. بقيت ألفاظ المستخرج كما وردت، بما فيها آثار اتجاه الكتابة المختلطة. مصدر D-012 هو [ملحق 2026-10-15](official-reference-extracts/MIZAN_Decision_Log_Addendum_2026-10-15.md#L10-L30).

| ID | القرار | السبب | الأثر | المجال |
|---|---|---|---|---|
| D-001 | .ERP ليس MIZAN | حصر المنتج في تشغيل وإدارة وذكاء واستدامة مشاريع المياه وعدم االنزالق إلى نظام مؤسسي .عام | ثابت ما لم يصدر قرار صريح بتغيير .تعريف المنتج | المنتج |
| D-002 | دعم المشاريع الجديدة والمشاريع القائمة ضمن .منظومة واحدة | المشروع الجديد يحتاج دورة تأسيس، والقائم يحتاج ثم كالهما ،Baseline يدخل التشغيل .المستمر | .lifecycle تصميم | المنتج |
| D-003 | الربط بين هيئة مياه الريف والمشاريع .جزء من النموذج | المعلومة تنشأ في مصدرها لكنها تستخدم على المستويات المخولة .دون إعادة إدخال | توسيع النموذج من مشروع منفرد إلى .شبكة مشاريع | التشغيل/الحوكمة |
| D-004 | عدم فرض أسماء Modules/Pages/Tables/Functions في .التصميم المرجعي | تجنب توجيه البناء نحو بنية تقنية قبل فهم المشكلة .Workflowوالـ | يفصل Product Model عن Technical Model. | الهندسة |
| D-005 | استخدام الحدث وما يترتب عليه كوحدة .مفاهيمية للتشغيل | الهدف هو فهم الواقع والتغيرات CRUD وليس مجرد .منفصلة | يدعم التاريخ وربط .النتائج | التشغيل |
| D-006 | ليس مصدر AI .حقيقة تلقائًيا | قد AI مخرجات تكون استخراًجا أو استنتاًجا أو توق ًعا أو توصية، وتحتاج .التحقق المناسب | يؤثر في كل .استخدام للذكاء | حوكمة/AI |
| D-007 | األتمتة لألعمال الواضحة والقابلة للتحقق، واإلنسان للقرارات التي تحتاج حكًما أو .مسؤولية | تحقيق توازن بين .الكفاءة والحوكمة | Human-in-the-loop .حسب المخاطر | الحوكمة |
| D-008 | الحالة الحالية والتاريخ كالهما .مطلوب | State Current ال نريد بال تفسير تاريخي، يصعب History وال معه معرفة الوضع .الحالي | يؤثر في نموذج .البيانات والتقارير | المعلومات |
| D-009 | جزء من Evidence .سلسلة الحقيقة | النتائج المهمة يجب أن تكون قابلة للتتبع .إلى مصدرها | يفيد التدقيق والثقة .AI وتحسين | البيانات/الحوكمة |
| D-010 | ال إعادة إدخال للمعلومة إذا كان النظام يستطيع .إعادة استخدامها | تقليل الخطأ والجهد والتعارض بين .السجالت | .Workflowو UX مبدأ | التشغيل/UX |
| D-011 | التوثيق الحالي Master ينقسم إلى Reference وCurrent System Baseline وDecision Log. | منع اختالط التصميم المستهدف بالحالة .الحالية والقرارات | يصبح هذا هيكل .التوثيق الرسمي | الحوكمة/الوثائق |
| D-012 | Every child water-project tenant must have exactly these four operational roles:<br>1. `project_manager` — مدير المشروع<br>2. `meter_reader` — قارئ العدادات<br>3. `collection_officer` — المحصل<br>4. `operations_maintenance` — مسؤول التشغيل والصيانة | Each child water project requires explicit operational responsibility for project management, meter capture, collection, and operations/maintenance, without silently folding maintenance into the project-manager role. | **Supersedes:** Any earlier statement that a child water-project tenant has exactly three operational roles. | Product governance, tenant provisioning, authorization acceptance criteria. |

## حوكمة التغيير

[مستخرج v0.1، الأسطر 140–142](official-reference-extracts/MIZAN_Decision_Log_v0.1.extract.md#L140-L142)

قاعدة التغيير 1.
أي تعديل جوهري على قرار مسجل يجب أن يضيف قراًرا جدي ًدا أو يسجل تحديًثا واضًحا للقرار السابق، مع سبب 
.التغيير وأثره. ال يتم تعديل القرار بصمت داخل وثائق أخرى

## D-012 — Four operational roles per child water-project tenant

**Decision date:** 2026-10-15

**Boundaries:**
- Platform Administrator is a technical platform role, not a fifth child-project operational role.
- Central Governance is a separate oversight scope, not an additional child-project operational role.
- This decision establishes the target product and authorization model; it does not prove current code, database constraints, RLS/RPCs, UI visibility, or production provisioning already implements it.
- Implementation must follow discovery, authorization review, migration safety, and appropriate tests before any operational changes.

### متابعة موثقة في الملحق الأصلي

**Required follow-through:** Transcribe D-012 into the original owner-maintained `MIZAN_Decision_Log_v0.1.docx` (or issue a formally versioned successor) and update repository extracts when the owner source is revised. Until then, this addendum is the repository-visible record of the newer explicit decision.

هذا الإصدار هو السجل المعتمد في المستودع. لا يُثبت نشره تحديث ملف DOCX في مكتبة المالك أو مطابقته للمستخرج.

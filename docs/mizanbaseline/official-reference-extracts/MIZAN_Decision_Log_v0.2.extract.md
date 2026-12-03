<!-- TEXT EXTRACTION MIRROR — NOT THE ORIGINAL DOCX BINARY -->
<!-- Source filename: MIZAN_Decision_Log_v0.2_CORRECTED.docx -->
<!-- Source location: owner-maintained ChatGPT Library; read and transcribed on 2026-11-08 -->
<!-- Original v0.1 remains preserved and unchanged. -->

# MIZAN AI — Decision Log v0.2
## سجل القرارات المرجعية

**الإصدار:** v0.2  
**الحالة:** سجل تأسيسي  
**التاريخ:** 3 أكتوبر 2026  

**Status:** Versioned successor preserving D-001–D-011 and adding owner-approved D-012.  
**Base record date:** 2026-10-03.  
**D-012 decision date:** 2026-10-15.  
**Source:** Owner-maintained `MIZAN_Decision_Log_v0.2_CORRECTED.docx` in the ChatGPT Library.

> **Provenance and limits:** This Markdown is a repository-readable transcription of the corrected owner DOCX. It is not the original DOCX binary and does not preserve Word page layout. The corrected v0.2 DOCX is the source for this mirror. The original v0.1 DOCX and its extract remain preserved as historical records.

## 0. الغرض

يسجل القرارات التي يجب ألا يعاد اختراعها أثناء التطوير. أي قرار جديد يغير Product Model أو Operating Model أو الحوكمة يجب أن يضاف هنا، مع السبب والتأثير.

| ID | القرار | السبب | الأثر | المجال |
|---|---|---|---|---|
| D-001 | MIZAN ليس ERP. | حصر المنتج في تشغيل وإدارة وذكاء واستدامة مشاريع المياه وعدم الانزلاق إلى نظام مؤسسي عام. | ثابت ما لم يصدر قرار صريح بتغيير تعريف المنتج. | المنتج |
| D-002 | دعم المشاريع الجديدة والمشاريع القائمة ضمن منظومة واحدة. | المشروع الجديد يحتاج دورة تأسيس، والقائم يحتاج Baseline، ثم كلاهما يدخل التشغيل المستمر. | تصميم lifecycle. | المنتج |
| D-003 | الربط بين هيئة مياه الريف والمشاريع جزء من النموذج. | المعلومة تنشأ في مصدرها لكنها تستخدم على المستويات المخولة دون إعادة إدخال. | توسيع النموذج من مشروع منفرد إلى شبكة مشاريع. | التشغيل/الحوكمة |
| D-004 | عدم فرض أسماء Modules/Pages/Tables/Functions في التصميم المرجعي. | تجنب توجيه البناء نحو بنية تقنية قبل فهم المشكلة والـWorkflow. | يفصل Product Model عن Technical Model. | الهندسة |
| D-005 | استخدام الحدث وما يترتب عليه كوحدة مفاهيمية للتشغيل. | الهدف هو فهم الواقع والتغيرات وليس مجرد CRUD منفصلة. | يدعم التاريخ وربط النتائج. | التشغيل |
| D-006 | AI ليس مصدر حقيقة تلقائيًا. | مخرجات AI قد تكون استخراجًا أو استنتاجًا أو توقعًا أو توصية، وتحتاج التحقق المناسب. | يؤثر في كل استخدام للذكاء. | AI/حوكمة |
| D-007 | الأتمتة للأعمال الواضحة والقابلة للتحقق، والإنسان للقرارات التي تحتاج حكمًا أو مسؤولية. | تحقيق توازن بين الكفاءة والحوكمة. | Human-in-the-loop حسب المخاطر. | الحوكمة |
| D-008 | الحالة الحالية والتاريخ كلاهما مطلوب. | لا نريد Current State بلا تفسير تاريخي، ولا History يصعب معه معرفة الوضع الحالي. | يؤثر في نموذج البيانات والتقارير. | المعلومات |
| D-009 | Evidence جزء من سلسلة الحقيقة. | النتائج المهمة يجب أن تكون قابلة للتتبع إلى مصدرها. | يفيد التدقيق والثقة وتحسين AI. | البيانات/الحوكمة |
| D-010 | لا إعادة إدخال للمعلومة إذا كان النظام يستطيع إعادة استخدامها. | تقليل الخطأ والجهد والتعارض بين السجلات. | مبدأ UX وWorkflow. | UX/التشغيل |
| D-011 | التوثيق الحالي ينقسم إلى Master Reference وCurrent System Baseline وDecision Log. | منع اختلاط التصميم المستهدف بالحالة الحالية والقرارات. | يصبح هذا هيكل التوثيق الرسمي. | الحوكمة/الوثائق |
| D-012 | كل مستأجر لمشروع مائي فرعي يجب أن يتضمن أربعة أدوار تشغيلية بالضبط: `project_manager` و`meter_reader` و`collection_officer` و`operations_maintenance`. | يتطلب المشروع المائي مسؤوليات تشغيلية منفصلة لإدارة المشروع وقراءة العدادات والتحصيل والتشغيل والصيانة، دون دمج الصيانة ضمن دور مدير المشروع. | يُعتمد نموذج الأدوار الأربعة في تعريف المنتج ومعايير قبول التفويض والتهيئة. مسؤول المنصة دور تقني، والحوكمة المركزية نطاق إشرافي منفصل؛ ولا يُعد أي منهما دورًا تشغيليًا خامسًا للمشروع الفرعي. لا يثبت هذا القرار أن التنفيذ الحالي متوافق. | المنتج/الحوكمة/الصلاحيات |

## 1. قاعدة التغيير

أي تعديل جوهري على قرار مسجل يجب أن يضيف قرارًا جديدًا أو يسجل تحديثًا واضحًا للقرار السابق، مع سبب التغيير وأثره. لا يتم تعديل القرار بصمت داخل وثائق أخرى.

## 2. ملاحظة إصدار

ملاحظة إصدار: هذا الإصدار v0.2 يحافظ على القرارات D-001 إلى D-011 كما وردت في v0.1 ويضيف القرار المعتمد D-012 بتاريخ 2026-10-15. لا يعدل هذا الإصدار النسخة v0.1 ولا يثبت تنفيذ القرار في التطبيق أو قاعدة البيانات أو الإنتاج.

## 3. D-012 interpretation

- D-012 supersedes any earlier statement that a child water-project tenant has exactly three operational roles.
- Platform Administrator is a technical platform role, not a fifth child-project operational role.
- Central Governance is a separate oversight scope, not an additional child-project operational role.
- This record defines target product/authorization acceptance criteria. It does not prove current code, database constraints, RLS/RPCs, UI visibility, or production provisioning implement it.
- No earlier decision is deleted. Supersession is limited to the explicitly identified earlier three-role statement.

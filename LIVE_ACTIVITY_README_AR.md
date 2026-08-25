# ميزة الجزيرة التفاعلية (Dynamic Island) — دليل الميزة

بما إنك تبني التطبيق عبر **GitHub Actions** فقط (بدون Xcode محلي)، تم تجهيز
كل شيء بحيث تضاف الميزة **تلقائياً أثناء عملية البناء نفسها** — ما تحتاج
تسوي أي خطوة يدوية إطلاقاً. فقط ارفع (push) هذي الملفات لمستودعك وخلاص.

## ✅ الملفات المضافة

### أكواد التطبيق (Target: Ksign) — تُضاف تلقائياً لأن مجلد Ksign مُتزامن بالكامل
1. `Ksign/LiveActivity/KsignActivityAttributes.swift` — شكل بيانات الجزيرة (النسبة، المرحلة، الاسم، النوع).
2. `Ksign/LiveActivity/LiveActivityManager.swift` — يبدأ/يحدّث/ينهي الجزيرة التفاعلية، وآمن تماماً على الأجهزة القديمة (لا كراش، فقط لا يفعل شيء).
3. ربط **زر التحميل (Get)** في `DownloadManager.swift` و `AppFileHandler.swift`: يبدأ عند بدء التحميل، يتحدث لحظياً، يتحول لمرحلة "فك الحزمة"، وينتهي عند النجاح/الفشل/الإلغاء.
4. ربط **زر التثبيت السحابي (coco)** في `DownloadButtonView.swift`: تقدّم مرحلي (إرسال 15%→ توقيع 55%→ تثبيت 85%→ اكتمال 100%) لأن خدمة Coco ما ترجع نسبة حقيقية.
5. تفعيل `NSSupportsLiveActivities` في `Ksign/Resources/Info.plist`.

### هدف الودجت الجديد (Target: KsignWidgetExtension)
6. `KsignWidget/KsignLiveActivity.swift` — واجهة الجزيرة (compact / expanded / minimal) وبطاقة شاشة القفل.
7. `KsignWidget/KsignWidgetBundle.swift` — نقطة الدخول `@main`.
8. `KsignWidget/Info.plist` — يعرّفه كـ Widget Extension لنظام آبل.

### أتمتة الإضافة للمشروع (الجزء المهم بالنسبة لك)
9. `scripts/add_widget_extension.rb` — سكربت Ruby يفتح `Ksign.xcodeproj` ويضيف
   هدف "KsignWidgetExtension" برمجياً (product type, build settings, ربط
   الفريموركات، تضمينه داخل التطبيق الرئيسي، ربط الاعتمادية) — **بدون فتح Xcode**.
10. تعديل `.github/workflows/beta.yml`: أضفت خطوة جديدة اسمها
    **"Add Widget Extension Target (Dynamic Island)"** تنفّذ قبل خطوة البناء:
    ```yaml
    - name: Add Widget Extension Target (Dynamic Island)
      run: |
        set -euo pipefail
        gem install xcodeproj --no-document
        ruby scripts/add_widget_extension.rb
    ```
    هذي الخطوة تشتغل على macOS runner نفسه (macos-26) اللي أنت أصلاً تستخدمه،
    تفتح المشروع، تضيف الهدف الجديد ببرمجية، تحفظ الملف، وبعدها يكمل `make`
    البناء العادي — بما إن الهدف الجديد أصبح "Dependency" لهدف Ksign الأساسي،
    فبناء سكيم Ksign يبني ويضمّن الودجت تلقائياً.

## ⚙️ هل تحتاج تسوي أي شيء؟

**لا.** فقط ادفع (push/commit) المشروع بكامله لمستودع GitHub متاعك على فرع
`main` كالمعتاد، والـ workflow (`beta.yml`) بيتكفل بالباقي تلقائياً بكل مرة تبني فيها.

السكربت **Idempotent** (آمن التكرار) — أول مرة يضيف الهدف، وفي المرات
اللي بعدها يكتشف إن الهدف موجود مسبقاً ويتجاوزه بدون ما يكرره أو يخرب شي.

## 📱 ملاحظات مهمة

- الجزيرة التفاعلية (Dynamic Island) تظهر فقط على iPhone 14 Pro وما بعده.
- على باقي الأجهزة (أو لو المستخدم عطّل Live Activities من الإعدادات)، لا يحدث أي عطل — العملية تكمل عادي والتفاصيل تظهر داخل التطبيق فقط.
- على الأجهزة اللي تدعم Live Activities لكن بدون جزيرة تفاعلية (فيها Face ID الشق التقليدي)، تظهر البطاقة في **شاشة القفل** و **Notification Center** بدلها.
- بما إن التوقيع `CODE_SIGNING_ALLOWED=NO` (زي باقي المشروع)، هذا يتماشى مع طريقة البناء غير الموقّع الحالية عندك (يُوقَّع لاحقاً بشهادة المستخدم).

## 🧪 كيفية الاختبار بعد نزول البيلد

1. حمّل آخر IPA من الـ Release/Beta المولّد.
2. ثبّته على آيفون 14 برو فأعلى (بشهادتك المعتادة عبر KiraStore نفسه).
3. اضغط زر تحميل تطبيق (Get) واخرج فوراً من التطبيق — يفترض تظهر الجزيرة بأيقونة + نسبة تتحدّث لحظياً.
4. اضغط طويلاً على الجزيرة لرؤية الشكل الموسّع.
5. جرّب نفس الشي مع زر "تثبيت" السحابي (coco).

## ❗ إذا صار خطأ بالبناء

إذا فشلت خطوة "Add Widget Extension Target" أو خطوة `make` بعدها بسبب هذي
الميزة، انسخ لي رسالة الخطأ كاملة من لوق الـ GitHub Action وبساعدك أصلحها.

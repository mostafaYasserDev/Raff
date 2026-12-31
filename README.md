<div align="center">

<img src="assets/brand/raff_web_banner.png" alt="شعار رفّ — Raff" width="760" />

# رفّ — Raff

**قارئ كتب مجاني 100%، هادئ، خفيف، وبلا إعلانات أو تتبّع.**

[![Release](https://img.shields.io/badge/version-v0.0.3--beta-7B4F32?style=flat-square)](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.3)
[![Website](https://img.shields.io/badge/Website-raffapp.pages.dev-1E344D?style=flat-square)](https://raffapp.pages.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-3.47-5D7FA8?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Linux-C48A5C?style=flat-square)](#التحميل)

[الموقع الرسمي](https://raffapp.pages.dev/) • [التحميل](#-التحميل) • [الجديد في v0.0.3](#-الجديد-في-v003-beta) • [المميزات](#-المميزات-الرئيسية) • [الخصوصية](https://raffapp.pages.dev/privacy.html) • [الدعم](https://raffapp.pages.dev/support.html) • [دستور الهندسة](AGENTS.md) • [English Summary](#-english-summary)

</div>

---

## عن **رفّ**

**رفّ (Raff)** تطبيق قارئ كتب مصمّم بعناية ليضع الكتاب في الواجهة الأولى، بواجهة هادئة مريحة للعين (**Telegram + Apple iOS**) وأداء سريع وخفيف يعمل بسلاسة على **الهواتف الضعيفة والحديثة والأجهزة اللوحية (Tablets)**، بدون إنترنت (**Offline-First**)، وبلا أي إعلانات أو اشتراكات أو تتبّع.

---

## 📥 التحميل

الإصدار التجريبي الثالث **`v0.0.3`** متوفر عبر [الموقع الرسمي](https://raffapp.pages.dev/) أو [صفحة الإصدارات في GitHub](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.3):

| الملف | الأجهزة المناسبة |
|---|---|
| `raff-v0.0.3-arm64-v8a.apk` | **معظم الهواتف الحديثة** (64-bit) — *الخيار الموصى به* |
| `raff-v0.0.3-armeabi-v7a.apk` | **الهواتف الأقدم أو الضعيفة** (32-bit) |
| `raff-v0.0.3-x86_64.apk` | المحاكيات وبعض الأجهزة اللوحية بمعمارية x86 |

---

## 🆕 الجديد في `v0.0.3` (Beta)

- **دعم صيغ الكتب والمستندات المتعدّدة (بلا تضخيم APK):**
  - `EPUB 2/3`، `DOCX` (قراءة فقط)، `TXT` (`UTF-8 / Windows-1256`)، `Markdown`، `FB2 / FB2.ZIP`، و`CBZ`.
  - تحكّم كامل للمستخدم من الإعدادات في الصيغ المقبولة (`enabledFormats` — الافتراضي: `PDF` و`EPUB`).
  - قارئ موحّد `ReflowReaderScreen` وقارئ مصوّر `ComicReaderScreen` مع ضبط الخط والهوامش وتباعد الأسطر و`RTL/LTR`.
- **تأثير تقليب الصفحات الورقي ثلاثي الأبعاد (`PaperPageTurnItem`):** خيار إضافي في القراءة الأفقية عبر GPU (60fps) يدعم `RTL/LTR` وظل الطيّة عبر `PDF` و`Reflow` و`CBZ`.
- **تطوير التظليل وأدوات القارئ:**
  - **النقر المباشر على أي تظليل** لتعديل لونه أو ملاحظته أو إنشاء بطاقة اقتباس أو حذفه مع تراجع 3 ثوانٍ.
  - **ممحاة للتظليل الحرّ والآلي (محو كلمةً بكلمة)** عبر `HighlightEraser`.
  - **النقر المزدوج والسحب (`DoubleTapGestureTracker`)** لبدء التظليل الآلي فورًا باللمس أو القلم الإلكتروني.
  - **السطوع والتباين + مؤقت النوم وراحة العين:** مصفوفة `ColorFilter` فوق أوضاع الإضاءة، إشعار قبل انتهاء الوقت بدقيقة، ونافذة هادئة بخيارات إغلاق/تمديد/تجاهل مع إغلاق تلقائي بعد 15 ثانية.
  - **وضع ملء الشاشة التلقائي داخل القارئ** (`immersiveSticky`) وإخفاء شريط الساعة والبطارية أثناء القراءة مع دائرة نسبة مدمجة.
- **استوديو بطاقات الاقتباس + OCR عربي أوفلاين («ورقة»):**
  - **تصدير `PNG` حادّ الحواف ومعتم تمامًا** (القصّ والظل خارج `RepaintBoundary`).
  - **القصاصة الورقية (`Image Clip Card`)** كوضع افتراضي للكتب المصوّرة مع خيارَي إظهار **`التظليل`** وتمويه **`ضبابي`** ودمج السطور المتتالية (`HighlightMergeHelper`).
  - **قراءة النصوص العربية أوفلاين بمحرّك «ورقة» (`Apache-2.0`):** تنزيل عند الطلب عبر `ocr_models.json` مع تحقّق مغلق `SHA-256` واستخراج **النص المظلّل فقط** مرتبًا `RTL`.
- **النسخ الاحتياطي المدمج المشفّر (`.raff` v2) والمزامنة السحابية الاختيارية:**
  - صيغة `.raff` v2 مضغوطة ومشفّرة محليًا بـ `Argon2id` (19 MiB، دورتان داخل `Isolate.run`) + `XChaCha20-Poly1305` + `AAD` + حدّ أمان `16 MB`.
  - مزامنة **Zero-Knowledge** اختيارية وتلقائية عبر **Cloudflare Worker + D1** بدون بريد أو كلمة مرور، مع **رمز QR** لربط الأجهزة.
- **إحصائيات قراءة هادئة (`ReadingStatsPage`):** وقت القراءة اليومي، عدد الصفحات، السلسلة، أعمدة آخر 7 أيام، وهدف سنوي اختياري.
- **دعم 8 لغات دولية (`ARB` / `flutter gen-l10n`):** العربية، الإنجليزية، الألمانية، الفرنسية، الإسبانية، التركية، الإندونيسية، والبرتغالية (وفق معيار Flutter 3.29+/3.47 الحديث دون `synthetic-package`).
- **تبسيط إعدادات القراءة + مدير مجلدات الكتب:**
  - كبسولات هادئة وقابلة للتمدّد بأسلوب Apple Books في كلٍّ من قارئ PDF وقارئ الكتب الرقمية.
  - مدير مجلدات الكتب (`BookFoldersPage`) مع نقل آمن للملفات دون فقدان العلامات أو التظليلات.
- **الخصوصية والدعم والصفحة التعريفية:**
  - إضافة صفحة **سياسة الخصوصية** داخل التطبيق (`PrivacyPolicyPage`) وتحديثها على الموقع ([privacy.html](https://raffapp.pages.dev/privacy.html)) بما يطابق الأذونات الفعلية (مع إزالة إذن `ACCESS_NOTIFICATION_POLICY` غير المستخدم).
  - إنشاء صفحة دعم مستقلّة ([support.html](https://raffapp.pages.dev/support.html)) وربط زر «ادعم استمرار رفّ» بها.
  - تحديث صفحة «عن التطبيق» داخل الإعدادات (`v0.0.3-beta`).
- **جودة المعمارية والانضباط الهندسي:**
  - تفكيك الملفات العملاقة إلى **مكتبات Dart مستقلة 100%** بـ `import` صريح دون `part`/`part of` يدوي (الاستثناء الوحيد: Drift `app_database*.dart`).
  - توثيق دستور المشروع في [**`AGENTS.md`**](AGENTS.md) بالاستناد إلى `Effective Dart` و`Flutter Architecture Guide` و`Riverpod 3` و`Drift` و`OWASP MASVS` و`age-encryption`.

---

## ✨ المميزات الرئيسية

- **المكتبة والرفّ الواقعي:**
  - شريط تنقّل عائم بخمس خانات (`الرفّ • المفضلة • (+) • العلامات • الإعدادات`).
  - مُستعرض «أقرأ الآن» القابل للسحب + فرز «المضاف حديثًا» + شبكة 3 أعمدة مضغوطة.
  - **رفّ كعوب الكتب الواقعي (`SpineShelfView`):** 6 أنماط قابلة للاختيار (لَوْن الغلاف، سلسلة الكتّان، طيف الغلاف، **التجليد التراثي المشرّب بالغلاف**، الأرشيف الورقي، نصف القماش) مع كتاب مواجه وفيزياء ميل وانتقال سلس.
  - **الترتيب الحرّ وتثبيت الكتب (`Drag & Drop`)** + القراءة لاحقًا + مشاركة مباشرة للكتاب + السحب للتحديث (`Pull-to-Refresh`) بفلاتر عرض غير مدمّرة.
- **التظليل الذكي (`PdfLineDetector`):**
  - يدعم الكتب النصية والكتب المصوّرة بدون OCR عبر **Otsu Horizontal & Vertical Projection**، مع حماية من العلامات المائية النصية والتصاق على مستوى الكلمة.
  - أداة قلم موحّدة (تظليل حر + عجلة ألوان `HSV` + النمط المتعرّج الاختياري) وممحاة كلمةً بكلمة.
- **فصل المظهر عن إضاءة الكتاب:**
  - مظهر التطبيق (`فاتح / داكن / تلقائي`) مستقل تمامًا عن إضاءة صفحات القارئ (`ورقي / سيبيا / ليلي`).
- **الخط والهوية البصرية:**
  - خط **ثمانية (`Thmanyah Sans`)** مُضمّن محليًا مع السواش `swsh` وتصميم هادئ بطابع **Telegram + Apple iOS**.

---

## 🗺️ خارطة الطريق القادمة

- `⬜ لم تبدأ` — تخزين `syncKey` داخل `flutter_secure_storage` (Keystore / Keychain) بدل `SharedPreferences`.
- `⬜ لم تبدأ` — نقل تحليل `EPUB/DOCX/FB2` و`PdfLineDetector` وبثّ `CBZ` بالكامل إلى `Isolate.run` + LRU cache.
- `⬜ لم تبدأ` — لغات إضافية مقترحة (**الأوردية `ur`**, **الفارسية `fa`**, **اليابانية `ja`**, **الهولندية `nl`**).
- `⬜ لم تبدأ` — ذكاء اصطناعي اختياري (BYOK — مفتاح شخصي مثل Groq) للتلخيص والشرح وبطاقات المراجعة.
- `⬜ لم تبدأ` — تجهيز التوقيع الرسمي والنشر على **Google Play** واختبار **iOS**.

---

## 🏗️ البنية المعمارية

```text
lib/
├── core/                 # نظام التصميم، الثوابت، الثيم، الأدوات، والمكوّنات المشتركة
├── data/                 # قاعدة بيانات Drift والمستودعات (LibraryRepository, SettingsRepository)
├── features/             # تقسيم Feature-First بمكتبات Dart مستقلة:
│   ├── bookmarks/        # العلامات المرجعية والتظليلات المحفوظة
│   ├── library/          # الرفّ الواقعي، الاستيراد، الترتيب الحرّ، وإدارة المجلدات
│   ├── ocr/              # محرّك «ورقة» ONNX أوفلاين ومدير تنزيل النماذج
│   ├── quotes/           # استوديو بطاقات الاقتباس والقصاصة الورقية
│   ├── reader/           # قارئ PDF (pdfrx) + قارئ Reflow الموحّد + قارئ CBZ
│   ├── settings/         # مركز الإعدادات، الخصوصية، عن التطبيق، ونسخ .raff v2
│   ├── stats/            # إحصائيات القراءة الهادئة
│   └── sync/             # مزامنة Cloudflare Zero-Knowledge الاختيارية
└── l10n/                 # 8 لغات ARB + app_localizations*.dart
cloudflare-sync/          # Cloudflare Worker + D1 schema
site/                     # الموقع الرسمي (index.html, support.html, privacy.html)
docs/                     # DESIGN_SYSTEM.md
AGENTS.md                 # دستور الهندسة وقواعد المساهمة والوكلاء
```

---

## 💻 البناء من المصدر

```bash
# 1. جلب الحزم
flutter pub get

# 2. توليد ملفات Drift (عند تعديل قاعدة البيانات)
dart run build_runner build

# 3. بوابة التحقق
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
grep -rnE "^part( of)? " lib/

# 4. معاينة سريعة على لينكس
flutter run -d linux

# 5. بناء ملفات Android Release APK مقسّمة لكل معمارية
flutter build apk --release --split-per-abi
```

---

## ❤️ الدعم والخصوصية

- **الموقع الرسمي:** [raffapp.pages.dev](https://raffapp.pages.dev/)
- **صفحة الدعم:** [raffapp.pages.dev/support.html](https://raffapp.pages.dev/support.html)
- **سياسة الخصوصية:** [raffapp.pages.dev/privacy.html](https://raffapp.pages.dev/privacy.html)
- **التواصل والبلاغات:** [GitHub Issues](https://github.com/mostafaYasserDev/Raff/issues)

---

## English Summary

**Raff (رفّ)** is a **100% free, ad-free, offline-first book reader** built with Flutter, **PDFium (`pdfrx`)**, **Riverpod 3.5**, and **Drift (SQLite)** — crafted to run smoothly across budget, modern, tablet, Android, iOS, and Linux devices.

- **Latest Beta (`v0.0.3`):** [GitHub Releases](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.3)
- **Website:** https://raffapp.pages.dev/ · **Support:** https://raffapp.pages.dev/support.html · **Privacy:** https://raffapp.pages.dev/privacy.html
- **Engineering Rules & Design System:** [AGENTS.md](AGENTS.md) · [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md)
- **Key Features in `v0.0.3`:** Multi-format pure-Dart reading (`PDF`, `EPUB`, read-only `DOCX`, `TXT`, `Markdown`, `FB2`, `CBZ` with user-controlled enabled formats), optional 3D paper page-turn, direct highlight tap-to-edit, freehand & word-by-word eraser, double-tap-and-drag quick highlight, brightness/contrast & sleep timer, Quote Card Studio with crisp opaque PNG export & paper-clip mode, offline Arabic OCR via Waraqa (`Apache-2.0`, SHA-256 verified, highlight-only RTL extraction), calm reading stats, compact encrypted `.raff` v2 backups (`Argon2id` + `XChaCha20-Poly1305` + `AAD`), optional Cloudflare Worker + D1 Zero-Knowledge sync with QR pairing, 8-language ARB localization (`ar, en, de, fr, es, tr, id, pt`), in-app Privacy Policy & refreshed About page, and standalone modular Dart architecture (zero manual `part`/`part of`).

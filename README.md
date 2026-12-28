<div align="center">

<img src="assets/brand/raff_web_banner.png" alt="شعار رفّ — Raff" width="760" />

# رفّ — Raff

**قارئ كتب PDF مجاني 100%، هادئ، خفيف، وبلا إعلانات أو تتبّع.**

[![Release](https://img.shields.io/badge/version-v0.0.1--beta-7B4F32?style=flat-square)](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.1)
[![Flutter](https://img.shields.io/badge/Flutter-3.47-1E344D?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Linux-5D7FA8?style=flat-square)](#التحميل)
[![License](https://img.shields.io/badge/License-Free%20%26%20Open--Source%20Stack-C48A5C?style=flat-square)](#التقنيات-المستخدمة-والرخص)

[التحميل](#-التحميل) • [المميزات](#-المميزات-الرئيسية) • [محرّك التظليل الذكي](#-محرّك-التظليل-الذكي-pdflinedetector) • [التقنيات](#-التقنيات-المستخدمة-والرخص) • [البناء من المصدر](#-البناء-من-المصدر) • [English Summary](#-english-summary)

</div>

---

## عن **رفّ**

**رفّ (Raff)** تطبيق قارئ كتب PDF مصمّم بعناية ليضع الكتاب في الواجهة الأولى، بواجهة بسيطة مريحة للعين وأداء سريع وخفيف يعمل بسلاسة على **الهواتف الضعيفة والقديمة والحديثة والأجهزة اللوحية (Tablets)**، بدون إنترنت (**Offline-First**)، وبدون أي إعلانات أو اشتراكات أو تتبّع.

---

## 📥 التحميل

الإصدار التجريبي الأول **`v0.0.1`** متوفر على [صفحة الإصدارات في GitHub](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.1) ومقسّم حسب معمارية جهازك لتحصل على أصغر حجم وأعلى أداء:

| الملف | الأجهزة المناسبة |
|---|---|
| `raff-v0.0.1-arm64-v8a.apk` | **معظم الهواتف الحديثة** (64-bit) — *الخيار الموصى به* |
| `raff-v0.0.1-armeabi-v7a.apk` | **الهواتف الأقدم أو الضعيفة** (32-bit) |
| `raff-v0.0.1-x86_64.apk` | المحاكيات وبعض الأجهزة اللوحية بمعمارية x86 |

---

## ✨ المميزات الرئيسية

### 🎨 الهوية البصرية وتجربة المستخدم
- شعار رسمي مميّز مبني على كلمة **«رف»** بخط **ثمانية (`Thmanyah Sans Black`)** مع ميزة السواش (`swsh`) حيث يحتضن حرف الفاء ثلاثة كتب مبسّطة.
- دعم كامل للغتين: **العربية (RTL افتراضيًا)** و**الإنجليزية (LTR)**.
- **3 أوضاع مريحة للعين:** ورقي فاتح (`#FAF8F4`)، سيبيا للقراءة الطويلة (`#F4ECD8`)، وليلي هادئ (`#141413`).
- **لونان مميزان متناغمان:** البني الخشبي الدافئ (`#7B4F32`) والأزرق الحبري الداكن (`#1E344D`) مع إمكانية التبديل بينهما من الإعدادات.
- واجهة متجاوبة بالكامل: شريط تنقل سفلي للهواتف، وقائمة جانبية (`NavigationRail`) ووضع **صفحتين متقابلتين (`Facing Pages`)** للتابلتس.

### 📖 القراءة والتركيز
- محرّك عرض PDF سريع ومجاني بالكامل مبني على **PDFium (`pdfrx`)** مع تحميل الصفحات بالطلب لتوفير الذاكرة والبطارية.
- استرجاع تلقائي لآخر صفحة قرأتها (**Auto-Resume**).
- أوضاع التمرير: **عمودي مستمر**، **أفقي**، و**صفحتان متقابلتان** مع ضبط اتجاه القراءة (`RTL` / `LTR`) لكل كتاب على حدة.
- **قص الهوامش البيضاء (`Margin Crop`)** لكل كتاب على حدة للاستفادة القصوى من شاشة الموبايل.
- **شريط النسبة العلوي المصغّر** يظل ظاهرًا بلطف أثناء القراءة ويعرض نسبة الإنجاز `%` لحظيًا.
- **حفظ أقصى صفحة وصلت لها (`maxReachedPage`):** إذا تراجعت للخلف بـ 3 صفحات أو أكثر، يسألك التطبيق عند الخروج: هل تحفظ مكانك الحالي أم تحتفظ بأقصى صفحة؟
- **وضع التركيز الكامل (`Focus Mode`):** يخفي أشرطة التطبيق وأشرطة حالة الهاتف (`immersiveSticky`)، مع زر خروج عائم واضح وخيار **إيقاف إشعارات الهاتف (عدم الإزعاج - DND)** على Android، ومفتاح `Escape` على سطح المكتب.
- خيار **إبقاء الشاشة مضاءة** أثناء القراءة.
- بحث نصي سريع داخل الكتاب (`PdfTextSearcher`) + الفهرس (**Table of Contents**).
- نافذة تنقّل موحّدة داخل الكتاب تضم 3 تبويبات: **التظليلات | العلامات المرجعية | الفهرس**.

### 🗂️ المكتبة والخصوصية والتنظيم
- **اختيار طريقة حفظ الكتب:** نسخ داخل مساحة التطبيق أو الاحتفاظ بالمرجع فقط لتوفير المساحة.
- **3 أوضاع لمصدر الكتب:**
  1. **إضافة يدوية فقط** (أعلى خصوصية).
  2. **مجلد واحد مخصّص للكتب** (لفصل كتبك عن ملفات الجهاز المعقدة).
  3. **فحص ملفات الجهاز بالكامل**.
- **فلاتر استيراد اختيارية:** تجاهل الملفات الصغيرة جدًا (افتراضي `1 م.ب`) أو قليلة الصفحات (افتراضي `15 صفحة`).
- **إدارة المجموعات (الرفوف):** إنشاء، إعادة تسمية، وحذف المجموعات مع عرض عدد الكتب في كل مجموعة.
- **التحديد المتعدد:** لنقل عدة كتب لمجموعة واحدة أو إضافتها للمفضلة أو حذفها دفعة واحدة.
- **خيارا الحذف الصريحان:** **إزالة من رفّ فقط** (يبقى ملف الـ PDF على هاتفك) أو **حذف من الهاتف نهائيًا**.
- توليد الأغلفة المصغّرة في طابور تسلسلي خفيف (صورة واحدة في المرة) مع زر لتنظيف ذاكرة الأغلفة (`Cache`).

---

## 🖍️ محرّك التظليل الذكي (`PdfLineDetector`)

بُني محرّك التظليل في **رفّ** بلغة Dart النقية ليكون **خفيفًا جدًا ودقيقًا على كل أنواع كتب PDF**:

| نوع الكتاب | كيف يعمل المحرّك؟ |
|---|---|
| **الكتب النصية وكتب الـ OCR** | تجميع الحروف مع **فلترة صارمة لمستطيلات الـ OCR الشاذة** (`Outliers`) و**دمج السطور المتداخلة** (`Pass 2 Vertical Fusion`) حتى لا تنقسم السطور العربية المشكّلة إلى طبقات مزدوجة. |
| **الكتب المصوّرة بدون OCR** | خوارزمية **Otsu's Automatic Binarization** + **Horizontal & Vertical Projection Profiles** لاكتشاف كل سطر وكلماته بصريًا، مع **حماية ذكية ضد خداع العلامات المائية النصية** (مثل `Twitter: @...` أو روابط المواقع في أسفل الصفحات المصوّرة). |
| **التحديد المؤقت الاحترافي** | بالضغط المطوّل في وضع القراءة العادي (على جميع الكتب سواء OCR أو مصوّرة!) يظهر تحديد ناعم موحّد يلتصق بحواف الكلمات مع شريط فوري للتحويل لتظليل دائم، إضافة ملاحظة، أو نسخ النص. |
| **التظليل الآلي أو الحر** | أداة قلم موحّدة تضم مربع اختيار (**«تظليل حر»** — غير مفعّل افتراضيًا للوضع الآلي المستقيم)، ألوان جاهزة + **عجلة ألوان `HSV`** تتذكّر آخر لون اخترته، و**نمط متعرّج عضوي اختياري** من الإعدادات يشبه التظليل اليدوي الحقيقي. |

---

## ⚡ الأداء للأجهزة الضعيفة والحديثة
- سقف لذاكرة صور الأغلفة المؤقتة (`48 MB` / `120` صورة) مع `cacheWidth: 320`.
- كاش **LRU** خفيف لنتائج تحليل السطور (آخر **3 صفحات** فقط).
- بصمة محتوى سريعة (`FileUtils.computeFastHash`) تقرأ أول وآخر `64 KB` فقط لمنع التكرار حتى مع الكتب الضخمة.
- بناء ملفات APK مقسّمة لكل معمارية (`--split-per-abi`).

---

## 🛠️ التقنيات المستخدمة والرخص
جميع المكتبات الأساسية مفتوحة المصدر ومجانية 100%:
- **Flutter & Dart** (BSD)
- **محرّك PDF:** [`pdfrx`](https://pub.dev/packages/pdfrx) / PDFium (MIT)
- **إدارة الحالة:** [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) (MIT)
- **قاعدة البيانات المحلية:** [`drift`](https://pub.dev/packages/drift) + SQLite (MIT)
- **الخط الرسمي:** `Thmanyah Sans` (مُضمّن محليًا للعمل بدون إنترنت)
- **إدارة الملفات والإعدادات:** `file_picker`, `path_provider`, `shared_preferences`, `wakelock_plus`, `crypto`, `image`, `intl`

---

## 💻 البناء من المصدر

```bash
# 1. جلب الحزم
flutter pub get

# 2. توليد ملفات Drift (عند تعديل قاعدة البيانات)
dart run build_runner build

# 3. التحقق من الكود والاختبارات
flutter analyze
flutter test

# 4. بناء ملفات Android Release APK مقسّمة لكل معمارية
flutter build apk --release --split-per-abi

# 5. بناء نسخة Linux Release
flutter build linux --release
```

---

## 🗺️ خارطة الطريق (Roadmap)
- [x] قارئ PDF سريع ومجاني بالكامل (Android / iOS / Linux / Tablets)
- [x] محرّك التظليل الذكي (`PdfLineDetector`: OCR + غير OCR + حماية العلامات المائية + الالتصاق بالكلمة)
- [x] التحديد المؤقت الاحترافي الموحّد + التظليل الحر + عجلة الألوان + النمط المتعرّج العضوي
- [x] الهوية البصرية الكاملة وأيقونات Android / iOS / Linux
- [ ] دعم صيغ الكتب والروايات الإضافية (**EPUB** و **TXT**)
- [ ] النسخ الاحتياطي والاستعادة المحلية لبيانات القراءة والعلامات والتظليلات (`JSON`)
- [ ] التحرير والنقر المباشر على التظليل داخل الصفحة لتعديل اللون أو الملاحظة أو الحذف

---

## English Summary

**Raff (رفّ)** is a **100% free, ad-free, offline-first PDF book reader** built with Flutter, **PDFium (`pdfrx`)**, **Riverpod**, and **Drift (SQLite)** — crafted to run smoothly across budget, modern, tablet, Android, iOS, and Linux devices.

Highlights:
- Full **Arabic (RTL)** & **English (LTR)** support with bundled **Thmanyah Sans** typography.
- **3 calm themes:** Paper Light, Sepia, and Night Dark + switchable Warm Wood & Ink Blue accents.
- **Smart Pure-Dart Highlight Engine (`PdfLineDetector`):** outlier-safe Arabic OCR band fusion, **Otsu horizontal/vertical projection** for scanned non-OCR PDFs (with 1-line watermark guard), **word-level snapping**, unified long-press temporary selection, freehand highlighter, organic hand-drawn style toggle, and an HSV color wheel.
- **Focus Mode** with Android Do Not Disturb integration, per-book margin crop, top reading progress strip with `maxReachedPage` smart exit prompt, collections, multi-select batch actions, dual delete choices, dedicated single-folder vs full-device scanning, and configurable import filters.
- Download device-specific release APKs from [GitHub Releases](https://github.com/mostafaYasserDev/Raff/releases/tag/v0.0.1).

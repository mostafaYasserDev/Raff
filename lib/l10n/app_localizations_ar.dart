// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'رفّ';

  @override
  String get appTagline => 'مكتبتك الهادئة، مجانية وبلا إعلانات';

  @override
  String get navLibrary => 'الرفّ';

  @override
  String get navSaved => 'العلامات';

  @override
  String get navFavorites => 'المفضلة';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get searchBooksHint => 'ابحث في كتبك أو المؤلفين...';

  @override
  String get continueReading => 'متابعة القراءة';

  @override
  String get allBooks => 'الكل';

  @override
  String get favorites => 'المفضلة';

  @override
  String get addShelf => 'رفّ جديد';

  @override
  String get create => 'إنشاء';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get save => 'حفظ';

  @override
  String get edit => 'تعديل';

  @override
  String get close => 'إغلاق';

  @override
  String get done => 'تم';

  @override
  String get undo => 'تراجع';

  @override
  String get copyText => 'نسخ';

  @override
  String get reset => 'إعادة ضبط';

  @override
  String get importPdf => 'إضافة كتاب';

  @override
  String get pickFiles => 'اختيار ملفات';

  @override
  String get scanFolder => 'فحص مجلد الكتب';

  @override
  String get scanDevice => 'فحص ملفات الجهاز';

  @override
  String get emptyLibraryTitle => 'رفّك ينتظر أول كتاب';

  @override
  String get emptyLibrarySubtitle =>
      'أضف ملفات كتب من جهازك أو حدّد مجلدًا واحدًا ليقرأه التطبيق تلقائيًا';

  @override
  String get readingSettings => 'إعدادات القراءة';

  @override
  String get tableOfContents => 'الفهرس';

  @override
  String get searchInBook => 'بحث في الكتاب';

  @override
  String get searchHintInBook => 'اكتب كلمة للبحث...';

  @override
  String get lightingMode => 'إضاءة القراءة';

  @override
  String get modeLight => 'ورقي';

  @override
  String get modeSepia => 'سيبيا';

  @override
  String get modeDark => 'ليلي';

  @override
  String get scrollMode => 'وضع التمرير';

  @override
  String get scrollVertical => 'عمودي';

  @override
  String get scrollHorizontal => 'أفقي';

  @override
  String get scrollFacing => 'صفحتان';

  @override
  String get readingDirection => 'اتجاه القراءة';

  @override
  String get directionRtl => 'من اليمين إلى اليسار';

  @override
  String get directionLtr => 'من اليسار إلى اليمين';

  @override
  String get brightness => 'السطوع';

  @override
  String get contrast => 'التباين';

  @override
  String get sleepTimer => 'مؤقت النوم وراحة العين';

  @override
  String get sleepTimerOff => 'إيقاف';

  @override
  String get paperPageTurn => 'تأثير التقليب الورقي';

  @override
  String get paperPageTurnDesc =>
      'يحاكي تقليب صفحات الكتاب الورقي في القراءة الأفقية';

  @override
  String get highlightSaved => 'تم حفظ التظليل';

  @override
  String get highlightRemoved => 'تم حذف التظليل';

  @override
  String get bookmarkAdded => 'تم حفظ العلامة المرجعية';

  @override
  String get bookmarkRemoved => 'تمت إزالة العلامة المرجعية';

  @override
  String get eraser => 'ممحاة';

  @override
  String get quoteCard => 'بطاقة اقتباس';

  @override
  String get editHighlight => 'تعديل التظليل';

  @override
  String get language => 'اللغة';

  @override
  String get appearance => 'المظهر والهوية';

  @override
  String get readingStats => 'إحصائيات القراءة';

  @override
  String get catAppearance => 'المظهر والهوية';

  @override
  String get catReading => 'القراءة والعرض';

  @override
  String get catStorage => 'التخزين والفلاتر';

  @override
  String get catBackup => 'النسخ الاحتياطي والمزامنة';

  @override
  String get catAbout => 'عن تطبيق رفّ';

  @override
  String get supportRaff => 'ادعم استمرار رفّ';

  @override
  String get readLater => 'القراءة لاحقًا';

  @override
  String get shareBook => 'مشاركة الكتاب';

  @override
  String get aboutDescription =>
      'قارئ كتب مجاني 100%، بلا إعلانات وبلا تتبع. مصمم ليعمل بسلاسة على جميع الأجهزة الضعيفة والحديثة.';

  @override
  String pageOf(int current, int total) {
    return 'صفحة $current من $total';
  }
}

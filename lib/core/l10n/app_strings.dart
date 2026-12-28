import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';

class AppStrings {
  const AppStrings(this.localeCode);

  final String localeCode;
  bool get isArabic => localeCode == 'ar';

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings(code == 'en' ? 'en' : 'ar');
  }

  // Brand
  String get appName => isArabic ? 'رفّ' : 'Raff';
  String get appTagline => isArabic
      ? 'مكتبتك الهادئة، مجانية وبلا إعلانات'
      : 'Your calm, free & ad-free book shelf';

  // Navigation
  String get navLibrary => isArabic ? 'الرفّ' : 'Shelf';
  String get navSaved => isArabic ? 'العلامات' : 'Saved';
  String get navSettings => isArabic ? 'الإعدادات' : 'Settings';

  // Library
  String get searchBooksHint =>
      isArabic ? 'ابحث في كتبك أو المؤلفين...' : 'Search books or authors...';
  String get continueReading => isArabic ? 'متابعة القراءة' : 'Continue Reading';
  String get allBooks => isArabic ? 'الكل' : 'All';
  String get favorites => isArabic ? 'المفضلة' : 'Favorites';
  String get addShelf => isArabic ? 'رفّ جديد' : 'New Shelf';
  String get shelfNameHint =>
      isArabic ? 'مثال: روايات، دراسة، فكر...' : 'e.g. Novels, Study...';
  String get create => isArabic ? 'إنشاء' : 'Create';
  String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  String get delete => isArabic ? 'حذف' : 'Delete';
  String get save => isArabic ? 'حفظ' : 'Save';
  String get edit => isArabic ? 'تعديل' : 'Edit';
  String get close => isArabic ? 'إغلاق' : 'Close';
  String get done => isArabic ? 'تم' : 'Done';
  String get importPdf => isArabic ? 'إضافة كتاب' : 'Add Book';
  String get pickFiles => isArabic ? 'اختيار ملفات PDF' : 'Pick PDF files';
  String get scanFolder =>
      isArabic ? 'فحص مجلد الكتب' : 'Scan books folder';
  String get scanDevice =>
      isArabic ? 'فحص ملفات الجهاز' : 'Scan device storage';
  String get emptyLibraryTitle =>
      isArabic ? 'رفّك ينتظر أول كتاب' : 'Your shelf awaits its first book';
  String get emptyLibrarySubtitle => isArabic
      ? 'أضف ملفات PDF من جهازك أو حدّد مجلدًا واحدًا ليقرأه التطبيق تلقائيًا'
      : 'Import PDF files or choose a single folder for Raff to organize';
  String get chooseDedicatedFolder =>
      isArabic ? 'اختيار مجلد الكتب' : 'Choose Books Folder';
  String get scanningProgress =>
      isArabic ? 'جاري البحث عن كتب PDF...' : 'Scanning for PDF books...';
  String booksAdded(int count) => isArabic
      ? (count == 0
          ? 'لم يتم العثور على كتب جديدة'
          : count == 1
              ? 'تمت إضافة كتاب واحد'
              : 'تمت إضافة $count كتب')
      : (count == 0 ? 'No new books found' : '$count book(s) added');

  String get sortRecentRead => isArabic ? 'الأحدث قراءةً' : 'Recently read';
  String get sortRecentlyAdded => isArabic ? 'المضاف حديثًا' : 'Recently added';
  String get sortTitle => isArabic ? 'العنوان' : 'Title';
  String get sortProgress => isArabic ? 'نسبة التقدم' : 'Progress';

  String pageOf(int current, int total) =>
      isArabic ? 'صفحة $current من $total' : 'Page $current of $total';
  String pagesCount(int total) => isArabic ? '$total صفحة' : '$total pages';
  String get completed => isArabic ? 'مكتمل' : 'Completed';
  String get removeFromLibrary =>
      isArabic ? 'إزالة من الرفّ' : 'Remove from shelf';
  String get deleteConfirmTitle =>
      isArabic ? 'إزالة الكتاب؟' : 'Remove book?';
  String get deleteConfirmBody => isArabic
      ? 'سيتم حذف الكتاب مع علاماته ومظلّلاته من رفّك. (الملف الأصلي على جهازك يبقى محفوظًا إذا اخترت وضع المرجع)'
      : 'This removes the book, its bookmarks, and highlights from your shelf.';
  String get moveToShelf => isArabic ? 'نقل إلى رفّ' : 'Move to shelf';
  String get noShelf => isArabic ? 'بدون رفّ' : 'No shelf';
  String get addToFavorites =>
      isArabic ? 'إضافة للمفضلة' : 'Add to favorites';
  String get removeFromFavorites =>
      isArabic ? 'إزالة من المفضلة' : 'Remove from favorites';

  // Import Mode Choice
  String get importModeTitle =>
      isArabic ? 'طريقة حفظ الكتب' : 'How to store imported books';
  String get importModeCopy =>
      isArabic ? 'نسخ داخل التطبيق' : 'Copy into app';
  String get importModeCopyDesc => isArabic
      ? 'يضمن بقاء الكتاب حتى لو حُذف من مجلد التنزيلات'
      : 'Keeps the book safe even if deleted from Downloads';
  String get importModeRef =>
      isArabic ? 'الاحتفاظ بالمرجع فقط' : 'Keep link only';
  String get importModeRefDesc => isArabic
      ? 'يوفر مساحة التخزين ويقرأ الملف من مكانه الحالي'
      : 'Saves storage space by reading the original file';

  // Source Mode Choice
  String get sourceModeTitle =>
      isArabic ? 'مصدر قراءة الكتب' : 'Library source mode';
  String get sourceManual => isArabic ? 'إضافة يدوية فقط' : 'Manual only';
  String get sourceManualDesc => isArabic
      ? 'أعلى خصوصية: لا يفحص التطبيق أي مجلد'
      : 'Highest privacy: never scans folders automatically';
  String get sourceSingleFolder =>
      isArabic ? 'مجلد واحد للكتب' : 'Single dedicated folder';
  String get sourceSingleFolderDesc => isArabic
      ? 'منظّم وخاص: يقرأ ملفات PDF داخل مجلد تختاره فقط'
      : 'Organized & private: reads PDFs only from one chosen folder';
  String get sourceFullDevice =>
      isArabic ? 'فحص الجهاز بالكامل' : 'Full device scan';
  String get sourceFullDeviceDesc => isArabic
      ? 'يعثر على كل ملفات PDF داخل مجلداتك العامة'
      : 'Finds all PDF files across your standard storage folders';

  // Reader
  String get searchInBook => isArabic ? 'بحث في الكتاب' : 'Search in book';
  String get searchHintInBook =>
      isArabic ? 'اكتب كلمة للبحث...' : 'Type a word to search...';
  String get noSearchResults =>
      isArabic ? 'لا توجد نتائج' : 'No results found';
  String get tableOfContents => isArabic ? 'الفهرس' : 'Contents';
  String get noOutline => isArabic
      ? 'لا يحتوي هذا الكتاب على فهرس'
      : 'No table of contents available';
  String get readingSettings =>
      isArabic ? 'إعدادات القراءة' : 'Reading settings';
  String get scrollMode => isArabic ? 'وضع التمرير' : 'Scroll mode';
  String get scrollVertical => isArabic ? 'عمودي' : 'Vertical';
  String get scrollHorizontal => isArabic ? 'أفقي' : 'Horizontal';
  String get scrollFacing => isArabic ? 'صفحتان' : 'Facing';
  String get readingDirection => isArabic ? 'اتجاه القراءة' : 'Direction';
  String get directionRtl => isArabic ? 'يمين ← يسار' : 'Right to Left';
  String get directionLtr => isArabic ? 'يسار → يمين' : 'Left to Right';
  String get lightingMode => isArabic ? 'إضاءة القراءة' : 'Lighting';
  String get modeLight => isArabic ? 'ورقي' : 'Paper';
  String get modeSepia => isArabic ? 'سيبيا' : 'Sepia';
  String get modeDark => isArabic ? 'ليلي' : 'Night';
  String get keepScreenAwake =>
      isArabic ? 'إبقاء الشاشة مضاءة' : 'Keep screen awake';
  String get bookmarkAdded =>
      isArabic ? 'تم حفظ العلامة المرجعية' : 'Bookmark saved';
  String get bookmarkRemoved =>
      isArabic ? 'تمت إزالة العلامة المرجعية' : 'Bookmark removed';
  String get addBookmarkNote =>
      isArabic ? 'إضافة علامة مع ملاحظة' : 'Bookmark with note';
  String get noteHint =>
      isArabic ? 'ملاحظة قصيرة (اختياري)...' : 'Short note (optional)...';
  String get highlightText => isArabic ? 'تظليل النص' : 'Highlight';
  String get highlightSaved =>
      isArabic ? 'تم حفظ التظليل' : 'Highlight saved';
  String get highlightRemoved =>
      isArabic ? 'تم حذف التظليل' : 'Highlight deleted';
  String get pickHighlightColor =>
      isArabic ? 'اختر لون التظليل' : 'Choose highlight color';
  String get addHighlight => isArabic ? 'إضافة تظليل' : 'Add highlight';
  String get copyText => isArabic ? 'نسخ' : 'Copy';
  String get textCopied => isArabic ? 'تم نسخ النص' : 'Text copied';
  String get fileMissingTitle =>
      isArabic ? 'تعذّر العثور على الملف' : 'File not found';
  String get fileMissingBody => isArabic
      ? 'ربما نُقل الملف أو حُذف من الجهاز. أعد استيراده أو اختر وضع النسخ داخل التطبيق.'
      : 'The file may have been moved or deleted. Re-import it or switch to copy mode.';

  // Saved Tab
  String get tabBookmarks => isArabic ? 'العلامات' : 'Bookmarks';
  String get tabHighlights => isArabic ? 'المظلّلات' : 'Highlights';
  String get tabFavorites => isArabic ? 'المفضلة' : 'Favorites';
  String get emptyBookmarks => isArabic
      ? 'لا توجد علامات مرجعية بعد'
      : 'No bookmarks saved yet';
  String get emptyHighlights => isArabic
      ? 'حدّد أي نص داخل الكتاب لتظليله والرجوع إليه هنا'
      : 'Select text inside a book to highlight it here';
  String get emptyFavorites => isArabic
      ? 'أضف كتبك المفضلة للوصول السريع إليها'
      : 'Mark books as favorites for quick access';

  // Settings
  String get appearance => isArabic ? 'المظهر والهوية' : 'Appearance';
  String get themePalette => isArabic ? 'لون الخلفية' : 'Background theme';
  String get accentColor => isArabic ? 'اللون المميز' : 'Accent color';
  String get accentWood => isArabic ? 'بني خشبي' : 'Warm Wood';
  String get accentInk => isArabic ? 'أزرق حبري' : 'Ink Blue';
  String get language => isArabic ? 'اللغة' : 'Language';
  String get arabic => 'العربية';
  String get english => 'English';
  String get storageAndPrivacy =>
      isArabic ? 'التخزين والخصوصية' : 'Storage & Privacy';
  String get clearCoverCache =>
      isArabic ? 'تنظيف ذاكرة الأغلفة' : 'Clear cover cache';
  String get cacheCleared =>
      isArabic ? 'تم تنظيف ذاكرة الأغلفة بنجاح' : 'Cover cache cleared';
  String get readingDefaults =>
      isArabic ? 'إعدادات القراءة الافتراضية' : 'Reading defaults';
  String get aboutApp => isArabic ? 'عن تطبيق رفّ' : 'About Raff';
  String get aboutDescription => isArabic
      ? 'قارئ كتب مجاني 100%، بلا إعلانات وبلا تتبع. مصمم ليعمل بسلاسة على جميع الأجهزة الضعيفة والحديثة.'
      : '100% free, ad-free, privacy-first book reader crafted for smooth reading on all devices.';
  String get futureFormatsNote => isArabic
      ? 'مبني حاليًا لملفات PDF عبر PDFium، وبُنيت معماريته لدعم EPUB و TXT لاحقًا.'
      : 'Currently powered by PDFium for PDF, architected for EPUB & TXT expansion.';
  String get dedicatedFolderLabel =>
      isArabic ? 'المجلد المخصّص' : 'Dedicated folder';
  String get notSelected => isArabic ? 'لم يُحدّد بعد' : 'Not selected yet';
  String get scanNow => isArabic ? 'فحص الآن' : 'Scan now';

  // v2 Features
  String get organicHighlights =>
      isArabic ? 'تظليل متعرّج (يدوي)' : 'Hand-drawn wobbly highlights';
  String get organicHighlightsDesc => isArabic
      ? 'يضيف تعرّجات عشوائية هادئة للتظليل الآلي ليبدو كقلم حقيقي'
      : 'Adds subtle organic wobble to text highlights like a real marker';
  String get freehandHighlight =>
      isArabic ? 'تظليل حر' : 'Freehand highlight';
  String get freehandLabel => isArabic ? 'تظليل يدوي' : 'Freehand highlight';
  String get autoSnapHighlightLabel =>
      isArabic ? 'تظليل سطر (مُصوّر)' : 'Line highlight';
  String get freehandHint => isArabic
      ? 'اسحب فوق السطر للتظليل الآلي، أو فعّل «تظليل حر» للرسم اليدوي'
      : 'Drag over a line to auto-highlight, or check Freehand to draw freely';
  String get colorWheelTitle => isArabic ? 'عجلة الألوان' : 'Color wheel';
  String get chooseColor => isArabic ? 'اختيار' : 'Choose';
  String get highlightPreviewSample =>
      isArabic ? 'معاينة لون التظليل فوق النص' : 'Sample highlighted line';
  String get undo => isArabic ? 'تراجع' : 'Undo';
  String get focusMode => isArabic ? 'وضع التركيز' : 'Focus mode';
  String get focusModeDnd =>
      isArabic ? 'إيقاف إشعارات الهاتف تلقائيًا' : 'Silence phone notifications';
  String get focusModeDndDesc => isArabic
      ? 'يفعّل عدم الإزعاج على Android أثناء القراءة (يتطلب إذنًا لمرة واحدة)'
      : 'Enables Android Do Not Disturb while reading (one-time permission)';
  String get grantDndPermission =>
      isArabic ? 'منح الإذن' : 'Grant permission';
  String get showTopProgressStrip =>
      isArabic ? 'شريط النسبة العلوي' : 'Top progress strip';
  String get showTopProgressStripDesc => isArabic
      ? 'يبقي شريطًا رفيعًا ونسبة القراءة % ظاهرين أعلى الصفحة'
      : 'Keeps a slim reading progress bar and % visible at the top';
  String get marginCrop => isArabic ? 'قص الهوامش البيضاء' : 'Crop page margins';
  String get marginCropOff => isArabic ? 'إيقاف' : 'Off';
  String get maxPageDialogTitle =>
      isArabic ? 'أين تريد حفظ مكان القراءة؟' : 'Save reading position?';
  String maxPageDialogBody(int maxPage, int currentPage) => isArabic
      ? 'وصلت سابقًا إلى صفحة $maxPage، وأنت الآن عند صفحة $currentPage.'
      : 'You previously reached page $maxPage, and you are now on page $currentPage.';
  String saveCurrentPage(int page) =>
      isArabic ? 'حفظ الحالية ($page)' : 'Save current ($page)';
  String saveMaxPage(int page) =>
      isArabic ? 'الاحتفاظ بالأقصى ($page)' : 'Keep furthest ($page)';

  // Delete 2 options
  String get deleteChoiceTitle =>
      isArabic ? 'كيف تريد إزالة الكتاب؟' : 'How would you like to remove it?';
  String deleteChoiceTitleMultiple(int count) => isArabic
      ? 'إزالة $count كتب'
      : 'Remove $count books';
  String get removeFromAppOnly =>
      isArabic ? 'إزالة من رفّ فقط' : 'Remove from Raff only';
  String get removeFromAppOnlyDesc => isArabic
      ? 'يُحذف من المكتبة والعلامات، ويبقى الملف الأصلي على هاتفك'
      : 'Removes from library & notes, keeps original PDF on device';
  String get deleteFromDevice =>
      isArabic ? 'حذف من الهاتف نهائيًا' : 'Delete from device permanently';
  String get deleteFromDeviceDesc => isArabic
      ? 'يحذف الكتاب وملف الـ PDF الفعلي من مساحة التخزين تمامًا'
      : 'Deletes the book and the actual PDF file permanently';

  // Multi-select
  String get selectBooks => isArabic ? 'تحديد' : 'Select';
  String get selectAll => isArabic ? 'تحديد الكل' : 'Select all';
  String selectedCount(int count) =>
      isArabic ? 'تم تحديد $count' : '$count selected';
  String get renameShelf => isArabic ? 'إعادة تسمية المجموعة' : 'Rename collection';
  String get deleteShelf => isArabic ? 'حذف المجموعة' : 'Delete collection';
  String get deleteShelfConfirm => isArabic
      ? 'سيتم حذف المجموعة فقط وتبقى جميع كتبها في الرفّ.'
      : 'Only the collection will be deleted; books remain in your shelf.';
  String get collections => isArabic ? 'المجموعات' : 'Collections';

  // Import filters
  String get importFilters =>
      isArabic ? 'فلاتر استيراد الكتب' : 'Import filters';
  String get filterMinSize =>
      isArabic ? 'تجاهل الملفات الصغيرة' : 'Ignore small files';
  String filterMinSizeValue(double mb) => isArabic
      ? 'أقل من ${mb.toStringAsFixed(mb % 1 == 0 ? 0 : 1)} م.ب'
      : 'Smaller than ${mb.toStringAsFixed(mb % 1 == 0 ? 0 : 1)} MB';
  String get filterMinPages =>
      isArabic ? 'تجاهل الملفات قليلة الصفحات' : 'Ignore short PDFs';
  String filterMinPagesValue(int pages) =>
      isArabic ? 'أقل من $pages صفحة' : 'Fewer than $pages pages';
  String booksAddedWithSkipped(int added, int skipped) => isArabic
      ? (skipped > 0
          ? 'تمت إضافة $added كتاب (وتم تجاهل $skipped بالفلتر)'
          : booksAdded(added))
      : (skipped > 0
          ? '$added added ($skipped skipped by filters)'
          : booksAdded(added));

  String sortLabel(LibrarySortOrder order) {
    switch (order) {
      case LibrarySortOrder.recentRead:
        return sortRecentRead;
      case LibrarySortOrder.recentlyAdded:
        return sortRecentlyAdded;
      case LibrarySortOrder.title:
        return sortTitle;
      case LibrarySortOrder.progress:
        return sortProgress;
    }
  }
}

final stringsProvider = Provider.family<AppStrings, String>((ref, code) {
  return AppStrings(code);
});

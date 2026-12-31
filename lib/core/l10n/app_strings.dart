import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/l10n/app_localizations.dart';

class AppStrings {
  const AppStrings(this.localeCode);

  final String localeCode;
  bool get isArabic => localeCode == 'ar';

  static const List<({String code, String label})> supportedLanguageOptions = [
    (code: 'ar', label: 'العربية'),
    (code: 'en', label: 'English'),
    (code: 'de', label: 'Deutsch'),
    (code: 'fr', label: 'Français'),
    (code: 'es', label: 'Español'),
    (code: 'tr', label: 'Türkçe'),
    (code: 'id', label: 'Bahasa Indonesia'),
    (code: 'pt', label: 'Português'),
  ];

  static const Set<String> _supportedCodes = {
    'ar',
    'en',
    'de',
    'fr',
    'es',
    'tr',
    'id',
    'pt',
  };

  static String languageName(String code) {
    for (final opt in supportedLanguageOptions) {
      if (opt.code == code) return opt.label;
    }
    return 'العربية';
  }

  AppLocalizations get _l10n => lookupAppLocalizations(
    Locale(_supportedCodes.contains(localeCode) ? localeCode : 'en'),
  );

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings(_supportedCodes.contains(code) ? code : 'en');
  }

  // Brand (backed by official ARB / AppLocalizations)
  String get appName => _l10n.appName;
  String get appTagline => _l10n.appTagline;

  // Navigation
  String get navLibrary => _l10n.navLibrary;
  String get navSaved => _l10n.navSaved;
  String get navSettings => _l10n.navSettings;

  // Library
  String get searchBooksHint => _l10n.searchBooksHint;
  String get continueReading => _l10n.continueReading;
  String get allBooks => _l10n.allBooks;
  String get favorites => _l10n.favorites;
  String get addShelf => _l10n.addShelf;
  String get shelfNameHint =>
      isArabic ? 'مثال: روايات، دراسة، فكر...' : 'e.g. Novels, Study...';
  String get create => _l10n.create;
  String get cancel => _l10n.cancel;
  String get delete => _l10n.delete;
  String get save => _l10n.save;
  String get edit => _l10n.edit;
  String get close => _l10n.close;
  String get done => _l10n.done;
  String get importPdf => _l10n.importPdf;
  String get pickFiles => _l10n.pickFiles;
  String get scanFolder => _l10n.scanFolder;
  String get scanDevice => _l10n.scanDevice;
  String get emptyLibraryTitle => _l10n.emptyLibraryTitle;
  String get emptyLibrarySubtitle => _l10n.emptyLibrarySubtitle;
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

  String pageOf(int current, int total) => _l10n.pageOf(current, total);
  String pagesCount(int total) => isArabic ? '$total صفحة' : '$total pages';
  String get completed => isArabic ? 'مكتمل' : 'Completed';
  String get removeFromLibrary =>
      isArabic ? 'إزالة من الرفّ' : 'Remove from shelf';
  String get deleteConfirmTitle => isArabic ? 'إزالة الكتاب؟' : 'Remove book?';
  String get deleteConfirmBody => isArabic
      ? 'سيتم حذف الكتاب مع علاماته ومظلّلاته من رفّك. (الملف الأصلي على جهازك يبقى محفوظًا إذا اخترت وضع المرجع)'
      : 'This removes the book, its bookmarks, and highlights from your shelf.';
  String get moveToShelf => isArabic ? 'نقل إلى رفّ' : 'Move to shelf';
  String get noShelf => isArabic ? 'بدون رفّ' : 'No shelf';
  String get addToFavorites => isArabic ? 'إضافة للمفضلة' : 'Add to favorites';
  String get removeFromFavorites =>
      isArabic ? 'إزالة من المفضلة' : 'Remove from favorites';

  // Import Mode Choice
  String get importModeTitle =>
      isArabic ? 'طريقة حفظ الكتب' : 'How to store imported books';
  String get importModeCopy => isArabic ? 'نسخ داخل التطبيق' : 'Copy into app';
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
  String get searchInBook => _l10n.searchInBook;
  String get searchHintInBook => _l10n.searchHintInBook;
  String get noSearchResults => isArabic ? 'لا توجد نتائج' : 'No results found';
  String get tableOfContents => _l10n.tableOfContents;
  String get noOutline => isArabic
      ? 'لا يحتوي هذا الكتاب على فهرس'
      : 'No table of contents available';
  String get readingSettings => _l10n.readingSettings;
  String get scrollMode => _l10n.scrollMode;
  String get scrollVertical => _l10n.scrollVertical;
  String get scrollHorizontal => _l10n.scrollHorizontal;
  String get scrollFacing => _l10n.scrollFacing;
  String get readingDirection => _l10n.readingDirection;
  String get directionRtl => _l10n.directionRtl;
  String get directionLtr => _l10n.directionLtr;
  String get lightingMode => _l10n.lightingMode;
  String get modeLight => _l10n.modeLight;
  String get modeSepia => _l10n.modeSepia;
  String get modeDark => _l10n.modeDark;
  String get keepScreenAwake =>
      isArabic ? 'إبقاء الشاشة مضاءة' : 'Keep screen awake';
  String get bookmarkAdded => _l10n.bookmarkAdded;
  String get bookmarkRemoved => _l10n.bookmarkRemoved;
  String get addBookmarkNote =>
      isArabic ? 'إضافة علامة مع ملاحظة' : 'Bookmark with note';
  String get noteHint =>
      isArabic ? 'ملاحظة قصيرة (اختياري)...' : 'Short note (optional)...';
  String get highlightText => isArabic ? 'تظليل النص' : 'Highlight';
  String get highlightSaved => _l10n.highlightSaved;
  String get highlightRemoved => _l10n.highlightRemoved;
  String get pickHighlightColor =>
      isArabic ? 'اختر لون التظليل' : 'Choose highlight color';
  String get addHighlight => isArabic ? 'إضافة تظليل' : 'Add highlight';
  String get copyText => _l10n.copyText;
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
  String get emptyBookmarks =>
      isArabic ? 'لا توجد علامات مرجعية بعد' : 'No bookmarks saved yet';
  String get emptyHighlights => isArabic
      ? 'حدّد أي نص داخل الكتاب لتظليله والرجوع إليه هنا'
      : 'Select text inside a book to highlight it here';
  String get emptyFavorites => isArabic
      ? 'أضف كتبك المفضلة للوصول السريع إليها'
      : 'Mark books as favorites for quick access';

  // Settings
  String get appearance => _l10n.appearance;
  String get themePalette => isArabic ? 'لون الخلفية' : 'Background theme';
  String get accentColor => isArabic ? 'اللون المميز' : 'Accent color';
  String get accentWood => isArabic ? 'بني خشبي' : 'Warm Wood';
  String get accentInk => isArabic ? 'أزرق حبري' : 'Ink Blue';
  String get language => _l10n.language;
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
  String get aboutDescription => _l10n.aboutDescription;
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
  String get freehandHighlight => isArabic ? 'تظليل حر' : 'Freehand highlight';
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
  String get undo => _l10n.undo;
  String get focusMode => isArabic ? 'وضع التركيز' : 'Focus mode';
  String get focusModeDnd => isArabic
      ? 'إيقاف إشعارات الهاتف تلقائيًا'
      : 'Silence phone notifications';
  String get focusModeDndDesc => isArabic
      ? 'يفعّل عدم الإزعاج على Android أثناء القراءة (يتطلب إذنًا لمرة واحدة)'
      : 'Enables Android Do Not Disturb while reading (one-time permission)';
  String get grantDndPermission => isArabic ? 'منح الإذن' : 'Grant permission';
  String get showTopProgressStrip =>
      isArabic ? 'شريط النسبة العلوي' : 'Top progress strip';
  String get showTopProgressStripDesc => isArabic
      ? 'يبقي شريطًا رفيعًا ونسبة القراءة % ظاهرين أعلى الصفحة'
      : 'Keeps a slim reading progress bar and % visible at the top';
  String get marginCrop =>
      isArabic ? 'قص الهوامش البيضاء' : 'Crop page margins';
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
  String deleteChoiceTitleMultiple(int count) =>
      isArabic ? 'إزالة $count كتب' : 'Remove $count books';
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
  String booksRemovedAppOnly(int count) => isArabic
      ? (count == 1 ? 'تمت إزالة الكتاب من رفّ' : 'تمت إزالة $count كتب من رفّ')
      : (count == 1
            ? 'Book removed from Raff'
            : '$count books removed from Raff');
  String booksDeletedFromDevice(int count) => isArabic
      ? (count == 1
            ? 'سيتم حذف الكتاب من الهاتف خلال 3 ثوانٍ'
            : 'سيتم حذف $count كتب من الهاتف خلال 3 ثوانٍ')
      : (count == 1
            ? 'Deleting book from device in 3s'
            : 'Deleting $count books from device in 3s');

  // Multi-select
  String get selectBooks => isArabic ? 'تحديد' : 'Select';
  String get selectAll => isArabic ? 'تحديد الكل' : 'Select all';
  String selectedCount(int count) =>
      isArabic ? 'تم تحديد $count' : '$count selected';
  String get renameShelf =>
      isArabic ? 'إعادة تسمية المجموعة' : 'Rename collection';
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
  String get readingNow => isArabic ? 'أقرأ الآن' : 'Reading now';
  String get showBookCovers =>
      isArabic ? 'إظهار أغلفة الكتب' : 'Show book covers';
  String get spineStyleTitle =>
      isArabic ? 'نمط كعب الكتاب' : 'Book spine style';

  String spineStyleName(SpineStyle style) {
    return switch (style) {
      SpineStyle.coverColor => isArabic ? 'لَوْن الغلاف' : 'Cover Hue',
      SpineStyle.linenSeries => isArabic ? 'سلسلة الكتّان' : 'Linen Series',
      SpineStyle.frostedWash => isArabic ? 'طيف الغلاف' : 'Frosted Wash',
      SpineStyle.classicLeather =>
        isArabic ? 'التجليد التراثي' : 'Classic Leather',
      SpineStyle.sewnArchive => isArabic ? 'الأرشيف الورقي' : 'Sewn Archive',
      SpineStyle.halfCloth => isArabic ? 'نصف القماش' : 'Half-Cloth',
    };
  }

  String spineStyleDesc(SpineStyle style) {
    return switch (style) {
      SpineStyle.coverColor =>
        isArabic
            ? 'يُستخرج لون كل كعب تلقائيًا من متوسط لون غلافه الحقيقي'
            : 'Each spine takes a balanced hue extracted from its cover',
      SpineStyle.linenSeries =>
        isArabic
            ? 'أكعاب كتّانية موحّدة بشريط لوني مميّز من لون كل كتاب'
            : 'Uniform linen spines marked by top & bottom cover-hue bands',
      SpineStyle.frostedWash =>
        isArabic
            ? 'طيف ضبابي ناعم من الغلاف خلف طبقة داكنة هادئة'
            : 'Soft blurred cover wash behind a calm dark scrim',
      SpineStyle.classicLeather =>
        isArabic
            ? 'جلد طبيعي مشرّب بالغلاف بأربطة بارزة ورقعة عنوان مذهّبة'
            : 'Cover-infused leather binding with raised cords & gilt plate',
      SpineStyle.sewnArchive =>
        isArabic
            ? 'كعب ورقي دافئ مع خيوط تجليد متقطّعة ورقم عدد الصفحات'
            : 'Warm paper spine with stitched lines & catalog page number',
      SpineStyle.halfCloth =>
        isArabic
            ? 'ثلث علوي بلون الغلاف وثلثان كتّانيان يفصلهما خط نحاسي'
            : 'Top third in cover hue, lower two-thirds in warm linen',
    };
  }

  String get stopScan => isArabic ? 'إيقاف' : 'Stop';
  String scanningProgressCount(int current, int total) => isArabic
      ? 'جاري إضافة الكتب... $current من $total'
      : 'Adding books... $current of $total';
  String scanCancelledMsg(int added) =>
      isArabic ? 'تم الإيقاف — أُضيف $added كتاب' : 'Stopped — $added added';
  String pageShortOf(int current, int total) =>
      isArabic ? 'ص $current من $total' : 'p. $current of $total';

  String get sortCustom => isArabic ? 'الترتيب الحرّ' : 'Custom order';
  String get pinBook => isArabic ? 'تثبيت في مكانه' : 'Pin in place';
  String get unpinBook => isArabic ? 'إلغاء التثبيت' : 'Unpin book';
  String get bookPinnedLocked => isArabic
      ? 'الكتاب مثبّت — فكّ التثبيت لتحريكه'
      : 'Book is pinned — unpin to move it';

  // Settings Hub & .raff Backup
  String get appThemeLight => isArabic ? 'فاتح' : 'Light';
  String get appThemeDark => isArabic ? 'داكن' : 'Dark';
  String get appThemeSystem => isArabic ? 'تلقائي' : 'Auto';
  String get supportRaff => _l10n.supportRaff;
  String get supportRaffDesc => isArabic
      ? 'رفّ مجاني دائمًا بلا إعلانات. دعمك الهادئ يبقيه مستمرًا ومتطورًا.'
      : 'Raff is free forever with no ads. Your support keeps it growing.';
  String get localBackupHubTitle =>
      isArabic ? 'رفّ — الحفظ المحلي والمزامنة' : 'Raff — Local Backup & Sync';
  String get localBackupHubSubtitle => isArabic
      ? 'نسخة .raff مشفّرة بالكامل (Argon2id + XChaCha20)'
      : 'Encrypted .raff archive (Argon2id + XChaCha20)';
  String get catAppearance => isArabic ? 'التخصيص والمظهر' : 'Appearance';
  String get catAppearanceDesc => isArabic
      ? 'اللغة، اللون المميز، الأغلفة، ونمط كعب الكتاب'
      : 'Language, accent color, covers, and spine style';
  String get catReading => isArabic ? 'القراءة والصفحات' : 'Reading & Pages';
  String get catReadingDesc => isArabic
      ? 'إضاءة صفحات الكتاب، الاتجاه، التمرير، والتظليل'
      : 'Book page lighting, direction, scroll, and highlights';
  String get catStorage => isArabic ? 'المكتبة والتخزين' : 'Library & Storage';
  String get catStorageDesc => isArabic
      ? 'مصدر الكتب، المجلد، فلاتر الاستيراد، وذاكرة الأغلفة'
      : 'Book source, folder, import filters, and cover cache';
  String get catBackup =>
      isArabic ? 'النسخ والمزامنة (.raff)' : 'Backup & Sync (.raff)';
  String get catBackupDesc => isArabic
      ? 'تصدير واستعادة ملف مشفّر بين أجهزتك'
      : 'Export & restore an encrypted archive across devices';
  String get catAbout => isArabic ? 'عن تطبيق رفّ' : 'About Raff';
  String get catAboutDesc => isArabic
      ? 'الإصدار، الخصوصية، وروابط المشروع والدعم'
      : 'Version, privacy, and project links';
  String get bookPageLighting =>
      isArabic ? 'إضاءة صفحات الكتاب' : 'Book page lighting';
  String get bookPageLightingDesc => isArabic
      ? 'تؤثّر على صفحات الكتاب داخل القارئ فقط'
      : 'Applies to PDF pages inside the reader only';
  String get exportBackupTitle =>
      isArabic ? 'تصدير نسخة احتياطية (.raff)' : 'Export backup (.raff)';
  String get importBackupTitle =>
      isArabic ? 'استعادة نسخة احتياطية (.raff)' : 'Restore backup (.raff)';
  String get passphraseHint =>
      isArabic ? 'كلمة مرور (اختياري)' : 'Passphrase (optional)';
  String get passphraseRecommendNote => isArabic
      ? 'إذا أردت ألّا يفتح أي شخص ملاحظاتك وتظليلاتك، فضع كلمة مرور قوية لحماية مشفّرة كاملة لا تُفتح إلا بها.'
      : 'For full privacy so nobody can open your notes or highlights, set a strong passphrase.';
  String get backupSavedSuccess => isArabic
      ? 'تم حفظ نسخة .raff المشفّرة بنجاح'
      : 'Encrypted .raff backup saved';
  String get backupWrongPassword => isArabic
      ? 'كلمة المرور غير صحيحة أو الملف معدّل'
      : 'Incorrect passphrase or tampered file';
  String get backupInvalidFile => isArabic
      ? 'الملف غير صالح أو ليس نسخة .raff'
      : 'Invalid file or unsupported .raff archive';
  String get linkCopied => isArabic ? 'تم نسخ الرابط' : 'Link copied';

  // Read Later & Share
  String get readLater => _l10n.readLater;
  String get addToReadLater =>
      isArabic ? 'حفظ للقراءة لاحقًا' : 'Save for later';
  String get removeFromReadLater =>
      isArabic ? 'إزالة من القراءة لاحقًا' : 'Remove from read later';
  String get shareBook => _l10n.shareBook;
  String get addedToReadLater =>
      isArabic ? 'أُضيف إلى القراءة لاحقًا' : 'Added to Read later';
  String get removedFromReadLater =>
      isArabic ? 'أُزيل من القراءة لاحقًا' : 'Removed from Read later';

  // Reader Tap-to-Edit, Eraser, Brightness/Contrast & Sleep Timer
  String get editHighlight => _l10n.editHighlight;
  String get editNote => isArabic ? 'تعديل الملاحظة' : 'Edit note';
  String get addNote => isArabic ? 'إضافة ملاحظة' : 'Add note';
  String get quoteCard => _l10n.quoteCard;
  String get eraser => _l10n.eraser;
  String get eraserHint => isArabic
      ? 'اسحب فوق التظليل الحرّ أو الآلي لمحوه كلمةً بكلمة'
      : 'Drag across freehand or auto highlights to erase word by word';
  String get brightness => _l10n.brightness;
  String get contrast => _l10n.contrast;
  String get reset => _l10n.reset;
  String get sleepTimer => _l10n.sleepTimer;
  String get sleepTimerOff => _l10n.sleepTimerOff;
  String timerMinutesShort(int minutes) =>
      isArabic ? '$minutes د' : '${minutes}m';
  String get sleepTimerOneMinuteLeft => isArabic
      ? 'تبقّت دقيقة واحدة على انتهاء مؤقت القراءة'
      : '1 minute left on your reading timer';
  String get sleepTimerDoneTitle =>
      isArabic ? 'انتهى وقت القراءة' : 'Reading time is up';
  String sleepTimerAutoCloseIn(int seconds) => isArabic
      ? 'سيُغلق الكتاب تلقائيًا خلال $seconds ثانية'
      : 'Closing book automatically in ${seconds}s';
  String get closeBook => isArabic ? 'إغلاق الكتاب' : 'Close book';
  String get snoozeTenMinutes => isArabic ? 'تمديد 10 دقائق' : 'Extend 10 min';
  String get dismissAndContinue =>
      isArabic ? 'تجاهل ومتابعة القراءة' : 'Dismiss & keep reading';
  String get paperPageTurn => _l10n.paperPageTurn;
  String get paperPageTurnDesc => _l10n.paperPageTurnDesc;

  String sortLabel(LibrarySortOrder order) {
    switch (order) {
      case LibrarySortOrder.custom:
        return sortCustom;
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

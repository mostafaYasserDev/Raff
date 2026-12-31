import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_id.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('id'),
    Locale('pt'),
    Locale('tr'),
  ];

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'رفّ'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In ar, this message translates to:
  /// **'مكتبتك الهادئة، مجانية وبلا إعلانات'**
  String get appTagline;

  /// No description provided for @navLibrary.
  ///
  /// In ar, this message translates to:
  /// **'الرفّ'**
  String get navLibrary;

  /// No description provided for @navSaved.
  ///
  /// In ar, this message translates to:
  /// **'العلامات'**
  String get navSaved;

  /// No description provided for @navFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get navFavorites;

  /// No description provided for @navSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get navSettings;

  /// No description provided for @searchBooksHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في كتبك أو المؤلفين...'**
  String get searchBooksHint;

  /// No description provided for @continueReading.
  ///
  /// In ar, this message translates to:
  /// **'متابعة القراءة'**
  String get continueReading;

  /// No description provided for @allBooks.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get allBooks;

  /// No description provided for @favorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get favorites;

  /// No description provided for @addShelf.
  ///
  /// In ar, this message translates to:
  /// **'رفّ جديد'**
  String get addShelf;

  /// No description provided for @create.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close;

  /// No description provided for @done.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get done;

  /// No description provided for @undo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get undo;

  /// No description provided for @copyText.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get copyText;

  /// No description provided for @reset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط'**
  String get reset;

  /// No description provided for @importPdf.
  ///
  /// In ar, this message translates to:
  /// **'إضافة كتاب'**
  String get importPdf;

  /// No description provided for @pickFiles.
  ///
  /// In ar, this message translates to:
  /// **'اختيار ملفات'**
  String get pickFiles;

  /// No description provided for @scanFolder.
  ///
  /// In ar, this message translates to:
  /// **'فحص مجلد الكتب'**
  String get scanFolder;

  /// No description provided for @scanDevice.
  ///
  /// In ar, this message translates to:
  /// **'فحص ملفات الجهاز'**
  String get scanDevice;

  /// No description provided for @emptyLibraryTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفّك ينتظر أول كتاب'**
  String get emptyLibraryTitle;

  /// No description provided for @emptyLibrarySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف ملفات كتب من جهازك أو حدّد مجلدًا واحدًا ليقرأه التطبيق تلقائيًا'**
  String get emptyLibrarySubtitle;

  /// No description provided for @readingSettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات القراءة'**
  String get readingSettings;

  /// No description provided for @tableOfContents.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس'**
  String get tableOfContents;

  /// No description provided for @searchInBook.
  ///
  /// In ar, this message translates to:
  /// **'بحث في الكتاب'**
  String get searchInBook;

  /// No description provided for @searchHintInBook.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة للبحث...'**
  String get searchHintInBook;

  /// No description provided for @lightingMode.
  ///
  /// In ar, this message translates to:
  /// **'إضاءة القراءة'**
  String get lightingMode;

  /// No description provided for @modeLight.
  ///
  /// In ar, this message translates to:
  /// **'ورقي'**
  String get modeLight;

  /// No description provided for @modeSepia.
  ///
  /// In ar, this message translates to:
  /// **'سيبيا'**
  String get modeSepia;

  /// No description provided for @modeDark.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get modeDark;

  /// No description provided for @scrollMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع التمرير'**
  String get scrollMode;

  /// No description provided for @scrollVertical.
  ///
  /// In ar, this message translates to:
  /// **'عمودي'**
  String get scrollVertical;

  /// No description provided for @scrollHorizontal.
  ///
  /// In ar, this message translates to:
  /// **'أفقي'**
  String get scrollHorizontal;

  /// No description provided for @scrollFacing.
  ///
  /// In ar, this message translates to:
  /// **'صفحتان'**
  String get scrollFacing;

  /// No description provided for @readingDirection.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القراءة'**
  String get readingDirection;

  /// No description provided for @directionRtl.
  ///
  /// In ar, this message translates to:
  /// **'من اليمين إلى اليسار'**
  String get directionRtl;

  /// No description provided for @directionLtr.
  ///
  /// In ar, this message translates to:
  /// **'من اليسار إلى اليمين'**
  String get directionLtr;

  /// No description provided for @brightness.
  ///
  /// In ar, this message translates to:
  /// **'السطوع'**
  String get brightness;

  /// No description provided for @contrast.
  ///
  /// In ar, this message translates to:
  /// **'التباين'**
  String get contrast;

  /// No description provided for @sleepTimer.
  ///
  /// In ar, this message translates to:
  /// **'مؤقت النوم وراحة العين'**
  String get sleepTimer;

  /// No description provided for @sleepTimerOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get sleepTimerOff;

  /// No description provided for @paperPageTurn.
  ///
  /// In ar, this message translates to:
  /// **'تأثير التقليب الورقي'**
  String get paperPageTurn;

  /// No description provided for @paperPageTurnDesc.
  ///
  /// In ar, this message translates to:
  /// **'يحاكي تقليب صفحات الكتاب الورقي في القراءة الأفقية'**
  String get paperPageTurnDesc;

  /// No description provided for @highlightSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التظليل'**
  String get highlightSaved;

  /// No description provided for @highlightRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف التظليل'**
  String get highlightRemoved;

  /// No description provided for @bookmarkAdded.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ العلامة المرجعية'**
  String get bookmarkAdded;

  /// No description provided for @bookmarkRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تمت إزالة العلامة المرجعية'**
  String get bookmarkRemoved;

  /// No description provided for @eraser.
  ///
  /// In ar, this message translates to:
  /// **'ممحاة'**
  String get eraser;

  /// No description provided for @quoteCard.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة اقتباس'**
  String get quoteCard;

  /// No description provided for @editHighlight.
  ///
  /// In ar, this message translates to:
  /// **'تعديل التظليل'**
  String get editHighlight;

  /// No description provided for @language.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get language;

  /// No description provided for @appearance.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والهوية'**
  String get appearance;

  /// No description provided for @readingStats.
  ///
  /// In ar, this message translates to:
  /// **'إحصائيات القراءة'**
  String get readingStats;

  /// No description provided for @catAppearance.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والهوية'**
  String get catAppearance;

  /// No description provided for @catReading.
  ///
  /// In ar, this message translates to:
  /// **'القراءة والعرض'**
  String get catReading;

  /// No description provided for @catStorage.
  ///
  /// In ar, this message translates to:
  /// **'التخزين والفلاتر'**
  String get catStorage;

  /// No description provided for @catBackup.
  ///
  /// In ar, this message translates to:
  /// **'النسخ الاحتياطي والمزامنة'**
  String get catBackup;

  /// No description provided for @catAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن تطبيق رفّ'**
  String get catAbout;

  /// No description provided for @supportRaff.
  ///
  /// In ar, this message translates to:
  /// **'ادعم استمرار رفّ'**
  String get supportRaff;

  /// No description provided for @readLater.
  ///
  /// In ar, this message translates to:
  /// **'القراءة لاحقًا'**
  String get readLater;

  /// No description provided for @shareBook.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الكتاب'**
  String get shareBook;

  /// No description provided for @aboutDescription.
  ///
  /// In ar, this message translates to:
  /// **'قارئ كتب مجاني 100%، بلا إعلانات وبلا تتبع. مصمم ليعمل بسلاسة على جميع الأجهزة الضعيفة والحديثة.'**
  String get aboutDescription;

  /// No description provided for @pageOf.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {current} من {total}'**
  String pageOf(int current, int total);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'id',
    'pt',
    'tr',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'id':
      return AppLocalizationsId();
    case 'pt':
      return AppLocalizationsPt();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

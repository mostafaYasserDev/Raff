// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline => 'Your calm, free & ad-free book shelf';

  @override
  String get navLibrary => 'Shelf';

  @override
  String get navSaved => 'Saved';

  @override
  String get navFavorites => 'Favorites';

  @override
  String get navSettings => 'Settings';

  @override
  String get searchBooksHint => 'Search books or authors...';

  @override
  String get continueReading => 'Continue Reading';

  @override
  String get allBooks => 'All';

  @override
  String get favorites => 'Favorites';

  @override
  String get addShelf => 'New Shelf';

  @override
  String get create => 'Create';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get done => 'Done';

  @override
  String get undo => 'Undo';

  @override
  String get copyText => 'Copy';

  @override
  String get reset => 'Reset';

  @override
  String get importPdf => 'Add Book';

  @override
  String get pickFiles => 'Pick files';

  @override
  String get scanFolder => 'Scan books folder';

  @override
  String get scanDevice => 'Scan device storage';

  @override
  String get emptyLibraryTitle => 'Your shelf awaits its first book';

  @override
  String get emptyLibrarySubtitle =>
      'Import book files or choose a single folder for Raff to organize';

  @override
  String get readingSettings => 'Reading settings';

  @override
  String get tableOfContents => 'Contents';

  @override
  String get searchInBook => 'Search in book';

  @override
  String get searchHintInBook => 'Type a word to search...';

  @override
  String get lightingMode => 'Lighting';

  @override
  String get modeLight => 'Paper';

  @override
  String get modeSepia => 'Sepia';

  @override
  String get modeDark => 'Night';

  @override
  String get scrollMode => 'Scroll mode';

  @override
  String get scrollVertical => 'Vertical';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Facing';

  @override
  String get readingDirection => 'Direction';

  @override
  String get directionRtl => 'Right to Left';

  @override
  String get directionLtr => 'Left to Right';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get sleepTimer => 'Sleep & eye-rest timer';

  @override
  String get sleepTimerOff => 'Off';

  @override
  String get paperPageTurn => 'Paper page turn';

  @override
  String get paperPageTurnDesc =>
      'Realistic page-turn curl in horizontal reading';

  @override
  String get highlightSaved => 'Highlight saved';

  @override
  String get highlightRemoved => 'Highlight deleted';

  @override
  String get bookmarkAdded => 'Bookmark saved';

  @override
  String get bookmarkRemoved => 'Bookmark removed';

  @override
  String get eraser => 'Eraser';

  @override
  String get quoteCard => 'Quote card';

  @override
  String get editHighlight => 'Edit highlight';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get readingStats => 'Reading Stats';

  @override
  String get catAppearance => 'Appearance';

  @override
  String get catReading => 'Reading & Display';

  @override
  String get catStorage => 'Storage & Filters';

  @override
  String get catBackup => 'Backup & Sync';

  @override
  String get catAbout => 'About Raff';

  @override
  String get supportRaff => 'Support Raff';

  @override
  String get readLater => 'Read later';

  @override
  String get shareBook => 'Share book';

  @override
  String get aboutDescription =>
      '100% free, ad-free, privacy-first book reader crafted for smooth reading on all devices.';

  @override
  String pageOf(int current, int total) {
    return 'Page $current of $total';
  }
}

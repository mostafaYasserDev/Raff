// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline =>
      'Dein ruhiges, kostenloses & werbefreies Bücherregal';

  @override
  String get navLibrary => 'Regal';

  @override
  String get navSaved => 'Gespeichert';

  @override
  String get navFavorites => 'Favoriten';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get searchBooksHint => 'Bücher oder Autoren suchen...';

  @override
  String get continueReading => 'Weiterlesen';

  @override
  String get allBooks => 'Alle';

  @override
  String get favorites => 'Favoriten';

  @override
  String get addShelf => 'Neues Regal';

  @override
  String get create => 'Erstellen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get save => 'Speichern';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get close => 'Schließen';

  @override
  String get done => 'Fertig';

  @override
  String get undo => 'Rückgängig';

  @override
  String get copyText => 'Kopieren';

  @override
  String get reset => 'Zurücksetzen';

  @override
  String get importPdf => 'Buch hinzufügen';

  @override
  String get pickFiles => 'Dateien wählen';

  @override
  String get scanFolder => 'Bücherordner scannen';

  @override
  String get scanDevice => 'Gerät durchsuchen';

  @override
  String get emptyLibraryTitle => 'Dein Regal wartet auf das erste Buch';

  @override
  String get emptyLibrarySubtitle =>
      'Importiere Bücher oder wähle einen Ordner zum automatischen Lesen';

  @override
  String get readingSettings => 'Leseeinstellungen';

  @override
  String get tableOfContents => 'Inhalt';

  @override
  String get searchInBook => 'Im Buch suchen';

  @override
  String get searchHintInBook => 'Suchbegriff eingeben...';

  @override
  String get lightingMode => 'Beleuchtung';

  @override
  String get modeLight => 'Papier';

  @override
  String get modeSepia => 'Sepia';

  @override
  String get modeDark => 'Nacht';

  @override
  String get scrollMode => 'Blättermodus';

  @override
  String get scrollVertical => 'Vertikal';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Doppelseite';

  @override
  String get readingDirection => 'Leserichtung';

  @override
  String get directionRtl => 'Rechts nach links';

  @override
  String get directionLtr => 'Links nach rechts';

  @override
  String get brightness => 'Helligkeit';

  @override
  String get contrast => 'Kontrast';

  @override
  String get sleepTimer => 'Schlaf- & Augenschon-Timer';

  @override
  String get sleepTimerOff => 'Aus';

  @override
  String get paperPageTurn => 'Papier-Umblättern';

  @override
  String get paperPageTurnDesc =>
      'Realistischer Blättereffekt beim horizontalen Lesen';

  @override
  String get highlightSaved => 'Markierung gespeichert';

  @override
  String get highlightRemoved => 'Markierung gelöscht';

  @override
  String get bookmarkAdded => 'Lesezeichen gespeichert';

  @override
  String get bookmarkRemoved => 'Lesezeichen entfernt';

  @override
  String get eraser => 'Radierer';

  @override
  String get quoteCard => 'Zitatkarte';

  @override
  String get editHighlight => 'Markierung bearbeiten';

  @override
  String get language => 'Sprache';

  @override
  String get appearance => 'Erscheinungsbild';

  @override
  String get readingStats => 'Lesestatistik';

  @override
  String get catAppearance => 'Erscheinungsbild';

  @override
  String get catReading => 'Lesen & Anzeige';

  @override
  String get catStorage => 'Speicher & Filter';

  @override
  String get catBackup => 'Backup & Sync';

  @override
  String get catAbout => 'Über Raff';

  @override
  String get supportRaff => 'Raff unterstützen';

  @override
  String get readLater => 'Später lesen';

  @override
  String get shareBook => 'Buch teilen';

  @override
  String get aboutDescription =>
      '100 % kostenloser, werbefreier und datenschutzfreundlicher Buchreader für alle Geräte.';

  @override
  String pageOf(int current, int total) {
    return 'Seite $current von $total';
  }
}

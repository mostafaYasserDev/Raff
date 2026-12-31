// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline =>
      'Votre bibliothèque calme, gratuite et sans publicité';

  @override
  String get navLibrary => 'Étagère';

  @override
  String get navSaved => 'Enregistrés';

  @override
  String get navFavorites => 'Favoris';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get searchBooksHint => 'Rechercher un livre ou un auteur...';

  @override
  String get continueReading => 'Reprendre la lecture';

  @override
  String get allBooks => 'Tous';

  @override
  String get favorites => 'Favoris';

  @override
  String get addShelf => 'Nouvelle étagère';

  @override
  String get create => 'Créer';

  @override
  String get cancel => 'Annuler';

  @override
  String get delete => 'Supprimer';

  @override
  String get save => 'Enregistrer';

  @override
  String get edit => 'Modifier';

  @override
  String get close => 'Fermer';

  @override
  String get done => 'Terminé';

  @override
  String get undo => 'Annuler';

  @override
  String get copyText => 'Copier';

  @override
  String get reset => 'Réinitialiser';

  @override
  String get importPdf => 'Ajouter un livre';

  @override
  String get pickFiles => 'Choisir des fichiers';

  @override
  String get scanFolder => 'Analyser le dossier';

  @override
  String get scanDevice => 'Analyser l\'appareil';

  @override
  String get emptyLibraryTitle => 'Votre étagère attend son premier livre';

  @override
  String get emptyLibrarySubtitle =>
      'Importez vos fichiers ou choisissez un dossier dédié';

  @override
  String get readingSettings => 'Réglages de lecture';

  @override
  String get tableOfContents => 'Sommaire';

  @override
  String get searchInBook => 'Rechercher dans le livre';

  @override
  String get searchHintInBook => 'Tapez un mot...';

  @override
  String get lightingMode => 'Éclairage';

  @override
  String get modeLight => 'Papier';

  @override
  String get modeSepia => 'Sépia';

  @override
  String get modeDark => 'Nuit';

  @override
  String get scrollMode => 'Défilement';

  @override
  String get scrollVertical => 'Vertical';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Double page';

  @override
  String get readingDirection => 'Direction';

  @override
  String get directionRtl => 'Droite à gauche';

  @override
  String get directionLtr => 'Gauche à droite';

  @override
  String get brightness => 'Luminosité';

  @override
  String get contrast => 'Contraste';

  @override
  String get sleepTimer => 'Minuteur de veille';

  @override
  String get sleepTimerOff => 'Désactivé';

  @override
  String get paperPageTurn => 'Effet page papier';

  @override
  String get paperPageTurnDesc => 'Animation réaliste en mode horizontal';

  @override
  String get highlightSaved => 'Surlignage enregistré';

  @override
  String get highlightRemoved => 'Surlignage supprimé';

  @override
  String get bookmarkAdded => 'Marque-page ajouté';

  @override
  String get bookmarkRemoved => 'Marque-page retiré';

  @override
  String get eraser => 'Gomme';

  @override
  String get quoteCard => 'Carte de citation';

  @override
  String get editHighlight => 'Modifier le surlignage';

  @override
  String get language => 'Langue';

  @override
  String get appearance => 'Apparence';

  @override
  String get readingStats => 'Statistiques';

  @override
  String get catAppearance => 'Apparence';

  @override
  String get catReading => 'Lecture et affichage';

  @override
  String get catStorage => 'Stockage et filtres';

  @override
  String get catBackup => 'Sauvegarde et synchro';

  @override
  String get catAbout => 'À propos de Raff';

  @override
  String get supportRaff => 'Soutenir Raff';

  @override
  String get readLater => 'Lire plus tard';

  @override
  String get shareBook => 'Partager le livre';

  @override
  String get aboutDescription =>
      'Lecteur 100 % gratuit, sans pub et respectueux de votre vie privée.';

  @override
  String pageOf(int current, int total) {
    return 'Page $current sur $total';
  }
}

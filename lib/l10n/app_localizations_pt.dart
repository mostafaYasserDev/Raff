// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline => 'Sua estante calma, grátis e sem anúncios';

  @override
  String get navLibrary => 'Estante';

  @override
  String get navSaved => 'Salvos';

  @override
  String get navFavorites => 'Favoritos';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get searchBooksHint => 'Buscar livros ou autores...';

  @override
  String get continueReading => 'Continuar lendo';

  @override
  String get allBooks => 'Todos';

  @override
  String get favorites => 'Favoritos';

  @override
  String get addShelf => 'Nova estante';

  @override
  String get create => 'Criar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Excluir';

  @override
  String get save => 'Salvar';

  @override
  String get edit => 'Editar';

  @override
  String get close => 'Fechar';

  @override
  String get done => 'Concluir';

  @override
  String get undo => 'Desfazer';

  @override
  String get copyText => 'Copiar';

  @override
  String get reset => 'Redefinir';

  @override
  String get importPdf => 'Adicionar livro';

  @override
  String get pickFiles => 'Escolher arquivos';

  @override
  String get scanFolder => 'Escanear pasta';

  @override
  String get scanDevice => 'Escanear dispositivo';

  @override
  String get emptyLibraryTitle => 'Sua estante espera o primeiro livro';

  @override
  String get emptyLibrarySubtitle =>
      'Importe arquivos ou escolha uma pasta dedicada';

  @override
  String get readingSettings => 'Configurações de leitura';

  @override
  String get tableOfContents => 'Sumário';

  @override
  String get searchInBook => 'Buscar no livro';

  @override
  String get searchHintInBook => 'Digite uma palavra...';

  @override
  String get lightingMode => 'Iluminação';

  @override
  String get modeLight => 'Papel';

  @override
  String get modeSepia => 'Sépia';

  @override
  String get modeDark => 'Noite';

  @override
  String get scrollMode => 'Rolagem';

  @override
  String get scrollVertical => 'Vertical';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Página dupla';

  @override
  String get readingDirection => 'Direção';

  @override
  String get directionRtl => 'Direita para esquerda';

  @override
  String get directionLtr => 'Esquerda para direita';

  @override
  String get brightness => 'Brilho';

  @override
  String get contrast => 'Contraste';

  @override
  String get sleepTimer => 'Temporizador de sono';

  @override
  String get sleepTimerOff => 'Desativado';

  @override
  String get paperPageTurn => 'Efeito página de papel';

  @override
  String get paperPageTurnDesc => 'Animação realista na leitura horizontal';

  @override
  String get highlightSaved => 'Destaque salvo';

  @override
  String get highlightRemoved => 'Destaque excluído';

  @override
  String get bookmarkAdded => 'Marcador salvo';

  @override
  String get bookmarkRemoved => 'Marcador removido';

  @override
  String get eraser => 'Borracha';

  @override
  String get quoteCard => 'Cartão de citação';

  @override
  String get editHighlight => 'Editar destaque';

  @override
  String get language => 'Idioma';

  @override
  String get appearance => 'Aparência';

  @override
  String get readingStats => 'Estatísticas';

  @override
  String get catAppearance => 'Aparência';

  @override
  String get catReading => 'Leitura e tela';

  @override
  String get catStorage => 'Armazenamento e filtros';

  @override
  String get catBackup => 'Backup e sincronização';

  @override
  String get catAbout => 'Sobre o Raff';

  @override
  String get supportRaff => 'Apoiar o Raff';

  @override
  String get readLater => 'Ler depois';

  @override
  String get shareBook => 'Compartilhar livro';

  @override
  String get aboutDescription =>
      'Leitor 100% gratuito, sem anúncios e focado em privacidade.';

  @override
  String pageOf(int current, int total) {
    return 'Página $current de $total';
  }
}

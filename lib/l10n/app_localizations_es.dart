// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline => 'Tu estantería tranquila, gratis y sin anuncios';

  @override
  String get navLibrary => 'Estante';

  @override
  String get navSaved => 'Guardados';

  @override
  String get navFavorites => 'Favoritos';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get searchBooksHint => 'Buscar libros o autores...';

  @override
  String get continueReading => 'Seguir leyendo';

  @override
  String get allBooks => 'Todos';

  @override
  String get favorites => 'Favoritos';

  @override
  String get addShelf => 'Nuevo estante';

  @override
  String get create => 'Crear';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Eliminar';

  @override
  String get save => 'Guardar';

  @override
  String get edit => 'Editar';

  @override
  String get close => 'Cerrar';

  @override
  String get done => 'Listo';

  @override
  String get undo => 'Deshacer';

  @override
  String get copyText => 'Copiar';

  @override
  String get reset => 'Restablecer';

  @override
  String get importPdf => 'Añadir libro';

  @override
  String get pickFiles => 'Elegir archivos';

  @override
  String get scanFolder => 'Escanear carpeta';

  @override
  String get scanDevice => 'Escanear dispositivo';

  @override
  String get emptyLibraryTitle => 'Tu estante espera su primer libro';

  @override
  String get emptyLibrarySubtitle =>
      'Importa archivos o elige una carpeta dedicada';

  @override
  String get readingSettings => 'Ajustes de lectura';

  @override
  String get tableOfContents => 'Índice';

  @override
  String get searchInBook => 'Buscar en el libro';

  @override
  String get searchHintInBook => 'Escribe una palabra...';

  @override
  String get lightingMode => 'Iluminación';

  @override
  String get modeLight => 'Papel';

  @override
  String get modeSepia => 'Sepia';

  @override
  String get modeDark => 'Noche';

  @override
  String get scrollMode => 'Desplazamiento';

  @override
  String get scrollVertical => 'Vertical';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Doble página';

  @override
  String get readingDirection => 'Dirección';

  @override
  String get directionRtl => 'Derecha a izquierda';

  @override
  String get directionLtr => 'Izquierda a derecha';

  @override
  String get brightness => 'Brillo';

  @override
  String get contrast => 'Contraste';

  @override
  String get sleepTimer => 'Temporizador de sueño';

  @override
  String get sleepTimerOff => 'Desactivado';

  @override
  String get paperPageTurn => 'Paso de página en papel';

  @override
  String get paperPageTurnDesc => 'Efecto realista en lectura horizontal';

  @override
  String get highlightSaved => 'Resaltado guardado';

  @override
  String get highlightRemoved => 'Resaltado eliminado';

  @override
  String get bookmarkAdded => 'Marcador guardado';

  @override
  String get bookmarkRemoved => 'Marcador eliminado';

  @override
  String get eraser => 'Borrador';

  @override
  String get quoteCard => 'Tarjeta de cita';

  @override
  String get editHighlight => 'Editar resaltado';

  @override
  String get language => 'Idioma';

  @override
  String get appearance => 'Apariencia';

  @override
  String get readingStats => 'Estadísticas';

  @override
  String get catAppearance => 'Apariencia';

  @override
  String get catReading => 'Lectura y pantalla';

  @override
  String get catStorage => 'Almacenamiento y filtros';

  @override
  String get catBackup => 'Copia y sincronización';

  @override
  String get catAbout => 'Acerca de Raff';

  @override
  String get supportRaff => 'Apoyar a Raff';

  @override
  String get readLater => 'Leer después';

  @override
  String get shareBook => 'Compartir libro';

  @override
  String get aboutDescription =>
      'Lector 100 % gratuito, sin anuncios y centrado en la privacidad.';

  @override
  String pageOf(int current, int total) {
    return 'Página $current de $total';
  }
}

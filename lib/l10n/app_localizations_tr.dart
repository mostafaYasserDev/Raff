// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline => 'Sakin, ücretsiz ve reklamsız kitaplığın';

  @override
  String get navLibrary => 'Raf';

  @override
  String get navSaved => 'Kayıtlı';

  @override
  String get navFavorites => 'Favoriler';

  @override
  String get navSettings => 'Ayarlar';

  @override
  String get searchBooksHint => 'Kitap veya yazar ara...';

  @override
  String get continueReading => 'Okumaya devam et';

  @override
  String get allBooks => 'Tümü';

  @override
  String get favorites => 'Favoriler';

  @override
  String get addShelf => 'Yeni raf';

  @override
  String get create => 'Oluştur';

  @override
  String get cancel => 'İptal';

  @override
  String get delete => 'Sil';

  @override
  String get save => 'Kaydet';

  @override
  String get edit => 'Düzenle';

  @override
  String get close => 'Kapat';

  @override
  String get done => 'Tamam';

  @override
  String get undo => 'Geri al';

  @override
  String get copyText => 'Kopyala';

  @override
  String get reset => 'Sıfırla';

  @override
  String get importPdf => 'Kitap ekle';

  @override
  String get pickFiles => 'Dosya seç';

  @override
  String get scanFolder => 'Klasörü tara';

  @override
  String get scanDevice => 'Cihazı tara';

  @override
  String get emptyLibraryTitle => 'Rafın ilk kitabını bekliyor';

  @override
  String get emptyLibrarySubtitle =>
      'Dosyalarını içe aktar veya tek bir kitap klasörü seç';

  @override
  String get readingSettings => 'Okuma ayarları';

  @override
  String get tableOfContents => 'İçindekiler';

  @override
  String get searchInBook => 'Kitapta ara';

  @override
  String get searchHintInBook => 'Bir kelime yaz...';

  @override
  String get lightingMode => 'Aydınlatma';

  @override
  String get modeLight => 'Kağıt';

  @override
  String get modeSepia => 'Sepya';

  @override
  String get modeDark => 'Gece';

  @override
  String get scrollMode => 'Kaydırma modu';

  @override
  String get scrollVertical => 'Dikey';

  @override
  String get scrollHorizontal => 'Yatay';

  @override
  String get scrollFacing => 'Çift sayfa';

  @override
  String get readingDirection => 'Okuma yönü';

  @override
  String get directionRtl => 'Sağdan sola';

  @override
  String get directionLtr => 'Soldan sağa';

  @override
  String get brightness => 'Parlaklık';

  @override
  String get contrast => 'Kontrast';

  @override
  String get sleepTimer => 'Uyku zamanlayıcısı';

  @override
  String get sleepTimerOff => 'Kapalı';

  @override
  String get paperPageTurn => 'Kağıt sayfa çevirme';

  @override
  String get paperPageTurnDesc => 'Yatay okumada gerçekçi sayfa efekti';

  @override
  String get highlightSaved => 'Vurgu kaydedildi';

  @override
  String get highlightRemoved => 'Vurgu silindi';

  @override
  String get bookmarkAdded => 'Yer imi kaydedildi';

  @override
  String get bookmarkRemoved => 'Yer imi kaldırıldı';

  @override
  String get eraser => 'Silgi';

  @override
  String get quoteCard => 'Alıntı kartı';

  @override
  String get editHighlight => 'Vurguyu düzenle';

  @override
  String get language => 'Dil';

  @override
  String get appearance => 'Görünüm';

  @override
  String get readingStats => 'Okuma istatistikleri';

  @override
  String get catAppearance => 'Görünüm';

  @override
  String get catReading => 'Okuma ve görünüm';

  @override
  String get catStorage => 'Depolama ve filtreler';

  @override
  String get catBackup => 'Yedekleme ve eşitleme';

  @override
  String get catAbout => 'Raff Hakkında';

  @override
  String get supportRaff => 'Raff\'ı destekle';

  @override
  String get readLater => 'Sonra oku';

  @override
  String get shareBook => 'Kitabı paylaş';

  @override
  String get aboutDescription =>
      'Tüm cihazlarda akıcı çalışan, %100 ücretsiz, reklamsız ve gizlilik odaklı okuyucu.';

  @override
  String pageOf(int current, int total) {
    return 'Sayfa $current / $total';
  }
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appName => 'Raff';

  @override
  String get appTagline => 'Rak buku tenang, gratis & bebas iklan';

  @override
  String get navLibrary => 'Rak';

  @override
  String get navSaved => 'Tersimpan';

  @override
  String get navFavorites => 'Favorit';

  @override
  String get navSettings => 'Setelan';

  @override
  String get searchBooksHint => 'Cari buku atau penulis...';

  @override
  String get continueReading => 'Lanjutkan membaca';

  @override
  String get allBooks => 'Semua';

  @override
  String get favorites => 'Favorit';

  @override
  String get addShelf => 'Rak baru';

  @override
  String get create => 'Buat';

  @override
  String get cancel => 'Batal';

  @override
  String get delete => 'Hapus';

  @override
  String get save => 'Simpan';

  @override
  String get edit => 'Ubah';

  @override
  String get close => 'Tutup';

  @override
  String get done => 'Selesai';

  @override
  String get undo => 'Urungkan';

  @override
  String get copyText => 'Salin';

  @override
  String get reset => 'Atur ulang';

  @override
  String get importPdf => 'Tambah buku';

  @override
  String get pickFiles => 'Pilih file';

  @override
  String get scanFolder => 'Pindai folder buku';

  @override
  String get scanDevice => 'Pindai perangkat';

  @override
  String get emptyLibraryTitle => 'Rakmu menunggu buku pertama';

  @override
  String get emptyLibrarySubtitle =>
      'Impor file buku atau pilih satu folder khusus';

  @override
  String get readingSettings => 'Pengaturan baca';

  @override
  String get tableOfContents => 'Daftar isi';

  @override
  String get searchInBook => 'Cari di buku';

  @override
  String get searchHintInBook => 'Ketik kata...';

  @override
  String get lightingMode => 'Pencahayaan';

  @override
  String get modeLight => 'Kertas';

  @override
  String get modeSepia => 'Sepia';

  @override
  String get modeDark => 'Malam';

  @override
  String get scrollMode => 'Mode gulir';

  @override
  String get scrollVertical => 'Vertikal';

  @override
  String get scrollHorizontal => 'Horizontal';

  @override
  String get scrollFacing => 'Dua halaman';

  @override
  String get readingDirection => 'Arah baca';

  @override
  String get directionRtl => 'Kanan ke kiri';

  @override
  String get directionLtr => 'Kiri ke kanan';

  @override
  String get brightness => 'Kecerahan';

  @override
  String get contrast => 'Kontras';

  @override
  String get sleepTimer => 'Pengatur waktu tidur';

  @override
  String get sleepTimerOff => 'Mati';

  @override
  String get paperPageTurn => 'Efek halaman kertas';

  @override
  String get paperPageTurnDesc =>
      'Animasi balik halaman realistis saat mode horizontal';

  @override
  String get highlightSaved => 'Sorotan disimpan';

  @override
  String get highlightRemoved => 'Sorotan dihapus';

  @override
  String get bookmarkAdded => 'Penanda disimpan';

  @override
  String get bookmarkRemoved => 'Penanda dihapus';

  @override
  String get eraser => 'Penghapus';

  @override
  String get quoteCard => 'Kartu kutipan';

  @override
  String get editHighlight => 'Ubah sorotan';

  @override
  String get language => 'Bahasa';

  @override
  String get appearance => 'Tampilan';

  @override
  String get readingStats => 'Statistik baca';

  @override
  String get catAppearance => 'Tampilan';

  @override
  String get catReading => 'Baca & Layar';

  @override
  String get catStorage => 'Penyimpanan & Filter';

  @override
  String get catBackup => 'Cadangan & Sinkronisasi';

  @override
  String get catAbout => 'Tentang Raff';

  @override
  String get supportRaff => 'Dukung Raff';

  @override
  String get readLater => 'Baca nanti';

  @override
  String get shareBook => 'Bagikan buku';

  @override
  String get aboutDescription =>
      'Pembaca buku 100% gratis, tanpa iklan, dan mengutamakan privasi.';

  @override
  String pageOf(int current, int total) {
    return 'Halaman $current dari $total';
  }
}

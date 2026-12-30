enum AppThemeMode {
  light,
  dark,
  system;

  String get storageKey => name;

  static AppThemeMode fromKey(String? key) {
    return AppThemeMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => AppThemeMode.light,
    );
  }
}

enum AppThemePalette {
  paper,
  sepia,
  dark;

  String get storageKey => name;

  static AppThemePalette fromKey(String? key) {
    return AppThemePalette.values.firstWhere(
      (e) => e.name == key,
      orElse: () => AppThemePalette.paper,
    );
  }
}

enum AppAccentChoice {
  wood,
  ink;

  String get storageKey => name;

  static AppAccentChoice fromKey(String? key) {
    return AppAccentChoice.values.firstWhere(
      (e) => e.name == key,
      orElse: () => AppAccentChoice.wood,
    );
  }
}

enum ReadingLightingMode {
  light,
  sepia,
  dark;

  static ReadingLightingMode fromKey(String? key) {
    return ReadingLightingMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => ReadingLightingMode.light,
    );
  }
}

enum BookImportMode {
  copy,
  reference;

  static BookImportMode fromKey(String? key) {
    return BookImportMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => BookImportMode.reference,
    );
  }
}

enum LibrarySourceMode {
  manual,
  singleFolder,
  fullDevice;

  static LibrarySourceMode fromKey(String? key) {
    return LibrarySourceMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => LibrarySourceMode.manual,
    );
  }
}

enum BookScrollMode {
  vertical,
  horizontal,
  facing;

  static BookScrollMode fromKey(String? key) {
    return BookScrollMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => BookScrollMode.vertical,
    );
  }
}

enum BookReadingDirection {
  rtl,
  ltr;

  static BookReadingDirection fromKey(String? key) {
    return BookReadingDirection.values.firstWhere(
      (e) => e.name == key,
      orElse: () => BookReadingDirection.rtl,
    );
  }
}

enum SpineStyle {
  coverColor,
  linenSeries,
  frostedWash,
  classicLeather,
  sewnArchive,
  halfCloth;

  static SpineStyle fromKey(String? key) {
    return SpineStyle.values.firstWhere(
      (e) => e.name == key,
      orElse: () => SpineStyle.coverColor,
    );
  }
}

enum LibraryViewMode {
  grid,
  list,
  shelf;

  static LibraryViewMode fromKey(String? key) {
    return LibraryViewMode.values.firstWhere(
      (e) => e.name == key,
      orElse: () => LibraryViewMode.grid,
    );
  }
}

enum LibrarySortOrder {
  custom,
  recentRead,
  recentlyAdded,
  title,
  progress;

  static LibrarySortOrder fromKey(String? key) {
    return LibrarySortOrder.values.firstWhere(
      (e) => e.name == key,
      orElse: () => LibrarySortOrder.recentlyAdded,
    );
  }
}

/// Prepared for future multi-format support (EPUB, TXT, etc.)
/// while currently powered by PDFium (`pdfrx`) for PDF files.
enum BookFormat {
  pdf,
  epub,
  txt;

  static BookFormat fromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.epub')) return BookFormat.epub;
    if (lower.endsWith('.txt')) return BookFormat.txt;
    return BookFormat.pdf;
  }

  static BookFormat fromKey(String? key) {
    return BookFormat.values.firstWhere(
      (e) => e.name == key,
      orElse: () => BookFormat.pdf,
    );
  }
}

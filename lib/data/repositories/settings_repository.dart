import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    this.localeCode = 'ar',
    this.appThemeMode = AppThemeMode.light,
    this.themePalette = AppThemePalette.paper,
    this.accentChoice = AppAccentChoice.wood,
    this.defaultLightingMode = ReadingLightingMode.light,
    this.defaultScrollMode = BookScrollMode.vertical,
    this.defaultReadingDirection = BookReadingDirection.rtl,
    this.keepScreenAwake = true,
    this.importMode = BookImportMode.reference,
    this.sourceMode = LibrarySourceMode.manual,
    this.dedicatedFolderPath,
    this.organicHighlightsEnabled = false,
    this.showTopProgressStrip = true,
    this.focusDndEnabled = false,
    this.filterMinSizeEnabled = false,
    this.filterMinSizeMb = 1.0,
    this.filterMinPagesEnabled = false,
    this.filterMinPages = 15,
    this.lastHighlightColorHex = '#F2D06B',
    this.showBookCovers = true,
    this.libraryViewMode = LibraryViewMode.grid,
    this.librarySortOrder = LibrarySortOrder.recentlyAdded,
    this.spineStyle = SpineStyle.coverColor,
    this.customBookOrder = const [],
    this.pinnedBookIds = const {},
    this.readLaterBookIds = const {},
  });

  final String localeCode;
  final AppThemeMode appThemeMode;
  final AppThemePalette themePalette;
  final AppAccentChoice accentChoice;
  final ReadingLightingMode defaultLightingMode;
  final BookScrollMode defaultScrollMode;
  final BookReadingDirection defaultReadingDirection;
  final bool keepScreenAwake;
  final BookImportMode importMode;
  final LibrarySourceMode sourceMode;
  final String? dedicatedFolderPath;

  /// Hand-drawn wobbly style for automatic text highlights (user-enabled).
  final bool organicHighlightsEnabled;

  /// Always-visible thin progress bar & percentage badge at top of Reader.
  final bool showTopProgressStrip;

  /// Optional Android Do Not Disturb toggle when Focus Mode is active.
  final bool focusDndEnabled;

  /// Optional import/scan filters to ignore small files & short PDFs.
  final bool filterMinSizeEnabled;
  final double filterMinSizeMb;
  final bool filterMinPagesEnabled;
  final int filterMinPages;
  final String lastHighlightColorHex;

  /// Controls whether PDF cover thumbnails are displayed or replaced with
  /// Raff's calm typographic covers across Grid, List, Carousel & Spine views.
  final bool showBookCovers;
  final LibraryViewMode libraryViewMode;
  final LibrarySortOrder librarySortOrder;
  final SpineStyle spineStyle;
  final List<int> customBookOrder;
  final Set<int> pinnedBookIds;
  final Set<int> readLaterBookIds;

  AppSettings copyWith({
    String? localeCode,
    AppThemeMode? appThemeMode,
    AppThemePalette? themePalette,
    AppAccentChoice? accentChoice,
    ReadingLightingMode? defaultLightingMode,
    BookScrollMode? defaultScrollMode,
    BookReadingDirection? defaultReadingDirection,
    bool? keepScreenAwake,
    BookImportMode? importMode,
    LibrarySourceMode? sourceMode,
    String? dedicatedFolderPath,
    bool clearDedicatedFolder = false,
    bool? organicHighlightsEnabled,
    bool? showTopProgressStrip,
    bool? focusDndEnabled,
    bool? filterMinSizeEnabled,
    double? filterMinSizeMb,
    bool? filterMinPagesEnabled,
    int? filterMinPages,
    String? lastHighlightColorHex,
    bool? showBookCovers,
    LibraryViewMode? libraryViewMode,
    LibrarySortOrder? librarySortOrder,
    SpineStyle? spineStyle,
    List<int>? customBookOrder,
    Set<int>? pinnedBookIds,
    Set<int>? readLaterBookIds,
  }) {
    return AppSettings(
      localeCode: localeCode ?? this.localeCode,
      appThemeMode: appThemeMode ?? this.appThemeMode,
      themePalette: themePalette ?? this.themePalette,
      accentChoice: accentChoice ?? this.accentChoice,
      defaultLightingMode: defaultLightingMode ?? this.defaultLightingMode,
      defaultScrollMode: defaultScrollMode ?? this.defaultScrollMode,
      defaultReadingDirection:
          defaultReadingDirection ?? this.defaultReadingDirection,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      importMode: importMode ?? this.importMode,
      sourceMode: sourceMode ?? this.sourceMode,
      dedicatedFolderPath: clearDedicatedFolder
          ? null
          : (dedicatedFolderPath ?? this.dedicatedFolderPath),
      organicHighlightsEnabled:
          organicHighlightsEnabled ?? this.organicHighlightsEnabled,
      showTopProgressStrip: showTopProgressStrip ?? this.showTopProgressStrip,
      focusDndEnabled: focusDndEnabled ?? this.focusDndEnabled,
      filterMinSizeEnabled: filterMinSizeEnabled ?? this.filterMinSizeEnabled,
      filterMinSizeMb: filterMinSizeMb ?? this.filterMinSizeMb,
      filterMinPagesEnabled:
          filterMinPagesEnabled ?? this.filterMinPagesEnabled,
      filterMinPages: filterMinPages ?? this.filterMinPages,
      lastHighlightColorHex:
          lastHighlightColorHex ?? this.lastHighlightColorHex,
      showBookCovers: showBookCovers ?? this.showBookCovers,
      libraryViewMode: libraryViewMode ?? this.libraryViewMode,
      librarySortOrder: librarySortOrder ?? this.librarySortOrder,
      spineStyle: spineStyle ?? this.spineStyle,
      customBookOrder: customBookOrder ?? this.customBookOrder,
      pinnedBookIds: pinnedBookIds ?? this.pinnedBookIds,
      readLaterBookIds: readLaterBookIds ?? this.readLaterBookIds,
    );
  }
}

class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kLocale = 'locale_code';
  static const _kAppThemeMode = 'app_theme_mode';
  static const _kTheme = 'theme_palette';
  static const _kAccent = 'accent_choice';
  static const _kLighting = 'default_lighting';
  static const _kScroll = 'default_scroll';
  static const _kDirection = 'default_direction';
  static const _kKeepAwake = 'keep_screen_awake';
  static const _kImportMode = 'import_mode';
  static const _kSourceMode = 'source_mode';
  static const _kDedicatedFolder = 'dedicated_folder_path';
  static const _kOrganicHl = 'organic_highlights_enabled';
  static const _kTopStrip = 'show_top_progress_strip';
  static const _kFocusDnd = 'focus_dnd_enabled';
  static const _kFilterSizeOn = 'filter_min_size_enabled';
  static const _kFilterSizeMb = 'filter_min_size_mb';
  static const _kFilterPagesOn = 'filter_min_pages_enabled';
  static const _kFilterPages = 'filter_min_pages';
  static const _kLastHlColor = 'last_highlight_color_hex';
  static const _kShowBookCovers = 'show_book_covers';
  static const _kLibraryViewMode = 'library_view_mode';
  static const _kLibrarySortOrder = 'library_sort_order';
  static const _kSpineStyle = 'spine_style';
  static const _kCustomBookOrder = 'custom_book_order';
  static const _kPinnedBookIds = 'pinned_book_ids';
  static const _kReadLaterBookIds = 'read_later_book_ids';

  AppSettings load() {
    return AppSettings(
      localeCode: _prefs.getString(_kLocale) ?? 'ar',
      appThemeMode: AppThemeMode.fromKey(_prefs.getString(_kAppThemeMode)),
      themePalette: AppThemePalette.fromKey(_prefs.getString(_kTheme)),
      accentChoice: AppAccentChoice.fromKey(_prefs.getString(_kAccent)),
      defaultLightingMode: ReadingLightingMode.fromKey(
        _prefs.getString(_kLighting),
      ),
      defaultScrollMode: BookScrollMode.fromKey(_prefs.getString(_kScroll)),
      defaultReadingDirection: BookReadingDirection.fromKey(
        _prefs.getString(_kDirection),
      ),
      keepScreenAwake: _prefs.getBool(_kKeepAwake) ?? true,
      importMode: BookImportMode.fromKey(_prefs.getString(_kImportMode)),
      sourceMode: LibrarySourceMode.fromKey(_prefs.getString(_kSourceMode)),
      dedicatedFolderPath: _prefs.getString(_kDedicatedFolder),
      organicHighlightsEnabled: _prefs.getBool(_kOrganicHl) ?? false,
      showTopProgressStrip: _prefs.getBool(_kTopStrip) ?? true,
      focusDndEnabled: _prefs.getBool(_kFocusDnd) ?? false,
      filterMinSizeEnabled: _prefs.getBool(_kFilterSizeOn) ?? false,
      filterMinSizeMb: _prefs.getDouble(_kFilterSizeMb) ?? 1.0,
      filterMinPagesEnabled: _prefs.getBool(_kFilterPagesOn) ?? false,
      filterMinPages: _prefs.getInt(_kFilterPages) ?? 15,
      lastHighlightColorHex: _prefs.getString(_kLastHlColor) ?? '#F2D06B',
      showBookCovers: _prefs.getBool(_kShowBookCovers) ?? true,
      libraryViewMode: LibraryViewMode.fromKey(
        _prefs.getString(_kLibraryViewMode),
      ),
      librarySortOrder: LibrarySortOrder.fromKey(
        _prefs.getString(_kLibrarySortOrder),
      ),
      spineStyle: SpineStyle.fromKey(_prefs.getString(_kSpineStyle)),
      customBookOrder: (_prefs.getStringList(_kCustomBookOrder) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toList(growable: false),
      pinnedBookIds: (_prefs.getStringList(_kPinnedBookIds) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet(),
      readLaterBookIds: (_prefs.getStringList(_kReadLaterBookIds) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet(),
    );
  }

  Future<void> save(AppSettings s) async {
    await Future.wait([
      _prefs.setString(_kLocale, s.localeCode),
      _prefs.setString(_kAppThemeMode, s.appThemeMode.storageKey),
      _prefs.setString(_kTheme, s.themePalette.storageKey),
      _prefs.setString(_kAccent, s.accentChoice.storageKey),
      _prefs.setString(_kLighting, s.defaultLightingMode.name),
      _prefs.setString(_kScroll, s.defaultScrollMode.name),
      _prefs.setString(_kDirection, s.defaultReadingDirection.name),
      _prefs.setBool(_kKeepAwake, s.keepScreenAwake),
      _prefs.setString(_kImportMode, s.importMode.name),
      _prefs.setString(_kSourceMode, s.sourceMode.name),
      if (s.dedicatedFolderPath == null)
        _prefs.remove(_kDedicatedFolder)
      else
        _prefs.setString(_kDedicatedFolder, s.dedicatedFolderPath!),
      _prefs.setBool(_kOrganicHl, s.organicHighlightsEnabled),
      _prefs.setBool(_kTopStrip, s.showTopProgressStrip),
      _prefs.setBool(_kFocusDnd, s.focusDndEnabled),
      _prefs.setBool(_kFilterSizeOn, s.filterMinSizeEnabled),
      _prefs.setDouble(_kFilterSizeMb, s.filterMinSizeMb),
      _prefs.setBool(_kFilterPagesOn, s.filterMinPagesEnabled),
      _prefs.setInt(_kFilterPages, s.filterMinPages),
      _prefs.setString(_kLastHlColor, s.lastHighlightColorHex),
      _prefs.setBool(_kShowBookCovers, s.showBookCovers),
      _prefs.setString(_kLibraryViewMode, s.libraryViewMode.name),
      _prefs.setString(_kLibrarySortOrder, s.librarySortOrder.name),
      _prefs.setString(_kSpineStyle, s.spineStyle.name),
      _prefs.setStringList(
        _kCustomBookOrder,
        s.customBookOrder.map((e) => e.toString()).toList(growable: false),
      ),
      _prefs.setStringList(
        _kPinnedBookIds,
        s.pinnedBookIds.map((e) => e.toString()).toList(growable: false),
      ),
      _prefs.setStringList(
        _kReadLaterBookIds,
        s.readLaterBookIds.map((e) => e.toString()).toList(growable: false),
      ),
    ]);
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(sharedPreferencesProvider));
});

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(settingsRepositoryProvider).load();
  }

  Future<void> _update(AppSettings next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> setLocale(String code) =>
      _update(state.copyWith(localeCode: code));

  Future<void> setAppThemeMode(AppThemeMode mode) =>
      _update(state.copyWith(appThemeMode: mode));

  Future<void> setThemePalette(AppThemePalette palette) =>
      _update(state.copyWith(themePalette: palette));

  Future<void> setAccentChoice(AppAccentChoice accent) =>
      _update(state.copyWith(accentChoice: accent));

  Future<void> setDefaultLightingMode(ReadingLightingMode mode) =>
      _update(state.copyWith(defaultLightingMode: mode));

  Future<void> setDefaultScrollMode(BookScrollMode mode) =>
      _update(state.copyWith(defaultScrollMode: mode));

  Future<void> setDefaultReadingDirection(BookReadingDirection dir) =>
      _update(state.copyWith(defaultReadingDirection: dir));

  Future<void> setKeepScreenAwake(bool value) =>
      _update(state.copyWith(keepScreenAwake: value));

  Future<void> setImportMode(BookImportMode mode) =>
      _update(state.copyWith(importMode: mode));

  Future<void> setSourceMode(LibrarySourceMode mode) =>
      _update(state.copyWith(sourceMode: mode));

  Future<void> setDedicatedFolder(String? path) => _update(
    path == null
        ? state.copyWith(clearDedicatedFolder: true)
        : state.copyWith(dedicatedFolderPath: path),
  );

  Future<void> setOrganicHighlightsEnabled(bool value) =>
      _update(state.copyWith(organicHighlightsEnabled: value));

  Future<void> setShowTopProgressStrip(bool value) =>
      _update(state.copyWith(showTopProgressStrip: value));

  Future<void> setFocusDndEnabled(bool value) =>
      _update(state.copyWith(focusDndEnabled: value));

  Future<void> setFilterMinSizeEnabled(bool value) =>
      _update(state.copyWith(filterMinSizeEnabled: value));

  Future<void> setFilterMinSizeMb(double value) =>
      _update(state.copyWith(filterMinSizeMb: value));

  Future<void> setFilterMinPagesEnabled(bool value) =>
      _update(state.copyWith(filterMinPagesEnabled: value));

  Future<void> setShowBookCovers(bool value) =>
      _update(state.copyWith(showBookCovers: value));

  Future<void> setLibraryViewMode(LibraryViewMode mode) =>
      _update(state.copyWith(libraryViewMode: mode));

  Future<void> setLibrarySortOrder(LibrarySortOrder order) =>
      _update(state.copyWith(librarySortOrder: order));

  Future<void> setSpineStyle(SpineStyle style) =>
      _update(state.copyWith(spineStyle: style));

  Future<void> setCustomBookOrder(List<int> order) =>
      _update(state.copyWith(customBookOrder: List.unmodifiable(order)));

  Future<void> togglePinnedBook(int bookId) {
    final next = Set<int>.from(state.pinnedBookIds);
    if (!next.add(bookId)) {
      next.remove(bookId);
    }
    return _update(state.copyWith(pinnedBookIds: Set.unmodifiable(next)));
  }

  Future<void> toggleReadLaterBook(int bookId) {
    final next = Set<int>.from(state.readLaterBookIds);
    if (!next.add(bookId)) {
      next.remove(bookId);
    }
    return _update(state.copyWith(readLaterBookIds: Set.unmodifiable(next)));
  }

  Future<void> setFilterMinPages(int value) =>
      _update(state.copyWith(filterMinPages: value));

  Future<void> setLastHighlightColorHex(String hex) =>
      _update(state.copyWith(lastHighlightColorHex: hex));

  Future<void> applyRestoredSettings(AppSettings next) => _update(next);
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

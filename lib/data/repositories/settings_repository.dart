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
    this.readerBrightness = 1.0,
    this.readerContrast = 1.0,
    this.enabledFormats = const {'pdf', 'epub'},
    this.reflowFontSize = 18.0,
    this.reflowLineHeight = 1.75,
    this.reflowHorizontalPadding = 22.0,
    this.paperPageTurnEnabled = false,
    this.readingStatsJson,
    this.yearlyGoalBooks = 0,
    this.syncKey,
    this.syncServerUrl = 'https://raff-sync.moustafa0yasser123.workers.dev',
    this.lastCloudSyncIso,
    this.autoCloudSyncEnabled = true,
    this.lastCloudSyncBytes = 0,
    this.lastCloudSyncVersion = 0,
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
  final double readerBrightness;
  final double readerContrast;
  final Set<String> enabledFormats;
  final double reflowFontSize;
  final double reflowLineHeight;
  final double reflowHorizontalPadding;
  final bool paperPageTurnEnabled;
  final String? readingStatsJson;
  final int yearlyGoalBooks;
  final String? syncKey;
  final String syncServerUrl;
  final String? lastCloudSyncIso;
  final bool autoCloudSyncEnabled;
  final int lastCloudSyncBytes;
  final int lastCloudSyncVersion;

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
    double? readerBrightness,
    double? readerContrast,
    Set<String>? enabledFormats,
    double? reflowFontSize,
    double? reflowLineHeight,
    double? reflowHorizontalPadding,
    bool? paperPageTurnEnabled,
    String? readingStatsJson,
    int? yearlyGoalBooks,
    String? syncKey,
    bool clearSyncKey = false,
    String? syncServerUrl,
    String? lastCloudSyncIso,
    bool? autoCloudSyncEnabled,
    int? lastCloudSyncBytes,
    int? lastCloudSyncVersion,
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
      readerBrightness: readerBrightness ?? this.readerBrightness,
      readerContrast: readerContrast ?? this.readerContrast,
      enabledFormats: enabledFormats ?? this.enabledFormats,
      reflowFontSize: reflowFontSize ?? this.reflowFontSize,
      reflowLineHeight: reflowLineHeight ?? this.reflowLineHeight,
      reflowHorizontalPadding:
          reflowHorizontalPadding ?? this.reflowHorizontalPadding,
      paperPageTurnEnabled: paperPageTurnEnabled ?? this.paperPageTurnEnabled,
      readingStatsJson: readingStatsJson ?? this.readingStatsJson,
      yearlyGoalBooks: yearlyGoalBooks ?? this.yearlyGoalBooks,
      syncKey: clearSyncKey ? null : (syncKey ?? this.syncKey),
      syncServerUrl: syncServerUrl ?? this.syncServerUrl,
      lastCloudSyncIso: lastCloudSyncIso ?? this.lastCloudSyncIso,
      autoCloudSyncEnabled: autoCloudSyncEnabled ?? this.autoCloudSyncEnabled,
      lastCloudSyncBytes: lastCloudSyncBytes ?? this.lastCloudSyncBytes,
      lastCloudSyncVersion: lastCloudSyncVersion ?? this.lastCloudSyncVersion,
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
  static const _kReaderBrightness = 'reader_brightness';
  static const _kReaderContrast = 'reader_contrast';
  static const _kEnabledFormats = 'enabled_formats';
  static const _kReflowFontSize = 'reflow_font_size';
  static const _kReflowLineHeight = 'reflow_line_height';
  static const _kReflowPadding = 'reflow_horizontal_padding';
  static const _kPaperPageTurn = 'paper_page_turn_enabled';
  static const _kReadingStatsJson = 'reading_stats_json';
  static const _kYearlyGoalBooks = 'yearly_goal_books';
  static const _kSyncKey = 'cloud_sync_key';
  static const _kSyncServerUrl = 'cloud_sync_server_url';
  static const _kLastCloudSyncIso = 'cloud_last_sync_iso';
  static const _kAutoCloudSync = 'cloud_auto_sync_enabled';
  static const _kLastCloudSyncBytes = 'cloud_last_sync_bytes';
  static const _kLastCloudSyncVersion = 'cloud_last_sync_version';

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
      readerBrightness: (_prefs.getDouble(_kReaderBrightness) ?? 1.0).clamp(
        0.40,
        1.35,
      ),
      readerContrast: (_prefs.getDouble(_kReaderContrast) ?? 1.0).clamp(
        0.65,
        1.50,
      ),
      enabledFormats: (() {
        final saved = _prefs.getStringList(_kEnabledFormats);
        if (saved == null || saved.isEmpty) return const {'pdf', 'epub'};
        return saved.map((e) => e.toLowerCase()).toSet();
      })(),
      reflowFontSize: (_prefs.getDouble(_kReflowFontSize) ?? 18.0).clamp(
        13.0,
        32.0,
      ),
      reflowLineHeight: (_prefs.getDouble(_kReflowLineHeight) ?? 1.75).clamp(
        1.25,
        2.4,
      ),
      reflowHorizontalPadding: (_prefs.getDouble(_kReflowPadding) ?? 22.0)
          .clamp(10.0, 48.0),
      paperPageTurnEnabled: _prefs.getBool(_kPaperPageTurn) ?? false,
      readingStatsJson: _prefs.getString(_kReadingStatsJson),
      yearlyGoalBooks: _prefs.getInt(_kYearlyGoalBooks) ?? 0,
      syncKey: _prefs.getString(_kSyncKey),
      syncServerUrl:
          _prefs.getString(_kSyncServerUrl) ??
          'https://raff-sync.moustafa0yasser123.workers.dev',
      lastCloudSyncIso: _prefs.getString(_kLastCloudSyncIso),
      autoCloudSyncEnabled: _prefs.getBool(_kAutoCloudSync) ?? true,
      lastCloudSyncBytes: _prefs.getInt(_kLastCloudSyncBytes) ?? 0,
      lastCloudSyncVersion: _prefs.getInt(_kLastCloudSyncVersion) ?? 0,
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
      _prefs.setDouble(_kReaderBrightness, s.readerBrightness),
      _prefs.setDouble(_kReaderContrast, s.readerContrast),
      _prefs.setStringList(
        _kEnabledFormats,
        s.enabledFormats.toList(growable: false),
      ),
      _prefs.setDouble(_kReflowFontSize, s.reflowFontSize),
      _prefs.setDouble(_kReflowLineHeight, s.reflowLineHeight),
      _prefs.setDouble(_kReflowPadding, s.reflowHorizontalPadding),
      _prefs.setBool(_kPaperPageTurn, s.paperPageTurnEnabled),
      if (s.readingStatsJson == null)
        _prefs.remove(_kReadingStatsJson)
      else
        _prefs.setString(_kReadingStatsJson, s.readingStatsJson!),
      _prefs.setInt(_kYearlyGoalBooks, s.yearlyGoalBooks),
      if (s.syncKey == null)
        _prefs.remove(_kSyncKey)
      else
        _prefs.setString(_kSyncKey, s.syncKey!),
      _prefs.setString(_kSyncServerUrl, s.syncServerUrl),
      if (s.lastCloudSyncIso == null)
        _prefs.remove(_kLastCloudSyncIso)
      else
        _prefs.setString(_kLastCloudSyncIso, s.lastCloudSyncIso!),
      _prefs.setBool(_kAutoCloudSync, s.autoCloudSyncEnabled),
      _prefs.setInt(_kLastCloudSyncBytes, s.lastCloudSyncBytes),
      _prefs.setInt(_kLastCloudSyncVersion, s.lastCloudSyncVersion),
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

  Future<void> setReaderBrightness(double value) =>
      _update(state.copyWith(readerBrightness: value.clamp(0.40, 1.35)));

  Future<void> setReaderContrast(double value) =>
      _update(state.copyWith(readerContrast: value.clamp(0.65, 1.50)));

  Future<void> toggleEnabledFormat(String formatKey) {
    final next = Set<String>.from(state.enabledFormats);
    if (next.contains(formatKey)) {
      // Never allow disabling ALL formats (keep at least one active)
      if (next.length > 1) next.remove(formatKey);
    } else {
      next.add(formatKey);
    }
    return _update(state.copyWith(enabledFormats: Set.unmodifiable(next)));
  }

  Future<void> setReflowFontSize(double value) =>
      _update(state.copyWith(reflowFontSize: value.clamp(13.0, 32.0)));

  Future<void> setReflowLineHeight(double value) =>
      _update(state.copyWith(reflowLineHeight: value.clamp(1.25, 2.4)));

  Future<void> setReflowHorizontalPadding(double value) =>
      _update(state.copyWith(reflowHorizontalPadding: value.clamp(10.0, 48.0)));

  Future<void> setPaperPageTurnEnabled(bool value) =>
      _update(state.copyWith(paperPageTurnEnabled: value));

  Future<void> setReadingStatsJson(String json) =>
      _update(state.copyWith(readingStatsJson: json));

  Future<void> setYearlyGoalBooks(int goal) =>
      _update(state.copyWith(yearlyGoalBooks: goal < 0 ? 0 : goal));

  Future<void> setSyncKey(String? key) => _update(
    key == null || key.trim().isEmpty
        ? state.copyWith(clearSyncKey: true)
        : state.copyWith(syncKey: key.trim().toUpperCase()),
  );

  Future<void> setSyncServerUrl(String url) =>
      _update(state.copyWith(syncServerUrl: url.trim()));

  Future<void> setLastCloudSyncIso(String iso) =>
      _update(state.copyWith(lastCloudSyncIso: iso));

  Future<void> setAutoCloudSyncEnabled(bool value) =>
      _update(state.copyWith(autoCloudSyncEnabled: value));

  Future<void> recordCloudSyncMeta({
    required String iso,
    required int sizeBytes,
    required int version,
  }) => _update(
    state.copyWith(
      lastCloudSyncIso: iso,
      lastCloudSyncBytes: sizeBytes,
      lastCloudSyncVersion: version,
    ),
  );

  Future<void> applyRestoredSettings(AppSettings next) => _update(next);
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

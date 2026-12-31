import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/quotes/presentation/quote_card_studio_screen.dart';
import 'package:raff/features/reader/presentation/widgets/book_navigation_sheet.dart';
import 'package:raff/features/reader/presentation/widgets/color_wheel_dialog.dart';
import 'package:raff/features/reader/presentation/widgets/highlight_action_popover.dart';
import 'package:raff/features/reader/presentation/widgets/paper_page_turn.dart';
import 'package:raff/features/reader/presentation/widgets/reader_settings_sheet.dart';
import 'package:raff/features/reader/presentation/widgets/sleep_timer_expired_dialog.dart';
import 'package:raff/features/reader/services/double_tap_gesture_tracker.dart';
import 'package:raff/features/reader/services/highlight_eraser.dart';
import 'package:raff/features/reader/services/highlight_geometry.dart';
import 'package:raff/features/reader/services/highlight_merge_helper.dart';
import 'package:raff/features/reader/services/pdf_line_detector.dart';
import 'package:raff/features/reader/services/reader_color_filter.dart';
import 'package:raff/features/reader/services/smart_highlight_snapper.dart';
import 'package:raff/features/stats/services/reading_stats_service.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.bookId,
    this.initialPageOverride,
  });

  final int bookId;
  final int? initialPageOverride;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final PdfViewerController _pdfController = PdfViewerController();
  late final PdfTextSearcher _textSearcher = PdfTextSearcher(_pdfController);
  PageController? _paperPageController;

  final GlobalKey _navButtonKey = GlobalKey();
  bool _barsVisible = false;
  bool _initialized = false;
  bool _allowPop = false;
  int _initialPage = 1;
  int _currentPage = 1;
  int _maxReachedPage = 1;
  int _totalPages = 0;
  double _marginCropPercent = 0.0;

  late ReadingLightingMode _lightingMode;
  double _brightness = 1.0;
  double _contrast = 1.0;
  BookScrollMode _scrollMode = BookScrollMode.vertical;
  BookReadingDirection _readingDirection = BookReadingDirection.rtl;
  bool _keepAwake = true;

  // Sleep / eye-rest timer state
  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  bool _sleepWarningShown = false;
  bool _sleepDialogOpen = false;

  // Reading stats session tracking (cache notifier/json so dispose() never touches ref!)
  final DateTime _sessionStartedAt = DateTime.now();
  final Set<int> _sessionVisitedPages = {};
  late final SettingsNotifier _settingsNotifier;
  String? _cachedStatsJson;

  List<PdfOutlineNode>? _outline;
  List<Highlight> _bookHighlights = const [];
  List<Bookmark> _bookBookmarks = const [];
  StreamSubscription<List<Highlight>>? _highlightsSub;
  StreamSubscription<List<Bookmark>>? _bookmarksSub;

  // Unified professional temporary selection (works on text, OCR & scanned PDFs!)
  // Uses PdfLineDetector so it is NEVER tricked by 1-line watermarks.
  int? _tempSelPageNumber;
  Rect? _tempSelPageRect;
  Offset? _tempSelStartDoc;
  List<Rect> _tempSelNormRects = const [];
  String _tempSelText = '';
  bool _tempSelHasRealText = false;
  Offset? _pointerDownPos;
  DateTime? _pointerDownTime;
  final DoubleTapGestureTracker _doubleTapTracker = DoubleTapGestureTracker();
  Timer? _singleTapTimer;
  bool _quickHighlightActive = false;
  final FocusNode _readerFocusNode = FocusNode();

  // Unified pen highlighter state (Auto-Snap default, Freehand checkbox optional)
  bool _freehandMode = false; // true when the pen toolbar is open
  bool _penScrollPaused =
      false; // lets user scroll freely while keeping pen bar open
  bool _isFreehandChecked = false; // Checkbox default: FALSE = smart auto-snap!
  bool _eraserMode = false; // true when eraser tool is active
  Offset? _eraserCursorLocal;
  final List<List<Highlight>> _eraserUndoBatches = [];
  final Map<int, Highlight> _eraserWorkingMap = {};
  final Set<int> _eraserDeletedIds = {};
  final Map<int, Highlight> _currentDragOriginals = {};
  String _freehandColorHex = AppColors.highlightColors.first.hex;
  final List<Offset> _activeStrokeGlobal = [];
  int? _activeStrokePageNumber;
  Rect? _activeStrokePageRect;
  final List<int> _sessionFreehandIds = [];
  bool _isSnappingHighlight = false;

  // Lightweight LRU cache of last 3 analyzed pages (MuPDF + Otsu line engine)
  final Map<int, DetectedPageLines> _pageLinesCache = {};
  int? _cachedLinesPageNumber;
  List<Rect> _cachedPageLines = const [];
  List<List<Rect>> _cachedWordsPerLine = const [];
  String? _cachedPageText;
  List<PdfRect> _cachedCharRects = const [];
  List<Rect> _livePreviewNormRects = const [];
  Future<void>? _lineCacheJob;

  bool _isHandlingExit = false;
  Timer? _progressDebounce;
  bool _showSearchBar = false;
  final TextEditingController _searchController = TextEditingController();

  void _applySystemUiForBars(bool visible) {
    SystemChrome.setEnabledSystemUIMode(
      visible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
    ).catchError((_) {});
  }

  void _setBarsVisible(bool visible) {
    setState(() => _barsVisible = visible);
    _applySystemUiForBars(visible);
  }

  @override
  void initState() {
    super.initState();
    _applySystemUiForBars(_barsVisible);
    final settings = ref.read(settingsProvider);
    _settingsNotifier = ref.read(settingsProvider.notifier);
    _cachedStatsJson = settings.readingStatsJson;
    _lightingMode = settings.defaultLightingMode;
    _brightness = settings.readerBrightness;
    _contrast = settings.readerContrast;
    _keepAwake = settings.keepScreenAwake;
    _freehandColorHex = settings.lastHighlightColorHex;
    if (_keepAwake) {
      WakelockPlus.enable().catchError((_) {});
    }

    final repo = ref.read(libraryRepositoryProvider);
    _highlightsSub = repo.watchHighlightsForBook(widget.bookId).listen((list) {
      if (mounted) {
        setState(() => _bookHighlights = list);
      }
    });
    _bookmarksSub = repo.watchBookmarksForBook(widget.bookId).listen((list) {
      if (mounted) {
        setState(() => _bookBookmarks = list);
      }
    });

    _textSearcher.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _recordReadingSessionStats();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
        .catchError((_) {});
    _progressDebounce?.cancel();
    _singleTapTimer?.cancel();
    _sleepTimer?.cancel();
    _highlightsSub?.cancel();
    _bookmarksSub?.cancel();
    _textSearcher.dispose();
    _paperPageController?.dispose();
    _searchController.dispose();
    _readerFocusNode.dispose();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  void _recordReadingSessionStats() {
    final mins = DateTime.now().difference(_sessionStartedAt).inMinutes;
    final pages = _sessionVisitedPages.length;
    if (mins <= 0 && pages <= 0) return;
    final map = ReadingStatsService.decodeMap(_cachedStatsJson);
    final next = ReadingStatsService.addProgress(
      map,
      when: DateTime.now(),
      minutes: mins,
      pages: pages,
    );
    final encoded = ReadingStatsService.encodeMap(next);
    _cachedStatsJson = encoded;
    unawaited(_settingsNotifier.setReadingStatsJson(encoded));
  }

  void _initFromBook(Book book) {
    if (_initialized) return;
    _initialized = true;
    _scrollMode = BookScrollMode.fromKey(book.scrollMode);
    _readingDirection = BookReadingDirection.fromKey(book.readingDirection);
    _marginCropPercent = book.marginCropPercent.clamp(0.0, 0.28);
    _maxReachedPage = book.maxReachedPage > book.lastPage
        ? book.maxReachedPage
        : book.lastPage;
    final rawTarget = widget.initialPageOverride ?? book.lastPage;
    // Preserve lastPage when pageCount == 0 (metadata not indexed yet!)
    _initialPage = book.pageCount > 0
        ? rawTarget.clamp(1, book.pageCount)
        : (rawTarget < 1 ? 1 : rawTarget);
    _currentPage = _initialPage;
    if (_currentPage > _maxReachedPage) {
      _maxReachedPage = _currentPage;
    }
    _totalPages = book.pageCount;
  }

  void _scheduleProgressSave(int page, int total) {
    final capturedMax = _maxReachedPage;
    _progressDebounce?.cancel();
    _progressDebounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      ref
          .read(libraryRepositoryProvider)
          .updateProgress(
            bookId: widget.bookId,
            lastPage: page,
            pageCount: total,
            maxReachedPage: capturedMax,
          );
    });
  }

  Future<void> _handleExitRequest() async {
    if (_isHandlingExit) return;
    _isHandlingExit = true;
    _progressDebounce?.cancel();
    try {
      // Only prompt when reader went backwards by 3+ pages from max reached
      if (_currentPage <= _maxReachedPage - 3 && _maxReachedPage > 1) {
        final s = AppStrings.of(context);
        final choice = await showAnchoredPopover<String>(
          context: context,
          minWidth: 268,
          maxWidth: 312,
          builder: (ctx) => Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.maxPageDialogTitle,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  s.maxPageDialogBody(_maxReachedPage, _currentPage),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                SoftActionButton(
                  label: s.saveMaxPage(_maxReachedPage),
                  filled: true,
                  expand: true,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onPressed: () => Navigator.pop(ctx, 'max'),
                ),
                const SizedBox(height: 7),
                SoftActionButton(
                  label: s.saveCurrentPage(_currentPage),
                  tone: SoftButtonTone.secondary,
                  expand: true,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onPressed: () => Navigator.pop(ctx, 'current'),
                ),
                const SizedBox(height: 7),
                SoftActionButton(
                  label: s.cancel,
                  tone: SoftButtonTone.neutral,
                  expand: true,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () => Navigator.pop(ctx, 'cancel'),
                ),
              ],
            ),
          ),
        );
        if (choice == null || choice == 'cancel') return;

        final targetPage = choice == 'max' ? _maxReachedPage : _currentPage;
        final nextMax = choice == 'max' ? _maxReachedPage : _currentPage;
        await ref
            .read(libraryRepositoryProvider)
            .updateProgress(
              bookId: widget.bookId,
              lastPage: targetPage,
              pageCount: _totalPages,
              maxReachedPage: nextMax,
            );
      } else {
        await ref
            .read(libraryRepositoryProvider)
            .updateProgress(
              bookId: widget.bookId,
              lastPage: _currentPage,
              pageCount: _totalPages,
              maxReachedPage: _maxReachedPage,
            );
      }

      if (!mounted) return;
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    } finally {
      _isHandlingExit = false;
    }
  }

  ColorFilter? _pageColorFilter() {
    return ReaderColorFilter.buildColorFilter(
      mode: _lightingMode,
      brightness: _brightness,
      contrast: _contrast,
    );
  }

  void _setSleepTimerMinutes(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes == null || minutes <= 0) {
      if (mounted) {
        setState(() {
          _sleepRemaining = null;
          _sleepWarningShown = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _sleepRemaining = Duration(minutes: minutes);
        _sleepWarningShown = false;
      });
    }

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final rem = _sleepRemaining;
      if (rem == null) {
        timer.cancel();
        return;
      }
      final next = rem - const Duration(seconds: 1);
      if (next.inSeconds <= 0) {
        timer.cancel();
        _sleepTimer = null;
        setState(() => _sleepRemaining = null);
        unawaited(_onSleepTimerExpired());
        return;
      }

      if (next.inSeconds <= 60 && !_sleepWarningShown) {
        _sleepWarningShown = true;
        final s = AppStrings.of(context);
        appSnack(
          context,
          s.sleepTimerOneMinuteLeft,
          duration: const Duration(seconds: 4),
        );
      }
      setState(() => _sleepRemaining = next);
    });
  }

  Future<void> _saveAndCloseImmediately() async {
    _progressDebounce?.cancel();
    _singleTapTimer?.cancel();
    _sleepTimer?.cancel();
    await ref
        .read(libraryRepositoryProvider)
        .updateProgress(
          bookId: widget.bookId,
          lastPage: _currentPage,
          pageCount: _totalPages,
          maxReachedPage: _maxReachedPage,
        );
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.of(context).pop();
  }

  Future<void> _onSleepTimerExpired() async {
    if (_sleepDialogOpen || !mounted) return;
    _sleepDialogOpen = true;
    final choice = await showSleepTimerExpiredDialog(context);
    _sleepDialogOpen = false;
    if (!mounted) return;
    if (choice == 'close') {
      await _saveAndCloseImmediately();
    } else if (choice == 'snooze') {
      _setSleepTimerMinutes(10);
    }
  }

  void _showReadingSettingsSheet() {
    showRaffBottomSheet<void>(
      context: context,
      builder: (_) => ReaderSettingsSheet(
        bookId: widget.bookId,
        lightingMode: _lightingMode,
        brightness: _brightness,
        contrast: _contrast,
        scrollMode: _scrollMode,
        readingDirection: _readingDirection,
        marginCropPercent: _marginCropPercent,
        sleepRemaining: _sleepRemaining,
        onLightingChanged: (m) {
          if (mounted) setState(() => _lightingMode = m);
        },
        onBrightnessChanged: (v) {
          if (mounted) setState(() => _brightness = v);
        },
        onContrastChanged: (v) {
          if (mounted) setState(() => _contrast = v);
        },
        onScrollModeChanged: (sm) {
          if (mounted) setState(() => _scrollMode = sm);
        },
        onDirectionChanged: (dir) {
          if (mounted) setState(() => _readingDirection = dir);
        },
        onMarginCropChanged: (v) {
          if (mounted) setState(() => _marginCropPercent = v);
        },
        onSleepTimerMinutesChanged: _setSleepTimerMinutes,
        onPaperPageTurnToggled: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Color _readerBackdropColor() {
    switch (_lightingMode) {
      case ReadingLightingMode.light:
        return AppColors.paperBg;
      case ReadingLightingMode.sepia:
        return AppColors.sepiaBg;
      case ReadingLightingMode.dark:
        return AppColors.darkBg;
    }
  }

  PdfPageLayoutStrategy _layoutStrategy() {
    switch (_scrollMode) {
      case BookScrollMode.vertical:
        return const SequentialPagesLayout(
          scrollDirection: Axis.vertical,
          spacing: 10,
          margin: 8,
        );
      case BookScrollMode.horizontal:
        return const SequentialPagesLayout(
          scrollDirection: Axis.horizontal,
          spacing: 12,
          margin: 8,
        );
      case BookScrollMode.facing:
        return FacingPagesLayout(
          coverPage: true,
          rightToLeft: _readingDirection == BookReadingDirection.rtl,
          margin: 10,
        );
    }
  }

  bool get _isCurrentPageBookmarked =>
      _bookBookmarks.any((b) => b.pageNumber == _currentPage);

  Future<void> _toggleBookmark({bool askNote = false}) async {
    final s = AppStrings.of(context);
    final repo = ref.read(libraryRepositoryProvider);
    if (_isCurrentPageBookmarked && !askNote) {
      await repo.deleteBookmarkByBookAndPage(widget.bookId, _currentPage);
      if (!mounted) return;
      appSnack(
        context,
        s.bookmarkRemoved,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    String? note;
    if (askNote) {
      final controller = TextEditingController();
      final result = await showAnchoredPopover<String>(
        context: context,
        minWidth: 264,
        maxWidth: 306,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.addBookmarkNote,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 3,
                decoration: InputDecoration(hintText: s.noteHint),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SoftActionButton(
                      label: s.cancel,
                      tone: SoftButtonTone.neutral,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SoftActionButton(
                      label: s.save,
                      filled: true,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(ctx, controller.text),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      controller.dispose();
      if (result == null) return;
      note = result;
    }

    await repo.addBookmark(
      bookId: widget.bookId,
      pageNumber: _currentPage,
      note: note,
    );
    if (!mounted) return;
    appSnack(context, s.bookmarkAdded, duration: const Duration(seconds: 2));
  }

  void _clearTempSelection() {
    setState(() {
      _tempSelPageNumber = null;
      _tempSelPageRect = null;
      _tempSelStartDoc = null;
      _tempSelNormRects = const [];
      _tempSelText = '';
      _tempSelHasRealText = false;
    });
  }

  String _extractTextForRects(int pageNumber, List<Rect> normRects) {
    final cached = _pageLinesCache[pageNumber];
    if (cached == null ||
        !cached.fromTextLayer ||
        cached.text == null ||
        cached.charRects.isEmpty) {
      return '';
    }
    final pages = _pdfController.document.pages;
    if (pageNumber < 1 || pageNumber > pages.length) return '';
    final pdfPage = pages[pageNumber - 1];
    if (pdfPage.width <= 0 || pdfPage.height <= 0) return '';
    final buf = StringBuffer();
    final fullText = cached.text!;
    final charRects = cached.charRects;
    for (int i = 0; i < charRects.length && i < fullText.length; i++) {
      final cr = charRects[i];
      final cx = (cr.left + cr.right) * 0.5 / pdfPage.width;
      final cy = 1.0 - ((cr.top + cr.bottom) * 0.5 / pdfPage.height);
      final inside = normRects.any(
        (r) =>
            cx >= r.left - 0.005 &&
            cx <= r.right + 0.005 &&
            cy >= r.top - 0.006 &&
            cy <= r.bottom + 0.006,
      );
      if (inside) buf.write(fullText[i]);
    }
    return buf.toString().trim();
  }

  Future<void> _onTempSelectStart(Offset globalPosition) async {
    if (_freehandMode) return;
    final docPoint = _pdfController.globalToDocument(globalPosition);
    if (docPoint == null) return;
    final hit = _findPageAt(docPoint);
    if (hit == null) return;

    await _ensurePageLinesCached(hit.pageNumber);
    if (!mounted) return;

    final startEnd = docPoint + const Offset(1, 0);
    final normRects = _computeLiveReadingOrderLines(
      docPoint,
      startEnd,
      hit.pageRect,
    );
    final extracted = _extractTextForRects(hit.pageNumber, normRects);
    final cached = _pageLinesCache[hit.pageNumber];

    setState(() {
      _tempSelPageNumber = hit.pageNumber;
      _tempSelPageRect = hit.pageRect;
      _tempSelStartDoc = docPoint;
      _tempSelNormRects = normRects;
      _tempSelText = extracted;
      _tempSelHasRealText =
          (cached?.fromTextLayer ?? false) && extracted.isNotEmpty;
    });
  }

  void _onTempSelectUpdate(Offset globalPosition) {
    final startDoc = _tempSelStartDoc;
    final pageRect = _tempSelPageRect;
    final pageNumber = _tempSelPageNumber;
    if (startDoc == null || pageRect == null || pageNumber == null) return;

    final docPoint = _pdfController.globalToDocument(globalPosition);
    if (docPoint == null) return;

    final normRects = _computeLiveReadingOrderLines(
      startDoc,
      docPoint,
      pageRect,
    );
    final extracted = _extractTextForRects(pageNumber, normRects);
    final cached = _pageLinesCache[pageNumber];

    setState(() {
      _tempSelNormRects = normRects;
      _tempSelText = extracted;
      _tempSelHasRealText =
          (cached?.fromTextLayer ?? false) && extracted.isNotEmpty;
    });
  }

  Future<void> _saveTempSelectionAsHighlight(
    String colorHex, {
    bool askNote = false,
  }) async {
    final pageNumber = _tempSelPageNumber;
    final normRects = _tempSelNormRects;
    if (pageNumber == null || normRects.isEmpty) return;

    final s = AppStrings.of(context);
    final settings = ref.read(settingsProvider);
    final label = _tempSelText.isNotEmpty
        ? _tempSelText
        : s.autoSnapHighlightLabel;

    String? note;
    if (askNote && mounted) {
      final controller = TextEditingController();
      note = await showAnchoredPopover<String>(
        context: context,
        minWidth: 268,
        maxWidth: 312,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.addHighlight,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.fromHex(colorHex).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(9),
                  border: BorderDirectional(
                    start: BorderSide(
                      color: AppColors.fromHex(colorHex),
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 2,
                decoration: InputDecoration(hintText: s.noteHint),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SoftActionButton(
                      label: s.cancel,
                      tone: SoftButtonTone.neutral,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SoftActionButton(
                      label: s.save,
                      filled: true,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(ctx, controller.text),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      controller.dispose();
      if (note == null) return;
    }

    final encoded = normRects
        .map(
          (r) => {
            'l': r.left,
            't': r.top,
            'r': r.right,
            'b': r.bottom,
            'n': 1.0,
          },
        )
        .toList();

    final id = await ref
        .read(libraryRepositoryProvider)
        .addHighlight(
          bookId: widget.bookId,
          pageNumber: pageNumber,
          selectedText: label,
          colorHex: colorHex,
          note: note,
          highlightType: 'text',
          rectsJson: jsonEncode(encoded),
          isOrganic: settings.organicHighlightsEnabled,
        );
    _sessionFreehandIds.add(id);
    await ref
        .read(settingsProvider.notifier)
        .setLastHighlightColorHex(colorHex);

    if (!mounted) return;
    _clearTempSelection();
    appSnack(context, s.highlightSaved, duration: const Duration(seconds: 2));
  }

  Future<void> _copyTempSelection() async {
    if (!_tempSelHasRealText || _tempSelText.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _tempSelText));
    if (!mounted) return;
    appSnack(
      context,
      AppStrings.of(context).textCopied,
      duration: const Duration(seconds: 2),
    );
  }

  // ── Quick Double-Tap & Drag Auto-Highlight ─────────────────────────────────

  Rect? _findWordRectAt(int pageNumber, Offset normPt) {
    final cached = _pageLinesCache[pageNumber];
    if (cached == null || cached.lines.isEmpty) return null;
    for (
      int i = 0;
      i < cached.lines.length && i < cached.wordsPerLine.length;
      i++
    ) {
      final line = cached.lines[i];
      if (normPt.dy < line.top - 0.01 || normPt.dy > line.bottom + 0.01) {
        continue;
      }
      for (final word in cached.wordsPerLine[i]) {
        if (normPt.dx >= word.left - 0.012 && normPt.dx <= word.right + 0.012) {
          return Rect.fromLTRB(word.left, line.top, word.right, line.bottom);
        }
      }
    }
    return null;
  }

  void _startQuickHighlight(Offset globalPosition) {
    final docPoint = _pdfController.globalToDocument(globalPosition);
    if (docPoint == null) return;
    final hit = _findPageAt(docPoint);
    if (hit == null || hit.pageRect.width <= 0 || hit.pageRect.height <= 0) {
      return;
    }
    final normPt = Offset(
      ((docPoint.dx - hit.pageRect.left) / hit.pageRect.width).clamp(0.0, 1.0),
      ((docPoint.dy - hit.pageRect.top) / hit.pageRect.height).clamp(0.0, 1.0),
    );

    unawaited(HapticFeedback.selectionClick());

    final initialWord = _findWordRectAt(hit.pageNumber, normPt);
    final initialRects = initialWord != null ? <Rect>[initialWord] : <Rect>[];

    setState(() {
      _quickHighlightActive = true;
      _activeStrokePageNumber = hit.pageNumber;
      _activeStrokePageRect = hit.pageRect;
      _activeStrokeGlobal
        ..clear()
        ..add(docPoint);
      _livePreviewNormRects = initialRects;
    });

    unawaited(() async {
      await _ensurePageLinesCached(hit.pageNumber);
      if (!mounted ||
          !_quickHighlightActive ||
          _activeStrokePageNumber != hit.pageNumber) {
        return;
      }
      if (_activeStrokeGlobal.length == 1) {
        final w = _findWordRectAt(hit.pageNumber, normPt);
        if (w != null) {
          setState(() => _livePreviewNormRects = [w]);
        }
      } else if (_activeStrokeGlobal.length > 1) {
        setState(() {
          _livePreviewNormRects = _computeLiveReadingOrderLines(
            _activeStrokeGlobal.first,
            _activeStrokeGlobal.last,
            hit.pageRect,
          );
        });
      }
    }());
  }

  void _updateQuickHighlight(Offset globalPosition) {
    final pageRect = _activeStrokePageRect;
    final pageNumber = _activeStrokePageNumber;
    if (pageRect == null || pageNumber == null) return;
    final docPoint = _pdfController.globalToDocument(globalPosition);
    if (docPoint == null) return;

    if (_activeStrokeGlobal.isNotEmpty &&
        (docPoint - _activeStrokeGlobal.last).distance < 2.0) {
      return;
    }

    _activeStrokeGlobal.add(docPoint);
    final startDoc = _activeStrokeGlobal.first;
    final distNormX = (docPoint.dx - startDoc.dx).abs() / pageRect.width;
    final distNormY = (docPoint.dy - startDoc.dy).abs() / pageRect.height;

    List<Rect> preview;
    if (distNormX < 0.018 && distNormY < 0.018) {
      final normStart = Offset(
        ((startDoc.dx - pageRect.left) / pageRect.width).clamp(0.0, 1.0),
        ((startDoc.dy - pageRect.top) / pageRect.height).clamp(0.0, 1.0),
      );
      final word = _findWordRectAt(pageNumber, normStart);
      preview = word != null ? [word] : const [];
    } else {
      preview = _computeLiveReadingOrderLines(startDoc, docPoint, pageRect);
    }
    setState(() => _livePreviewNormRects = preview);
  }

  Future<void> _endQuickHighlight() async {
    final pageNumber = _activeStrokePageNumber;
    final pageRect = _activeStrokePageRect;
    final capturedPoints = List<Offset>.from(_activeStrokeGlobal);
    final capturedPreview = List<Rect>.from(_livePreviewNormRects);

    setState(() {
      _quickHighlightActive = false;
      _activeStrokeGlobal.clear();
      _activeStrokePageNumber = null;
      _activeStrokePageRect = null;
      _livePreviewNormRects = const [];
    });

    if (pageNumber == null || pageRect == null || capturedPoints.isEmpty) {
      return;
    }

    await _ensurePageLinesCached(pageNumber);
    if (!mounted) return;

    List<Rect> finalRects = capturedPreview;
    if (finalRects.isEmpty) {
      final startDoc = capturedPoints.first;
      final endDoc = capturedPoints.last;
      final normStart = Offset(
        ((startDoc.dx - pageRect.left) / pageRect.width).clamp(0.0, 1.0),
        ((startDoc.dy - pageRect.top) / pageRect.height).clamp(0.0, 1.0),
      );
      final dx = (endDoc.dx - startDoc.dx).abs() / pageRect.width;
      final dy = (endDoc.dy - startDoc.dy).abs() / pageRect.height;
      if (dx < 0.022 && dy < 0.022) {
        final w = _findWordRectAt(pageNumber, normStart);
        if (w != null) {
          finalRects = [w];
        } else {
          finalRects = [
            Rect.fromCenter(center: normStart, width: 0.14, height: 0.028),
          ];
        }
      } else {
        finalRects = _computeLiveReadingOrderLines(startDoc, endDoc, pageRect);
      }
    }

    if (finalRects.isEmpty) return;

    final alreadyExists = _bookHighlights.any((h) {
      if (h.pageNumber != pageNumber || h.rectsJson == null) return false;
      final existing = HighlightGeometry.decodeToCanvasRects(
        h.rectsJson!,
        const Rect.fromLTWH(0, 0, 1, 1),
      );
      return HighlightGeometry.rectsSubstantiallyOverlap(existing, finalRects);
    });
    if (alreadyExists) return;

    final s = AppStrings.of(context);
    final extracted = _extractTextForRects(pageNumber, finalRects);
    final label = extracted.isNotEmpty ? extracted : s.autoSnapHighlightLabel;
    final repo = ref.read(libraryRepositoryProvider);
    final now = DateTime.now();
    final previous = _sessionFreehandIds.isEmpty
        ? null
        : _bookHighlights
              .where((h) => h.id == _sessionFreehandIds.last)
              .firstOrNull;
    final canMerge =
        previous != null &&
        HighlightMergeHelper.shouldMerge(
          previous: previous,
          pageNumber: pageNumber,
          colorHex: _freehandColorHex,
          highlightType: 'text',
          newNormRects: finalRects,
          now: now,
        );

    int savedId;
    if (canMerge) {
      final merged = HighlightMergeHelper.merge(
        previous: previous,
        newNormRects: finalRects,
        newText: label,
      );
      await repo.updateHighlightContent(
        id: previous.id,
        selectedText: merged.selectedText,
        rectsJson: merged.rectsJson,
      );
      savedId = previous.id;
    } else {
      final encoded = HighlightEraser.encodeNormalizedRects(finalRects);
      savedId = await repo.addHighlight(
        bookId: widget.bookId,
        pageNumber: pageNumber,
        selectedText: label,
        colorHex: _freehandColorHex,
        highlightType: 'text',
        rectsJson: encoded,
        isOrganic: ref.read(settingsProvider).organicHighlightsEnabled,
      );
      _sessionFreehandIds.add(savedId);
    }

    if (!mounted) return;
    appSnack(
      context,
      s.highlightSaved,
      duration: const Duration(seconds: 3),
      actionLabel: s.undo,
      onAction: () {
        if (canMerge) {
          unawaited(repo.upsertHighlight(previous));
        } else {
          _sessionFreehandIds.remove(savedId);
          unawaited(repo.deleteHighlight(savedId));
        }
      },
    );
  }

  // ── Freehand / Smart Auto-Snap Highlighter Handlers ────────────────────────

  ({int pageNumber, Rect pageRect})? _findPageAt(Offset docPoint) {
    final layouts = _pdfController.layout.pageLayouts;
    for (int i = 0; i < layouts.length; i++) {
      if (layouts[i].contains(docPoint)) {
        return (pageNumber: i + 1, pageRect: layouts[i]);
      }
    }
    return null;
  }

  Future<void> _ensurePageLinesCached(int pageNumber) async {
    final cached = _pageLinesCache[pageNumber];
    if (cached != null) {
      _cachedLinesPageNumber = pageNumber;
      _cachedPageLines = cached.lines;
      _cachedWordsPerLine = cached.wordsPerLine;
      _cachedPageText = cached.text;
      _cachedCharRects = cached.charRects;
      return;
    }
    if (_lineCacheJob != null && _cachedLinesPageNumber == pageNumber) {
      return _lineCacheJob;
    }
    _cachedLinesPageNumber = pageNumber;
    _cachedPageLines = const [];
    _cachedWordsPerLine = const [];
    _cachedPageText = null;
    _cachedCharRects = const [];

    final job = () async {
      final doc = _pdfController.document;
      if (pageNumber < 1 || pageNumber > doc.pages.length) return;
      final page = doc.pages[pageNumber - 1];
      final detected = await PdfLineDetector.detectLinesForPage(page);

      // Only cache non-empty detections so retries can always succeed
      if (detected.lines.isNotEmpty) {
        _pageLinesCache[pageNumber] = detected;
        while (_pageLinesCache.length > 3) {
          _pageLinesCache.remove(_pageLinesCache.keys.first);
        }
      }

      if (_cachedLinesPageNumber == pageNumber) {
        _cachedPageLines = detected.lines;
        _cachedWordsPerLine = detected.wordsPerLine;
        _cachedPageText = detected.text;
        _cachedCharRects = detected.charRects;
      }
    }();

    _lineCacheJob = job;
    await job;
    if (mounted) setState(() {});
  }

  List<Rect> _computeLiveReadingOrderLines(
    Offset startDoc,
    Offset endDoc,
    Rect pageRect,
  ) {
    final startNorm = Offset(
      ((startDoc.dx - pageRect.left) / pageRect.width).clamp(0.0, 1.0),
      ((startDoc.dy - pageRect.top) / pageRect.height).clamp(0.0, 1.0),
    );
    final endNorm = Offset(
      ((endDoc.dx - pageRect.left) / pageRect.width).clamp(0.0, 1.0),
      ((endDoc.dy - pageRect.top) / pageRect.height).clamp(0.0, 1.0),
    );

    final lines = _cachedPageLines;
    if (lines.isEmpty) {
      // Guaranteed responsive fallback for scanned pages whose image is still
      // loading or has extremely unusual contrast: single sleek horizontal band
      // along the drag path (NEVER a giant desktop marquee box!).
      final dx = (endNorm.dx - startNorm.dx).abs();
      if (dx < 0.04) return const [];
      const bandH = 0.028;
      final cy = startNorm.dy.clamp(0.02, 0.98);
      return [
        Rect.fromLTRB(
          startNorm.dx < endNorm.dx ? startNorm.dx : endNorm.dx,
          (cy - bandH * 0.5).clamp(0.0, 1.0),
          startNorm.dx > endNorm.dx ? startNorm.dx : endNorm.dx,
          (cy + bandH * 0.5).clamp(0.0, 1.0),
        ),
      ];
    }

    // Find which cached line bands intersect the vertical span [startNorm.dy..endNorm.dy]
    final topY = startNorm.dy <= endNorm.dy ? startNorm.dy : endNorm.dy;
    final botY = startNorm.dy <= endNorm.dy ? endNorm.dy : startNorm.dy;

    final hitIndices = <int>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.bottom >= topY - 0.008 && line.top <= botY + 0.008) {
        hitIndices.add(i);
      }
    }
    if (hitIndices.isEmpty) return const [];

    final hitLines = hitIndices.map((i) => lines[i]).toList();
    final hitWords = hitIndices
        .map(
          (i) => i < _cachedWordsPerLine.length
              ? _cachedWordsPerLine[i]
              : const <Rect>[],
        )
        .toList();

    final minLeft = hitLines.map((e) => e.left).reduce((a, b) => a < b ? a : b);
    final maxRight = hitLines
        .map((e) => e.right)
        .reduce((a, b) => a > b ? a : b);

    return SmartHighlightSnapper.applyReadingOrderMultiLine(
      lines: hitLines,
      wordsPerLine: hitWords,
      startNorm: startNorm,
      endNorm: endNorm,
      isRtl: _readingDirection == BookReadingDirection.rtl,
      lineMarginLeft: minLeft,
      lineMarginRight: maxRight,
    );
  }

  void _onFreehandStart(Offset localPosition, Size viewerSize) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final docPoint = _pdfController.globalToDocument(
      box.localToGlobal(localPosition),
    );
    if (docPoint == null) return;

    final hit = _findPageAt(docPoint);
    if (hit == null) return;

    setState(() {
      _activeStrokePageNumber = hit.pageNumber;
      _activeStrokePageRect = hit.pageRect;
      _activeStrokeGlobal
        ..clear()
        ..add(docPoint);
      _livePreviewNormRects = const [];
    });

    if (!_isFreehandChecked) {
      unawaited(_ensurePageLinesCached(hit.pageNumber));
    }
  }

  void _onFreehandUpdate(Offset localPosition) {
    final pageRect = _activeStrokePageRect;
    if (pageRect == null) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final docPoint = _pdfController.globalToDocument(
      box.localToGlobal(localPosition),
    );
    if (docPoint == null) return;

    if (_activeStrokeGlobal.isNotEmpty &&
        (docPoint - _activeStrokeGlobal.last).distance < 2.0) {
      return;
    }

    if (_isFreehandChecked) {
      setState(() {
        _activeStrokeGlobal.add(docPoint);
      });
    } else {
      _activeStrokeGlobal.add(docPoint);
      final preview = _computeLiveReadingOrderLines(
        _activeStrokeGlobal.first,
        docPoint,
        pageRect,
      );
      setState(() {
        _livePreviewNormRects = preview;
      });
    }
  }

  Future<void> _onFreehandEnd() async {
    final pageNumber = _activeStrokePageNumber;
    final pageRect = _activeStrokePageRect;
    if (pageNumber == null ||
        pageRect == null ||
        _activeStrokeGlobal.length < 2) {
      setState(() {
        _activeStrokeGlobal.clear();
        _activeStrokePageNumber = null;
        _activeStrokePageRect = null;
      });
      return;
    }

    final s = AppStrings.of(context);

    if (_isFreehandChecked) {
      // Save exact hand-drawn freehand stroke
      final points = _activeStrokeGlobal
          .map(
            (pt) => {
              'x': ((pt.dx - pageRect.left) / pageRect.width).clamp(0.0, 1.0),
              'y': ((pt.dy - pageRect.top) / pageRect.height).clamp(0.0, 1.0),
            },
          )
          .toList();

      final payload = jsonEncode({'w': 0.032, 'p': points});

      final id = await ref
          .read(libraryRepositoryProvider)
          .addHighlight(
            bookId: widget.bookId,
            pageNumber: pageNumber,
            selectedText: s.freehandLabel,
            colorHex: _freehandColorHex,
            highlightType: 'freehand',
            strokesJson: payload,
            isOrganic: false,
          );
      _sessionFreehandIds.add(id);
    } else {
      // Save the EXACT live reading-order line strips the user just saw (WYSIWYG)!
      await _ensurePageLinesCached(pageNumber);
      final startPt = _activeStrokeGlobal.first;
      final endPt = _activeStrokeGlobal.last;
      final dx = (endPt.dx - startPt.dx).abs() / pageRect.width;
      final dy = (endPt.dy - startPt.dy).abs() / pageRect.height;

      if (dx >= 0.025 || dy >= 0.025) {
        final lineRects = _livePreviewNormRects.isNotEmpty
            ? _livePreviewNormRects
            : _computeLiveReadingOrderLines(startPt, endPt, pageRect);

        if (lineRects.isNotEmpty) {
          // Try extracting readable text snippet if text layer is cached
          String label = s.autoSnapHighlightLabel;
          if (_cachedPageText != null &&
              _cachedCharRects.isNotEmpty &&
              pageRect.width > 0 &&
              pageRect.height > 0) {
            final pdfPage = _pdfController.document.pages[pageNumber - 1];
            final buf = StringBuffer();
            for (
              int i = 0;
              i < _cachedCharRects.length && i < _cachedPageText!.length;
              i++
            ) {
              final cr = _cachedCharRects[i];
              final cx = (cr.left + cr.right) * 0.5 / pdfPage.width;
              final cy = 1.0 - ((cr.top + cr.bottom) * 0.5 / pdfPage.height);
              final inside = lineRects.any(
                (r) =>
                    cx >= r.left - 0.005 &&
                    cx <= r.right + 0.005 &&
                    cy >= r.top - 0.006 &&
                    cy <= r.bottom + 0.006,
              );
              if (inside) buf.write(_cachedPageText![i]);
            }
            final extracted = buf.toString().trim();
            if (extracted.isNotEmpty) label = extracted;
          }

          final alreadyExists = _bookHighlights.any((h) {
            if (h.pageNumber != pageNumber || h.rectsJson == null) return false;
            final existing = HighlightGeometry.decodeToCanvasRects(
              h.rectsJson!,
              const Rect.fromLTWH(0, 0, 1, 1),
            );
            return HighlightGeometry.rectsSubstantiallyOverlap(
              existing,
              lineRects,
            );
          });

          if (!alreadyExists) {
            final repo = ref.read(libraryRepositoryProvider);
            final now = DateTime.now();
            final previous = _sessionFreehandIds.isEmpty
                ? null
                : _bookHighlights
                      .where((h) => h.id == _sessionFreehandIds.last)
                      .firstOrNull;
            final canMerge =
                previous != null &&
                HighlightMergeHelper.shouldMerge(
                  previous: previous,
                  pageNumber: pageNumber,
                  colorHex: _freehandColorHex,
                  highlightType: 'text',
                  newNormRects: lineRects,
                  now: now,
                );

            if (canMerge) {
              final merged = HighlightMergeHelper.merge(
                previous: previous,
                newNormRects: lineRects,
                newText: label,
              );
              await repo.updateHighlightContent(
                id: previous.id,
                selectedText: merged.selectedText,
                rectsJson: merged.rectsJson,
              );
            } else {
              final encoded = lineRects
                  .map(
                    (r) => {
                      'l': r.left,
                      't': r.top,
                      'r': r.right,
                      'b': r.bottom,
                      'n': 1.0,
                    },
                  )
                  .toList();
              final id = await repo.addHighlight(
                bookId: widget.bookId,
                pageNumber: pageNumber,
                selectedText: label,
                colorHex: _freehandColorHex,
                highlightType: 'text',
                rectsJson: jsonEncode(encoded),
                isOrganic: ref.read(settingsProvider).organicHighlightsEnabled,
              );
              _sessionFreehandIds.add(id);
            }
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _activeStrokeGlobal.clear();
      _activeStrokePageNumber = null;
      _activeStrokePageRect = null;
      _livePreviewNormRects = const [];
    });
  }

  Future<void> _undoLastFreehand() async {
    if (_eraserMode && _eraserUndoBatches.isNotEmpty) {
      final batch = _eraserUndoBatches.removeLast();
      final repo = ref.read(libraryRepositoryProvider);
      for (final h in batch) {
        await repo.upsertHighlight(h);
      }
      return;
    }
    if (_sessionFreehandIds.isEmpty) return;
    final lastId = _sessionFreehandIds.removeLast();
    await ref.read(libraryRepositoryProvider).deleteHighlight(lastId);
  }

  // ── Eraser Tool (Freehand + Word-by-Word Auto Highlights) ──────────────────

  void _onEraserStart(Offset localPosition) {
    _currentDragOriginals.clear();
    _eraserWorkingMap.clear();
    _eraserDeletedIds.clear();
    setState(() => _eraserCursorLocal = localPosition);
    _applyEraserAt(localPosition);
  }

  void _onEraserUpdate(Offset localPosition) {
    setState(() => _eraserCursorLocal = localPosition);
    _applyEraserAt(localPosition);
  }

  void _applyEraserAt(Offset localPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final docPoint = _pdfController.globalToDocument(
      box.localToGlobal(localPosition),
    );
    if (docPoint == null) return;
    final hit = _findPageAt(docPoint);
    if (hit == null || hit.pageRect.width <= 0 || hit.pageRect.height <= 0) {
      return;
    }

    // Pre-warm word cache so auto-highlight erasing snaps word-by-word
    unawaited(_ensurePageLinesCached(hit.pageNumber));

    final normCenter = Offset(
      ((docPoint.dx - hit.pageRect.left) / hit.pageRect.width).clamp(0.0, 1.0),
      ((docPoint.dy - hit.pageRect.top) / hit.pageRect.height).clamp(0.0, 1.0),
    );
    const eraserRadius = 0.022;
    final cached = _pageLinesCache[hit.pageNumber];
    final pageLines = cached?.lines ?? const <Rect>[];
    final wordsPerLine = cached?.wordsPerLine ?? const <List<Rect>>[];

    bool anyChanged = false;
    for (final orig in _bookHighlights) {
      if (orig.pageNumber != hit.pageNumber) continue;
      if (_eraserDeletedIds.contains(orig.id)) continue;
      final current = _eraserWorkingMap[orig.id] ?? orig;

      if (current.highlightType == 'freehand' && current.strokesJson != null) {
        final res = HighlightEraser.eraseFreehandAtPoint(
          strokesJson: current.strokesJson!,
          normCenter: normCenter,
          radius: eraserRadius,
        );
        if (res.changed) {
          _currentDragOriginals.putIfAbsent(orig.id, () => orig);
          anyChanged = true;
          if (res.strokesJson == null) {
            _eraserDeletedIds.add(orig.id);
            _eraserWorkingMap.remove(orig.id);
          } else {
            _eraserWorkingMap[orig.id] = current.copyWith(
              strokesJson: Value(res.strokesJson),
            );
          }
        }
      } else if (current.rectsJson != null) {
        final res = HighlightEraser.eraseAutoRectsWordByWord(
          rectsJson: current.rectsJson!,
          normCenter: normCenter,
          radius: eraserRadius,
          pageLines: pageLines,
          wordsPerLine: wordsPerLine,
        );
        if (res.changed) {
          _currentDragOriginals.putIfAbsent(orig.id, () => orig);
          anyChanged = true;
          if (res.rectsJson == null) {
            _eraserDeletedIds.add(orig.id);
            _eraserWorkingMap.remove(orig.id);
          } else {
            final extracted = _extractTextForRects(
              hit.pageNumber,
              res.remainingRects,
            );
            _eraserWorkingMap[orig.id] = current.copyWith(
              rectsJson: Value(res.rectsJson),
              selectedText: extracted.isNotEmpty
                  ? extracted
                  : current.selectedText,
            );
          }
        }
      }
    }

    if (anyChanged && mounted) {
      setState(() {});
    }
  }

  Future<void> _onEraserEnd() async {
    final originals = _currentDragOriginals.values.toList(growable: false);
    final deletedIds = _eraserDeletedIds.toList(growable: false);
    final updatedList = _eraserWorkingMap.values.toList(growable: false);

    _currentDragOriginals.clear();
    _eraserDeletedIds.clear();
    _eraserWorkingMap.clear();
    if (mounted) {
      setState(() => _eraserCursorLocal = null);
    }

    if (originals.isEmpty) return;
    _eraserUndoBatches.add(originals);

    final repo = ref.read(libraryRepositoryProvider);
    for (final id in deletedIds) {
      await repo.deleteHighlight(id);
    }
    for (final h in updatedList) {
      await repo.updateHighlightGeometry(
        id: h.id,
        selectedText: h.selectedText,
        rectsJson: h.rectsJson,
        strokesJson: h.strokesJson,
      );
    }
  }

  /// Paints BOTH text highlights (gap-free merged lines + optional organic edge)
  /// and freehand highlighter strokes unfiltered on top of the PDF page.
  void _paintHighlights(Canvas canvas, Rect pageRect, PdfPage page) {
    final settings = ref.read(settingsProvider);
    final matches = _bookHighlights.where(
      (h) =>
          h.pageNumber == page.pageNumber && !_eraserDeletedIds.contains(h.id),
    );
    for (final rawH in matches) {
      final h = _eraserWorkingMap[rawH.id] ?? rawH;
      final baseColor = AppColors.fromHex(h.colorHex);
      if (h.highlightType == 'freehand' && h.strokesJson != null) {
        final path = HighlightGeometry.decodeStrokePath(
          h.strokesJson!,
          pageRect,
        );
        final strokeW = HighlightGeometry.decodeStrokeWidth(
          h.strokesJson!,
          pageRect,
        );
        final paint = Paint()
          ..color = baseColor.withValues(alpha: 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, paint);
      } else if (h.rectsJson != null) {
        final rects = HighlightGeometry.decodeToCanvasRects(
          h.rectsJson!,
          pageRect,
        );
        final useOrganic = h.isOrganic || settings.organicHighlightsEnabled;
        // Draw ALL lines of a single highlight inside ONE unified Path (nonZero)
        // so overlapping edges NEVER compound into darker double-layer seams!
        final combinedPath = Path();
        for (int i = 0; i < rects.length; i++) {
          final rect = rects[i];
          if (useOrganic) {
            combinedPath.addPath(
              HighlightGeometry.buildOrganicHighlightPath(
                rect,
                seed: h.id * 7919 + i * 104729,
              ),
              Offset.zero,
            );
          } else {
            combinedPath.addRRect(
              RRect.fromRectAndRadius(rect, const Radius.circular(3)),
            );
          }
        }
        canvas.drawPath(
          combinedPath..fillType = PathFillType.nonZero,
          Paint()
            ..color = baseColor.withValues(alpha: 0.36)
            ..style = PaintingStyle.fill,
        );
      }
    }

    // Unified professional temporary selection (calm translucent ink blue + subtle endpoint dots)
    if (_tempSelPageNumber == page.pageNumber && _tempSelNormRects.isNotEmpty) {
      final selPath = Path();
      final canvasRects = <Rect>[];
      for (final nr in _tempSelNormRects) {
        final r = Rect.fromLTRB(
          pageRect.left + nr.left * pageRect.width,
          pageRect.top + nr.top * pageRect.height,
          pageRect.left + nr.right * pageRect.width,
          pageRect.top + nr.bottom * pageRect.height,
        );
        canvasRects.add(r);
        selPath.addRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)));
      }
      canvas.drawPath(
        selPath..fillType = PathFillType.nonZero,
        Paint()
          ..color = AppColors.inkBlue.withValues(alpha: 0.24)
          ..style = PaintingStyle.fill,
      );

      // Subtle start/end vertical handles matching reading direction
      final isRtl = _readingDirection == BookReadingDirection.rtl;
      final firstR = canvasRects.first;
      final lastR = canvasRects.last;
      final handlePaint = Paint()..color = AppColors.inkBlue;
      final startX = isRtl ? firstR.right : firstR.left;
      final endX = isRtl ? lastR.left : lastR.right;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(startX - 1.2, firstR.top, startX + 1.2, firstR.bottom),
          const Radius.circular(1.2),
        ),
        handlePaint,
      );
      canvas.drawCircle(Offset(startX, firstR.top), 3.6, handlePaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(endX - 1.2, lastR.top, endX + 1.2, lastR.bottom),
          const Radius.circular(1.2),
        ),
        handlePaint,
      );
      canvas.drawCircle(Offset(endX, lastR.bottom), 3.6, handlePaint);
    }

    // Live preview (freehand stroke OR crisp straight auto-snap / quick double-tap band)
    if (_activeStrokePageNumber == page.pageNumber &&
        (_activeStrokeGlobal.length > 1 ||
            (_quickHighlightActive && _livePreviewNormRects.isNotEmpty))) {
      final docRect = _activeStrokePageRect;
      if (docRect != null && docRect.width > 0 && docRect.height > 0) {
        if (_isFreehandChecked && !_quickHighlightActive) {
          final path = Path();
          for (int i = 0; i < _activeStrokeGlobal.length; i++) {
            final pt = _activeStrokeGlobal[i];
            final x =
                pageRect.left +
                ((pt.dx - docRect.left) / docRect.width) * pageRect.width;
            final y =
                pageRect.top +
                ((pt.dy - docRect.top) / docRect.height) * pageRect.height;
            if (i == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          final paint = Paint()
            ..color = AppColors.fromHex(_freehandColorHex)
                .withValues(alpha: 0.38)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (0.032 * pageRect.width).clamp(8.0, 44.0)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
          canvas.drawPath(path, paint);
        } else {
          // Live WYSIWYG reading-order LINE strips inside ONE unified Path (zero seams!)
          final useOrganic = settings.organicHighlightsEnabled;
          final livePath = Path();
          for (int i = 0; i < _livePreviewNormRects.length; i++) {
            final nr = _livePreviewNormRects[i];
            final r = Rect.fromLTRB(
              pageRect.left + nr.left * pageRect.width,
              pageRect.top + nr.top * pageRect.height,
              pageRect.left + nr.right * pageRect.width,
              pageRect.top + nr.bottom * pageRect.height,
            );
            if (useOrganic) {
              livePath.addPath(
                HighlightGeometry.buildOrganicHighlightPath(r, seed: 404 + i),
                Offset.zero,
              );
            } else {
              livePath.addRRect(
                RRect.fromRectAndRadius(r, const Radius.circular(3)),
              );
            }
          }
          canvas.drawPath(
            livePath..fillType = PathFillType.nonZero,
            Paint()
              ..color = AppColors.fromHex(_freehandColorHex)
                  .withValues(alpha: 0.34)
              ..style = PaintingStyle.fill,
          );
        }
      }
    }
  }

  void _openBookNavigationSheet({int initialTab = 0}) {
    showAnchoredPopover<void>(
      context: context,
      anchorContext: _navButtonKey.currentContext,
      minWidth: 300,
      maxWidth: 368,
      builder: (_) => BookNavigationSheet(
        bookId: widget.bookId,
        outline: _outline ?? const [],
        totalPages: _totalPages,
        initialTabIndex: initialTab,
        onJumpToPage: (page) {
          _pdfController.goToPage(pageNumber: page);
        },
        onJumpToDest: (dest) {
          _pdfController.goToDest(dest);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final bookAsync = ref.watch(bookByIdProvider(widget.bookId));

    return bookAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(body: Center(child: Text('$err'))),
      data: (book) {
        if (book == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(s.fileMissingTitle)),
          );
        }

        _initFromBook(book);
        final file = File(book.filePath);
        if (!file.existsSync()) {
          return Scaffold(
            appBar: AppBar(title: Text(book.title)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 48,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(s.fileMissingTitle, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      s.fileMissingBody,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final isDarkReader = _lightingMode == ReadingLightingMode.dark;
        final chromeBg = isDarkReader
            ? AppColors.darkSurface.withValues(alpha: 0.94)
            : _lightingMode == ReadingLightingMode.sepia
            ? AppColors.sepiaSurface.withValues(alpha: 0.95)
            : AppColors.paperSurface.withValues(alpha: 0.95);
        final chromeFg = isDarkReader
            ? AppColors.darkText
            : _lightingMode == ReadingLightingMode.sepia
            ? AppColors.sepiaText
            : AppColors.paperText;

        final progressRatio = _totalPages > 0
            ? (_currentPage / _totalPages).clamp(0.0, 1.0)
            : 0.0;
        final progressPercent = (progressRatio * 100).round();

        // Subtle zoom crop scale for margin removal
        final cropScale = _marginCropPercent > 0
            ? (1.0 / (1.0 - _marginCropPercent))
            : 1.0;

        final usePdfPaperTurn =
            _scrollMode == BookScrollMode.horizontal &&
            settings.paperPageTurnEnabled;
        if (usePdfPaperTurn && _paperPageController == null) {
          _paperPageController = PageController(
            initialPage: (_currentPage - 1).clamp(0, 999999),
          );
        }

        final pdfWidget = usePdfPaperTurn
            ? PdfDocumentViewBuilder.file(
                book.filePath,
                builder: (context, document) {
                  if (document == null) {
                    return ColoredBox(
                      color: _readerBackdropColor(),
                      child: const Center(child: CircularProgressIndicator()),
                    );
                  }
                  final total = document.pages.length;
                  if (_totalPages != total) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _totalPages = total);
                    });
                  }
                  final controller = _paperPageController!;
                  final isRtl = _readingDirection == BookReadingDirection.rtl;
                  final cf = _pageColorFilter();
                  return PageView.builder(
                    controller: controller,
                    reverse: isRtl,
                    itemCount: total,
                    onPageChanged: (idx) {
                      final pageNum = idx + 1;
                      _sessionVisitedPages.add(pageNum);
                      unawaited(HapticFeedback.selectionClick());
                      setState(() {
                        _currentPage = pageNum;
                        if (pageNum > _maxReachedPage) {
                          _maxReachedPage = pageNum;
                        }
                      });
                      _scheduleProgressSave(pageNum, total);
                    },
                    itemBuilder: (ctx, idx) {
                      Widget pageView = PdfPageView(
                        document: document,
                        pageNumber: idx + 1,
                        alignment: Alignment.center,
                      );
                      if (cf != null) {
                        pageView = ColorFiltered(
                          colorFilter: cf,
                          child: pageView,
                        );
                      }
                      return PaperPageTurnItem(
                        controller: controller,
                        index: idx,
                        isRtl: isRtl,
                        enabled: true,
                        child: ColoredBox(
                          color: _readerBackdropColor(),
                          child: Center(child: pageView),
                        ),
                      );
                    },
                  );
                },
              )
            : PdfViewer.file(
                book.filePath,
                key: ValueKey(book.filePath),
                controller: _pdfController,
                initialPageNumber: _initialPage,
                params: PdfViewerParams(
                  backgroundColor: _readerBackdropColor(),
                  pageImageColorFilter: _pageColorFilter(),
                  layoutStrategy: _layoutStrategy(),
                  panEnabled: !_quickHighlightActive,
                  scaleEnabled: !_quickHighlightActive,
                  // Disable pdfrx's ugly fragmented raw text selection in favor of
                  // our unified watermark-safe temporary selection engine!
                  textSelectionParams: const PdfTextSelectionParams(
                    enabled: false,
                  ),
                  pagePaintCallbacks: [
                    _textSearcher.pageTextMatchPaintCallback,
                    _paintHighlights,
                  ],
                  onPageChanged: (pageNumber) {
                    if (pageNumber == null) return;
                    if (pageNumber != _currentPage) {
                      setState(() {
                        _currentPage = pageNumber;
                        if (pageNumber > _maxReachedPage) {
                          _maxReachedPage = pageNumber;
                        }
                      });
                      if (_freehandMode && !_isFreehandChecked) {
                        unawaited(_ensurePageLinesCached(pageNumber));
                      }
                    }
                    _scheduleProgressSave(pageNumber, _totalPages);
                  },
                  onViewerReady: (document, controller) async {
                    if (mounted) {
                      setState(() => _totalPages = document.pages.length);
                    }
                    try {
                      final outline = await document.loadOutline();
                      if (mounted) {
                        setState(() => _outline = outline);
                      }
                    } catch (_) {}
                    _scheduleProgressSave(_currentPage, document.pages.length);
                  },
                ),
              );

        return PopScope(
          canPop: _allowPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _handleExitRequest();
            }
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (_tempSelNormRects.isNotEmpty) {
                  _clearTempSelection();
                } else if (!_barsVisible) {
                  _setBarsVisible(true);
                }
              },
            },
            child: Focus(
              focusNode: _readerFocusNode,
              autofocus: true,
              child: Scaffold(
                backgroundColor: _readerBackdropColor(),
                body: Stack(
                  children: [
                    // PDF Viewer with non-competing quick-tap & long-press temporary selection
                    Positioned.fill(
                      child: ClipRect(
                        child: Transform.scale(
                          scale: cropScale,
                          child: Listener(
                            behavior: HitTestBehavior.translucent,
                            onPointerDown: (e) {
                              if (!_freehandMode &&
                                  _doubleTapTracker.isDoubleTapDown(
                                    e.position,
                                    DateTime.now(),
                                  )) {
                                _singleTapTimer?.cancel();
                                _pointerDownPos = null;
                                _pointerDownTime = null;
                                _startQuickHighlight(e.position);
                                return;
                              }
                              _pointerDownPos = e.position;
                              _pointerDownTime = DateTime.now();
                            },
                            onPointerMove: (e) {
                              if (_quickHighlightActive) {
                                _updateQuickHighlight(e.position);
                              }
                            },
                            onPointerCancel: (_) {
                              if (_quickHighlightActive) {
                                setState(() {
                                  _quickHighlightActive = false;
                                  _activeStrokeGlobal.clear();
                                  _activeStrokePageNumber = null;
                                  _activeStrokePageRect = null;
                                  _livePreviewNormRects = const [];
                                });
                              }
                            },
                            onPointerUp: (e) {
                              if (_quickHighlightActive) {
                                unawaited(_endQuickHighlight());
                                return;
                              }
                              final down = _pointerDownPos;
                              final t = _pointerDownTime;
                              _pointerDownPos = null;
                              _pointerDownTime = null;
                              if (down == null || t == null) return;
                              if (_freehandMode) return;
                              final now = DateTime.now();
                              final dist = (e.position - down).distance;
                              final elapsed = now.difference(t).inMilliseconds;
                              if (dist < 10 && elapsed < 260) {
                                _doubleTapTracker.recordFirstTap(
                                  e.position,
                                  now,
                                );
                                _singleTapTimer?.cancel();
                                final tapPos = e.position;
                                _singleTapTimer = Timer(
                                  const Duration(milliseconds: 240),
                                  () {
                                    if (!mounted || _quickHighlightActive) {
                                      return;
                                    }
                                    if (_tempSelNormRects.isNotEmpty) {
                                      _clearTempSelection();
                                    } else {
                                      // Normal reading mode: check direct tap on highlight first
                                      final docPoint = _pdfController.isReady
                                          ? _pdfController.globalToDocument(
                                              tapPos,
                                            )
                                          : null;
                                      final hitPage = docPoint != null
                                          ? _findPageAt(docPoint)
                                          : null;
                                      if (hitPage != null &&
                                          hitPage.pageRect.width > 0 &&
                                          hitPage.pageRect.height > 0) {
                                        final normPt = Offset(
                                          ((docPoint!.dx -
                                                      hitPage.pageRect.left) /
                                                  hitPage.pageRect.width)
                                              .clamp(0.0, 1.0),
                                          ((docPoint.dy -
                                                      hitPage.pageRect.top) /
                                                  hitPage.pageRect.height)
                                              .clamp(0.0, 1.0),
                                        );
                                        final pageHighlights = _bookHighlights
                                            .where(
                                              (h) =>
                                                  h.pageNumber ==
                                                  hitPage.pageNumber,
                                            )
                                            .toList(growable: false);
                                        final hitHl =
                                            HighlightEraser.findHitHighlight(
                                              normPoint: normPt,
                                              pageHighlights: pageHighlights,
                                            );
                                        if (hitHl != null) {
                                          unawaited(
                                            showHighlightActionPopover(
                                              context: context,
                                              ref: ref,
                                              highlight: hitHl,
                                              tapGlobalPos: tapPos,
                                              book: book,
                                            ),
                                          );
                                          return;
                                        }
                                      }
                                      _setBarsVisible(!_barsVisible);
                                    }
                                  },
                                );
                              }
                            },
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onLongPressStart: (d) =>
                                  _onTempSelectStart(d.globalPosition),
                              onLongPressMoveUpdate: (d) =>
                                  _onTempSelectUpdate(d.globalPosition),
                              child: pdfWidget,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Pen overlay: smooth clamped wheel scrolling + instant Scroll/Pen toggle!
                    if (_freehandMode && !_penScrollPaused)
                      Positioned.fill(
                        child: Listener(
                          onPointerSignal: (event) {
                            if (event is PointerScrollEvent &&
                                _pdfController.isReady) {
                              final viewSize = _pdfController.viewSize;
                              final docSize = _pdfController.documentSize;
                              final zoom = _pdfController.currentZoom;
                              final scaledW = docSize.width * zoom;
                              final scaledH = docSize.height * zoom;
                              final next = _pdfController.value.clone();
                              final minTx = scaledW > viewSize.width
                                  ? viewSize.width - scaledW
                                  : 0.0;
                              final minTy = scaledH > viewSize.height
                                  ? viewSize.height - scaledH
                                  : 0.0;
                              final tx =
                                  (next.entry(0, 3) - event.scrollDelta.dx)
                                      .clamp(minTx, 0.0);
                              final ty =
                                  (next.entry(1, 3) - event.scrollDelta.dy)
                                      .clamp(minTy, 0.0);
                              next.setEntry(0, 3, tx);
                              next.setEntry(1, 3, ty);
                              _pdfController.goTo(next);
                            }
                          },
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final size = Size(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              );
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: (d) => _eraserMode
                                    ? _onEraserStart(d.localPosition)
                                    : _onFreehandStart(d.localPosition, size),
                                onPanUpdate: (d) => _eraserMode
                                    ? _onEraserUpdate(d.localPosition)
                                    : _onFreehandUpdate(d.localPosition),
                                onPanEnd: (_) => _eraserMode
                                    ? _onEraserEnd()
                                    : _onFreehandEnd(),
                                child: _eraserMode && _eraserCursorLocal != null
                                    ? Stack(
                                        children: [
                                          Positioned(
                                            left: _eraserCursorLocal!.dx - 18,
                                            top: _eraserCursorLocal!.dy - 18,
                                            child: IgnorePointer(
                                              child: Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Colors.redAccent
                                                      .withValues(alpha: 0.14),
                                                  border: Border.all(
                                                    color: Colors.redAccent
                                                        .withValues(
                                                          alpha: 0.65,
                                                        ),
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : const SizedBox.expand(),
                              );
                            },
                          ),
                        ),
                      ),

                    // Minimal circular reading progress ring on the top-left
                    if (settings.showTopProgressStrip &&
                        !_barsVisible &&
                        _totalPages > 0)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: IgnorePointer(
                          child: SafeArea(
                            bottom: false,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: chromeBg.withValues(alpha: 0.78),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: CircularProgressIndicator(
                                      value: progressRatio,
                                      strokeWidth: 2.4,
                                      backgroundColor: chromeFg.withValues(
                                        alpha: 0.14,
                                      ),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        theme.colorScheme.primary.withValues(
                                          alpha: 0.90,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$progressPercent%',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 9.0,
                                      fontWeight: FontWeight.w800,
                                      color: chromeFg.withValues(alpha: 0.88),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Subtle sleep timer countdown pill below circular progress ring
                    if (_sleepRemaining != null && !_barsVisible)
                      Positioned(
                        top: 52,
                        left: 10,
                        child: IgnorePointer(
                          child: SafeArea(
                            bottom: false,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: chromeBg.withValues(alpha: 0.80),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: chromeFg.withValues(alpha: 0.10),
                                ),
                              ),
                              child: Text(
                                ReaderColorFilter.formatCountdown(
                                  _sleepRemaining!,
                                ),
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Floating Unified Pen Tool Strip (Auto-Snap default + Scroll Toggle + Freehand Checkbox + Eraser + Color Wheel)
                    if (_freehandMode)
                      PositionedDirectional(
                        bottom: _barsVisible ? 92 : 16,
                        start: 10,
                        end: 10,
                        child: SafeArea(
                          top: false,
                          child: Center(
                            child: Material(
                              elevation: 6,
                              borderRadius: BorderRadius.circular(18),
                              color: chromeBg,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isSnappingHighlight)
                                      const Padding(
                                        padding: EdgeInsets.only(bottom: 6),
                                        child: LinearProgressIndicator(
                                          minHeight: 2,
                                        ),
                                      ),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      alignment: WrapAlignment.center,
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        // Scroll/Pen quick toggle so users keep pen open while scrolling!
                                        IconButton.filledTonal(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: _penScrollPaused
                                              ? (s.isArabic
                                                    ? 'وضع القلم'
                                                    : 'Pen')
                                              : (s.isArabic
                                                    ? 'تمرير'
                                                    : 'Scroll'),
                                          icon: Icon(
                                            _penScrollPaused
                                                ? Icons.pan_tool_rounded
                                                : Icons.brush_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () => setState(
                                            () => _penScrollPaused =
                                                !_penScrollPaused,
                                          ),
                                        ),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          onTap: () => setState(
                                            () => _isFreehandChecked =
                                                !_isFreehandChecked,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: Checkbox(
                                                    value: _isFreehandChecked,
                                                    materialTapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            5,
                                                          ),
                                                    ),
                                                    onChanged: (v) => setState(
                                                      () => _isFreehandChecked =
                                                          v ?? false,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  s.freehandHighlight,
                                                  style: theme
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color: chromeFg,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: s.eraser,
                                          visualDensity: VisualDensity.compact,
                                          style: _eraserMode
                                              ? IconButton.styleFrom(
                                                  backgroundColor: theme
                                                      .colorScheme
                                                      .errorContainer,
                                                  foregroundColor:
                                                      theme.colorScheme.error,
                                                )
                                              : null,
                                          icon: const Icon(
                                            Icons.auto_fix_normal_rounded,
                                            size: 19,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _eraserMode = !_eraserMode;
                                              _penScrollPaused = false;
                                              _eraserCursorLocal = null;
                                            });
                                            if (_eraserMode) {
                                              appSnack(
                                                context,
                                                s.eraserHint,
                                                duration: const Duration(
                                                  seconds: 2,
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                        IconButton(
                                          tooltip: s.undo,
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.undo_rounded,
                                            color:
                                                (_eraserMode
                                                    ? _eraserUndoBatches
                                                          .isNotEmpty
                                                    : _sessionFreehandIds
                                                          .isNotEmpty)
                                                ? chromeFg
                                                : chromeFg.withValues(
                                                    alpha: 0.3,
                                                  ),
                                          ),
                                          onPressed:
                                              (_eraserMode
                                                  ? _eraserUndoBatches
                                                        .isNotEmpty
                                                  : _sessionFreehandIds
                                                        .isNotEmpty)
                                              ? _undoLastFreehand
                                              : null,
                                        ),
                                        FilledButton.tonal(
                                          style: FilledButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                          ),
                                          onPressed: () => setState(() {
                                            _freehandMode = false;
                                            _penScrollPaused = false;
                                            _eraserMode = false;
                                            _eraserCursorLocal = null;
                                          }),
                                          child: Text(s.done),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (final swatch
                                            in AppColors.highlightColors)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                            ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              onTap: () {
                                                setState(
                                                  () => _freehandColorHex =
                                                      swatch.hex,
                                                );
                                                ref
                                                    .read(
                                                      settingsProvider.notifier,
                                                    )
                                                    .setLastHighlightColorHex(
                                                      swatch.hex,
                                                    );
                                              },
                                              child: Container(
                                                width: 28,
                                                height: 28,
                                                decoration: BoxDecoration(
                                                  color: swatch.color,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color:
                                                        _freehandColorHex
                                                                .toUpperCase() ==
                                                            swatch.hex
                                                                .toUpperCase()
                                                        ? chromeFg
                                                        : Colors.black
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                    width:
                                                        _freehandColorHex
                                                                .toUpperCase() ==
                                                            swatch.hex
                                                                .toUpperCase()
                                                        ? 2.4
                                                        : 1,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 6),
                                        Builder(
                                          builder: (wheelCtx) => InkWell(
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                            onTap: () async {
                                              final picked =
                                                  await ColorWheelDialog.show(
                                                    context,
                                                    AppColors.fromHex(
                                                      _freehandColorHex,
                                                    ),
                                                    anchorContext: wheelCtx,
                                                  );
                                              if (picked != null && mounted) {
                                                final hex = colorToHex(picked);
                                                setState(
                                                  () => _freehandColorHex = hex,
                                                );
                                                await ref
                                                    .read(
                                                      settingsProvider.notifier,
                                                    )
                                                    .setLastHighlightColorHex(
                                                      hex,
                                                    );
                                              }
                                            },
                                            child: Container(
                                              width: 30,
                                              height: 30,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: const SweepGradient(
                                                  colors: [
                                                    Color(0xFFFF595E),
                                                    Color(0xFFFFCA3A),
                                                    Color(0xFF8AC926),
                                                    Color(0xFF1982C4),
                                                    Color(0xFF6A4C93),
                                                    Color(0xFFFF595E),
                                                  ],
                                                ),
                                                border: Border.all(
                                                  color: chromeFg.withValues(
                                                    alpha: 0.3,
                                                  ),
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.colorize_rounded,
                                                size: 14,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Floating Action Bar for Unified Temporary Selection (works on ALL books!)
                    if (_tempSelNormRects.isNotEmpty && !_freehandMode)
                      PositionedDirectional(
                        bottom: _barsVisible ? 92 : 22,
                        start: 12,
                        end: 12,
                        child: SafeArea(
                          top: false,
                          child: Center(
                            child: Material(
                              elevation: 6,
                              borderRadius: BorderRadius.circular(18),
                              color: chromeBg,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final swatch
                                        in AppColors.highlightColors)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () =>
                                              _saveTempSelectionAsHighlight(
                                                swatch.hex,
                                              ),
                                          onLongPress: () =>
                                              _saveTempSelectionAsHighlight(
                                                swatch.hex,
                                                askNote: true,
                                              ),
                                          child: Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: swatch.color,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.black.withValues(
                                                  alpha: 0.15,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const SizedBox(width: 4),
                                    Builder(
                                      builder: (wheelCtx) => InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () async {
                                          final picked =
                                              await ColorWheelDialog.show(
                                                context,
                                                AppColors.fromHex(
                                                  _freehandColorHex,
                                                ),
                                                anchorContext: wheelCtx,
                                              );
                                          if (picked != null && mounted) {
                                            await _saveTempSelectionAsHighlight(
                                              colorToHex(picked),
                                            );
                                          }
                                        },
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: SweepGradient(
                                              colors: [
                                                Color(0xFFFF595E),
                                                Color(0xFFFFCA3A),
                                                Color(0xFF8AC926),
                                                Color(0xFF1982C4),
                                                Color(0xFF6A4C93),
                                                Color(0xFFFF595E),
                                              ],
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.colorize_rounded,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Container(
                                      width: 1,
                                      height: 22,
                                      color: chromeFg.withValues(alpha: 0.2),
                                    ),
                                    IconButton(
                                      tooltip: s.addHighlight,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.note_add_outlined,
                                        color: chromeFg,
                                        size: 19,
                                      ),
                                      onPressed: () =>
                                          _saveTempSelectionAsHighlight(
                                            _freehandColorHex,
                                            askNote: true,
                                          ),
                                    ),
                                    IconButton(
                                      tooltip: s.isArabic
                                          ? 'بطاقة اقتباس'
                                          : 'Quote card',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.format_quote_rounded,
                                        color: chromeFg,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        final normRects = List<Rect>.from(
                                          _tempSelNormRects,
                                        );
                                        final text = _tempSelText;
                                        final page = _tempSelPageNumber;
                                        _clearTempSelection();
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                QuoteCardStudioScreen(
                                                  quoteText: text,
                                                  bookTitle: book.title,
                                                  author: book.author,
                                                  pageNumber: page,
                                                  filePath: book.filePath,
                                                  coverPath: book.coverPath,
                                                  normRects: normRects,
                                                  highlightColorHex:
                                                      _freehandColorHex,
                                                ),
                                          ),
                                        );
                                      },
                                    ),
                                    if (_tempSelHasRealText)
                                      IconButton(
                                        tooltip: s.copyText,
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(
                                          Icons.copy_rounded,
                                          color: chromeFg,
                                          size: 18,
                                        ),
                                        onPressed: _copyTempSelection,
                                      ),
                                    IconButton(
                                      tooltip: s.close,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: chromeFg,
                                        size: 18,
                                      ),
                                      onPressed: _clearTempSelection,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Top bar
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 200),
                      top: _barsVisible ? 0 : -130,
                      left: 0,
                      right: 0,
                      child: Material(
                        color: chromeBg,
                        elevation: 0.5,
                        child: SafeArea(
                          bottom: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      Icons.arrow_back_rounded,
                                      color: chromeFg,
                                    ),
                                    onPressed: _handleExitRequest,
                                  ),
                                  Expanded(
                                    child: Text(
                                      book.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: chromeFg,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures:
                                                AppTheme.swashFeatures,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: s.freehandHighlight,
                                    icon: Icon(
                                      _freehandMode
                                          ? Icons.brush_rounded
                                          : Icons.brush_outlined,
                                      color: _freehandMode
                                          ? theme.colorScheme.primary
                                          : chromeFg,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _freehandMode = !_freehandMode;
                                        _penScrollPaused = false;
                                        if (_freehandMode) {
                                          // Pre-warm active page immediately so first drag is instant!
                                          unawaited(
                                            _ensurePageLinesCached(
                                              _currentPage,
                                            ),
                                          );
                                          appSnack(
                                            context,
                                            s.freehandHint,
                                            duration: const Duration(
                                              seconds: 2,
                                            ),
                                          );
                                        }
                                      });
                                    },
                                  ),
                                  IconButton(
                                    tooltip: s.searchInBook,
                                    icon: Icon(
                                      Icons.search_rounded,
                                      color: chromeFg,
                                    ),
                                    onPressed: () {
                                      setState(
                                        () => _showSearchBar = !_showSearchBar,
                                      );
                                      if (!_showSearchBar) {
                                        _textSearcher.resetTextSearch();
                                        _searchController.clear();
                                      }
                                    },
                                  ),
                                  IconButton(
                                    key: _navButtonKey,
                                    tooltip:
                                        '${s.tabHighlights} / ${s.tabBookmarks}',
                                    icon: Icon(
                                      Icons.bookmarks_outlined,
                                      color: chromeFg,
                                    ),
                                    onPressed: () =>
                                        _openBookNavigationSheet(initialTab: 0),
                                  ),
                                  GestureDetector(
                                    onLongPress: () =>
                                        _toggleBookmark(askNote: true),
                                    child: IconButton(
                                      icon: Icon(
                                        _isCurrentPageBookmarked
                                            ? Icons.bookmark_rounded
                                            : Icons.bookmark_border_rounded,
                                        color: _isCurrentPageBookmarked
                                            ? theme.colorScheme.primary
                                            : chromeFg,
                                      ),
                                      onPressed: () => _toggleBookmark(),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: s.readingSettings,
                                    icon: Icon(
                                      Icons.tune_rounded,
                                      color: chromeFg,
                                    ),
                                    onPressed: _showReadingSettingsSheet,
                                  ),
                                ],
                              ),
                              if (_showSearchBar)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    0,
                                    12,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _searchController,
                                          autofocus: true,
                                          style: TextStyle(color: chromeFg),
                                          decoration: InputDecoration(
                                            hintText: s.searchHintInBook,
                                            isDense: true,
                                          ),
                                          onSubmitted: (query) {
                                            if (query.trim().isNotEmpty) {
                                              _textSearcher.startTextSearch(
                                                query,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                      if (_textSearcher.hasMatches) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '${(_textSearcher.currentIndex ?? 0) + 1}/${_textSearcher.matches.length}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(color: chromeFg),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.keyboard_arrow_up,
                                            color: chromeFg,
                                          ),
                                          onPressed:
                                              _textSearcher.goToPrevMatch,
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.keyboard_arrow_down,
                                            color: chromeFg,
                                          ),
                                          onPressed:
                                              _textSearcher.goToNextMatch,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Bottom page scrubber bar
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 200),
                      bottom: _barsVisible ? 0 : -96,
                      left: 0,
                      right: 0,
                      child: Material(
                        color: chromeBg,
                        elevation: 0.5,
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  _totalPages > 0
                                      ? s.pageOf(_currentPage, _totalPages)
                                      : '$_currentPage',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: chromeFg,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '($progressPercent%)',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Slider(
                                    min: 1,
                                    max: _totalPages > 1
                                        ? _totalPages.toDouble()
                                        : 1,
                                    value: _currentPage
                                        .clamp(
                                          1,
                                          _totalPages > 1 ? _totalPages : 1,
                                        )
                                        .toDouble(),
                                    onChanged: _totalPages > 1
                                        ? (val) {
                                            final page = val.round();
                                            setState(() {
                                              _currentPage = page;
                                              if (page > _maxReachedPage) {
                                                _maxReachedPage = page;
                                              }
                                            });
                                          }
                                        : null,
                                    onChangeEnd: _totalPages > 1
                                        ? (val) {
                                            final page = val.round();
                                            if (_paperPageController != null &&
                                                _paperPageController!
                                                    .hasClients &&
                                                settings.paperPageTurnEnabled &&
                                                _scrollMode ==
                                                    BookScrollMode.horizontal) {
                                              _paperPageController!.jumpToPage(
                                                page - 1,
                                              );
                                            } else {
                                              _pdfController.goToPage(
                                                pageNumber: page,
                                              );
                                            }
                                          }
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

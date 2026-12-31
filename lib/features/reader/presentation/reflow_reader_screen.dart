import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart' hide BookFormat;
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/quotes/presentation/quote_card_studio_screen.dart';
import 'package:raff/features/reader/presentation/widgets/paper_page_turn.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart';
import 'package:raff/features/reader/reflow/parsers/book_format_registry.dart';
import 'package:raff/features/reader/services/reader_color_filter.dart';
import 'package:raff/features/stats/services/reading_stats_service.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Unified pure-Dart reader for EPUB, DOCX (read-only), TXT, Markdown & FB2.
/// Shares Raff's Paper/Sepia/Night themes, brightness/contrast, sleep timer,
/// bookmarks, highlights, in-book search, and Quote Card Studio.
class ReflowReaderScreen extends ConsumerStatefulWidget {
  const ReflowReaderScreen({
    super.key,
    required this.bookId,
    this.initialPageOverride,
  });

  final int bookId;
  final int? initialPageOverride;

  @override
  ConsumerState<ReflowReaderScreen> createState() => _ReflowReaderScreenState();
}

class _ReflowReaderScreenState extends ConsumerState<ReflowReaderScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _searchController = TextEditingController();

  ReflowDocument? _doc;
  bool _loading = true;
  String? _loadError;

  bool _barsVisible = false;
  bool _showSearch = false;
  String _searchQuery = '';
  int _currentChapter = 1; // 1-indexed
  bool _initialized = false;
  bool? _isRtlOverride;

  late ReadingLightingMode _lightingMode;
  double _brightness = 1.0;
  double _contrast = 1.0;
  double _fontSize = 18.0;
  double _lineHeight = 1.75;
  double _horizontalPadding = 22.0;

  List<Bookmark> _bookmarks = const [];
  List<Highlight> _highlights = const [];
  StreamSubscription<List<Bookmark>>? _bmSub;
  StreamSubscription<List<Highlight>>? _hlSub;

  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  bool _sleepWarningShown = false;
  final DateTime _sessionStartedAt = DateTime.now();
  final Set<int> _sessionVisitedChapters = {};
  late final SettingsNotifier _settingsNotifier;
  String? _cachedStatsJson;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)
        .catchError((_) {});
    final s = ref.read(settingsProvider);
    _settingsNotifier = ref.read(settingsProvider.notifier);
    _cachedStatsJson = s.readingStatsJson;
    _lightingMode = s.defaultLightingMode;
    _brightness = s.readerBrightness;
    _contrast = s.readerContrast;
    _fontSize = s.reflowFontSize;
    _lineHeight = s.reflowLineHeight;
    _horizontalPadding = s.reflowHorizontalPadding;
    if (s.keepScreenAwake) {
      WakelockPlus.enable().catchError((_) {});
    }

    final repo = ref.read(libraryRepositoryProvider);
    _bmSub = repo.watchBookmarksForBook(widget.bookId).listen((list) {
      if (mounted) setState(() => _bookmarks = list);
    });
    _hlSub = repo.watchHighlightsForBook(widget.bookId).listen((list) {
      if (mounted) setState(() => _highlights = list);
    });
  }

  @override
  void dispose() {
    final mins = DateTime.now().difference(_sessionStartedAt).inMinutes;
    final pages = _sessionVisitedChapters.length;
    if (mins > 0 || pages > 0) {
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
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
        .catchError((_) {});
    _sleepTimer?.cancel();
    _bmSub?.cancel();
    _hlSub?.cancel();
    _pageController.dispose();
    _searchController.dispose();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  Future<void> _loadBook(Book book) async {
    if (_initialized) return;
    _initialized = true;
    try {
      final fmt = BookFormat.fromKey(book.format);
      final file = File(book.filePath);
      if (!file.existsSync()) {
        throw const FileSystemException('File not found');
      }
      final doc = await BookFormatRegistry.loadReflowDocument(
        book.filePath,
        fmt,
        fallbackTitle: book.title,
      );
      if (!mounted) return;
      final total = doc.chapters.isEmpty ? 1 : doc.chapters.length;
      final target = (widget.initialPageOverride ?? book.lastPage).clamp(
        1,
        total,
      );
      setState(() {
        _doc = doc;
        _currentChapter = target;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(target - 1);
        }
      });
      unawaited(
        ref
            .read(libraryRepositoryProvider)
            .updateProgress(
              bookId: widget.bookId,
              lastPage: target,
              pageCount: total,
              maxReachedPage: target > book.maxReachedPage
                  ? target
                  : book.maxReachedPage,
            ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = '$e';
        _loading = false;
      });
    }
  }

  void _saveChapterProgress(int chapterOneBased) {
    final total = _doc?.chapters.length ?? 1;
    unawaited(
      ref
          .read(libraryRepositoryProvider)
          .updateProgress(
            bookId: widget.bookId,
            lastPage: chapterOneBased,
            pageCount: total,
            maxReachedPage: chapterOneBased,
          ),
    );
  }

  void _toggleBars() {
    setState(() => _barsVisible = !_barsVisible);
    SystemChrome.setEnabledSystemUIMode(
      _barsVisible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
    ).catchError((_) {});
  }

  Color _bgColor() => switch (_lightingMode) {
    ReadingLightingMode.light => AppColors.paperBg,
    ReadingLightingMode.sepia => AppColors.sepiaBg,
    ReadingLightingMode.dark => AppColors.darkBg,
  };

  Color _fgColor() => switch (_lightingMode) {
    ReadingLightingMode.light => AppColors.paperText,
    ReadingLightingMode.sepia => AppColors.sepiaText,
    ReadingLightingMode.dark => AppColors.darkText,
  };

  void _setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    if (minutes == null || minutes <= 0) {
      setState(() {
        _sleepRemaining = null;
        _sleepWarningShown = false;
      });
      return;
    }
    setState(() {
      _sleepRemaining = Duration(minutes: minutes);
      _sleepWarningShown = false;
    });
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final next =
          (_sleepRemaining ?? Duration.zero) - const Duration(seconds: 1);
      if (next.inSeconds <= 0) {
        t.cancel();
        setState(() => _sleepRemaining = null);
        Navigator.of(context).maybePop();
        return;
      }
      if (next.inSeconds <= 60 && !_sleepWarningShown) {
        _sleepWarningShown = true;
        appSnack(
          context,
          AppStrings.of(context).sleepTimerOneMinuteLeft,
          duration: const Duration(seconds: 4),
        );
      }
      setState(() => _sleepRemaining = next);
    });
  }

  void _showTocSheet() {
    final doc = _doc;
    if (doc == null) return;
    final s = AppStrings.of(context);
    showRaffBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetHeader(title: s.tableOfContents),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: doc.chapters.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  final ch = doc.chapters[i];
                  final active = i + 1 == _currentChapter;
                  return ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    selected: active,
                    leading: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: active
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                    ),
                    title: Text(
                      ch.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pageController.jumpToPage(i);
                      setState(() => _currentChapter = i + 1);
                      _saveChapterProgress(i + 1);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTypographySheet() {
    final s = AppStrings.of(context);
    String?
    expandedTool; // null | 'line' | 'margins' | 'bright' | 'contrast' | 'timer'

    showRaffBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final theme = Theme.of(ctx);
          final isRtl = _isRtlOverride ?? _doc?.isRtl ?? true;
          final paperTurnOn = ref.read(settingsProvider).paperPageTurnEnabled;

          Widget chip({
            required String id,
            required IconData icon,
            required String label,
            bool active = false,
            VoidCallback? onTapOverride,
          }) {
            final open = expandedTool == id;
            final hi = open || active;
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap:
                  onTapOverride ??
                  () {
                    HapticFeedback.selectionClick();
                    setSheetState(() => expandedTool = open ? null : id);
                  },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: hi
                      ? theme.colorScheme.primary.withValues(
                          alpha: open ? 0.18 : 0.10,
                        )
                      : theme.colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: open
                        ? theme.colorScheme.primary.withValues(alpha: 0.55)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 15,
                      color: hi
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: hi
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Row 1: Lighting
                  Row(
                    children: [
                      for (final m in ReadingLightingMode.values) ...[
                        if (m != ReadingLightingMode.light)
                          const SizedBox(width: 8),
                        Expanded(
                          child: SelectablePill(
                            label: switch (m) {
                              ReadingLightingMode.light => s.modeLight,
                              ReadingLightingMode.sepia => s.modeSepia,
                              ReadingLightingMode.dark => s.modeDark,
                            },
                            selected: _lightingMode == m,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _lightingMode = m);
                              setSheetState(() {});
                              ref
                                  .read(settingsProvider.notifier)
                                  .setDefaultLightingMode(m);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Row 2: Font Size slider (primary control for reflow books)
                  Row(
                    children: [
                      Icon(
                        Icons.text_fields_rounded,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      Expanded(
                        child: Slider(
                          min: 13,
                          max: 32,
                          value: _fontSize.clamp(13, 32),
                          onChanged: (v) {
                            setState(() => _fontSize = v);
                            setSheetState(() {});
                          },
                          onChangeEnd: (v) => ref
                              .read(settingsProvider.notifier)
                              .setReflowFontSize(v),
                        ),
                      ),
                      Text(
                        '${_fontSize.round()}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1),
                  ),

                  // Row 3: Compact progressive-disclosure chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      chip(
                        id: 'line',
                        icon: Icons.format_line_spacing_rounded,
                        label: s.isArabic ? 'تباعد' : 'Spacing',
                      ),
                      chip(
                        id: 'margins',
                        icon: Icons.horizontal_distribute_rounded,
                        label: s.isArabic ? 'هوامش' : 'Margins',
                      ),
                      chip(
                        id: 'bright',
                        icon: Icons.brightness_6_rounded,
                        label: s.brightness,
                        active: (_brightness - 1.0).abs() > 0.01,
                      ),
                      chip(
                        id: 'timer',
                        icon: Icons.bedtime_outlined,
                        label: _sleepRemaining != null
                            ? ReaderColorFilter.formatCountdown(
                                _sleepRemaining!,
                              )
                            : (s.isArabic ? 'مؤقت' : 'Timer'),
                        active: _sleepRemaining != null,
                      ),
                      chip(
                        id: 'dir',
                        icon: Icons.swap_horiz_rounded,
                        label: isRtl ? 'RTL' : 'LTR',
                        active: true,
                        onTapOverride: () {
                          HapticFeedback.selectionClick();
                          setState(() => _isRtlOverride = !isRtl);
                          setSheetState(() {});
                        },
                      ),
                      chip(
                        id: 'turn',
                        icon: Icons.auto_stories_outlined,
                        label: s.isArabic ? 'تقليب ورقي' : 'Page turn',
                        active: paperTurnOn,
                        onTapOverride: () async {
                          HapticFeedback.selectionClick();
                          await ref
                              .read(settingsProvider.notifier)
                              .setPaperPageTurnEnabled(!paperTurnOn);
                          setSheetState(() {});
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),

                  // Smoothly expanded single-tool panel
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: switch (expandedTool) {
                      'line' => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _sliderRow(
                          theme,
                          label: s.isArabic ? 'تباعد الأسطر' : 'Line height',
                          valueText: _lineHeight.toStringAsFixed(2),
                          min: 1.25,
                          max: 2.4,
                          value: _lineHeight,
                          onChanged: (v) {
                            setState(() => _lineHeight = v);
                            setSheetState(() {});
                          },
                          onChangeEnd: (v) => ref
                              .read(settingsProvider.notifier)
                              .setReflowLineHeight(v),
                        ),
                      ),
                      'margins' => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _sliderRow(
                          theme,
                          label: s.isArabic ? 'الهوامش الجانبية' : 'Margins',
                          valueText: '${_horizontalPadding.round()}',
                          min: 10,
                          max: 48,
                          value: _horizontalPadding,
                          onChanged: (v) {
                            setState(() => _horizontalPadding = v);
                            setSheetState(() {});
                          },
                          onChangeEnd: (v) => ref
                              .read(settingsProvider.notifier)
                              .setReflowHorizontalPadding(v),
                        ),
                      ),
                      'bright' => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _sliderRow(
                              theme,
                              label: s.brightness,
                              valueText: '${(_brightness * 100).round()}%',
                              min: 0.4,
                              max: 1.35,
                              value: _brightness,
                              onChanged: (v) {
                                setState(() => _brightness = v);
                                setSheetState(() {});
                              },
                              onChangeEnd: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setReaderBrightness(v),
                            ),
                            _sliderRow(
                              theme,
                              label: s.contrast,
                              valueText: '${(_contrast * 100).round()}%',
                              min: 0.65,
                              max: 1.5,
                              value: _contrast,
                              onChanged: (v) {
                                setState(() => _contrast = v);
                                setSheetState(() {});
                              },
                              onChangeEnd: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setReaderContrast(v),
                            ),
                          ],
                        ),
                      ),
                      'timer' => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            SelectablePill(
                              label: s.sleepTimerOff,
                              selected: _sleepRemaining == null,
                              onTap: () {
                                _setSleepTimer(null);
                                setSheetState(() {});
                              },
                            ),
                            for (final mins in const [15, 30, 45, 60])
                              SelectablePill(
                                label: s.timerMinutesShort(mins),
                                selected:
                                    _sleepRemaining != null &&
                                    _sleepRemaining!.inSeconds >
                                        (mins - 1) * 60 &&
                                    _sleepRemaining!.inSeconds <= mins * 60,
                                onTap: () {
                                  _setSleepTimer(mins);
                                  setSheetState(() {});
                                },
                              ),
                          ],
                        ),
                      ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sliderRow(
    ThemeData theme, {
    required String label,
    required String valueText,
    required double min,
    required double max,
    required double value,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const Spacer(),
            Text(
              valueText,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          min: min,
          max: max,
          value: value.clamp(min, max),
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }

  Widget _buildBlock(
    BuildContext context,
    ReflowBlock block,
    Book book,
    Color fg,
    bool isRtl,
  ) {
    final s = AppStrings.of(context);
    final dir = (block is HeadingBlock && block.isRtl != null)
        ? (block.isRtl! ? TextDirection.rtl : TextDirection.ltr)
        : (block is ParagraphBlock && block.isRtl != null)
        ? (block.isRtl! ? TextDirection.rtl : TextDirection.ltr)
        : (isRtl ? TextDirection.rtl : TextDirection.ltr);

    final baseStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: _fontSize,
      height: _lineHeight,
      color: fg,
    );

    switch (block) {
      case HeadingBlock():
        final scale = switch (block.level) {
          1 => 1.55,
          2 => 1.32,
          3 => 1.18,
          _ => 1.08,
        };
        return Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: SelectableText(
            block.text,
            textDirection: dir,
            style: baseStyle.copyWith(
              fontSize: _fontSize * scale,
              fontWeight: FontWeight.w800,
              fontFeatures: AppTheme.swashFeatures,
            ),
          ),
        );
      case ParagraphBlock():
        final fullText = block.plainText;
        final isHighlighted = _highlights.any(
          (h) => h.pageNumber == _currentChapter && h.selectedText == fullText,
        );
        return GestureDetector(
          onLongPress: () => _showParagraphActionSheet(book, fullText),
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: isHighlighted
                ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
                : EdgeInsets.zero,
            decoration: isHighlighted
                ? BoxDecoration(
                    color: AppColors.fromHex(
                      _highlights
                          .firstWhere(
                            (h) =>
                                h.pageNumber == _currentChapter &&
                                h.selectedText == fullText,
                          )
                          .colorHex,
                    ).withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: SelectableText.rich(
              TextSpan(
                children: [
                  for (final sp in block.spans)
                    TextSpan(
                      text: sp.text,
                      style: baseStyle.copyWith(
                        fontWeight: sp.bold ? FontWeight.w700 : FontWeight.w400,
                        fontStyle: sp.italic
                            ? FontStyle.italic
                            : FontStyle.normal,
                        decoration: sp.underline
                            ? TextDecoration.underline
                            : TextDecoration.none,
                        fontFamily: sp.code ? 'monospace' : AppTheme.fontFamily,
                        backgroundColor: sp.code
                            ? fg.withValues(alpha: 0.08)
                            : null,
                      ),
                    ),
                ],
              ),
              textDirection: dir,
            ),
          ),
        );
      case QuoteBlock():
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 3,
              ),
            ),
            color: fg.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(
            block.text,
            textDirection: dir,
            style: baseStyle.copyWith(
              fontStyle: FontStyle.italic,
              color: fg.withValues(alpha: 0.88),
            ),
          ),
        );
      case ListItemBlock():
        return Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 6, right: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            textDirection: dir,
            children: [
              Text('${block.marker} ', style: baseStyle),
              Expanded(
                child: SelectableText(
                  block.text,
                  textDirection: dir,
                  style: baseStyle,
                ),
              ),
            ],
          ),
        );
      case CodeBlock():
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(10),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              block.code,
              textDirection: TextDirection.ltr,
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: _fontSize * 0.85,
              ),
            ),
          ),
        );
      case TableBlock():
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: fg.withValues(alpha: 0.16)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 32,
              columns: [
                for (int c = 0; c < block.rows.first.length; c++)
                  DataColumn(
                    label: Text(
                      block.rows.first[c],
                      style: baseStyle.copyWith(
                        fontSize: _fontSize * 0.85,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
              rows: [
                for (int r = 1; r < block.rows.length; r++)
                  DataRow(
                    cells: [
                      for (int c = 0; c < block.rows.first.length; c++)
                        DataCell(
                          Text(
                            c < block.rows[r].length ? block.rows[r][c] : '',
                            style: baseStyle.copyWith(
                              fontSize: _fontSize * 0.82,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      case ImageBlock():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              block.bytes,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  Center(child: Text(s.fileMissingTitle, style: baseStyle)),
            ),
          ),
        );
      case DividerBlock():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Divider(color: fg.withValues(alpha: 0.18)),
        );
    }
  }

  Future<void> _showParagraphActionSheet(Book book, String text) async {
    final s = AppStrings.of(context);
    final repo = ref.read(libraryRepositoryProvider);
    final colorHex = ref.read(settingsProvider).lastHighlightColorHex;
    final choice = await showAnchoredPopover<String>(
      context: context,
      minWidth: 240,
      maxWidth: 300,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final sw in AppColors.highlightColors)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      unawaited(
                        repo.addHighlight(
                          bookId: book.id,
                          pageNumber: _currentChapter,
                          selectedText: text,
                          colorHex: sw.hex,
                        ),
                      );
                      unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setLastHighlightColorHex(sw.hex),
                      );
                      Navigator.pop(ctx, 'highlighted');
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: sw.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.15),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SoftActionButton(
              label: s.quoteCard,
              filled: true,
              expand: true,
              onPressed: () => Navigator.pop(ctx, 'quote'),
            ),
            const SizedBox(height: 6),
            SoftActionButton(
              label: s.copyText,
              tone: SoftButtonTone.secondary,
              expand: true,
              onPressed: () => Navigator.pop(ctx, 'copy'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'highlighted') {
      appSnack(context, s.highlightSaved, duration: const Duration(seconds: 2));
    } else if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      appSnack(context, s.textCopied, duration: const Duration(seconds: 2));
    } else if (choice == 'quote') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => QuoteCardStudioScreen(
            quoteText: text,
            bookTitle: book.title,
            author: book.author,
            pageNumber: _currentChapter,
            filePath: book.filePath,
            coverPath: book.coverPath,
            highlightColorHex: colorHex,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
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
        unawaited(_loadBook(book));

        if (_loading) {
          return Scaffold(
            backgroundColor: _bgColor(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (_loadError != null || _doc == null) {
          return Scaffold(
            appBar: AppBar(title: Text(book.title)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_loadError ?? s.fileMissingTitle),
              ),
            ),
          );
        }

        final doc = _doc!;
        final chapters = doc.chapters;
        final total = chapters.isEmpty ? 1 : chapters.length;
        final isRtl = _isRtlOverride ?? doc.isRtl;
        final fg = _fgColor();
        final bg = _bgColor();
        final isBookmarked = _bookmarks.any(
          (b) => b.pageNumber == _currentChapter,
        );
        final progress = (_currentChapter / total).clamp(0.0, 1.0);
        final colorFilter = ReaderColorFilter.buildColorFilter(
          mode: _lightingMode,
          brightness: _brightness,
          contrast: _contrast,
        );

        final paperTurnEnabled = ref
            .watch(settingsProvider)
            .paperPageTurnEnabled;
        Widget content = GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: _toggleBars,
          child: PageView.builder(
            controller: _pageController,
            reverse: isRtl,
            itemCount: chapters.isEmpty ? 1 : chapters.length,
            onPageChanged: (idx) {
              if (paperTurnEnabled) {
                unawaited(HapticFeedback.selectionClick());
              }
              _sessionVisitedChapters.add(idx + 1);
              setState(() => _currentChapter = idx + 1);
              _saveChapterProgress(idx + 1);
            },
            itemBuilder: (ctx, idx) {
              if (chapters.isEmpty) {
                return Center(
                  child: Text(s.noOutline, style: TextStyle(color: fg)),
                );
              }
              final ch = chapters[idx];
              final filteredBlocks = _searchQuery.trim().isEmpty
                  ? ch.blocks
                  : ch.blocks.where((b) {
                      final q = _searchQuery.toLowerCase();
                      return switch (b) {
                        HeadingBlock() => b.text.toLowerCase().contains(q),
                        ParagraphBlock() => b.plainText.toLowerCase().contains(
                          q,
                        ),
                        QuoteBlock() => b.text.toLowerCase().contains(q),
                        ListItemBlock() => b.text.toLowerCase().contains(q),
                        CodeBlock() => b.code.toLowerCase().contains(q),
                        _ => false,
                      };
                    }).toList();

              return PaperPageTurnItem(
                controller: _pageController,
                index: idx,
                isRtl: isRtl,
                enabled: paperTurnEnabled,
                child: ColoredBox(
                  color: bg,
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      _horizontalPadding,
                      52,
                      _horizontalPadding,
                      64,
                    ),
                    itemCount: filteredBlocks.length,
                    itemBuilder: (ctx, bIdx) =>
                        _buildBlock(ctx, filteredBlocks[bIdx], book, fg, isRtl),
                  ),
                ),
              );
            },
          ),
        );

        if (colorFilter != null && _lightingMode != ReadingLightingMode.light) {
          content = ColorFiltered(colorFilter: colorFilter, child: content);
        }

        return Scaffold(
          backgroundColor: bg,
          body: Stack(
            children: [
              Positioned.fill(child: content),

              // Minimal circular progress badge top-left
              if (!_barsVisible)
                Positioned(
                  top: 10,
                  left: 10,
                  child: SafeArea(
                    bottom: false,
                    child: IgnorePointer(
                      child: Column(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: bg.withValues(alpha: 0.82),
                              shape: BoxShape.circle,
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 2.3,
                                    backgroundColor: fg.withValues(alpha: 0.14),
                                  ),
                                ),
                                Text(
                                  '${(progress * 100).round()}%',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_sleepRemaining != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              ReaderColorFilter.formatCountdown(
                                _sleepRemaining!,
                              ),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ],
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
                  color: bg.withValues(alpha: 0.96),
                  elevation: 0.5,
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(Icons.arrow_back_rounded, color: fg),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    book.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: fg,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: AppTheme.swashFeatures,
                                    ),
                                  ),
                                  Text(
                                    doc.format.label,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: fg.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.search_rounded, color: fg),
                              onPressed: () => setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchQuery = '';
                                  _searchController.clear();
                                }
                              }),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.format_list_bulleted_rounded,
                                color: fg,
                              ),
                              onPressed: _showTocSheet,
                            ),
                            IconButton(
                              icon: Icon(
                                isBookmarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: isBookmarked
                                    ? theme.colorScheme.primary
                                    : fg,
                              ),
                              onPressed: () async {
                                final repo = ref.read(
                                  libraryRepositoryProvider,
                                );
                                if (isBookmarked) {
                                  await repo.deleteBookmarkByBookAndPage(
                                    book.id,
                                    _currentChapter,
                                  );
                                } else {
                                  await repo.addBookmark(
                                    bookId: book.id,
                                    pageNumber: _currentChapter,
                                  );
                                }
                              },
                            ),
                            IconButton(
                              icon: Icon(Icons.text_fields_rounded, color: fg),
                              onPressed: _showTypographySheet,
                            ),
                          ],
                        ),
                        if (_showSearch)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              style: TextStyle(color: fg),
                              decoration: InputDecoration(
                                hintText: s.searchHintInBook,
                                isDense: true,
                              ),
                              onChanged: (v) =>
                                  setState(() => _searchQuery = v),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom chapter scrubber
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                bottom: _barsVisible ? 0 : -92,
                left: 0,
                right: 0,
                child: Material(
                  color: bg.withValues(alpha: 0.96),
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
                            '$_currentChapter / $total',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Slider(
                              min: 1,
                              max: total > 1 ? total.toDouble() : 1,
                              value: _currentChapter
                                  .clamp(1, total > 1 ? total : 1)
                                  .toDouble(),
                              onChanged: total > 1
                                  ? (v) => setState(
                                      () => _currentChapter = v.round(),
                                    )
                                  : null,
                              onChangeEnd: total > 1
                                  ? (v) {
                                      final p = v.round();
                                      _pageController.jumpToPage(p - 1);
                                      _saveChapterProgress(p);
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
        );
      },
    );
  }
}

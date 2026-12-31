import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/reader/presentation/widgets/paper_page_turn.dart';
import 'package:raff/features/reader/reflow/parsers/cbz_reader_service.dart';
import 'package:raff/features/reader/services/reader_color_filter.dart';

/// Lightweight lazy CBZ (Comic / Manga ZIP) reader with pinch-to-zoom,
/// RTL/LTR direction toggle, and shared brightness/contrast filters.
class ComicReaderScreen extends ConsumerStatefulWidget {
  const ComicReaderScreen({
    super.key,
    required this.bookId,
    this.initialPageOverride,
  });

  final int bookId;
  final int? initialPageOverride;

  @override
  ConsumerState<ComicReaderScreen> createState() => _ComicReaderScreenState();
}

class _ComicReaderScreenState extends ConsumerState<ComicReaderScreen> {
  final PageController _pageController = PageController();
  CbzArchiveHandle? _handle;
  bool _loading = true;
  bool _initialized = false;
  bool _barsVisible = false;
  bool _isRtl = true;
  int _currentPage = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)
        .catchError((_) {});
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
        .catchError((_) {});
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load(Book book) async {
    if (_initialized) return;
    _initialized = true;
    try {
      final bytes = await File(book.filePath).readAsBytes();
      final handle = CbzReaderService.open(bytes);
      if (!mounted) return;
      final total = handle.pageCount == 0 ? 1 : handle.pageCount;
      final start = (widget.initialPageOverride ?? book.lastPage).clamp(
        1,
        total,
      );
      setState(() {
        _handle = handle;
        _isRtl = book.readingDirection == 'rtl';
        _currentPage = start;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(start - 1);
        }
      });
      unawaited(
        ref
            .read(libraryRepositoryProvider)
            .updateProgress(
              bookId: widget.bookId,
              lastPage: start,
              pageCount: total,
              maxReachedPage: start,
            ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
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
        unawaited(_load(book));
        if (_loading) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_error != null || _handle == null || _handle!.pageCount == 0) {
          return Scaffold(
            appBar: AppBar(title: Text(book.title)),
            body: Center(child: Text(_error ?? s.fileMissingTitle)),
          );
        }

        final handle = _handle!;
        final total = handle.pageCount;
        final cf = ReaderColorFilter.buildColorFilter(
          mode: settings.defaultLightingMode,
          brightness: settings.readerBrightness,
          contrast: settings.readerContrast,
        );

        Widget viewer = GestureDetector(
          onTap: () {
            setState(() => _barsVisible = !_barsVisible);
            SystemChrome.setEnabledSystemUIMode(
              _barsVisible
                  ? SystemUiMode.edgeToEdge
                  : SystemUiMode.immersiveSticky,
            ).catchError((_) {});
          },
          child: PageView.builder(
            controller: _pageController,
            reverse: _isRtl,
            itemCount: total,
            onPageChanged: (i) {
              if (settings.paperPageTurnEnabled) {
                unawaited(HapticFeedback.selectionClick());
              }
              setState(() => _currentPage = i + 1);
              unawaited(
                ref
                    .read(libraryRepositoryProvider)
                    .updateProgress(
                      bookId: book.id,
                      lastPage: i + 1,
                      pageCount: total,
                      maxReachedPage: i + 1,
                    ),
              );
            },
            itemBuilder: (ctx, i) {
              final bytes = handle.readPageBytes(i);
              if (bytes == null) {
                return Center(
                  child: Text(
                    s.fileMissingTitle,
                    style: const TextStyle(color: Colors.white70),
                  ),
                );
              }
              return PaperPageTurnItem(
                controller: _pageController,
                index: i,
                isRtl: _isRtl,
                enabled: settings.paperPageTurnEnabled,
                child: ColoredBox(
                  color: Colors.black,
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Center(
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    ),
                  ),
                ),
              );
            },
          ),
        );

        if (cf != null) {
          viewer = ColorFiltered(colorFilter: cf, child: viewer);
        }

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(child: viewer),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                top: _barsVisible ? 0 : -110,
                left: 0,
                right: 0,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.78),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _isRtl ? s.directionRtl : s.directionLtr,
                          icon: Icon(
                            _isRtl
                                ? Icons.format_textdirection_r_to_l_rounded
                                : Icons.format_textdirection_l_to_r_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => setState(() => _isRtl = !_isRtl),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                bottom: _barsVisible ? 0 : -80,
                left: 0,
                right: 0,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.78),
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
                            '$_currentPage / $total',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              min: 1,
                              max: total > 1 ? total.toDouble() : 1,
                              value: _currentPage
                                  .clamp(1, total > 1 ? total : 1)
                                  .toDouble(),
                              onChanged: total > 1
                                  ? (v) =>
                                        setState(() => _currentPage = v.round())
                                  : null,
                              onChangeEnd: total > 1
                                  ? (v) => _pageController.jumpToPage(
                                      v.round() - 1,
                                    )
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

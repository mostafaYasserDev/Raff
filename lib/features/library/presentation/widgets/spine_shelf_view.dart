import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/services/cover_color_extractor.dart';

/// Curated calm 2D spine palette used as fallback or for Classic Leather editions.
class SpinePalette {
  const SpinePalette({
    required this.bg,
    required this.fg,
    required this.stripe,
  });

  final Color bg;
  final Color fg;
  final Color stripe;

  static const List<SpinePalette> curated = [
    SpinePalette(
      bg: Color(0xFF1E344D),
      fg: Color(0xFFF6F2EA),
      stripe: Color(0xFFD6C2A3),
    ),
    SpinePalette(
      bg: Color(0xFF7B4F32),
      fg: Color(0xFFFAF6EE),
      stripe: Color(0xFFE8D1B2),
    ),
    SpinePalette(
      bg: Color(0xFF476656),
      fg: Color(0xFFF6F4EE),
      stripe: Color(0xFFD9D4BE),
    ),
    SpinePalette(
      bg: Color(0xFF6B3228),
      fg: Color(0xFFFAF3E8),
      stripe: Color(0xFFE0C59B),
    ),
    SpinePalette(
      bg: Color(0xFF965F48),
      fg: Color(0xFFFAF4EC),
      stripe: Color(0xFFECD6C0),
    ),
    SpinePalette(
      bg: Color(0xFF34322F),
      fg: Color(0xFFF3EDE3),
      stripe: Color(0xFFCCB99E),
    ),
    SpinePalette(
      bg: Color(0xFF475E73),
      fg: Color(0xFFF5F3EE),
      stripe: Color(0xFFD8CFBC),
    ),
    SpinePalette(
      bg: Color(0xFF56473B),
      fg: Color(0xFFF7F1E5),
      stripe: Color(0xFFDCC7A3),
    ),
  ];

  static SpinePalette forBook(Book book, {bool isDark = false}) {
    final seed = book.contentHash.isNotEmpty
        ? book.contentHash.codeUnits.fold<int>(0, (a, b) => a * 31 + b)
        : book.id * 97;
    return curated[seed.abs() % curated.length];
  }
}

/// Computed physical coordinates for one book on the bookshelf.
class SlotPlacement {
  const SlotPlacement({
    required this.book,
    required this.rowIndex,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.leanAngle,
    required this.isFaceOut,
    required this.globalIndex,
  });

  final Book book;
  final int rowIndex;
  final double left;
  final double top;
  final double width;
  final double height;
  final double leanAngle;
  final bool isFaceOut;
  final int globalIndex;
}

/// Pure helpers exposed for deterministic testing & realistic shelf physics.
class SpineShelfLayout {
  const SpineShelfLayout._();

  static const double spineGap = 5.0;
  static const double minWidth = 36.0;
  static const double maxWidth = 60.0;
  static const double defaultWidth = 42.0;
  static const double faceOutWidth = 110.0;
  static const double faceOutHeight = 160.0;

  // Architectural shelf bay geometry
  static const double sideCheekWidth = 9.0;
  static const double innerMargin = 7.0;
  static const double rowContentHeight = 198.0;
  static const double plankHeight = 12.0;
  static const double rowGap = 18.0;
  static const double rowStride = rowContentHeight + plankHeight + rowGap;

  static double spineWidthFor(Book book) {
    if (book.pageCount <= 0) return defaultWidth;
    final ratio = (book.pageCount / 900.0).clamp(0.0, 1.0);
    return minWidth + (maxWidth - minWidth) * math.sqrt(ratio);
  }

  static double widthFor(Book book, {bool isFaceOut = false}) {
    return isFaceOut ? faceOutWidth : spineWidthFor(book);
  }

  static double spineHeightFor(Book book) {
    final hash = (book.id * 2654435761) & 0x7fffffff;
    final t = (hash % 100) / 100.0;
    return 150.0 + t * 36.0;
  }

  /// Physically safe lean angle (radians) from shelf free space using arcsin.
  static double safeLeanAngle({
    required double freeSpace,
    required double bookHeight,
    required int rowSeed,
    double maxAngleRad = 0.21,
  }) {
    if (freeSpace < 24.0 || bookHeight <= 0) return 0.0;
    if (rowSeed % 3 == 1) return 0.0;
    final horizontalReach = freeSpace - 8.0;
    final sinTheta = (horizontalReach / bookHeight).clamp(
      0.0,
      math.sin(maxAngleRad),
    );
    final theta = math.asin(sinTheta);
    return theta < 0.07 ? 0.0 : theta;
  }

  static List<List<Book>> packIntoShelves(
    List<Book> books,
    double maxRowWidth, {
    int? faceOutBookId,
  }) {
    if (books.isEmpty || maxRowWidth <= 0) return const [];
    final rows = <List<Book>>[];
    var currentRow = <Book>[];
    var currentWidth = 0.0;

    for (final book in books) {
      final isFace = faceOutBookId != null && book.id == faceOutBookId;
      final w = math.min(maxRowWidth, widthFor(book, isFaceOut: isFace));
      final needed = currentRow.isEmpty ? w : w + spineGap;
      if (currentRow.isNotEmpty && currentWidth + needed > maxRowWidth) {
        rows.add(currentRow);
        currentRow = [book];
        currentWidth = w;
      } else {
        currentRow.add(book);
        currentWidth += needed;
      }
    }
    if (currentRow.isNotEmpty) rows.add(currentRow);
    return rows;
  }

  /// Computes exact visual coordinates for every book across all rows,
  /// supporting RTL reading order and an optional open drag gap at
  /// [placeholderIndex] with width [placeholderWidth].
  static List<SlotPlacement> computePlacements({
    required List<Book> books,
    required double totalWidth,
    required bool isRtl,
    int? faceOutBookId,
    int? placeholderIndex,
    double placeholderWidth = 44.0,
  }) {
    if (books.isEmpty || totalWidth <= 0) return const [];
    final maxRowW = math.max(
      140.0,
      totalWidth - (sideCheekWidth + innerMargin) * 2,
    );

    // Pack books plus optional placeholder gap token (null = gap)
    final tokens = <Book?>[...books];
    if (placeholderIndex != null) {
      final idx = placeholderIndex.clamp(0, tokens.length);
      tokens.insert(idx, null);
    }

    final rows = <List<Book?>>[];
    var currentRow = <Book?>[];
    var currentWidth = 0.0;

    for (final token in tokens) {
      final isFace =
          token != null && faceOutBookId != null && token.id == faceOutBookId;
      final w = token == null
          ? placeholderWidth
          : math.min(maxRowW, widthFor(token, isFaceOut: isFace));
      final needed = currentRow.isEmpty ? w : w + spineGap;
      if (currentRow.isNotEmpty && currentWidth + needed > maxRowW) {
        rows.add(currentRow);
        currentRow = [token];
        currentWidth = w;
      } else {
        currentRow.add(token);
        currentWidth += needed;
      }
    }
    if (currentRow.isNotEmpty) rows.add(currentRow);

    final placements = <SlotPlacement>[];
    var globalBookIndex = 0;

    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      final rowWidth =
          row.fold<double>(0.0, (sum, tok) {
            if (tok == null) return sum + placeholderWidth;
            final isFace = faceOutBookId != null && tok.id == faceOutBookId;
            return sum + math.min(maxRowW, widthFor(tok, isFaceOut: isFace));
          }) +
          (row.length - 1) * spineGap;

      final freeSpace = math.max(0.0, maxRowW - rowWidth);
      final rowStartLeft = sideCheekWidth + innerMargin + freeSpace / 2;
      final rowBottomY = rowIndex * rowStride + rowContentHeight;

      final lastToken = row.last;
      final lastIsFaceOut =
          lastToken != null &&
          faceOutBookId != null &&
          lastToken.id == faceOutBookId;
      final canLean =
          row.length >= 2 &&
          lastToken != null &&
          !lastIsFaceOut &&
          placeholderIndex == null;
      final rawLean = canLean
          ? safeLeanAngle(
              freeSpace: freeSpace,
              bookHeight: spineHeightFor(lastToken),
              rowSeed: rowIndex + lastToken.id,
            )
          : 0.0;

      // Cursor walks visually from reading start (right in RTL, left in LTR)
      var cursorFromStart = 0.0;
      for (var i = 0; i < row.length; i++) {
        final tok = row[i];
        final isFace =
            tok != null && faceOutBookId != null && tok.id == faceOutBookId;
        final w = tok == null
            ? placeholderWidth
            : math.min(maxRowW, widthFor(tok, isFaceOut: isFace));

        final left = isRtl
            ? rowStartLeft + (rowWidth - cursorFromStart - w)
            : rowStartLeft + cursorFromStart;

        if (tok != null) {
          final h = isFace ? faceOutHeight : spineHeightFor(tok);
          final lean = i == row.length - 1 ? (isRtl ? -rawLean : rawLean) : 0.0;
          placements.add(
            SlotPlacement(
              book: tok,
              rowIndex: rowIndex,
              left: left,
              top: rowBottomY - h,
              width: w,
              height: h,
              leanAngle: lean,
              isFaceOut: isFace,
              globalIndex: globalBookIndex++,
            ),
          );
        }
        cursorFromStart += w + spineGap;
      }
    }
    return placements;
  }

  /// Finds the nearest logical insertion index for a dragged book center.
  static int findInsertionIndex({
    required Offset localPosition,
    required List<Book> remainingBooks,
    required double totalWidth,
    required bool isRtl,
    int? faceOutBookId,
  }) {
    if (remainingBooks.isEmpty) return 0;
    final placements = computePlacements(
      books: remainingBooks,
      totalWidth: totalWidth,
      isRtl: isRtl,
      faceOutBookId: faceOutBookId,
    );
    if (placements.isEmpty) return 0;

    final maxRow = placements.last.rowIndex;
    final targetRow = (localPosition.dy / rowStride).floor().clamp(0, maxRow);
    final rowItems = placements.where((p) => p.rowIndex == targetRow).toList();
    if (rowItems.isEmpty) return remainingBooks.length;

    for (final item in rowItems) {
      final centerX = item.left + item.width / 2;
      if (isRtl) {
        if (localPosition.dx > centerX) return item.globalIndex;
      } else {
        if (localPosition.dx < centerX) return item.globalIndex;
      }
    }
    return (rowItems.last.globalIndex + 1).clamp(0, remainingBooks.length);
  }

  /// Finds insertion index against a fixed pre-drag snapshot with a spatial
  /// hysteresis dead-zone (dnd-kit / SortableJS pattern) to eliminate jitter.
  static int findInsertionIndexWithHysteresis({
    required Offset localPosition,
    required List<SlotPlacement> snapshotPlacements,
    required int remainingCount,
    required bool isRtl,
    int? currentIndex,
    Offset? lastAcceptedPosition,
    double hysteresisPx = 16.0,
  }) {
    if (snapshotPlacements.isEmpty || remainingCount <= 0) return 0;

    final maxRow = snapshotPlacements.last.rowIndex;
    final targetRow = (localPosition.dy / rowStride).floor().clamp(0, maxRow);

    if (currentIndex != null && lastAcceptedPosition != null) {
      final prevRow = (lastAcceptedPosition.dy / rowStride).floor().clamp(
        0,
        maxRow,
      );
      if (targetRow == prevRow &&
          (localPosition.dx - lastAcceptedPosition.dx).abs() < hysteresisPx) {
        return currentIndex.clamp(0, remainingCount);
      }
    }

    final rowItems = snapshotPlacements
        .where((p) => p.rowIndex == targetRow)
        .toList();
    if (rowItems.isEmpty) return remainingCount;

    for (final item in rowItems) {
      final centerX = item.left + item.width / 2;
      if (isRtl) {
        if (localPosition.dx > centerX) return item.globalIndex;
      } else {
        if (localPosition.dx < centerX) return item.globalIndex;
      }
    }
    return (rowItems.last.globalIndex + 1).clamp(0, remainingCount);
  }
}

/// Signature Raff Bookshelf supporting 6 curated realistic Spine Styles,
/// architectural wood bays, physics-based drop/reflow choreography,
/// staggered new-book landing, and fast 240ms drag-and-drop reorder.
class SpineShelfView extends ConsumerStatefulWidget {
  const SpineShelfView({
    super.key,
    required this.books,
    required this.onTapBook,
    required this.onLongPressBook,
    this.selectionMode = false,
    this.selectedIds = const {},
    this.pinnedBookIds = const {},
    this.onReorderBook,
    this.onPinnedDragBlocked,
    this.scrollController,
  });

  final List<Book> books;
  final ValueChanged<Book> onTapBook;
  final void Function(Book book, BuildContext anchorContext) onLongPressBook;
  final bool selectionMode;
  final Set<int> selectedIds;
  final Set<int> pinnedBookIds;
  final void Function(int draggedId, int targetIndex)? onReorderBook;
  final VoidCallback? onPinnedDragBlocked;
  final ScrollController? scrollController;

  @override
  ConsumerState<SpineShelfView> createState() => _SpineShelfViewState();
}

class _SpineShelfViewState extends ConsumerState<SpineShelfView> {
  final GlobalKey _boardKey = GlobalKey();
  int? _faceOutBookId;

  // Insertion drop-in tracking for newly added books
  Set<int> _knownBookIds = {};
  final Map<int, int> _dropInOrder = {};
  bool _initialSnapshotTaken = false;

  // Interactive drag-reorder state (driven by board-level Listener so hiding
  // the original slot never cancels the active pointer gesture).
  Book? _draggingBook;
  Offset _dragLocalPos = Offset.zero;
  Offset _lastGlobalPointerPos = Offset.zero;
  Offset? _lastAcceptedLocalPos;
  double _dragTilt = 0.0;
  int? _dragTargetIndex;
  List<SlotPlacement> _dragSnapshotPlacements = const [];
  int _dragRemainingCount = 0;
  bool _dragIsRtl = true;
  int? _shakingPinnedBookId;
  Timer? _autoScrollTimer;
  double _autoScrollVelocity = 0.0;

  @override
  void initState() {
    super.initState();
    if (widget.books.isNotEmpty) {
      _faceOutBookId = widget.books.first.id;
    }
    _knownBookIds = widget.books.map((b) => b.id).toSet();
    _initialSnapshotTaken = true;
  }

  @override
  void didUpdateWidget(covariant SpineShelfView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_faceOutBookId != null &&
        !widget.books.any((b) => b.id == _faceOutBookId)) {
      _faceOutBookId = widget.books.isEmpty ? null : widget.books.first.id;
    }
    if (_initialSnapshotTaken) {
      var order = 0;
      for (final b in widget.books) {
        if (!_knownBookIds.contains(b.id)) {
          _dropInOrder[b.id] = order++;
        }
      }
      _knownBookIds = widget.books.map((b) => b.id).toSet();
    }
  }

  @override
  void dispose() {
    _stopAutoScroll();
    super.dispose();
  }

  void _handleBookTap(Book book) {
    if (_draggingBook != null) return;
    if (widget.selectionMode) {
      widget.onTapBook(book);
      return;
    }
    if (_faceOutBookId == book.id) {
      widget.onTapBook(book);
    } else {
      HapticFeedback.selectionClick();
      setState(() => _faceOutBookId = book.id);
    }
  }

  void _triggerPinnedShake(int bookId) {
    HapticFeedback.heavyImpact();
    widget.onPinnedDragBlocked?.call();
    setState(() => _shakingPinnedBookId = bookId);
    Future.delayed(const Duration(milliseconds: 360), () {
      if (mounted && _shakingPinnedBookId == bookId) {
        setState(() => _shakingPinnedBookId = null);
      }
    });
  }

  void _startDrag(Book book, Offset globalPos, double boardWidth, bool isRtl) {
    if (widget.selectionMode || widget.onReorderBook == null) return;
    if (widget.pinnedBookIds.contains(book.id)) {
      _triggerPinnedShake(book.id);
      return;
    }
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPos);
    final remaining = widget.books.where((b) => b.id != book.id).toList();
    final snapshot = SpineShelfLayout.computePlacements(
      books: remaining,
      totalWidth: boardWidth,
      isRtl: isRtl,
      faceOutBookId: _faceOutBookId,
    );
    final idx = SpineShelfLayout.findInsertionIndexWithHysteresis(
      localPosition: local,
      snapshotPlacements: snapshot,
      remainingCount: remaining.length,
      isRtl: isRtl,
    );
    HapticFeedback.mediumImpact();
    setState(() {
      _draggingBook = book;
      _dragSnapshotPlacements = snapshot;
      _dragRemainingCount = remaining.length;
      _dragIsRtl = isRtl;
      _lastGlobalPointerPos = globalPos;
      _lastAcceptedLocalPos = local;
      _dragLocalPos = local;
      _dragTargetIndex = idx;
      _dragTilt = 0.0;
    });
  }

  void _updateDrag(Offset globalPos) {
    final dragged = _draggingBook;
    if (dragged == null) return;
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    _lastGlobalPointerPos = globalPos;
    final local = box.globalToLocal(globalPos);
    final dx = local.dx - _dragLocalPos.dx;
    final idx = SpineShelfLayout.findInsertionIndexWithHysteresis(
      localPosition: local,
      snapshotPlacements: _dragSnapshotPlacements,
      remainingCount: _dragRemainingCount,
      isRtl: _dragIsRtl,
      currentIndex: _dragTargetIndex,
      lastAcceptedPosition: _lastAcceptedLocalPos,
    );
    final indexChanged = idx != _dragTargetIndex;

    _updateEdgeAutoScroll(globalPos.dy);

    setState(() {
      _dragLocalPos = local;
      _dragTilt = (dx * 0.015).clamp(-0.14, 0.14);
      if (indexChanged) {
        _dragTargetIndex = idx;
        _lastAcceptedLocalPos = local;
      }
    });
  }

  void _endDrag() {
    _stopAutoScroll();
    final dragged = _draggingBook;
    final targetIdx = _dragTargetIndex;
    setState(() {
      _draggingBook = null;
      _dragTargetIndex = null;
      _dragSnapshotPlacements = const [];
      _lastAcceptedLocalPos = null;
      _dragTilt = 0.0;
    });
    if (dragged != null && targetIdx != null) {
      HapticFeedback.lightImpact();
      widget.onReorderBook?.call(dragged.id, targetIdx);
    }
  }

  void _updateEdgeAutoScroll(double globalY) {
    final sc = widget.scrollController;
    if (sc == null || !sc.hasClients) {
      _stopAutoScroll();
      return;
    }
    final screenH = MediaQuery.sizeOf(context).height;
    const edge = 88.0;
    double velocity = 0.0;
    if (globalY < edge) {
      velocity = -((edge - globalY) / edge).clamp(0.2, 1.0) * 14.0;
    } else if (globalY > screenH - edge) {
      velocity = ((globalY - (screenH - edge)) / edge).clamp(0.2, 1.0) * 14.0;
    }
    if (velocity == 0.0) {
      _stopAutoScroll();
      return;
    }
    _autoScrollVelocity = velocity;
    _autoScrollTimer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final ctrl = widget.scrollController;
      if (ctrl == null || !ctrl.hasClients || _draggingBook == null) {
        _stopAutoScroll();
        return;
      }
      final next = (ctrl.offset + _autoScrollVelocity).clamp(
        0.0,
        ctrl.position.maxScrollExtent,
      );
      ctrl.jumpTo(next);
      // Keep floating book & insertion target synced while scrolling
      if (mounted) _updateDrag(_lastGlobalPointerPos);
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _autoScrollVelocity = 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final showCovers = ref.watch(
      settingsProvider.select((s) => s.showBookCovers),
    );
    final spineStyle = ref.watch(settingsProvider.select((s) => s.spineStyle));
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final boardWidth = constraints.crossAxisExtent;
        final dragged = _draggingBook;
        final activeList = dragged == null
            ? widget.books
            : widget.books.where((b) => b.id != dragged.id).toList();
        final placeholderW = dragged == null
            ? 44.0
            : SpineShelfLayout.widthFor(
                dragged,
                isFaceOut: dragged.id == _faceOutBookId,
              );

        final placements = SpineShelfLayout.computePlacements(
          books: activeList,
          totalWidth: boardWidth,
          isRtl: isRtl,
          faceOutBookId: widget.selectionMode ? null : _faceOutBookId,
          placeholderIndex: dragged != null ? _dragTargetIndex : null,
          placeholderWidth: placeholderW,
        );

        final rowCount = placements.isEmpty
            ? 1
            : placements.fold<int>(
                    0,
                    (m, p) => p.rowIndex > m ? p.rowIndex : m,
                  ) +
                  1;
        final totalHeight =
            rowCount * SpineShelfLayout.rowStride - SpineShelfLayout.rowGap;

        // Calculate open-gap visual box when dragging
        Rect? gapRect;
        if (dragged != null && _dragTargetIndex != null) {
          final tokens = <Book?>[...activeList];
          final idx = _dragTargetIndex!.clamp(0, tokens.length);
          tokens.insert(idx, null);
          final maxRowW = math.max(
            140.0,
            boardWidth -
                (SpineShelfLayout.sideCheekWidth +
                        SpineShelfLayout.innerMargin) *
                    2,
          );
          final rows = <List<Book?>>[];
          var cur = <Book?>[];
          var curW = 0.0;
          for (final tok in tokens) {
            final w = tok == null
                ? placeholderW
                : math.min(
                    maxRowW,
                    SpineShelfLayout.widthFor(
                      tok,
                      isFaceOut: tok.id == _faceOutBookId,
                    ),
                  );
            final need = cur.isEmpty ? w : w + SpineShelfLayout.spineGap;
            if (cur.isNotEmpty && curW + need > maxRowW) {
              rows.add(cur);
              cur = [tok];
              curW = w;
            } else {
              cur.add(tok);
              curW += need;
            }
          }
          if (cur.isNotEmpty) rows.add(cur);
          for (var r = 0; r < rows.length; r++) {
            final nullIdx = rows[r].indexOf(null);
            if (nullIdx != -1) {
              final row = rows[r];
              final rowW =
                  row.fold<double>(
                    0,
                    (sum, tok) =>
                        sum +
                        (tok == null
                            ? placeholderW
                            : math.min(
                                maxRowW,
                                SpineShelfLayout.widthFor(
                                  tok,
                                  isFaceOut: tok.id == _faceOutBookId,
                                ),
                              )),
                  ) +
                  (row.length - 1) * SpineShelfLayout.spineGap;
              final startL =
                  SpineShelfLayout.sideCheekWidth +
                  SpineShelfLayout.innerMargin +
                  math.max(0.0, maxRowW - rowW) / 2;
              var cursor = 0.0;
              for (var k = 0; k < nullIdx; k++) {
                final tok = row[k]!;
                cursor +=
                    math.min(
                      maxRowW,
                      SpineShelfLayout.widthFor(
                        tok,
                        isFaceOut: tok.id == _faceOutBookId,
                      ),
                    ) +
                    SpineShelfLayout.spineGap;
              }
              final left = isRtl
                  ? startL + (rowW - cursor - placeholderW)
                  : startL + cursor;
              gapRect = Rect.fromLTWH(
                left,
                r * SpineShelfLayout.rowStride +
                    SpineShelfLayout.rowContentHeight -
                    162,
                placeholderW,
                162,
              );
              break;
            }
          }
        }

        return SliverToBoxAdapter(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerMove: (event) {
              if (_draggingBook != null) {
                _updateDrag(event.position);
              }
            },
            onPointerUp: (_) {
              if (_draggingBook != null) _endDrag();
            },
            onPointerCancel: (_) {
              if (_draggingBook != null) _endDrag();
            },
            child: SizedBox(
              key: _boardKey,
              width: boardWidth,
              height: totalHeight + 10,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // 1. Architectural wooden shelf bays (back depth, joined cheeks, sculpted planks)
                  for (var r = 0; r < rowCount; r++)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: r * SpineShelfLayout.rowStride,
                      height:
                          SpineShelfLayout.rowContentHeight +
                          SpineShelfLayout.plankHeight +
                          12,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ShelfBayPainter(isDark: isDark),
                        ),
                      ),
                    ),

                  // 2. Soft contact shadow directly under every book resting on the plank
                  for (final p in placements)
                    AnimatedPositioned(
                      key: ValueKey('sh-${p.book.id}'),
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      left: p.left - 2,
                      top: p.top + p.height - 2,
                      width: p.width + 4,
                      height: 6,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: RadialGradient(
                              colors: [
                                Colors.black.withValues(
                                  alpha: isDark ? 0.50 : 0.22,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 3. Soft glowing insertion bay when dragging a book between neighbors
                  if (gapRect != null)
                    AnimatedPositioned(
                      duration: disableAnim
                          ? Duration.zero
                          : const Duration(milliseconds: 190),
                      curve: Curves.easeOutCubic,
                      left: gapRect.left + 2,
                      top: gapRect.top,
                      width: gapRect.width - 4,
                      height: gapRect.height,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: isDark ? 0.16 : 0.09,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.45,
                              ),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 4. All books mounted in a unified physics coordinate space
                  for (final p in placements)
                    AnimatedPositioned(
                      key: ValueKey('bk-${p.book.id}'),
                      duration: disableAnim
                          ? Duration.zero
                          : Duration(milliseconds: dragged != null ? 240 : 420),
                      curve: dragged != null
                          ? Curves.easeOutCubic
                          : Curves.easeOutBack,
                      left: p.left,
                      top: p.top,
                      width: p.width,
                      height: p.height,
                      child: _BookPhysicsWrapper(
                        dropOrder: _dropInOrder[p.book.id],
                        shake: _shakingPinnedBookId == p.book.id,
                        onDropComplete: () => _dropInOrder.remove(p.book.id),
                        child: _ShelfBookSlot(
                          book: p.book,
                          spineStyle: spineStyle,
                          isFaceOut: p.isFaceOut,
                          showCovers: showCovers,
                          selectionMode: widget.selectionMode,
                          isSelected: widget.selectedIds.contains(p.book.id),
                          isPinned: widget.pinnedBookIds.contains(p.book.id),
                          leanAngle: p.leanAngle,
                          onTap: () => _handleBookTap(p.book),
                          onMorePressed: (ctx) =>
                              widget.onLongPressBook(p.book, ctx),
                          onDragStart: (globalPos) =>
                              _startDrag(p.book, globalPos, boardWidth, isRtl),
                          onDragUpdate: _updateDrag,
                          onDragEnd: _endDrag,
                        ),
                      ),
                    ),

                  // 5. Floating lifted book proxy following the pointer during drag reorder
                  if (dragged != null)
                    Positioned(
                      left: _dragLocalPos.dx - placeholderW / 2,
                      top:
                          _dragLocalPos.dy -
                          (dragged.id == _faceOutBookId
                              ? SpineShelfLayout.faceOutHeight * 0.55
                              : SpineShelfLayout.spineHeightFor(dragged) *
                                    0.55),
                      width: placeholderW,
                      height: dragged.id == _faceOutBookId
                          ? SpineShelfLayout.faceOutHeight
                          : SpineShelfLayout.spineHeightFor(dragged),
                      child: IgnorePointer(
                        child: Transform.rotate(
                          angle: _dragTilt,
                          child: Transform.scale(
                            scale: 1.07,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.62 : 0.34,
                                    ),
                                    blurRadius: 22,
                                    offset: const Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: _ShelfBookSlot(
                                book: dragged,
                                spineStyle: spineStyle,
                                isFaceOut: dragged.id == _faceOutBookId,
                                showCovers: showCovers,
                                selectionMode: false,
                                isSelected: false,
                                isPinned: false,
                                leanAngle: 0,
                                onTap: () {},
                                onMorePressed: (_) {},
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BookPhysicsWrapper extends StatefulWidget {
  const _BookPhysicsWrapper({
    required this.child,
    this.dropOrder,
    this.shake = false,
    this.onDropComplete,
  });

  final Widget child;
  final int? dropOrder;
  final bool shake;
  final VoidCallback? onDropComplete;

  @override
  State<_BookPhysicsWrapper> createState() => _BookPhysicsWrapperState();
}

class _BookPhysicsWrapperState extends State<_BookPhysicsWrapper>
    with SingleTickerProviderStateMixin {
  AnimationController? _dropCtrl;

  @override
  void initState() {
    super.initState();
    _maybeStartDrop();
  }

  @override
  void didUpdateWidget(covariant _BookPhysicsWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dropOrder != null && oldWidget.dropOrder == null) {
      _maybeStartDrop();
    }
  }

  void _maybeStartDrop() {
    final order = widget.dropOrder;
    if (order == null) return;
    _dropCtrl?.dispose();
    final ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _dropCtrl = ctrl;
    final delay = Duration(milliseconds: math.min(order, 8) * 55);
    Future.delayed(delay, () {
      if (!mounted || _dropCtrl != ctrl) return;
      ctrl.forward().whenComplete(() {
        if (mounted) widget.onDropComplete?.call();
      });
    });
  }

  @override
  void dispose() {
    _dropCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = widget.child;

    if (widget.shake) {
      content = TweenAnimationBuilder<double>(
        key: const ValueKey('shake'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 320),
        builder: (_, t, child) {
          final dx = math.sin(t * math.pi * 6) * (1.0 - t) * 5.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: content,
      );
    }

    final ctrl = _dropCtrl;
    if (ctrl == null) return content;

    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, child) {
        final v = Curves.easeOutBack.transform(ctrl.value.clamp(0.0, 1.0));
        final dy = (1.0 - v) * -58.0;
        final rot = (1.0 - v) * 0.10;
        final op = (ctrl.value * 2.2).clamp(0.0, 1.0);
        return Opacity(
          opacity: op,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.rotate(angle: rot, child: child),
          ),
        );
      },
      child: content,
    );
  }
}

class _ShelfBayPainter extends CustomPainter {
  const _ShelfBayPainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const cheekW = SpineShelfLayout.sideCheekWidth;
    const contentH = SpineShelfLayout.rowContentHeight;
    const plankH = SpineShelfLayout.plankHeight;

    final cheekBase = isDark
        ? const Color(0xFF342C25)
        : const Color(0xFFD0BBA2);
    final cheekInner = isDark
        ? const Color(0xFF231D18)
        : const Color(0xFFB59E84);
    final plankTop = isDark ? const Color(0xFF4A3E33) : const Color(0xFFD9C3A8);
    final plankBottom = isDark
        ? const Color(0xFF2E2620)
        : const Color(0xFFAC9276);

    // 1. Soft recessed back-wall shadow inside the shelf bay
    final backRect = Rect.fromLTWH(
      cheekW,
      10,
      size.width - cheekW * 2,
      contentH - 10,
    );
    final backPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
          Colors.black.withValues(alpha: isDark ? 0.34 : 0.09),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(backRect);
    canvas.drawRect(backRect, backPaint);

    // 2. Integrated side cheeks connected flush to the plank
    final leftCheek = RRect.fromLTRBAndCorners(
      0,
      14,
      cheekW,
      contentH + plankH,
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(2),
      bottomLeft: const Radius.circular(4),
    );
    final leftPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [cheekBase, cheekInner],
      ).createShader(leftCheek.outerRect);
    canvas.drawRRect(leftCheek, leftPaint);

    final rightCheek = RRect.fromLTRBAndCorners(
      size.width - cheekW,
      14,
      size.width,
      contentH + plankH,
      topLeft: const Radius.circular(2),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    final rightPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [cheekInner, cheekBase],
      ).createShader(rightCheek.outerRect);
    canvas.drawRRect(rightCheek, rightPaint);

    // Soft inner cheek ambient shadow onto the bay
    final leftShade = Rect.fromLTWH(cheekW, 20, 10, contentH - 20);
    canvas.drawRect(
      leftShade,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.26 : 0.08),
            Colors.transparent,
          ],
        ).createShader(leftShade),
    );
    final rightShade = Rect.fromLTWH(
      size.width - cheekW - 10,
      20,
      10,
      contentH - 20,
    );
    canvas.drawRect(
      rightShade,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.26 : 0.08),
          ],
        ).createShader(rightShade),
    );

    // 3. Soft wall drop shadow cast beneath the wooden plank
    final shadowRect = Rect.fromLTWH(
      4,
      contentH + plankH - 1,
      size.width - 8,
      11,
    );
    canvas.drawRect(
      shadowRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.48 : 0.18),
            Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(shadowRect),
    );

    // 4. Sculpted wooden plank with chamfered highlight & subtle grain lines
    final plankRect = RRect.fromLTRBAndCorners(
      0,
      contentH,
      size.width,
      contentH + plankH,
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(
      plankRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [plankTop, plankBottom],
        ).createShader(plankRect.outerRect),
    );

    // Subtle procedural horizontal wood fibers
    final grainPaint = Paint()
      ..color = (isDark ? Colors.black : const Color(0xFF7B5939)).withValues(
        alpha: isDark ? 0.18 : 0.12,
      )
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(cheekW, contentH + 4.0),
      Offset(size.width - cheekW, contentH + 4.0),
      grainPaint,
    );
    canvas.drawLine(
      Offset(cheekW + 18, contentH + 7.5),
      Offset(size.width - cheekW - 12, contentH + 7.5),
      grainPaint,
    );

    // Crisp chamfered top bevel catching light
    canvas.drawLine(
      Offset(0, contentH + 0.7),
      Offset(size.width, contentH + 0.7),
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.13 : 0.56)
        ..strokeWidth = 1.2,
    );

    // Subtle front-lip underside crease
    canvas.drawLine(
      Offset(2, contentH + plankH - 0.7),
      Offset(size.width - 2, contentH + plankH - 0.7),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.42 : 0.18)
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _ShelfBayPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _ShelfBookSlot extends ConsumerStatefulWidget {
  const _ShelfBookSlot({
    required this.book,
    required this.spineStyle,
    required this.isFaceOut,
    required this.showCovers,
    required this.selectionMode,
    required this.isSelected,
    this.isPinned = false,
    required this.leanAngle,
    required this.onTap,
    required this.onMorePressed,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final Book book;
  final SpineStyle spineStyle;
  final bool isFaceOut;
  final bool showCovers;
  final bool selectionMode;
  final bool isSelected;
  final bool isPinned;
  final double leanAngle;
  final VoidCallback onTap;
  final ValueChanged<BuildContext> onMorePressed;
  final ValueChanged<Offset>? onDragStart;
  final ValueChanged<Offset>? onDragUpdate;
  final VoidCallback? onDragEnd;

  @override
  ConsumerState<_ShelfBookSlot> createState() => _ShelfBookSlotState();
}

class _ShelfBookSlotState extends ConsumerState<_ShelfBookSlot> {
  bool _hovered = false;
  bool _pressed = false;
  bool _dragActive = false;
  Offset _longPressOrigin = Offset.zero;
  Color? _extractedColor;
  String? _extractedForPath;

  @override
  void initState() {
    super.initState();
    _maybeExtractCoverColor();
  }

  @override
  void didUpdateWidget(covariant _ShelfBookSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.coverPath != widget.book.coverPath ||
        oldWidget.spineStyle != widget.spineStyle ||
        oldWidget.showCovers != widget.showCovers) {
      _maybeExtractCoverColor();
    }
  }

  void _maybeExtractCoverColor() {
    final path = widget.book.coverPath;
    if (!widget.showCovers || path == null || path.isEmpty) {
      return;
    }
    if (_extractedForPath == path && _extractedColor != null) return;

    final extractor = ref.read(coverColorExtractorProvider);
    final cached = extractor.getCached(path);
    if (cached != null) {
      _extractedForPath = path;
      _extractedColor = cached;
      return;
    }
    _extractedForPath = path;
    extractor.extract(path).then((color) {
      if (mounted && color != null && _extractedForPath == path) {
        setState(() => _extractedColor = color);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final book = widget.book;
    final basePalette = SpinePalette.forBook(book, isDark: isDark);
    final coverHue = _extractedColor ?? basePalette.bg;
    final progress = bookProgressRatio(book);

    final targetW = widget.isFaceOut
        ? SpineShelfLayout.faceOutWidth
        : SpineShelfLayout.spineWidthFor(book);
    final targetH = widget.isFaceOut
        ? SpineShelfLayout.faceOutHeight
        : SpineShelfLayout.spineHeightFor(book);

    final liftY = disableAnim
        ? 0.0
        : (_pressed ? -8.0 : (_hovered ? -5.0 : 0.0));
    final lean = disableAnim || widget.isFaceOut ? 0.0 : widget.leanAngle;

    final hasCoverFile =
        widget.showCovers &&
        book.coverPath != null &&
        book.coverPath!.isNotEmpty;

    return Tooltip(
      message: book.title,
      waitDuration: const Duration(milliseconds: 600),
      child: Transform(
        alignment: isRtl ? Alignment.bottomLeft : Alignment.bottomRight,
        transform: Matrix4.rotationZ(lean),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: disableAnim ? Duration.zero : AppDesignTokens.normal,
            curve: AppDesignTokens.springOut,
            transform: Matrix4.translationValues(0, liftY, 0),
            width: targetW,
            height: targetH,
            decoration: BoxDecoration(
              color: coverHue,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(widget.isFaceOut ? 8 : 5),
                bottom: const Radius.circular(2),
              ),
              border: widget.isSelected
                  ? Border.all(color: Colors.white, width: 2.2)
                  : Border.all(
                      color: Colors.black.withValues(
                        alpha: widget.isFaceOut ? 0.16 : 0.10,
                      ),
                      width: 0.7,
                    ),
              boxShadow: widget.isFaceOut || _hovered || _pressed
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.44 : 0.20,
                        ),
                        blurRadius: widget.isFaceOut ? 14 : 9,
                        offset: Offset(0, widget.isFaceOut ? 5 : 3),
                      ),
                    ]
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.isFaceOut
                ? _buildFaceOut(context, book, progress)
                : _buildStyledSpine(
                    context: context,
                    book: book,
                    basePalette: basePalette,
                    coverHue: coverHue,
                    width: targetW,
                    progress: progress,
                    hasCoverFile: hasCoverFile,
                    isDark: isDark,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildFaceOut(BuildContext context, Book book, double progress) {
    final percent = (progress * 100).round();
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          onLongPress: () {
            HapticFeedback.lightImpact();
            widget.onMorePressed(context);
          },
          child: BookCoverImage(
            title: book.title,
            coverPath: book.coverPath,
            borderRadius: 0,
            showSpine: true,
          ),
        ),
        PositionedDirectional(
          top: 6,
          end: 6,
          child: Builder(
            builder: (btnCtx) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                widget.onMorePressed(btnCtx);
              },
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.56),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                    width: 0.75,
                  ),
                ),
                child: const Icon(
                  Icons.more_horiz_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        if (percent >= 2)
          PositionedDirectional(
            bottom: 6,
            start: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.64),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$percent%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStyledSpine({
    required BuildContext context,
    required Book book,
    required SpinePalette basePalette,
    required Color coverHue,
    required double width,
    required double progress,
    required bool hasCoverFile,
    required bool isDark,
  }) {
    final style = widget.spineStyle;
    final linenBg = isDark ? const Color(0xFF2B2926) : const Color(0xFFEFE8DA);
    final linenFg = isDark ? const Color(0xFFEDE7DC) : const Color(0xFF26221C);

    final Widget content = switch (style) {
      SpineStyle.coverColor => _buildCoverColorOrFrosted(
        bg: coverHue,
        fg: const Color(0xFFFAF6EE),
        stripe: const Color(0xFFE6D4B8),
        book: book,
        width: width,
        progress: progress,
        frosted: false,
      ),
      SpineStyle.frostedWash => _buildCoverColorOrFrosted(
        bg: coverHue,
        fg: const Color(0xFFFAF6EE),
        stripe: const Color(0xFFE6D4B8),
        book: book,
        width: width,
        progress: progress,
        frosted: hasCoverFile,
      ),
      SpineStyle.linenSeries => _buildLinenSeries(
        book: book,
        bg: linenBg,
        fg: linenFg,
        accent: coverHue,
        width: width,
        progress: progress,
      ),
      SpineStyle.classicLeather => _buildClassicLeather(
        book: book,
        coverHue: hasCoverFile ? coverHue : basePalette.bg,
        hasCoverFile: hasCoverFile,
        width: width,
        progress: progress,
      ),
      SpineStyle.sewnArchive => _buildSewnArchive(
        book: book,
        bg: linenBg,
        fg: linenFg,
        width: width,
        progress: progress,
      ),
      SpineStyle.halfCloth => _buildHalfCloth(
        book: book,
        topColor: coverHue,
        bottomBg: linenBg,
        fg: linenFg,
        width: width,
        progress: progress,
      ),
    };

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(),
              (instance) {
                instance.onTapDown = (_) {
                  if (mounted) setState(() => _pressed = true);
                };
                instance.onTapUp = (_) {
                  if (mounted) setState(() => _pressed = false);
                };
                instance.onTapCancel = () {
                  if (mounted) setState(() => _pressed = false);
                };
                instance.onTap = widget.onTap;
              },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 240),
              ),
              (instance) {
                instance
                  ..onLongPressStart = (details) {
                    _longPressOrigin = details.globalPosition;
                    _dragActive = false;
                    HapticFeedback.selectionClick();
                  }
                  ..onLongPressMoveUpdate = (details) {
                    if (widget.selectionMode || widget.onDragStart == null) {
                      return;
                    }
                    if (!_dragActive) {
                      final delta =
                          (details.globalPosition - _longPressOrigin).distance;
                      if (delta > 8.0) {
                        _dragActive = true;
                        widget.onDragStart!(details.globalPosition);
                      }
                    }
                  }
                  ..onLongPressEnd = (_) {
                    if (mounted) setState(() => _pressed = false);
                    if (!_dragActive) {
                      HapticFeedback.lightImpact();
                      widget.onMorePressed(context);
                    }
                    _dragActive = false;
                  }
                  ..onLongPressCancel = () {
                    _dragActive = false;
                    if (mounted) setState(() => _pressed = false);
                  };
              },
            ),
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          content,
          // Soft universal cloth sheen (classic leather draws its own
          // cylindrical lighting + French groove hinges for realism).
          if (style != SpineStyle.classicLeather)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.02),
                      Colors.black.withValues(alpha: 0.10),
                    ],
                    stops: const [0.0, 0.35, 1.0],
                  ),
                ),
              ),
            ),
          // Minimalist favorite notch
          if (book.isFavorite && !widget.selectionMode)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 9,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFD1A9),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          // Subtle warm brass pin dot for pinned books
          if (widget.isPinned && !widget.selectionMode)
            Positioned(
              top: 5,
              right: 4,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8C273),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.45),
                    width: 0.7,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 2,
                      offset: const Offset(0, 0.8),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.selectionMode)
            Positioned(
              top: 7,
              left: 0,
              right: 0,
              child: Center(
                child: CircularCheckToggle(
                  selected: widget.isSelected,
                  overlayStyle: true,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _verticalTitle(
    Book book,
    Color color,
    double width, {
    int? maxLinesOverride,
    double? fontSizeOverride,
    List<Shadow>? shadows,
  }) {
    return RotatedBox(
      quarterTurns: 3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text(
          book.title,
          maxLines: maxLinesOverride ?? (width >= 48 ? 2 : 1),
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: color,
            fontSize: fontSizeOverride ?? (width >= 48 ? 10.6 : 9.9),
            fontWeight: FontWeight.w700,
            height: 1.15,
            shadows: shadows,
          ),
        ),
      ),
    );
  }

  Widget _progressBar(double progress, Color track, Color fill) {
    if (progress < 0.02) return const SizedBox.shrink();
    return Positioned(
      left: 4,
      right: 4,
      bottom: 5,
      child: Container(
        height: 2.8,
        decoration: BoxDecoration(
          color: track,
          borderRadius: BorderRadius.circular(3),
        ),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: progress.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverColorOrFrosted({
    required Color bg,
    required Color fg,
    required Color stripe,
    required Book book,
    required double width,
    required double progress,
    required bool frosted,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        if (frosted && book.coverPath != null) ...[
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
            child: Image.file(
              File(book.coverPath!),
              fit: BoxFit.cover,
              cacheWidth: 100,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, _, _) => ColoredBox(color: bg),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.40),
                  Colors.black.withValues(alpha: 0.64),
                ],
              ),
            ),
          ),
        ],
        if (!widget.selectionMode)
          Positioned(
            top: 12,
            left: 5,
            right: 5,
            child: Container(
              height: 1.2,
              color: stripe.withValues(alpha: 0.56),
            ),
          ),
        Positioned(
          bottom: 16,
          left: 5,
          right: 5,
          child: Container(height: 1.2, color: stripe.withValues(alpha: 0.52)),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 20,
          bottom: 22,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.24), stripe),
      ],
    );
  }

  Widget _buildLinenSeries({
    required Book book,
    required Color bg,
    required Color fg,
    required Color accent,
    required double width,
    required double progress,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 13,
          child: ColoredBox(color: accent),
        ),
        Positioned(
          bottom: 10,
          left: 5,
          right: 5,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 20,
          bottom: 20,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.14), accent),
      ],
    );
  }

  Widget _buildClassicLeather({
    required Book book,
    required Color coverHue,
    required bool hasCoverFile,
    required double width,
    required double progress,
  }) {
    const gold = Color(0xFFE2C17A);
    const brightGold = Color(0xFFF6E3B4);
    final leatherBase = CoverColorExtractor.leatherToneFrom(coverHue);
    final leatherDark = Color.lerp(leatherBase, Colors.black, 0.34)!;
    final leatherHighlight = Color.lerp(leatherBase, Colors.white, 0.14)!;
    final plateColor = CoverColorExtractor.titlePlateColorFor(leatherBase);

    Widget raisedCord({double? top, double? bottom}) => Positioned(
      top: top,
      bottom: bottom,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: SizedBox(
          height: 10,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Flanking gold fillet above cord
              Positioned(
                top: 0,
                left: 5,
                right: 5,
                child: Container(
                  height: 0.75,
                  color: gold.withValues(alpha: 0.44),
                ),
              ),
              // Sculpted raised leather cord
              Container(
                height: 5.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.24),
                      Colors.white.withValues(alpha: 0.06),
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.56),
                    ],
                    stops: const [0.0, 0.28, 0.65, 1.0],
                  ),
                  border: Border(
                    top: BorderSide(
                      color: gold.withValues(alpha: 0.58),
                      width: 0.75,
                    ),
                    bottom: BorderSide(
                      color: Colors.black.withValues(alpha: 0.45),
                      width: 0.7,
                    ),
                  ),
                ),
              ),
              // Flanking gold fillet below cord
              Positioned(
                bottom: 0,
                left: 5,
                right: 5,
                child: Container(
                  height: 0.75,
                  color: gold.withValues(alpha: 0.34),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final topCordOffset = widget.selectionMode ? 24.0 : 12.0;
    final bottomCordOffset = book.pageCount > 0 ? 18.0 : 11.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Rich dyed leather base gradient derived from the real cover hue
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [leatherHighlight, leatherBase, leatherDark],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
        ),

        // 2. Cover-infused subtle pressed imprint beneath the leather grain
        if (hasCoverFile && book.coverPath != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.26,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[
                    0.54,
                    0.36,
                    0.12,
                    0,
                    6,
                    0.42,
                    0.38,
                    0.12,
                    0,
                    2,
                    0.26,
                    0.24,
                    0.16,
                    0,
                    -4,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 0.7, sigmaY: 0.7),
                    child: Image.file(
                      File(book.coverPath!),
                      fit: BoxFit.cover,
                      cacheWidth: 100,
                      filterQuality: FilterQuality.low,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 3. Deterministic pebbled leather grain (zero heavy image assets)
        IgnorePointer(
          child: CustomPaint(painter: _LeatherGrainPainter(seed: book.id)),
        ),

        // 4. Rounded spine cylindrical lighting + French groove hinges
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.black.withValues(alpha: 0.46),
                  Colors.white.withValues(alpha: 0.11),
                  Colors.white.withValues(alpha: 0.18),
                  Colors.white.withValues(alpha: 0.03),
                  Colors.black.withValues(alpha: 0.16),
                  Colors.black.withValues(alpha: 0.46),
                ],
                stops: const [0.0, 0.14, 0.26, 0.48, 0.76, 1.0],
              ),
            ),
          ),
        ),
        IgnorePointer(child: CustomPaint(painter: _FrenchGroovePainter())),

        // 5. Woven silk headband at top crown
        Positioned(
          top: 0,
          left: 5,
          right: 5,
          height: 4,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _HeadbandPainter(
                threadA: brightGold,
                threadB: Color.lerp(
                  leatherBase,
                  const Color(0xFF7B2E26),
                  0.55,
                )!,
              ),
            ),
          ),
        ),

        // 6. Sculpted raised cords framing a spacious central title bay
        if (!widget.selectionMode) raisedCord(top: topCordOffset),
        raisedCord(bottom: bottomCordOffset),

        // 7. Spacious double-gilt Morocco title plate so full names read cleanly
        Positioned.fill(
          top: widget.selectionMode ? 30 : topCordOffset + 13,
          bottom: bottomCordOffset + 13,
          left: 5,
          right: 5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color.lerp(plateColor, Colors.black, 0.28)!,
                  Color.lerp(plateColor, Colors.white, 0.08)!,
                  Color.lerp(plateColor, Colors.black, 0.26)!,
                ],
                stops: const [0.0, 0.34, 1.0],
              ),
              borderRadius: BorderRadius.circular(2.5),
              border: Border.all(
                color: gold.withValues(alpha: 0.80),
                width: 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.40),
                  blurRadius: 2.5,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1.5),
                border: Border.all(
                  color: gold.withValues(alpha: 0.34),
                  width: 0.6,
                ),
              ),
              child: Center(
                child: _verticalTitle(
                  book,
                  brightGold,
                  width,
                  maxLinesOverride: width >= 43 ? 2 : 1,
                  fontSizeOverride: width >= 48
                      ? 10.2
                      : (width >= 42 ? 9.5 : 8.9),
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.78),
                      offset: const Offset(0, 0.9),
                      blurRadius: 1.2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // 8. Quiet gilt catalog page count in foot bay
        if (book.pageCount > 0)
          Positioned(
            bottom: progress >= 0.02 ? 8 : 5,
            left: 2,
            right: 2,
            child: Text(
              '${book.pageCount}',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 8.2,
                fontWeight: FontWeight.w700,
                color: brightGold.withValues(alpha: 0.76),
              ),
            ),
          ),
        _progressBar(progress, brightGold.withValues(alpha: 0.20), gold),
      ],
    );
  }

  Widget _buildSewnArchive({
    required Book book,
    required Color bg,
    required Color fg,
    required double width,
    required double progress,
  }) {
    final stitchColor = const Color(0xFF7B4F32).withValues(alpha: 0.45);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: bg),
        if (!widget.selectionMode) ...[
          Positioned(
            top: 16,
            left: 5,
            right: 5,
            child: _DashedRule(color: stitchColor),
          ),
          Positioned(
            top: 22,
            left: 5,
            right: 5,
            child: _DashedRule(color: stitchColor),
          ),
        ],
        Positioned(
          bottom: 26,
          left: 5,
          right: 5,
          child: _DashedRule(color: stitchColor),
        ),
        Positioned.fill(
          top: widget.selectionMode ? 32 : 28,
          bottom: 32,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        if (book.pageCount > 0)
          Positioned(
            bottom: 9,
            left: 2,
            right: 2,
            child: Text(
              '${book.pageCount}',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: fg.withValues(alpha: 0.62),
              ),
            ),
          ),
        _progressBar(progress, fg.withValues(alpha: 0.14), stitchColor),
      ],
    );
  }

  Widget _buildHalfCloth({
    required Book book,
    required Color topColor,
    required Color bottomBg,
    required Color fg,
    required double width,
    required double progress,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Expanded(flex: 34, child: ColoredBox(color: topColor)),
            Container(height: 2, color: const Color(0xFFC8A26D)),
            Expanded(flex: 66, child: ColoredBox(color: bottomBg)),
          ],
        ),
        Positioned.fill(
          top: 62,
          bottom: 16,
          child: Center(child: _verticalTitle(book, fg, width)),
        ),
        _progressBar(progress, fg.withValues(alpha: 0.14), topColor),
      ],
    );
  }
}

class _DashedRule extends StatelessWidget {
  const _DashedRule({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final count = (constraints.maxWidth / 5).floor().clamp(2, 16);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: 2.5, height: 1.2, color: color),
          ),
        );
      },
    );
  }
}

class _LeatherGrainPainter extends CustomPainter {
  const _LeatherGrainPainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed * 499 + 13);
    final lightDot = Paint()..color = Colors.white.withValues(alpha: 0.055);
    final darkDot = Paint()..color = Colors.black.withValues(alpha: 0.11);
    final count = ((size.width * size.height) / 52).round().clamp(36, 170);
    for (var i = 0; i < count; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      final r = 0.45 + rng.nextDouble() * 0.55;
      canvas.drawCircle(Offset(dx, dy), r, i.isEven ? darkDot : lightDot);
    }
  }

  @override
  bool shouldRepaint(covariant _LeatherGrainPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

class _FrenchGroovePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()
      ..color = Colors.black.withValues(alpha: 0.36)
      ..strokeWidth = 0.9;
    final light = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;

    // Left groove
    canvas.drawLine(Offset(3.5, 0), Offset(3.5, size.height), dark);
    canvas.drawLine(Offset(4.5, 0), Offset(4.5, size.height), light);

    // Right groove
    canvas.drawLine(
      Offset(size.width - 3.5, 0),
      Offset(size.width - 3.5, size.height),
      dark,
    );
    canvas.drawLine(
      Offset(size.width - 4.5, 0),
      Offset(size.width - 4.5, size.height),
      light,
    );
  }

  @override
  bool shouldRepaint(covariant _FrenchGroovePainter oldDelegate) => false;
}

class _HeadbandPainter extends CustomPainter {
  const _HeadbandPainter({required this.threadA, required this.threadB});
  final Color threadA;
  final Color threadB;

  @override
  void paint(Canvas canvas, Size size) {
    final paintA = Paint()..color = threadA.withValues(alpha: 0.92);
    final paintB = Paint()..color = threadB.withValues(alpha: 0.95);
    const step = 2.6;
    var index = 0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, step, size.height),
        index.isEven ? paintA : paintB,
      );
      index++;
    }
    // Soft bottom shadow grounding headband onto leather
    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.48);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 0.8, size.width, 0.8),
      shadow,
    );
  }

  @override
  bool shouldRepaint(covariant _HeadbandPainter oldDelegate) =>
      oldDelegate.threadA != threadA || oldDelegate.threadB != threadB;
}

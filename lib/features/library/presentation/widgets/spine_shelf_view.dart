import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/presentation/widgets/spine/shelf_book_slot.dart';
import 'package:raff/features/library/presentation/widgets/spine/spine_painters.dart';
import 'package:raff/features/library/presentation/widgets/spine/spine_shelf_layout.dart';

export 'spine/spine_shelf_layout.dart';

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
                          painter: ShelfBayPainter(isDark: isDark),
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
                        child: ShelfBookSlot(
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
                              child: ShelfBookSlot(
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

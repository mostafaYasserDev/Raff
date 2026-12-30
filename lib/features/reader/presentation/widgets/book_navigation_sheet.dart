import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/quotes/presentation/quote_card_studio_screen.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';

/// Unified 3-tab floating popover inside the Reader.
/// Watches live Drift streams for highlights & bookmarks so deletes reflect
/// immediately, and displays an inline Undo banner directly inside the popover
/// (never hidden behind the modal barrier!).
class BookNavigationSheet extends ConsumerStatefulWidget {
  const BookNavigationSheet({
    super.key,
    required this.bookId,
    required this.outline,
    required this.totalPages,
    required this.onJumpToPage,
    required this.onJumpToDest,
    this.initialTabIndex = 0,
  });

  final int bookId;
  final List<PdfOutlineNode> outline;
  final int totalPages;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<PdfDest> onJumpToDest;
  final int initialTabIndex;

  @override
  ConsumerState<BookNavigationSheet> createState() =>
      _BookNavigationSheetState();
}

class _BookNavigationSheetState extends ConsumerState<BookNavigationSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _inlineToastMessage;
  VoidCallback? _inlineUndoAction;
  Timer? _inlineToastTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _inlineToastTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _showInlineUndo(String message, VoidCallback onUndo) {
    _inlineToastTimer?.cancel();
    setState(() {
      _inlineToastMessage = message;
      _inlineUndoAction = onUndo;
    });
    _inlineToastTimer = Timer(AppDesignTokens.undoGrace, () {
      if (mounted) {
        setState(() {
          _inlineToastMessage = null;
          _inlineUndoAction = null;
        });
      }
    });
  }

  void _dismissInlineToast() {
    _inlineToastTimer?.cancel();
    setState(() {
      _inlineToastMessage = null;
      _inlineUndoAction = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final highlights =
        ref.watch(bookHighlightsProvider(widget.bookId)).asData?.value ??
        const <Highlight>[];
    final bookmarks =
        ref.watch(bookBookmarksProvider(widget.bookId)).asData?.value ??
        const <Bookmark>[];

    final headerTitle = switch (_tabController.index) {
      0 => s.tabHighlights,
      1 => s.tabBookmarks,
      _ => s.tableOfContents,
    };

    final popHeight = (MediaQuery.sizeOf(context).height * 0.62).clamp(
      320.0,
      500.0,
    );

    return SizedBox(
      height: popHeight,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    headerTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.close,
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppDesignTokens.subtleBorder(theme),
                width: 0.7,
              ),
            ),
            child: TabBar(
              controller: _tabController,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              indicator: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppDesignTokens.subtleBorder(theme),
                  width: 0.7,
                ),
              ),
              labelColor: theme.colorScheme.primary,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
              unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
              unselectedLabelStyle: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
              ),
              tabs: [
                Tab(
                  height: 32,
                  child: Text(
                    '${s.tabHighlights} (${highlights.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tab(
                  height: 32,
                  child: Text(
                    '${s.tabBookmarks} (${bookmarks.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tab(
                  height: 32,
                  child: Text(
                    s.tableOfContents,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _HighlightsList(
                  highlights: highlights,
                  totalPages: widget.totalPages,
                  onJump: (p) {
                    Navigator.pop(context);
                    widget.onJumpToPage(p);
                  },
                  onShareQuote: (h) async {
                    final book = await ref
                        .read(libraryRepositoryProvider)
                        .watchBook(widget.bookId)
                        .first;
                    if (!context.mounted || book == null) return;
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute(
                        builder: (_) => QuoteCardStudioScreen(
                          quoteText: h.selectedText,
                          bookTitle: book.title,
                          author: book.author,
                          pageNumber: h.pageNumber,
                          filePath: book.filePath,
                          coverPath: book.coverPath,
                          normRects: QuoteClipService.parseNormalizedRects(
                            h.rectsJson,
                          ),
                          highlightColorHex: h.colorHex,
                        ),
                      ),
                    );
                  },
                  onDelete: (h) async {
                    final repo = ref.read(libraryRepositoryProvider);
                    await repo.deleteHighlight(h.id);
                    if (!mounted) return;
                    _showInlineUndo(s.highlightRemoved, () async {
                      _dismissInlineToast();
                      await repo.restoreHighlight(h);
                    });
                  },
                ),
                _BookmarksList(
                  bookmarks: bookmarks,
                  totalPages: widget.totalPages,
                  onJump: (p) {
                    Navigator.pop(context);
                    widget.onJumpToPage(p);
                  },
                  onDelete: (bm) async {
                    final repo = ref.read(libraryRepositoryProvider);
                    await repo.deleteBookmark(bm.id);
                    if (!mounted) return;
                    _showInlineUndo(s.bookmarkRemoved, () async {
                      _dismissInlineToast();
                      await repo.restoreBookmark(bm);
                    });
                  },
                ),
                _OutlineList(
                  nodes: widget.outline,
                  onJumpDest: (dest) {
                    Navigator.pop(context);
                    widget.onJumpToDest(dest);
                  },
                ),
              ],
            ),
          ),
          AnimatedCollapse(
            visible: _inlineToastMessage != null,
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF2B2A27)
                    : const Color(0xFF23211E),
                borderRadius: BorderRadius.circular(
                  AppDesignTokens.radiusSnack,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _inlineToastMessage ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (_inlineUndoAction != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFFF2D06B),
                      ),
                      onPressed: _inlineUndoAction,
                      child: Text(s.undo),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightsList extends StatelessWidget {
  const _HighlightsList({
    required this.highlights,
    required this.totalPages,
    required this.onJump,
    required this.onShareQuote,
    required this.onDelete,
  });

  final List<Highlight> highlights;
  final int totalPages;
  final ValueChanged<int> onJump;
  final ValueChanged<Highlight> onShareQuote;
  final ValueChanged<Highlight> onDelete;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    if (highlights.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            s.emptyHighlights,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: highlights.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final h = highlights[index];
        final color = AppColors.fromHex(h.colorHex);
        final isFreehand = h.highlightType == 'freehand';

        return InsetGroupedCard(
          padding: const EdgeInsets.fromLTRB(11, 8, 6, 10),
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onJump(h.pageNumber),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SquircleIconBadge(
                            icon: isFreehand
                                ? Icons.brush_rounded
                                : Icons.border_color_rounded,
                            color: color,
                            size: 26,
                            iconSize: 14,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            totalPages > 0
                                ? s.pageOf(h.pageNumber, totalPages)
                                : '${h.pageNumber}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.isArabic ? 'بطاقة اقتباس' : 'Quote card',
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  color: theme.colorScheme.primary,
                  icon: const Icon(Icons.format_quote_rounded),
                  onPressed: () => onShareQuote(h),
                ),
                IconButton(
                  tooltip: s.delete,
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  color: AppDesignTokens.softDestructiveFg(theme),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => onDelete(h),
                ),
              ],
            ),
            if (h.selectedText.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 5, top: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onJump(h.pageNumber),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(9),
                      border: BorderDirectional(
                        start: BorderSide(color: color, width: 3),
                      ),
                    ),
                    child: Text(
                      h.selectedText,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            if (h.note != null && h.note!.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                h.note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _BookmarksList extends StatelessWidget {
  const _BookmarksList({
    required this.bookmarks,
    required this.totalPages,
    required this.onJump,
    required this.onDelete,
  });

  final List<Bookmark> bookmarks;
  final int totalPages;
  final ValueChanged<int> onJump;
  final ValueChanged<Bookmark> onDelete;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    if (bookmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            s.emptyBookmarks,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        return InsetGroupedCard(
          children: [
            Row(
              children: [
                Expanded(
                  child: InsetGroupedTile(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    leading: SquircleIconBadge(
                      icon: Icons.bookmark_rounded,
                      color: theme.colorScheme.secondary,
                      size: 30,
                      iconSize: 16,
                    ),
                    title: Text(
                      totalPages > 0
                          ? s.pageOf(bm.pageNumber, totalPages)
                          : '${bm.pageNumber}',
                    ),
                    subtitle: bm.note != null && bm.note!.isNotEmpty
                        ? Text(
                            bm.note!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          )
                        : null,
                    onTap: () => onJump(bm.pageNumber),
                  ),
                ),
                IconButton(
                  tooltip: s.delete,
                  visualDensity: VisualDensity.compact,
                  iconSize: 17,
                  color: AppDesignTokens.softDestructiveFg(theme),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => onDelete(bm),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _OutlineFlatEntry {
  const _OutlineFlatEntry({required this.node, required this.depth});
  final PdfOutlineNode node;
  final int depth;
}

class _OutlineList extends StatelessWidget {
  const _OutlineList({required this.nodes, required this.onJumpDest});

  final List<PdfOutlineNode> nodes;
  final ValueChanged<PdfDest> onJumpDest;

  List<_OutlineFlatEntry> _flatten(List<PdfOutlineNode> roots) {
    final result = <_OutlineFlatEntry>[];
    final stack = <(PdfOutlineNode, int)>[
      for (final n in roots.reversed) (n, 0),
    ];
    while (stack.isNotEmpty) {
      final (node, depth) = stack.removeLast();
      result.add(_OutlineFlatEntry(node: node, depth: depth));
      for (final child in node.children.reversed) {
        stack.add((child, depth + 1));
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    if (nodes.isEmpty) {
      return Center(child: Text(s.noOutline));
    }
    final flat = _flatten(nodes);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      itemCount: flat.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        thickness: 0.6,
        indent: 14,
        endIndent: 14,
        color: theme.colorScheme.outline.withValues(alpha: 0.4),
      ),
      itemBuilder: (context, index) {
        final entry = flat[index];
        final node = entry.node;
        final clampedDepth = math.min(entry.depth, 5);
        final tappable = node.dest != null;

        return Material(
          color: theme.colorScheme.surface,
          child: InsetGroupedTile(
            padding: EdgeInsetsDirectional.fromSTEB(
              12.0 + clampedDepth * 12.0,
              10,
              12,
              10,
            ),
            title: Text(
              node.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: entry.depth == 0
                    ? FontWeight.w700
                    : FontWeight.w500,
                fontSize: 13,
                color: tappable
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            trailing: node.dest?.pageNumber != null
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${node.dest!.pageNumber}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  )
                : null,
            onTap: tappable ? () => onJumpDest(node.dest!) : null,
          ),
        );
      },
    );
  }
}

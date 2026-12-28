import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/data/database/app_database.dart';

/// Unified 3-tab bottom sheet inside the Reader for effortless jumping between:
/// 1. Highlights (text + freehand)
/// 2. Bookmarks
/// 3. Table of Contents (Outline)
class BookNavigationSheet extends StatelessWidget {
  const BookNavigationSheet({
    super.key,
    required this.outline,
    required this.bookmarks,
    required this.highlights,
    required this.totalPages,
    required this.onJumpToPage,
    required this.onJumpToDest,
    required this.onDeleteBookmark,
    required this.onDeleteHighlight,
    this.initialTabIndex = 0,
  });

  final List<PdfOutlineNode> outline;
  final List<Bookmark> bookmarks;
  final List<Highlight> highlights;
  final int totalPages;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<PdfDest> onJumpToDest;
  final ValueChanged<int> onDeleteBookmark;
  final ValueChanged<int> onDeleteHighlight;
  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      initialIndex: initialTabIndex,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (ctx, scrollController) {
          return Column(
            children: [
              TabBar(
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                indicatorColor: theme.colorScheme.primary,
                tabs: [
                  Tab(text: '${s.tabHighlights} (${highlights.length})'),
                  Tab(text: '${s.tabBookmarks} (${bookmarks.length})'),
                  Tab(text: s.tableOfContents),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: TabBarView(
                  children: [
                    _HighlightsList(
                      highlights: highlights,
                      totalPages: totalPages,
                      scrollController: scrollController,
                      onJump: (p) {
                        Navigator.pop(ctx);
                        onJumpToPage(p);
                      },
                      onDelete: onDeleteHighlight,
                    ),
                    _BookmarksList(
                      bookmarks: bookmarks,
                      totalPages: totalPages,
                      scrollController: scrollController,
                      onJump: (p) {
                        Navigator.pop(ctx);
                        onJumpToPage(p);
                      },
                      onDelete: onDeleteBookmark,
                    ),
                    _OutlineList(
                      nodes: outline,
                      scrollController: scrollController,
                      onJumpDest: (dest) {
                        Navigator.pop(ctx);
                        onJumpToDest(dest);
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HighlightsList extends StatelessWidget {
  const _HighlightsList({
    required this.highlights,
    required this.totalPages,
    required this.scrollController,
    required this.onJump,
    required this.onDelete,
  });

  final List<Highlight> highlights;
  final int totalPages;
  final ScrollController scrollController;
  final ValueChanged<int> onJump;
  final ValueChanged<int> onDelete;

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
      controller: scrollController,
      padding: const EdgeInsets.all(14),
      itemCount: highlights.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final h = highlights[index];
        final color = AppColors.fromHex(h.colorHex);
        final isFreehand = h.highlightType == 'freehand';

        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onJump(h.pageNumber),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isFreehand
                            ? Icons.brush_rounded
                            : Icons.border_color_rounded,
                        size: 15,
                        color: color,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        totalPages > 0
                            ? s.pageOf(h.pageNumber, totalPages)
                            : '${h.pageNumber}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () => onDelete(h.id),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(8),
                      border: BorderDirectional(
                        start: BorderSide(color: color, width: 3),
                      ),
                    ),
                    child: Text(
                      h.selectedText,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  if (h.note != null && h.note!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      h.note!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BookmarksList extends StatelessWidget {
  const _BookmarksList({
    required this.bookmarks,
    required this.totalPages,
    required this.scrollController,
    required this.onJump,
    required this.onDelete,
  });

  final List<Bookmark> bookmarks;
  final int totalPages;
  final ScrollController scrollController;
  final ValueChanged<int> onJump;
  final ValueChanged<int> onDelete;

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
      controller: scrollController,
      padding: const EdgeInsets.all(14),
      itemCount: bookmarks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        return Card(
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            leading: Icon(
              Icons.bookmark_rounded,
              color: theme.colorScheme.secondary,
            ),
            title: Text(
              totalPages > 0
                  ? s.pageOf(bm.pageNumber, totalPages)
                  : '${bm.pageNumber}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: bm.note != null && bm.note!.isNotEmpty
                ? Text(
                    bm.note!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  )
                : null,
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              onPressed: () => onDelete(bm.id),
            ),
            onTap: () => onJump(bm.pageNumber),
          ),
        );
      },
    );
  }
}

class _OutlineList extends StatelessWidget {
  const _OutlineList({
    required this.nodes,
    required this.scrollController,
    required this.onJumpDest,
  });

  final List<PdfOutlineNode> nodes;
  final ScrollController scrollController;
  final ValueChanged<PdfDest> onJumpDest;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    if (nodes.isEmpty) {
      return Center(child: Text(s.noOutline));
    }
    return ListView(
      controller: scrollController,
      children: _buildTiles(context, nodes, 0),
    );
  }

  List<Widget> _buildTiles(
    BuildContext context,
    List<PdfOutlineNode> list,
    int depth,
  ) {
    final widgets = <Widget>[];
    for (final node in list) {
      widgets.add(
        ListTile(
          contentPadding: EdgeInsetsDirectional.only(
            start: 16.0 + depth * 18.0,
            end: 16,
          ),
          title: Text(
            node.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: node.dest?.pageNumber != null
              ? Text(
                  '${node.dest!.pageNumber}',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : null,
          onTap: node.dest == null ? null : () => onJumpDest(node.dest!),
        ),
      );
      if (node.children.isNotEmpty) {
        widgets.addAll(_buildTiles(context, node.children, depth + 1));
      }
    }
    return widgets;
  }
}

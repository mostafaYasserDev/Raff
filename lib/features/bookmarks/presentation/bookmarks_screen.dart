import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/adaptive_shell.dart';
import 'package:raff/core/widgets/empty_state_view.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/library/presentation/widgets/book_grid_card.dart';
import 'package:raff/features/quotes/presentation/quote_card_studio_screen.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';
import 'package:raff/features/reader/presentation/reader_screen.dart';

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            s.navSaved,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFeatures: AppTheme.swashFeatures,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppDesignTokens.subtleBorder(theme),
                  width: 0.7,
                ),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppDesignTokens.subtleBorder(theme),
                    width: 0.7,
                  ),
                ),
                labelColor: theme.colorScheme.primary,
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                unselectedLabelStyle: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(height: 34, text: s.tabHighlights),
                  Tab(height: 34, text: s.tabBookmarks),
                ],
              ),
            ),
          ),
        ),
        body: const TabBarView(children: [_HighlightsTab(), _BookmarksTab()]),
      ),
    );
  }
}

class _HighlightsTab extends ConsumerWidget {
  const _HighlightsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final highlightsAsync = ref.watch(allHighlightsProvider);

    return highlightsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('$err')),
      data: (items) {
        if (items.isEmpty) {
          return EmptyStateView(
            icon: Icons.border_color_outlined,
            title: s.tabHighlights,
            subtitle: s.emptyHighlights,
          );
        }
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            AdaptiveShell.bottomClearance(context),
          ),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final h = item.highlight;
            final color = AppColors.fromHex(h.colorHex);

            return StaggeredEntrance(
              key: ValueKey('sh-${h.id}'),
              index: index,
              child: InsetGroupedCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ReaderScreen(
                                  bookId: item.book.id,
                                  initialPageOverride: h.pageNumber,
                                ),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              SquircleIconBadge(
                                icon: h.highlightType == 'freehand'
                                    ? Icons.brush_rounded
                                    : Icons.border_color_rounded,
                                color: color,
                                size: 30,
                                iconSize: 15,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.book.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                    ),
                                    Text(
                                      item.book.pageCount > 0
                                          ? s.pageOf(
                                              h.pageNumber,
                                              item.book.pageCount,
                                            )
                                          : '${h.pageNumber}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: s.isArabic ? 'بطاقة اقتباس' : 'Quote card',
                        iconSize: 19,
                        color: theme.colorScheme.primary,
                        icon: const Icon(Icons.format_quote_rounded),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => QuoteCardStudioScreen(
                                quoteText: h.selectedText,
                                bookTitle: item.book.title,
                                author: item.book.author,
                                pageNumber: h.pageNumber,
                                filePath: item.book.filePath,
                                coverPath: item.book.coverPath,
                                normRects:
                                    QuoteClipService.parseNormalizedRects(
                                      h.rectsJson,
                                    ),
                                highlightColorHex: h.colorHex,
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        tooltip: s.delete,
                        iconSize: 18,
                        color: AppDesignTokens.softDestructiveFg(theme),
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          final repo = ref.read(libraryRepositoryProvider);
                          await repo.deleteHighlight(h.id);
                          if (!context.mounted) return;
                          appSnack(
                            context,
                            s.highlightRemoved,
                            actionLabel: s.undo,
                            onAction: () => repo.restoreHighlight(h),
                          );
                        },
                      ),
                    ],
                  ),
                  if (h.selectedText.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ReaderScreen(
                                bookId: item.book.id,
                                initialPageOverride: h.pageNumber,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                            border: BorderDirectional(
                              start: BorderSide(color: color, width: 3.2),
                            ),
                          ),
                          child: Text(
                            h.selectedText,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (h.note != null && h.note!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      h.note!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final bookmarksAsync = ref.watch(allBookmarksProvider);

    return bookmarksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('$err')),
      data: (items) {
        if (items.isEmpty) {
          return EmptyStateView(
            icon: Icons.bookmark_border_rounded,
            title: s.tabBookmarks,
            subtitle: s.emptyBookmarks,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 112),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final bm = item.bookmark;
            return StaggeredEntrance(
              key: ValueKey('sb-${bm.id}'),
              index: index,
              child: PressableScale(
                scale: 0.982,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ReaderScreen(
                        bookId: item.book.id,
                        initialPageOverride: bm.pageNumber,
                      ),
                    ),
                  );
                },
                child: InsetGroupedCard(
                  children: [
                    InsetGroupedTile(
                      leading: SquircleIconBadge(
                        icon: Icons.bookmark_rounded,
                        color: theme.colorScheme.secondary,
                        size: 36,
                        iconSize: 19,
                      ),
                      title: Text(
                        item.book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.book.pageCount > 0
                                ? s.pageOf(bm.pageNumber, item.book.pageCount)
                                : '${bm.pageNumber}',
                          ),
                          if (bm.note != null && bm.note!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                bm.note!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      trailing: PressableScale(
                        scale: 0.88,
                        onTap: () async {
                          final repo = ref.read(libraryRepositoryProvider);
                          await repo.deleteBookmark(bm.id);
                          if (!context.mounted) return;
                          appSnack(
                            context,
                            s.bookmarkRemoved,
                            actionLabel: s.undo,
                            onAction: () => repo.restoreBookmark(bm),
                          );
                        },
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppDesignTokens.softDestructiveBg(theme),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: AppDesignTokens.softDestructiveFg(theme),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Standalone Favorites screen used by the 5-slot floating bottom bar.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.favorites,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
      ),
      body: const _FavoritesTab(),
    );
  }
}

class _FavoritesTab extends ConsumerWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final favsAsync = ref.watch(favoriteBooksProvider);

    return favsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('$err')),
      data: (books) {
        if (books.isEmpty) {
          return EmptyStateView(
            icon: Icons.favorite_border_rounded,
            title: s.tabFavorites,
            subtitle: s.emptyFavorites,
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final cols = LayoutBreakpoints.gridColumns(constraints.maxWidth);
            return GridView.builder(
              padding: EdgeInsets.fromLTRB(
                14,
                12,
                14,
                AdaptiveShell.bottomClearance(context),
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 11,
                mainAxisSpacing: 14,
                childAspectRatio: 0.56,
              ),
              itemCount: books.length,
              itemBuilder: (context, index) {
                final book = books[index];
                return BookGridCard(
                  book: book,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReaderScreen(bookId: book.id),
                      ),
                    );
                  },
                  onMorePressed: () {},
                  onMoreAnchorPressed: (anchorCtx) async {
                    final action = await showAnchoredMenu<String>(
                      rootContext: context,
                      anchorContext: anchorCtx,
                      headerTitle: book.title,
                      entries: [
                        AnchoredMenuEntry.item(
                          value: 'open',
                          label: s.continueReading,
                          icon: Icons.auto_stories_outlined,
                          iconColor: Theme.of(context).colorScheme.primary,
                        ),
                        const AnchoredMenuEntry.divider(),
                        AnchoredMenuEntry.item(
                          value: 'unfavorite',
                          label: s.removeFromFavorites,
                          icon: Icons.heart_broken_outlined,
                          isDestructive: true,
                        ),
                      ],
                    );
                    if (action == null || !context.mounted) return;
                    if (action == 'open') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ReaderScreen(bookId: book.id),
                        ),
                      );
                    } else if (action == 'unfavorite') {
                      final repo = ref.read(libraryRepositoryProvider);
                      await repo.toggleFavorite(book.id, book.isFavorite);
                      if (!context.mounted) return;
                      appSnack(
                        context,
                        s.removeFromFavorites,
                        actionLabel: s.undo,
                        onAction: () =>
                            repo.toggleFavorite(book.id, !book.isFavorite),
                      );
                    }
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

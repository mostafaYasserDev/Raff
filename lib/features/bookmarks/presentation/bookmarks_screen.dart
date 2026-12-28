import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/empty_state_view.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/library/presentation/widgets/book_grid_card.dart';
import 'package:raff/features/reader/presentation/reader_screen.dart';

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            s.navSaved,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFeatures: AppTheme.swashFeatures,
            ),
          ),
          bottom: TabBar(
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
            indicatorColor: theme.colorScheme.primary,
            tabs: [
              Tab(text: s.tabHighlights),
              Tab(text: s.tabBookmarks),
              Tab(text: s.tabFavorites),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _HighlightsTab(),
            _BookmarksTab(),
            _FavoritesTab(),
          ],
        ),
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
          padding: const EdgeInsets.all(14),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final h = item.highlight;
            final color = AppColors.fromHex(h.colorHex);

            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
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
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.book.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            s.pageOf(h.pageNumber, item.book.pageCount),
                            style: theme.textTheme.bodySmall,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            onPressed: () {
                              ref
                                  .read(libraryRepositoryProvider)
                                  .deleteHighlight(h.id);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                          border: BorderDirectional(
                            start: BorderSide(color: color, width: 3),
                          ),
                        ),
                        child: Text(
                          h.selectedText,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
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
                ),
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
          padding: const EdgeInsets.all(14),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = items[index];
            final bm = item.bookmark;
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
                  item.book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.book.pageCount > 0
                          ? s.pageOf(bm.pageNumber, item.book.pageCount)
                          : '${bm.pageNumber}',
                      style: theme.textTheme.bodySmall,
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
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  onPressed: () {
                    ref.read(libraryRepositoryProvider).deleteBookmark(bm.id);
                  },
                ),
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
              ),
            );
          },
        );
      },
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
              padding: const EdgeInsets.all(14),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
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
                  onMorePressed: () {
                    ref
                        .read(libraryRepositoryProvider)
                        .toggleFavorite(book.id, book.isFavorite);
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

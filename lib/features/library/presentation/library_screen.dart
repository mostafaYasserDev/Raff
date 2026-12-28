import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/empty_state_view.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/presentation/widgets/book_grid_card.dart';
import 'package:raff/features/library/presentation/widgets/book_list_tile.dart';
import 'package:raff/features/library/presentation/widgets/continue_reading_card.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/reader/presentation/reader_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  bool _isScanning = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openBook(Book book) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(bookId: book.id),
      ),
    );
  }

  Future<void> _showImportSheet() async {
    final s = AppStrings.of(context);
    final settings = ref.read(settingsProvider);
    final theme = Theme.of(context);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.importPdf, style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.importModeTitle,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<BookImportMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: BookImportMode.reference,
                            label: Text(s.importModeRef),
                          ),
                          ButtonSegment(
                            value: BookImportMode.copy,
                            label: Text(s.importModeCopy),
                          ),
                        ],
                        selected: {settings.importMode},
                        onSelectionChanged: (sel) {
                          ref
                              .read(settingsProvider.notifier)
                              .setImportMode(sel.first);
                          Navigator.pop(ctx);
                          _showImportSheet();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.file_open_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(s.pickFiles),
                  onTap: () {
                    Navigator.pop(ctx);
                    _runImport(() => ref
                        .read(pdfImportServiceProvider)
                        .pickAndImportFiles(
                          shelfId:
                              ref.read(libraryFilterProvider).selectedShelfId,
                        ));
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.folder_outlined,
                    color: theme.colorScheme.secondary,
                  ),
                  title: Text(s.scanFolder),
                  subtitle: settings.dedicatedFolderPath != null
                      ? Text(
                          settings.dedicatedFolderPath!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    final path = await ref
                        .read(pdfImportServiceProvider)
                        .pickDedicatedFolder();
                    if (path != null && mounted) {
                      await _runImport(() => ref
                          .read(pdfImportServiceProvider)
                          .scanDirectory(path));
                    }
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.phone_android_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  title: Text(s.scanDevice),
                  onTap: () {
                    Navigator.pop(ctx);
                    _runImport(() => ref
                        .read(pdfImportServiceProvider)
                        .scanDeviceStorage());
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _runImport(Future<ImportBatchResult> Function() action) async {
    final s = AppStrings.of(context);
    setState(() => _isScanning = true);
    try {
      final result = await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.booksAddedWithSkipped(result.added, result.skippedByFilter),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _showCreateShelfDialog() async {
    final s = AppStrings.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addShelf),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: s.shelfNameHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(s.create),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(libraryRepositoryProvider).createShelf(name);
    }
  }

  Future<void> _showShelfOptions(Shelve shelf) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(s.renameShelf),
              onTap: () async {
                Navigator.pop(ctx);
                final ctrl = TextEditingController(text: shelf.name);
                final next = await showDialog<String>(
                  context: context,
                  builder: (dctx) => AlertDialog(
                    title: Text(s.renameShelf),
                    content: TextField(controller: ctrl, autofocus: true),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dctx),
                        child: Text(s.cancel),
                      ),
                      FilledButton(
                        onPressed: () =>
                            Navigator.pop(dctx, ctrl.text.trim()),
                        child: Text(s.save),
                      ),
                    ],
                  ),
                );
                if (next != null && next.isNotEmpty) {
                  await ref
                      .read(libraryRepositoryProvider)
                      .renameShelf(shelf.id, next);
                }
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: theme.colorScheme.error,
              ),
              title: Text(
                s.deleteShelf,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dctx) => AlertDialog(
                    title: Text(s.deleteShelf),
                    content: Text(s.deleteShelfConfirm),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dctx, false),
                        child: Text(s.cancel),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                        ),
                        onPressed: () => Navigator.pop(dctx, true),
                        child: Text(s.delete),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref
                      .read(libraryRepositoryProvider)
                      .deleteShelf(shelf.id);
                  if (ref.read(libraryFilterProvider).selectedShelfId ==
                      shelf.id) {
                    ref.read(libraryFilterProvider.notifier).selectAll();
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBookMenu(Book book) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final shelves = ref.read(shelvesProvider).asData?.value ?? const [];

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Icon(
                  book.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  book.isFavorite ? s.removeFromFavorites : s.addToFavorites,
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ref
                      .read(libraryRepositoryProvider)
                      .toggleFavorite(book.id, book.isFavorite);
                },
              ),
              ListTile(
                leading: const Icon(Icons.shelves),
                title: Text(s.moveToShelf),
                onTap: () {
                  Navigator.pop(ctx);
                  _showMoveToShelfDialog([book.id], shelves,
                      currentShelfId: book.shelfId);
                },
              ),
              ListTile(
                leading: const Icon(Icons.checklist_rounded),
                title: Text(s.selectBooks),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(librarySelectionProvider.notifier).enterWith(book.id);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                ),
                title: Text(
                  s.removeFromLibrary,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDeleteBooks([book]);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMoveToShelfDialog(
    List<int> bookIds,
    List<Shelve> shelves, {
    int? currentShelfId,
  }) async {
    final s = AppStrings.of(context);
    if (shelves.isEmpty) {
      await _showCreateShelfDialog();
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(s.moveToShelf),
        children: [
          SimpleDialogOption(
            onPressed: () {
              ref
                  .read(libraryRepositoryProvider)
                  .assignShelfBatch(bookIds, null);
              ref.read(librarySelectionProvider.notifier).clear();
              Navigator.pop(ctx);
            },
            child: Text(s.noShelf),
          ),
          for (final shelf in shelves)
            SimpleDialogOption(
              onPressed: () {
                ref
                    .read(libraryRepositoryProvider)
                    .assignShelfBatch(bookIds, shelf.id);
                ref.read(librarySelectionProvider.notifier).clear();
                Navigator.pop(ctx);
              },
              child: Row(
                children: [
                  Expanded(child: Text(shelf.name)),
                  if (currentShelfId == shelf.id)
                    Icon(
                      Icons.check_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 18,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Explicit dual-option delete dialog:
  /// 1. Remove from Raff app only (keeps file on device)
  /// 2. Permanently delete book file from device storage
  Future<void> _confirmDeleteBooks(List<Book> targets) async {
    if (targets.isEmpty) return;
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                targets.length == 1
                    ? s.deleteChoiceTitle
                    : s.deleteChoiceTitleMultiple(targets.length),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.remove_circle_outline_rounded,
                    color: theme.colorScheme.secondary,
                  ),
                  title: Text(
                    s.removeFromAppOnly,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(s.removeFromAppOnlyDesc),
                  onTap: () => Navigator.pop(ctx, 'app_only'),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                color: theme.colorScheme.error.withValues(alpha: 0.08),
                child: ListTile(
                  leading: Icon(
                    Icons.delete_forever_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    s.deleteFromDevice,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  subtitle: Text(s.deleteFromDeviceDesc),
                  onTap: () => Navigator.pop(ctx, 'device'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(s.cancel),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == null) return;

    final repo = ref.read(libraryRepositoryProvider);
    final ids = targets.map((b) => b.id).toList();
    await repo.deleteBooksBatch(ids);

    for (final book in targets) {
      if (choice == 'device' || book.isCopiedLocally) {
        final f = File(book.filePath);
        if (f.existsSync()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }

    ref.read(librarySelectionProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final filter = ref.watch(libraryFilterProvider);
    final selection = ref.watch(librarySelectionProvider);
    final booksAsync = ref.watch(filteredBooksProvider);
    final allBooks = ref.watch(allBooksProvider).asData?.value ?? const [];
    final shelvesAsync = ref.watch(shelvesProvider);
    final lastRead = ref.watch(lastReadBookProvider);

    final visibleBooks = booksAsync.asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        leading: selection.isActive
            ? IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () =>
                    ref.read(librarySelectionProvider.notifier).clear(),
              )
            : null,
        title: selection.isActive
            ? Text(s.selectedCount(selection.selectedIds.length))
            : _isSearching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: s.searchBooksHint,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (v) =>
                        ref.read(libraryFilterProvider.notifier).setSearch(v),
                  )
                : const RaffLogo(size: 44, variant: RaffLogoVariant.auto),
        actions: selection.isActive
            ? [
                TextButton(
                  onPressed: () {
                    final allVisibleIds = visibleBooks.map((b) => b.id);
                    if (selection.selectedIds.length == visibleBooks.length) {
                      ref.read(librarySelectionProvider.notifier).clear();
                    } else {
                      ref
                          .read(librarySelectionProvider.notifier)
                          .selectAll(allVisibleIds);
                    }
                  },
                  child: Text(s.selectAll),
                ),
              ]
            : [
                IconButton(
                  tooltip: s.searchBooksHint,
                  icon: Icon(
                    _isSearching ? Icons.close_rounded : Icons.search_rounded,
                  ),
                  onPressed: () {
                    setState(() {
                      _isSearching = !_isSearching;
                      if (!_isSearching) {
                        _searchController.clear();
                        ref.read(libraryFilterProvider.notifier).setSearch('');
                      }
                    });
                  },
                ),
                if (allBooks.isNotEmpty)
                  IconButton(
                    tooltip: s.selectBooks,
                    icon: const Icon(Icons.checklist_rounded),
                    onPressed: () => ref
                        .read(librarySelectionProvider.notifier)
                        .toggleMode(),
                  ),
                IconButton(
                  icon: Icon(
                    filter.isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                  ),
                  onPressed: () =>
                      ref.read(libraryFilterProvider.notifier).toggleViewMode(),
                ),
                PopupMenuButton<LibrarySortOrder>(
                  icon: const Icon(Icons.sort_rounded),
                  initialValue: filter.sortOrder,
                  onSelected: (order) => ref
                      .read(libraryFilterProvider.notifier)
                      .setSortOrder(order),
                  itemBuilder: (_) => [
                    for (final order in LibrarySortOrder.values)
                      PopupMenuItem(
                        value: order,
                        child: Text(s.sortLabel(order)),
                      ),
                  ],
                ),
              ],
      ),
      body: Column(
        children: [
          if (_isScanning)
            LinearProgressIndicator(
              minHeight: 2.5,
              color: theme.colorScheme.secondary,
            ),
          // Collections / Shelf filter bar with book counts
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text('${s.allBooks} (${allBooks.length})'),
                    selected:
                        filter.selectedShelfId == null && !filter.onlyFavorites,
                    onSelected: (_) =>
                        ref.read(libraryFilterProvider.notifier).selectAll(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(
                      '${s.favorites} (${allBooks.where((b) => b.isFavorite).length})',
                    ),
                    selected: filter.onlyFavorites,
                    onSelected: (_) => ref
                        .read(libraryFilterProvider.notifier)
                        .selectFavorites(),
                  ),
                ),
                ...?shelvesAsync.asData?.value.map(
                  (shelf) {
                    final count =
                        allBooks.where((b) => b.shelfId == shelf.id).length;
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: GestureDetector(
                        onLongPress: () => _showShelfOptions(shelf),
                        child: ChoiceChip(
                          label: Text('${shelf.name} ($count)'),
                          selected: filter.selectedShelfId == shelf.id,
                          onSelected: (_) => ref
                              .read(libraryFilterProvider.notifier)
                              .selectShelf(shelf.id),
                        ),
                      ),
                    );
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 16),
                  label: Text(s.addShelf),
                  onPressed: _showCreateShelfDialog,
                ),
              ],
            ),
          ),
          Expanded(
            child: booksAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('$err')),
              data: (books) {
                if (books.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.auto_stories_outlined,
                    title: s.emptyLibraryTitle,
                    subtitle: s.emptyLibrarySubtitle,
                    primaryAction: FilledButton.icon(
                      onPressed: _showImportSheet,
                      icon: const Icon(Icons.add_rounded),
                      label: Text(s.importPdf),
                    ),
                    secondaryAction: OutlinedButton.icon(
                      onPressed: () async {
                        final path = await ref
                            .read(pdfImportServiceProvider)
                            .pickDedicatedFolder();
                        if (path != null && mounted) {
                          await _runImport(() => ref
                              .read(pdfImportServiceProvider)
                              .scanDirectory(path));
                        }
                      },
                      icon: const Icon(Icons.folder_outlined),
                      label: Text(s.chooseDedicatedFolder),
                    ),
                  );
                }

                final showContinue = lastRead != null &&
                    !selection.isActive &&
                    filter.searchQuery.isEmpty &&
                    filter.selectedShelfId == null &&
                    !filter.onlyFavorites;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cols =
                        LayoutBreakpoints.gridColumns(constraints.maxWidth);
                    return CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              if (showContinue)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    child: ContinueReadingCard(
                                      book: lastRead,
                                      onTap: () => _openBook(lastRead),
                                    ),
                                  ),
                                ),
                              if (filter.isGridView)
                                SliverGrid(
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 18,
                                    childAspectRatio: 0.56,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final book = books[index];
                                      return BookGridCard(
                                        book: book,
                                        selectionMode: selection.isActive,
                                        isSelected:
                                            selection.isSelected(book.id),
                                        onTap: () {
                                          if (selection.isActive) {
                                            ref
                                                .read(librarySelectionProvider
                                                    .notifier)
                                                .toggle(book.id);
                                          } else {
                                            _openBook(book);
                                          }
                                        },
                                        onLongPress: () {
                                          if (!selection.isActive) {
                                            ref
                                                .read(librarySelectionProvider
                                                    .notifier)
                                                .enterWith(book.id);
                                          } else {
                                            ref
                                                .read(librarySelectionProvider
                                                    .notifier)
                                                .toggle(book.id);
                                          }
                                        },
                                        onMorePressed: () =>
                                            _showBookMenu(book),
                                      );
                                    },
                                    childCount: books.length,
                                  ),
                                )
                              else
                                SliverList.separated(
                                  itemCount: books.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final book = books[index];
                                    return BookListTile(
                                      book: book,
                                      selectionMode: selection.isActive,
                                      isSelected: selection.isSelected(book.id),
                                      onTap: () {
                                        if (selection.isActive) {
                                          ref
                                              .read(librarySelectionProvider
                                                  .notifier)
                                              .toggle(book.id);
                                        } else {
                                          _openBook(book);
                                        }
                                      },
                                      onLongPress: () {
                                        if (!selection.isActive) {
                                          ref
                                              .read(librarySelectionProvider
                                                  .notifier)
                                              .enterWith(book.id);
                                        }
                                      },
                                      onMorePressed: () => _showBookMenu(book),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: selection.isActive
          ? SafeArea(
              child: Material(
                color: theme.colorScheme.surface,
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        onPressed: selection.selectedIds.isEmpty
                            ? null
                            : () {
                                final shelves =
                                    ref.read(shelvesProvider).asData?.value ??
                                        const [];
                                _showMoveToShelfDialog(
                                  selection.selectedIds.toList(),
                                  shelves,
                                );
                              },
                        icon: const Icon(Icons.shelves),
                        label: Text(s.moveToShelf),
                      ),
                      TextButton.icon(
                        onPressed: selection.selectedIds.isEmpty
                            ? null
                            : () async {
                                await ref
                                    .read(libraryRepositoryProvider)
                                    .setFavoriteBatch(
                                      selection.selectedIds.toList(),
                                      true,
                                    );
                                ref
                                    .read(librarySelectionProvider.notifier)
                                    .clear();
                              },
                        icon: const Icon(Icons.favorite_outline_rounded),
                        label: Text(s.favorites),
                      ),
                      TextButton.icon(
                        onPressed: selection.selectedIds.isEmpty
                            ? null
                            : () {
                                final targets = allBooks
                                    .where(
                                      (b) =>
                                          selection.selectedIds.contains(b.id),
                                    )
                                    .toList();
                                _confirmDeleteBooks(targets);
                              },
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: theme.colorScheme.error,
                        ),
                        label: Text(
                          s.delete,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
      floatingActionButton: selection.isActive
          ? null
          : FloatingActionButton.extended(
              onPressed: _showImportSheet,
              icon: const Icon(Icons.add_rounded),
              label: Text(s.importPdf),
            ),
    );
  }
}

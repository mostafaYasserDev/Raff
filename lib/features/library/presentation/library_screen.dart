import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/adaptive_shell.dart';
import 'package:raff/core/widgets/empty_state_view.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/controllers/pending_deletions.dart';
import 'package:raff/features/library/presentation/widgets/book_grid_card.dart';
import 'package:raff/features/library/presentation/widgets/book_list_tile.dart';
import 'package:raff/features/library/presentation/widgets/import_menu.dart';
import 'package:raff/features/library/presentation/widgets/reading_now_carousel.dart';
import 'package:raff/features/library/presentation/widgets/spine_shelf_view.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/reader/presentation/reader_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _sortButtonKey = GlobalKey();
  final GlobalKey _fabKey = GlobalKey();
  final GlobalKey _addShelfKey = GlobalKey();
  final GlobalKey _batchMoveKey = GlobalKey();
  final GlobalKey _batchDeleteKey = GlobalKey();
  bool _isSearching = false;
  bool _isScanning = false;
  ImportProgress? _scanProgress;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _shareBook(Book book) async {
    final s = AppStrings.of(context);
    final file = File(book.filePath);
    final hasFile = await file.exists();
    final summary = book.pageCount > 0
        ? '${book.title} (${s.pageOf(book.lastPage, book.pageCount)})'
        : book.title;
    try {
      if (hasFile) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(book.filePath)],
            text: summary,
            subject: book.title,
          ),
        );
      } else {
        await SharePlus.instance.share(
          ShareParams(text: summary, subject: book.title),
        );
      }
    } catch (e) {
      if (mounted) appSnack(context, '$e', isError: true);
    }
  }

  Future<void> _openBook(Book book) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ReaderScreen(bookId: book.id)));
  }

  Future<void> _handleRefresh() async {
    final s = AppStrings.of(context);
    final settings = ref.read(settingsProvider);
    final folder = settings.dedicatedFolderPath;
    var added = 0;

    if (settings.sourceMode == LibrarySourceMode.singleFolder &&
        folder != null &&
        folder.isNotEmpty) {
      final result = await ref
          .read(pdfImportServiceProvider)
          .scanDirectory(folder);
      added = result.added;
    }

    ref.invalidate(allBooksProvider);
    if (!mounted) return;
    if (added > 0) {
      appSnack(
        context,
        s.isArabic
            ? 'تم تحديث الرفّ — أُضيف $added كتاب'
            : 'Refreshed — $added added',
      );
    } else {
      appSnack(
        context,
        s.isArabic
            ? 'تم تحديث الرفّ وتطبيق الفلاتر'
            : 'Shelf & filters refreshed',
      );
    }
  }

  Future<void> _showImportMenu({BuildContext? anchorContext}) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final resolvedAnchor = anchorContext ?? _fabKey.currentContext;

    if (resolvedAnchor == null) return;

    final action = await showAnchoredMenu<String>(
      rootContext: context,
      anchorContext: resolvedAnchor,
      minWidth: 260,
      maxWidth: 310,
      entries: [
        AnchoredMenuEntry.item(
          value: 'files',
          label: s.pickFiles,
          icon: Icons.file_open_outlined,
          iconColor: theme.colorScheme.primary,
        ),
        AnchoredMenuEntry.item(
          value: 'folder',
          label: s.scanFolder,
          subtitle: ref.read(settingsProvider).dedicatedFolderPath,
          icon: Icons.folder_outlined,
          iconColor: theme.colorScheme.secondary,
        ),
        const AnchoredMenuEntry.divider(),
        AnchoredMenuEntry.item(
          value: 'device',
          label: s.scanDevice,
          icon: Icons.phone_android_outlined,
        ),
      ],
    );

    if (action == null || !mounted) return;
    if (action == 'files') {
      await _runImport(
        (onProgress) => ref
            .read(pdfImportServiceProvider)
            .pickAndImportFiles(
              shelfId: ref.read(libraryFilterProvider).selectedShelfId,
              onProgress: onProgress,
            ),
      );
    } else if (action == 'folder') {
      final path = await ref
          .read(pdfImportServiceProvider)
          .pickDedicatedFolder();
      if (path != null && mounted) {
        await _runImport(
          (onProgress) => ref
              .read(pdfImportServiceProvider)
              .scanDirectory(path, onProgress: onProgress),
        );
      }
    } else if (action == 'device') {
      await _runImport(
        (onProgress) => ref
            .read(pdfImportServiceProvider)
            .scanDeviceStorage(onProgress: onProgress),
      );
    }
  }

  Future<void> _runImport(
    Future<ImportBatchResult> Function(
      void Function(ImportProgress progress) onProgress,
    )
    action,
  ) async {
    final s = AppStrings.of(context);
    setState(() {
      _isScanning = true;
      _scanProgress = null;
    });
    try {
      final result = await action((progress) {
        if (!mounted) return;
        setState(() => _scanProgress = progress);
      });
      if (!mounted) return;
      appSnack(
        context,
        result.cancelled
            ? s.scanCancelledMsg(result.added)
            : s.booksAddedWithSkipped(result.added, result.skippedByFilter),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _scanProgress = null;
        });
      }
    }
  }

  Future<void> _showCreateShelfPopover({BuildContext? anchorContext}) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final controller = TextEditingController();
    final name = await showAnchoredPopover<String>(
      context: context,
      anchorContext: anchorContext ?? _addShelfKey.currentContext,
      minWidth: 256,
      maxWidth: 296,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.addShelf,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
              decoration: InputDecoration(hintText: s.shelfNameHint),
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
                    label: s.create,
                    filled: true,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await ref.read(libraryRepositoryProvider).createShelf(name);
    }
  }

  Future<void> _showRenameShelfPopover(
    Shelve shelf,
    BuildContext? anchorContext,
  ) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final controller = TextEditingController(text: shelf.name);
    final next = await showAnchoredPopover<String>(
      context: context,
      anchorContext: anchorContext,
      minWidth: 256,
      maxWidth: 296,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.renameShelf,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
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
                    onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (next != null && next.isNotEmpty) {
      await ref.read(libraryRepositoryProvider).renameShelf(shelf.id, next);
    }
  }

  Future<void> _showShelfOptions(
    Shelve shelf,
    BuildContext anchorContext,
  ) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final action = await showAnchoredMenu<String>(
      rootContext: context,
      anchorContext: anchorContext,
      headerTitle: shelf.name,
      entries: [
        AnchoredMenuEntry.item(
          value: 'rename',
          label: s.renameShelf,
          icon: Icons.edit_outlined,
          iconColor: theme.colorScheme.primary,
        ),
        const AnchoredMenuEntry.divider(),
        AnchoredMenuEntry.item(
          value: 'delete',
          label: s.deleteShelf,
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
      ],
    );

    if (action == null || !mounted) return;
    final validAnchor = anchorContext.mounted ? anchorContext : null;
    if (action == 'rename') {
      await _showRenameShelfPopover(shelf, validAnchor);
    } else if (action == 'delete') {
      final ok = await showAnchoredPopover<bool>(
        context: context,
        anchorContext: validAnchor,
        minWidth: 248,
        maxWidth: 290,
        builder: (dctx) => Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.deleteShelf,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(s.deleteShelfConfirm, style: theme.textTheme.bodySmall),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SoftActionButton(
                      label: s.cancel,
                      tone: SoftButtonTone.neutral,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(dctx, false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SoftActionButton(
                      label: s.delete,
                      tone: SoftButtonTone.destructive,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      onPressed: () => Navigator.pop(dctx, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (ok == true) {
        await ref.read(libraryRepositoryProvider).deleteShelf(shelf.id);
        if (ref.read(libraryFilterProvider).selectedShelfId == shelf.id) {
          ref.read(libraryFilterProvider.notifier).selectAll();
        }
      }
    }
  }

  Future<void> _showBookMenu(Book book, BuildContext anchorContext) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final shelves = ref.read(shelvesProvider).asData?.value ?? const [];
    final settings = ref.read(settingsProvider);
    final isPinned = settings.pinnedBookIds.contains(book.id);
    final isReadLater = settings.readLaterBookIds.contains(book.id);

    final action = await showAnchoredMenu<String>(
      rootContext: context,
      anchorContext: anchorContext,
      headerTitle: book.title,
      headerSubtitle: book.pageCount > 0
          ? s.pageOf(book.lastPage, book.pageCount)
          : null,
      entries: [
        AnchoredMenuEntry.item(
          value: 'favorite',
          label: book.isFavorite ? s.removeFromFavorites : s.addToFavorites,
          icon: book.isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          iconColor: theme.colorScheme.primary,
        ),
        AnchoredMenuEntry.item(
          value: 'read_later',
          label: isReadLater ? s.removeFromReadLater : s.addToReadLater,
          icon: isReadLater
              ? Icons.bookmark_added_rounded
              : Icons.schedule_rounded,
          iconColor: const Color(0xFF4F7EA8),
        ),
        AnchoredMenuEntry.item(
          value: 'share',
          label: s.shareBook,
          icon: Icons.share_outlined,
          iconColor: const Color(0xFF4F8A6B),
        ),
        AnchoredMenuEntry.item(
          value: 'pin',
          label: isPinned ? s.unpinBook : s.pinBook,
          icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          iconColor: const Color(0xFFB3863B),
        ),
        AnchoredMenuEntry.item(
          value: 'move',
          label: s.moveToShelf,
          icon: Icons.shelves,
          iconColor: theme.colorScheme.secondary,
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AnchoredMenuEntry.item(
          value: 'select',
          label: s.selectBooks,
          icon: Icons.checklist_rounded,
        ),
        const AnchoredMenuEntry.divider(),
        AnchoredMenuEntry.item(
          value: 'delete',
          label: s.removeFromLibrary,
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
        ),
      ],
    );

    if (action == null || !mounted) return;
    if (action == 'favorite') {
      await ref
          .read(libraryRepositoryProvider)
          .toggleFavorite(book.id, book.isFavorite);
    } else if (action == 'read_later') {
      await ref.read(settingsProvider.notifier).toggleReadLaterBook(book.id);
      if (!mounted) return;
      appSnack(
        context,
        isReadLater ? s.removedFromReadLater : s.addedToReadLater,
      );
    } else if (action == 'share') {
      await _shareBook(book);
    } else if (action == 'pin') {
      await ref.read(settingsProvider.notifier).togglePinnedBook(book.id);
    } else if (action == 'move') {
      if (!anchorContext.mounted) return;
      await _showMoveToShelfMenu(
        [book.id],
        shelves,
        anchorContext: anchorContext,
        currentShelfId: book.shelfId,
      );
    } else if (action == 'select') {
      ref.read(librarySelectionProvider.notifier).enterWith(book.id);
    } else if (action == 'delete') {
      await _confirmDeleteBooks([
        book,
      ], anchorContext: anchorContext.mounted ? anchorContext : null);
    }
  }

  Future<void> _showMoveToShelfMenu(
    List<int> bookIds,
    List<Shelve> shelves, {
    BuildContext? anchorContext,
    int? currentShelfId,
  }) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    if (shelves.isEmpty) {
      await _showCreateShelfPopover(anchorContext: anchorContext);
      return;
    }

    final targetCtx = anchorContext ?? _batchMoveKey.currentContext;
    if (targetCtx == null) return;

    final picked = await showAnchoredMenu<int>(
      rootContext: context,
      anchorContext: targetCtx,
      headerTitle: s.moveToShelf,
      entries: [
        AnchoredMenuEntry<int>.item(
          value: -1,
          label: s.noShelf,
          icon: Icons.layers_clear_outlined,
          selected: currentShelfId == null,
        ),
        const AnchoredMenuEntry<int>.divider(),
        for (final shelf in shelves)
          AnchoredMenuEntry<int>.item(
            value: shelf.id,
            label: shelf.name,
            icon: Icons.shelves,
            iconColor: theme.colorScheme.secondary,
            selected: currentShelfId == shelf.id,
          ),
      ],
    );

    if (picked == null || !mounted) return;
    await ref
        .read(libraryRepositoryProvider)
        .assignShelfBatch(bookIds, picked == -1 ? null : picked);
    ref.read(librarySelectionProvider.notifier).clear();
  }

  /// Dual-option delete anchored popover with a **3-second Undo grace window**
  /// for BOTH options (physical disk deletion waits until the 3s timer finishes).
  Future<void> _confirmDeleteBooks(
    List<Book> targets, {
    BuildContext? anchorContext,
  }) async {
    if (targets.isEmpty) return;
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    final choice = await showAnchoredPopover<String>(
      context: context,
      anchorContext: anchorContext ?? _batchDeleteKey.currentContext,
      minWidth: 262,
      maxWidth: 304,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              targets.length == 1
                  ? s.deleteChoiceTitle
                  : s.deleteChoiceTitleMultiple(targets.length),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            InsetGroupedCard(
              children: [
                InsetGroupedTile(
                  leading: SquircleIconBadge(
                    icon: Icons.remove_circle_outline_rounded,
                    color: theme.colorScheme.secondary,
                    size: 32,
                    iconSize: 17,
                  ),
                  title: Text(s.removeFromAppOnly),
                  subtitle: Text(
                    s.removeFromAppOnlyDesc,
                    style: const TextStyle(fontSize: 11),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  onTap: () => Navigator.pop(ctx, 'app_only'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            InsetGroupedCard(
              color: AppDesignTokens.softDestructiveBg(theme),
              borderColor: theme.colorScheme.error.withValues(alpha: 0.28),
              children: [
                InsetGroupedTile(
                  leading: SquircleIconBadge(
                    icon: Icons.delete_forever_rounded,
                    color: theme.colorScheme.error,
                    size: 32,
                    iconSize: 17,
                  ),
                  title: Text(s.deleteFromDevice),
                  subtitle: Text(
                    s.deleteFromDeviceDesc,
                    style: const TextStyle(fontSize: 11),
                  ),
                  isDestructive: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  onTap: () => Navigator.pop(ctx, 'device'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SoftActionButton(
              label: s.cancel,
              tone: SoftButtonTone.neutral,
              expand: true,
              padding: const EdgeInsets.symmetric(vertical: 9),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;

    final pending = ref.read(pendingDeletionProvider);
    final shouldDeleteFiles = choice == 'device';
    final batchId = await pending.scheduleDelete(
      targets: targets,
      deletePhysicalFiles: shouldDeleteFiles,
    );
    if (!mounted) return;
    ref.read(librarySelectionProvider.notifier).clear();

    appSnack(
      context,
      shouldDeleteFiles
          ? s.booksDeletedFromDevice(targets.length)
          : s.booksRemovedAppOnly(targets.length),
      duration: AppDesignTokens.undoGrace,
      isError: shouldDeleteFiles,
      actionLabel: s.undo,
      onAction: () {
        unawaited(pending.undoBatch(batchId));
      },
    );
  }

  Future<void> _openSortMenu() async {
    final anchorContext = _sortButtonKey.currentContext;
    if (anchorContext == null) return;
    final s = AppStrings.of(context);
    final current = ref.read(libraryFilterProvider).sortOrder;

    IconData iconFor(LibrarySortOrder order) {
      switch (order) {
        case LibrarySortOrder.custom:
          return Icons.drag_indicator_rounded;
        case LibrarySortOrder.recentRead:
          return Icons.history_rounded;
        case LibrarySortOrder.recentlyAdded:
          return Icons.schedule_rounded;
        case LibrarySortOrder.title:
          return Icons.sort_by_alpha_rounded;
        case LibrarySortOrder.progress:
          return Icons.trending_up_rounded;
      }
    }

    final picked = await showAnchoredMenu<LibrarySortOrder>(
      rootContext: context,
      anchorContext: anchorContext,
      entries: [
        for (final order in LibrarySortOrder.values)
          AnchoredMenuEntry<LibrarySortOrder>.item(
            value: order,
            label: s.sortLabel(order),
            icon: iconFor(order),
            selected: order == current,
          ),
      ],
    );
    if (picked != null) {
      ref.read(libraryFilterProvider.notifier).setSortOrder(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final filter = ref.watch(libraryFilterProvider);
    final readLaterIds = ref.watch(
      settingsProvider.select((st) => st.readLaterBookIds),
    );
    final selection = ref.watch(librarySelectionProvider);
    final booksAsync = ref.watch(filteredBooksProvider);
    final allBooks = ref.watch(allBooksProvider).asData?.value ?? const [];
    final shelvesAsync = ref.watch(shelvesProvider);
    final scanState = ref.watch(scanStateProvider);
    final isScanning = _isScanning || scanState.isScanning;
    final scanProgress = scanState.progress ?? _scanProgress;
    final recentBooks = ref.watch(recentReadBooksProvider);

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
        title: AnimatedSwitcher(
          duration: AppDesignTokens.fast,
          switchInCurve: AppDesignTokens.easeOut,
          child: selection.isActive
              ? Text(
                  s.selectedCount(selection.selectedIds.length),
                  key: const ValueKey('sel-title'),
                )
              : _isSearching
              ? TextField(
                  key: const ValueKey('search-field'),
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: s.searchBooksHint,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                  ),
                  onChanged: (v) =>
                      ref.read(libraryFilterProvider.notifier).setSearch(v),
                )
              : const RaffLogo(
                  key: ValueKey('brand-logo'),
                  size: 44,
                  variant: RaffLogoVariant.auto,
                ),
        ),
        actions: selection.isActive
            ? [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: SoftActionButton(
                    label: s.selectAll,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    onPressed: () {
                      final allVisibleIds = visibleBooks
                          .map((b) => b.id)
                          .toList();
                      final allSelected =
                          allVisibleIds.isNotEmpty &&
                          allVisibleIds.every(selection.selectedIds.contains);
                      if (allSelected) {
                        ref.read(librarySelectionProvider.notifier).clear();
                      } else {
                        ref
                            .read(librarySelectionProvider.notifier)
                            .selectAll(allVisibleIds);
                      }
                    },
                  ),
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
                  tooltip: switch (filter.viewMode) {
                    LibraryViewMode.grid =>
                      s.isArabic ? 'عرض قائمة' : 'List view',
                    LibraryViewMode.list =>
                      s.isArabic ? 'عرض الرفّ' : 'Shelf view',
                    LibraryViewMode.shelf =>
                      s.isArabic ? 'عرض شبكة' : 'Grid view',
                  },
                  icon: Icon(switch (filter.viewMode) {
                    LibraryViewMode.grid => Icons.view_list_rounded,
                    LibraryViewMode.list => Icons.shelves,
                    LibraryViewMode.shelf => Icons.grid_view_rounded,
                  }),
                  onPressed: () =>
                      ref.read(libraryFilterProvider.notifier).toggleViewMode(),
                ),
                IconButton(
                  key: _sortButtonKey,
                  icon: const Icon(Icons.sort_rounded),
                  onPressed: _openSortMenu,
                ),
              ],
      ),
      body: Column(
        children: [
          AnimatedCollapse(
            visible: isScanning,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: InsetGroupedCard(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                color: theme.colorScheme.surface,
                children: [
                  Row(
                    children: [
                      SquircleIconBadge(
                        icon: Icons.downloading_rounded,
                        color: theme.colorScheme.secondary,
                        size: 30,
                        iconSize: 16,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              scanProgress != null && scanProgress.total > 0
                                  ? s.scanningProgressCount(
                                      scanProgress.current,
                                      scanProgress.total,
                                    )
                                  : s.importPdf,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 5),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value:
                                    scanProgress != null &&
                                        scanProgress.total > 0
                                    ? scanProgress.ratio
                                    : null,
                                minHeight: 3.5,
                                color: theme.colorScheme.secondary,
                                backgroundColor: theme.colorScheme.outline
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SoftActionButton(
                        label: s.stopScan,
                        tone: SoftButtonTone.destructive,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        onPressed: () {
                          ref.read(pdfImportServiceProvider).cancelScan();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Smooth fading horizontal collections bar with SelectablePills
          EdgeFadeHorizontalList(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            spacing: 8,
            children: [
              SelectablePill(
                label: s.allBooks,
                badgeText: '${allBooks.length}',
                selected:
                    filter.selectedShelfId == null && !filter.onlyFavorites,
                onTap: () =>
                    ref.read(libraryFilterProvider.notifier).selectAll(),
              ),
              SelectablePill(
                label: s.favorites,
                badgeText: '${allBooks.where((b) => b.isFavorite).length}',
                icon: Icons.favorite_rounded,
                selected: filter.onlyFavorites,
                onTap: () =>
                    ref.read(libraryFilterProvider.notifier).selectFavorites(),
              ),
              SelectablePill(
                label: s.readLater,
                badgeText:
                    '${allBooks.where((b) => readLaterIds.contains(b.id)).length}',
                icon: Icons.schedule_rounded,
                selected: filter.onlyReadLater,
                onTap: () =>
                    ref.read(libraryFilterProvider.notifier).selectReadLater(),
              ),
              ...?shelvesAsync.asData?.value.map((shelf) {
                final count = allBooks
                    .where((b) => b.shelfId == shelf.id)
                    .length;
                return Builder(
                  builder: (pillCtx) => SelectablePill(
                    label: shelf.name,
                    badgeText: '$count',
                    selected: filter.selectedShelfId == shelf.id,
                    onTap: () => ref
                        .read(libraryFilterProvider.notifier)
                        .selectShelf(shelf.id),
                    onLongPress: () => _showShelfOptions(shelf, pillCtx),
                  ),
                );
              }),
              Builder(
                key: _addShelfKey,
                builder: (addCtx) => SelectablePill(
                  label: s.addShelf,
                  icon: Icons.add_rounded,
                  selected: false,
                  onTap: () => _showCreateShelfPopover(anchorContext: addCtx),
                ),
              ),
            ],
          ),
          Expanded(
            child: booksAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('$err')),
              data: (books) {
                if (books.isEmpty) {
                  final hasFilter =
                      filter.searchQuery.trim().isNotEmpty ||
                      filter.selectedShelfId != null ||
                      filter.onlyFavorites ||
                      filter.onlyReadLater;
                  if (hasFilter && allBooks.isNotEmpty) {
                    return EmptyStateView(
                      icon: Icons.search_off_rounded,
                      title: s.noSearchResults,
                      primaryAction: SoftActionButton(
                        label: s.allBooks,
                        icon: Icons.restart_alt_rounded,
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(libraryFilterProvider.notifier)
                              .setSearch('');
                          ref.read(libraryFilterProvider.notifier).selectAll();
                        },
                      ),
                    );
                  }
                  return EmptyStateView(
                    icon: Icons.auto_stories_outlined,
                    title: s.emptyLibraryTitle,
                    subtitle: s.emptyLibrarySubtitle,
                    primaryAction: Builder(
                      builder: (btnCtx) => SoftActionButton(
                        label: s.importPdf,
                        icon: Icons.add_rounded,
                        filled: true,
                        onPressed: () => _showImportMenu(anchorContext: btnCtx),
                      ),
                    ),
                    secondaryAction: SoftActionButton(
                      label: s.chooseDedicatedFolder,
                      icon: Icons.folder_outlined,
                      tone: SoftButtonTone.neutral,
                      onPressed: () async {
                        final path = await ref
                            .read(pdfImportServiceProvider)
                            .pickDedicatedFolder();
                        if (path != null && mounted) {
                          await _runImport(
                            (onProgress) => ref
                                .read(pdfImportServiceProvider)
                                .scanDirectory(path, onProgress: onProgress),
                          );
                        }
                      },
                    ),
                  );
                }

                final showContinue =
                    recentBooks.isNotEmpty &&
                    !selection.isActive &&
                    filter.searchQuery.trim().isEmpty &&
                    filter.selectedShelfId == null &&
                    !filter.onlyFavorites &&
                    !filter.onlyReadLater;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = LayoutBreakpoints.gridColumns(
                      constraints.maxWidth,
                    );
                    return RefreshIndicator.adaptive(
                      onRefresh: _handleRefresh,
                      child: CustomScrollView(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              14,
                              10,
                              14,
                              AdaptiveShell.bottomClearance(context),
                            ),
                            sliver: SliverMainAxisGroup(
                              slivers: [
                                if (showContinue)
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 18,
                                      ),
                                      child: ReadingNowCarousel(
                                        books: recentBooks,
                                        onOpenBook: _openBook,
                                      ),
                                    ),
                                  ),
                                if (filter.viewMode == LibraryViewMode.shelf)
                                  SpineShelfView(
                                    books: books,
                                    selectionMode: selection.isActive,
                                    selectedIds: selection.selectedIds,
                                    pinnedBookIds: ref.watch(
                                      settingsProvider.select(
                                        (st) => st.pinnedBookIds,
                                      ),
                                    ),
                                    scrollController: _scrollController,
                                    onReorderBook: (draggedId, targetIndex) {
                                      final currentCustom = ref
                                          .read(settingsProvider)
                                          .customBookOrder;
                                      final nextOrder = reorderBookIds(
                                        visibleBooks: books,
                                        existingCustomOrder: currentCustom,
                                        draggedId: draggedId,
                                        targetIndex: targetIndex,
                                      );
                                      ref
                                          .read(settingsProvider.notifier)
                                          .setCustomBookOrder(nextOrder);
                                      if (ref
                                              .read(libraryFilterProvider)
                                              .sortOrder !=
                                          LibrarySortOrder.custom) {
                                        ref
                                            .read(
                                              libraryFilterProvider.notifier,
                                            )
                                            .setSortOrder(
                                              LibrarySortOrder.custom,
                                            );
                                      }
                                    },
                                    onPinnedDragBlocked: () {
                                      appSnack(context, s.bookPinnedLocked);
                                    },
                                    onTapBook: (book) {
                                      if (selection.isActive) {
                                        ref
                                            .read(
                                              librarySelectionProvider.notifier,
                                            )
                                            .toggle(book.id);
                                      } else {
                                        _openBook(book);
                                      }
                                    },
                                    onLongPressBook: (book, anchorCtx) {
                                      if (selection.isActive) {
                                        ref
                                            .read(
                                              librarySelectionProvider.notifier,
                                            )
                                            .toggle(book.id);
                                      } else {
                                        _showBookMenu(book, anchorCtx);
                                      }
                                    },
                                  )
                                else if (filter.viewMode ==
                                    LibraryViewMode.grid)
                                  SliverGrid(
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: cols,
                                          crossAxisSpacing: 11,
                                          mainAxisSpacing: 14,
                                          childAspectRatio: 0.56,
                                        ),
                                    delegate: SliverChildBuilderDelegate((
                                      context,
                                      index,
                                    ) {
                                      final book = books[index];
                                      final card = Builder(
                                        builder: (cardCtx) => BookGridCard(
                                          book: book,
                                          selectionMode: selection.isActive,
                                          isSelected: selection.isSelected(
                                            book.id,
                                          ),
                                          onTap: () {
                                            if (selection.isActive) {
                                              ref
                                                  .read(
                                                    librarySelectionProvider
                                                        .notifier,
                                                  )
                                                  .toggle(book.id);
                                            } else {
                                              _openBook(book);
                                            }
                                          },
                                          onLongPress: () {
                                            if (!selection.isActive) {
                                              ref
                                                  .read(
                                                    librarySelectionProvider
                                                        .notifier,
                                                  )
                                                  .enterWith(book.id);
                                            } else {
                                              ref
                                                  .read(
                                                    librarySelectionProvider
                                                        .notifier,
                                                  )
                                                  .toggle(book.id);
                                            }
                                          },
                                          onMorePressed: () =>
                                              _showBookMenu(book, cardCtx),
                                          onMoreAnchorPressed: (moreCtx) =>
                                              _showBookMenu(book, moreCtx),
                                        ),
                                      );
                                      if (isScanning || index >= 8) {
                                        return KeyedSubtree(
                                          key: ValueKey('g-${book.id}'),
                                          child: card,
                                        );
                                      }
                                      return StaggeredEntrance(
                                        key: ValueKey('g-${book.id}'),
                                        index: index + (showContinue ? 1 : 0),
                                        child: card,
                                      );
                                    }, childCount: books.length),
                                  )
                                else
                                  SliverList.separated(
                                    itemCount: books.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (context, index) {
                                      final book = books[index];
                                      return StaggeredEntrance(
                                        key: ValueKey('l-${book.id}'),
                                        index: index + (showContinue ? 1 : 0),
                                        child: Builder(
                                          builder: (tileCtx) => BookListTile(
                                            book: book,
                                            selectionMode: selection.isActive,
                                            isSelected: selection.isSelected(
                                              book.id,
                                            ),
                                            onTap: () {
                                              if (selection.isActive) {
                                                ref
                                                    .read(
                                                      librarySelectionProvider
                                                          .notifier,
                                                    )
                                                    .toggle(book.id);
                                              } else {
                                                _openBook(book);
                                              }
                                            },
                                            onLongPress: () {
                                              if (!selection.isActive) {
                                                ref
                                                    .read(
                                                      librarySelectionProvider
                                                          .notifier,
                                                    )
                                                    .enterWith(book.id);
                                              }
                                            },
                                            onMorePressed: () =>
                                                _showBookMenu(book, tileCtx),
                                            onMoreAnchorPressed: (moreCtx) =>
                                                _showBookMenu(book, moreCtx),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedCollapse(
        visible: selection.isActive,
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: AppDesignTokens.subtleBorder(theme),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SoftActionButton(
                    key: _batchMoveKey,
                    label: s.isArabic ? 'نقل' : 'Move',
                    icon: Icons.shelves,
                    tone: SoftButtonTone.secondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    onPressed: selection.selectedIds.isEmpty
                        ? null
                        : () {
                            final shelves =
                                ref.read(shelvesProvider).asData?.value ??
                                const [];
                            _showMoveToShelfMenu(
                              selection.selectedIds.toList(),
                              shelves,
                            );
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SoftActionButton(
                    label: s.isArabic ? 'مفضلة' : 'Favorite',
                    icon: Icons.favorite_outline_rounded,
                    tone: SoftButtonTone.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    onPressed: selection.selectedIds.isEmpty
                        ? null
                        : () async {
                            final selectedBooks = allBooks
                                .where(
                                  (b) => selection.selectedIds.contains(b.id),
                                )
                                .toList();
                            final nextFav = selectedBooks.any(
                              (b) => !b.isFavorite,
                            );
                            await ref
                                .read(libraryRepositoryProvider)
                                .setFavoriteBatch(
                                  selection.selectedIds.toList(),
                                  nextFav,
                                );
                            if (!mounted) return;
                            ref.read(librarySelectionProvider.notifier).clear();
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SoftActionButton(
                    key: _batchDeleteKey,
                    label: s.delete,
                    icon: Icons.delete_outline_rounded,
                    tone: SoftButtonTone.destructive,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    onPressed: selection.selectedIds.isEmpty
                        ? null
                        : () {
                            final targets = allBooks
                                .where(
                                  (b) => selection.selectedIds.contains(b.id),
                                )
                                .toList();
                            _confirmDeleteBooks(targets);
                          },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

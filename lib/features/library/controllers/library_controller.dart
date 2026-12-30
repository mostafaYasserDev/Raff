import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';

export 'package:raff/core/theme/reading_mode.dart' show LibraryViewMode;

class LibraryFilterState {
  const LibraryFilterState({
    this.searchQuery = '',
    this.selectedShelfId,
    this.onlyFavorites = false,
    this.onlyReadLater = false,
    this.sortOrder = LibrarySortOrder.recentlyAdded,
    this.viewMode = LibraryViewMode.grid,
  });

  final String searchQuery;
  final int? selectedShelfId;
  final bool onlyFavorites;
  final bool onlyReadLater;
  final LibrarySortOrder sortOrder;
  final LibraryViewMode viewMode;

  bool get isGridView => viewMode == LibraryViewMode.grid;

  LibraryFilterState copyWith({
    String? searchQuery,
    int? selectedShelfId,
    bool clearShelf = false,
    bool? onlyFavorites,
    bool? onlyReadLater,
    LibrarySortOrder? sortOrder,
    LibraryViewMode? viewMode,
  }) {
    return LibraryFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedShelfId: clearShelf
          ? null
          : (selectedShelfId ?? this.selectedShelfId),
      onlyFavorites: onlyFavorites ?? this.onlyFavorites,
      onlyReadLater: onlyReadLater ?? this.onlyReadLater,
      sortOrder: sortOrder ?? this.sortOrder,
      viewMode: viewMode ?? this.viewMode,
    );
  }
}

class LibraryFilterNotifier extends Notifier<LibraryFilterState> {
  @override
  LibraryFilterState build() {
    final settings = ref.read(settingsRepositoryProvider).load();
    return LibraryFilterState(
      sortOrder: settings.librarySortOrder,
      viewMode: settings.libraryViewMode,
    );
  }

  void setSearch(String q) => state = state.copyWith(searchQuery: q);

  void selectAll() => state = state.copyWith(
    clearShelf: true,
    onlyFavorites: false,
    onlyReadLater: false,
  );

  void selectFavorites() => state = state.copyWith(
    clearShelf: true,
    onlyFavorites: true,
    onlyReadLater: false,
  );

  void selectReadLater() => state = state.copyWith(
    clearShelf: true,
    onlyFavorites: false,
    onlyReadLater: true,
  );

  void selectShelf(int shelfId) => state = state.copyWith(
    selectedShelfId: shelfId,
    onlyFavorites: false,
    onlyReadLater: false,
  );

  void setSortOrder(LibrarySortOrder order) {
    state = state.copyWith(sortOrder: order);
    ref.read(settingsProvider.notifier).setLibrarySortOrder(order);
  }

  void toggleViewMode() {
    final next = switch (state.viewMode) {
      LibraryViewMode.grid => LibraryViewMode.list,
      LibraryViewMode.list => LibraryViewMode.shelf,
      LibraryViewMode.shelf => LibraryViewMode.grid,
    };
    state = state.copyWith(viewMode: next);
    ref.read(settingsProvider.notifier).setLibraryViewMode(next);
  }

  void setViewMode(LibraryViewMode mode) {
    state = state.copyWith(viewMode: mode);
    ref.read(settingsProvider.notifier).setLibraryViewMode(mode);
  }
}

final libraryFilterProvider =
    NotifierProvider<LibraryFilterNotifier, LibraryFilterState>(
      LibraryFilterNotifier.new,
    );

double bookProgressRatio(Book book) {
  if (book.pageCount <= 0) return 0;
  return (book.lastPage / book.pageCount).clamp(0.0, 1.0);
}

/// Pure non-destructive display filter matching the user's import filter
/// settings so toggling size/page thresholds immediately hides or reveals
/// books without deleting them or losing bookmarks/highlights.
List<Book> applyDisplayFilters(
  List<Book> books, {
  required bool filterMinSizeEnabled,
  required double filterMinSizeMb,
  required bool filterMinPagesEnabled,
  required int filterMinPages,
}) {
  if (!filterMinSizeEnabled && !filterMinPagesEnabled) return books;
  final minBytes = (filterMinSizeMb * 1024 * 1024).round();
  return books.where((b) {
    if (filterMinSizeEnabled &&
        b.fileSizeBytes > 0 &&
        b.fileSizeBytes < minBytes) {
      return false;
    }
    if (filterMinPagesEnabled &&
        b.pageCount > 0 &&
        b.pageCount < filterMinPages) {
      return false;
    }
    return true;
  }).toList();
}

final filteredBooksProvider = Provider<AsyncValue<List<Book>>>((ref) {
  final booksAsync = ref.watch(allBooksProvider);
  final filter = ref.watch(libraryFilterProvider);
  final customOrder = ref.watch(
    settingsProvider.select((s) => s.customBookOrder),
  );
  final pinnedIds = ref.watch(settingsProvider.select((s) => s.pinnedBookIds));
  final readLaterIds = ref.watch(
    settingsProvider.select((s) => s.readLaterBookIds),
  );
  final filterSizeOn = ref.watch(
    settingsProvider.select((s) => s.filterMinSizeEnabled),
  );
  final filterSizeMb = ref.watch(
    settingsProvider.select((s) => s.filterMinSizeMb),
  );
  final filterPagesOn = ref.watch(
    settingsProvider.select((s) => s.filterMinPagesEnabled),
  );
  final filterPages = ref.watch(
    settingsProvider.select((s) => s.filterMinPages),
  );

  return booksAsync.whenData((books) {
    final q = filter.searchQuery.trim().toLowerCase();
    var result =
        applyDisplayFilters(
          books,
          filterMinSizeEnabled: filterSizeOn,
          filterMinSizeMb: filterSizeMb,
          filterMinPagesEnabled: filterPagesOn,
          filterMinPages: filterPages,
        ).where((b) {
          if (filter.onlyFavorites && !b.isFavorite) return false;
          if (filter.onlyReadLater && !readLaterIds.contains(b.id))
            return false;
          if (filter.selectedShelfId != null &&
              b.shelfId != filter.selectedShelfId) {
            return false;
          }
          if (q.isNotEmpty) {
            final matchTitle = b.title.toLowerCase().contains(q);
            final matchAuthor = (b.author ?? '').toLowerCase().contains(q);
            if (!matchTitle && !matchAuthor) return false;
          }
          return true;
        }).toList();

    result = sortBooksWithPins(
      result,
      order: filter.sortOrder,
      customOrder: customOrder,
      pinnedIds: pinnedIds,
    );
    return result;
  });
});

/// Pure sorting helper (exposed for deterministic unit testing).
/// Pinned books keep their anchored order at the front while remaining books
/// sort according to [order].
List<Book> sortBooksWithPins(
  List<Book> books, {
  required LibrarySortOrder order,
  List<int> customOrder = const [],
  Set<int> pinnedIds = const {},
}) {
  final orderIndex = <int, int>{
    for (var i = 0; i < customOrder.length; i++) customOrder[i]: i,
  };

  final result = List<Book>.from(books);
  int compareByOrder(Book a, Book b) {
    switch (order) {
      case LibrarySortOrder.custom:
        final ia = orderIndex[a.id];
        final ib = orderIndex[b.id];
        if (ia != null && ib != null) return ia.compareTo(ib);
        if (ia != null) return 1; // newly added books appear cleanly at top
        if (ib != null) return -1;
        return b.addedAt.compareTo(a.addedAt);
      case LibrarySortOrder.recentRead:
        final da = a.lastReadAt ?? a.addedAt;
        final db = b.lastReadAt ?? b.addedAt;
        return db.compareTo(da);
      case LibrarySortOrder.recentlyAdded:
        return b.addedAt.compareTo(a.addedAt);
      case LibrarySortOrder.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case LibrarySortOrder.progress:
        return bookProgressRatio(b).compareTo(bookProgressRatio(a));
    }
  }

  result.sort((a, b) {
    final aPinned = pinnedIds.contains(a.id);
    final bPinned = pinnedIds.contains(b.id);
    if (aPinned != bPinned) {
      return aPinned ? -1 : 1;
    }
    if (aPinned && bPinned) {
      final ia = orderIndex[a.id];
      final ib = orderIndex[b.id];
      if (ia != null && ib != null) return ia.compareTo(ib);
    }
    return compareByOrder(a, b);
  });
  return result;
}

/// Computes a new global custom order list when moving [draggedId] to
/// [targetIndex] within the currently visible [visibleBooks] slice.
List<int> reorderBookIds({
  required List<Book> visibleBooks,
  required List<int> existingCustomOrder,
  required int draggedId,
  required int targetIndex,
}) {
  final visibleIds = visibleBooks.map((b) => b.id).toList();
  final fromIdx = visibleIds.indexOf(draggedId);
  if (fromIdx == -1) return existingCustomOrder;
  final clampedTarget = targetIndex.clamp(0, visibleIds.length - 1);
  if (fromIdx == clampedTarget) return existingCustomOrder;

  visibleIds.removeAt(fromIdx);
  visibleIds.insert(clampedTarget, draggedId);

  // Preserve any hidden/filtered-out book IDs after the visible order.
  final visibleSet = visibleIds.toSet();
  final trailing = existingCustomOrder
      .where((id) => !visibleSet.contains(id))
      .toList(growable: false);
  return [...visibleIds, ...trailing];
}

/// Up to 6 most recently opened books for the top "Reading Now" swipe carousel.
final recentReadBooksProvider = Provider<List<Book>>((ref) {
  final books = ref.watch(allBooksProvider).asData?.value;
  if (books == null || books.isEmpty) return const [];
  final read = books.where((b) => b.lastReadAt != null).toList();
  if (read.isEmpty) return const [];
  read.sort((a, b) => b.lastReadAt!.compareTo(a.lastReadAt!));
  return read.take(6).toList();
});

final lastReadBookProvider = Provider<Book?>((ref) {
  final recent = ref.watch(recentReadBooksProvider);
  return recent.isEmpty ? null : recent.first;
});

class LibrarySelectionState {
  const LibrarySelectionState({
    this.isActive = false,
    this.selectedIds = const {},
  });

  final bool isActive;
  final Set<int> selectedIds;

  bool isSelected(int id) => selectedIds.contains(id);
}

class LibrarySelectionNotifier extends Notifier<LibrarySelectionState> {
  @override
  LibrarySelectionState build() => const LibrarySelectionState();

  void enterWith(int bookId) {
    state = LibrarySelectionState(isActive: true, selectedIds: {bookId});
  }

  void toggleMode() {
    state = state.isActive
        ? const LibrarySelectionState()
        : const LibrarySelectionState(isActive: true);
  }

  void toggle(int bookId) {
    final next = Set<int>.from(state.selectedIds);
    if (!next.add(bookId)) {
      next.remove(bookId);
    }
    state = LibrarySelectionState(isActive: true, selectedIds: next);
  }

  void selectAll(Iterable<int> ids) {
    state = LibrarySelectionState(
      isActive: true,
      selectedIds: Set<int>.from(ids),
    );
  }

  void clear() {
    state = const LibrarySelectionState();
  }
}

final librarySelectionProvider =
    NotifierProvider<LibrarySelectionNotifier, LibrarySelectionState>(
      LibrarySelectionNotifier.new,
    );

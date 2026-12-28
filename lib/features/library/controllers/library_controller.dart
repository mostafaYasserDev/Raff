import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';

class LibraryFilterState {
  const LibraryFilterState({
    this.searchQuery = '',
    this.selectedShelfId,
    this.onlyFavorites = false,
    this.sortOrder = LibrarySortOrder.recentRead,
    this.isGridView = true,
  });

  final String searchQuery;
  final int? selectedShelfId;
  final bool onlyFavorites;
  final LibrarySortOrder sortOrder;
  final bool isGridView;

  LibraryFilterState copyWith({
    String? searchQuery,
    int? selectedShelfId,
    bool clearShelf = false,
    bool? onlyFavorites,
    LibrarySortOrder? sortOrder,
    bool? isGridView,
  }) {
    return LibraryFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedShelfId:
          clearShelf ? null : (selectedShelfId ?? this.selectedShelfId),
      onlyFavorites: onlyFavorites ?? this.onlyFavorites,
      sortOrder: sortOrder ?? this.sortOrder,
      isGridView: isGridView ?? this.isGridView,
    );
  }
}

class LibraryFilterNotifier extends Notifier<LibraryFilterState> {
  @override
  LibraryFilterState build() => const LibraryFilterState();

  void setSearch(String q) => state = state.copyWith(searchQuery: q);

  void selectAll() =>
      state = state.copyWith(clearShelf: true, onlyFavorites: false);

  void selectFavorites() =>
      state = state.copyWith(clearShelf: true, onlyFavorites: true);

  void selectShelf(int shelfId) =>
      state = state.copyWith(selectedShelfId: shelfId, onlyFavorites: false);

  void setSortOrder(LibrarySortOrder order) =>
      state = state.copyWith(sortOrder: order);

  void toggleViewMode() =>
      state = state.copyWith(isGridView: !state.isGridView);
}

final libraryFilterProvider =
    NotifierProvider<LibraryFilterNotifier, LibraryFilterState>(
  LibraryFilterNotifier.new,
);

double bookProgressRatio(Book book) {
  if (book.pageCount <= 0) return 0;
  return (book.lastPage / book.pageCount).clamp(0.0, 1.0);
}

final filteredBooksProvider = Provider<AsyncValue<List<Book>>>((ref) {
  final booksAsync = ref.watch(allBooksProvider);
  final filter = ref.watch(libraryFilterProvider);

  return booksAsync.whenData((books) {
    final q = filter.searchQuery.trim().toLowerCase();
    var result = books.where((b) {
      if (filter.onlyFavorites && !b.isFavorite) return false;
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

    switch (filter.sortOrder) {
      case LibrarySortOrder.recentRead:
        result.sort((a, b) {
          final da = a.lastReadAt ?? a.addedAt;
          final db = b.lastReadAt ?? b.addedAt;
          return db.compareTo(da);
        });
      case LibrarySortOrder.recentlyAdded:
        result.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      case LibrarySortOrder.title:
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case LibrarySortOrder.progress:
        result.sort(
          (a, b) => bookProgressRatio(b).compareTo(bookProgressRatio(a)),
        );
    }
    return result;
  });
});

final lastReadBookProvider = Provider<Book?>((ref) {
  final books = ref.watch(allBooksProvider).asData?.value;
  if (books == null || books.isEmpty) return null;
  final read = books.where((b) => b.lastReadAt != null).toList();
  if (read.isEmpty) return null;
  read.sort((a, b) => b.lastReadAt!.compareTo(a.lastReadAt!));
  return read.first;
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

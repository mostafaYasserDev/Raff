import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

class BookmarkWithBook {
  const BookmarkWithBook({required this.bookmark, required this.book});
  final Bookmark bookmark;
  final Book book;
}

class HighlightWithBook {
  const HighlightWithBook({required this.highlight, required this.book});
  final Highlight highlight;
  final Book book;
}

class BookSnapshot {
  const BookSnapshot({
    required this.book,
    required this.bookmarks,
    required this.highlights,
  });

  final Book book;
  final List<Bookmark> bookmarks;
  final List<Highlight> highlights;
}

class LibraryRepository {
  LibraryRepository(this._db);

  final AppDatabase _db;

  // ── Books ──────────────────────────────────────────────────────────────────

  Stream<List<Book>> watchAllBooks() {
    return (_db.select(_db.books)..orderBy([
          (t) => OrderingTerm(
            expression: t.lastReadAt,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          (t) => OrderingTerm(expression: t.addedAt, mode: OrderingMode.desc),
        ]))
        .watch();
  }

  Stream<List<Book>> watchFavoriteBooks() {
    return (_db.select(_db.books)
          ..where((t) => t.isFavorite.equals(true))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.lastReadAt, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.addedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<Book?> watchBook(int id) {
    return (_db.select(
      _db.books,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<Book?> findByHash(String hash) {
    return (_db.select(
      _db.books,
    )..where((t) => t.contentHash.equals(hash))).getSingleOrNull();
  }

  Future<int> insertBook(BooksCompanion entry) {
    return _db.into(_db.books).insert(entry);
  }

  Future<void> updateProgress({
    required int bookId,
    required int lastPage,
    required int pageCount,
    int? maxReachedPage,
    double? lastZoom,
  }) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(
        lastPage: Value(lastPage),
        pageCount: pageCount > 0 ? Value(pageCount) : const Value.absent(),
        maxReachedPage: maxReachedPage != null
            ? Value(maxReachedPage)
            : const Value.absent(),
        lastZoom: lastZoom != null ? Value(lastZoom) : const Value.absent(),
        lastReadAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateMarginCrop(int bookId, double percent) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(marginCropPercent: Value(percent.clamp(0.0, 0.30))),
    );
  }

  Future<void> assignShelfBatch(List<int> bookIds, int? shelfId) async {
    if (bookIds.isEmpty) return;
    await (_db.update(_db.books)..where((t) => t.id.isIn(bookIds))).write(
      BooksCompanion(shelfId: Value(shelfId)),
    );
  }

  Future<void> setFavoriteBatch(List<int> bookIds, bool isFavorite) async {
    if (bookIds.isEmpty) return;
    await (_db.update(_db.books)..where((t) => t.id.isIn(bookIds))).write(
      BooksCompanion(isFavorite: Value(isFavorite)),
    );
  }

  Future<void> deleteBooksBatch(List<int> bookIds) async {
    if (bookIds.isEmpty) return;
    await (_db.delete(_db.books)..where((t) => t.id.isIn(bookIds))).go();
  }

  Future<void> updateCoverPath(
    int bookId,
    String coverPath,
    int pageCount,
  ) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(
        coverPath: Value(coverPath),
        pageCount: pageCount > 0 ? Value(pageCount) : const Value.absent(),
      ),
    );
  }

  Future<void> updateBookPreferences({
    required int bookId,
    BookScrollMode? scrollMode,
    BookReadingDirection? readingDirection,
  }) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(
        scrollMode: scrollMode != null
            ? Value(scrollMode.name)
            : const Value.absent(),
        readingDirection: readingDirection != null
            ? Value(readingDirection.name)
            : const Value.absent(),
      ),
    );
  }

  Future<void> toggleFavorite(int bookId, bool current) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(isFavorite: Value(!current)),
    );
  }

  Future<void> updateBookFilePath(int bookId, String newPath) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(filePath: Value(newPath)),
    );
  }

  Future<void> assignShelf(int bookId, int? shelfId) async {
    await (_db.update(_db.books)..where((t) => t.id.equals(bookId))).write(
      BooksCompanion(shelfId: Value(shelfId)),
    );
  }

  Future<void> deleteBook(int bookId) async {
    await (_db.delete(_db.books)..where((t) => t.id.equals(bookId))).go();
  }

  // ── Shelves ────────────────────────────────────────────────────────────────

  Stream<List<Shelve>> watchShelves() {
    return (_db.select(_db.shelves)..orderBy([
          (t) => OrderingTerm(expression: t.sortOrder),
          (t) => OrderingTerm(expression: t.createdAt),
        ]))
        .watch();
  }

  Future<int> createShelf(String name) async {
    return _db
        .into(_db.shelves)
        .insert(ShelvesCompanion.insert(name: name.trim()));
  }

  Future<void> renameShelf(int shelfId, String newName) async {
    await (_db.update(_db.shelves)..where((t) => t.id.equals(shelfId))).write(
      ShelvesCompanion(name: Value(newName.trim())),
    );
  }

  Future<void> deleteShelf(int shelfId) async {
    await (_db.delete(_db.shelves)..where((t) => t.id.equals(shelfId))).go();
  }

  // ── Bookmarks ──────────────────────────────────────────────────────────────

  Stream<List<Bookmark>> watchBookmarksForBook(int bookId) {
    return (_db.select(_db.bookmarks)
          ..where((t) => t.bookId.equals(bookId))
          ..orderBy([(t) => OrderingTerm(expression: t.pageNumber)]))
        .watch();
  }

  Stream<List<BookmarkWithBook>> watchAllBookmarksWithBooks() {
    final query = _db.select(_db.bookmarks).join([
      innerJoin(_db.books, _db.books.id.equalsExp(_db.bookmarks.bookId)),
    ])..orderBy([OrderingTerm.desc(_db.bookmarks.createdAt)]);

    return query.watch().map((rows) {
      return rows
          .map(
            (r) => BookmarkWithBook(
              bookmark: r.readTable(_db.bookmarks),
              book: r.readTable(_db.books),
            ),
          )
          .toList();
    });
  }

  Future<int> addBookmark({
    required int bookId,
    required int pageNumber,
    String? note,
  }) async {
    return _db
        .into(_db.bookmarks)
        .insert(
          BookmarksCompanion.insert(
            bookId: bookId,
            pageNumber: pageNumber,
            note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
          ),
        );
  }

  Future<void> deleteBookmark(int bookmarkId) async {
    await (_db.delete(
      _db.bookmarks,
    )..where((t) => t.id.equals(bookmarkId))).go();
  }

  Future<void> deleteBookmarkByBookAndPage(int bookId, int pageNumber) async {
    await (_db.delete(_db.bookmarks)..where(
          (t) => t.bookId.equals(bookId) & t.pageNumber.equals(pageNumber),
        ))
        .go();
  }

  // ── Highlights ─────────────────────────────────────────────────────────────

  Stream<List<Highlight>> watchHighlightsForBook(int bookId) {
    return (_db.select(_db.highlights)
          ..where((t) => t.bookId.equals(bookId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.pageNumber),
            (t) => OrderingTerm(expression: t.createdAt),
          ]))
        .watch();
  }

  Stream<List<HighlightWithBook>> watchAllHighlightsWithBooks() {
    final query = _db.select(_db.highlights).join([
      innerJoin(_db.books, _db.books.id.equalsExp(_db.highlights.bookId)),
    ])..orderBy([OrderingTerm.desc(_db.highlights.createdAt)]);

    return query.watch().map((rows) {
      return rows
          .map(
            (r) => HighlightWithBook(
              highlight: r.readTable(_db.highlights),
              book: r.readTable(_db.books),
            ),
          )
          .toList();
    });
  }

  Future<int> addHighlight({
    required int bookId,
    required int pageNumber,
    required String selectedText,
    required String colorHex,
    String? note,
    String highlightType = 'text',
    String? rectsJson,
    String? strokesJson,
    bool isOrganic = false,
  }) async {
    return _db
        .into(_db.highlights)
        .insert(
          HighlightsCompanion.insert(
            bookId: bookId,
            pageNumber: pageNumber,
            selectedText: selectedText.trim(),
            colorHex: Value(colorHex),
            note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
            highlightType: Value(highlightType),
            rectsJson: Value(rectsJson),
            strokesJson: Value(strokesJson),
            isOrganic: Value(isOrganic),
          ),
        );
  }

  Future<void> deleteHighlight(int highlightId) async {
    await (_db.delete(
      _db.highlights,
    )..where((t) => t.id.equals(highlightId))).go();
  }

  Future<void> updateHighlightContent({
    required int id,
    required String selectedText,
    required String rectsJson,
  }) async {
    await (_db.update(_db.highlights)..where((t) => t.id.equals(id))).write(
      HighlightsCompanion(
        selectedText: Value(selectedText.trim()),
        rectsJson: Value(rectsJson),
      ),
    );
  }

  Future<void> updateHighlightMeta({
    required int id,
    String? colorHex,
    String? note,
    bool updateNote = false,
  }) async {
    await (_db.update(_db.highlights)..where((t) => t.id.equals(id))).write(
      HighlightsCompanion(
        colorHex: colorHex != null ? Value(colorHex) : const Value.absent(),
        note: updateNote
            ? Value(note?.trim().isEmpty == true ? null : note?.trim())
            : const Value.absent(),
      ),
    );
  }

  Future<void> updateHighlightGeometry({
    required int id,
    String? selectedText,
    String? rectsJson,
    String? strokesJson,
  }) async {
    await (_db.update(_db.highlights)..where((t) => t.id.equals(id))).write(
      HighlightsCompanion(
        selectedText: selectedText != null
            ? Value(selectedText.trim())
            : const Value.absent(),
        rectsJson: rectsJson != null ? Value(rectsJson) : const Value.absent(),
        strokesJson: strokesJson != null
            ? Value(strokesJson)
            : const Value.absent(),
      ),
    );
  }

  Future<void> upsertHighlight(Highlight h) async {
    await _db
        .into(_db.highlights)
        .insertOnConflictUpdate(
          HighlightsCompanion.insert(
            id: Value(h.id),
            bookId: h.bookId,
            pageNumber: h.pageNumber,
            selectedText: h.selectedText,
            colorHex: Value(h.colorHex),
            note: Value(h.note),
            highlightType: Value(h.highlightType),
            rectsJson: Value(h.rectsJson),
            strokesJson: Value(h.strokesJson),
            isOrganic: Value(h.isOrganic),
            createdAt: Value(h.createdAt),
          ),
        );
  }

  Future<void> clearAllCoverPaths() async {
    await _db
        .update(_db.books)
        .write(const BooksCompanion(coverPath: Value(null)));
  }

  // ── Undo / Restore Helpers ─────────────────────────────────────────────────

  Future<List<BookSnapshot>> captureBookSnapshots(List<int> bookIds) async {
    if (bookIds.isEmpty) return const [];
    return _db.transaction(() async {
      final books = await (_db.select(
        _db.books,
      )..where((t) => t.id.isIn(bookIds))).get();
      if (books.isEmpty) return const [];
      final foundIds = books.map((b) => b.id).toList();
      final allBms = await (_db.select(
        _db.bookmarks,
      )..where((t) => t.bookId.isIn(foundIds))).get();
      final allHls = await (_db.select(
        _db.highlights,
      )..where((t) => t.bookId.isIn(foundIds))).get();

      final bmByBook = <int, List<Bookmark>>{};
      for (final bm in allBms) {
        (bmByBook[bm.bookId] ??= []).add(bm);
      }
      final hlByBook = <int, List<Highlight>>{};
      for (final hl in allHls) {
        (hlByBook[hl.bookId] ??= []).add(hl);
      }
      return [
        for (final book in books)
          BookSnapshot(
            book: book,
            bookmarks: bmByBook[book.id] ?? const [],
            highlights: hlByBook[book.id] ?? const [],
          ),
      ];
    });
  }

  Future<void> restoreBookSnapshots(List<BookSnapshot> snapshots) async {
    if (snapshots.isEmpty) return;
    await _db.transaction(() async {
      for (final snap in snapshots) {
        final conflict =
            await (_db.select(_db.books)
                  ..where((t) => t.contentHash.equals(snap.book.contentHash)))
                .getSingleOrNull();
        if (conflict != null && conflict.id != snap.book.id) {
          continue;
        }
        await _db
            .into(_db.books)
            .insert(snap.book, mode: InsertMode.insertOrIgnore);
        for (final bm in snap.bookmarks) {
          await _db
              .into(_db.bookmarks)
              .insert(bm, mode: InsertMode.insertOrIgnore);
        }
        for (final hl in snap.highlights) {
          await _db
              .into(_db.highlights)
              .insert(hl, mode: InsertMode.insertOrIgnore);
        }
      }
    });
  }

  Future<bool> hasBookWithHash(String hash) async {
    final row = await (_db.select(
      _db.books,
    )..where((t) => t.contentHash.equals(hash))).getSingleOrNull();
    return row != null;
  }

  Future<bool> hasBookWithPath(String filePath) async {
    final row = await (_db.select(
      _db.books,
    )..where((t) => t.filePath.equals(filePath))).getSingleOrNull();
    return row != null;
  }

  Future<bool> restoreBookmark(Bookmark bookmark) async {
    final parent = await (_db.select(
      _db.books,
    )..where((t) => t.id.equals(bookmark.bookId))).getSingleOrNull();
    if (parent == null) return false;
    await _db
        .into(_db.bookmarks)
        .insert(bookmark, mode: InsertMode.insertOrIgnore);
    return true;
  }

  Future<bool> restoreHighlight(Highlight highlight) async {
    final parent = await (_db.select(
      _db.books,
    )..where((t) => t.id.equals(highlight.bookId))).getSingleOrNull();
    if (parent == null) return false;
    await _db
        .into(_db.highlights)
        .insert(highlight, mode: InsertMode.insertOrIgnore);
    return true;
  }
}

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(ref.watch(appDatabaseProvider));
});

final allBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAllBooks();
});

final bookByIdProvider = StreamProvider.autoDispose.family<Book?, int>((
  ref,
  bookId,
) {
  return ref.watch(libraryRepositoryProvider).watchBook(bookId);
});

final favoriteBooksProvider = StreamProvider<List<Book>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchFavoriteBooks();
});

final shelvesProvider = StreamProvider<List<Shelve>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchShelves();
});

final allBookmarksProvider = StreamProvider<List<BookmarkWithBook>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAllBookmarksWithBooks();
});

final allHighlightsProvider = StreamProvider<List<HighlightWithBook>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAllHighlightsWithBooks();
});

final bookBookmarksProvider = StreamProvider.autoDispose
    .family<List<Bookmark>, int>((ref, bookId) {
      return ref.watch(libraryRepositoryProvider).watchBookmarksForBook(bookId);
    });

final bookHighlightsProvider = StreamProvider.autoDispose
    .family<List<Highlight>, int>((ref, bookId) {
      return ref
          .watch(libraryRepositoryProvider)
          .watchHighlightsForBook(bookId);
    });

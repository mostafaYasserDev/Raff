import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Shelves extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Books extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 240)();
  TextColumn get author => text().nullable()();
  TextColumn get format => text().withDefault(const Constant('pdf'))();
  TextColumn get filePath => text()();
  BoolColumn get isCopiedLocally =>
      boolean().withDefault(const Constant(false))();
  IntColumn get fileSizeBytes => integer().withDefault(const Constant(0))();
  TextColumn get contentHash => text().unique()();
  TextColumn get coverPath => text().nullable()();
  IntColumn get pageCount => integer().withDefault(const Constant(0))();
  IntColumn get lastPage => integer().withDefault(const Constant(1))();
  IntColumn get maxReachedPage => integer().withDefault(const Constant(1))();
  RealColumn get marginCropPercent =>
      real().withDefault(const Constant(0.0))();
  RealColumn get lastZoom => real().withDefault(const Constant(1.0))();
  TextColumn get readingDirection =>
      text().withDefault(const Constant('rtl'))();
  TextColumn get scrollMode =>
      text().withDefault(const Constant('vertical'))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get shelfId =>
      integer().nullable().references(Shelves, #id, onDelete: KeyAction.setNull)();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastReadAt => dateTime().nullable()();
}

class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId =>
      integer().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get pageNumber => integer()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Text & freehand highlights inside PDF books (with optional color & note).
class Highlights extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId =>
      integer().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get pageNumber => integer()();
  TextColumn get selectedText => text()();
  TextColumn get colorHex =>
      text().withDefault(const Constant('#F2D06B'))();
  TextColumn get note => text().nullable()();
  /// 'text' or 'freehand'
  TextColumn get highlightType =>
      text().withDefault(const Constant('text'))();
  /// Serialized JSON bounding rects normalized to page coordinates.
  TextColumn get rectsJson => text().nullable()();
  /// Serialized JSON strokes for freehand highlights (normalized 0..1 coords).
  TextColumn get strokesJson => text().nullable()();
  /// Whether this highlight uses the hand-drawn organic/wobbly edge style.
  BoolColumn get isOrganic => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(tables: [Shelves, Books, Bookmarks, Highlights])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.addColumn(books, books.maxReachedPage);
            await migrator.addColumn(books, books.marginCropPercent);
            await migrator.addColumn(highlights, highlights.highlightType);
            await migrator.addColumn(highlights, highlights.strokesJson);
            await migrator.addColumn(highlights, highlights.isOrganic);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationSupportDirectory();
    final dbFile = File(p.join(dir.path, 'raff_library.sqlite'));
    return NativeDatabase.createInBackground(dbFile);
  });
}

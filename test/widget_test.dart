import 'dart:ui';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/presentation/widgets/spine_shelf_view.dart';
import 'package:raff/features/library/services/cover_color_extractor.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/ocr/models/ocr_model_info.dart';
import 'package:raff/features/ocr/services/waraqa_ocr_service.dart';
import 'package:raff/features/quotes/models/quote_card_theme.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';
import 'package:raff/features/reader/services/highlight_merge_helper.dart';
import 'package:raff/features/settings/presentation/book_folders_page.dart';
import 'package:raff/features/reader/services/highlight_geometry.dart';
import 'package:raff/features/reader/services/pdf_line_detector.dart';
import 'package:raff/features/reader/services/smart_highlight_snapper.dart';
import 'package:raff/features/settings/services/raff_backup_service.dart';

void main() {
  late AppDatabase db;
  late LibraryRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'insert book, prevent duplicate hash, update progress & max page',
    () async {
      final id = await repo.insertBook(
        BooksCompanion.insert(
          title: 'مقدمة ابن خلدون',
          filePath: '/books/muqaddimah.pdf',
          contentHash: 'hash-1',
          pageCount: const Value(500),
        ),
      );

      final found = await repo.findByHash('hash-1');
      expect(found, isNotNull);
      expect(found!.id, id);

      await repo.updateProgress(
        bookId: id,
        lastPage: 125,
        pageCount: 500,
        maxReachedPage: 200,
      );
      await repo.updateMarginCrop(id, 0.14);

      final updated = await repo.findByHash('hash-1');
      expect(updated!.lastPage, 125);
      expect(updated.maxReachedPage, 200);
      expect(updated.marginCropPercent, closeTo(0.14, 0.001));
      expect(bookProgressRatio(updated), closeTo(0.25, 0.001));
    },
  );

  test(
    'shelves, rename, batch actions, bookmarks, and freehand highlights',
    () async {
      final shelfId = await repo.createShelf('روايات');
      await repo.renameShelf(shelfId, 'روايات عربية');

      final b1 = await repo.insertBook(
        BooksCompanion.insert(
          title: 'ثلاثية غرناطة',
          filePath: '/books/granada.pdf',
          contentHash: 'hash-2',
          pageCount: const Value(320),
        ),
      );
      final b2 = await repo.insertBook(
        BooksCompanion.insert(
          title: 'أولاد حارتنا',
          filePath: '/books/awlad.pdf',
          contentHash: 'hash-3',
          pageCount: const Value(400),
        ),
      );

      await repo.assignShelfBatch([b1, b2], shelfId);
      await repo.setFavoriteBatch([b1, b2], true);

      final all = await repo.watchAllBooks().first;
      expect(all.where((b) => b.shelfId == shelfId).length, 2);
      expect(all.where((b) => b.isFavorite).length, 2);

      await repo.addBookmark(bookId: b1, pageNumber: 42, note: 'مشهد مهم');
      await repo.addHighlight(
        bookId: b1,
        pageNumber: 42,
        selectedText: 'لا غالب إلا الله',
        colorHex: '#F2D06B',
        note: 'اقتباس جميل',
        isOrganic: true,
      );
      await repo.addHighlight(
        bookId: b1,
        pageNumber: 43,
        selectedText: 'تظليل يدوي',
        colorHex: '#8EC5A0',
        highlightType: 'freehand',
        strokesJson: '{"w":0.03,"p":[{"x":0.1,"y":0.2},{"x":0.5,"y":0.2}]}',
      );

      final highlights = await repo.watchHighlightsForBook(b1).first;
      expect(highlights.length, 2);
      expect(highlights.any((h) => h.highlightType == 'freehand'), isTrue);
      expect(highlights.any((h) => h.isOrganic), isTrue);

      await repo.deleteBooksBatch([b2]);
      final remaining = await repo.watchAllBooks().first;
      expect(remaining.length, 1);
    },
  );

  test('mergePdfLineRects merges fragmented word boxes on same line', () {
    final merged = HighlightGeometry.mergePdfLineRects(
      const [
        Rect.fromLTRB(50, 700, 110, 720),
        Rect.fromLTRB(125, 701, 210, 720),
        Rect.fromLTRB(228, 700, 310, 719),
        Rect.fromLTRB(60, 660, 180, 680),
      ],
      pageWidth: 400,
      pageHeight: 800,
    );
    expect(merged.length, 2);
    expect(merged.first['l']!, lessThan(50 / 400));
    expect(merged.first['r']!, greaterThan(310 / 400));
  });

  test('reading enums parse safely with defaults', () {
    expect(AppThemePalette.fromKey('sepia'), AppThemePalette.sepia);
    expect(AppThemePalette.fromKey('unknown'), AppThemePalette.paper);
    expect(AppAccentChoice.fromKey('ink'), AppAccentChoice.ink);
    expect(BookFormat.fromPath('/a/novel.epub'), BookFormat.epub);
    expect(BookFormat.fromPath('/a/book.pdf'), BookFormat.pdf);
  });

  test('SmartHighlightSnapper detects scanned ink line bands without OCR', () {
    const w = 200;
    const h = 200;
    final gray = Uint8List.fromList(List.filled(w * h, 235));
    for (int y = 40; y <= 55; y++) {
      for (int x = 20; x <= 180; x += 2) {
        gray[y * w + x] = 35;
      }
    }
    for (int y = 90; y <= 105; y++) {
      for (int x = 20; x <= 180; x += 2) {
        gray[y * w + x] = 40;
      }
    }
    final detected = SmartHighlightSnapper.findInkLineBands(
      grayscale: gray,
      imageWidth: w,
      imageHeight: h,
      normalizedSelection: const Rect.fromLTRB(0.1, 0.15, 0.9, 0.60),
    );
    expect(detected.length, 2);
    expect(detected.first.top, closeTo(40 / h, 0.02));
    expect(detected.first.bottom, closeTo(56 / h, 0.02));
    expect(detected.last.top, closeTo(90 / h, 0.02));
  });

  test('SmartHighlightSnapper fallback produces a clean straight band', () {
    final fallback = SmartHighlightSnapper.buildFallbackStraightBand(
      const Rect.fromLTRB(0.12, 0.40, 0.88, 0.41),
    );
    expect(fallback.length, 1);
    expect(fallback.first['l'], closeTo(0.12, 0.001));
    expect(fallback.first['r'], closeTo(0.88, 0.001));
    expect(fallback.first['b']! - fallback.first['t']!, greaterThan(0.02));
  });

  test(
    'Arabic diacritics merge into ONE single band without double strips',
    () {
      final merged = HighlightGeometry.mergePdfLineRects(
        const [
          Rect.fromLTRB(60, 700, 120, 722),
          Rect.fromLTRB(80, 724, 92, 730),
          Rect.fromLTRB(125, 700, 195, 722),
          Rect.fromLTRB(150, 692, 162, 698),
          Rect.fromLTRB(205, 700, 290, 722),
        ],
        pageWidth: 400,
        pageHeight: 800,
      );
      expect(merged.length, 1);
    },
  );

  test('applyReadingOrderMultiLine clips RTL Arabic multi-line properly', () {
    final clipped = SmartHighlightSnapper.applyReadingOrderMultiLine(
      lines: const [
        Rect.fromLTRB(0.06, 0.20, 0.94, 0.23),
        Rect.fromLTRB(0.06, 0.26, 0.94, 0.29),
        Rect.fromLTRB(0.06, 0.32, 0.94, 0.35),
      ],
      startNorm: const Offset(0.75, 0.215),
      endNorm: const Offset(0.35, 0.335),
      isRtl: true,
    );
    expect(clipped.length, 3);
    expect(clipped[0].right, closeTo(0.75, 0.001));
    expect(clipped[0].left, closeTo(0.06, 0.001));
    expect(clipped[1].left, closeTo(0.06, 0.001));
    expect(clipped[1].right, closeTo(0.94, 0.001));
    expect(clipped[2].left, closeTo(0.35, 0.001));
    expect(clipped[2].right, closeTo(0.94, 0.001));
  });

  test('PdfLineDetector drops corrupted tall OCR outlier boxes', () {
    final charRects = <PdfRect>[
      const PdfRect(300, 700, 320, 680),
      const PdfRect(275, 700, 298, 680),
      const PdfRect(250, 700, 272, 680),
      const PdfRect(220, 700, 246, 680),
      const PdfRect(300, 660, 320, 640),
      const PdfRect(275, 660, 298, 640),
      const PdfRect(250, 660, 272, 640),
      const PdfRect(220, 660, 246, 640),
      // Corrupted pillar outlier spanning 420 pts:
      const PdfRect(100, 720, 140, 300),
    ];
    final lines = PdfLineDetector.detectLinesFromTextLayer(
      fullText: 'أبجدهوزحط',
      charRects: charRects,
      pageWidth: 400,
      pageHeight: 800,
    );
    expect(lines, isNotNull);
    expect(lines!.length, 2);
    for (final line in lines) {
      expect(line.height, lessThan(0.06));
    }
  });

  test(
    'PdfLineDetector Otsu detects all 4 lines on a shadowed scanned page',
    () {
      const w = 300;
      const h = 400;
      final gray = Uint8List(w * h);
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          gray[y * w + x] = (195 + (x * 40 ~/ w)).clamp(0, 255);
        }
      }
      for (final startY in [60, 130, 200, 270]) {
        for (int y = startY; y < startY + 14; y++) {
          for (int x = 35; x < 265; x += 2) {
            gray[y * w + x] = 32;
          }
        }
      }
      final lines = PdfLineDetector.detectLinesFromRasterOtsu(
        grayscale: gray,
        imageWidth: w,
        imageHeight: h,
      );
      expect(lines.length, 4);
      for (final line in lines) {
        expect(line.height, lessThan(0.08));
        expect(line.width, greaterThan(0.65));
      }
    },
  );

  test('isLikelyFullTextPage rejects single-line Twitter watermark', () {
    // Exact real-world bug from book 225: 1 line at bottom y=0.970..0.987
    final isFull = PdfLineDetector.isLikelyFullTextPage(
      lines: const [Rect.fromLTRB(0.08, 0.970, 0.42, 0.987)],
      visibleCharCount: 22,
    );
    expect(isFull, isFalse);
  });

  test(
    'fuseOverlappingBands collapses duplicate OCR sub-lines into 1 band',
    () {
      // Exact coordinates observed in book 251 (الشعر سردًا) highlight 84!
      final fused = PdfLineDetector.fuseOverlappingBands(const [
        Rect.fromLTRB(0.126, 0.127, 0.880, 0.151),
        Rect.fromLTRB(0.126, 0.131, 0.880, 0.154),
      ], refLineH: 0.023);
      expect(fused.length, 1);
      expect(fused.first.top, closeTo(0.127, 0.001));
      expect(fused.first.bottom, closeTo(0.154, 0.001));
    },
  );

  test(
    'snapSpanToWords highlights exact 2 words without spilling whole line',
    () {
      final words = const [
        Rect.fromLTRB(0.10, 0.20, 0.24, 0.23),
        Rect.fromLTRB(0.28, 0.20, 0.44, 0.23),
        Rect.fromLTRB(0.48, 0.20, 0.65, 0.23),
        Rect.fromLTRB(0.69, 0.20, 0.88, 0.23),
      ];
      final snapped = SmartHighlightSnapper.snapSpanToWords(
        words: words,
        rawLeft: 0.31,
        rawRight: 0.60,
      );
      // Must snap strictly to words #2 and #3 (0.28 .. 0.65)
      expect(snapped.left, closeTo(0.28, 0.001));
      expect(snapped.right, closeTo(0.65, 0.001));
    },
  );

  test(
    'capture & restore book snapshots preserves bookmarks and highlights',
    () async {
      final bookId = await repo.insertBook(
        BooksCompanion.insert(
          title: 'كتاب للتراجع',
          filePath: '/tmp/undo_test.pdf',
          contentHash: 'undo-hash-1',
          pageCount: const Value(120),
          lastPage: const Value(42),
          maxReachedPage: const Value(50),
        ),
      );
      await repo.addBookmark(
        bookId: bookId,
        pageNumber: 10,
        note: 'علامة مهمة',
      );
      await repo.addHighlight(
        bookId: bookId,
        pageNumber: 12,
        selectedText: 'اقتباس للاختبار',
        colorHex: '#F2D06B',
      );

      final snapshots = await repo.captureBookSnapshots([bookId]);
      expect(snapshots.length, 1);
      expect(snapshots.first.bookmarks.length, 1);
      expect(snapshots.first.highlights.length, 1);

      await repo.deleteBooksBatch([bookId]);
      expect(await repo.watchBook(bookId).first, isNull);

      await repo.restoreBookSnapshots(snapshots);
      final restoredBook = await repo.watchBook(bookId).first;
      expect(restoredBook, isNotNull);
      expect(restoredBook!.lastPage, 42);
      expect(restoredBook.maxReachedPage, 50);
      expect((await repo.watchBookmarksForBook(bookId).first).length, 1);
      expect((await repo.watchHighlightsForBook(bookId).first).length, 1);
    },
  );

  test(
    'SpineShelfLayout scales thickness by pageCount and wraps rows safely',
    () {
      final now = DateTime.now();
      Book makeBook(int id, int pages) => Book(
        id: id,
        title: 'كتاب $id',
        format: 'pdf',
        filePath: '/tmp/$id.pdf',
        isCopiedLocally: false,
        fileSizeBytes: 1024,
        contentHash: 'hash-$id',
        pageCount: pages,
        lastPage: 1,
        maxReachedPage: 1,
        lastZoom: 1.0,
        marginCropPercent: 0.0,
        readingDirection: 'rtl',
        scrollMode: 'vertical',
        isFavorite: false,
        addedAt: now,
      );

      final slim = makeBook(1, 30);
      final thick = makeBook(2, 1200);
      expect(
        SpineShelfLayout.spineWidthFor(thick),
        greaterThan(SpineShelfLayout.spineWidthFor(slim)),
      );

      final books = [for (var i = 0; i < 12; i++) makeBook(i, 100 + i * 90)];
      const maxRowW = 240.0;
      final rows = SpineShelfLayout.packIntoShelves(books, maxRowW);
      expect(rows.length, greaterThan(1));
      for (final row in rows) {
        final totalW =
            row.fold<double>(
              0,
              (sum, b) => sum + SpineShelfLayout.spineWidthFor(b),
            ) +
            (row.length - 1) * SpineShelfLayout.spineGap;
        expect(totalW, lessThanOrEqualTo(maxRowW + 0.01));
      }
    },
  );

  test(
    'CoverColorExtractor leatherToneFrom derives distinct deep readable tones',
    () {
      const redCover = Color(0xFFB33A2E);
      const blueCover = Color(0xFF2B5B84);
      final redLeather = CoverColorExtractor.leatherToneFrom(redCover);
      final blueLeather = CoverColorExtractor.leatherToneFrom(blueCover);

      expect(redLeather.toARGB32(), isNot(equals(blueLeather.toARGB32())));
      expect(
        HSLColor.fromColor(redLeather).lightness,
        inInclusiveRange(0.15, 0.28),
      );
      expect(
        HSLColor.fromColor(blueLeather).lightness,
        inInclusiveRange(0.15, 0.28),
      );

      final plate = CoverColorExtractor.titlePlateColorFor(redLeather);
      expect(plate.toARGB32(), isNot(equals(redLeather.toARGB32())));
    },
  );

  test('sortBooksWithPins keeps pinned books anchored and reorderBookIds preserves hidden items', () {
    final base = DateTime(2026, 1, 1);
    Book make(int id, int day) => Book(
      id: id,
      title: 'Book $id',
      format: 'pdf',
      filePath: '/tmp/$id.pdf',
      isCopiedLocally: false,
      fileSizeBytes: 100,
      contentHash: 'h-$id',
      pageCount: 150,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: base.add(Duration(days: day)),
    );

    final b1 = make(1, 1);
    final b2 = make(2, 2);
    final b3 = make(3, 3);
    final b4 = make(4, 4);

    final sorted = sortBooksWithPins(
      [b1, b2, b3, b4],
      order: LibrarySortOrder.custom,
      customOrder: [3, 1, 2],
      pinnedIds: {2},
    );
    // Pinned book #2 stays first; new book #4 appears before saved custom items.
    expect(sorted.map((b) => b.id).toList(), [2, 4, 3, 1]);

    final reordered = reorderBookIds(
      visibleBooks: [b2, b3, b1],
      existingCustomOrder: [2, 3, 1, 99],
      draggedId: 1,
      targetIndex: 0,
    );
    expect(reordered, [1, 2, 3, 99]);

    final placements = SpineShelfLayout.computePlacements(
      books: [b1, b2, b3],
      totalWidth: 360,
      isRtl: true,
    );
    expect(placements.length, 3);
    expect(placements.first.left, greaterThan(placements.last.left));

    final idx = SpineShelfLayout.findInsertionIndex(
      localPosition: Offset(placements.first.left + 30, 100),
      remainingBooks: [b1, b2, b3],
      totalWidth: 360,
      isRtl: true,
    );
    expect(idx, 0);
  });

  test('sortBooksWithPins keeps pinned books anchored and reorderBookIds preserves hidden items', () {
    final base = DateTime(2026, 1, 1);
    Book make(int id, int day) => Book(
      id: id,
      title: 'Book $id',
      format: 'pdf',
      filePath: '/tmp/$id.pdf',
      isCopiedLocally: false,
      fileSizeBytes: 100,
      contentHash: 'h-$id',
      pageCount: 150,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: base.add(Duration(days: day)),
    );

    final b1 = make(1, 1);
    final b2 = make(2, 2);
    final b3 = make(3, 3);
    final b4 = make(4, 4);

    final sorted = sortBooksWithPins(
      [b1, b2, b3, b4],
      order: LibrarySortOrder.custom,
      customOrder: [3, 1, 2],
      pinnedIds: {2},
    );
    // Pinned book #2 stays first; new book #4 appears before saved custom items.
    expect(sorted.map((b) => b.id).toList(), [2, 4, 3, 1]);

    final reordered = reorderBookIds(
      visibleBooks: [b2, b3, b1],
      existingCustomOrder: [2, 3, 1, 99],
      draggedId: 1,
      targetIndex: 0,
    );
    expect(reordered, [1, 2, 3, 99]);

    final placements = SpineShelfLayout.computePlacements(
      books: [b1, b2, b3],
      totalWidth: 360,
      isRtl: true,
    );
    expect(placements.length, 3);
    expect(placements.first.left, greaterThan(placements.last.left));

    final idx = SpineShelfLayout.findInsertionIndex(
      localPosition: Offset(placements.first.left + 30, 100),
      remainingBooks: [b1, b2, b3],
      totalWidth: 360,
      isRtl: true,
    );
    expect(idx, 0);
  });

  test('RaffBackupService encrypts .raff with Argon2id + XChaCha20-Poly1305 and fails closed on tamper', () async {
    expect(AppThemeMode.fromKey('dark'), AppThemeMode.dark);
    expect(AppThemeMode.fromKey('unknown'), AppThemeMode.light);

    final sample = <String, dynamic>{
      'schema': 1,
      'note': 'اقتباس مشفّر بالعربية',
      'count': 42,
    };

    // Use lighter test KDF params so unit tests finish fast while exercising
    // the exact Argon2id + XChaCha20-Poly1305 + AAD pipeline.
    final protectedBytes = await RaffBackupService.encodePayloadBytes(
      sample,
      passphrase: 'strong-test-passphrase',
      memoryKiB: 2048,
      iterations: 1,
    );
    final meta = RaffBackupService.inspectHeader(protectedBytes);
    expect(meta.version, 1);
    expect(meta.passphraseProtected, isTrue);

    // Missing passphrase rejected immediately
    await expectLater(
      () => RaffBackupService.decodePayloadBytes(protectedBytes),
      throwsA(
        isA<RaffBackupException>().having(
          (e) => e.code,
          'code',
          RaffBackupErrorCode.passphraseRequired,
        ),
      ),
    );

    // Wrong passphrase rejected
    await expectLater(
      () => RaffBackupService.decodePayloadBytes(
        protectedBytes,
        passphrase: 'wrong',
      ),
      throwsA(
        isA<RaffBackupException>().having(
          (e) => e.code,
          'code',
          RaffBackupErrorCode.authenticationFailed,
        ),
      ),
    );

    // Flipping a single byte in the authenticated header (AAD) fails closed
    final tampered = Uint8List.fromList(protectedBytes);
    tampered[10] = tampered[10] ^ 0x01;
    await expectLater(
      () => RaffBackupService.decodePayloadBytes(
        tampered,
        passphrase: 'strong-test-passphrase',
      ),
      throwsA(isA<RaffBackupException>()),
    );

    // Valid passphrase restores exact payload
    final decoded = await RaffBackupService.decodePayloadBytes(
      protectedBytes,
      passphrase: 'strong-test-passphrase',
    );
    expect(decoded['note'], 'اقتباس مشفّر بالعربية');
    expect(decoded['count'], 42);
  });

  test('applyDisplayFilters hides short/small books non-destructively and hysteresis prevents jitter', () {
    final now = DateTime(2026, 1, 1);
    Book make(int id, int bytes, int pages) => Book(
      id: id,
      title: 'B$id',
      format: 'pdf',
      filePath: '/tmp/$id.pdf',
      isCopiedLocally: false,
      fileSizeBytes: bytes,
      contentHash: 'hf-$id',
      pageCount: pages,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: now,
    );

    final books = [
      make(1, 2 * 1024 * 1024, 120),
      make(2, 300 * 1024, 80),
      make(3, 3 * 1024 * 1024, 6),
    ];
    final filtered = applyDisplayFilters(
      books,
      filterMinSizeEnabled: true,
      filterMinSizeMb: 1.0,
      filterMinPagesEnabled: true,
      filterMinPages: 15,
    );
    expect(filtered.map((b) => b.id).toList(), [1]);

    final snapshot = SpineShelfLayout.computePlacements(
      books: books,
      totalWidth: 360,
      isRtl: true,
    );
    // Movement smaller than 16px hysteresis keeps current index locked.
    final locked = SpineShelfLayout.findInsertionIndexWithHysteresis(
      localPosition: const Offset(108, 100),
      snapshotPlacements: snapshot,
      remainingCount: books.length,
      isRtl: true,
      currentIndex: 1,
      lastAcceptedPosition: const Offset(100, 100),
      hysteresisPx: 16.0,
    );
    expect(locked, 1);
  });

  test('applyDisplayFilters hides short/small books non-destructively and hysteresis prevents jitter', () {
    final now = DateTime(2026, 1, 1);
    Book make(int id, int bytes, int pages) => Book(
      id: id,
      title: 'B$id',
      format: 'pdf',
      filePath: '/tmp/$id.pdf',
      isCopiedLocally: false,
      fileSizeBytes: bytes,
      contentHash: 'hf-$id',
      pageCount: pages,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: now,
    );

    final books = [
      make(1, 2 * 1024 * 1024, 120),
      make(2, 300 * 1024, 80),
      make(3, 3 * 1024 * 1024, 6),
    ];
    final filtered = applyDisplayFilters(
      books,
      filterMinSizeEnabled: true,
      filterMinSizeMb: 1.0,
      filterMinPagesEnabled: true,
      filterMinPages: 15,
    );
    expect(filtered.map((b) => b.id).toList(), [1]);

    final snapshot = SpineShelfLayout.computePlacements(
      books: books,
      totalWidth: 360,
      isRtl: true,
    );
    // Movement smaller than 16px hysteresis keeps current index locked.
    final locked = SpineShelfLayout.findInsertionIndexWithHysteresis(
      localPosition: const Offset(108, 100),
      snapshotPlacements: snapshot,
      remainingCount: books.length,
      isRtl: true,
      currentIndex: 1,
      lastAcceptedPosition: const Offset(100, 100),
      hysteresisPx: 16.0,
    );
    expect(locked, 1);
  });

  test('isExcludedScanDir skips system/media folders and groupBooksByFolder sorts by count', () {
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Android/data'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/DCIM'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/.hidden'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Download'),
      isFalse,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Books/History'),
      isFalse,
    );

    final now = DateTime(2026, 1, 1);
    Book mk(int id, String path) => Book(
      id: id,
      title: 'B$id',
      format: 'pdf',
      filePath: path,
      isCopiedLocally: false,
      fileSizeBytes: 1024,
      contentHash: 'gf-$id',
      pageCount: 100,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: now,
    );

    final grouped = groupBooksByFolder([
      mk(1, '/books/a/1.pdf'),
      mk(2, '/books/b/2.pdf'),
      mk(3, '/books/b/3.pdf'),
    ]);
    expect(grouped.keys.first, '/books/b');
    expect(grouped['/books/b']!.length, 2);
    expect(grouped['/books/a']!.length, 1);
  });

  test('isExcludedScanDir skips system/media folders and groupBooksByFolder sorts by count', () {
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Android/data'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/DCIM'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/.hidden'),
      isTrue,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Download'),
      isFalse,
    );
    expect(
      PdfImportService.isExcludedScanDir('/storage/emulated/0/Books/History'),
      isFalse,
    );

    final now = DateTime(2026, 1, 1);
    Book mk(int id, String path) => Book(
      id: id,
      title: 'B$id',
      format: 'pdf',
      filePath: path,
      isCopiedLocally: false,
      fileSizeBytes: 1024,
      contentHash: 'gf-$id',
      pageCount: 100,
      lastPage: 1,
      maxReachedPage: 1,
      lastZoom: 1.0,
      marginCropPercent: 0.0,
      readingDirection: 'rtl',
      scrollMode: 'vertical',
      isFavorite: false,
      addedAt: now,
    );

    final grouped = groupBooksByFolder([
      mk(1, '/books/a/1.pdf'),
      mk(2, '/books/b/2.pdf'),
      mk(3, '/books/b/3.pdf'),
    ]);
    expect(grouped.keys.first, '/books/b');
    expect(grouped['/books/b']!.length, 2);
    expect(grouped['/books/a']!.length, 1);
  });

  test('QuoteClipService computes padded union rect, parses rectsJson, and themes resolve cleanly', () {
    final parsed = QuoteClipService.parseNormalizedRects(
      '[{"l":0.10,"t":0.20,"r":0.80,"b":0.26},{"left":0.12,"top":0.27,"right":0.75,"bottom":0.33}]',
    );
    expect(parsed.length, 2);
    final union = QuoteClipService.computeUnionClipRect(parsed);
    expect(union, isNotNull);
    expect(union!.left, closeTo(0.082, 0.001));
    expect(union.top, closeTo(0.196, 0.001));
    expect(union.right, closeTo(0.818, 0.001));
    expect(union.bottom, closeTo(0.334, 0.001));

    for (final id in QuoteCardThemeId.values) {
      final spec = QuoteCardThemeSpec.resolve(
        id,
        coverHue: const Color(0xFF8C4A32),
      );
      expect(spec.textColor.toARGB32(), isNot(equals(spec.bgTop.toARGB32())));
    }
  });

  test('QuoteClipService computes padded union rect, parses rectsJson, and themes resolve cleanly', () {
    final parsed = QuoteClipService.parseNormalizedRects(
      '[{"l":0.10,"t":0.20,"r":0.80,"b":0.26},{"left":0.12,"top":0.27,"right":0.75,"bottom":0.33}]',
    );
    expect(parsed.length, 2);
    final union = QuoteClipService.computeUnionClipRect(parsed);
    expect(union, isNotNull);
    expect(union!.left, closeTo(0.082, 0.001));
    expect(union.top, closeTo(0.196, 0.001));
    expect(union.right, closeTo(0.818, 0.001));
    expect(union.bottom, closeTo(0.334, 0.001));

    final mapped = QuoteClipService.mapRectsToClipSpace(parsed, union);
    expect(mapped.length, 2);
    expect(mapped.first.left, greaterThan(0.0));
    expect(mapped.first.right, lessThan(1.0));

    for (final id in QuoteCardThemeId.values) {
      final spec = QuoteCardThemeSpec.resolve(
        id,
        coverHue: const Color(0xFF8C4A32),
      );
      expect(spec.textColor.toARGB32(), isNot(equals(spec.bgTop.toARGB32())));
    }
  });

  test('HighlightMergeHelper merges consecutive multi-stroke highlights and keeps distant/different colors separate', () {
    final now = DateTime(2026, 1, 1, 12, 0, 0);
    final prev = Highlight(
      id: 1,
      bookId: 10,
      pageNumber: 5,
      selectedText: 'الجملة الأولى',
      colorHex: '#F2D06B',
      highlightType: 'text',
      rectsJson: '[{"l":0.10,"t":0.20,"r":0.85,"b":0.23}]',
      isOrganic: false,
      createdAt: now,
    );

    // Adjacent line, same color, same page -> MERGE
    expect(
      HighlightMergeHelper.shouldMerge(
        previous: prev,
        pageNumber: 5,
        colorHex: '#F2D06B',
        highlightType: 'text',
        newNormRects: const [Rect.fromLTRB(0.15, 0.24, 0.85, 0.27)],
        now: now.add(const Duration(seconds: 2)),
      ),
      isTrue,
    );

    // Different color -> DO NOT MERGE
    expect(
      HighlightMergeHelper.shouldMerge(
        previous: prev,
        pageNumber: 5,
        colorHex: '#9AD4A6',
        highlightType: 'text',
        newNormRects: const [Rect.fromLTRB(0.15, 0.24, 0.85, 0.27)],
        now: now.add(const Duration(seconds: 2)),
      ),
      isFalse,
    );

    final merged = HighlightMergeHelper.merge(
      previous: prev,
      newNormRects: const [Rect.fromLTRB(0.15, 0.24, 0.85, 0.27)],
      newText: 'والجملة الثانية',
    );
    expect(merged.selectedText, 'الجملة الأولى والجملة الثانية');
    expect(QuoteClipService.parseNormalizedRects(merged.rectsJson).length, 2);
  });

  test('WaraqaOcrService logicalFromVisual preserves digit order and OcrModelInfo parses manifest', () {
    expect(
      WaraqaOcrService.logicalFromVisual('142 مقر ةحفصلا'),
      'الصفحة رقم 142',
    );
    expect(WaraqaOcrService.logicalFromVisual('ّفر'), 'رفّ');

    final info = OcrModelInfo.fromJson({
      'id': 'waraqa-v1-int8',
      'version': '1.0.0',
      'labelAr': 'متوازن وخفيف (INT8)',
      'labelEn': 'Balanced & Light (INT8)',
      'sizeBytes': 14430201,
      'url': 'https://raffapp.pages.dev/models/waraqa-v1-int8.onnx',
      'sha256': '37ACB628',
    });
    expect(info.id, 'waraqa-v1-int8');
    expect(info.sizeBytes, 14430201);
    expect(info.sha256, '37acb628');
  });

  test('WaraqaOcrService sortAndGroupHighlightRects sorts lines top-to-bottom and RTL', () {
    final grouped = WaraqaOcrService.sortAndGroupHighlightRects(const [
      // Second line (lower y)
      Rect.fromLTRB(0.10, 0.55, 0.40, 0.72),
      // First line left segment
      Rect.fromLTRB(0.10, 0.12, 0.35, 0.28),
      // First line right segment (should come first in RTL!)
      Rect.fromLTRB(0.55, 0.10, 0.90, 0.29),
      // Degenerate empty rect (must be dropped)
      Rect.fromLTRB(0.20, 0.40, 0.20, 0.50),
    ]);

    expect(grouped.length, 2);
    expect(grouped[0].length, 2);
    expect(grouped[0][0].right, closeTo(0.90, 0.001));
    expect(grouped[0][1].right, closeTo(0.35, 0.001));
    expect(grouped[1].length, 1);
    expect(grouped[1][0].top, closeTo(0.55, 0.001));
  });
}

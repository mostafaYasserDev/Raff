import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/painting.dart' show HSLColor;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/presentation/widgets/spine_shelf_view.dart';
import 'package:raff/features/library/services/cover_color_extractor.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/ocr/models/ocr_model_info.dart';
import 'package:raff/features/ocr/services/waraqa_ocr_service.dart';
import 'package:raff/features/quotes/models/quote_card_theme.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';
import 'package:raff/features/reader/presentation/widgets/paper_page_turn.dart';
import 'package:raff/features/stats/services/reading_stats_service.dart';
import 'package:raff/features/sync/services/raff_cloud_sync_service.dart';
import 'package:raff/l10n/app_localizations.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart'
    as reflow;
import 'package:raff/features/reader/reflow/parsers/book_format_registry.dart';
import 'package:raff/features/reader/reflow/parsers/cbz_reader_service.dart';
import 'package:raff/features/reader/reflow/parsers/docx_parser.dart';
import 'package:raff/features/reader/reflow/parsers/epub_parser.dart';
import 'package:raff/features/reader/reflow/parsers/fb2_parser.dart';
import 'package:raff/features/reader/reflow/parsers/markdown_parser.dart';
import 'package:raff/features/reader/reflow/parsers/txt_parser.dart';
import 'package:raff/features/reader/services/double_tap_gesture_tracker.dart';
import 'package:raff/features/reader/services/highlight_eraser.dart';
import 'package:raff/features/reader/services/highlight_merge_helper.dart';
import 'package:raff/features/reader/services/reader_color_filter.dart';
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
    expect(meta.version, 2);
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

  test('HighlightEraser pointHitsAnnotation matches rects and freehand strokes with tolerance', () {
    final now = DateTime(2026, 1, 1);
    final textHl = Highlight(
      id: 1,
      bookId: 1,
      pageNumber: 1,
      selectedText: 'نص',
      colorHex: '#F2D06B',
      highlightType: 'text',
      rectsJson: '[{"l":0.20,"t":0.30,"r":0.80,"b":0.34,"n":1.0}]',
      isOrganic: false,
      createdAt: now,
    );
    expect(
      HighlightEraser.pointHitsAnnotation(
        normPoint: const Offset(0.50, 0.32),
        highlight: textHl,
      ),
      isTrue,
    );
    expect(
      HighlightEraser.pointHitsAnnotation(
        normPoint: const Offset(0.50, 0.50),
        highlight: textHl,
      ),
      isFalse,
    );

    final freeHl = Highlight(
      id: 2,
      bookId: 1,
      pageNumber: 1,
      selectedText: 'يدوي',
      colorHex: '#9AD4A6',
      highlightType: 'freehand',
      strokesJson: '{"w":0.032,"p":[{"x":0.10,"y":0.20},{"x":0.50,"y":0.20},{"x":0.90,"y":0.20}]}',
      isOrganic: false,
      createdAt: now,
    );
    expect(
      HighlightEraser.pointHitsAnnotation(
        normPoint: const Offset(0.50, 0.21),
        highlight: freeHl,
      ),
      isTrue,
    );
    expect(
      HighlightEraser.pointHitsAnnotation(
        normPoint: const Offset(0.50, 0.45),
        highlight: freeHl,
      ),
      isFalse,
    );
  });

  test('HighlightEraser erases freehand strokes cleanly into sub-strokes', () {
    const json =
        '{"w":0.03,"p":[{"x":0.1,"y":0.5},{"x":0.2,"y":0.5},{"x":0.5,"y":0.5},{"x":0.8,"y":0.5},{"x":0.9,"y":0.5}]}';
    final res = HighlightEraser.eraseFreehandAtPoint(
      strokesJson: json,
      normCenter: const Offset(0.5, 0.5),
      radius: 0.04,
    );
    expect(res.changed, isTrue);
    expect(res.strokesJson, isNotNull);
    final decoded = HighlightEraser.decodeFreehandStrokes(res.strokesJson);
    expect(decoded.strokes.length, 2);

    // Erasing everything returns null so the record is deleted
    final full = HighlightEraser.eraseFreehandAtPoint(
      strokesJson: '{"w":0.03,"p":[{"x":0.5,"y":0.5},{"x":0.51,"y":0.5}]}',
      normCenter: const Offset(0.5, 0.5),
      radius: 0.1,
    );
    expect(full.changed, isTrue);
    expect(full.strokesJson, isNull);
  });

  test('HighlightEraser erases auto highlights word-by-word without wiping the whole line', () {
    const rectsJson = '[{"l":0.10,"t":0.20,"r":0.90,"b":0.24,"n":1.0}]';
    const pageLines = [Rect.fromLTRB(0.10, 0.20, 0.90, 0.24)];
    const wordsPerLine = [
      [
        Rect.fromLTRB(0.10, 0.20, 0.30, 0.24), // word 1
        Rect.fromLTRB(0.36, 0.20, 0.56, 0.24), // word 2 (to erase)
        Rect.fromLTRB(0.62, 0.20, 0.90, 0.24), // word 3
      ],
    ];

    final res = HighlightEraser.eraseAutoRectsWordByWord(
      rectsJson: rectsJson,
      normCenter: const Offset(0.46, 0.22),
      radius: 0.02,
      pageLines: pageLines,
      wordsPerLine: wordsPerLine,
    );
    expect(res.changed, isTrue);
    expect(res.rectsJson, isNotNull);
    expect(res.remainingRects.length, 2);
    expect(res.remainingRects[0].right, closeTo(0.30, 0.001));
    expect(res.remainingRects[1].left, closeTo(0.62, 0.001));
  });

  test('ReaderColorFilter composes lighting modes with brightness/contrast and formats countdown', () {
    expect(
      ReaderColorFilter.composeMatrix(mode: ReadingLightingMode.light),
      isNull,
    );
    final dimmed = ReaderColorFilter.composeMatrix(
      mode: ReadingLightingMode.light,
      brightness: 0.7,
      contrast: 1.2,
    );
    expect(dimmed, isNotNull);
    expect(dimmed!.length, 20);
    expect(dimmed[0], closeTo(0.84, 0.001));

    final darkBoost = ReaderColorFilter.composeMatrix(
      mode: ReadingLightingMode.dark,
      brightness: 0.9,
      contrast: 1.1,
    );
    expect(darkBoost, isNotNull);
    expect(darkBoost!.length, 20);

    expect(
      ReaderColorFilter.formatCountdown(const Duration(minutes: 15)),
      '15:00',
    );
    expect(
      ReaderColorFilter.formatCountdown(const Duration(seconds: 65)),
      '01:05',
    );
    expect(
      ReaderColorFilter.formatCountdown(
        const Duration(hours: 1, minutes: 2, seconds: 3),
      ),
      '1:02:03',
    );
  });

  test('DoubleTapGestureTracker matches quick nearby taps and rejects slow/far taps', () {
    final tracker = DoubleTapGestureTracker();
    final t0 = DateTime(2026, 1, 1, 12, 0, 0, 0);

    tracker.recordFirstTap(const Offset(100, 200), t0);
    expect(
      tracker.isDoubleTapDown(
        const Offset(112, 210),
        t0.add(const Duration(milliseconds: 200)),
      ),
      isTrue,
    );
    // Consumed after matching
    expect(
      tracker.isDoubleTapDown(
        const Offset(100, 200),
        t0.add(const Duration(milliseconds: 220)),
      ),
      isFalse,
    );

    // Too slow -> false
    tracker.recordFirstTap(const Offset(100, 200), t0);
    expect(
      tracker.isDoubleTapDown(
        const Offset(105, 205),
        t0.add(const Duration(milliseconds: 450)),
      ),
      isFalse,
    );

    // Too far -> false
    tracker.recordFirstTap(const Offset(100, 200), t0);
    expect(
      tracker.isDoubleTapDown(
        const Offset(200, 200),
        t0.add(const Duration(milliseconds: 120)),
      ),
      isFalse,
    );
  });

  test('BookFormat default enabled keys are pdf & epub and registry filters properly', () {
    expect(reflow.BookFormat.defaultEnabledKeys, {'pdf', 'epub'});
    expect(
      BookFormatRegistry.isPathAllowed('/books/novel.epub', const {
        'pdf',
        'epub',
      }),
      isTrue,
    );
    expect(
      BookFormatRegistry.isPathAllowed('/books/notes.txt', const {
        'pdf',
        'epub',
      }),
      isFalse,
    );
    expect(
      BookFormatRegistry.isPathAllowed('/books/notes.txt', const {
        'pdf',
        'epub',
        'txt',
      }),
      isTrue,
    );
    expect(
      BookFormatRegistry.isPathAllowed('/books/story.fb2.zip', const {'fb2'}),
      isTrue,
    );
  });

  test('EpubParser parses minimal in-memory Arabic RTL EPUB', () {
    final arch = Archive();
    void addText(String path, String content) {
      final b = utf8.encode(content);
      arch.addFile(ArchiveFile(path, b.length, b));
    }

    addText(
      'META-INF/container.xml',
      '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>',
    );
    addText(
      'OEBPS/content.opf',
      '<?xml version="1.0" encoding="utf-8"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>كتاب تجريبي</dc:title><dc:creator>مصطفى</dc:creator><dc:language>ar</dc:language></metadata><manifest><item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/></manifest><spine page-progression-direction="rtl"><itemref idref="ch1"/></spine></package>',
    );
    addText(
      'OEBPS/ch1.xhtml',
      '<html><body><h1>الفصل الأول</h1><p>بسم الله الرحمن الرحيم</p></body></html>',
    );

    final epubBytes = Uint8List.fromList(ZipEncoder().encode(arch));
    final doc = EpubParser.parse(epubBytes);
    expect(doc.title, 'كتاب تجريبي');
    expect(doc.author, 'مصطفى');
    expect(doc.isRtl, isTrue);
    expect(doc.chapters.length, 1);
    expect(doc.chapters.first.plainText, contains('بسم الله'));
  });

  test('DocxParser parses minimal in-memory Word document with RTL bidi and headings', () {
    final arch = Archive();
    final xml = '''<?xml version="1.0" encoding="UTF-8"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr><w:pStyle w:val="Heading1"/><w:bidi/></w:pPr>
      <w:r><w:t>مقدمة</w:t></w:r>
    </w:p>
    <w:p>
      <w:pPr><w:bidi/></w:pPr>
      <w:r><w:rPr><w:b/></w:rPr><w:t>نص عربي عريض</w:t></w:r>
    </w:p>
  </w:body>
</w:document>''';
    final b = utf8.encode(xml);
    arch.addFile(ArchiveFile('word/document.xml', b.length, b));
    final docxBytes = Uint8List.fromList(ZipEncoder().encode(arch));

    final doc = DocxParser.parse(docxBytes, fallbackTitle: 'Doc');
    expect(doc.isRtl, isTrue);
    expect(doc.chapters.length, 1);
    expect(doc.chapters.first.blocks.first, isA<reflow.HeadingBlock>());
    expect(doc.chapters.first.plainText, contains('نص عربي عريض'));
  });

  test('TxtParser, MarkdownParser, Fb2Parser & CbzReaderService work cleanly', () {
    // TXT UTF-8 with Arabic chapter detection
    final txtDoc = TxtParser.parse(
      Uint8List.fromList(
        utf8.encode(
          'الفصل الأول\n\nمرحباً بكم في رفّ.\n\nالفصل الثاني\n\nنهاية التجربة.',
        ),
      ),
      fallbackTitle: 'رواية',
    );
    expect(txtDoc.isRtl, isTrue);
    expect(txtDoc.chapters.length, 2);

    // Markdown
    final mdDoc = MarkdownParser.parse(
      Uint8List.fromList(
        utf8.encode('# Title\n\n> Quote\n\n- item 1\n\nHello **bold**'),
      ),
      fallbackTitle: 'MD',
    );
    expect(mdDoc.title, 'Title');
    expect(
      mdDoc.chapters.first.blocks.any((b) => b is reflow.QuoteBlock),
      isTrue,
    );

    // FB2
    const fb2 =
        '<?xml version="1.0" encoding="utf-8"?><FictionBook><description><title-info><book-title>رواية</book-title><author><first-name>أحمد</first-name></author><lang>ar</lang></title-info></description><body><section><title><p>الأول</p></title><p>نص الرواية</p></section></body></FictionBook>';
    final fb2Doc = Fb2Parser.parse(Uint8List.fromList(utf8.encode(fb2)));
    expect(fb2Doc.title, 'رواية');
    expect(fb2Doc.author, 'أحمد');
    expect(fb2Doc.isRtl, isTrue);

    // CBZ natural sort
    final cbzArch = Archive();
    for (final name in ['page10.png', 'page2.png', 'page1.png']) {
      final data = Uint8List.fromList([1, 2, 3]);
      cbzArch.addFile(ArchiveFile(name, data.length, data));
    }
    final cbzBytes = Uint8List.fromList(ZipEncoder().encode(cbzArch));
    final handle = CbzReaderService.open(cbzBytes);
    expect(handle.pageNames, ['page1.png', 'page2.png', 'page10.png']);
  });

  test('PaperPageTurnMath computes resting, leaving, and revealed states for RTL & LTR', () {
    final rest = PaperPageTurnMath.compute(pageDelta: 0.0, isRtl: true);
    expect(rest.rotationY, 0.0);
    expect(rest.shadowOpacity, 0.0);
    expect(rest.scale, 1.0);

    final leaveRtl = PaperPageTurnMath.compute(pageDelta: 0.5, isRtl: true);
    final leaveLtr = PaperPageTurnMath.compute(pageDelta: 0.5, isRtl: false);
    expect(leaveRtl.isLeaving, isTrue);
    expect(leaveRtl.rotationY, lessThan(0.0));
    expect(leaveLtr.rotationY, greaterThan(0.0));
    expect(leaveRtl.shadowOpacity, greaterThan(0.0));

    final reveal = PaperPageTurnMath.compute(
      pageDelta: -0.5,
      isRtl: true,
      viewportWidth: 400,
    );
    expect(reveal.isLeaving, isFalse);
    expect(reveal.rotationY, 0.0);
    expect(reveal.shadowOpacity, greaterThan(0.0));
    expect(reveal.scale, lessThan(1.0));
  });

  test(
    'ReadingStatsService tracks minutes, pages, streaks, and yearly goal',
    () {
      final d1 = DateTime(2026, 5, 1);
      final d2 = DateTime(2026, 5, 2);
      final d3 = DateTime(2026, 5, 3);

      var map = ReadingStatsService.addProgress(
        {},
        when: d1,
        minutes: 20,
        pages: 15,
      );
      map = ReadingStatsService.addProgress(
        map,
        when: d2,
        minutes: 35,
        pages: 25,
      );
      map = ReadingStatsService.addProgress(
        map,
        when: d3,
        minutes: 10,
        pages: 8,
      );

      final encoded = ReadingStatsService.encodeMap(map);
      final decoded = ReadingStatsService.decodeMap(encoded);
      final summary = ReadingStatsService.computeSummary(
        decoded,
        now: d3,
        completedBooksThisYear: 6,
        yearlyGoalBooks: 12,
      );

      expect(summary.todayMinutes, 10);
      expect(summary.todayPages, 8);
      expect(summary.currentStreakDays, 3);
      expect(summary.longestStreakDays, 3);
      expect(summary.totalPagesThisYear, 48);
      expect(summary.yearlyGoalProgress, closeTo(0.5, 0.001));
      expect(summary.last7Days.length, 7);
    },
  );

  test('RaffCloudSyncService generates formatted keys and derives domain-separated credentials', () {
    final key = RaffCloudSyncService.generateSyncKey();
    expect(key.split('-').length, 6);

    final c1 = RaffCloudSyncService.deriveCredentials(key);
    final c2 = RaffCloudSyncService.deriveCredentials(key.toLowerCase());
    expect(c1.accountId, c2.accountId);
    expect(c1.authHash, c2.authHash);
    expect(c1.accountId, isNot(equals(c1.authHash)));
    expect(c1.authHash, isNot(equals(c1.encryptionPassphrase)));
    expect(c1.encryptionPassphrase, isNot(contains(key)));
  });

  test(
    'ReadingStatsService tracks minutes, pages, streaks, and yearly goal',
    () {
      final d1 = DateTime(2026, 5, 1);
      final d2 = DateTime(2026, 5, 2);
      final d3 = DateTime(2026, 5, 3);

      var map = ReadingStatsService.addProgress(
        {},
        when: d1,
        minutes: 20,
        pages: 15,
      );
      map = ReadingStatsService.addProgress(
        map,
        when: d2,
        minutes: 35,
        pages: 25,
      );
      map = ReadingStatsService.addProgress(
        map,
        when: d3,
        minutes: 10,
        pages: 8,
      );

      final encoded = ReadingStatsService.encodeMap(map);
      final decoded = ReadingStatsService.decodeMap(encoded);
      final summary = ReadingStatsService.computeSummary(
        decoded,
        now: d3,
        completedBooksThisYear: 6,
        yearlyGoalBooks: 12,
      );

      expect(summary.todayMinutes, 10);
      expect(summary.todayPages, 8);
      expect(summary.currentStreakDays, 3);
      expect(summary.longestStreakDays, 3);
      expect(summary.totalPagesThisYear, 48);
      expect(summary.yearlyGoalProgress, closeTo(0.5, 0.001));
      expect(summary.last7Days.length, 7);
    },
  );

  test('RaffCloudSyncService generates formatted keys and derives domain-separated credentials', () {
    final key = RaffCloudSyncService.generateSyncKey();
    expect(key.split('-').length, 6);

    final c1 = RaffCloudSyncService.deriveCredentials(key);
    final c2 = RaffCloudSyncService.deriveCredentials(key.toLowerCase());
    expect(c1.accountId, c2.accountId);
    expect(c1.authHash, c2.authHash);
    expect(c1.accountId, isNot(equals(c1.authHash)));
    expect(c1.authHash, isNot(equals(c1.encryptionPassphrase)));
    expect(c1.encryptionPassphrase, isNot(contains(key)));
  });

  test(
    'AppLocalizations loads all 8 supported locales with non-empty strings',
    () {
      const codes = ['ar', 'en', 'de', 'fr', 'es', 'tr', 'id', 'pt'];
      for (final code in codes) {
        final l10n = lookupAppLocalizations(Locale(code));
        expect(l10n.appName.trim(), isNotEmpty);
        expect(l10n.navLibrary.trim(), isNotEmpty);
        expect(l10n.readingSettings.trim(), isNotEmpty);
        expect(l10n.pageOf(3, 120), contains('3'));
      }
    },
  );

  test(
    'AppLocalizations loads all 8 supported locales with non-empty strings',
    () {
      const codes = ['ar', 'en', 'de', 'fr', 'es', 'tr', 'id', 'pt'];
      for (final code in codes) {
        final l10n = lookupAppLocalizations(Locale(code));
        expect(l10n.appName.trim(), isNotEmpty);
        expect(l10n.navLibrary.trim(), isNotEmpty);
        expect(l10n.readingSettings.trim(), isNotEmpty);
        expect(l10n.pageOf(3, 120), contains('3'));
      }
    },
  );

  test('RaffBackupService v2 shrinks 100 untouched books + 2 highlights under 2 KB and restores cleanly', () async {
    final db1 = AppDatabase(NativeDatabase.memory());
    final repo1 = LibraryRepository(db1);
    final now = DateTime(2026, 5, 1);

    for (int i = 0; i < 100; i++) {
      await repo1.insertBook(
        BooksCompanion.insert(
          title: 'Book $i',
          filePath: '/books/$i.pdf',
          contentHash: 'deadbeef${i.toString().padLeft(56, '0')}',
          pageCount: const Value(200),
        ),
      );
    }
    final allBooks = await db1.select(db1.books).get();
    final b0 = allBooks.first;
    await repo1.addHighlight(
      bookId: b0.id,
      pageNumber: 5,
      selectedText: 'تظليل أول تجريبي',
      colorHex: '#F2D06B',
      rectsJson: '[{"l":0.123456789012,"t":0.234567890123,"r":0.876543210987,"b":0.264567890123,"n":1.0}]',
    );
    await repo1.addHighlight(
      bookId: b0.id,
      pageNumber: 6,
      selectedText: 'تظليل ثانٍ',
      colorHex: '#9AD4A6',
      rectsJson: '[{"l":0.1111111111,"t":0.3333333333,"r":0.7777777777,"b":0.3633333333,"n":1.0}]',
    );

    final svc1 = RaffBackupService(
      db: db1,
      readSettings: () => const AppSettings(
        yearlyGoalBooks: 24,
        paperPageTurnEnabled: true,
        readingStatsJson: '{"2026-05-01":{"m":45,"p":30}}',
      ),
      applySettings: (_) async {},
    );
    final bytes = await svc1.exportBackup(passphrase: 'strong-pass');
    // Crucial check: 100 untouched books + 2 highlights MUST stay well under 2 KB!
    expect(bytes.length, lessThan(2048));

    // Restore onto a second DB containing the same book
    final db2 = AppDatabase(NativeDatabase.memory());
    final repo2 = LibraryRepository(db2);
    await repo2.insertBook(
      BooksCompanion.insert(
        title: 'Book 0',
        filePath: '/other/0.pdf',
        contentHash: b0.contentHash,
        pageCount: const Value(200),
      ),
    );
    AppSettings? restoredSettings;
    final svc2 = RaffBackupService(
      db: db2,
      readSettings: () => const AppSettings(),
      applySettings: (s) async => restoredSettings = s,
    );
    final summary = await svc2.importBackup(bytes, passphrase: 'strong-pass');
    expect(summary.highlightsRestored, 2);
    expect(restoredSettings?.yearlyGoalBooks, 24);
    expect(restoredSettings?.paperPageTurnEnabled, isTrue);
    expect(restoredSettings?.readingStatsJson, contains('2026-05-01'));
    expect(now.year, 2026);

    await db1.close();
    await db2.close();
  });
}

import 'dart:ui';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/reader/services/highlight_geometry.dart';
import 'package:raff/features/reader/services/pdf_line_detector.dart';
import 'package:raff/features/reader/services/smart_highlight_snapper.dart';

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

  test('insert book, prevent duplicate hash, update progress & max page',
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
  });

  test('shelves, rename, batch actions, bookmarks, and freehand highlights',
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
  });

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

  test('Arabic diacritics merge into ONE single band without double strips', () {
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
  });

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

  test('PdfLineDetector Otsu detects all 4 lines on a shadowed scanned page', () {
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
  });

  test('isLikelyFullTextPage rejects single-line Twitter watermark', () {
    // Exact real-world bug from book 225: 1 line at bottom y=0.970..0.987
    final isFull = PdfLineDetector.isLikelyFullTextPage(
      lines: const [Rect.fromLTRB(0.08, 0.970, 0.42, 0.987)],
      visibleCharCount: 22,
    );
    expect(isFull, isFalse);
  });

  test('fuseOverlappingBands collapses duplicate OCR sub-lines into 1 band', () {
    // Exact coordinates observed in book 251 (الشعر سردًا) highlight 84!
    final fused = PdfLineDetector.fuseOverlappingBands(
      const [
        Rect.fromLTRB(0.126, 0.127, 0.880, 0.151),
        Rect.fromLTRB(0.126, 0.131, 0.880, 0.154),
      ],
      refLineH: 0.023,
    );
    expect(fused.length, 1);
    expect(fused.first.top, closeTo(0.127, 0.001));
    expect(fused.first.bottom, closeTo(0.154, 0.001));
  });

  test('snapSpanToWords highlights exact 2 words without spilling whole line', () {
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
  });
}

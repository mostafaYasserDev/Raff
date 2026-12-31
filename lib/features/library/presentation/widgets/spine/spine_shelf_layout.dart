import 'dart:math' as math;
import 'dart:ui';

import 'package:raff/data/database/app_database.dart';

class SpinePalette {
  const SpinePalette({
    required this.bg,
    required this.fg,
    required this.stripe,
  });

  final Color bg;
  final Color fg;
  final Color stripe;

  static const List<SpinePalette> curated = [
    SpinePalette(
      bg: Color(0xFF1E344D),
      fg: Color(0xFFF6F2EA),
      stripe: Color(0xFFD6C2A3),
    ),
    SpinePalette(
      bg: Color(0xFF7B4F32),
      fg: Color(0xFFFAF6EE),
      stripe: Color(0xFFE8D1B2),
    ),
    SpinePalette(
      bg: Color(0xFF476656),
      fg: Color(0xFFF6F4EE),
      stripe: Color(0xFFD9D4BE),
    ),
    SpinePalette(
      bg: Color(0xFF6B3228),
      fg: Color(0xFFFAF3E8),
      stripe: Color(0xFFE0C59B),
    ),
    SpinePalette(
      bg: Color(0xFF965F48),
      fg: Color(0xFFFAF4EC),
      stripe: Color(0xFFECD6C0),
    ),
    SpinePalette(
      bg: Color(0xFF34322F),
      fg: Color(0xFFF3EDE3),
      stripe: Color(0xFFCCB99E),
    ),
    SpinePalette(
      bg: Color(0xFF475E73),
      fg: Color(0xFFF5F3EE),
      stripe: Color(0xFFD8CFBC),
    ),
    SpinePalette(
      bg: Color(0xFF56473B),
      fg: Color(0xFFF7F1E5),
      stripe: Color(0xFFDCC7A3),
    ),
  ];

  static SpinePalette forBook(Book book, {bool isDark = false}) {
    final seed = book.contentHash.isNotEmpty
        ? book.contentHash.codeUnits.fold<int>(0, (a, b) => a * 31 + b)
        : book.id * 97;
    return curated[seed.abs() % curated.length];
  }
}

/// Computed physical coordinates for one book on the bookshelf.
class SlotPlacement {
  const SlotPlacement({
    required this.book,
    required this.rowIndex,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.leanAngle,
    required this.isFaceOut,
    required this.globalIndex,
  });

  final Book book;
  final int rowIndex;
  final double left;
  final double top;
  final double width;
  final double height;
  final double leanAngle;
  final bool isFaceOut;
  final int globalIndex;
}

/// Pure helpers exposed for deterministic testing & realistic shelf physics.
class SpineShelfLayout {
  const SpineShelfLayout._();

  static const double spineGap = 5.0;
  static const double minWidth = 36.0;
  static const double maxWidth = 60.0;
  static const double defaultWidth = 42.0;
  static const double faceOutWidth = 110.0;
  static const double faceOutHeight = 160.0;

  // Architectural shelf bay geometry
  static const double sideCheekWidth = 9.0;
  static const double innerMargin = 7.0;
  static const double rowContentHeight = 198.0;
  static const double plankHeight = 12.0;
  static const double rowGap = 18.0;
  static const double rowStride = rowContentHeight + plankHeight + rowGap;

  static double spineWidthFor(Book book) {
    if (book.pageCount <= 0) return defaultWidth;
    final ratio = (book.pageCount / 900.0).clamp(0.0, 1.0);
    return minWidth + (maxWidth - minWidth) * math.sqrt(ratio);
  }

  static double widthFor(Book book, {bool isFaceOut = false}) {
    return isFaceOut ? faceOutWidth : spineWidthFor(book);
  }

  static double spineHeightFor(Book book) {
    final hash = (book.id * 2654435761) & 0x7fffffff;
    final t = (hash % 100) / 100.0;
    return 150.0 + t * 36.0;
  }

  /// Physically safe lean angle (radians) from shelf free space using arcsin.
  static double safeLeanAngle({
    required double freeSpace,
    required double bookHeight,
    required int rowSeed,
    double maxAngleRad = 0.21,
  }) {
    if (freeSpace < 24.0 || bookHeight <= 0) return 0.0;
    if (rowSeed % 3 == 1) return 0.0;
    final horizontalReach = freeSpace - 8.0;
    final sinTheta = (horizontalReach / bookHeight).clamp(
      0.0,
      math.sin(maxAngleRad),
    );
    final theta = math.asin(sinTheta);
    return theta < 0.07 ? 0.0 : theta;
  }

  static List<List<Book>> packIntoShelves(
    List<Book> books,
    double maxRowWidth, {
    int? faceOutBookId,
  }) {
    if (books.isEmpty || maxRowWidth <= 0) return const [];
    final rows = <List<Book>>[];
    var currentRow = <Book>[];
    var currentWidth = 0.0;

    for (final book in books) {
      final isFace = faceOutBookId != null && book.id == faceOutBookId;
      final w = math.min(maxRowWidth, widthFor(book, isFaceOut: isFace));
      final needed = currentRow.isEmpty ? w : w + spineGap;
      if (currentRow.isNotEmpty && currentWidth + needed > maxRowWidth) {
        rows.add(currentRow);
        currentRow = [book];
        currentWidth = w;
      } else {
        currentRow.add(book);
        currentWidth += needed;
      }
    }
    if (currentRow.isNotEmpty) rows.add(currentRow);
    return rows;
  }

  /// Computes exact visual coordinates for every book across all rows,
  /// supporting RTL reading order and an optional open drag gap at
  /// [placeholderIndex] with width [placeholderWidth].
  static List<SlotPlacement> computePlacements({
    required List<Book> books,
    required double totalWidth,
    required bool isRtl,
    int? faceOutBookId,
    int? placeholderIndex,
    double placeholderWidth = 44.0,
  }) {
    if (books.isEmpty || totalWidth <= 0) return const [];
    final maxRowW = math.max(
      140.0,
      totalWidth - (sideCheekWidth + innerMargin) * 2,
    );

    // Pack books plus optional placeholder gap token (null = gap)
    final tokens = <Book?>[...books];
    if (placeholderIndex != null) {
      final idx = placeholderIndex.clamp(0, tokens.length);
      tokens.insert(idx, null);
    }

    final rows = <List<Book?>>[];
    var currentRow = <Book?>[];
    var currentWidth = 0.0;

    for (final token in tokens) {
      final isFace =
          token != null && faceOutBookId != null && token.id == faceOutBookId;
      final w = token == null
          ? placeholderWidth
          : math.min(maxRowW, widthFor(token, isFaceOut: isFace));
      final needed = currentRow.isEmpty ? w : w + spineGap;
      if (currentRow.isNotEmpty && currentWidth + needed > maxRowW) {
        rows.add(currentRow);
        currentRow = [token];
        currentWidth = w;
      } else {
        currentRow.add(token);
        currentWidth += needed;
      }
    }
    if (currentRow.isNotEmpty) rows.add(currentRow);

    final placements = <SlotPlacement>[];
    var globalBookIndex = 0;

    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      final rowWidth =
          row.fold<double>(0.0, (sum, tok) {
            if (tok == null) return sum + placeholderWidth;
            final isFace = faceOutBookId != null && tok.id == faceOutBookId;
            return sum + math.min(maxRowW, widthFor(tok, isFaceOut: isFace));
          }) +
          (row.length - 1) * spineGap;

      final freeSpace = math.max(0.0, maxRowW - rowWidth);
      final rowStartLeft = sideCheekWidth + innerMargin + freeSpace / 2;
      final rowBottomY = rowIndex * rowStride + rowContentHeight;

      final lastToken = row.last;
      final lastIsFaceOut =
          lastToken != null &&
          faceOutBookId != null &&
          lastToken.id == faceOutBookId;
      final canLean =
          row.length >= 2 &&
          lastToken != null &&
          !lastIsFaceOut &&
          placeholderIndex == null;
      final rawLean = canLean
          ? safeLeanAngle(
              freeSpace: freeSpace,
              bookHeight: spineHeightFor(lastToken),
              rowSeed: rowIndex + lastToken.id,
            )
          : 0.0;

      // Cursor walks visually from reading start (right in RTL, left in LTR)
      var cursorFromStart = 0.0;
      for (var i = 0; i < row.length; i++) {
        final tok = row[i];
        final isFace =
            tok != null && faceOutBookId != null && tok.id == faceOutBookId;
        final w = tok == null
            ? placeholderWidth
            : math.min(maxRowW, widthFor(tok, isFaceOut: isFace));

        final left = isRtl
            ? rowStartLeft + (rowWidth - cursorFromStart - w)
            : rowStartLeft + cursorFromStart;

        if (tok != null) {
          final h = isFace ? faceOutHeight : spineHeightFor(tok);
          final lean = i == row.length - 1 ? (isRtl ? -rawLean : rawLean) : 0.0;
          placements.add(
            SlotPlacement(
              book: tok,
              rowIndex: rowIndex,
              left: left,
              top: rowBottomY - h,
              width: w,
              height: h,
              leanAngle: lean,
              isFaceOut: isFace,
              globalIndex: globalBookIndex++,
            ),
          );
        }
        cursorFromStart += w + spineGap;
      }
    }
    return placements;
  }

  /// Finds the nearest logical insertion index for a dragged book center.
  static int findInsertionIndex({
    required Offset localPosition,
    required List<Book> remainingBooks,
    required double totalWidth,
    required bool isRtl,
    int? faceOutBookId,
  }) {
    if (remainingBooks.isEmpty) return 0;
    final placements = computePlacements(
      books: remainingBooks,
      totalWidth: totalWidth,
      isRtl: isRtl,
      faceOutBookId: faceOutBookId,
    );
    if (placements.isEmpty) return 0;

    final maxRow = placements.last.rowIndex;
    final targetRow = (localPosition.dy / rowStride).floor().clamp(0, maxRow);
    final rowItems = placements.where((p) => p.rowIndex == targetRow).toList();
    if (rowItems.isEmpty) return remainingBooks.length;

    for (final item in rowItems) {
      final centerX = item.left + item.width / 2;
      if (isRtl) {
        if (localPosition.dx > centerX) return item.globalIndex;
      } else {
        if (localPosition.dx < centerX) return item.globalIndex;
      }
    }
    return (rowItems.last.globalIndex + 1).clamp(0, remainingBooks.length);
  }

  /// Finds insertion index against a fixed pre-drag snapshot with a spatial
  /// hysteresis dead-zone (dnd-kit / SortableJS pattern) to eliminate jitter.
  static int findInsertionIndexWithHysteresis({
    required Offset localPosition,
    required List<SlotPlacement> snapshotPlacements,
    required int remainingCount,
    required bool isRtl,
    int? currentIndex,
    Offset? lastAcceptedPosition,
    double hysteresisPx = 16.0,
  }) {
    if (snapshotPlacements.isEmpty || remainingCount <= 0) return 0;

    final maxRow = snapshotPlacements.last.rowIndex;
    final targetRow = (localPosition.dy / rowStride).floor().clamp(0, maxRow);

    if (currentIndex != null && lastAcceptedPosition != null) {
      final prevRow = (lastAcceptedPosition.dy / rowStride).floor().clamp(
        0,
        maxRow,
      );
      if (targetRow == prevRow &&
          (localPosition.dx - lastAcceptedPosition.dx).abs() < hysteresisPx) {
        return currentIndex.clamp(0, remainingCount);
      }
    }

    final rowItems = snapshotPlacements
        .where((p) => p.rowIndex == targetRow)
        .toList();
    if (rowItems.isEmpty) return remainingCount;

    for (final item in rowItems) {
      final centerX = item.left + item.width / 2;
      if (isRtl) {
        if (localPosition.dx > centerX) return item.globalIndex;
      } else {
        if (localPosition.dx < centerX) return item.globalIndex;
      }
    }
    return (rowItems.last.globalIndex + 1).clamp(0, remainingCount);
  }
}

/// Signature Raff Bookshelf supporting 6 curated realistic Spine Styles,
/// architectural wood bays, physics-based drop/reflow choreography,
/// staggered new-book landing, and fast 240ms drag-and-drop reorder.

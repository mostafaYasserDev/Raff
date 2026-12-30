import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:pdfrx/pdfrx.dart';

/// Result of detecting horizontal text lines (and visual/logical word boxes)
/// on a PDF page.
class DetectedPageLines {
  const DetectedPageLines({
    required this.lines,
    required this.fromTextLayer,
    this.wordsPerLine = const [],
    this.text,
    this.charRects = const [],
  });

  /// Clean, non-overlapping horizontal line bands normalized to top-left 0..1.
  final List<Rect> lines;

  /// Optional list of word bounding boxes for each line index (same length as [lines]).
  final List<List<Rect>> wordsPerLine;
  final bool fromTextLayer;
  final String? text;
  final List<PdfRect> charRects;
}

/// Research-backed, pure-Dart, lightweight PDF line & word detection engine:
/// 1. Watermark-safe text/OCR layer check (ignores 1-line watermarks like
///    `Twitter: @abdullah_1395` or `www.noor-book.com` on scanned Arabic PDFs!).
/// 2. Strict outlier filtering + Pass 2 vertical band fusion (eliminates
///    duplicate overlapping strips on voweled Arabic OCR books).
/// 3. OpenCV / OCRmyPDF Otsu automatic binarization + Horizontal & Vertical
///    projection profiling with word-level segmentation on scanned PDFs.
class PdfLineDetector {
  const PdfLineDetector._();

  /// Computes Otsu's optimal binarization threshold (0..255).
  static int computeOtsuThreshold(Uint8List grayscale) {
    if (grayscale.isEmpty) return 128;
    final hist = List<int>.filled(256, 0);
    for (int i = 0; i < grayscale.length; i++) {
      hist[grayscale[i]]++;
    }
    final total = grayscale.length;
    double sumAll = 0;
    for (int t = 0; t < 256; t++) {
      sumAll += t * hist[t];
    }

    double sumB = 0;
    int wB = 0;
    double maxVar = -1;
    int threshold = 128;

    for (int t = 0; t < 256; t++) {
      wB += hist[t];
      if (wB == 0) continue;
      final wF = total - wB;
      if (wF == 0) break;

      sumB += t * hist[t];
      final mB = sumB / wB;
      final mF = (sumAll - sumB) / wF;
      final diff = mB - mF;
      final betweenVar = wB * wF * diff * diff;
      if (betweenVar > maxVar) {
        maxVar = betweenVar;
        threshold = t;
      }
    }
    return threshold.clamp(35, 225);
  }

  /// Checks whether extracted text lines actually represent a real book page
  /// rather than a tiny watermark like `Twitter: @abdullah_1395`.
  static bool isLikelyFullTextPage({
    required List<Rect> lines,
    required int visibleCharCount,
  }) {
    if (lines.length < 4) return false;
    if (visibleCharCount < 80) return false;
    final top = lines.map((l) => l.top).reduce(min);
    final bot = lines.map((l) => l.bottom).reduce(max);
    return (bot - top) >= 0.22;
  }

  /// Fuses any two adjacent horizontal line bands that overlap vertically
  /// (prevents duplicate double-layered strips on voweled Arabic OCR PDFs!).
  static List<Rect> fuseOverlappingBands(
    List<Rect> input, {
    required double refLineH,
  }) {
    if (input.length <= 1) return List<Rect>.from(input);
    final sorted = List<Rect>.from(input)
      ..sort((a, b) => a.top.compareTo(b.top));

    final fused = <Rect>[];
    for (final cur in sorted) {
      if (fused.isEmpty) {
        fused.add(cur);
        continue;
      }
      final prev = fused.last;
      final vOverlap = min(prev.bottom, cur.bottom) - max(prev.top, cur.top);
      final minBandH = min(prev.height, cur.height);
      final cyDist = (cur.center.dy - prev.center.dy).abs();
      final canFuseHeight =
          (max(prev.bottom, cur.bottom) - min(prev.top, cur.top)) <=
          refLineH * 2.05;

      if (canFuseHeight &&
          (vOverlap >= minBandH * 0.28 || cyDist <= refLineH * 0.72)) {
        fused[fused.length - 1] = Rect.fromLTRB(
          min(prev.left, cur.left),
          min(prev.top, cur.top),
          max(prev.right, cur.right),
          max(prev.bottom, cur.bottom),
        );
      } else {
        fused.add(cur);
      }
    }
    return fused;
  }

  /// Segments a single line's glyph rects into discrete word boxes.
  static List<Rect> _buildWordBoxesFromGlyphs(
    List<Rect> glyphs, {
    required Rect lineBounds,
    required double medianH,
  }) {
    if (glyphs.isEmpty) return [lineBounds];
    final sorted = List<Rect>.from(glyphs)
      ..sort((a, b) => a.left.compareTo(b.left));
    final wordGap = max(0.004, medianH * 0.36);

    final words = <Rect>[];
    double curL = sorted.first.left;
    double curR = sorted.first.right;

    for (int i = 1; i < sorted.length; i++) {
      final g = sorted[i];
      if (g.left - curR > wordGap) {
        words.add(Rect.fromLTRB(curL, lineBounds.top, curR, lineBounds.bottom));
        curL = g.left;
        curR = g.right;
      } else {
        if (g.right > curR) curR = g.right;
      }
    }
    words.add(Rect.fromLTRB(curL, lineBounds.top, curR, lineBounds.bottom));
    return words;
  }

  /// Detects horizontal text lines AND visual word boxes from a raster page
  /// using Otsu thresholding + horizontal/vertical ink projection profiles.
  static ({List<Rect> lines, List<List<Rect>> wordsPerLine})
  detectLinesAndWordsFromRasterOtsu({
    required Uint8List grayscale,
    required int imageWidth,
    required int imageHeight,
    int? overrideThreshold,
  }) {
    if (grayscale.isEmpty || imageWidth < 16 || imageHeight < 16) {
      return (lines: const [], wordsPerLine: const []);
    }

    final threshold = overrideThreshold ?? computeOtsuThreshold(grayscale);
    final xMin = (imageWidth * 0.02).floor();
    final xMax = (imageWidth * 0.98).ceil();
    final yMin = (imageHeight * 0.02).floor();
    final yMax = (imageHeight * 0.98).ceil();
    final spanW = xMax - xMin;
    final spanH = yMax - yMin;
    if (spanW < 8 || spanH < 8) {
      return (lines: const [], wordsPerLine: const []);
    }

    // Horizontal Projection Profile H(y)
    final rowInk = List<int>.filled(spanH, 0);
    int maxRowInk = 0;
    for (int dy = 0; dy < spanH; dy++) {
      final rowOff = (yMin + dy) * imageWidth;
      int dark = 0;
      for (int x = xMin; x < xMax; x++) {
        if (grayscale[rowOff + x] < threshold) dark++;
      }
      rowInk[dy] = dark;
      if (dark > maxRowInk) maxRowInk = dark;
    }

    if (maxRowInk < max(3, (spanW * 0.015).round())) {
      return (lines: const [], wordsPerLine: const []);
    }

    final activeRowThreshold = max(2, (maxRowInk * 0.06).round());
    final rawBands = <(int, int)>[];
    int? bandStart;
    int blankRun = 0;
    final maxInnerGap = max(1, (imageHeight * 0.004).round());

    for (int dy = 0; dy < spanH; dy++) {
      if (rowInk[dy] >= activeRowThreshold) {
        bandStart ??= dy;
        blankRun = 0;
      } else if (bandStart != null) {
        blankRun++;
        if (blankRun > maxInnerGap) {
          final end = dy - blankRun;
          if (end - bandStart >= 2) {
            rawBands.add((yMin + bandStart, yMin + end));
          }
          bandStart = null;
          blankRun = 0;
        }
      }
    }
    if (bandStart != null) {
      final end = spanH - 1 - blankRun;
      if (end - bandStart >= 2) {
        rawBands.add((yMin + bandStart, yMin + end));
      }
    }
    if (rawBands.isEmpty) {
      return (lines: const [], wordsPerLine: const []);
    }

    // Merge tiny detached diacritic slivers into their nearest line band
    final heights = rawBands.map((b) => b.$2 - b.$1 + 1).toList()..sort();
    final medianH = heights[heights.length ~/ 2].toDouble();
    final minRealLineH = max(3.0, medianH * 0.42);
    final maxLineGap = max(4.0, medianH * 0.55);

    final mergedBands = <(int, int)>[];
    for (final b in rawBands) {
      final h = (b.$2 - b.$1 + 1).toDouble();
      if (mergedBands.isNotEmpty) {
        final prev = mergedBands.last;
        final prevH = (prev.$2 - prev.$1 + 1).toDouble();
        final gap = (b.$1 - prev.$2).toDouble();
        final isDiacritic = h < minRealLineH || prevH < minRealLineH;
        if (isDiacritic &&
            gap <= maxLineGap &&
            (b.$2 - prev.$1) <= medianH * 2.2) {
          mergedBands[mergedBands.length - 1] = (prev.$1, b.$2);
          continue;
        }
      }
      mergedBands.add(b);
    }

    final lines = <Rect>[];
    final wordsPerLine = <List<Rect>>[];

    for (final (sy, ey) in mergedBands) {
      final bh = ey - sy + 1;
      if (bh < 3 || bh > imageHeight * 0.085) continue;

      // Vertical Projection V(x) inside this line strip for tight line & word bounds
      final colInk = List<bool>.filled(spanW, false);
      int leftX = xMax;
      int rightX = xMin;
      for (int y = sy; y <= ey; y++) {
        final rowOff = y * imageWidth;
        for (int x = xMin; x < xMax; x++) {
          if (grayscale[rowOff + x] < threshold) {
            colInk[x - xMin] = true;
            if (x < leftX) leftX = x;
            if (x > rightX) rightX = x;
          }
        }
      }
      if (rightX - leftX < spanW * 0.04) continue;

      final padY = (bh * 0.14).clamp(1.0, 4.0);
      final padX = (bh * 0.16).clamp(1.5, 5.0);
      final lineTop = ((sy - padY) / imageHeight).clamp(0.0, 1.0);
      final lineBot = ((ey + 1 + padY) / imageHeight).clamp(0.0, 1.0);
      final lineRect = Rect.fromLTRB(
        ((leftX - padX) / imageWidth).clamp(0.0, 1.0),
        lineTop,
        ((rightX + padX) / imageWidth).clamp(0.0, 1.0),
        lineBot,
      );

      // Extract visual word segments separated by white gaps >= 0.24 * lineHeight
      final minWordGapPx = max(2, (bh * 0.24).round());
      final words = <Rect>[];
      int? wStart;
      int wBlank = 0;
      for (int dx = leftX - xMin; dx <= rightX - xMin; dx++) {
        if (colInk[dx]) {
          wStart ??= dx;
          wBlank = 0;
        } else if (wStart != null) {
          wBlank++;
          if (wBlank >= minWordGapPx) {
            final wEnd = dx - wBlank;
            words.add(
              Rect.fromLTRB(
                ((xMin + wStart - 1) / imageWidth).clamp(0.0, 1.0),
                lineTop,
                ((xMin + wEnd + 2) / imageWidth).clamp(0.0, 1.0),
                lineBot,
              ),
            );
            wStart = null;
            wBlank = 0;
          }
        }
      }
      if (wStart != null) {
        final wEnd = (rightX - xMin) - wBlank;
        words.add(
          Rect.fromLTRB(
            ((xMin + wStart - 1) / imageWidth).clamp(0.0, 1.0),
            lineTop,
            ((xMin + wEnd + 2) / imageWidth).clamp(0.0, 1.0),
            lineBot,
          ),
        );
      }

      lines.add(lineRect);
      wordsPerLine.add(words.isEmpty ? [lineRect] : words);
    }

    return (lines: lines, wordsPerLine: wordsPerLine);
  }

  /// Convenience wrapper returning line rects only.
  static List<Rect> detectLinesFromRasterOtsu({
    required Uint8List grayscale,
    required int imageWidth,
    required int imageHeight,
    int? overrideThreshold,
  }) {
    return detectLinesAndWordsFromRasterOtsu(
      grayscale: grayscale,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      overrideThreshold: overrideThreshold,
    ).lines;
  }

  /// Strict outlier-safe line & word detection from PDF text/OCR `charRects`.
  /// Returns `null` when the text layer is corrupted OR merely a watermark.
  static ({List<Rect> lines, List<List<Rect>> wordsPerLine})?
  detectLinesAndWordsFromTextLayer({
    required String fullText,
    required List<PdfRect> charRects,
    required double pageWidth,
    required double pageHeight,
  }) {
    if (fullText.trim().isEmpty ||
        charRects.isEmpty ||
        pageWidth <= 0 ||
        pageHeight <= 0) {
      return null;
    }

    final rawGlyphs = <Rect>[];
    final count = min(fullText.length, charRects.length);
    for (int i = 0; i < count; i++) {
      final ch = fullText.codeUnitAt(i);
      if (ch <= 0x20 || ch == 0x200E || ch == 0x200F || ch == 0xFEFF) continue;

      final cr = charRects[i];
      final l = (min(cr.left, cr.right) / pageWidth).clamp(0.0, 1.0);
      final r = (max(cr.left, cr.right) / pageWidth).clamp(0.0, 1.0);
      final t = (1.0 - max(cr.top, cr.bottom) / pageHeight).clamp(0.0, 1.0);
      final b = (1.0 - min(cr.top, cr.bottom) / pageHeight).clamp(0.0, 1.0);
      final w = r - l;
      final h = b - t;
      if (w < 0.0008 || h < 0.002) continue;
      if (h > 0.065) continue;
      if (h > w * 6.5 && h > 0.028) continue;

      rawGlyphs.add(Rect.fromLTRB(l, t, r, b));
    }

    if (rawGlyphs.length < 4) return null;

    final heights = rawGlyphs.map((g) => g.height).toList()..sort();
    final medianH =
        heights[(heights.length * 0.60).floor().clamp(0, heights.length - 1)];
    if (medianH <= 0.002 || medianH > 0.06) return null;

    final maxGlyphH = medianH * 2.15;
    final cleanGlyphs = rawGlyphs.where((g) => g.height <= maxGlyphH).toList();
    if (cleanGlyphs.length < rawGlyphs.length * 0.65 ||
        cleanGlyphs.length < 4) {
      return null;
    }

    cleanGlyphs.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    final maxBandHeight = medianH * 1.85;
    final bands = <List<Rect>>[];

    for (final g in cleanGlyphs) {
      bool placed = false;
      for (final band in bands) {
        final avgCy =
            band.fold<double>(0, (s, e) => s + e.center.dy) / band.length;
        final dist = (g.center.dy - avgCy).abs();
        if (dist <= medianH * 0.65) {
          final candTop = min(band.map((e) => e.top).reduce(min), g.top);
          final candBot = max(band.map((e) => e.bottom).reduce(max), g.bottom);
          if (candBot - candTop <= maxBandHeight) {
            band.add(g);
            placed = true;
            break;
          }
        }
      }
      if (!placed) {
        bands.add([g]);
      }
    }

    // Build initial line rects
    final rawLines = <Rect>[];
    for (final band in bands) {
      double minL = band.first.left;
      double maxR = band.first.right;
      double minT = band.first.top;
      double maxB = band.first.bottom;
      for (final r in band) {
        if (r.left < minL) minL = r.left;
        if (r.right > maxR) maxR = r.right;
        if (r.top < minT) minT = r.top;
        if (r.bottom > maxB) maxB = r.bottom;
      }
      if (maxB - minT > maxBandHeight || maxR - minL < 0.01) continue;
      rawLines.add(Rect.fromLTRB(minL, minT, maxR, maxB));
    }

    // Pass 2: fuse any overlapping vertical sub-lines cleanly!
    final fusedLines = fuseOverlappingBands(rawLines, refLineH: medianH);

    // Re-bucket glyphs into fused lines & compute word boxes
    final finalLines = <Rect>[];
    final wordsPerLine = <List<Rect>>[];
    final padY = (medianH * 0.12).clamp(0.001, 0.005);
    final padX = (medianH * 0.12).clamp(0.001, 0.006);

    for (final fLine in fusedLines) {
      final padded = Rect.fromLTRB(
        (fLine.left - padX).clamp(0.0, 1.0),
        (fLine.top - padY).clamp(0.0, 1.0),
        (fLine.right + padX).clamp(0.0, 1.0),
        (fLine.bottom + padY).clamp(0.0, 1.0),
      );
      final lineGlyphs = cleanGlyphs
          .where(
            (g) =>
                g.center.dy >= fLine.top - padY &&
                g.center.dy <= fLine.bottom + padY,
          )
          .toList();
      finalLines.add(padded);
      wordsPerLine.add(
        _buildWordBoxesFromGlyphs(
          lineGlyphs,
          lineBounds: padded,
          medianH: medianH,
        ),
      );
    }

    if (finalLines.isEmpty) return null;
    return (lines: finalLines, wordsPerLine: wordsPerLine);
  }

  /// Backward-compatible wrapper returning lines only.
  static List<Rect>? detectLinesFromTextLayer({
    required String fullText,
    required List<PdfRect> charRects,
    required double pageWidth,
    required double pageHeight,
  }) {
    return detectLinesAndWordsFromTextLayer(
      fullText: fullText,
      charRects: charRects,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
    )?.lines;
  }

  /// Full watermark-safe hybrid analyzer:
  /// - Uses text layer ONLY if it's a real full text page (ignores 1-line watermarks!)
  /// - Otherwise runs Otsu horizontal/vertical projection for scanned pages.
  static Future<DetectedPageLines> detectLinesForPage(PdfPage page) async {
    if (page.width > 0 && page.height > 0) {
      try {
        final pageText = await page.loadText();
        if (pageText != null && pageText.fullText.trim().isNotEmpty) {
          final visibleChars = pageText.fullText.codeUnits
              .where((c) => c > 0x20 && c != 0x200E && c != 0x200F)
              .length;
          final res = detectLinesAndWordsFromTextLayer(
            fullText: pageText.fullText,
            charRects: pageText.charRects,
            pageWidth: page.width,
            pageHeight: page.height,
          );
          if (res != null &&
              isLikelyFullTextPage(
                lines: res.lines,
                visibleCharCount: visibleChars,
              )) {
            return DetectedPageLines(
              lines: res.lines,
              wordsPerLine: res.wordsPerLine,
              fromTextLayer: true,
              text: pageText.fullText,
              charRects: pageText.charRects,
            );
          }
        }
      } catch (_) {}
    }

    // Scanned / image-only / watermark-only PDF -> Otsu raster detection!
    try {
      const targetW = 560;
      final aspect = page.height / (page.width <= 0 ? 1 : page.width);
      final targetH = (targetW * aspect).round().clamp(280, 1020);
      final rendered = await page.render(
        fullWidth: targetW.toDouble(),
        fullHeight: targetH.toDouble(),
        width: targetW,
        height: targetH,
        backgroundColor: 0xFFFFFFFF,
        annotationRenderingMode: PdfAnnotationRenderingMode.none,
      );
      if (rendered != null) {
        try {
          final pixels = rendered.pixels;
          final count = rendered.width * rendered.height;
          if (pixels.length < count * 4) {
            return const DetectedPageLines(lines: [], fromTextLayer: false);
          }
          final gray = Uint8List(count);
          for (int i = 0; i < count; i++) {
            final o = i * 4;
            final a = pixels[o + 3];
            gray[i] = a < 20
                ? 255
                : ((pixels[o + 2] * 77 +
                          pixels[o + 1] * 150 +
                          pixels[o] * 29) >>
                      8);
          }

          var res = detectLinesAndWordsFromRasterOtsu(
            grayscale: gray,
            imageWidth: rendered.width,
            imageHeight: rendered.height,
          );

          if (res.lines.length < 2) {
            final sample = List<int>.generate(
              min(2000, count),
              (i) => gray[(i * count ~/ min(2000, count)).clamp(0, count - 1)],
            )..sort();
            final paperLum =
                sample[(sample.length * 0.80).floor().clamp(
                  0,
                  sample.length - 1,
                )];
            final retry = detectLinesAndWordsFromRasterOtsu(
              grayscale: gray,
              imageWidth: rendered.width,
              imageHeight: rendered.height,
              overrideThreshold: (paperLum - 28).clamp(40, 220),
            );
            if (retry.lines.length > res.lines.length) {
              res = retry;
            }
          }

          return DetectedPageLines(
            lines: res.lines,
            wordsPerLine: res.wordsPerLine,
            fromTextLayer: false,
          );
        } finally {
          rendered.dispose();
        }
      }
    } catch (_) {}

    return const DetectedPageLines(lines: [], fromTextLayer: false);
  }
}

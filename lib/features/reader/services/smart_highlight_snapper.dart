import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:pdfrx/pdfrx.dart';
import 'package:raff/features/reader/services/highlight_geometry.dart';

class SnappedHighlightResult {
  const SnappedHighlightResult({
    required this.normalizedRects,
    required this.matchedText,
    required this.usedTextLayer,
  });

  final List<Map<String, double>> normalizedRects;
  final String matchedText;
  final bool usedTextLayer;
}

/// Hybrid reading-order highlighter for BOTH:
/// 1. Native text / OCR PDFs (exact reading-order multi-line selection across
///    RTL Arabic & LTR English with diacritic-safe band merging).
/// 2. Scanned / image-only PDFs without OCR (horizontal ink density projection
///    with full-line RTL/LTR reading order across multiple lines).
///
/// Returns `null` when the drag lands on empty space so nothing bogus is saved!
class SmartHighlightSnapper {
  const SmartHighlightSnapper._();

  /// Analyzes a grayscale image buffer inside `[l, t, r, b]` and returns
  /// detected dark-ink horizontal line bands.
  static List<Rect> findInkLineBands({
    required Uint8List grayscale,
    required int imageWidth,
    required int imageHeight,
    required Rect normalizedSelection,
  }) {
    if (grayscale.isEmpty || imageWidth <= 0 || imageHeight <= 0) {
      return const [];
    }

    final x0 = (normalizedSelection.left * imageWidth).floor().clamp(
      0,
      imageWidth - 1,
    );
    final x1 = (normalizedSelection.right * imageWidth).ceil().clamp(
      x0 + 1,
      imageWidth,
    );
    final y0 = (normalizedSelection.top * imageHeight).floor().clamp(
      0,
      imageHeight - 1,
    );
    final y1 = (normalizedSelection.bottom * imageHeight).ceil().clamp(
      y0 + 1,
      imageHeight,
    );
    final spanW = x1 - x0;
    final spanH = y1 - y0;
    if (spanW < 4 || spanH < 4) return const [];

    // Estimate local paper background brightness using the 78th percentile
    final samples = <int>[];
    final stepY = max(1, spanH ~/ 24);
    final stepX = max(1, spanW ~/ 24);
    for (int y = y0; y < y1; y += stepY) {
      final rowOff = y * imageWidth;
      for (int x = x0; x < x1; x += stepX) {
        samples.add(grayscale[rowOff + x]);
      }
    }
    if (samples.isEmpty) return const [];
    samples.sort();
    final paperLum =
        samples[(samples.length * 0.78).floor().clamp(0, samples.length - 1)];
    final inkThreshold = max(25, paperLum - 42);

    final rowInk = List<double>.filled(spanH, 0.0);
    double maxDensity = 0.0;
    for (int dy = 0; dy < spanH; dy++) {
      final rowOff = (y0 + dy) * imageWidth;
      int darkCount = 0;
      for (int x = x0; x < x1; x++) {
        if (grayscale[rowOff + x] < inkThreshold) darkCount++;
      }
      final ratio = darkCount / spanW;
      rowInk[dy] = ratio;
      if (ratio > maxDensity) maxDensity = ratio;
    }

    if (maxDensity < 0.03) return const [];

    final rowActiveThreshold = max(0.018, maxDensity * 0.18);
    final bands = <Rect>[];
    int? bandStart;
    int blankGap = 0;
    final maxAllowedGap = max(2, (imageHeight * 0.0045).round());

    for (int dy = 0; dy < spanH; dy++) {
      if (rowInk[dy] >= rowActiveThreshold) {
        bandStart ??= dy;
        blankGap = 0;
      } else if (bandStart != null) {
        blankGap++;
        if (blankGap > maxAllowedGap) {
          final bandEnd = dy - blankGap;
          if (bandEnd - bandStart >= 2) {
            bands.add(
              Rect.fromLTRB(
                normalizedSelection.left,
                (y0 + bandStart) / imageHeight,
                normalizedSelection.right,
                (y0 + bandEnd + 1) / imageHeight,
              ),
            );
          }
          bandStart = null;
          blankGap = 0;
        }
      }
    }
    if (bandStart != null) {
      final bandEnd = spanH - 1 - blankGap;
      if (bandEnd - bandStart >= 2) {
        bands.add(
          Rect.fromLTRB(
            normalizedSelection.left,
            (y0 + bandStart) / imageHeight,
            normalizedSelection.right,
            (y0 + bandEnd + 1) / imageHeight,
          ),
        );
      }
    }

    return bands.map((r) {
      final padY = (r.height * 0.16).clamp(0.002, 0.008);
      return Rect.fromLTRB(
        r.left.clamp(0.0, 1.0),
        (r.top - padY).clamp(0.0, 1.0),
        r.right.clamp(0.0, 1.0),
        (r.bottom + padY).clamp(0.0, 1.0),
      );
    }).toList();
  }

  /// Snaps a normalized X coordinate to the nearest word boundary inside
  /// [words] on that line so highlights stop cleanly on words (e.g. 2 words,
  /// half a line, or a line and a half!).
  static ({double left, double right}) snapSpanToWords({
    required List<Rect> words,
    required double rawLeft,
    required double rawRight,
  }) {
    if (words.isEmpty) {
      return (left: rawLeft, right: rawRight);
    }
    Rect? firstHit;
    Rect? lastHit;
    for (final w in words) {
      final overlaps = w.right >= rawLeft && w.left <= rawRight;
      if (overlaps) {
        firstHit ??= w;
        lastHit = w;
      }
    }
    if (firstHit == null || lastHit == null) {
      return (left: rawLeft, right: rawRight);
    }
    return (
      left: min(firstHit.left, lastHit.left),
      right: max(firstHit.right, lastHit.right),
    );
  }

  /// Clips detected horizontal line bands according to true reading order
  /// (RTL for Arabic books, LTR for English books) and optionally snaps
  /// start/end edges cleanly to word boundaries!
  static List<Rect> applyReadingOrderMultiLine({
    required List<Rect> lines,
    required Offset startNorm,
    required Offset endNorm,
    required bool isRtl,
    List<List<Rect>> wordsPerLine = const [],
    double lineMarginLeft = 0.06,
    double lineMarginRight = 0.94,
  }) {
    if (lines.isEmpty) return const [];
    final indexed = List.generate(lines.length, (i) => i)
      ..sort((a, b) => lines[a].top.compareTo(lines[b].top));

    List<Rect> wordsAt(int sortedIdx) {
      final orig = indexed[sortedIdx];
      return orig < wordsPerLine.length ? wordsPerLine[orig] : const [];
    }

    if (indexed.length == 1) {
      final only = lines[indexed.first];
      final rawL = min(startNorm.dx, endNorm.dx).clamp(0.0, 1.0);
      final rawR = max(startNorm.dx, endNorm.dx).clamp(0.0, 1.0);
      final snapped = snapSpanToWords(
        words: wordsAt(0),
        rawLeft: rawL,
        rawRight: rawR,
      );
      return [
        Rect.fromLTRB(snapped.left, only.top, snapped.right, only.bottom),
      ];
    }

    final firstPt = startNorm.dy <= endNorm.dy ? startNorm : endNorm;
    final lastPt = startNorm.dy <= endNorm.dy ? endNorm : startNorm;

    final out = <Rect>[];
    for (int i = 0; i < indexed.length; i++) {
      final line = lines[indexed[i]];
      if (i == 0) {
        final rawL = isRtl ? min(lineMarginLeft, firstPt.dx) : firstPt.dx;
        final rawR = isRtl ? firstPt.dx : max(lineMarginRight, firstPt.dx);
        final snapped = snapSpanToWords(
          words: wordsAt(i),
          rawLeft: rawL.clamp(0.0, 1.0),
          rawRight: rawR.clamp(0.0, 1.0),
        );
        out.add(
          Rect.fromLTRB(snapped.left, line.top, snapped.right, line.bottom),
        );
      } else if (i == indexed.length - 1) {
        final rawL = isRtl ? lastPt.dx : min(lineMarginLeft, lastPt.dx);
        final rawR = isRtl ? max(lineMarginRight, lastPt.dx) : lastPt.dx;
        final snapped = snapSpanToWords(
          words: wordsAt(i),
          rawLeft: rawL.clamp(0.0, 1.0),
          rawRight: rawR.clamp(0.0, 1.0),
        );
        out.add(
          Rect.fromLTRB(snapped.left, line.top, snapped.right, line.bottom),
        );
      } else {
        out.add(Rect.fromLTRB(line.left, line.top, line.right, line.bottom));
      }
    }
    return out;
  }

  /// Backward-compatible helper kept for unit tests.
  static List<Map<String, double>> buildFallbackStraightBand(
    Rect normalizedSelection,
  ) {
    final l = min(
      normalizedSelection.left,
      normalizedSelection.right,
    ).clamp(0.0, 1.0);
    final r = max(
      normalizedSelection.left,
      normalizedSelection.right,
    ).clamp(0.0, 1.0);
    final cy = normalizedSelection.center.dy.clamp(0.0, 1.0);
    final rawH = normalizedSelection.height;
    final h = rawH < 0.022 ? 0.026 : rawH.clamp(0.024, 0.045);
    return [
      {
        'l': l,
        't': (cy - h * 0.5).clamp(0.0, 1.0),
        'r': r,
        'b': (cy + h * 0.5).clamp(0.0, 1.0),
        'n': 1.0,
      },
    ];
  }

  /// Hybrid reading-order snapper. Returns `null` when nothing valid was
  /// dragged (empty whitespace / margin / accidental tap).
  static Future<SnappedHighlightResult?> snapDragToLines({
    required PdfPage page,
    required Offset startNorm,
    required Offset endNorm,
    required bool isRtl,
    required String fallbackLabel,
  }) async {
    final dx = (endNorm.dx - startNorm.dx).abs();
    final dy = (endNorm.dy - startNorm.dy).abs();
    // Ignore tiny accidental taps or micro-drags
    if (dx < 0.03 && dy < 0.03) return null;

    final topNorm = min(startNorm.dy, endNorm.dy).clamp(0.0, 1.0);
    final botNorm = max(startNorm.dy, endNorm.dy).clamp(0.0, 1.0);
    final isMultiLine = dy > 0.028;

    // For multi-line drags, capture the full reading span across the page width;
    // for single-line drags, capture strictly between startX and endX.
    final selL = isMultiLine
        ? 0.05
        : min(startNorm.dx, endNorm.dx).clamp(0.0, 1.0);
    final selR = isMultiLine
        ? 0.95
        : max(startNorm.dx, endNorm.dx).clamp(0.0, 1.0);
    final expandedTop = (topNorm - 0.010).clamp(0.0, 1.0);
    final expandedBot = (botNorm + 0.010).clamp(0.0, 1.0);

    // 1. Try real PDF text / OCR layer using true reading-order character ranges
    if (page.width > 0 && page.height > 0) {
      try {
        final pageText = await page.loadText();
        if (pageText != null && pageText.fullText.trim().isNotEmpty) {
          final pdfTop = (1.0 - expandedTop) * page.height;
          final pdfBot = (1.0 - expandedBot) * page.height;
          final firstAnchor = startNorm.dy <= endNorm.dy ? startNorm : endNorm;
          final lastAnchor = startNorm.dy <= endNorm.dy ? endNorm : startNorm;

          final charRects = pageText.charRects;
          final text = pageText.fullText;

          // Collect all characters inside the vertical band [pdfBot..pdfTop]
          int firstIdx = -1;
          int lastIdx = -1;
          double bestStartDist = double.infinity;
          double bestEndDist = double.infinity;

          for (int i = 0; i < charRects.length && i < text.length; i++) {
            final cr = charRects[i];
            final cx = (cr.left + cr.right) * 0.5 / page.width;
            final cy = 1.0 - ((cr.top + cr.bottom) * 0.5 / page.height);
            if (cy < expandedTop || cy > expandedBot) continue;
            if (!isMultiLine && (cx < selL || cx > selR)) continue;

            final dStart =
                (cx - firstAnchor.dx).abs() * 1.2 +
                (cy - firstAnchor.dy).abs() * 4.0;
            final dEnd =
                (cx - lastAnchor.dx).abs() * 1.2 +
                (cy - lastAnchor.dy).abs() * 4.0;
            if (dStart < bestStartDist) {
              bestStartDist = dStart;
              firstIdx = i;
            }
            if (dEnd < bestEndDist) {
              bestEndDist = dEnd;
              lastIdx = i;
            }
          }

          if (firstIdx != -1 && lastIdx != -1) {
            final lo = min(firstIdx, lastIdx);
            final hi = max(firstIdx, lastIdx);
            final hitRects = <Rect>[];
            final buf = StringBuffer();
            for (int i = lo; i <= hi; i++) {
              final cr = charRects[i];
              // Skip stray chars far outside the vertical band
              if (cr.bottom < pdfBot - page.height * 0.02 ||
                  cr.top > pdfTop + page.height * 0.02) {
                continue;
              }
              hitRects.add(Rect.fromLTRB(cr.left, cr.top, cr.right, cr.bottom));
              buf.write(text[i]);
            }

            if (hitRects.isNotEmpty) {
              final merged = HighlightGeometry.mergePdfLineRects(
                hitRects,
                pageWidth: page.width,
                pageHeight: page.height,
              );
              final matched = buf.toString().trim();
              if (merged.isNotEmpty && matched.isNotEmpty) {
                return SnappedHighlightResult(
                  normalizedRects: merged,
                  matchedText: matched,
                  usedTextLayer: true,
                );
              }
            }
          }
          // Page has real text layer, and user dragged in empty margin/whitespace:
          // do NOT create a fake highlight!
          return null;
        }
      } catch (_) {}
    }

    // 2. Scanned / image-only PDF (no OCR): detect actual dark ink lines!
    try {
      const targetW = 520;
      final aspect = page.height / (page.width <= 0 ? 1 : page.width);
      final targetH = (targetW * aspect).round().clamp(240, 960);

      final rendered = await page.render(
        fullWidth: targetW.toDouble(),
        fullHeight: targetH.toDouble(),
        width: targetW,
        height: targetH,
      );
      if (rendered != null) {
        try {
          final pixels = rendered.pixels;
          final count = rendered.width * rendered.height;
          final gray = Uint8List(count);
          for (int i = 0; i < count; i++) {
            final o = i * 4;
            gray[i] =
                ((pixels[o + 2] * 77 + pixels[o + 1] * 150 + pixels[o] * 29) >>
                8);
          }

          final detected = findInkLineBands(
            grayscale: gray,
            imageWidth: rendered.width,
            imageHeight: rendered.height,
            normalizedSelection: Rect.fromLTRB(
              selL,
              expandedTop,
              selR,
              expandedBot,
            ),
          );
          if (detected.isNotEmpty) {
            final clipped = applyReadingOrderMultiLine(
              lines: detected,
              startNorm: startNorm,
              endNorm: endNorm,
              isRtl: isRtl,
              lineMarginLeft: selL,
              lineMarginRight: selR,
            );
            return SnappedHighlightResult(
              normalizedRects: clipped
                  .map(
                    (rect) => {
                      'l': rect.left,
                      't': rect.top,
                      'r': rect.right,
                      'b': rect.bottom,
                      'n': 1.0,
                    },
                  )
                  .toList(),
              matchedText: fallbackLabel,
              usedTextLayer: false,
            );
          }
        } finally {
          rendered.dispose();
        }
      }
    } catch (_) {}

    // Empty whitespace on scanned page -> do NOT save bogus highlight!
    return null;
  }
}

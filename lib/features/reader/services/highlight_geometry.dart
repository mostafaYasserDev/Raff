import 'dart:convert';
import 'dart:math';
import 'dart:ui';

/// Universal line-band merging and realistic organic highlighter geometry.
/// Handles Arabic diacritics (harakat/tashkeel), English, CJK, and mixed text
/// without splitting a single line into duplicate overlapping strips.
class HighlightGeometry {
  const HighlightGeometry._();

  /// Merges fragmented per-character/per-word PDF bounding rectangles into
  /// clean, single, gap-free line bands (normalized in top-left 0..1 space).
  static List<Map<String, double>> mergePdfLineRects(
    List<Rect> rawRects, {
    required double pageWidth,
    required double pageHeight,
  }) {
    if (rawRects.isEmpty || pageWidth <= 0 || pageHeight <= 0) return const [];

    // Convert to normalized top-left coordinates (0..1, top < bottom)
    final normalized = <Rect>[];
    for (final r in rawRects) {
      final l = (min(r.left, r.right) / pageWidth).clamp(0.0, 1.0);
      final right = (max(r.left, r.right) / pageWidth).clamp(0.0, 1.0);
      final t = (1.0 - max(r.top, r.bottom) / pageHeight).clamp(0.0, 1.0);
      final b = (1.0 - min(r.top, r.bottom) / pageHeight).clamp(0.0, 1.0);
      if (right - l <= 0.0005 || b - t <= 0.0005) continue;
      normalized.add(Rect.fromLTRB(l, t, right, b));
    }
    if (normalized.isEmpty) return const [];

    // Compute robust baseline line height using the 75th percentile (ignores
    // tiny Arabic diacritics like fatha/kasra/shadda that shrink `minH`!).
    final heights = normalized.map((r) => r.height).toList()..sort();
    final refLineH =
        heights[(heights.length * 0.75).floor().clamp(0, heights.length - 1)];

    // Sort top-to-bottom by vertical center, then left-to-right
    normalized.sort((a, b) {
      final cyCmp = a.center.dy.compareTo(b.center.dy);
      if (cyCmp != 0) return cyCmp;
      return a.left.compareTo(b.left);
    });

    // Pass 1: group glyphs/diacritics belonging to the same visual line
    final bands = <List<Rect>>[];
    for (final rect in normalized) {
      bool placed = false;
      for (final band in bands) {
        final avgCy =
            band.fold<double>(0, (s, e) => s + e.center.dy) / band.length;
        final bandMinT = band.map((e) => e.top).reduce(min);
        final bandMaxB = band.map((e) => e.bottom).reduce(max);
        final bandH = max(bandMaxB - bandMinT, refLineH);

        final dist = (rect.center.dy - avgCy).abs();
        final overlap = min(bandMaxB, rect.bottom) - max(bandMinT, rect.top);
        // Generous tolerance so Arabic diacritics & descenders attach to their line!
        if (dist <= bandH * 0.72 ||
            overlap >= -refLineH * 0.15 && dist <= refLineH * 0.95) {
          band.add(rect);
          placed = true;
          break;
        }
      }
      if (!placed) {
        bands.add([rect]);
      }
    }

    // Build initial raw merged bands
    var mergedRects = bands.map((band) {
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
      return Rect.fromLTRB(minL, minT, maxR, maxB);
    }).toList();

    // Pass 2: fuse any two line bands that still overlap significantly vertically
    // and share horizontal range (prevents duplicate stacked highlight strips!).
    mergedRects.sort((a, b) => a.top.compareTo(b.top));
    final fused = <Rect>[];
    for (final cur in mergedRects) {
      if (fused.isEmpty) {
        fused.add(cur);
        continue;
      }
      final prev = fused.last;
      final vOverlap = min(prev.bottom, cur.bottom) - max(prev.top, cur.top);
      final minBandH = min(prev.height, cur.height);
      final cyDist = (cur.center.dy - prev.center.dy).abs();
      if (vOverlap >= minBandH * 0.25 || cyDist <= refLineH * 0.60) {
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

    // Apply uniform subtle visual padding
    final result = <Map<String, double>>[];
    for (final r in fused) {
      final h = max(r.height, refLineH);
      final padY = (h * 0.12).clamp(0.001, 0.006);
      final padX = (h * 0.14).clamp(0.002, 0.007);
      result.add({
        'l': (r.left - padX).clamp(0.0, 1.0),
        't': (r.top - padY).clamp(0.0, 1.0),
        'r': (r.right + padX).clamp(0.0, 1.0),
        'b': (r.bottom + padY).clamp(0.0, 1.0),
        'n': 1.0,
      });
    }
    return result;
  }

  /// Checks whether two normalized rect lists overlap substantially on the same
  /// line (used to prevent accidental duplicate saves).
  static bool rectsSubstantiallyOverlap(
    List<Rect> existing,
    List<Rect> incoming,
  ) {
    if (existing.isEmpty || incoming.isEmpty) return false;
    int overlapped = 0;
    for (final inc in incoming) {
      for (final ex in existing) {
        final ix = max(0.0, min(inc.right, ex.right) - max(inc.left, ex.left));
        final iy = max(0.0, min(inc.bottom, ex.bottom) - max(inc.top, ex.top));
        final inter = ix * iy;
        final incArea = max(1e-6, inc.width * inc.height);
        if (inter / incArea >= 0.65) {
          overlapped++;
          break;
        }
      }
    }
    return overlapped == incoming.length;
  }

  /// Decodes stored rects JSON into Flutter Canvas rects for a given [pageRect].
  static List<Rect> decodeToCanvasRects(String rectsJson, Rect pageRect) {
    final result = <Rect>[];
    try {
      final list = jsonDecode(rectsJson) as List<dynamic>;
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final l = (m['l'] as num).toDouble();
        final t = (m['t'] as num).toDouble();
        final r = (m['r'] as num).toDouble();
        final b = (m['b'] as num).toDouble();
        final isNormalizedTopLeft = m.containsKey('n');
        final rect = isNormalizedTopLeft
            ? Rect.fromLTRB(
                pageRect.left + l * pageRect.width,
                pageRect.top + t * pageRect.height,
                pageRect.left + r * pageRect.width,
                pageRect.top + b * pageRect.height,
              )
            : Rect.fromLTRB(
                pageRect.left + l * pageRect.width,
                pageRect.top + (1.0 - t) * pageRect.height,
                pageRect.left + r * pageRect.width,
                pageRect.top + (1.0 - b) * pageRect.height,
              );
        result.add(rect);
      }
    } catch (_) {}
    return result;
  }

  /// Builds an unmistakably hand-drawn, gently trembling highlighter stroke:
  /// - Multi-point organic dip & rise along both top and bottom edges
  ///   (resembling a real human hand pulling a marker across a book)
  /// - Subtle whole-line drift tilt from start to end
  /// - Slightly slanted, uneven chisel-tip start & end edges
  /// Deterministic per [seed] so every highlight looks uniquely different
  /// without flickering on scroll.
  static Path buildOrganicHighlightPath(Rect rect, {required int seed}) {
    final rng = Random(seed);
    final h = rect.height;
    final w = rect.width;

    // Distinct, clearly visible hand tremor amplitude (~22–32% of line height)
    final ampY = (h * (0.20 + rng.nextDouble() * 0.12)).clamp(2.5, 8.5);
    // Whole-line human drift (slight upward or downward slope across the line)
    final lineDrift = (rng.nextDouble() - 0.5) * (h * 0.28).clamp(2.0, 7.0);
    // Uneven chisel-tip ends & slight marker overshoot
    final slantL = (h * 0.20).clamp(2.0, 5.5) * (rng.nextBool() ? 1.0 : -0.7);
    final slantR = (h * 0.20).clamp(2.0, 5.5) * (rng.nextBool() ? 1.0 : -0.7);
    final overL = (rng.nextDouble() * 4.5 + 1.0);
    final overR = (rng.nextDouble() * 4.5 + 1.0);

    // Control point spacing ~20–28px for authentic irregular hand motion
    final stepW = 20.0 + rng.nextDouble() * 9.0;
    final segCount = max(4, min(28, (w / stepW).round()));

    // Build irregular X positions (never strictly uniform!)
    final xs = <double>[rect.left - overL];
    for (int i = 1; i < segCount; i++) {
      final base = rect.left + (w * i / segCount);
      final jitterX = (rng.nextDouble() - 0.5) * (w / segCount) * 0.35;
      xs.add(base + jitterX);
    }
    xs.add(rect.right + overR);

    // Build top edge with lively unpredictable dips & rises
    final topPts = <Offset>[];
    final botPts = <Offset>[];
    double carryT = (rng.nextDouble() - 0.5) * ampY * 0.7;
    double carryB = (rng.nextDouble() - 0.5) * ampY * 0.7;

    for (int i = 0; i < xs.length; i++) {
      final t = xs.length > 1 ? i / (xs.length - 1) : 0.0;
      final drift = lineDrift * (t - 0.5);
      // Random walk + fresh perturbation so edges feel genuinely hand-drawn
      carryT = (carryT * 0.35) + (rng.nextDouble() - 0.5) * ampY * 1.45;
      carryB = (carryB * 0.35) + (rng.nextDouble() - 0.5) * ampY * 1.45;
      final thicknessPulse = (rng.nextDouble() - 0.5) * ampY * 0.45;

      final topX =
          xs[i] +
          (i == 0 ? slantL * 0.45 : (i == xs.length - 1 ? slantR * 0.45 : 0));
      final botX =
          xs[i] -
          (i == 0 ? slantL * 0.45 : (i == xs.length - 1 ? slantR * 0.45 : 0));

      topPts.add(Offset(topX, rect.top + drift + carryT));
      botPts.add(Offset(botX, rect.bottom + drift + carryB + thicknessPulse));
    }

    final path = Path()..moveTo(topPts.first.dx, topPts.first.dy);

    // Smooth quadratic spline along top edge
    for (int i = 1; i < topPts.length - 1; i++) {
      final mid = Offset(
        (topPts[i].dx + topPts[i + 1].dx) * 0.5,
        (topPts[i].dy + topPts[i + 1].dy) * 0.5,
      );
      path.quadraticBezierTo(topPts[i].dx, topPts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(topPts.last.dx, topPts.last.dy);

    // Right chisel-tip edge
    path.quadraticBezierTo(
      (topPts.last.dx + botPts.last.dx) * 0.5 + (rng.nextDouble() - 0.5) * 3.0,
      (topPts.last.dy + botPts.last.dy) * 0.5,
      botPts.last.dx,
      botPts.last.dy,
    );

    // Smooth quadratic spline back along bottom edge
    for (int i = botPts.length - 2; i > 0; i--) {
      final mid = Offset(
        (botPts[i].dx + botPts[i - 1].dx) * 0.5,
        (botPts[i].dy + botPts[i - 1].dy) * 0.5,
      );
      path.quadraticBezierTo(botPts[i].dx, botPts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(botPts.first.dx, botPts.first.dy);

    // Left chisel-tip closing edge
    path.quadraticBezierTo(
      (botPts.first.dx + topPts.first.dx) * 0.5 +
          (rng.nextDouble() - 0.5) * 3.0,
      (botPts.first.dy + topPts.first.dy) * 0.5,
      topPts.first.dx,
      topPts.first.dy,
    );

    path.close();
    return path;
  }

  /// Paints a freehand stroke stored as normalized JSON points.
  /// Supports both legacy single-stroke (`p`) and split multi-stroke (`sp`)
  /// payloads created by the eraser tool.
  static Path decodeStrokePath(String strokesJson, Rect pageRect) {
    final path = Path();
    try {
      final decoded = jsonDecode(strokesJson) as Map<String, dynamic>;
      final multi = decoded['sp'] as List<dynamic>?;
      if (multi != null) {
        for (final rawStroke in multi) {
          _appendStroke(
            path,
            rawStroke as List<dynamic>? ?? const [],
            pageRect,
          );
        }
      } else {
        final points = decoded['p'] as List<dynamic>? ?? const [];
        _appendStroke(path, points, pageRect);
      }
    } catch (_) {}
    return path;
  }

  static void _appendStroke(Path path, List<dynamic> points, Rect pageRect) {
    for (int i = 0; i < points.length; i++) {
      final pt = points[i] as Map<String, dynamic>;
      final x = pageRect.left + (pt['x'] as num).toDouble() * pageRect.width;
      final y = pageRect.top + (pt['y'] as num).toDouble() * pageRect.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prev = points[i - 1] as Map<String, dynamic>;
        final px =
            pageRect.left + (prev['x'] as num).toDouble() * pageRect.width;
        final py =
            pageRect.top + (prev['y'] as num).toDouble() * pageRect.height;
        path.quadraticBezierTo(px, py, (px + x) * 0.5, (py + y) * 0.5);
      }
    }
  }

  static double decodeStrokeWidth(String strokesJson, Rect pageRect) {
    try {
      final decoded = jsonDecode(strokesJson) as Map<String, dynamic>;
      final rel = (decoded['w'] as num?)?.toDouble() ?? 0.028;
      return (rel * pageRect.width).clamp(8.0, 44.0);
    } catch (_) {
      return 16.0;
    }
  }
}

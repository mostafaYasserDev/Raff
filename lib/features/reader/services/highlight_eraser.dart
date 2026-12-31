import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:raff/data/database/app_database.dart';

/// Pure geometry helpers for:
/// 1. Direct tap hit-testing on highlights (`pointHitsAnnotation`).
/// 2. Erasing freehand strokes by splitting surviving polylines.
/// 3. Erasing automatic/smart highlights **word-by-word** using detected
///    word boxes (with graceful fine-chunk fallback for uncached pages).
class HighlightEraser {
  const HighlightEraser._();

  /// Decodes normalized top-left `[0..1]` rects from `rectsJson`.
  static List<Rect> decodeNormalizedRects(String? rectsJson) {
    if (rectsJson == null || rectsJson.isEmpty) return const [];
    final out = <Rect>[];
    try {
      final list = jsonDecode(rectsJson) as List<dynamic>;
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final rawL = (m['l'] ?? m['left']) as num?;
        final rawT = (m['t'] ?? m['top']) as num?;
        final rawR = (m['r'] ?? m['right']) as num?;
        final rawB = (m['b'] ?? m['bottom']) as num?;
        if (rawL == null || rawT == null || rawR == null || rawB == null) {
          continue;
        }
        final l = rawL.toDouble();
        final r = rawR.toDouble();
        final hasTopLeftFlag = m.containsKey('n');
        final t = hasTopLeftFlag ? rawT.toDouble() : (1.0 - rawT.toDouble());
        final b = hasTopLeftFlag ? rawB.toDouble() : (1.0 - rawB.toDouble());
        final normL = math.min(l, r).clamp(0.0, 1.0);
        final normR = math.max(l, r).clamp(0.0, 1.0);
        final normT = math.min(t, b).clamp(0.0, 1.0);
        final normB = math.max(t, b).clamp(0.0, 1.0);
        if (normR - normL <= 0.0005 || normB - normT <= 0.0005) continue;
        out.add(Rect.fromLTRB(normL, normT, normR, normB));
      }
    } catch (_) {}
    return out;
  }

  /// Encodes normalized top-left `[0..1]` rects into `rectsJson`.
  static String encodeNormalizedRects(List<Rect> rects) {
    final payload = rects
        .map(
          (r) => {
            'l': r.left,
            't': r.top,
            'r': r.right,
            'b': r.bottom,
            'n': 1.0,
          },
        )
        .toList(growable: false);
    return jsonEncode(payload);
  }

  /// Decodes freehand strokes in normalized `[0..1]` page space.
  /// Supports both legacy single-stroke `{'w': 0.032, 'p': [...]}` and
  /// split multi-stroke `{'w': 0.032, 'sp': [[...], [...]]}` payloads.
  static ({double width, List<List<Offset>> strokes}) decodeFreehandStrokes(
    String? strokesJson,
  ) {
    if (strokesJson == null || strokesJson.isEmpty) {
      return (width: 0.032, strokes: const []);
    }
    try {
      final decoded = jsonDecode(strokesJson) as Map<String, dynamic>;
      final width = (decoded['w'] as num?)?.toDouble() ?? 0.032;
      final strokes = <List<Offset>>[];

      final multi = decoded['sp'] as List<dynamic>?;
      if (multi != null) {
        for (final rawStroke in multi) {
          final pts = _parsePoints(rawStroke as List<dynamic>?);
          if (pts.length >= 2) strokes.add(pts);
        }
      } else {
        final pts = _parsePoints(decoded['p'] as List<dynamic>?);
        if (pts.length >= 2) strokes.add(pts);
      }
      return (width: width, strokes: strokes);
    } catch (_) {
      return (width: 0.032, strokes: const []);
    }
  }

  static List<Offset> _parsePoints(List<dynamic>? raw) {
    if (raw == null) return const [];
    final pts = <Offset>[];
    for (final item in raw) {
      final m = item as Map<String, dynamic>;
      final x = (m['x'] as num?)?.toDouble();
      final y = (m['y'] as num?)?.toDouble();
      if (x != null && y != null) {
        pts.add(Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0)));
      }
    }
    return pts;
  }

  /// Encodes one or more surviving freehand strokes into `strokesJson`.
  static String encodeFreehandStrokes({
    required double width,
    required List<List<Offset>> strokes,
  }) {
    if (strokes.length == 1) {
      return jsonEncode({
        'w': width,
        'p': strokes.first
            .map((pt) => {'x': pt.dx, 'y': pt.dy})
            .toList(growable: false),
      });
    }
    return jsonEncode({
      'w': width,
      'sp': strokes
          .map(
            (s) =>
                s.map((pt) => {'x': pt.dx, 'y': pt.dy}).toList(growable: false),
          )
          .toList(growable: false),
    });
  }

  /// Shortest Euclidean distance from point [p] to line segment `[a, b]`.
  static double distanceToSegment(Offset p, Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final lenSq = dx * dx + dy * dy;
    if (lenSq <= 1e-12) return (p - a).distance;
    final t = (((p.dx - a.dx) * dx + (p.dy - a.dy) * dy) / lenSq).clamp(
      0.0,
      1.0,
    );
    final proj = Offset(a.dx + t * dx, a.dy + t * dy);
    return (p - proj).distance;
  }

  /// Returns `true` if circle `(center, radius)` intersects axis-aligned [rect].
  static bool circleIntersectsRect(Offset center, double radius, Rect rect) {
    final closestX = center.dx.clamp(rect.left, rect.right);
    final closestY = center.dy.clamp(rect.top, rect.bottom);
    final dx = center.dx - closestX;
    final dy = center.dy - closestY;
    return (dx * dx + dy * dy) <= radius * radius;
  }

  /// Tests whether a normalized `[0..1]` tap point hits a highlight annotation.
  static bool pointHitsAnnotation({
    required Offset normPoint,
    required Highlight highlight,
    double rectToleranceX = 0.012,
    double rectToleranceY = 0.014,
    double strokeTolerance = 0.018,
  }) {
    if (highlight.highlightType == 'freehand' &&
        highlight.strokesJson != null) {
      final decoded = decodeFreehandStrokes(highlight.strokesJson);
      final hitRadius = (decoded.width * 0.65) + strokeTolerance;
      for (final stroke in decoded.strokes) {
        for (int i = 0; i < stroke.length - 1; i++) {
          if (distanceToSegment(normPoint, stroke[i], stroke[i + 1]) <=
              hitRadius) {
            return true;
          }
        }
      }
      return false;
    }

    final rects = decodeNormalizedRects(highlight.rectsJson);
    for (final r in rects) {
      final inflated = Rect.fromLTRB(
        r.left - rectToleranceX,
        r.top - rectToleranceY,
        r.right + rectToleranceX,
        r.bottom + rectToleranceY,
      );
      if (inflated.contains(normPoint)) return true;
    }
    return false;
  }

  /// Finds the topmost (most recent) highlight hit by [normPoint].
  static Highlight? findHitHighlight({
    required Offset normPoint,
    required List<Highlight> pageHighlights,
  }) {
    for (int i = pageHighlights.length - 1; i >= 0; i--) {
      final h = pageHighlights[i];
      if (pointHitsAnnotation(normPoint: normPoint, highlight: h)) {
        return h;
      }
    }
    return null;
  }

  /// Erases freehand stroke points inside circle `(normCenter, radius)`,
  /// splitting remaining points cleanly into separate sub-strokes.
  /// Returns `strokesJson: null` when the entire highlight was erased.
  static ({bool changed, String? strokesJson}) eraseFreehandAtPoint({
    required String strokesJson,
    required Offset normCenter,
    required double radius,
  }) {
    final decoded = decodeFreehandStrokes(strokesJson);
    if (decoded.strokes.isEmpty) {
      return (changed: false, strokesJson: strokesJson);
    }

    final effectiveR = radius + (decoded.width * 0.35);
    bool changed = false;
    final surviving = <List<Offset>>[];

    for (final stroke in decoded.strokes) {
      var current = <Offset>[];
      for (int i = 0; i < stroke.length; i++) {
        final pt = stroke[i];
        final pointHit = (pt - normCenter).distance <= effectiveR;
        final segHit =
            current.isNotEmpty &&
            distanceToSegment(normCenter, current.last, pt) <= effectiveR;

        if (pointHit || segHit) {
          changed = true;
          if (current.length >= 2) {
            surviving.add(current);
          }
          current = <Offset>[];
          // If only the segment crossed the eraser but pt itself survived, start fresh at pt
          if (!pointHit) {
            current.add(pt);
          }
        } else {
          current.add(pt);
        }
      }
      if (current.length >= 2) {
        surviving.add(current);
      }
    }

    if (!changed) {
      return (changed: false, strokesJson: strokesJson);
    }
    if (surviving.isEmpty) {
      return (changed: true, strokesJson: null);
    }
    return (
      changed: true,
      strokesJson: encodeFreehandStrokes(
        width: decoded.width,
        strokes: surviving,
      ),
    );
  }

  /// Erases automatic/smart highlight rects **word-by-word** using detected
  /// [wordsPerLine] for the page. Falls back to fine horizontal word-sized
  /// segments when word boxes aren't available.
  static ({bool changed, List<Rect> remainingRects, String? rectsJson})
  eraseAutoRectsWordByWord({
    required String rectsJson,
    required Offset normCenter,
    required double radius,
    List<Rect> pageLines = const [],
    List<List<Rect>> wordsPerLine = const [],
  }) {
    final rects = decodeNormalizedRects(rectsJson);
    if (rects.isEmpty) {
      return (changed: false, remainingRects: const [], rectsJson: rectsJson);
    }

    bool changed = false;
    final nextRects = <Rect>[];

    for (final r in rects) {
      if (!circleIntersectsRect(normCenter, radius, r)) {
        nextRects.add(r);
        continue;
      }

      // Split this line highlight rect into word-level segments
      final wordSegments = _splitRectIntoWordSegments(
        rect: r,
        pageLines: pageLines,
        wordsPerLine: wordsPerLine,
      );

      final kept = <Rect>[];
      for (final seg in wordSegments) {
        if (circleIntersectsRect(normCenter, radius, seg)) {
          changed = true;
        } else {
          kept.add(seg);
        }
      }

      // Merge contiguous surviving word segments back into clean gap-free bands
      nextRects.addAll(_mergeAdjacentHorizontalRects(kept));
    }

    if (!changed) {
      return (changed: false, remainingRects: rects, rectsJson: rectsJson);
    }
    if (nextRects.isEmpty) {
      return (changed: true, remainingRects: const [], rectsJson: null);
    }
    return (
      changed: true,
      remainingRects: nextRects,
      rectsJson: encodeNormalizedRects(nextRects),
    );
  }

  static List<Rect> _splitRectIntoWordSegments({
    required Rect rect,
    required List<Rect> pageLines,
    required List<List<Rect>> wordsPerLine,
  }) {
    // 1. Try matching detected real word boxes on the same visual line
    int bestLineIdx = -1;
    double bestOverlap = 0.0;
    for (int i = 0; i < pageLines.length && i < wordsPerLine.length; i++) {
      final line = pageLines[i];
      if (wordsPerLine[i].isEmpty) continue;
      final ov =
          math.min(rect.bottom, line.bottom) - math.max(rect.top, line.top);
      final minH = math.min(rect.height, line.height);
      if (minH <= 0) continue;
      final ratio = ov / minH;
      if (ratio >= 0.40 && ratio > bestOverlap) {
        bestOverlap = ratio;
        bestLineIdx = i;
      }
    }

    if (bestLineIdx != -1) {
      final clippedWords = <Rect>[];
      for (final w in wordsPerLine[bestLineIdx]) {
        if (w.right <= rect.left + 0.002 || w.left >= rect.right - 0.002) {
          continue;
        }
        final l = math.max(rect.left, w.left);
        final r = math.min(rect.right, w.right);
        if (r - l > 0.004) {
          clippedWords.add(Rect.fromLTRB(l, rect.top, r, rect.bottom));
        }
      }
      if (clippedWords.isNotEmpty) {
        clippedWords.sort((a, b) => a.left.compareTo(b.left));
        return clippedWords;
      }
    }

    // 2. Fallback: slice into compact word-sized horizontal chunks (~4.5% of page width)
    const targetChunkW = 0.045;
    final count = math.max(1, (rect.width / targetChunkW).round());
    final step = rect.width / count;
    final chunks = <Rect>[];
    for (int i = 0; i < count; i++) {
      final l = rect.left + i * step;
      final r = i == count - 1 ? rect.right : l + step;
      chunks.add(Rect.fromLTRB(l, rect.top, r, rect.bottom));
    }
    return chunks;
  }

  static List<Rect> _mergeAdjacentHorizontalRects(List<Rect> rects) {
    if (rects.length <= 1) return rects;
    final sorted = List<Rect>.from(rects)
      ..sort((a, b) => a.left.compareTo(b.left));
    final merged = <Rect>[sorted.first];
    for (int i = 1; i < sorted.length; i++) {
      final prev = merged.last;
      final cur = sorted[i];
      // Merge words separated only by normal inter-word spacing (≤ 2.2% page width)
      if (cur.left - prev.right <= 0.022) {
        merged[merged.length - 1] = Rect.fromLTRB(
          prev.left,
          math.min(prev.top, cur.top),
          math.max(prev.right, cur.right),
          math.max(prev.bottom, cur.bottom),
        );
      } else {
        merged.add(cur);
      }
    }
    return merged;
  }
}

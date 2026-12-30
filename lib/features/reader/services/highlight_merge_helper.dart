import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/quotes/services/quote_clip_service.dart';

/// Pure helpers for Smart Multi-Stroke Highlight Merging so lifting a finger
/// mid-quote continues the SAME highlight instead of splitting it into pieces.
class HighlightMergeHelper {
  const HighlightMergeHelper._();

  /// Returns `true` if a newly drawn highlight belongs to the same continuing
  /// quote as [previous].
  static bool shouldMerge({
    required Highlight previous,
    required int pageNumber,
    required String colorHex,
    required String highlightType,
    required List<Rect> newNormRects,
    required DateTime now,
    Duration maxGapDuration = const Duration(seconds: 6),
  }) {
    if (previous.pageNumber != pageNumber) return false;
    if (previous.colorHex.toUpperCase() != colorHex.toUpperCase()) return false;
    if (previous.highlightType != highlightType) return false;

    final prevRects = QuoteClipService.parseNormalizedRects(previous.rectsJson);
    if (prevRects.isEmpty || newNormRects.isEmpty) return false;

    // Quick temporal continuation: user lifted finger and kept highlighting immediately
    final elapsed = now.difference(previous.createdAt).abs();
    final isSpatiallyClose = _areRectSetsClose(prevRects, newNormRects);
    if (isSpatiallyClose) return true;
    return elapsed <= maxGapDuration &&
        _areVerticallyAdjacent(prevRects, newNormRects);
  }

  static bool _areRectSetsClose(List<Rect> a, List<Rect> b) {
    final avgH = _averageHeight([...a, ...b]);
    final maxVerticalGap = math.max(0.045, avgH * 2.2);
    for (final ra in a) {
      for (final rb in b) {
        final vGap = math.max(
          0.0,
          math.max(ra.top - rb.bottom, rb.top - ra.bottom),
        );
        if (vGap <= maxVerticalGap) return true;
      }
    }
    return false;
  }

  static bool _areVerticallyAdjacent(List<Rect> a, List<Rect> b) {
    final unionA = QuoteClipService.computeUnionClipRect(a, padX: 0, padY: 0);
    final unionB = QuoteClipService.computeUnionClipRect(b, padX: 0, padY: 0);
    if (unionA == null || unionB == null) return false;
    final gap = math.max(
      0.0,
      math.max(unionA.top - unionB.bottom, unionB.top - unionA.bottom),
    );
    return gap <= 0.12;
  }

  static double _averageHeight(List<Rect> rects) {
    if (rects.isEmpty) return 0.025;
    final sum = rects.fold<double>(0.0, (acc, r) => acc + r.height);
    return sum / rects.length;
  }

  /// Combines existing and new normalized rects (sorted top-to-bottom) and
  /// joins text cleanly without duplicate whitespace.
  static ({String rectsJson, String selectedText}) merge({
    required Highlight previous,
    required List<Rect> newNormRects,
    required String newText,
  }) {
    final existingRects = QuoteClipService.parseNormalizedRects(
      previous.rectsJson,
    );
    final combined = <Rect>[...existingRects, ...newNormRects]
      ..sort((a, b) {
        final topCmp = a.top.compareTo(b.top);
        if ((a.top - b.top).abs() > 0.008) return topCmp;
        return a.left.compareTo(b.left);
      });

    final encoded = combined
        .map((r) => {'l': r.left, 't': r.top, 'r': r.right, 'b': r.bottom})
        .toList(growable: false);

    final prevTrim = previous.selectedText.trim();
    final newTrim = newText.trim();
    String mergedText;
    if (prevTrim.isEmpty) {
      mergedText = newTrim;
    } else if (newTrim.isEmpty || prevTrim.contains(newTrim)) {
      mergedText = prevTrim;
    } else if (newTrim.contains(prevTrim)) {
      mergedText = newTrim;
    } else {
      mergedText = '$prevTrim $newTrim';
    }

    return (rectsJson: jsonEncode(encoded), selectedText: mergedText);
  }
}

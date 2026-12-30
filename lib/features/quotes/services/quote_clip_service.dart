import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

/// 100% offline, free PDF high-DPI clip renderer for Quote Card Studio.
/// Crops the union bounding box of a highlight directly from the PDF page so
/// even scanned non-OCR books export as crisp, dignified "paper clip" cards.
class QuoteClipService {
  const QuoteClipService._();

  /// Safely parses normalized `[0..1]` rects stored in `Highlight.rectsJson`.
  static List<Rect> parseNormalizedRects(String? rectsJson) {
    if (rectsJson == null || rectsJson.isEmpty) return const [];
    try {
      final raw = jsonDecode(rectsJson);
      if (raw is! List) return const [];
      final out = <Rect>[];
      for (final item in raw) {
        if (item is Map) {
          final l =
              (item['l'] as num?)?.toDouble() ??
              (item['left'] as num?)?.toDouble();
          final t =
              (item['t'] as num?)?.toDouble() ??
              (item['top'] as num?)?.toDouble();
          final r =
              (item['r'] as num?)?.toDouble() ??
              (item['right'] as num?)?.toDouble();
          final b =
              (item['b'] as num?)?.toDouble() ??
              (item['bottom'] as num?)?.toDouble();
          if (l != null &&
              t != null &&
              r != null &&
              b != null &&
              r > l &&
              b > t) {
            out.add(Rect.fromLTRB(l, t, r, b));
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Pure helper returning the tightly padded union rect in normalized `[0..1]` space.
  /// Keeps vertical padding minimal (`0.004`) so adjacent lines aren't sliced in half.
  static Rect? computeUnionClipRect(
    List<Rect> normRects, {
    double padX = 0.018,
    double padY = 0.004,
  }) {
    if (normRects.isEmpty) return null;
    var left = normRects.first.left;
    var top = normRects.first.top;
    var right = normRects.first.right;
    var bottom = normRects.first.bottom;

    for (final r in normRects.skip(1)) {
      if (r.left < left) left = r.left;
      if (r.top < top) top = r.top;
      if (r.right > right) right = r.right;
      if (r.bottom > bottom) bottom = r.bottom;
    }

    final clampedLeft = (left - padX).clamp(0.0, 1.0);
    final clampedTop = (top - padY).clamp(0.0, 1.0);
    final clampedRight = (right + padX).clamp(0.0, 1.0);
    final clampedBottom = (bottom + padY).clamp(0.0, 1.0);

    if (clampedRight <= clampedLeft || clampedBottom <= clampedTop) {
      return null;
    }
    return Rect.fromLTRB(clampedLeft, clampedTop, clampedRight, clampedBottom);
  }

  /// Maps normalized page rects `[0..1]` into normalized clip-image space `[0..1]`
  /// relative to [unionRect], so highlight overlays and blur masks align pixel-perfectly.
  static List<Rect> mapRectsToClipSpace(List<Rect> normRects, Rect unionRect) {
    if (normRects.isEmpty || unionRect.width <= 0 || unionRect.height <= 0) {
      return const [];
    }
    return normRects
        .map((r) {
          final l = ((r.left - unionRect.left) / unionRect.width).clamp(
            0.0,
            1.0,
          );
          final t = ((r.top - unionRect.top) / unionRect.height).clamp(
            0.0,
            1.0,
          );
          final ri = ((r.right - unionRect.left) / unionRect.width).clamp(
            0.0,
            1.0,
          );
          final b = ((r.bottom - unionRect.top) / unionRect.height).clamp(
            0.0,
            1.0,
          );
          return Rect.fromLTRB(l, t, ri, b);
        })
        .where((r) => r.right > r.left && r.bottom > r.top)
        .toList(growable: false);
  }

  /// Renders the specified PDF page region directly to PNG bytes.
  /// Caps rendered width at [maxOutputWidth] so low-end phones never OOM.
  static Future<Uint8List?> renderQuoteClipPng({
    required String filePath,
    required int pageNumber,
    required List<Rect> normRects,
    int maxOutputWidth = 1400,
    double renderScale = 2.6,
  }) async {
    final union = computeUnionClipRect(normRects);
    if (union == null) return null;
    final file = File(filePath);
    if (!await file.exists()) return null;

    final doc = await PdfDocument.openFile(filePath);
    try {
      if (pageNumber < 1 || pageNumber > doc.pages.length) return null;
      final page = doc.pages[pageNumber - 1];

      // Compute safe high-DPI render dimensions for the full page region crop.
      final rawPageW = page.width * renderScale;
      final scale = rawPageW > 2200 ? (2200 / page.width) : renderScale;
      final fullW = (page.width * scale).round().clamp(320, 2200);
      final fullH = (page.height * scale).round().clamp(320, 3200);

      final cropX = (union.left * fullW).floor().clamp(0, fullW - 1);
      final cropY = (union.top * fullH).floor().clamp(0, fullH - 1);
      final cropW = ((union.width * fullW).ceil()).clamp(1, fullW - cropX);
      final cropH = ((union.height * fullH).ceil()).clamp(1, fullH - cropY);

      final rendered = await page.render(
        x: cropX,
        y: cropY,
        width: cropW,
        height: cropH,
        fullWidth: fullW.toDouble(),
        fullHeight: fullH.toDouble(),
        backgroundColor: 0xFFFFFFFF,
      );
      if (rendered == null) return null;

      try {
        // pdfrx renders BGRA pixels on most platforms; convert cleanly to PNG.
        final rgba = Uint8List.fromList(rendered.pixels);
        final outImage = img.Image.fromBytes(
          width: rendered.width,
          height: rendered.height,
          bytes: rgba.buffer,
          numChannels: 4,
          order: img.ChannelOrder.bgra,
        );

        final finalImage = outImage.width > maxOutputWidth
            ? img.copyResize(outImage, width: maxOutputWidth)
            : outImage;

        return Uint8List.fromList(img.encodePng(finalImage));
      } finally {
        rendered.dispose();
      }
    } catch (_) {
      return null;
    } finally {
      await doc.dispose();
    }
  }
}

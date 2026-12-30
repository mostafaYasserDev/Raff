import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

/// Lightweight in-memory cached dominant/average color extractor for PDF cover
/// thumbnails. Clamps luminance & saturation so blank-white or pure-black PDF
/// pages still become calm, dignified book-spine hues.
class CoverColorExtractor {
  final Map<String, Color> _cache = {};
  final Map<String, Future<Color?>> _inFlight = {};

  Color? getCached(String? coverPath) {
    if (coverPath == null || coverPath.isEmpty) return null;
    return _cache[coverPath];
  }

  Future<Color?> extract(String coverPath) {
    final hit = _cache[coverPath];
    if (hit != null) return Future.value(hit);
    final pending = _inFlight[coverPath];
    if (pending != null) return pending;

    final future = _compute(coverPath).whenComplete(() {
      _inFlight.remove(coverPath);
    });
    _inFlight[coverPath] = future;
    return future;
  }

  Future<Color?> _compute(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final argb = await Isolate.run(() => _averageBalancedArgb(bytes));
      if (argb == null) return null;
      final color = Color(argb);
      _cache[path] = color;
      return color;
    } catch (_) {
      return null;
    }
  }

  static int? _averageBalancedArgb(List<int> bytes) {
    final decoded = img.decodeImage(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    );
    if (decoded == null) return null;

    var rSum = 0.0;
    var gSum = 0.0;
    var bSum = 0.0;
    var weightSum = 0.0;

    final stepX = (decoded.width / 20).ceil().clamp(1, 32);
    final stepY = (decoded.height / 28).ceil().clamp(1, 32);

    for (var y = 0; y < decoded.height; y += stepY) {
      for (var x = 0; x < decoded.width; x += stepX) {
        final px = decoded.getPixel(x, y);
        final r = px.r.toDouble();
        final g = px.g.toDouble();
        final b = px.b.toDouble();
        final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
        final sat = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
        final lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;

        // Downweight pure white scanned margins & pure black ink so we capture
        // the real cover hue!
        var w = 1.0 + sat * 3.5;
        if (lum > 0.88) w *= 0.12;
        if (lum < 0.08) w *= 0.25;

        rSum += r * w;
        gSum += g * w;
        bSum += b * w;
        weightSum += w;
      }
    }
    if (weightSum <= 0) return null;

    final r = (rSum / weightSum).round().clamp(0, 255);
    final g = (gSum / weightSum).round().clamp(0, 255);
    final b = (bSum / weightSum).round().clamp(0, 255);

    // Clamp overly bright/washed hues into calm rich book-cloth tones
    final hsl = HSLColor.fromColor(Color.fromARGB(255, r, g, b));
    final balanced = hsl
        .withSaturation(hsl.saturation.clamp(0.14, 0.44))
        .withLightness(hsl.lightness.clamp(0.22, 0.42))
        .toColor();
    return balanced.toARGB32();
  }

  /// Derives a rich, deepened natural leather tone (burgundy, walnut, navy,
  /// olive, espresso, etc.) from a book's real cover hue while preserving the
  /// cover's color identity and guaranteeing high contrast with gold lettering.
  static Color leatherToneFrom(Color coverHue) {
    final hsl = HSLColor.fromColor(coverHue);
    return hsl
        .withSaturation(hsl.saturation.clamp(0.24, 0.54))
        .withLightness(hsl.lightness.clamp(0.16, 0.27))
        .toColor();
  }

  /// Derives a slightly darker, harmoniously shifted Morocco title-plate color
  /// so the gilt-framed label stands out elegantly against the leather spine.
  static Color titlePlateColorFor(Color leatherBase) {
    final hsl = HSLColor.fromColor(leatherBase);
    // Warm-cool contrast: shift hue mildly toward complementary muted tone,
    // keeping lightness deep so embossed cream/gold text pops clearly.
    final shiftedHue = (hsl.hue + 145) % 360;
    return HSLColor.fromAHSL(
      1.0,
      shiftedHue,
      (hsl.saturation * 0.65).clamp(0.18, 0.36),
      0.16,
    ).toColor();
  }

  void clear() {
    _cache.clear();
  }
}

final coverColorExtractorProvider = Provider<CoverColorExtractor>((ref) {
  final extractor = CoverColorExtractor();
  ref.onDispose(extractor.clear);
  return extractor;
});

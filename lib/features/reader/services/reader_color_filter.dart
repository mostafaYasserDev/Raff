import 'dart:ui';

import 'package:raff/core/theme/reading_mode.dart';

/// Pure helpers for composing reader lighting modes (`light`, `sepia`, `dark`)
/// with user-tuned brightness & contrast on a single GPU ColorFilter pass,
/// plus sleep/eye-rest timer formatting.
class ReaderColorFilter {
  const ReaderColorFilter._();

  static const List<double> _identity = [
    1.0, 0.0, 0.0, 0.0, 0.0, //
    0.0, 1.0, 0.0, 0.0, 0.0, //
    0.0, 0.0, 1.0, 0.0, 0.0, //
    0.0, 0.0, 0.0, 1.0, 0.0, //
  ];

  static const List<double> _sepia = [
    0.96, 0.0, 0.0, 0.0, 0.0, //
    0.0, 0.91, 0.0, 0.0, 0.0, //
    0.0, 0.0, 0.78, 0.0, 0.0, //
    0.0, 0.0, 0.0, 1.0, 0.0, //
  ];

  static const List<double> _dark = [
    -0.88, 0.0, 0.0, 0.0, 234.0, //
    0.0, -0.88, 0.0, 0.0, 230.0, //
    0.0, 0.0, -0.88, 0.0, 223.0, //
    0.0, 0.0, 0.0, 1.0, 0.0, //
  ];

  /// Returns the raw 4×5 color matrix (row-major, 20 entries) for [mode],
  /// [brightness] (`0.40..1.35`, default `1.0`), and [contrast] (`0.65..1.50`,
  /// default `1.0`). Returns `null` when it equals identity.
  static List<double>? composeMatrix({
    required ReadingLightingMode mode,
    double brightness = 1.0,
    double contrast = 1.0,
  }) {
    final b = brightness.clamp(0.40, 1.35);
    final c = contrast.clamp(0.65, 1.50);
    final isDefaultBC = (b - 1.0).abs() < 0.005 && (c - 1.0).abs() < 0.005;

    if (mode == ReadingLightingMode.light && isDefaultBC) {
      return null;
    }

    final base = switch (mode) {
      ReadingLightingMode.light => _identity,
      ReadingLightingMode.sepia => _sepia,
      ReadingLightingMode.dark => _dark,
    };

    if (isDefaultBC) {
      return List<double>.from(base);
    }

    // Apply contrast around mid-gray (128), then scale by brightness.
    final scale = c * b;
    final offset = (128.0 * (1.0 - c)) * b;
    final adjust = <double>[
      scale, 0.0, 0.0, 0.0, offset, //
      0.0, scale, 0.0, 0.0, offset, //
      0.0, 0.0, scale, 0.0, offset, //
      0.0, 0.0, 0.0, 1.0, 0.0, //
    ];

    return _multiply4x5(adjust, base);
  }

  /// Composes a GPU-friendly [ColorFilter.matrix] or `null` for identity.
  static ColorFilter? buildColorFilter({
    required ReadingLightingMode mode,
    double brightness = 1.0,
    double contrast = 1.0,
  }) {
    final matrix = composeMatrix(
      mode: mode,
      brightness: brightness,
      contrast: contrast,
    );
    return matrix == null ? null : ColorFilter.matrix(matrix);
  }

  /// Multiplies two 4×5 affine color matrices (`a * b`).
  static List<double> _multiply4x5(List<double> a, List<double> b) {
    final out = List<double>.filled(20, 0.0);
    for (int row = 0; row < 4; row++) {
      final rOff = row * 5;
      for (int col = 0; col < 4; col++) {
        out[rOff + col] =
            a[rOff + 0] * b[0 + col] +
            a[rOff + 1] * b[5 + col] +
            a[rOff + 2] * b[10 + col] +
            a[rOff + 3] * b[15 + col];
      }
      out[rOff + 4] =
          a[rOff + 0] * b[4] +
          a[rOff + 1] * b[9] +
          a[rOff + 2] * b[14] +
          a[rOff + 3] * b[19] +
          a[rOff + 4];
    }
    return out;
  }

  /// Formats a sleep/eye-rest countdown as `MM:SS` (or `H:MM:SS` if ≥ 1 hour).
  static String formatCountdown(Duration remaining) {
    final totalSec = remaining.inSeconds < 0 ? 0 : remaining.inSeconds;
    final hours = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    final secs = totalSec % 60;
    final mm = mins.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }
}

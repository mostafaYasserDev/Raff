import 'package:flutter/painting.dart';

/// Tunes Flutter's image cache and PDF cover resolution to keep memory low
/// and scrolling smooth on budget / older Android & iOS devices.
class PerformanceConfig {
  const PerformanceConfig._();

  static const int coverTargetWidth = 280;
  static const int coverJpegQuality = 78;

  static void applyMemoryBudgets() {
    // Cap decoded image cache to ~48 MB & 120 images for weak devices
    PaintingBinding.instance.imageCache.maximumSize = 120;
    PaintingBinding.instance.imageCache.maximumSizeBytes = 48 * 1024 * 1024;
  }
}

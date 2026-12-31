import 'dart:ui';

/// Pure tracker for detecting quick double-tap / double-tap-and-drag gestures
/// without conflicting with single-tap bar toggling or PDF scrolling.
class DoubleTapGestureTracker {
  DoubleTapGestureTracker({
    this.maxInterval = const Duration(milliseconds: 320),
    this.maxDistance = 28.0,
  });

  final Duration maxInterval;
  final double maxDistance;

  Offset? _lastTapPos;
  DateTime? _lastTapTime;

  /// Records the completion of a quick first tap.
  void recordFirstTap(Offset position, DateTime timestamp) {
    _lastTapPos = position;
    _lastTapTime = timestamp;
  }

  /// Returns `true` if a new pointer-down at [position] and [timestamp]
  /// qualifies as the second tap of a double-tap gesture.
  /// Automatically clears stored state when matched or expired.
  bool isDoubleTapDown(Offset position, DateTime timestamp) {
    final prevPos = _lastTapPos;
    final prevTime = _lastTapTime;
    if (prevPos == null || prevTime == null) return false;

    final elapsed = timestamp.difference(prevTime);
    if (elapsed.isNegative || elapsed > maxInterval) {
      reset();
      return false;
    }

    final dist = (position - prevPos).distance;
    if (dist <= maxDistance) {
      reset();
      return true;
    }
    return false;
  }

  void reset() {
    _lastTapPos = null;
    _lastTapTime = null;
  }
}

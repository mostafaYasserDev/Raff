import 'dart:io';

import 'package:flutter/services.dart';

/// Handles immersive full-screen system UI hiding and optional Android
/// Do Not Disturb (DND) toggling while reading in Focus Mode.
///
/// Tracks whether *Raff* actually entered focus mode and enabled DND so
/// closing a normal reading session never turns off the user's own system DND.
class FocusModeService {
  const FocusModeService._();

  static const MethodChannel _channel = MethodChannel('com.raff.reader/focus');
  static bool _inFocusMode = false;
  static bool _enabledDndByRaff = false;

  static bool get isInFocusMode => _inFocusMode;

  static Future<void> enterFocusMode({bool enableDnd = false}) async {
    _inFocusMode = true;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {}
    if (enableDnd && Platform.isAndroid) {
      try {
        final granted =
            await _channel.invokeMethod<bool>('hasDndPermission') ?? false;
        if (granted) {
          final changed =
              await _channel.invokeMethod<bool>('setDnd', {'enabled': true}) ??
              false;
          _enabledDndByRaff = changed;
        }
      } catch (_) {}
    }
  }

  static Future<void> exitFocusMode() async {
    if (!_inFocusMode && !_enabledDndByRaff) return;
    _inFocusMode = false;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
    if (_enabledDndByRaff && Platform.isAndroid) {
      _enabledDndByRaff = false;
      try {
        await _channel.invokeMethod<void>('setDnd', {'enabled': false});
      } catch (_) {}
    }
  }

  static Future<bool> hasDndPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasDndPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openDndSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openDndSettings');
    } catch (_) {}
  }
}

import 'dart:io';

import 'package:flutter/services.dart';

/// Handles immersive full-screen system UI hiding and optional Android
/// Do Not Disturb (DND) toggling while reading in Focus Mode.
class FocusModeService {
  const FocusModeService._();

  static const MethodChannel _channel = MethodChannel('com.raff.reader/focus');

  static Future<void> enterFocusMode({bool enableDnd = false}) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (enableDnd && Platform.isAndroid) {
      try {
        final granted =
            await _channel.invokeMethod<bool>('hasDndPermission') ?? false;
        if (granted) {
          await _channel.invokeMethod<void>('setDnd', {'enabled': true});
        }
      } catch (_) {}
    }
  }

  static Future<void> exitFocusMode() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (Platform.isAndroid) {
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

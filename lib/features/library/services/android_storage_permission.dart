import 'dart:io';

import 'package:flutter/services.dart';

/// Native bridge for Android 11+ All Files Access (`MANAGE_EXTERNAL_STORAGE`).
/// Always reports `true` on Linux/iOS/macOS so callers stay platform-clean.
class AndroidStoragePermission {
  const AndroidStoragePermission._();

  static const MethodChannel _channel = MethodChannel(
    'com.raff.reader/storage',
  );

  static Future<bool> hasAllFilesAccess() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('hasAllFilesAccess');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestAllFilesAccess() async {
    if (!Platform.isAndroid) return true;
    try {
      final opened = await _channel.invokeMethod<bool>('requestAllFilesAccess');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> getStorageRoot() async {
    if (!Platform.isAndroid) return '';
    try {
      final root = await _channel.invokeMethod<String>('getStorageRoot');
      if (root != null && root.isNotEmpty) return root;
    } catch (_) {}
    return '/storage/emulated/0';
  }
}

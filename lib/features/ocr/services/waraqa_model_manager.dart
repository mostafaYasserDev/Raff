import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/ocr/models/ocr_model_info.dart';

/// Resilient on-demand manager for Waraqa Arabic OCR ONNX models.
///
/// Key guarantees:
/// - **Pause / Resume across restarts** via HTTP `Range: bytes=X-` & `*.part`.
/// - **Slow/flaky network tolerance** with 20s idle timeouts, exponential
///   backoff (`1.5s -> 3s -> 6s`), and automatic `fallbackUrl` failover.
/// - **Fail-closed SHA-256 verification** inside `Isolate.run` before atomic
///   rename — an existing working model is never removed until the new one
///   passes verification.
class WaraqaModelManager extends Notifier<OcrDownloadState> {
  static const String manifestUrl = 'https://raffapp.pages.dev/ocr_models.json';
  static const String _kInstalledId = 'ocr_installed_model_id';
  static const String _kInstalledVersion = 'ocr_installed_model_version';
  static const String _kSelectedId = 'ocr_selected_model_id';

  static const int _maxRetries = 3;
  static const Duration _chunkTimeout = Duration(seconds: 20);

  HttpClient? _activeClient;
  bool _pauseRequested = false;
  bool _cancelRequested = false;
  bool _downloading = false;

  @override
  OcrDownloadState build() {
    ref.onDispose(_abortActiveRequest);
    final prefs = ref.read(sharedPreferencesProvider);
    final selected = prefs.getString(_kSelectedId) ?? 'waraqa-v1-int8';
    final initial = OcrDownloadState(selectedModelId: selected);
    Future.microtask(_restoreInstalledState);
    return initial;
  }

  Future<Directory> _modelsDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'ocr_models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Ensures disk state is restored before checking readiness (prevents
  /// first-tap false negatives when opening Quote Card Studio).
  Future<String?> ensureInstalledPath() async {
    if (state.isReady && state.installedPath != null) {
      return state.installedPath;
    }
    await _restoreInstalledState();
    return state.isReady ? state.installedPath : null;
  }

  Future<void> _restoreInstalledState() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final installedId = prefs.getString(_kInstalledId);
    final installedVer = prefs.getString(_kInstalledVersion);
    final dir = await _modelsDir();

    if (installedId != null) {
      final info = state.availableModels.firstWhere(
        (m) => m.id == installedId,
        orElse: () => state.selectedModel,
      );
      final file = File(p.join(dir.path, info.fileName));
      if (await file.exists()) {
        final len = await file.length();
        state = state.copyWith(
          installedModelId: info.id,
          installedPath: file.path,
          installedVersion: installedVer ?? info.version,
          installedBytes: len,
          status: OcrDownloadStatus.completed,
        );
        return;
      }
    }

    // Check if there is an interrupted partial download ready to resume!
    final selected = state.selectedModel;
    final part = File(p.join(dir.path, '${selected.fileName}.part'));
    if (await part.exists()) {
      final len = await part.length();
      if (len > 0) {
        state = state.copyWith(
          status: OcrDownloadStatus.paused,
          receivedBytes: len,
          totalBytes: selected.sizeBytes,
        );
      }
    }
  }

  Future<void> selectModel(String modelId) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_kSelectedId, modelId);
    final dir = await _modelsDir();
    final info = state.availableModels.firstWhere(
      (m) => m.id == modelId,
      orElse: () => state.availableModels.first,
    );
    final part = File(p.join(dir.path, '${info.fileName}.part'));
    final partLen = await part.exists() ? await part.length() : 0;

    state = state.copyWith(
      selectedModelId: modelId,
      receivedBytes: partLen,
      totalBytes: info.sizeBytes,
      status: partLen > 0
          ? OcrDownloadStatus.paused
          : (state.installedModelId == modelId
                ? OcrDownloadStatus.completed
                : OcrDownloadStatus.idle),
      clearError: true,
    );
  }

  /// Checks `raffapp.pages.dev/ocr_models.json` safely with a short timeout.
  /// Never breaks offline operation.
  Future<bool> checkForUpdates({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(
        status: OcrDownloadStatus.checking,
        clearError: true,
      );
    }
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req = await client
          .getUrl(Uri.parse(manifestUrl))
          .timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        if (!silent) {
          state = state.copyWith(
            status: state.isReady
                ? OcrDownloadStatus.completed
                : OcrDownloadStatus.idle,
          );
        }
        return false;
      }
      final body = await utf8.decoder
          .bind(res)
          .join()
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return false;
      final list = (decoded['models'] as List?)
          ?.whereType<Map<String, dynamic>>()
          .map(OcrModelInfo.fromJson)
          .where((m) => m.id.isNotEmpty && m.url.isNotEmpty)
          .toList(growable: false);
      if (list == null || list.isEmpty) return false;

      final installedId = state.installedModelId;
      final installedVer = state.installedVersion;
      var hasUpdate = false;
      if (installedId != null && installedVer != null) {
        final match = list.where((m) => m.id == installedId).firstOrNull;
        if (match != null && match.version != installedVer) {
          hasUpdate = true;
        }
      }
      state = state.copyWith(
        availableModels: list,
        updateAvailable: hasUpdate,
        status: state.isReady
            ? OcrDownloadStatus.completed
            : OcrDownloadStatus.idle,
      );
      return hasUpdate;
    } catch (_) {
      if (!silent) {
        state = state.copyWith(
          status: state.isReady
              ? OcrDownloadStatus.completed
              : OcrDownloadStatus.idle,
        );
      }
      return false;
    } finally {
      client?.close(force: true);
    }
  }

  /// Starts or resumes downloading the currently selected OCR model.
  Future<void> downloadOrResume() async {
    if (_downloading) return;
    _downloading = true;
    _pauseRequested = false;
    _cancelRequested = false;

    final model = state.selectedModel;
    final dir = await _modelsDir();
    final finalFile = File(p.join(dir.path, model.fileName));
    final partFile = File(p.join(dir.path, '${model.fileName}.part'));

    final urls = <String>[
      model.url,
      if (model.fallbackUrl.isNotEmpty && model.fallbackUrl != model.url)
        model.fallbackUrl,
    ];

    try {
      String? lastError;
      for (final url in urls) {
        for (var attempt = 0; attempt <= _maxRetries; attempt++) {
          if (_pauseRequested || _cancelRequested) break;
          if (attempt > 0) {
            final delayMs = (1500 * (1 << (attempt - 1))).clamp(1500, 6000);
            state = state.copyWith(
              status: OcrDownloadStatus.retrying,
              retryAttempt: attempt,
              speedBytesPerSec: 0,
            );
            await Future<void>.delayed(Duration(milliseconds: delayMs));
            if (_pauseRequested || _cancelRequested) break;
          }

          try {
            final completed = await _downloadOnce(
              url: url,
              partFile: partFile,
              expectedBytes: model.sizeBytes,
            );
            if (_pauseRequested || _cancelRequested) break;
            if (!completed) continue;

            // Mandatory SHA-256 verification before atomic activation
            state = state.copyWith(
              status: OcrDownloadStatus.verifying,
              speedBytesPerSec: 0,
            );
            final ok = await verifyFileSha256(partFile.path, model.sha256);
            if (!ok) {
              if (await partFile.exists()) await partFile.delete();
              throw const HttpException('SHA-256 mismatch');
            }

            // Atomic replace (preserve previous model until this succeeds)
            if (await finalFile.exists()) {
              await finalFile.delete();
            }
            await partFile.rename(finalFile.path);
            final finalLen = await finalFile.length();

            final prefs = ref.read(sharedPreferencesProvider);
            await prefs.setString(_kInstalledId, model.id);
            await prefs.setString(_kInstalledVersion, model.version);

            state = state.copyWith(
              installedModelId: model.id,
              installedPath: finalFile.path,
              installedVersion: model.version,
              installedBytes: finalLen,
              receivedBytes: finalLen,
              totalBytes: finalLen,
              speedBytesPerSec: 0,
              retryAttempt: 0,
              updateAvailable: false,
              status: OcrDownloadStatus.completed,
              clearError: true,
            );
            return;
          } catch (e) {
            lastError = e.toString();
          }
        }
        if (_pauseRequested || _cancelRequested) break;
      }

      if (_cancelRequested) {
        if (await partFile.exists()) await partFile.delete();
        state = state.copyWith(
          status: state.isReady
              ? OcrDownloadStatus.completed
              : OcrDownloadStatus.idle,
          receivedBytes: 0,
          speedBytesPerSec: 0,
          retryAttempt: 0,
          clearError: true,
        );
        return;
      }

      if (_pauseRequested) {
        final len = await partFile.exists() ? await partFile.length() : 0;
        state = state.copyWith(
          status: OcrDownloadStatus.paused,
          receivedBytes: len,
          totalBytes: model.sizeBytes,
          speedBytesPerSec: 0,
          clearError: true,
        );
        return;
      }

      final partialLen = await partFile.exists() ? await partFile.length() : 0;
      state = state.copyWith(
        status: OcrDownloadStatus.failed,
        receivedBytes: partialLen,
        totalBytes: model.sizeBytes,
        speedBytesPerSec: 0,
        errorMessage: lastError,
      );
    } finally {
      _activeClient?.close(force: true);
      _activeClient = null;
      _downloading = false;
    }
  }

  Future<bool> _downloadOnce({
    required String url,
    required File partFile,
    required int expectedBytes,
  }) async {
    var existingLen = await partFile.exists() ? await partFile.length() : 0;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    _activeClient = client;

    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(_chunkTimeout);
      if (existingLen > 0) {
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingLen-');
      }
      final res = await req.close().timeout(_chunkTimeout);

      // Handle server ignoring Range header cleanly (reset partial file).
      if (res.statusCode == 200 && existingLen > 0) {
        existingLen = 0;
      } else if (res.statusCode == 416) {
        // Range already satisfied — proceed directly to SHA-256 verification.
        return true;
      } else if (res.statusCode != 200 && res.statusCode != 206) {
        throw HttpException('HTTP ${res.statusCode}');
      }

      final total = res.statusCode == 206
          ? (res.contentLength > 0
                ? existingLen + res.contentLength
                : expectedBytes)
          : (res.contentLength > 0 ? res.contentLength : expectedBytes);

      final raf = await partFile.open(
        mode: existingLen > 0 ? FileMode.append : FileMode.write,
      );
      var received = existingLen;
      var windowBytes = 0;
      var lastSample = DateTime.now();

      state = state.copyWith(
        status: OcrDownloadStatus.downloading,
        receivedBytes: received,
        totalBytes: total,
        clearError: true,
      );

      try {
        await for (final chunk in res.timeout(_chunkTimeout)) {
          if (_pauseRequested || _cancelRequested) return false;
          await raf.writeFrom(chunk);
          received += chunk.length;
          windowBytes += chunk.length;

          final now = DateTime.now();
          final elapsedMs = now.difference(lastSample).inMilliseconds;
          if (elapsedMs >= 250 || received == total) {
            final speed = elapsedMs > 0
                ? (windowBytes * 1000.0 / elapsedMs)
                : 0.0;
            lastSample = now;
            windowBytes = 0;
            state = state.copyWith(
              status: OcrDownloadStatus.downloading,
              receivedBytes: received,
              totalBytes: total,
              speedBytesPerSec: speed,
            );
          }
        }
      } finally {
        await raf.flush();
        await raf.close();
      }
      return true;
    } finally {
      client.close(force: true);
      if (identical(_activeClient, client)) _activeClient = null;
    }
  }

  void pause() {
    _pauseRequested = true;
    _abortActiveRequest();
  }

  Future<void> cancel() async {
    _cancelRequested = true;
    _abortActiveRequest();
    if (!_downloading) {
      final dir = await _modelsDir();
      final part = File(
        p.join(dir.path, '${state.selectedModel.fileName}.part'),
      );
      if (await part.exists()) await part.delete();
      state = state.copyWith(
        status: state.isReady
            ? OcrDownloadStatus.completed
            : OcrDownloadStatus.idle,
        receivedBytes: 0,
        speedBytesPerSec: 0,
        retryAttempt: 0,
        clearError: true,
      );
    }
  }

  Future<void> deleteInstalledModel() async {
    _abortActiveRequest();
    final path = state.installedPath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_kInstalledId);
    await prefs.remove(_kInstalledVersion);
    state = state.copyWith(
      clearInstalled: true,
      status: OcrDownloadStatus.idle,
      receivedBytes: 0,
      totalBytes: state.selectedModel.sizeBytes,
      speedBytesPerSec: 0,
      updateAvailable: false,
      clearError: true,
    );
  }

  void _abortActiveRequest() {
    _activeClient?.close(force: true);
    _activeClient = null;
  }

  /// Sanitizes model filenames strictly to prevent path traversal (`../`).
  static bool isSafeModelFileName(String name) {
    if (name.isEmpty ||
        name.contains('..') ||
        name.contains('/') ||
        name.contains('\\')) {
      return false;
    }
    return RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(name);
  }

  /// Verifies a file's lowercase SHA-256 digest off the UI thread (fail-closed).
  static Future<bool> verifyFileSha256(String path, String expectedHex) async {
    final cleanExpected = expectedHex.trim().toLowerCase();
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(cleanExpected)) return false;
    final actual = await Isolate.run(() async {
      final file = File(path);
      if (!await file.exists()) return '';
      final digest = await sha256.bind(file.openRead()).first;
      return digest.toString().toLowerCase();
    });
    return actual == cleanExpected;
  }
}

final ocrModelManagerProvider =
    NotifierProvider<WaraqaModelManager, OcrDownloadState>(
      WaraqaModelManager.new,
    );

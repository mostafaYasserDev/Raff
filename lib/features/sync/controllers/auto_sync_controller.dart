import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/settings/services/raff_backup_service.dart';
import 'package:raff/features/sync/services/raff_cloud_sync_service.dart';

enum AutoSyncStatus { idle, syncing, synced, waitingNetwork, error }

class AutoSyncState {
  const AutoSyncState({
    this.status = AutoSyncStatus.idle,
    this.lastSizeBytes = 0,
    this.lastError,
    this.lastSyncedAtIso,
  });

  final AutoSyncStatus status;
  final int lastSizeBytes;
  final String? lastError;
  final String? lastSyncedAtIso;

  AutoSyncState copyWith({
    AutoSyncStatus? status,
    int? lastSizeBytes,
    String? lastError,
    String? lastSyncedAtIso,
  }) {
    return AutoSyncState(
      status: status ?? this.status,
      lastSizeBytes: lastSizeBytes ?? this.lastSizeBytes,
      lastError: lastError,
      lastSyncedAtIso: lastSyncedAtIso ?? this.lastSyncedAtIso,
    );
  }
}

/// Silent, debounced, zero-knowledge automatic cloud sync controller.
/// - Watches local DB changes (books, bookmarks, highlights, shelves) and settings.
/// - Waits 4 seconds (debounce) and skips upload if payload digest is unchanged.
/// - Pulls & merges newer remote backups once on startup when a syncKey exists.
/// - Retries quietly when offline without annoying error popups.
class AutoSyncController extends Notifier<AutoSyncState> {
  Timer? _debounce;
  Timer? _retryTimer;
  String? _lastUploadedDigest;
  bool _isRunning = false;
  bool _initialPullDone = false;
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  AutoSyncState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _retryTimer?.cancel();
      for (final sub in _subs) {
        sub.cancel();
      }
      _subs.clear();
    });

    final settings = ref.read(settingsProvider);
    final db = ref.read(appDatabaseProvider);

    // Subscribe directly to local Drift table updates for instant auto-sync.
    _subs.add(db.select(db.highlights).watch().listen((_) => _schedulePush()));
    _subs.add(db.select(db.bookmarks).watch().listen((_) => _schedulePush()));
    _subs.add(db.select(db.shelves).watch().listen((_) => _schedulePush()));
    _subs.add(db.select(db.books).watch().listen((_) => _schedulePush()));

    ref.listen<AppSettings>(settingsProvider, (prev, next) {
      if (prev?.syncKey != next.syncKey &&
          next.syncKey != null &&
          next.syncKey!.isNotEmpty) {
        _lastUploadedDigest = null;
        _initialPullDone = false;
        unawaited(pullAndMergeIfAvailable());
        _schedulePush();
        return;
      }
      // Only trigger push for actual user preference/stat changes, not sync metadata!
      if (prev != null &&
          (prev.localeCode != next.localeCode ||
              prev.appThemeMode != next.appThemeMode ||
              prev.accentChoice != next.accentChoice ||
              prev.defaultLightingMode != next.defaultLightingMode ||
              prev.organicHighlightsEnabled != next.organicHighlightsEnabled ||
              prev.paperPageTurnEnabled != next.paperPageTurnEnabled ||
              prev.yearlyGoalBooks != next.yearlyGoalBooks ||
              prev.readingStatsJson != next.readingStatsJson ||
              prev.pinnedBookIds != next.pinnedBookIds ||
              prev.readLaterBookIds != next.readLaterBookIds ||
              prev.enabledFormats != next.enabledFormats)) {
        _schedulePush();
      }
    });

    if (settings.syncKey != null &&
        settings.syncKey!.isNotEmpty &&
        settings.autoCloudSyncEnabled &&
        !_initialPullDone) {
      Future.microtask(() {
        unawaited(pullAndMergeIfAvailable());
      });
    }

    return AutoSyncState(
      lastSizeBytes: settings.lastCloudSyncBytes,
      lastSyncedAtIso: settings.lastCloudSyncIso,
    );
  }

  void _schedulePush({Duration delay = const Duration(seconds: 4)}) {
    final s = ref.read(settingsProvider);
    if (!s.autoCloudSyncEnabled || s.syncKey == null || s.syncKey!.isEmpty) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      unawaited(syncNow(silent: true));
    });
  }

  /// Pulls remote encrypted `.raff` v2 and merges safely without overwriting local data.
  Future<RaffBackupSummary?> pullAndMergeIfAvailable() async {
    final s = ref.read(settingsProvider);
    final key = s.syncKey;
    if (key == null || key.isEmpty || _isRunning) return null;
    _initialPullDone = true;

    _isRunning = true;
    try {
      final res = await RaffCloudSyncService.downloadBlob(
        serverUrl: s.syncServerUrl,
        syncKey: key,
      );
      if (!res.ok || res.bytes == null) {
        if (res.errorCode == 'network_error') {
          state = state.copyWith(status: AutoSyncStatus.waitingNetwork);
        }
        return null;
      }

      final creds = RaffCloudSyncService.deriveCredentials(key);
      final summary = await ref
          .read(raffBackupServiceProvider)
          .importBackup(res.bytes!, passphrase: creds.encryptionPassphrase);

      final updatedAt = res.updatedAt ?? DateTime.now().toIso8601String();
      await ref
          .read(settingsProvider.notifier)
          .recordCloudSyncMeta(
            iso: updatedAt,
            sizeBytes: res.sizeBytes,
            version: res.version,
          );
      state = state.copyWith(
        status: AutoSyncStatus.synced,
        lastSizeBytes: res.sizeBytes,
        lastSyncedAtIso: updatedAt,
      );
      return summary;
    } catch (_) {
      return null;
    } finally {
      _isRunning = false;
    }
  }

  /// Compresses, encrypts (`.raff` v2), and uploads to Cloudflare D1.
  Future<CloudSyncResult?> syncNow({bool silent = false}) async {
    final s = ref.read(settingsProvider);
    final key = s.syncKey;
    if (key == null || key.isEmpty || _isRunning) return null;

    _isRunning = true;
    if (!silent) {
      state = state.copyWith(status: AutoSyncStatus.syncing);
    }
    try {
      final backupSvc = ref.read(raffBackupServiceProvider);
      final payload = await backupSvc.buildCompactPayload();
      final digest = sha256
          .convert(utf8.encode(jsonEncode(payload)))
          .toString();

      if (silent && digest == _lastUploadedDigest) {
        return null; // Nothing changed — save Cloudflare quota!
      }

      state = state.copyWith(status: AutoSyncStatus.syncing);
      final creds = RaffCloudSyncService.deriveCredentials(key);
      final bytes = await RaffBackupService.encodePayloadBytes(
        payload,
        passphrase: creds.encryptionPassphrase,
      );
      final res = await RaffCloudSyncService.uploadBlob(
        serverUrl: s.syncServerUrl,
        syncKey: key,
        encryptedRaffBytes: bytes,
        expectedVersion: s.lastCloudSyncVersion > 0
            ? s.lastCloudSyncVersion
            : null,
      );

      if (res.errorCode == 'conflict') {
        // Optimistic concurrency mismatch: pull & merge remote first, then retry!
        _isRunning = false;
        await pullAndMergeIfAvailable();
        _isRunning = true;
        final latest = ref.read(settingsProvider);
        final mergedPayload = await backupSvc.buildCompactPayload();
        final mergedBytes = await RaffBackupService.encodePayloadBytes(
          mergedPayload,
          passphrase: creds.encryptionPassphrase,
        );
        final retryRes = await RaffCloudSyncService.uploadBlob(
          serverUrl: latest.syncServerUrl,
          syncKey: key,
          encryptedRaffBytes: mergedBytes,
          expectedVersion: latest.lastCloudSyncVersion,
        );
        if (retryRes.ok) {
          _lastUploadedDigest = sha256
              .convert(utf8.encode(jsonEncode(mergedPayload)))
              .toString();
          _retryTimer?.cancel();
          final iso = retryRes.updatedAt ?? DateTime.now().toIso8601String();
          await ref
              .read(settingsProvider.notifier)
              .recordCloudSyncMeta(
                iso: iso,
                sizeBytes: retryRes.sizeBytes,
                version: retryRes.version,
              );
          state = state.copyWith(
            status: AutoSyncStatus.synced,
            lastSizeBytes: retryRes.sizeBytes,
            lastSyncedAtIso: iso,
          );
          return retryRes;
        }
        return retryRes;
      }

      if (res.ok) {
        _lastUploadedDigest = digest;
        _retryTimer?.cancel();
        final iso = res.updatedAt ?? DateTime.now().toIso8601String();
        await ref
            .read(settingsProvider.notifier)
            .recordCloudSyncMeta(
              iso: iso,
              sizeBytes: res.sizeBytes,
              version: res.version,
            );
        state = state.copyWith(
          status: AutoSyncStatus.synced,
          lastSizeBytes: res.sizeBytes,
          lastSyncedAtIso: iso,
        );
      } else if (res.errorCode == 'network_error') {
        state = state.copyWith(
          status: AutoSyncStatus.waitingNetwork,
          lastError: res.errorCode,
        );
        _retryTimer?.cancel();
        _retryTimer = Timer(const Duration(seconds: 30), () {
          unawaited(syncNow(silent: true));
        });
      } else {
        state = state.copyWith(
          status: AutoSyncStatus.error,
          lastError: res.errorCode,
        );
      }
      return res;
    } finally {
      _isRunning = false;
    }
  }
}

final autoSyncControllerProvider =
    NotifierProvider<AutoSyncController, AutoSyncState>(AutoSyncController.new);

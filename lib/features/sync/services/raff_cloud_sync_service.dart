import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class CloudSyncCredentials {
  const CloudSyncCredentials({
    required this.accountId,
    required this.authHash,
    required this.encryptionPassphrase,
  });

  final String accountId;
  final String authHash;
  final String encryptionPassphrase;
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.ok,
    this.bytes,
    this.sizeBytes = 0,
    this.version = 0,
    this.updatedAt,
    this.errorCode,
  });

  final bool ok;
  final Uint8List? bytes;
  final int sizeBytes;
  final int version;
  final String? updatedAt;
  final String? errorCode;
}

/// Zero-Knowledge Cloudflare Worker + D1 sync client for encrypted `.raff` blobs.
/// - Never sends the user's raw Sync Key or encryption passphrase to the server.
/// - Derives separate `accountId`, `authHash`, and `encryptionPassphrase` locally.
/// - Uses Dart's built-in `HttpClient` (zero extra HTTP package bloat).
class RaffCloudSyncService {
  const RaffCloudSyncService._();

  static const String defaultServerUrl =
      'https://raff-sync.moustafa0yasser123.workers.dev';

  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Generates a human-friendly 24-character Sync Key (`XXXX-XXXX-XXXX-XXXX-XXXX-XXXX`)
  /// suitable for displaying as a QR code for instant tablet <-> phone pairing.
  static String generateSyncKey() {
    final rng = Random.secure();
    final chars = List<String>.generate(
      24,
      (_) => _alphabet[rng.nextInt(_alphabet.length)],
    );
    final groups = <String>[];
    for (int i = 0; i < 24; i += 4) {
      groups.add(chars.sublist(i, i + 4).join());
    }
    return groups.join('-');
  }

  static String normalizeSyncKey(String raw) {
    return raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  }

  /// Deterministically derives domain-separated credentials from [syncKey].
  static CloudSyncCredentials deriveCredentials(String syncKey) {
    final normalized = normalizeSyncKey(syncKey);
    final accountDigest = sha256.convert(
      utf8.encode('raff-sync-account-v1:$normalized'),
    );
    final authDigest = sha256.convert(
      utf8.encode('raff-sync-auth-v1:$normalized'),
    );
    final encDigest = sha256.convert(
      utf8.encode('raff-sync-enc-v1:$normalized'),
    );
    return CloudSyncCredentials(
      accountId: accountDigest.toString().substring(0, 48),
      authHash: authDigest.toString(),
      encryptionPassphrase: encDigest.toString(),
    );
  }

  /// Uploads an encrypted `.raff` binary blob to Cloudflare D1 via Worker.
  /// Pass [expectedVersion] for optimistic concurrency (`409 Conflict` if stale).
  static Future<CloudSyncResult> uploadBlob({
    required String serverUrl,
    required String syncKey,
    required Uint8List encryptedRaffBytes,
    int? expectedVersion,
  }) async {
    final creds = deriveCredentials(syncKey);
    final uri = Uri.parse(
      '${serverUrl.replaceAll(RegExp(r'/+$'), '')}/v1/sync',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.putUrl(uri);
      req.headers.set('Content-Type', 'application/octet-stream');
      req.headers.set('X-Raff-Account', creds.accountId);
      req.headers.set('X-Raff-Auth', creds.authHash);
      if (expectedVersion != null) {
        req.headers.set('X-Raff-Expected-Version', '$expectedVersion');
      }
      req.add(encryptedRaffBytes);

      final res = await req.close().timeout(const Duration(seconds: 25));
      final body = await utf8.decoder.bind(res).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(body) as Map<String, dynamic>;
        return CloudSyncResult(
          ok: true,
          sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
          version: (json['version'] as num?)?.toInt() ?? 1,
          updatedAt: json['updatedAt'] as String?,
        );
      }
      if (res.statusCode == 409) {
        final json = jsonDecode(body) as Map<String, dynamic>;
        return CloudSyncResult(
          ok: false,
          version: (json['currentVersion'] as num?)?.toInt() ?? 0,
          errorCode: 'conflict',
        );
      }
      return CloudSyncResult(ok: false, errorCode: 'http_${res.statusCode}');
    } catch (_) {
      return const CloudSyncResult(ok: false, errorCode: 'network_error');
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads the latest encrypted `.raff` binary blob from Cloudflare D1.
  static Future<CloudSyncResult> downloadBlob({
    required String serverUrl,
    required String syncKey,
  }) async {
    final creds = deriveCredentials(syncKey);
    final uri = Uri.parse(
      '${serverUrl.replaceAll(RegExp(r'/+$'), '')}/v1/sync',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(uri);
      req.headers.set('X-Raff-Account', creds.accountId);
      req.headers.set('X-Raff-Auth', creds.authHash);

      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode == 404) {
        return const CloudSyncResult(ok: false, errorCode: 'not_found');
      }
      if (res.statusCode == 401) {
        return const CloudSyncResult(ok: false, errorCode: 'unauthorized');
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return CloudSyncResult(ok: false, errorCode: 'http_${res.statusCode}');
      }
      final chunks = <int>[];
      await for (final c in res) {
        chunks.addAll(c);
      }
      final data = Uint8List.fromList(chunks);
      return CloudSyncResult(
        ok: true,
        bytes: data,
        sizeBytes: data.length,
        version: int.tryParse(res.headers.value('x-raff-version') ?? '') ?? 1,
        updatedAt: res.headers.value('x-raff-updated-at'),
      );
    } catch (_) {
      return const CloudSyncResult(ok: false, errorCode: 'network_error');
    } finally {
      client.close(force: true);
    }
  }

  /// Permanently deletes the user's encrypted `.raff` blob from Cloudflare D1.
  static Future<CloudSyncResult> deleteBlob({
    required String serverUrl,
    required String syncKey,
  }) async {
    final creds = deriveCredentials(syncKey);
    final uri = Uri.parse(
      '${serverUrl.replaceAll(RegExp(r'/+$'), '')}/v1/sync',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.deleteUrl(uri);
      req.headers.set('X-Raff-Account', creds.accountId);
      req.headers.set('X-Raff-Auth', creds.authHash);

      final res = await req.close().timeout(const Duration(seconds: 20));
      await res.drain<void>();
      return CloudSyncResult(
        ok: res.statusCode >= 200 && res.statusCode < 300,
        errorCode: res.statusCode >= 200 && res.statusCode < 300
            ? null
            : 'http_${res.statusCode}',
      );
    } catch (_) {
      return const CloudSyncResult(ok: false, errorCode: 'network_error');
    } finally {
      client.close(force: true);
    }
  }
}

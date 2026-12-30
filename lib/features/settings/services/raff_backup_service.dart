import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';

enum RaffBackupErrorCode {
  invalidFormat,
  passphraseRequired,
  authenticationFailed,
  corruptPayload,
}

class RaffBackupException implements Exception {
  const RaffBackupException(this.code, [this.detail]);
  final RaffBackupErrorCode code;
  final String? detail;

  @override
  String toString() =>
      'RaffBackupException(${code.name}${detail == null ? '' : ': $detail'})';
}

class RaffBackupSummary {
  const RaffBackupSummary({
    required this.shelvesRestored,
    required this.booksMatched,
    required this.bookmarksRestored,
    required this.highlightsRestored,
    required this.passphraseProtected,
  });

  final int shelvesRestored;
  final int booksMatched;
  final int bookmarksRestored;
  final int highlightsRestored;
  final bool passphraseProtected;
}

class RaffBackupMetadata {
  const RaffBackupMetadata({
    required this.version,
    required this.passphraseProtected,
  });
  final int version;
  final bool passphraseProtected;
}

/// Encrypted, tamper-evident binary backup engine for Raff (`.raff` v1).
///
/// Format layout (outer header authenticated via Poly1305 AAD):
///   [0..3]   Magic bytes: "RAFF" (0x52 0x41 0x46 0x46)
///   [4]      Format version: 0x01
///   [5]      Flags: bit 0 (0x01) = user passphrase protected
///   [6..9]   Argon2id memoryKiB (uint32 LE)
///   [10]     Argon2id iterations (uint8)
///   [11]     Argon2id parallelism (uint8)
///   [12..27] Random salt (16 bytes)
///   [28..51] Random nonce (24 bytes for XChaCha20-Poly1305)
///   [52..]   XChaCha20-Poly1305 ciphertext + 16-byte MAC tag
///
/// Follows OWASP 2025-2026 (Argon2id), age-encryption/C2SP (single modern
/// AEAD suite, fail-closed verification), and KeePass KDBX4 (explicit
/// versioned header with authenticated parameters).
class RaffBackupService {
  RaffBackupService({
    required this.db,
    required this.readSettings,
    required this.applySettings,
  });

  final AppDatabase db;
  final AppSettings Function() readSettings;
  final Future<void> Function(AppSettings next) applySettings;

  static const List<int> _magic = [0x52, 0x41, 0x46, 0x46]; // "RAFF"
  static const int _version = 1;
  static const int _flagPassphrase = 0x01;
  static const int _saltLen = 16;
  static const int _nonceLen = 24;
  static const int _macLen = 16;
  static const int _headerLen =
      4 + 1 + 1 + 4 + 1 + 1 + _saltLen + _nonceLen; // 52

  // OWASP minimum baseline for Argon2id
  static const int defaultMemoryKiB = 19456; // 19 MiB
  static const int defaultIterations = 2;
  static const int defaultParallelism = 1;

  // Quick-mode secret used solely to make un-passphrased `.raff` files
  // non-plaintext binary containers protected against casual inspection and
  // accidental tampering. True confidentiality always uses a user passphrase.
  static const String _quickFormatKey =
      'raff.v1.local-archive-integrity-key::d8b2f4e1-7a9c-4e65-91f0';

  static final Xchacha20 _cipher = Xchacha20.poly1305Aead();

  /// Quickly inspects the header without attempting decryption.
  static RaffBackupMetadata inspectHeader(Uint8List bytes) {
    if (bytes.length < _headerLen + _macLen) {
      throw const RaffBackupException(
        RaffBackupErrorCode.invalidFormat,
        'File too short',
      );
    }
    for (var i = 0; i < 4; i++) {
      if (bytes[i] != _magic[i]) {
        throw const RaffBackupException(
          RaffBackupErrorCode.invalidFormat,
          'Bad magic header',
        );
      }
    }
    final version = bytes[4];
    if (version != _version) {
      throw RaffBackupException(
        RaffBackupErrorCode.invalidFormat,
        'Unsupported version $version',
      );
    }
    final flags = bytes[5];
    return RaffBackupMetadata(
      version: version,
      passphraseProtected: (flags & _flagPassphrase) != 0,
    );
  }

  /// Encrypts a JSON-serializable map into a `.raff` v1 binary archive.
  static Future<Uint8List> encodePayloadBytes(
    Map<String, dynamic> payload, {
    String? passphrase,
    int memoryKiB = defaultMemoryKiB,
    int iterations = defaultIterations,
    int parallelism = defaultParallelism,
  }) async {
    final trimmedPass = passphrase?.trim() ?? '';
    final hasPassphrase = trimmedPass.isNotEmpty;
    final secretInput = hasPassphrase ? trimmedPass : _quickFormatKey;

    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLen, (_) => rng.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(_nonceLen, (_) => rng.nextInt(256)),
    );

    final header = ByteData(_headerLen);
    for (var i = 0; i < 4; i++) {
      header.setUint8(i, _magic[i]);
    }
    header.setUint8(4, _version);
    header.setUint8(5, hasPassphrase ? _flagPassphrase : 0);
    header.setUint32(6, memoryKiB, Endian.little);
    header.setUint8(10, iterations);
    header.setUint8(11, parallelism);
    final headerBytes = header.buffer.asUint8List();
    headerBytes.setRange(12, 12 + _saltLen, salt);
    headerBytes.setRange(12 + _saltLen, _headerLen, nonce);

    final kdf = Argon2id(
      memory: memoryKiB,
      parallelism: parallelism,
      iterations: iterations,
      hashLength: 32,
    );
    final secretKey = await kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(secretInput)),
      nonce: salt,
    );

    final compressed = zlib.encode(utf8.encode(jsonEncode(payload)));
    final secretBox = await _cipher.encrypt(
      compressed,
      secretKey: secretKey,
      nonce: nonce,
      aad: headerBytes,
    );

    final out = BytesBuilder(copy: false)
      ..add(headerBytes)
      ..add(secretBox.cipherText)
      ..add(secretBox.mac.bytes);
    return out.toBytes();
  }

  /// Verifies header + Poly1305 tag (fail-closed) and returns decoded payload.
  static Future<Map<String, dynamic>> decodePayloadBytes(
    Uint8List bytes, {
    String? passphrase,
  }) async {
    final meta = inspectHeader(bytes);
    final trimmedPass = passphrase?.trim() ?? '';
    if (meta.passphraseProtected && trimmedPass.isEmpty) {
      throw const RaffBackupException(RaffBackupErrorCode.passphraseRequired);
    }

    final headerBytes = Uint8List.sublistView(bytes, 0, _headerLen);
    final headerView = ByteData.sublistView(headerBytes);
    final memoryKiB = headerView.getUint32(6, Endian.little);
    final iterations = headerView.getUint8(10);
    final parallelism = headerView.getUint8(11);
    final salt = Uint8List.sublistView(headerBytes, 12, 12 + _saltLen);
    final nonce = Uint8List.sublistView(headerBytes, 12 + _saltLen, _headerLen);

    // Guard against absurd KDF parameters inside crafted headers
    if (memoryKiB < 1024 ||
        memoryKiB > 262144 ||
        iterations < 1 ||
        iterations > 16 ||
        parallelism < 1 ||
        parallelism > 8) {
      throw const RaffBackupException(
        RaffBackupErrorCode.invalidFormat,
        'Invalid KDF parameters',
      );
    }

    final bodyStart = _headerLen;
    final macStart = bytes.length - _macLen;
    final cipherText = Uint8List.sublistView(bytes, bodyStart, macStart);
    final macBytes = Uint8List.sublistView(bytes, macStart, bytes.length);

    final kdf = Argon2id(
      memory: memoryKiB,
      parallelism: parallelism,
      iterations: iterations,
      hashLength: 32,
    );
    final secretKey = await kdf.deriveKey(
      secretKey: SecretKey(
        utf8.encode(meta.passphraseProtected ? trimmedPass : _quickFormatKey),
      ),
      nonce: salt,
    );

    final List<int> compressed;
    try {
      compressed = await _cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: secretKey,
        aad: headerBytes,
      );
    } on SecretBoxAuthenticationError {
      throw const RaffBackupException(RaffBackupErrorCode.authenticationFailed);
    } catch (e) {
      throw RaffBackupException(
        RaffBackupErrorCode.authenticationFailed,
        e.toString(),
      );
    }

    try {
      final jsonStr = utf8.decode(zlib.decode(compressed));
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map<String, dynamic>) {
        throw const RaffBackupException(RaffBackupErrorCode.corruptPayload);
      }
      return decoded;
    } catch (e) {
      if (e is RaffBackupException) rethrow;
      throw RaffBackupException(
        RaffBackupErrorCode.corruptPayload,
        e.toString(),
      );
    }
  }

  /// Builds a full encrypted `.raff` backup of settings, shelves, book
  /// reading metadata, bookmarks, and highlights.
  Future<Uint8List> exportBackup({String? passphrase}) async {
    final settings = readSettings();
    final shelves = await db.select(db.shelves).get();
    final books = await db.select(db.books).get();
    final bookmarks = await db.select(db.bookmarks).get();
    final highlights = await db.select(db.highlights).get();

    final shelfNameById = {for (final s in shelves) s.id: s.name};
    final hashByBookId = {for (final b in books) b.id: b.contentHash};

    final payload = <String, dynamic>{
      'schema': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'settings': {
        'localeCode': settings.localeCode,
        'appThemeMode': settings.appThemeMode.storageKey,
        'accentChoice': settings.accentChoice.storageKey,
        'defaultLightingMode': settings.defaultLightingMode.name,
        'defaultScrollMode': settings.defaultScrollMode.name,
        'defaultReadingDirection': settings.defaultReadingDirection.name,
        'keepScreenAwake': settings.keepScreenAwake,
        'importMode': settings.importMode.name,
        'organicHighlightsEnabled': settings.organicHighlightsEnabled,
        'showTopProgressStrip': settings.showTopProgressStrip,
        'filterMinSizeEnabled': settings.filterMinSizeEnabled,
        'filterMinSizeMb': settings.filterMinSizeMb,
        'filterMinPagesEnabled': settings.filterMinPagesEnabled,
        'filterMinPages': settings.filterMinPages,
        'lastHighlightColorHex': settings.lastHighlightColorHex,
        'showBookCovers': settings.showBookCovers,
        'libraryViewMode': settings.libraryViewMode.name,
        'librarySortOrder': settings.librarySortOrder.name,
        'spineStyle': settings.spineStyle.name,
      },
      'customBookOrderHashes': settings.customBookOrder
          .map((id) => hashByBookId[id])
          .whereType<String>()
          .toList(growable: false),
      'pinnedBookHashes': settings.pinnedBookIds
          .map((id) => hashByBookId[id])
          .whereType<String>()
          .toList(growable: false),
      'readLaterBookHashes': settings.readLaterBookIds
          .map((id) => hashByBookId[id])
          .whereType<String>()
          .toList(growable: false),
      'shelves': shelves
          .map((s) => {'name': s.name, 'sortOrder': s.sortOrder})
          .toList(growable: false),
      'books': books
          .map(
            (b) => {
              'contentHash': b.contentHash,
              'lastPage': b.lastPage,
              'maxReachedPage': b.maxReachedPage,
              'marginCropPercent': b.marginCropPercent,
              'lastZoom': b.lastZoom,
              'readingDirection': b.readingDirection,
              'scrollMode': b.scrollMode,
              'isFavorite': b.isFavorite,
              'shelfName': b.shelfId == null ? null : shelfNameById[b.shelfId],
            },
          )
          .toList(growable: false),
      'bookmarks': bookmarks
          .where((bm) => hashByBookId.containsKey(bm.bookId))
          .map(
            (bm) => {
              'contentHash': hashByBookId[bm.bookId],
              'pageNumber': bm.pageNumber,
              'note': bm.note,
            },
          )
          .toList(growable: false),
      'highlights': highlights
          .where((h) => hashByBookId.containsKey(h.bookId))
          .map(
            (h) => {
              'contentHash': hashByBookId[h.bookId],
              'pageNumber': h.pageNumber,
              'selectedText': h.selectedText,
              'colorHex': h.colorHex,
              'note': h.note,
              'highlightType': h.highlightType,
              'rectsJson': h.rectsJson,
              'strokesJson': h.strokesJson,
              'isOrganic': h.isOrganic,
            },
          )
          .toList(growable: false),
    };

    return encodePayloadBytes(payload, passphrase: passphrase);
  }

  /// Verifies and safely merges a `.raff` archive into the local database
  /// inside a single transaction (no deletions, matched by `contentHash`).
  Future<RaffBackupSummary> importBackup(
    Uint8List bytes, {
    String? passphrase,
  }) async {
    final meta = inspectHeader(bytes);
    final payload = await decodePayloadBytes(bytes, passphrase: passphrase);

    var shelvesRestored = 0;
    var booksMatched = 0;
    var bookmarksRestored = 0;
    var highlightsRestored = 0;
    final idByHash = <String, int>{};

    await db.transaction(() async {
      // 1. Shelves (dedupe by exact name)
      final existingShelves = await db.select(db.shelves).get();
      final shelfIdByName = <String, int>{
        for (final s in existingShelves) s.name: s.id,
      };
      final rawShelves = (payload['shelves'] as List?) ?? const [];
      for (final item in rawShelves) {
        if (item is! Map) continue;
        final name = (item['name'] as String?)?.trim() ?? '';
        if (name.isEmpty || shelfIdByName.containsKey(name)) continue;
        final sortOrder = (item['sortOrder'] as num?)?.toInt() ?? 0;
        final newId = await db
            .into(db.shelves)
            .insert(
              ShelvesCompanion.insert(
                name: name,
                sortOrder: drift.Value(sortOrder),
              ),
            );
        shelfIdByName[name] = newId;
        shelvesRestored++;
      }

      // 2. Books reading metadata (matched by contentHash)
      final existingBooks = await db.select(db.books).get();
      final bookByHash = <String, Book>{
        for (final b in existingBooks) b.contentHash: b,
      };
      for (final b in existingBooks) {
        idByHash[b.contentHash] = b.id;
      }

      final rawBooks = (payload['books'] as List?) ?? const [];
      for (final item in rawBooks) {
        if (item is! Map) continue;
        final hash = item['contentHash'] as String?;
        if (hash == null) continue;
        final existing = bookByHash[hash];
        if (existing == null) continue;

        final shelfName = item['shelfName'] as String?;
        final targetShelfId = shelfName == null
            ? existing.shelfId
            : (shelfIdByName[shelfName] ?? existing.shelfId);
        final lastPage =
            (item['lastPage'] as num?)?.toInt() ?? existing.lastPage;
        final maxReached =
            (item['maxReachedPage'] as num?)?.toInt() ??
            existing.maxReachedPage;
        final marginCrop =
            (item['marginCropPercent'] as num?)?.toDouble() ??
            existing.marginCropPercent;
        final zoom =
            (item['lastZoom'] as num?)?.toDouble() ?? existing.lastZoom;
        final isFav = (item['isFavorite'] as bool?) ?? existing.isFavorite;

        await (db.update(
          db.books,
        )..where((t) => t.id.equals(existing.id))).write(
          BooksCompanion(
            lastPage: drift.Value(lastPage),
            maxReachedPage: drift.Value(
              max(maxReached, existing.maxReachedPage),
            ),
            marginCropPercent: drift.Value(marginCrop),
            lastZoom: drift.Value(zoom),
            isFavorite: drift.Value(isFav || existing.isFavorite),
            shelfId: drift.Value(targetShelfId),
          ),
        );
        booksMatched++;
      }

      // 3. Bookmarks (deduped by bookId + pageNumber)
      final existingBookmarks = await db.select(db.bookmarks).get();
      final bmKeys = {
        for (final bm in existingBookmarks) '${bm.bookId}:${bm.pageNumber}',
      };
      final rawBookmarks = (payload['bookmarks'] as List?) ?? const [];
      for (final item in rawBookmarks) {
        if (item is! Map) continue;
        final hash = item['contentHash'] as String?;
        final bookId = hash == null ? null : idByHash[hash];
        final page = (item['pageNumber'] as num?)?.toInt();
        if (bookId == null || page == null) continue;
        final key = '$bookId:$page';
        if (bmKeys.contains(key)) continue;
        await db
            .into(db.bookmarks)
            .insert(
              BookmarksCompanion.insert(
                bookId: bookId,
                pageNumber: page,
                note: drift.Value(item['note'] as String?),
              ),
            );
        bmKeys.add(key);
        bookmarksRestored++;
      }

      // 4. Highlights (deduped by bookId + page + text + type + color)
      final existingHighlights = await db.select(db.highlights).get();
      final hlKeys = {
        for (final h in existingHighlights)
          '${h.bookId}:${h.pageNumber}:${h.highlightType}:${h.colorHex}:${h.selectedText}',
      };
      final rawHighlights = (payload['highlights'] as List?) ?? const [];
      for (final item in rawHighlights) {
        if (item is! Map) continue;
        final hash = item['contentHash'] as String?;
        final bookId = hash == null ? null : idByHash[hash];
        final page = (item['pageNumber'] as num?)?.toInt();
        final text = (item['selectedText'] as String?) ?? '';
        final colorHex = (item['colorHex'] as String?) ?? '#F2D06B';
        final type = (item['highlightType'] as String?) ?? 'text';
        if (bookId == null || page == null) continue;
        final key = '$bookId:$page:$type:$colorHex:$text';
        if (hlKeys.contains(key)) continue;
        await db
            .into(db.highlights)
            .insert(
              HighlightsCompanion.insert(
                bookId: bookId,
                pageNumber: page,
                selectedText: text,
                colorHex: drift.Value(colorHex),
                note: drift.Value(item['note'] as String?),
                highlightType: drift.Value(type),
                rectsJson: drift.Value(item['rectsJson'] as String?),
                strokesJson: drift.Value(item['strokesJson'] as String?),
                isOrganic: drift.Value((item['isOrganic'] as bool?) ?? false),
              ),
            );
        hlKeys.add(key);
        highlightsRestored++;
      }
    });

    // 5. Restore settings + custom order / pins (only after DB commit succeeds)
    final rawSettings = payload['settings'];
    if (rawSettings is Map<String, dynamic>) {
      final current = readSettings();
      final restoredOrder =
          ((payload['customBookOrderHashes'] as List?) ?? const [])
              .whereType<String>()
              .map((h) => idByHash[h])
              .whereType<int>()
              .toList(growable: false);
      final restoredPins = ((payload['pinnedBookHashes'] as List?) ?? const [])
          .whereType<String>()
          .map((h) => idByHash[h])
          .whereType<int>()
          .toSet();
      final restoredReadLater =
          ((payload['readLaterBookHashes'] as List?) ?? const [])
              .whereType<String>()
              .map((h) => idByHash[h])
              .whereType<int>()
              .toSet();

      final next = current.copyWith(
        localeCode:
            (rawSettings['localeCode'] as String?) ?? current.localeCode,
        appThemeMode: rawSettings['appThemeMode'] != null
            ? AppThemeMode.fromKey(rawSettings['appThemeMode'] as String?)
            : current.appThemeMode,
        accentChoice: rawSettings['accentChoice'] != null
            ? AppAccentChoice.fromKey(rawSettings['accentChoice'] as String?)
            : current.accentChoice,
        defaultLightingMode: rawSettings['defaultLightingMode'] != null
            ? ReadingLightingMode.fromKey(
                rawSettings['defaultLightingMode'] as String?,
              )
            : current.defaultLightingMode,
        defaultScrollMode: rawSettings['defaultScrollMode'] != null
            ? BookScrollMode.fromKey(
                rawSettings['defaultScrollMode'] as String?,
              )
            : current.defaultScrollMode,
        defaultReadingDirection: rawSettings['defaultReadingDirection'] != null
            ? BookReadingDirection.fromKey(
                rawSettings['defaultReadingDirection'] as String?,
              )
            : current.defaultReadingDirection,
        keepScreenAwake:
            (rawSettings['keepScreenAwake'] as bool?) ??
            current.keepScreenAwake,
        organicHighlightsEnabled:
            (rawSettings['organicHighlightsEnabled'] as bool?) ??
            current.organicHighlightsEnabled,
        showTopProgressStrip:
            (rawSettings['showTopProgressStrip'] as bool?) ??
            current.showTopProgressStrip,
        filterMinSizeEnabled:
            (rawSettings['filterMinSizeEnabled'] as bool?) ??
            current.filterMinSizeEnabled,
        filterMinSizeMb:
            (rawSettings['filterMinSizeMb'] as num?)?.toDouble() ??
            current.filterMinSizeMb,
        filterMinPagesEnabled:
            (rawSettings['filterMinPagesEnabled'] as bool?) ??
            current.filterMinPagesEnabled,
        filterMinPages:
            (rawSettings['filterMinPages'] as num?)?.toInt() ??
            current.filterMinPages,
        lastHighlightColorHex:
            (rawSettings['lastHighlightColorHex'] as String?) ??
            current.lastHighlightColorHex,
        showBookCovers:
            (rawSettings['showBookCovers'] as bool?) ?? current.showBookCovers,
        libraryViewMode: rawSettings['libraryViewMode'] != null
            ? LibraryViewMode.fromKey(rawSettings['libraryViewMode'] as String?)
            : current.libraryViewMode,
        librarySortOrder: rawSettings['librarySortOrder'] != null
            ? LibrarySortOrder.fromKey(
                rawSettings['librarySortOrder'] as String?,
              )
            : current.librarySortOrder,
        spineStyle: rawSettings['spineStyle'] != null
            ? SpineStyle.fromKey(rawSettings['spineStyle'] as String?)
            : current.spineStyle,
        customBookOrder: restoredOrder.isNotEmpty
            ? List.unmodifiable(restoredOrder)
            : current.customBookOrder,
        pinnedBookIds: restoredPins.isNotEmpty
            ? Set.unmodifiable(restoredPins)
            : current.pinnedBookIds,
        readLaterBookIds: restoredReadLater.isNotEmpty
            ? Set.unmodifiable(restoredReadLater)
            : current.readLaterBookIds,
      );
      await applySettings(next);
    }

    return RaffBackupSummary(
      shelvesRestored: shelvesRestored,
      booksMatched: booksMatched,
      bookmarksRestored: bookmarksRestored,
      highlightsRestored: highlightsRestored,
      passphraseProtected: meta.passphraseProtected,
    );
  }
}

final raffBackupServiceProvider = Provider<RaffBackupService>((ref) {
  return RaffBackupService(
    db: ref.watch(appDatabaseProvider),
    readSettings: () => ref.read(settingsProvider),
    applySettings: (next) =>
        ref.read(settingsProvider.notifier).applyRestoredSettings(next),
  );
});

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/android_storage_permission.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';

class ImportBatchResult {
  const ImportBatchResult({
    required this.added,
    required this.skippedByFilter,
    this.failed = 0,
    this.cancelled = false,
  });

  final int added;
  final int skippedByFilter;
  final int failed;
  final bool cancelled;
}

class ImportProgress {
  const ImportProgress({
    required this.current,
    required this.total,
    required this.added,
    required this.skipped,
  });

  final int current;
  final int total;
  final int added;
  final int skipped;

  double get ratio => total <= 0 ? 0 : (current / total).clamp(0.0, 1.0);
}

class PdfImportService {
  PdfImportService({
    required this.repository,
    required this.coverGenerator,
    required this.settingsRef,
  });

  final LibraryRepository repository;
  final CoverGeneratorService coverGenerator;
  final Ref settingsRef;

  bool _cancelRequested = false;
  bool _isImporting = false;

  bool get isImporting => _isImporting;

  void cancelScan() {
    _cancelRequested = true;
  }

  Future<ImportBatchResult> pickAndImportFiles({
    int? shelfId,
    void Function(ImportProgress progress)? onProgress,
    VoidCallback? onImportStarted,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (files.isEmpty) {
      return const ImportBatchResult(added: 0, skippedByFilter: 0);
    }

    final paths = files
        .map((f) => f.path)
        .whereType<String>()
        .where((path) => path.toLowerCase().endsWith('.pdf'))
        .toList();
    if (paths.isEmpty) {
      return const ImportBatchResult(added: 0, skippedByFilter: 0);
    }
    onImportStarted?.call();
    return importPaths(
      paths,
      shelfId: shelfId,
      applyFilters: false,
      onProgress: onProgress,
    );
  }

  /// Pure helper skipping noisy system/media directories during full-device scans.
  static bool isExcludedScanDir(String dirPath) {
    final normalized = dirPath.replaceAll('\\', '/');
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return false;
    final last = segments.last;
    if (last.startsWith('.')) return true;

    const topExcluded = {
      'dcim',
      'pictures',
      'movies',
      'music',
      'ringtones',
      'notifications',
      'alarms',
      'podcasts',
      'recordings',
    };
    if (topExcluded.contains(last.toLowerCase())) return true;

    for (var i = 0; i < segments.length - 1; i++) {
      if (segments[i].toLowerCase() == 'android' &&
          (segments[i + 1].toLowerCase() == 'data' ||
              segments[i + 1].toLowerCase() == 'obb')) {
        return true;
      }
    }
    return false;
  }

  /// Safely moves a book's physical PDF into [destinationFolder] and updates
  /// its `filePath` inside SQLite so progress, bookmarks, and highlights remain
  /// completely intact.
  Future<String?> moveBookToFolder(Book book, String destinationFolder) async {
    final src = File(book.filePath);
    if (!await src.exists()) return null;
    final destDir = Directory(destinationFolder);
    if (!await destDir.exists()) {
      await destDir.create(recursive: true);
    }
    final fileName = p.basename(book.filePath);
    final destPath = p.join(destinationFolder, fileName);
    if (p.equals(p.normalize(book.filePath), p.normalize(destPath))) {
      return book.filePath;
    }
    if (await File(destPath).exists()) {
      throw FileSystemException('File already exists', destPath);
    }
    try {
      await src.rename(destPath);
    } on FileSystemException {
      // Fallback across different mount points/filesystems
      await src.copy(destPath);
      await src.delete();
    }
    await repository.updateBookFilePath(book.id, destPath);
    return destPath;
  }

  Future<String?> pickDedicatedFolder() async {
    if (Platform.isAndroid) {
      final hasPerm = await AndroidStoragePermission.hasAllFilesAccess();
      if (!hasPerm) {
        await AndroidStoragePermission.requestAllFilesAccess();
        return null;
      }
    }
    final path = await FilePicker.getDirectoryPath();
    if (path == null || path.isEmpty) return null;
    await settingsRef.read(settingsProvider.notifier).setDedicatedFolder(path);
    await settingsRef
        .read(settingsProvider.notifier)
        .setSourceMode(LibrarySourceMode.singleFolder);
    return path;
  }

  Future<ImportBatchResult> scanDirectory(
    String folderPath, {
    int maxDepth = 4,
    void Function(ImportProgress progress)? onProgress,
  }) async {
    final dir = Directory(folderPath);
    if (!dir.existsSync()) {
      return const ImportBatchResult(added: 0, skippedByFilter: 0);
    }
    _cancelRequested = false;
    final found = <String>[];
    await _collectPdfs(dir, found, maxDepth: maxDepth, currentDepth: 0);
    if (_cancelRequested) {
      return const ImportBatchResult(
        added: 0,
        skippedByFilter: 0,
        cancelled: true,
      );
    }
    return importPaths(found, applyFilters: true, onProgress: onProgress);
  }

  Future<ImportBatchResult> scanDeviceStorage({
    void Function(ImportProgress progress)? onProgress,
  }) async {
    final candidates = <String>[];
    if (Platform.isAndroid) {
      final hasPerm = await AndroidStoragePermission.hasAllFilesAccess();
      if (!hasPerm) {
        await AndroidStoragePermission.requestAllFilesAccess();
        return const ImportBatchResult(
          added: 0,
          skippedByFilter: 0,
          cancelled: true,
        );
      }
      final root = await AndroidStoragePermission.getStorageRoot();
      candidates.add(root);
    } else if (Platform.isLinux || Platform.isMacOS) {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        candidates.addAll([
          p.join(home, 'Documents'),
          p.join(home, 'Downloads'),
          p.join(home, 'Desktop'),
          p.join(home, 'Books'),
        ]);
      }
    }

    _cancelRequested = false;
    final found = <String>{};
    for (final folder in candidates) {
      if (_cancelRequested) {
        return const ImportBatchResult(
          added: 0,
          skippedByFilter: 0,
          cancelled: true,
        );
      }
      final dir = Directory(folder);
      if (!dir.existsSync()) continue;
      final list = <String>[];
      await _collectPdfs(
        dir,
        list,
        maxDepth: Platform.isAndroid ? 5 : 3,
        currentDepth: 0,
      );
      found.addAll(list);
    }
    return importPaths(
      found.toList(),
      applyFilters: true,
      onProgress: onProgress,
    );
  }

  Future<void> _collectPdfs(
    Directory dir,
    List<String> output, {
    required int maxDepth,
    required int currentDepth,
  }) async {
    if (currentDepth > maxDepth || _cancelRequested) return;
    if (currentDepth > 0 && isExcludedScanDir(dir.path)) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (_cancelRequested) return;
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is File && name.toLowerCase().endsWith('.pdf')) {
          output.add(entity.path);
        } else if (entity is Directory && !isExcludedScanDir(entity.path)) {
          await _collectPdfs(
            entity,
            output,
            maxDepth: maxDepth,
            currentDepth: currentDepth + 1,
          );
        }
      }
    } catch (_) {
      // Skip restricted system folders cleanly
    }
  }

  Future<ImportBatchResult> importPaths(
    List<String> paths, {
    int? shelfId,
    bool applyFilters = true,
    void Function(ImportProgress progress)? onProgress,
  }) async {
    // Prevent concurrent scans from clobbering _cancelRequested or duplicating work
    if (_isImporting) {
      return const ImportBatchResult(added: 0, skippedByFilter: 0);
    }
    _isImporting = true;
    _cancelRequested = false;
    try {
      final settings = settingsRef.read(settingsProvider);
      final shouldCopy = settings.importMode == BookImportMode.copy;
      final minBytes = settings.filterMinSizeEnabled
          ? (settings.filterMinSizeMb * 1024 * 1024).round()
          : 0;
      final minPages = settings.filterMinPagesEnabled
          ? settings.filterMinPages
          : 0;
      final needsPageCheck = applyFilters && minPages > 0;

      // Fast path: skip already-indexed paths in memory before hashing or opening
      final existingBooks = await repository.watchAllBooks().first;
      final existingPaths = existingBooks.map((b) => b.filePath).toSet();
      final existingHashes = existingBooks.map((b) => b.contentHash).toSet();

      var addedCount = 0;
      var skippedCount = 0;
      var failedCount = 0;
      final total = paths.length;

      onProgress?.call(
        ImportProgress(current: 0, total: total, added: 0, skipped: 0),
      );

      for (var i = 0; i < total; i++) {
        if (_cancelRequested) {
          return ImportBatchResult(
            added: addedCount,
            skippedByFilter: skippedCount,
            failed: failedCount,
            cancelled: true,
          );
        }

        final rawPath = paths[i];
        if (existingPaths.contains(rawPath)) {
          onProgress?.call(
            ImportProgress(
              current: i + 1,
              total: total,
              added: addedCount,
              skipped: skippedCount,
            ),
          );
          continue;
        }

        final sourceFile = File(rawPath);
        if (!await sourceFile.exists()) {
          onProgress?.call(
            ImportProgress(
              current: i + 1,
              total: total,
              added: addedCount,
              skipped: skippedCount,
            ),
          );
          continue;
        }

        String? copiedTargetPath;
        try {
          final size = await sourceFile.length();
          if (applyFilters && minBytes > 0 && size < minBytes) {
            skippedCount++;
            onProgress?.call(
              ImportProgress(
                current: i + 1,
                total: total,
                added: addedCount,
                skipped: skippedCount,
              ),
            );
            continue;
          }

          final hash = await FileUtils.computeFastHash(sourceFile);
          if (existingHashes.contains(hash)) {
            onProgress?.call(
              ImportProgress(
                current: i + 1,
                total: total,
                added: addedCount,
                skipped: skippedCount,
              ),
            );
            continue;
          }

          var pageCount = 0;
          if (needsPageCheck) {
            try {
              final doc = await PdfDocument.openFile(sourceFile.path);
              try {
                pageCount = doc.pages.length;
              } finally {
                await doc.dispose();
              }
            } catch (e) {
              debugPrint('PdfImportService page count error ($rawPath): $e');
            }

            if (pageCount > 0 && pageCount < minPages) {
              skippedCount++;
              onProgress?.call(
                ImportProgress(
                  current: i + 1,
                  total: total,
                  added: addedCount,
                  skipped: skippedCount,
                ),
              );
              continue;
            }
          }

          String finalPath = sourceFile.path;
          bool copied = false;

          if (shouldCopy) {
            final booksDir = await _appBooksDirectory();
            final target = File(p.join(booksDir.path, '$hash.pdf'));
            if (!await target.exists() || await target.length() == 0) {
              final tmp = File('${target.path}.tmp');
              await sourceFile.copy(tmp.path);
              await tmp.rename(target.path);
              copiedTargetPath = target.path;
            }
            finalPath = target.path;
            copied = true;
          }

          var title = FileUtils.cleanBookTitleFromPath(sourceFile.path).trim();
          if (title.isEmpty) title = 'PDF Book';
          // Enforce Drift's withLength(min: 1, max: 240) constraint cleanly
          if (title.length > 240) {
            title = title.substring(0, 240).trim();
          }

          final bookId = await repository.insertBook(
            BooksCompanion.insert(
              title: title,
              format: Value(BookFormat.fromPath(finalPath).name),
              filePath: finalPath,
              isCopiedLocally: Value(copied),
              fileSizeBytes: Value(size),
              contentHash: hash,
              pageCount: Value(pageCount),
              readingDirection: Value(settings.defaultReadingDirection.name),
              scrollMode: Value(settings.defaultScrollMode.name),
              shelfId: Value(shelfId),
            ),
          );

          existingPaths.add(finalPath);
          existingPaths.add(rawPath);
          existingHashes.add(hash);

          coverGenerator.enqueue(
            bookId: bookId,
            filePath: finalPath,
            contentHash: hash,
          );
          addedCount++;
        } catch (e) {
          failedCount++;
          debugPrint('PdfImportService failed to import $rawPath: $e');
          // Clean up any newly copied file if the DB insert failed
          if (copiedTargetPath != null) {
            final f = File(copiedTargetPath);
            if (await f.exists()) {
              try {
                await f.delete();
              } catch (_) {}
            }
          }
        }

        onProgress?.call(
          ImportProgress(
            current: i + 1,
            total: total,
            added: addedCount,
            skipped: skippedCount,
          ),
        );

        if (i % 4 == 0) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      return ImportBatchResult(
        added: addedCount,
        skippedByFilter: skippedCount,
        failed: failedCount,
      );
    } finally {
      _isImporting = false;
    }
  }

  Future<Directory> _appBooksDirectory() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'books'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

final pdfImportServiceProvider = Provider<PdfImportService>((ref) {
  return PdfImportService(
    repository: ref.watch(libraryRepositoryProvider),
    coverGenerator: ref.watch(coverGeneratorProvider),
    settingsRef: ref,
  );
});

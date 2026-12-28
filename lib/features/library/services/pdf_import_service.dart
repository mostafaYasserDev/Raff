import 'dart:io';

import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';

class ImportBatchResult {
  const ImportBatchResult({required this.added, required this.skippedByFilter});
  final int added;
  final int skippedByFilter;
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

  Future<ImportBatchResult> pickAndImportFiles({int? shelfId}) async {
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
    return importPaths(paths, shelfId: shelfId, applyFilters: false);
  }

  Future<String?> pickDedicatedFolder() async {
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
  }) async {
    final dir = Directory(folderPath);
    if (!dir.existsSync()) {
      return const ImportBatchResult(added: 0, skippedByFilter: 0);
    }
    final found = <String>[];
    await _collectPdfs(dir, found, maxDepth: maxDepth, currentDepth: 0);
    return importPaths(found, applyFilters: true);
  }

  Future<ImportBatchResult> scanDeviceStorage() async {
    final candidates = <String>[];
    if (Platform.isAndroid) {
      candidates.addAll(const [
        '/storage/emulated/0/Download',
        '/storage/emulated/0/Documents',
        '/storage/emulated/0/Books',
        '/storage/emulated/0/Ebooks',
      ]);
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

    final found = <String>{};
    for (final folder in candidates) {
      final dir = Directory(folder);
      if (!dir.existsSync()) continue;
      final list = <String>[];
      await _collectPdfs(dir, list, maxDepth: 3, currentDepth: 0);
      found.addAll(list);
    }
    return importPaths(found.toList(), applyFilters: true);
  }

  Future<void> _collectPdfs(
    Directory dir,
    List<String> output, {
    required int maxDepth,
    required int currentDepth,
  }) async {
    if (currentDepth > maxDepth) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is File && name.toLowerCase().endsWith('.pdf')) {
          output.add(entity.path);
        } else if (entity is Directory) {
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
  }) async {
    final settings = settingsRef.read(settingsProvider);
    final shouldCopy = settings.importMode == BookImportMode.copy;
    final minBytes = settings.filterMinSizeEnabled
        ? (settings.filterMinSizeMb * 1024 * 1024).round()
        : 0;
    final minPages =
        settings.filterMinPagesEnabled ? settings.filterMinPages : 0;

    var addedCount = 0;
    var skippedCount = 0;

    for (final rawPath in paths) {
      final sourceFile = File(rawPath);
      if (!sourceFile.existsSync()) continue;

      try {
        final size = await sourceFile.length();
        if (applyFilters && minBytes > 0 && size < minBytes) {
          skippedCount++;
          continue;
        }

        final hash = await FileUtils.computeFastHash(sourceFile);
        final existing = await repository.findByHash(hash);
        if (existing != null) continue;

        var pageCount = 0;
        try {
          final doc = await PdfDocument.openFile(sourceFile.path);
          pageCount = doc.pages.length;
          await doc.dispose();
        } catch (_) {}

        if (applyFilters && minPages > 0 && pageCount > 0 && pageCount < minPages) {
          skippedCount++;
          continue;
        }

        String finalPath = sourceFile.path;
        bool copied = false;

        if (shouldCopy) {
          final booksDir = await _appBooksDirectory();
          final target = File(p.join(booksDir.path, '$hash.pdf'));
          if (!target.existsSync()) {
            await sourceFile.copy(target.path);
          }
          finalPath = target.path;
          copied = true;
        }

        final title = FileUtils.cleanBookTitleFromPath(sourceFile.path);
        final bookId = await repository.insertBook(
          BooksCompanion.insert(
            title: title.isEmpty ? 'PDF Book' : title,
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

        coverGenerator.enqueue(
          bookId: bookId,
          filePath: finalPath,
          contentHash: hash,
        );
        addedCount++;
      } catch (_) {
        // Ignore single unreadable file without aborting batch
      }
    }
    return ImportBatchResult(
      added: addedCount,
      skippedByFilter: skippedCount,
    );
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

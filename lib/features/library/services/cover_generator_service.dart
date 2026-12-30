import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/utils/performance_config.dart';
import 'package:raff/data/repositories/library_repository.dart';

/// Generates compressed JPEG cover thumbnails sequentially (one at a time)
/// to avoid memory spikes on low-end phones.
///
/// Key guarantees:
/// - Atomic `.tmp` -> rename writes so truncated files are never reused.
/// - Epoch guard prevents `clearCache()` from racing with in-flight renders.
/// - Offloads JPEG encoding to `Isolate.run` for silky 60fps scrolling.
/// - Automatically regenerates missing covers when requested lazily.
class CoverGeneratorService {
  CoverGeneratorService(this._repository);

  final LibraryRepository _repository;
  final List<_CoverJob> _queue = [];
  bool _isWorking = false;
  int? _activeBookId;
  int _cacheEpoch = 0;

  void enqueue({
    required int bookId,
    required String filePath,
    required String contentHash,
  }) {
    if (_activeBookId == bookId || _queue.any((j) => j.bookId == bookId)) {
      return;
    }
    _queue.add(
      _CoverJob(bookId: bookId, filePath: filePath, contentHash: contentHash),
    );
    _processNext();
  }

  /// Drops queued jobs for deleted books so orphaned JPEGs are never written.
  void removeBooks(Iterable<int> bookIds) {
    final ids = bookIds.toSet();
    _queue.removeWhere((j) => ids.contains(j.bookId));
  }

  Future<void> _processNext() async {
    if (_isWorking || _queue.isEmpty) return;
    _isWorking = true;
    final job = _queue.removeAt(0);
    _activeBookId = job.bookId;
    final epoch = _cacheEpoch;
    try {
      await _generateSingle(job, epoch);
    } catch (e) {
      debugPrint('CoverGeneratorService error for book ${job.bookId}: $e');
    } finally {
      _activeBookId = null;
      _isWorking = false;
      if (_queue.isNotEmpty) {
        // Gentle yield between thumbnails keeps scrolling at 60fps during bulk imports
        await Future<void>.delayed(const Duration(milliseconds: 24));
        unawaited(_processNext());
      }
    }
  }

  Future<void> _generateSingle(_CoverJob job, int epoch) async {
    final file = File(job.filePath);
    if (!await file.exists()) return;
    if (epoch != _cacheEpoch) return;

    final coversDir = await _coversDirectory();
    final outFile = File(p.join(coversDir.path, '${job.contentHash}.jpg'));

    final doc = await PdfDocument.openFile(job.filePath);
    try {
      final pageCount = doc.pages.length;
      if (epoch != _cacheEpoch) return;

      if (await outFile.exists() && await outFile.length() > 0) {
        await _repository.updateCoverPath(job.bookId, outFile.path, pageCount);
        return;
      }
      if (pageCount == 0) return;

      final page = doc.pages.first;
      final targetW = PerformanceConfig.coverTargetWidth;
      final aspect = page.height / (page.width == 0 ? 1 : page.width);
      final targetH = (targetW * aspect).round().clamp(120, 520);

      final pdfImage = await page.render(
        fullWidth: targetW.toDouble(),
        fullHeight: targetH.toDouble(),
        width: targetW,
        height: targetH,
      );
      if (pdfImage == null || epoch != _cacheEpoch) return;

      Uint8List pixelsCopy;
      final w = pdfImage.width;
      final h = pdfImage.height;
      try {
        pixelsCopy = Uint8List.fromList(pdfImage.pixels);
      } finally {
        pdfImage.dispose();
      }

      if (epoch != _cacheEpoch) return;

      // Encode JPEG on a background isolate so UI thread never janks
      final quality = PerformanceConfig.coverJpegQuality;
      final jpgBytes = await Isolate.run(() {
        final raw = img.Image.fromBytes(
          width: w,
          height: h,
          bytes: pixelsCopy.buffer,
          numChannels: 4,
          order: img.ChannelOrder.bgra,
        );
        return img.encodeJpg(raw, quality: quality);
      });

      if (epoch != _cacheEpoch) return;

      // Atomic write: temp file -> rename
      final tmpFile = File('${outFile.path}.tmp');
      await tmpFile.writeAsBytes(jpgBytes, flush: true);
      if (epoch != _cacheEpoch) {
        if (await tmpFile.exists()) await tmpFile.delete();
        return;
      }
      await tmpFile.rename(outFile.path);
      await _repository.updateCoverPath(job.bookId, outFile.path, pageCount);
    } finally {
      await doc.dispose();
    }
  }

  /// Lazily re-enqueues all books whose cover is missing after a cache clear.
  Future<void> regenerateMissingCovers() async {
    final books = await _repository.watchAllBooks().first;
    for (final book in books) {
      if (book.coverPath == null || !File(book.coverPath!).existsSync()) {
        enqueue(
          bookId: book.id,
          filePath: book.filePath,
          contentHash: book.contentHash,
        );
      }
    }
  }

  Future<Directory> _coversDirectory() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'covers'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<int> clearCache() async {
    // Invalidate any in-flight render and drain queue immediately
    _cacheEpoch++;
    _queue.clear();

    final dir = await _coversDirectory();
    var removedBytes = 0;
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        if (entity is File) {
          try {
            removedBytes += await entity.length();
            await entity.delete();
          } catch (e) {
            debugPrint('clearCache delete error: $e');
          }
        }
      }
    }
    await _repository.clearAllCoverPaths();
    return removedBytes;
  }

  Future<int> cacheSizeBytes() async {
    final dir = await _coversDirectory();
    var total = 0;
    if (!await dir.exists()) return 0;
    await for (final entity in dir.list()) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (e) {
          debugPrint('cacheSizeBytes error: $e');
        }
      }
    }
    return total;
  }

  void dispose() {
    _cacheEpoch++;
    _queue.clear();
  }
}

class _CoverJob {
  const _CoverJob({
    required this.bookId,
    required this.filePath,
    required this.contentHash,
  });

  final int bookId;
  final String filePath;
  final String contentHash;
}

final coverGeneratorProvider = Provider<CoverGeneratorService>((ref) {
  final service = CoverGeneratorService(ref.watch(libraryRepositoryProvider));
  ref.onDispose(service.dispose);
  return service;
});

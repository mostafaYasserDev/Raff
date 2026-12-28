import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:raff/core/utils/performance_config.dart';
import 'package:raff/data/repositories/library_repository.dart';

/// Generates compressed JPEG cover thumbnails sequentially (one at a time)
/// to avoid memory spikes on low-end phones.
class CoverGeneratorService {
  CoverGeneratorService(this._repository);

  final LibraryRepository _repository;
  final List<_CoverJob> _queue = [];
  bool _isWorking = false;

  void enqueue({
    required int bookId,
    required String filePath,
    required String contentHash,
  }) {
    if (_queue.any((j) => j.bookId == bookId)) return;
    _queue.add(_CoverJob(
      bookId: bookId,
      filePath: filePath,
      contentHash: contentHash,
    ));
    _processNext();
  }

  Future<void> _processNext() async {
    if (_isWorking || _queue.isEmpty) return;
    _isWorking = true;
    final job = _queue.removeAt(0);
    try {
      await _generateSingle(job);
    } catch (_) {
      // Silently keep the styled text fallback cover if rendering fails
    } finally {
      _isWorking = false;
      if (_queue.isNotEmpty) {
        unawaited(_processNext());
      }
    }
  }

  Future<void> _generateSingle(_CoverJob job) async {
    final file = File(job.filePath);
    if (!file.existsSync()) return;

    final coversDir = await _coversDirectory();
    final outFile = File(p.join(coversDir.path, '${job.contentHash}.jpg'));

    final doc = await PdfDocument.openFile(job.filePath);
    try {
      final pageCount = doc.pages.length;
      if (outFile.existsSync()) {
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
      if (pdfImage == null) return;
      try {
        final raw = img.Image.fromBytes(
          width: pdfImage.width,
          height: pdfImage.height,
          bytes: pdfImage.pixels.buffer,
          numChannels: 4,
          order: img.ChannelOrder.bgra,
        );
        final jpgBytes =
            img.encodeJpg(raw, quality: PerformanceConfig.coverJpegQuality);
        await outFile.writeAsBytes(jpgBytes, flush: true);
        await _repository.updateCoverPath(job.bookId, outFile.path, pageCount);
      } finally {
        pdfImage.dispose();
      }
    } finally {
      await doc.dispose();
    }
  }

  Future<Directory> _coversDirectory() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'covers'));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<int> clearCache() async {
    final dir = await _coversDirectory();
    var removedBytes = 0;
    if (dir.existsSync()) {
      await for (final entity in dir.list()) {
        if (entity is File) {
          try {
            removedBytes += await entity.length();
            await entity.delete();
          } catch (_) {}
        }
      }
    }
    await _repository.clearAllCoverPaths();
    return removedBytes;
  }

  Future<int> cacheSizeBytes() async {
    final dir = await _coversDirectory();
    var total = 0;
    if (!dir.existsSync()) return 0;
    await for (final entity in dir.list()) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
    return total;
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
  return CoverGeneratorService(ref.watch(libraryRepositoryProvider));
});

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';

class _PendingDeleteBatch {
  _PendingDeleteBatch({
    required this.id,
    required this.snapshots,
    required this.deletePhysicalFiles,
    required this.timer,
  });

  final int id;
  final List<BookSnapshot> snapshots;
  final bool deletePhysicalFiles;
  final Timer timer;
}

/// App-scoped deletion & undo orchestrator.
///
/// Guarantees:
/// - Pending disk-delete timers survive screen unmounts & never leak.
/// - Rapid sequential deletes don't lose earlier items' Undo grace window.
/// - Before deleting any PDF or cover JPEG, verifies no live DB row shares
///   the same `filePath` or `contentHash` (safe against re-import races!).
class PendingDeletionController {
  PendingDeletionController(this._repo, this._coverGenerator);

  final LibraryRepository _repo;
  final CoverGeneratorService _coverGenerator;
  final Map<int, _PendingDeleteBatch> _batches = {};
  int _nextBatchId = 1;

  Future<int> scheduleDelete({
    required List<Book> targets,
    required bool deletePhysicalFiles,
  }) async {
    final ids = targets.map((b) => b.id).toList();
    final snapshots = await _repo.captureBookSnapshots(ids);

    // Cancel any queued cover generation for these books immediately
    _coverGenerator.removeBooks(ids);
    await _repo.deleteBooksBatch(ids);

    final batchId = _nextBatchId++;
    final timer = Timer(AppDesignTokens.undoGrace, () {
      unawaited(_commitBatch(batchId));
    });

    _batches[batchId] = _PendingDeleteBatch(
      id: batchId,
      snapshots: snapshots,
      deletePhysicalFiles: deletePhysicalFiles,
      timer: timer,
    );
    return batchId;
  }

  Future<void> undoBatch(int batchId) async {
    final batch = _batches.remove(batchId);
    if (batch == null) return;
    batch.timer.cancel();
    await _repo.restoreBookSnapshots(batch.snapshots);
  }

  Future<void> _commitBatch(int batchId) async {
    final batch = _batches.remove(batchId);
    if (batch == null) return;

    for (final snap in batch.snapshots) {
      final book = snap.book;
      // Only remove the PDF file if the user requested permanent deletion
      // OR it's an internal app copy — AND no live row references it anymore.
      if (batch.deletePhysicalFiles || book.isCopiedLocally) {
        final stillUsedByPath = await _repo.hasBookWithPath(book.filePath);
        if (!stillUsedByPath) {
          await _safeDelete(book.filePath);
        }
      }

      // Clean up orphaned cover thumbnail when no live row shares this hash
      final coverPath = book.coverPath;
      if (coverPath != null && coverPath.isNotEmpty) {
        final stillUsedByHash = await _repo.hasBookWithHash(book.contentHash);
        if (!stillUsedByHash) {
          await _safeDelete(coverPath);
        }
      }
    }
  }

  Future<void> _safeDelete(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('PendingDeletionController delete error ($path): $e');
    }
  }

  void dispose() {
    for (final batch in _batches.values) {
      batch.timer.cancel();
    }
    _batches.clear();
  }
}

final pendingDeletionProvider = Provider<PendingDeletionController>((ref) {
  final controller = PendingDeletionController(
    ref.watch(libraryRepositoryProvider),
    ref.watch(coverGeneratorProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

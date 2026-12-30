import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';

/// Shared scan progress state so scans triggered from the floating bottom nav
/// center '+' button display the calm progress pill inside [LibraryScreen].
class ScanState {
  const ScanState({this.isScanning = false, this.progress});
  final bool isScanning;
  final ImportProgress? progress;
}

class ScanStateNotifier extends Notifier<ScanState> {
  @override
  ScanState build() => const ScanState();

  void start() => state = const ScanState(isScanning: true);
  void update(ImportProgress progress) =>
      state = ScanState(isScanning: true, progress: progress);
  void finish() => state = const ScanState(isScanning: false);
}

final scanStateProvider = NotifierProvider<ScanStateNotifier, ScanState>(
  ScanStateNotifier.new,
);

/// Shows the spring-animated anchored PDF import menu directly from [anchorContext]
/// (used by both the floating nav bar center `+` button and empty-state buttons).
Future<void> showRaffImportMenu({
  required BuildContext context,
  required WidgetRef ref,
  required BuildContext anchorContext,
  void Function(ImportProgress progress)? onProgress,
  VoidCallback? onScanStart,
  VoidCallback? onScanEnd,
}) async {
  final s = AppStrings.of(context);
  final theme = Theme.of(context);

  final action = await showAnchoredMenu<String>(
    rootContext: context,
    anchorContext: anchorContext,
    minWidth: 260,
    maxWidth: 310,
    entries: [
      AnchoredMenuEntry.item(
        value: 'files',
        label: s.pickFiles,
        icon: Icons.file_open_outlined,
        iconColor: theme.colorScheme.primary,
      ),
      AnchoredMenuEntry.item(
        value: 'folder',
        label: s.scanFolder,
        subtitle: ref.read(settingsProvider).dedicatedFolderPath,
        icon: Icons.folder_outlined,
        iconColor: theme.colorScheme.secondary,
      ),
      const AnchoredMenuEntry.divider(),
      AnchoredMenuEntry.item(
        value: 'device',
        label: s.scanDevice,
        icon: Icons.phone_android_outlined,
      ),
    ],
  );

  if (action == null || !context.mounted) return;

  final importService = ref.read(pdfImportServiceProvider);
  final selectedShelfId = ref.read(libraryFilterProvider).selectedShelfId;

  Future<ImportBatchResult?> run() async {
    if (action == 'files') {
      final result = await importService.pickAndImportFiles(
        shelfId: selectedShelfId,
        onProgress: onProgress,
        onImportStarted: onScanStart,
      );
      return result;
    } else if (action == 'folder') {
      final path = await importService.pickDedicatedFolder();
      if (path == null) return null;
      onScanStart?.call();
      return importService.scanDirectory(path, onProgress: onProgress);
    } else {
      onScanStart?.call();
      return importService.scanDeviceStorage(onProgress: onProgress);
    }
  }

  try {
    final result = await run();
    if (result == null || !context.mounted) return;
    if (result.added == 0 &&
        result.skippedByFilter == 0 &&
        !result.cancelled &&
        action == 'files') {
      return;
    }
    appSnack(
      context,
      result.cancelled
          ? s.scanCancelledMsg(result.added)
          : s.booksAddedWithSkipped(result.added, result.skippedByFilter),
    );
  } catch (e) {
    if (!context.mounted) return;
    appSnack(context, '$e', isError: true);
  } finally {
    onScanEnd?.call();
  }
}

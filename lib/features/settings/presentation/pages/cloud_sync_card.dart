import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/settings/services/raff_backup_service.dart';
import 'package:raff/features/sync/controllers/auto_sync_controller.dart';
import 'package:raff/features/sync/services/raff_cloud_sync_service.dart';

class CloudSyncCard extends ConsumerStatefulWidget {
  const CloudSyncCard({
    super.key,
    required this.busy,
    required this.onBusyChanged,
    required this.buildService,
  });

  final bool busy;
  final ValueChanged<bool> onBusyChanged;
  final RaffBackupService Function() buildService;

  @override
  ConsumerState<CloudSyncCard> createState() => _CloudSyncCardState();
}

class _CloudSyncCardState extends ConsumerState<CloudSyncCard> {
  Future<void> _showQrAndKeySheet(String syncKey) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    await showRaffBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppSheetHeader(
                title: s.isArabic ? 'مفتاح مزامنة رفّ' : 'Raff Sync Key',
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
                child: QrImageView(
                  data: 'raff-sync:$syncKey',
                  size: 190,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              SelectableText(
                syncKey,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.isArabic
                    ? 'امسح الرمز أو انسخ المفتاح في هاتفك أو جهازك اللوحي لمزامنة مكتبتك مشفّرةً بالكامل.'
                    : 'Scan or copy this key on your phone or tablet for zero-knowledge sync.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SoftActionButton(
                label: s.copyText,
                icon: Icons.copy_rounded,
                filled: true,
                expand: true,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: syncKey));
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  appSnack(context, s.linkCopied);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _enterExistingKey() async {
    final s = AppStrings.of(context);
    final controller = TextEditingController();
    final raw = await showAnchoredPopover<String>(
      context: context,
      minWidth: 280,
      maxWidth: 330,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.isArabic ? 'ربط جهاز بمفتاح موجود' : 'Link with existing key',
              style: Theme.of(ctx).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'XXXX-XXXX-XXXX-XXXX-XXXX-XXXX',
              ),
            ),
            const SizedBox(height: 12),
            SoftActionButton(
              label: s.save,
              filled: true,
              expand: true,
              onPressed: () => Navigator.pop(ctx, controller.text),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final cleaned = raw.trim().replaceFirst(
      RegExp(r'^raff-sync:', caseSensitive: false),
      '',
    );
    await ref.read(settingsProvider.notifier).setSyncKey(cleaned);
    if (!mounted) return;
    appSnack(context, s.isArabic ? 'تم حفظ مفتاح المزامنة' : 'Sync key saved');
  }

  Future<void> _uploadNow() async {
    final s = AppStrings.of(context);
    widget.onBusyChanged(true);
    try {
      final res = await ref
          .read(autoSyncControllerProvider.notifier)
          .syncNow(silent: false);
      if (!mounted) return;
      if (res != null && res.ok) {
        appSnack(
          context,
          s.isArabic
              ? 'تم رفع نسختك المشفّرة (${(res.sizeBytes / 1024).toStringAsFixed(1)} KB)'
              : 'Synced encrypted backup (${(res.sizeBytes / 1024).toStringAsFixed(1)} KB)',
        );
      } else {
        appSnack(
          context,
          s.isArabic
              ? 'تعذّر الرفع (${res?.errorCode ?? 'network_error'})'
              : 'Upload failed (${res?.errorCode ?? 'network_error'})',
          isError: true,
        );
      }
    } finally {
      widget.onBusyChanged(false);
    }
  }

  Future<void> _downloadNow() async {
    final s = AppStrings.of(context);
    widget.onBusyChanged(true);
    try {
      final summary = await ref
          .read(autoSyncControllerProvider.notifier)
          .pullAndMergeIfAvailable();
      if (!mounted) return;
      if (summary == null) {
        appSnack(
          context,
          s.isArabic
              ? 'لا توجد نسخة سحابية أحدث أو تعذّر الاتصال'
              : 'No newer cloud backup found or offline',
          isError: true,
        );
        return;
      }
      final msg = summary.totalChanges == 0
          ? (s.isArabic
                ? 'بياناتك محدّثة بالفعل! (كتب مطابَقة: ${summary.booksMatched})'
                : 'Already up to date! (${summary.booksMatched} books matched)')
          : (s.isArabic
                ? 'تمت الاستعادة (تظليلات: ${summary.highlightsRestored} • علامات: ${summary.bookmarksRestored} • رفوف: ${summary.shelvesRestored})'
                : 'Restored (HL: ${summary.highlightsRestored}, BM: ${summary.bookmarksRestored}, shelves: ${summary.shelvesRestored})');
      appSnack(context, msg);
    } catch (_) {
      if (!mounted) return;
      appSnack(context, s.backupWrongPassword, isError: true);
    } finally {
      widget.onBusyChanged(false);
    }
  }

  Future<void> _deleteRemote() async {
    final s = AppStrings.of(context);
    final settings = ref.read(settingsProvider);
    final key = settings.syncKey;
    if (key == null || key.isEmpty) return;
    widget.onBusyChanged(true);
    try {
      final res = await RaffCloudSyncService.deleteBlob(
        serverUrl: settings.syncServerUrl,
        syncKey: key,
      );
      if (!mounted) return;
      appSnack(
        context,
        res.ok
            ? (s.isArabic
                  ? 'تم حذف نسختك من السحابة نهائيًا'
                  : 'Cloud backup deleted')
            : (s.isArabic ? 'تعذّر الحذف' : 'Delete failed'),
        isError: !res.ok,
      );
    } finally {
      widget.onBusyChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final syncState = ref.watch(autoSyncControllerProvider);
    final syncKey = settings.syncKey;
    final statusLabel = switch (syncState.status) {
      AutoSyncStatus.syncing => s.isArabic ? 'جاري المزامنة…' : 'Syncing…',
      AutoSyncStatus.waitingNetwork =>
        s.isArabic ? 'في انتظار الإنترنت للمزامنة…' : 'Waiting for network…',
      AutoSyncStatus.error =>
        s.isArabic
            ? 'تعذّرت المزامنة — ستتم إعادة المحاولة'
            : 'Sync error — retrying',
      AutoSyncStatus.synced || AutoSyncStatus.idle =>
        syncState.lastSizeBytes > 0
            ? (s.isArabic
                  ? 'الحجم المضغوط: ${(syncState.lastSizeBytes / 1024).toStringAsFixed(1)} KB'
                  : 'Compact size: ${(syncState.lastSizeBytes / 1024).toStringAsFixed(1)} KB')
            : (s.isArabic
                  ? 'تشفير كامل Zero-Knowledge • مجاني بلا بطاقة'
                  : 'Zero-Knowledge encryption • Free forever'),
    };

    return InsetGroupedCard(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            const SquircleIconBadge(
              icon: Icons.cloud_done_outlined,
              color: Color(0xFF3A79B8),
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.isArabic
                        ? 'مزامنة رفّ السحابية (Cloudflare)'
                        : 'Raff Cloud Sync (Cloudflare)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(statusLabel, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (syncKey == null || syncKey.isEmpty) ...[
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'إنشاء مفتاح مزامنة' : 'Create sync key',
                  icon: Icons.qr_code_2_rounded,
                  filled: true,
                  onPressed: widget.busy
                      ? null
                      : () async {
                          final key = RaffCloudSyncService.generateSyncKey();
                          await ref
                              .read(settingsProvider.notifier)
                              .setSyncKey(key);
                          if (mounted) await _showQrAndKeySheet(key);
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'لدي مفتاح' : 'Enter key',
                  tone: SoftButtonTone.secondary,
                  onPressed: widget.busy ? null : _enterExistingKey,
                ),
              ),
            ],
          ),
        ] else ...[
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              s.isArabic
                  ? 'مزامنة تلقائية عند توفّر الإنترنت'
                  : 'Auto-sync when online',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            value: settings.autoCloudSyncEnabled,
            onChanged: (v) {
              ref.read(settingsProvider.notifier).setAutoCloudSyncEnabled(v);
              if (v) {
                unawaited(
                  ref
                      .read(autoSyncControllerProvider.notifier)
                      .syncNow(silent: false),
                );
              }
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'رفع الآن' : 'Sync up',
                  icon: Icons.cloud_upload_outlined,
                  filled: true,
                  onPressed: widget.busy ? null : _uploadNow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'استعادة الآن' : 'Restore',
                  icon: Icons.cloud_download_outlined,
                  tone: SoftButtonTone.secondary,
                  onPressed: widget.busy ? null : _downloadNow,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'عرض رمز QR والمفتاح' : 'Show QR & key',
                  icon: Icons.qr_code_2_rounded,
                  tone: SoftButtonTone.neutral,
                  onPressed: () => _showQrAndKeySheet(syncKey),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: s.isArabic
                    ? 'حذف النسخة السحابية'
                    : 'Delete cloud backup',
                color: theme.colorScheme.error,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: widget.busy ? null : _deleteRemote,
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          s.isArabic
              ? 'استعادة بحساب Google اختياريًا: يتطلّب ربط OAuth Client ID عند النشر على Google Play.'
              : 'Optional Google Sign-In recovery can be linked once OAuth Client IDs are configured for release.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

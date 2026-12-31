import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/settings/presentation/pages/cloud_sync_card.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';
import 'package:raff/features/settings/services/raff_backup_service.dart';

/// 4. Encrypted `.raff` Backup & Sync Subpage
class BackupAndSyncSettingsPage extends ConsumerStatefulWidget {
  const BackupAndSyncSettingsPage({super.key});

  @override
  ConsumerState<BackupAndSyncSettingsPage> createState() =>
      _BackupAndSyncSettingsPageState();
}

class _BackupAndSyncSettingsPageState
    extends ConsumerState<BackupAndSyncSettingsPage> {
  bool _busy = false;

  Future<String?> _askPassphrase({required bool isExport}) async {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isExport ? s.exportBackupTitle : s.importBackupTitle,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isExport) ...[
              Text(
                s.passphraseRecommendNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: ctrl,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                hintText: isExport
                    ? s.passphraseHint
                    : (s.isArabic ? 'أدخل كلمة المرور' : 'Enter passphrase'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(
              isExport
                  ? (s.isArabic ? 'تصدير' : 'Export')
                  : (s.isArabic ? 'استعادة' : 'Restore'),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _exportRaff() async {
    final pass = await _askPassphrase(isExport: true);
    if (pass == null || !mounted) return;
    final s = AppStrings.of(context);

    setState(() => _busy = true);
    try {
      final bytes = await ref
          .read(raffBackupServiceProvider)
          .exportBackup(passphrase: pass);
      final dateStr = DateTime.now().toIso8601String().split('T').first;
      final savedPath = await FilePicker.saveFile(
        dialogTitle: s.exportBackupTitle,
        fileName: 'raff_backup_$dateStr.raff',
        bytes: bytes,
      );
      if (savedPath != null && mounted) {
        appSnack(context, s.backupSavedSuccess);
      }
    } catch (e) {
      if (mounted) appSnack(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importRaff() async {
    final s = AppStrings.of(context);
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['raff'],
    );
    final file = picked.firstOrNull;
    if (file == null || !mounted) return;

    final path = file.path;
    final Uint8List? bytes = path != null
        ? await File(path).readAsBytes()
        : null;
    if (bytes == null || !mounted) return;

    RaffBackupMetadata meta;
    try {
      meta = RaffBackupService.inspectHeader(bytes);
    } on RaffBackupException {
      if (mounted) appSnack(context, s.backupInvalidFile, isError: true);
      return;
    }

    String? pass;
    if (meta.passphraseProtected) {
      pass = await _askPassphrase(isExport: false);
      if (pass == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final summary = await ref
          .read(raffBackupServiceProvider)
          .importBackup(bytes, passphrase: pass);
      if (!mounted) return;
      appSnack(
        context,
        s.isArabic
            ? 'تمت الاستعادة: ${summary.bookmarksRestored} علامة، ${summary.highlightsRestored} تظليل، ${summary.shelvesRestored} رفّ'
            : 'Restored: ${summary.bookmarksRestored} bookmarks, ${summary.highlightsRestored} highlights, ${summary.shelvesRestored} shelves',
      );
    } on RaffBackupException catch (e) {
      if (!mounted) return;
      final msg = e.code == RaffBackupErrorCode.authenticationFailed
          ? s.backupWrongPassword
          : s.backupInvalidFile;
      appSnack(context, msg, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return SettingsSubPageScaffold(
      title: s.catBackup,
      children: [
        InsetGroupedCard(
          children: [
            ListTile(
              enabled: !_busy,
              leading: const SquircleIconBadge(
                icon: Icons.upload_file_rounded,
                color: Color(0xFF4F8A6B),
                size: 32,
              ),
              title: Text(
                s.exportBackupTitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                s.localBackupHubSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chevron_right_rounded),
              onTap: _exportRaff,
            ),
            const Divider(height: 1, indent: 58),
            ListTile(
              enabled: !_busy,
              leading: const SquircleIconBadge(
                icon: Icons.download_rounded,
                color: Color(0xFF4A78A8),
                size: 32,
              ),
              title: Text(
                s.importBackupTitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                s.isArabic
                    ? 'يدمج الرفوف والعلامات والتظليلات بأمان دون حذف كتبك'
                    : 'Safely merges shelves, bookmarks & highlights without deleting books',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _importRaff,
            ),
          ],
        ),
        const SizedBox(height: 14),
        CloudSyncCard(
          busy: _busy,
          onBusyChanged: (v) {
            if (mounted) setState(() => _busy = v);
          },
          buildService: () => ref.read(raffBackupServiceProvider),
        ),
        const SizedBox(height: 14),
        InsetGroupedCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SquircleIconBadge(
                    icon: Icons.verified_user_outlined,
                    color: Color(0xFF7B4F32),
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.isArabic
                          ? 'تُشفَّر ملفات .raff وفق معيار OWASP & age-encryption:\n• اشتقاق مفتاح Argon2id (19 MiB، دورتان)\n• تشفير موثّق XChaCha20-Poly1305\n• حماية الترويسة بالكامل (AAD) ورفض أي تعديل خارجي فورًا.'
                          : 'Raff archives follow OWASP & age-encryption standards:\n• Argon2id key derivation (19 MiB, 2 iterations)\n• XChaCha20-Poly1305 authenticated encryption\n• Full header AAD protection with fail-closed tamper rejection.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

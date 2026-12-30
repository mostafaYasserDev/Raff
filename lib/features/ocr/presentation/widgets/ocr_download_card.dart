import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/ocr/models/ocr_model_info.dart';
import 'package:raff/features/ocr/services/waraqa_model_manager.dart';

/// Compact, calm Download / Pause / Resume / Retry control card shared by both
/// the Settings OCR page and the Quote Card Studio.
class OcrDownloadCard extends ConsumerWidget {
  const OcrDownloadCard({super.key, this.onReady});

  final VoidCallback? onReady;

  String _formatSpeed(double bytesPerSec, bool isArabic) {
    if (bytesPerSec <= 0) return '';
    final kb = bytesPerSec / 1024;
    if (kb < 1024) {
      return isArabic
          ? '${kb.toStringAsFixed(0)} ك.ب/ث'
          : '${kb.toStringAsFixed(0)} KB/s';
    }
    final mb = kb / 1024;
    return isArabic
        ? '${mb.toStringAsFixed(1)} م.ب/ث'
        : '${mb.toStringAsFixed(1)} MB/s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final st = ref.watch(ocrModelManagerProvider);
    final mgr = ref.read(ocrModelManagerProvider.notifier);
    final model = st.selectedModel;

    String statusText() {
      switch (st.status) {
        case OcrDownloadStatus.idle:
          return s.isArabic
              ? 'جاهز للتنزيل (${FileUtils.formatBytes(model.sizeBytes, isArabic: true)}) — يعمل أوفلاين بعدها'
              : 'Ready to download (${FileUtils.formatBytes(model.sizeBytes, isArabic: false)}) — offline after';
        case OcrDownloadStatus.checking:
          return s.isArabic
              ? 'جاري التحقق من التحديثات...'
              : 'Checking updates...';
        case OcrDownloadStatus.downloading:
          final spd = _formatSpeed(st.speedBytesPerSec, s.isArabic);
          final progress =
              '${FileUtils.formatBytes(st.receivedBytes, isArabic: s.isArabic)} / ${FileUtils.formatBytes(st.totalBytes > 0 ? st.totalBytes : model.sizeBytes, isArabic: s.isArabic)}';
          return spd.isEmpty ? progress : '$progress • $spd';
        case OcrDownloadStatus.paused:
          return s.isArabic
              ? 'متوقف مؤقتًا (${FileUtils.formatBytes(st.receivedBytes, isArabic: true)} محفوظة)'
              : 'Paused (${FileUtils.formatBytes(st.receivedBytes, isArabic: false)} saved)';
        case OcrDownloadStatus.retrying:
          return s.isArabic
              ? 'الاتصال بطيء — إعادة المحاولة (${st.retryAttempt}/3)...'
              : 'Slow connection — retrying (${st.retryAttempt}/3)...';
        case OcrDownloadStatus.verifying:
          return s.isArabic
              ? 'جاري التحقق من سلامة الملف (SHA-256)...'
              : 'Verifying integrity (SHA-256)...';
        case OcrDownloadStatus.completed:
          return st.updateAvailable
              ? (s.isArabic
                    ? 'يتوفّر تحديث جديد للنموذج'
                    : 'Model update available')
              : (s.isArabic
                    ? 'مثبّت وجاهز للعمل أوفلاين'
                    : 'Installed & ready offline');
        case OcrDownloadStatus.failed:
          return s.isArabic
              ? 'انقطع التنزيل — يمكنك الإكمال من حيث توقفت'
              : 'Download interrupted — resume anytime';
      }
    }

    return InsetGroupedCard(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            SquircleIconBadge(
              icon: st.isReady
                  ? Icons.verified_rounded
                  : Icons.auto_awesome_outlined,
              color: st.isReady
                  ? const Color(0xFF4F8A6B)
                  : theme.colorScheme.primary,
              size: 34,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    model.label(isArabic: s.isArabic),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    statusText(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: st.status == OcrDownloadStatus.failed
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (st.status == OcrDownloadStatus.downloading ||
            st.status == OcrDownloadStatus.paused ||
            st.status == OcrDownloadStatus.retrying ||
            st.status == OcrDownloadStatus.verifying) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: st.status == OcrDownloadStatus.verifying
                  ? null
                  : st.progress,
              minHeight: 6,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            if (st.status == OcrDownloadStatus.downloading ||
                st.status == OcrDownloadStatus.retrying) ...[
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic ? 'إيقاف مؤقت' : 'Pause',
                  icon: Icons.pause_rounded,
                  tone: SoftButtonTone.secondary,
                  onPressed: mgr.pause,
                ),
              ),
              const SizedBox(width: 8),
              SoftActionButton(
                label: s.cancel,
                tone: SoftButtonTone.neutral,
                onPressed: mgr.cancel,
              ),
            ] else if (st.status == OcrDownloadStatus.paused ||
                st.status == OcrDownloadStatus.failed) ...[
              Expanded(
                child: SoftActionButton(
                  label: st.status == OcrDownloadStatus.paused
                      ? (s.isArabic ? 'إكمال التنزيل' : 'Resume')
                      : (s.isArabic ? 'إعادة المحاولة' : 'Retry'),
                  icon: Icons.play_arrow_rounded,
                  filled: true,
                  onPressed: () async {
                    await mgr.downloadOrResume();
                    if (ref.read(ocrModelManagerProvider).isReady) {
                      onReady?.call();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              SoftActionButton(
                label: s.cancel,
                tone: SoftButtonTone.neutral,
                onPressed: mgr.cancel,
              ),
            ] else if (st.status != OcrDownloadStatus.completed ||
                st.updateAvailable ||
                st.installedModelId != model.id) ...[
              Expanded(
                child: SoftActionButton(
                  label: st.updateAvailable
                      ? (s.isArabic ? 'تحديث النموذج' : 'Update model')
                      : (s.isArabic ? 'تنزيل النموذج' : 'Download model'),
                  icon: Icons.download_rounded,
                  filled: true,
                  onPressed: () async {
                    await mgr.downloadOrResume();
                    if (ref.read(ocrModelManagerProvider).isReady) {
                      onReady?.call();
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

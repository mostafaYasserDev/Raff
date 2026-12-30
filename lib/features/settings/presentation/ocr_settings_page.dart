import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/features/ocr/presentation/widgets/ocr_download_card.dart';
import 'package:raff/features/ocr/services/waraqa_model_manager.dart';

/// Settings subpage to pick, download (with pause/resume), update, or remove
/// Waraqa offline Arabic OCR ONNX models.
class OcrSettingsPage extends ConsumerWidget {
  const OcrSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final st = ref.watch(ocrModelManagerProvider);
    final mgr = ref.read(ocrModelManagerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.isArabic ? 'قراءة النصوص أوفلاين (OCR)' : 'Offline Arabic OCR',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          InsetGroupedCard(
            children: [
              for (var i = 0; i < st.availableModels.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 56),
                Builder(
                  builder: (_) {
                    final m = st.availableModels[i];
                    final selected = st.selectedModelId == m.id;
                    final installed = st.installedModelId == m.id;
                    return ListTile(
                      leading: SquircleIconBadge(
                        icon: installed
                            ? Icons.check_circle_rounded
                            : Icons.memory_rounded,
                        color: installed
                            ? const Color(0xFF4F8A6B)
                            : const Color(0xFF4A78A8),
                        size: 34,
                      ),
                      title: Text(
                        m.label(isArabic: s.isArabic),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${m.description(isArabic: s.isArabic)} • ${FileUtils.formatBytes(m.sizeBytes, isArabic: s.isArabic)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: CircularCheckToggle(
                        selected: selected,
                        size: 22,
                      ),
                      onTap: st.isBusy ? null : () => mgr.selectModel(m.id),
                    );
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          const OcrDownloadCard(),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.isArabic
                      ? 'التحقق من التحديثات'
                      : 'Check for updates',
                  icon: Icons.refresh_rounded,
                  tone: SoftButtonTone.secondary,
                  onPressed: st.isBusy
                      ? null
                      : () async {
                          final hasUpdate = await mgr.checkForUpdates();
                          if (context.mounted) {
                            appSnack(
                              context,
                              hasUpdate
                                  ? (s.isArabic
                                        ? 'يتوفّر تحديث جديد للنموذج!'
                                        : 'A model update is available!')
                                  : (s.isArabic
                                        ? 'أنت تستخدم أحدث إصدار متاح'
                                        : 'You are up to date'),
                            );
                          }
                        },
                ),
              ),
              if (st.isReady) ...[
                const SizedBox(width: 8),
                SoftActionButton(
                  label: s.delete,
                  icon: Icons.delete_outline_rounded,
                  tone: SoftButtonTone.destructive,
                  onPressed: st.isBusy
                      ? null
                      : () async {
                          await mgr.deleteInstalledModel();
                          if (context.mounted) {
                            appSnack(
                              context,
                              s.isArabic
                                  ? 'تم حذف النموذج لتوفير المساحة'
                                  : 'Model deleted',
                            );
                          }
                        },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

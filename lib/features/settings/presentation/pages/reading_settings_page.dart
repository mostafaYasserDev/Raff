import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/settings/presentation/ocr_settings_page.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';

/// 2. Reading & Book Pages Subpage (Lighting affects PDF pages ONLY)
class ReadingSettingsPage extends ConsumerWidget {
  const ReadingSettingsPage({super.key});

  String _lightingLabel(AppStrings s, ReadingLightingMode m) => switch (m) {
    ReadingLightingMode.light => s.modeLight,
    ReadingLightingMode.sepia => s.modeSepia,
    ReadingLightingMode.dark => s.modeDark,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return SettingsSubPageScaffold(
      title: s.catReading,
      children: [
        InsetGroupedCard(
          children: [
            SettingsChoiceTile(
              icon: Icons.wb_sunny_outlined,
              iconColor: const Color(0xFFD0903E),
              title: s.bookPageLighting,
              subtitle: s.bookPageLightingDesc,
              valueLabel: _lightingLabel(s, settings.defaultLightingMode),
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<ReadingLightingMode>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: ReadingLightingMode.light,
                      label: s.modeLight,
                      icon: Icons.wb_sunny_outlined,
                      selected:
                          settings.defaultLightingMode ==
                          ReadingLightingMode.light,
                    ),
                    AnchoredMenuEntry.item(
                      value: ReadingLightingMode.sepia,
                      label: s.modeSepia,
                      icon: Icons.menu_book_outlined,
                      selected:
                          settings.defaultLightingMode ==
                          ReadingLightingMode.sepia,
                    ),
                    AnchoredMenuEntry.item(
                      value: ReadingLightingMode.dark,
                      label: s.modeDark,
                      icon: Icons.dark_mode_outlined,
                      selected:
                          settings.defaultLightingMode ==
                          ReadingLightingMode.dark,
                    ),
                  ],
                );
                if (picked != null) {
                  await notifier.setDefaultLightingMode(picked);
                }
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsChoiceTile(
              icon: Icons.compare_arrows_rounded,
              iconColor: const Color(0xFF4F7EA8),
              title: s.readingDirection,
              valueLabel:
                  settings.defaultReadingDirection == BookReadingDirection.rtl
                  ? s.directionRtl
                  : s.directionLtr,
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<BookReadingDirection>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: BookReadingDirection.rtl,
                      label: s.directionRtl,
                      icon: Icons.format_textdirection_r_to_l_rounded,
                      selected:
                          settings.defaultReadingDirection ==
                          BookReadingDirection.rtl,
                    ),
                    AnchoredMenuEntry.item(
                      value: BookReadingDirection.ltr,
                      label: s.directionLtr,
                      icon: Icons.format_textdirection_l_to_r_rounded,
                      selected:
                          settings.defaultReadingDirection ==
                          BookReadingDirection.ltr,
                    ),
                  ],
                );
                if (picked != null) {
                  await notifier.setDefaultReadingDirection(picked);
                }
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsChoiceTile(
              icon: Icons.view_carousel_outlined,
              iconColor: const Color(0xFF6C63AC),
              title: s.scrollMode,
              valueLabel: switch (settings.defaultScrollMode) {
                BookScrollMode.vertical => s.scrollVertical,
                BookScrollMode.horizontal => s.scrollHorizontal,
                BookScrollMode.facing => s.scrollFacing,
              },
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<BookScrollMode>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: BookScrollMode.vertical,
                      label: s.scrollVertical,
                      icon: Icons.swap_vert_rounded,
                      selected:
                          settings.defaultScrollMode == BookScrollMode.vertical,
                    ),
                    AnchoredMenuEntry.item(
                      value: BookScrollMode.horizontal,
                      label: s.scrollHorizontal,
                      icon: Icons.swap_horiz_rounded,
                      selected:
                          settings.defaultScrollMode ==
                          BookScrollMode.horizontal,
                    ),
                    AnchoredMenuEntry.item(
                      value: BookScrollMode.facing,
                      label: s.scrollFacing,
                      icon: Icons.auto_stories_outlined,
                      selected:
                          settings.defaultScrollMode == BookScrollMode.facing,
                    ),
                  ],
                );
                if (picked != null) await notifier.setDefaultScrollMode(picked);
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsToggleRow(
              icon: Icons.screen_lock_portrait_outlined,
              iconColor: const Color(0xFF4F8A6B),
              title: s.keepScreenAwake,
              value: settings.keepScreenAwake,
              onChanged: notifier.setKeepScreenAwake,
            ),
            const Divider(height: 1, indent: 58),
            SettingsToggleRow(
              icon: Icons.linear_scale_rounded,
              iconColor: const Color(0xFF7B4F32),
              title: s.showTopProgressStrip,
              subtitle: s.showTopProgressStripDesc,
              value: settings.showTopProgressStrip,
              onChanged: notifier.setShowTopProgressStrip,
            ),
            const Divider(height: 1, indent: 58),
            SettingsToggleRow(
              icon: Icons.gesture_rounded,
              iconColor: const Color(0xFFD6A428),
              title: s.organicHighlights,
              subtitle: s.organicHighlightsDesc,
              value: settings.organicHighlightsEnabled,
              onChanged: notifier.setOrganicHighlightsEnabled,
            ),
            const Divider(height: 1, indent: 58),
            ListTile(
              leading: const SquircleIconBadge(
                icon: Icons.document_scanner_outlined,
                color: Color(0xFF4A78A8),
                size: 32,
              ),
              title: Text(
                s.isArabic
                    ? 'قراءة النصوص أوفلاين (OCR)'
                    : 'Offline Arabic OCR',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                s.isArabic
                    ? 'محرّك ورقة المحلي (13.8 م.ب) لاستخراج النص من الكتب المصوّرة'
                    : 'Local Waraqa engine (13.8 MB) for scanned Arabic books',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OcrSettingsPage()),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

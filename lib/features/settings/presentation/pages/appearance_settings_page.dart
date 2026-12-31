import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';

/// 1. Appearance & Identity Subpage
class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return SettingsSubPageScaffold(
      title: s.catAppearance,
      children: [
        InsetGroupedCard(
          children: [
            SettingsChoiceTile(
              icon: Icons.language_rounded,
              iconColor: const Color(0xFF4A78A8),
              title: s.language,
              valueLabel: AppStrings.languageName(settings.localeCode),
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<String>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    for (final opt in AppStrings.supportedLanguageOptions)
                      AnchoredMenuEntry.item(
                        value: opt.code,
                        label: opt.label,
                        icon: opt.code == 'ar'
                            ? Icons.language_rounded
                            : Icons.translate_rounded,
                        selected: settings.localeCode == opt.code,
                      ),
                  ],
                );
                if (picked != null) await notifier.setLocale(picked);
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsChoiceTile(
              icon: Icons.palette_outlined,
              iconColor: theme.colorScheme.primary,
              title: s.accentColor,
              valueLabel: settings.accentChoice == AppAccentChoice.wood
                  ? s.accentWood
                  : s.accentInk,
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<AppAccentChoice>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: AppAccentChoice.wood,
                      label: s.accentWood,
                      icon: Icons.circle,
                      iconColor: AppColors.warmWood,
                      selected: settings.accentChoice == AppAccentChoice.wood,
                    ),
                    AnchoredMenuEntry.item(
                      value: AppAccentChoice.ink,
                      label: s.accentInk,
                      icon: Icons.circle,
                      iconColor: AppColors.inkBlue,
                      selected: settings.accentChoice == AppAccentChoice.ink,
                    ),
                  ],
                );
                if (picked != null) await notifier.setAccentChoice(picked);
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsToggleRow(
              icon: Icons.image_outlined,
              iconColor: const Color(0xFF5D8A68),
              title: s.showBookCovers,
              value: settings.showBookCovers,
              onChanged: notifier.setShowBookCovers,
            ),
            const Divider(height: 1, indent: 58),
            SettingsChoiceTile(
              icon: Icons.shelves,
              iconColor: const Color(0xFF8C5D3B),
              title: s.spineStyleTitle,
              valueLabel: s.spineStyleName(settings.spineStyle),
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<SpineStyle>(
                  rootContext: context,
                  anchorContext: ctx,
                  minWidth: 270,
                  maxWidth: 326,
                  headerTitle: s.spineStyleTitle,
                  entries: [
                    for (final style in SpineStyle.values)
                      AnchoredMenuEntry.item(
                        value: style,
                        label: s.spineStyleName(style),
                        subtitle: s.spineStyleDesc(style),
                        icon: Icons.book_outlined,
                        selected: settings.spineStyle == style,
                      ),
                  ],
                );
                if (picked != null) await notifier.setSpineStyle(picked);
              },
            ),
          ],
        ),
      ],
    );
  }
}

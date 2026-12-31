import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/adaptive_shell.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/settings/presentation/settings_subpages.dart';
import 'package:raff/features/stats/presentation/reading_stats_page.dart';

/// Clean Al-Ribat / Apple iOS Settings Hub:
/// - Top card: Local encrypted `.raff` backup hub + Support Raff
/// - Compact segmented App Theme switcher: Light / Dark / Auto
///   (decoupled from PDF book-page lighting inside Reading & Pages!)
/// - Calm inset-grouped category rows pushing dedicated sub-pages.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _open(BuildContext context, Widget page) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.navSettings,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFeatures: AppTheme.swashFeatures,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          AdaptiveShell.bottomClearance(context),
        ),
        children: [
          // 1. Top Local Encrypted Backup Hub + Support Card
          InsetGroupedCard(
            children: [
              InkWell(
                onTap: () => _open(context, const BackupAndSyncSettingsPage()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.shield_outlined,
                          color: theme.colorScheme.onPrimary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.localBackupHubTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.localBackupHubSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, indent: 72),
              Builder(
                builder: (btnCtx) => InkWell(
                  onTap: () =>
                      showSupportRaffPopover(context, anchorContext: btnCtx),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const SquircleIconBadge(
                          icon: Icons.favorite_rounded,
                          color: Color(0xFFE25563),
                          size: 30,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            s.supportRaff,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 2. Segmented App Theme Mode Switch (App Shell ONLY!)
          _ThemeSegmentedPill(
            selected: settings.appThemeMode,
            lightLabel: s.appThemeLight,
            darkLabel: s.appThemeDark,
            systemLabel: s.appThemeSystem,
            onSelected: notifier.setAppThemeMode,
          ),

          const SizedBox(height: 16),

          // 3. Main Category List
          InsetGroupedCard(
            children: [
              _CategoryRow(
                icon: Icons.palette_rounded,
                iconColor: const Color(0xFF5A56D6),
                title: s.catAppearance,
                subtitle: s.catAppearanceDesc,
                onTap: () => _open(context, const AppearanceSettingsPage()),
              ),
              const Divider(height: 1, indent: 64),
              _CategoryRow(
                icon: Icons.menu_book_rounded,
                iconColor: const Color(0xFF317852),
                title: s.catReading,
                subtitle: s.catReadingDesc,
                onTap: () => _open(context, const ReadingSettingsPage()),
              ),
              const Divider(height: 1, indent: 64),
              _CategoryRow(
                icon: Icons.folder_rounded,
                iconColor: const Color(0xFF8C5D3B),
                title: s.catStorage,
                subtitle: s.catStorageDesc,
                onTap: () =>
                    _open(context, const StorageAndFiltersSettingsPage()),
              ),
              const Divider(height: 1, indent: 64),
              _CategoryRow(
                icon: Icons.bar_chart_rounded,
                iconColor: const Color(0xFFC96F3B),
                title: s.isArabic ? 'إحصائيات القراءة' : 'Reading Stats',
                subtitle: s.isArabic
                    ? 'وقت القراءة، الصفحات، السلسلة، والهدف السنوي'
                    : 'Daily time, pages, streak & yearly goal',
                onTap: () => _open(context, const ReadingStatsPage()),
              ),
              const Divider(height: 1, indent: 64),
              _CategoryRow(
                icon: Icons.sync_lock_rounded,
                iconColor: const Color(0xFF3A79B8),
                title: s.catBackup,
                subtitle: s.catBackupDesc,
                onTap: () => _open(context, const BackupAndSyncSettingsPage()),
              ),
              const Divider(height: 1, indent: 64),
              _CategoryRow(
                icon: Icons.info_outline_rounded,
                iconColor: const Color(0xFF6B6560),
                title: s.catAbout,
                subtitle: s.catAboutDesc,
                onTap: () => _open(context, const AboutRaffPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeSegmentedPill extends StatelessWidget {
  const _ThemeSegmentedPill({
    required this.selected,
    required this.lightLabel,
    required this.darkLabel,
    required this.systemLabel,
    required this.onSelected,
  });

  final AppThemeMode selected;
  final String lightLabel;
  final String darkLabel;
  final String systemLabel;
  final ValueChanged<AppThemeMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final items = [
      (AppThemeMode.light, lightLabel, Icons.wb_sunny_outlined),
      (AppThemeMode.dark, darkLabel, Icons.dark_mode_outlined),
      (AppThemeMode.system, systemLabel, Icons.brightness_auto_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          for (final (mode, label, icon) in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (mode != selected) {
                    HapticFeedback.selectionClick();
                    onSelected(mode);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: mode == selected
                        ? theme.colorScheme.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: mode == selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.34 : 0.08,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 16,
                        color: mode == selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: mode == selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: mode == selected
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            SquircleIconBadge(icon: icon, color: iconColor, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

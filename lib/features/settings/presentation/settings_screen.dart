import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/reader/services/focus_mode_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _cacheBytes = 0;

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
  }

  Future<void> _loadCacheSize() async {
    final bytes = await ref.read(coverGeneratorProvider).cacheSizeBytes();
    if (mounted) setState(() => _cacheBytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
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
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 40),
        children: [
          _SectionTitle(s.appearance),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.themePalette, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  SegmentedButton<AppThemePalette>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: AppThemePalette.paper,
                        label: Text(s.modeLight),
                      ),
                      ButtonSegment(
                        value: AppThemePalette.sepia,
                        label: Text(s.modeSepia),
                      ),
                      ButtonSegment(
                        value: AppThemePalette.dark,
                        label: Text(s.modeDark),
                      ),
                    ],
                    selected: {settings.themePalette},
                    onSelectionChanged: (sel) =>
                        notifier.setThemePalette(sel.first),
                  ),
                  const SizedBox(height: 16),
                  Text(s.accentColor, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _AccentChip(
                          label: s.accentWood,
                          color: AppColors.warmWood,
                          selected:
                              settings.accentChoice == AppAccentChoice.wood,
                          onTap: () =>
                              notifier.setAccentChoice(AppAccentChoice.wood),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AccentChip(
                          label: s.accentInk,
                          color: AppColors.inkBlue,
                          selected:
                              settings.accentChoice == AppAccentChoice.ink,
                          onTap: () =>
                              notifier.setAccentChoice(AppAccentChoice.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(s.language, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: 'ar', label: Text(s.arabic)),
                      ButtonSegment(value: 'en', label: Text(s.english)),
                    ],
                    selected: {settings.localeCode},
                    onSelectionChanged: (sel) => notifier.setLocale(sel.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SectionTitle(s.storageAndPrivacy),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.sourceModeTitle, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 6),
                      RadioGroup<LibrarySourceMode>(
                        groupValue: settings.sourceMode,
                        onChanged: (v) {
                          if (v != null) notifier.setSourceMode(v);
                        },
                        child: Column(
                          children: [
                            RadioListTile<LibrarySourceMode>(
                              contentPadding: EdgeInsets.zero,
                              value: LibrarySourceMode.manual,
                              title: Text(s.sourceManual),
                              subtitle: Text(s.sourceManualDesc),
                            ),
                            RadioListTile<LibrarySourceMode>(
                              contentPadding: EdgeInsets.zero,
                              value: LibrarySourceMode.singleFolder,
                              title: Text(s.sourceSingleFolder),
                              subtitle: Text(s.sourceSingleFolderDesc),
                            ),
                            RadioListTile<LibrarySourceMode>(
                              contentPadding: EdgeInsets.zero,
                              value: LibrarySourceMode.fullDevice,
                              title: Text(s.sourceFullDevice),
                              subtitle: Text(s.sourceFullDeviceDesc),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (settings.sourceMode == LibrarySourceMode.singleFolder) ...[
                  const Divider(),
                  ListTile(
                    leading: Icon(
                      Icons.folder_outlined,
                      color: theme.colorScheme.secondary,
                    ),
                    title: Text(s.dedicatedFolderLabel),
                    subtitle: Text(
                      settings.dedicatedFolderPath ?? s.notSelected,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final path = await ref
                            .read(pdfImportServiceProvider)
                            .pickDedicatedFolder();
                        if (path != null && mounted) {
                          final res = await ref
                              .read(pdfImportServiceProvider)
                              .scanDirectory(path);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                s.booksAddedWithSkipped(
                                  res.added,
                                  res.skippedByFilter,
                                ),
                              ),
                            ),
                          );
                        }
                      },
                      child: Text(s.edit),
                    ),
                  ),
                ],
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.importModeTitle, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<BookImportMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: BookImportMode.reference,
                            label: Text(s.importModeRef),
                          ),
                          ButtonSegment(
                            value: BookImportMode.copy,
                            label: Text(s.importModeCopy),
                          ),
                        ],
                        selected: {settings.importMode},
                        onSelectionChanged: (sel) =>
                            notifier.setImportMode(sel.first),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(s.clearCoverCache),
                  subtitle: Text(
                    FileUtils.formatBytes(_cacheBytes, isArabic: s.isArabic),
                  ),
                  onTap: () async {
                    await ref.read(coverGeneratorProvider).clearCache();
                    await _loadCacheSize();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.cacheCleared)),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionTitle(s.importFilters),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(s.filterMinSize),
                  subtitle: Text(s.filterMinSizeValue(settings.filterMinSizeMb)),
                  value: settings.filterMinSizeEnabled,
                  onChanged: notifier.setFilterMinSizeEnabled,
                ),
                if (settings.filterMinSizeEnabled)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Slider(
                      min: 0.5,
                      max: 10.0,
                      divisions: 19,
                      label: '${settings.filterMinSizeMb.toStringAsFixed(1)} MB',
                      value: settings.filterMinSizeMb,
                      onChanged: notifier.setFilterMinSizeMb,
                    ),
                  ),
                const Divider(),
                SwitchListTile(
                  title: Text(s.filterMinPages),
                  subtitle: Text(s.filterMinPagesValue(settings.filterMinPages)),
                  value: settings.filterMinPagesEnabled,
                  onChanged: notifier.setFilterMinPagesEnabled,
                ),
                if (settings.filterMinPagesEnabled)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Slider(
                      min: 5,
                      max: 100,
                      divisions: 19,
                      label: '${settings.filterMinPages}',
                      value: settings.filterMinPages.toDouble(),
                      onChanged: (v) => notifier.setFilterMinPages(v.round()),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionTitle(s.readingDefaults),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(s.organicHighlights),
                  subtitle: Text(s.organicHighlightsDesc),
                  value: settings.organicHighlightsEnabled,
                  onChanged: notifier.setOrganicHighlightsEnabled,
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(s.showTopProgressStrip),
                  subtitle: Text(s.showTopProgressStripDesc),
                  value: settings.showTopProgressStrip,
                  onChanged: notifier.setShowTopProgressStrip,
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(s.keepScreenAwake),
                  value: settings.keepScreenAwake,
                  onChanged: notifier.setKeepScreenAwake,
                ),
                const Divider(),
                SwitchListTile(
                  title: Text(s.focusModeDnd),
                  subtitle: Text(s.focusModeDndDesc),
                  value: settings.focusDndEnabled,
                  onChanged: (v) async {
                    if (v && Platform.isAndroid) {
                      final granted = await FocusModeService.hasDndPermission();
                      if (!granted) {
                        await FocusModeService.openDndSettings();
                      }
                    }
                    await notifier.setFocusDndEnabled(v);
                  },
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.readingDirection,
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SegmentedButton<BookReadingDirection>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: BookReadingDirection.rtl,
                            label: Text(s.directionRtl),
                          ),
                          ButtonSegment(
                            value: BookReadingDirection.ltr,
                            label: Text(s.directionLtr),
                          ),
                        ],
                        selected: {settings.defaultReadingDirection},
                        onSelectionChanged: (sel) =>
                            notifier.setDefaultReadingDirection(sel.first),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionTitle(s.aboutApp),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const RaffLogo(size: 56, variant: RaffLogoVariant.icon),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.appName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontFeatures: AppTheme.swashFeatures,
                            ),
                          ),
                          Text('v0.0.1', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(s.aboutDescription, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Text(
                    s.futureFormatsNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 4, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

class _AccentChip extends StatelessWidget {
  const _AccentChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? color.withValues(alpha: 0.14)
              : theme.colorScheme.surfaceContainer,
          border: Border.all(
            color: selected ? color : theme.colorScheme.outline,
            width: selected ? 1.5 : 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

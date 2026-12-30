import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/settings/presentation/book_folders_page.dart';
import 'package:raff/features/settings/presentation/ocr_settings_page.dart';
import 'package:raff/features/settings/services/raff_backup_service.dart';
import 'package:url_launcher/url_launcher.dart';

const String kRaffSupportUrl = 'https://raffapp.pages.dev/#support';

Future<void> openRaffSupportSite(BuildContext context) async {
  final s = AppStrings.of(context);
  final uri = Uri.parse(kRaffSupportUrl);
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: kRaffSupportUrl));
      if (context.mounted) appSnack(context, s.linkCopied);
    }
  } catch (_) {
    await Clipboard.setData(const ClipboardData(text: kRaffSupportUrl));
    if (context.mounted) appSnack(context, s.linkCopied);
  }
}

Future<void> showSupportRaffPopover(
  BuildContext rootContext, {
  BuildContext? anchorContext,
}) => openRaffSupportSite(rootContext);

class _SettingsSubPageScaffold extends StatelessWidget {
  const _SettingsSubPageScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: children,
      ),
    );
  }
}

/// Choice row matching Raff's Telegram/iOS spring anchored menu aesthetic.
class SettingsChoiceTile extends StatelessWidget {
  const SettingsChoiceTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.valueLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String valueLabel;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Builder(
      builder: (tileCtx) => InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(tileCtx);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              SquircleIconBadge(icon: icon, color: iconColor, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        valueLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SquircleIconBadge(icon: icon, color: iconColor, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// 1. Appearance & Identity Subpage
class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return _SettingsSubPageScaffold(
      title: s.catAppearance,
      children: [
        InsetGroupedCard(
          children: [
            SettingsChoiceTile(
              icon: Icons.language_rounded,
              iconColor: const Color(0xFF4A78A8),
              title: s.language,
              valueLabel: settings.localeCode == 'ar' ? s.arabic : s.english,
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<String>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: 'ar',
                      label: s.arabic,
                      icon: Icons.language_rounded,
                      selected: settings.localeCode == 'ar',
                    ),
                    AnchoredMenuEntry.item(
                      value: 'en',
                      label: s.english,
                      icon: Icons.translate_rounded,
                      selected: settings.localeCode == 'en',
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
            _ToggleRow(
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

    return _SettingsSubPageScaffold(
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
            _ToggleRow(
              icon: Icons.screen_lock_portrait_outlined,
              iconColor: const Color(0xFF4F8A6B),
              title: s.keepScreenAwake,
              value: settings.keepScreenAwake,
              onChanged: notifier.setKeepScreenAwake,
            ),
            const Divider(height: 1, indent: 58),
            _ToggleRow(
              icon: Icons.linear_scale_rounded,
              iconColor: const Color(0xFF7B4F32),
              title: s.showTopProgressStrip,
              subtitle: s.showTopProgressStripDesc,
              value: settings.showTopProgressStrip,
              onChanged: notifier.setShowTopProgressStrip,
            ),
            const Divider(height: 1, indent: 58),
            _ToggleRow(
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

/// 3. Storage, Privacy & Import Filters Subpage
class StorageAndFiltersSettingsPage extends ConsumerStatefulWidget {
  const StorageAndFiltersSettingsPage({super.key});

  @override
  ConsumerState<StorageAndFiltersSettingsPage> createState() =>
      _StorageAndFiltersSettingsPageState();
}

class _StorageAndFiltersSettingsPageState
    extends ConsumerState<StorageAndFiltersSettingsPage> {
  int _cacheBytes = 0;
  double? _draftMinSizeMb;
  double? _draftMinPages;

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

    final minSizeValue = (_draftMinSizeMb ?? settings.filterMinSizeMb).clamp(
      0.5,
      10.0,
    );
    final minPagesValue = (_draftMinPages ?? settings.filterMinPages.toDouble())
        .clamp(5.0, 100.0);

    return _SettingsSubPageScaffold(
      title: s.catStorage,
      children: [
        InsetGroupedCard(
          children: [
            SettingsChoiceTile(
              icon: Icons.folder_copy_outlined,
              iconColor: const Color(0xFF4F7EA8),
              title: s.sourceModeTitle,
              valueLabel: switch (settings.sourceMode) {
                LibrarySourceMode.manual => s.sourceManual,
                LibrarySourceMode.singleFolder => s.sourceSingleFolder,
                LibrarySourceMode.fullDevice => s.sourceFullDevice,
              },
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<LibrarySourceMode>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: LibrarySourceMode.manual,
                      label: s.sourceManual,
                      icon: Icons.touch_app_outlined,
                      selected: settings.sourceMode == LibrarySourceMode.manual,
                    ),
                    AnchoredMenuEntry.item(
                      value: LibrarySourceMode.singleFolder,
                      label: s.sourceSingleFolder,
                      icon: Icons.folder_outlined,
                      selected:
                          settings.sourceMode == LibrarySourceMode.singleFolder,
                    ),
                    AnchoredMenuEntry.item(
                      value: LibrarySourceMode.fullDevice,
                      label: s.sourceFullDevice,
                      icon: Icons.phone_android_outlined,
                      selected:
                          settings.sourceMode == LibrarySourceMode.fullDevice,
                    ),
                  ],
                );
                if (picked != null) await notifier.setSourceMode(picked);
              },
            ),
            if (settings.sourceMode == LibrarySourceMode.singleFolder) ...[
              const Divider(height: 1, indent: 58),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    const SquircleIconBadge(
                      icon: Icons.folder_open_rounded,
                      color: Color(0xFF7B4F32),
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.dedicatedFolderLabel,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            settings.dedicatedFolderPath ?? s.notSelected,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SoftActionButton(
                      label: s.isArabic ? 'تعديل' : 'Edit',
                      tone: SoftButtonTone.secondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      onPressed: () async {
                        final path = await ref
                            .read(pdfImportServiceProvider)
                            .pickDedicatedFolder();
                        if (path != null) {
                          await notifier.setDedicatedFolder(path);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 1, indent: 58),
            ListTile(
              leading: const SquircleIconBadge(
                icon: Icons.folder_zip_outlined,
                color: Color(0xFF7B4F32),
                size: 32,
              ),
              title: Text(
                s.isArabic ? 'مجلدات الكتب' : 'Book folders',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                s.isArabic
                    ? 'تصفّح المجلدات المكتشفة ونقل ملفات PDF بينها'
                    : 'Browse detected folders and move PDFs between them',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BookFoldersPage()),
                );
              },
            ),
            const Divider(height: 1, indent: 58),
            SettingsChoiceTile(
              icon: Icons.save_outlined,
              iconColor: const Color(0xFF5D8A68),
              title: s.importModeTitle,
              valueLabel: settings.importMode == BookImportMode.reference
                  ? s.importModeRef
                  : s.importModeCopy,
              onTap: (ctx) async {
                final picked = await showAnchoredMenu<BookImportMode>(
                  rootContext: context,
                  anchorContext: ctx,
                  entries: [
                    AnchoredMenuEntry.item(
                      value: BookImportMode.reference,
                      label: s.importModeRef,
                      icon: Icons.link_rounded,
                      selected: settings.importMode == BookImportMode.reference,
                    ),
                    AnchoredMenuEntry.item(
                      value: BookImportMode.copy,
                      label: s.importModeCopy,
                      icon: Icons.copy_rounded,
                      selected: settings.importMode == BookImportMode.copy,
                    ),
                  ],
                );
                if (picked != null) await notifier.setImportMode(picked);
              },
            ),
            const Divider(height: 1, indent: 58),
            Builder(
              builder: (tileCtx) => InkWell(
                onTap: () async {
                  final ok = await showAnchoredPopover<bool>(
                    context: context,
                    anchorContext: tileCtx,
                    minWidth: 260,
                    maxWidth: 310,
                    builder: (dctx) => Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.clearCoverCache,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.isArabic
                                ? 'سيُحذف التخزين المؤقت لصور الأغلفة فقط لتوفير المساحة؛ لن تُحذف كتبك أو علاماتك أو تظليلاتك.'
                                : 'Clears cached cover thumbnails to free space. Your books, bookmarks, and highlights remain untouched.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SoftActionButton(
                                  label: s.cancel,
                                  tone: SoftButtonTone.neutral,
                                  onPressed: () => Navigator.pop(dctx, false),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SoftActionButton(
                                  label: s.clearCoverCache,
                                  filled: true,
                                  onPressed: () => Navigator.pop(dctx, true),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                  if (ok == true) {
                    await ref.read(coverGeneratorProvider).clearCache();
                    await _loadCacheSize();
                    if (context.mounted) appSnack(context, s.cacheCleared);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const SquircleIconBadge(
                        icon: Icons.cleaning_services_outlined,
                        color: Color(0xFF967554),
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.clearCoverCache,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        FileUtils.formatBytes(
                          _cacheBytes,
                          isArabic: s.isArabic,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(
            s.isArabic ? 'فلاتر استيراد الكتب' : 'Import Filters',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            _ToggleRow(
              icon: Icons.data_usage_rounded,
              iconColor: const Color(0xFF4A78A8),
              title: s.filterMinSize,
              subtitle: s.isArabic
                  ? 'أقل من ${minSizeValue.toStringAsFixed(1)} م.ب'
                  : 'Less than ${minSizeValue.toStringAsFixed(1)} MB',
              value: settings.filterMinSizeEnabled,
              onChanged: notifier.setFilterMinSizeEnabled,
            ),
            AnimatedCollapse(
              visible: settings.filterMinSizeEnabled,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Slider(
                  value: minSizeValue,
                  min: 0.5,
                  max: 10.0,
                  divisions: 19,
                  onChanged: (v) => setState(() => _draftMinSizeMb = v),
                  onChangeEnd: (v) {
                    setState(() => _draftMinSizeMb = null);
                    notifier.setFilterMinSizeMb(v);
                  },
                ),
              ),
            ),
            const Divider(height: 1, indent: 58),
            _ToggleRow(
              icon: Icons.description_outlined,
              iconColor: const Color(0xFF5D8A68),
              title: s.filterMinPages,
              subtitle: s.isArabic
                  ? 'أقل من ${minPagesValue.round()} صفحة'
                  : 'Less than ${minPagesValue.round()} pages',
              value: settings.filterMinPagesEnabled,
              onChanged: notifier.setFilterMinPagesEnabled,
            ),
            AnimatedCollapse(
              visible: settings.filterMinPagesEnabled,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Slider(
                  value: minPagesValue,
                  min: 5.0,
                  max: 100.0,
                  divisions: 19,
                  onChanged: (v) => setState(() => _draftMinPages = v),
                  onChangeEnd: (v) {
                    setState(() => _draftMinPages = null);
                    notifier.setFilterMinPages(v.round());
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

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

    return _SettingsSubPageScaffold(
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

/// 5. About Raff Subpage
class AboutRaffPage extends StatelessWidget {
  const AboutRaffPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return _SettingsSubPageScaffold(
      title: s.catAbout,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              children: [
                const RaffLogo(size: 46),
                const SizedBox(height: 8),
                Text(
                  'v0.0.2',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.aboutDescription,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
              ),
            ),
            const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.futureFormatsNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
            const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.isArabic
                    ? 'قراءة النصوص العربية أوفلاين مدعومة بمحرّك «ورقة» (ieasybooks/waraqa) برخصة Apache-2.0.'
                    : 'Offline Arabic OCR is powered by Waraqa (ieasybooks/waraqa) under the Apache-2.0 license.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Builder(
          builder: (btnCtx) => SoftActionButton(
            label: s.supportRaff,
            icon: Icons.favorite_rounded,
            filled: true,
            padding: const EdgeInsets.symmetric(vertical: 13),
            onPressed: () =>
                showSupportRaffPopover(context, anchorContext: btnCtx),
          ),
        ),
      ],
    );
  }
}

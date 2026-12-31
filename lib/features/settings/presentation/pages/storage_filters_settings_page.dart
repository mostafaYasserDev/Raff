import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/cover_generator_service.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';
import 'package:raff/features/reader/reflow/models/reflow_document.dart'
    as reflow;
import 'package:raff/features/settings/presentation/book_folders_page.dart';
import 'package:raff/features/settings/presentation/pages/settings_common_widgets.dart';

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

    return SettingsSubPageScaffold(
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
            SettingsToggleRow(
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
            SettingsToggleRow(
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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Text(
            s.isArabic ? 'صيغ الكتب المقبولة' : 'Accepted book formats',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            for (final fmt in reflow.BookFormat.values.where(
              (f) => f.isOfficialBook,
            )) ...[
              CheckboxListTile(
                dense: true,
                value: settings.enabledFormats.contains(fmt.key),
                onChanged: (_) => notifier.toggleEnabledFormat(fmt.key),
                title: Text(
                  fmt.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(switch (fmt) {
                  reflow.BookFormat.pdf =>
                    s.isArabic ? 'كتب ومراجع PDF' : 'PDF books & scans',
                  reflow.BookFormat.epub =>
                    s.isArabic
                        ? 'روايات وكتب رقمية EPUB 2/3'
                        : 'EPUB 2/3 e-books & novels',
                  reflow.BookFormat.fb2 =>
                    s.isArabic ? 'روايات FictionBook' : 'FictionBook novels',
                  reflow.BookFormat.cbz =>
                    s.isArabic
                        ? 'قصص مصوّرة ومانجا CBZ'
                        : 'Comics & manga (CBZ)',
                  _ => '',
                }, style: theme.textTheme.bodySmall),
              ),
              if (fmt != reflow.BookFormat.cbz)
                const Divider(height: 1, indent: 16),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          child: Text(
            s.isArabic
                ? 'صيغ المستندات والنصوص (اختيارية)'
                : 'Documents & text files (optional)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        InsetGroupedCard(
          children: [
            for (final fmt in reflow.BookFormat.values.where(
              (f) => !f.isOfficialBook,
            )) ...[
              CheckboxListTile(
                dense: true,
                value: settings.enabledFormats.contains(fmt.key),
                onChanged: (_) => notifier.toggleEnabledFormat(fmt.key),
                title: Text(
                  fmt.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(switch (fmt) {
                  reflow.BookFormat.docx =>
                    s.isArabic
                        ? 'ملفات Word (.docx) للقراءة فقط'
                        : 'Word (.docx) read-only',
                  reflow.BookFormat.txt =>
                    s.isArabic
                        ? 'ملفات نصّية (UTF-8 / عربي Windows-1256)'
                        : 'Plain text (UTF-8 / Arabic)',
                  reflow.BookFormat.md =>
                    s.isArabic
                        ? 'مقالات وملاحظات Markdown'
                        : 'Markdown articles & notes',
                  _ => '',
                }, style: theme.textTheme.bodySmall),
              ),
              if (fmt != reflow.BookFormat.md)
                const Divider(height: 1, indent: 16),
            ],
          ],
        ),
      ],
    );
  }
}

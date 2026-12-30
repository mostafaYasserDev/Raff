import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/library/services/pdf_import_service.dart';

/// Pure grouping helper (exposed for deterministic unit tests).
Map<String, List<Book>> groupBooksByFolder(List<Book> books) {
  final map = <String, List<Book>>{};
  for (final b in books) {
    final folder = p.dirname(b.filePath);
    map.putIfAbsent(folder, () => []).add(b);
  }
  final sortedEntries = map.entries.toList()
    ..sort((a, b) => b.value.length.compareTo(a.value.length));
  return {for (final e in sortedEntries) e.key: e.value};
}

/// Settings subpage listing every folder containing indexed PDF books,
/// with quick scan, default-folder selection, folder browsing, and safe
/// physical PDF move between folders.
class BookFoldersPage extends ConsumerWidget {
  const BookFoldersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final booksAsync = ref.watch(allBooksProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.isArabic ? 'مجلدات الكتب' : 'Book folders',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (books) {
          final grouped = groupBooksByFolder(books);
          if (grouped.isEmpty) {
            return Center(
              child: Text(
                s.isArabic
                    ? 'لا توجد مجلدات كتب مفهرسة بعد'
                    : 'No indexed book folders yet',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }

          final folders = grouped.keys.toList(growable: false);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              InsetGroupedCard(
                children: [
                  for (var i = 0; i < folders.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 60),
                    _FolderRow(
                      folderPath: folders[i],
                      books: grouped[folders[i]]!,
                      allFolders: folders,
                      isDefault: settings.dedicatedFolderPath == folders[i],
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FolderRow extends ConsumerWidget {
  const _FolderRow({
    required this.folderPath,
    required this.books,
    required this.allFolders,
    required this.isDefault,
  });

  final String folderPath;
  final List<Book> books;
  final List<String> allFolders;
  final bool isDefault;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final name = p.basename(folderPath).isEmpty
        ? folderPath
        : p.basename(folderPath);

    return ListTile(
      leading: SquircleIconBadge(
        icon: isDefault ? Icons.folder_special_rounded : Icons.folder_rounded,
        color: isDefault ? theme.colorScheme.primary : const Color(0xFF8C5D3B),
        size: 36,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${books.length}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      subtitle: Text(
        folderPath,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Builder(
        builder: (btnCtx) => IconButton(
          icon: const Icon(Icons.more_horiz_rounded),
          onPressed: () async {
            final action = await showAnchoredMenu<String>(
              rootContext: context,
              anchorContext: btnCtx,
              headerTitle: name,
              entries: [
                AnchoredMenuEntry.item(
                  value: 'scan',
                  label: s.scanNow,
                  icon: Icons.refresh_rounded,
                  iconColor: theme.colorScheme.primary,
                ),
                AnchoredMenuEntry.item(
                  value: 'default',
                  label: s.isArabic
                      ? 'تعيين كمجلد افتراضي'
                      : 'Set as default folder',
                  icon: Icons.folder_special_outlined,
                  iconColor: const Color(0xFF4F8A6B),
                ),
              ],
            );
            if (action == 'scan') {
              final res = await ref
                  .read(pdfImportServiceProvider)
                  .scanDirectory(folderPath);
              if (context.mounted) {
                appSnack(
                  context,
                  s.isArabic
                      ? 'تم الفحص — أُضيف ${res.added} كتاب'
                      : 'Scanned — ${res.added} added',
                );
              }
            } else if (action == 'default') {
              final notifier = ref.read(settingsProvider.notifier);
              await notifier.setDedicatedFolder(folderPath);
              await notifier.setSourceMode(LibrarySourceMode.singleFolder);
              if (context.mounted) {
                appSnack(
                  context,
                  s.isArabic
                      ? 'تم تعيين «$name» كمجلد افتراضي'
                      : 'Set "$name" as default folder',
                );
              }
            }
          },
        ),
      ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => _FolderBooksPage(
              folderPath: folderPath,
              allFolders: allFolders,
            ),
          ),
        );
      },
    );
  }
}

class _FolderBooksPage extends ConsumerWidget {
  const _FolderBooksPage({required this.folderPath, required this.allFolders});

  final String folderPath;
  final List<String> allFolders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final name = p.basename(folderPath).isEmpty
        ? folderPath
        : p.basename(folderPath);
    final booksAsync = ref.watch(allBooksProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          name,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (allBooks) {
          final books = allBooks
              .where((b) => p.dirname(b.filePath) == folderPath)
              .toList(growable: false);
          if (books.isEmpty) {
            return Center(
              child: Text(
                s.isArabic ? 'المجلد فارغ الآن' : 'Folder is now empty',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }

          final otherFolders = allFolders
              .where((f) => f != folderPath)
              .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              InsetGroupedCard(
                children: [
                  for (var i = 0; i < books.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 56),
                    _FolderBookRow(book: books[i], otherFolders: otherFolders),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FolderBookRow extends ConsumerWidget {
  const _FolderBookRow({required this.book, required this.otherFolders});

  final Book book;
  final List<String> otherFolders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return ListTile(
      leading: const SquircleIconBadge(
        icon: Icons.picture_as_pdf_outlined,
        color: Color(0xFF7B4F32),
        size: 32,
      ),
      title: Text(
        book.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: book.pageCount > 0
          ? Text(
              s.pageOf(book.lastPage, book.pageCount),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Builder(
        builder: (btnCtx) => SoftActionButton(
          label: s.isArabic ? 'نقل' : 'Move',
          icon: Icons.drive_file_move_outlined,
          tone: SoftButtonTone.secondary,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          onPressed: () async {
            final chosen = await showAnchoredMenu<String>(
              rootContext: context,
              anchorContext: btnCtx,
              minWidth: 240,
              maxWidth: 310,
              headerTitle: s.isArabic ? 'نقل إلى مجلد' : 'Move to folder',
              entries: [
                for (final f in otherFolders)
                  AnchoredMenuEntry.item(
                    value: f,
                    label: p.basename(f).isEmpty ? f : p.basename(f),
                    subtitle: f,
                    icon: Icons.folder_outlined,
                  ),
                if (otherFolders.isNotEmpty) const AnchoredMenuEntry.divider(),
                AnchoredMenuEntry.item(
                  value: '__pick__',
                  label: s.isArabic ? 'اختيار مجلد آخر...' : 'Choose folder...',
                  icon: Icons.create_new_folder_outlined,
                  iconColor: theme.colorScheme.primary,
                ),
              ],
            );
            if (chosen == null || !context.mounted) return;
            String? dest = chosen;
            if (chosen == '__pick__') {
              dest = await ref
                  .read(pdfImportServiceProvider)
                  .pickDedicatedFolder();
              if (dest == null || !context.mounted) return;
            }
            try {
              final movedPath = await ref
                  .read(pdfImportServiceProvider)
                  .moveBookToFolder(book, dest);
              if (context.mounted && movedPath != null) {
                appSnack(
                  context,
                  s.isArabic
                      ? 'تم نقل «${book.title}» إلى «${p.basename(dest)}»'
                      : 'Moved "${book.title}" to "${p.basename(dest)}"',
                );
              }
            } on FileSystemException {
              if (context.mounted) {
                appSnack(
                  context,
                  s.isArabic
                      ? 'يوجد ملف بنفس الاسم داخل المجلد المحدّد'
                      : 'A file with the same name already exists there',
                  isError: true,
                );
              }
            } catch (e) {
              if (context.mounted) appSnack(context, '$e', isError: true);
            }
          },
        ),
      ),
    );
  }
}

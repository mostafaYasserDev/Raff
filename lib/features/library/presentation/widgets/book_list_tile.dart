import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';

class BookListTile extends StatelessWidget {
  const BookListTile({
    super.key,
    required this.book,
    required this.onTap,
    required this.onMorePressed,
    this.onLongPress,
    this.selectionMode = false,
    this.isSelected = false,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onMorePressed;
  final VoidCallback? onLongPress;
  final bool selectionMode;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final progress = bookProgressRatio(book);

    return RepaintBoundary(
      child: Material(
        color: isSelected
            ? theme.colorScheme.primary.withValues(alpha: 0.08)
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress ?? onMorePressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline.withValues(alpha: 0.7),
                width: isSelected ? 1.5 : 0.8,
              ),
            ),
            child: Row(
              children: [
                if (selectionMode) ...[
                  Checkbox(
                    value: isSelected,
                    onChanged: (_) => onTap(),
                  ),
                  const SizedBox(width: 4),
                ],
                SizedBox(
                  width: 48,
                  child: BookCoverImage(
                    title: book.title,
                    coverPath: book.coverPath,
                    borderRadius: 7,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (book.pageCount > 0) s.pagesCount(book.pageCount),
                          if (book.fileSizeBytes > 0)
                            FileUtils.formatBytes(
                              book.fileSizeBytes,
                              isArabic: s.isArabic,
                            ),
                        ].join(' • '),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3.5,
                          backgroundColor:
                              theme.colorScheme.outline.withValues(alpha: 0.45),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!selectionMode)
                  IconButton(
                    onPressed: onMorePressed,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

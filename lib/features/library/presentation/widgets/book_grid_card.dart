import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';

class BookGridCard extends StatelessWidget {
  const BookGridCard({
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
    final percent = (progress * 100).round();

    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress ?? onMorePressed,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: isSelected
                          ? Border.all(
                              color: theme.colorScheme.primary,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: BookCoverImage(
                      title: book.title,
                      coverPath: book.coverPath,
                      borderRadius: isSelected ? 10 : 12,
                    ),
                  ),
                  if (selectionMode)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  if (book.isFavorite && !selectionMode)
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          size: 13,
                          color: Color(0xFFFFD1A9),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
                if (!selectionMode)
                  InkWell(
                    onTap: onMorePressed,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.more_vert_rounded,
                        size: 17,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor:
                          theme.colorScheme.outline.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        percent >= 100
                            ? theme.colorScheme.secondary
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  percent >= 100
                      ? s.completed
                      : (book.pageCount > 0 ? '$percent%' : 'PDF'),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

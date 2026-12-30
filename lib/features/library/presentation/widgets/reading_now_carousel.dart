import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';

/// Clean full-width "Reading Now" carousel for up to the last 6 opened books.
/// Zero awkward clipped slivers — swipe smoothly or tap the subtle ‹ › arrows.
class ReadingNowCarousel extends StatefulWidget {
  const ReadingNowCarousel({
    super.key,
    required this.books,
    required this.onOpenBook,
  });

  final List<Book> books;
  final ValueChanged<Book> onOpenBook;

  @override
  State<ReadingNowCarousel> createState() => _ReadingNowCarouselState();
}

class _ReadingNowCarouselState extends State<ReadingNowCarousel> {
  late PageController _controller;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 1.0);
  }

  @override
  void didUpdateWidget(covariant ReadingNowCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldHead = oldWidget.books.isEmpty ? null : oldWidget.books.first.id;
    final newHead = widget.books.isEmpty ? null : widget.books.first.id;
    if (oldHead != newHead || _activeIndex >= widget.books.length) {
      _activeIndex = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.books.length) return;
    _controller.animateToPage(
      index,
      duration: AppDesignTokens.normal,
      curve: AppDesignTokens.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final books = widget.books;
    if (books.isEmpty) return const SizedBox.shrink();

    final isSingle = books.length == 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Text(
                s.readingNow,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.swashFeatures,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (!isSingle) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_activeIndex + 1} / ${books.length}',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const Spacer(),
                _NavMiniButton(
                  icon: Icons.chevron_left_rounded,
                  enabled: _activeIndex > 0,
                  onTap: () => _goTo(_activeIndex - 1),
                ),
                const SizedBox(width: 5),
                _NavMiniButton(
                  icon: Icons.chevron_right_rounded,
                  enabled: _activeIndex < books.length - 1,
                  onTap: () => _goTo(_activeIndex + 1),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height:
              (100 *
                      MediaQuery.textScalerOf(context)
                          .scale(1.0)
                          .clamp(1.0, 1.5))
                  .roundToDouble(),
          child: isSingle
              ? _ReadingNowSlide(
                  book: books.first,
                  onTap: () => widget.onOpenBook(books.first),
                )
              : PageView.builder(
                  controller: _controller,
                  itemCount: books.length,
                  onPageChanged: (index) {
                    setState(() => _activeIndex = index);
                  },
                  itemBuilder: (context, index) {
                    final book = books[index];
                    return _ReadingNowSlide(
                      book: book,
                      onTap: () => widget.onOpenBook(book),
                    );
                  },
                ),
        ),
        if (!isSingle) ...[
          const SizedBox(height: 8),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < books.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _goTo(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2.5,
                      ),
                      child: AnimatedContainer(
                        duration: AppDesignTokens.fast,
                        curve: AppDesignTokens.easeOut,
                        width: i == _activeIndex ? 16 : 5.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: i == _activeIndex
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline.withValues(
                                  alpha: 0.52,
                                ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NavMiniButton extends StatelessWidget {
  const _NavMiniButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: enabled ? onTap : null,
      scale: 0.88,
      child: AnimatedOpacity(
        duration: AppDesignTokens.fast,
        opacity: enabled ? 1.0 : 0.32,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppDesignTokens.subtleBorder(theme),
              width: 0.7,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ReadingNowSlide extends StatelessWidget {
  const _ReadingNowSlide({required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final progress = bookProgressRatio(book);
    final percent = (progress * 100).round();

    return PressableScale(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppDesignTokens.subtleBorder(theme),
            width: 0.85,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                  width: 0.7,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: BookCoverImage(
                  title: book.title,
                  coverPath: book.coverPath,
                  borderRadius: 0,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.22,
                      fontSize: 13.5,
                      fontFeatures: AppTheme.swashFeatures,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (book.pageCount > 0)
                        Flexible(
                          child: Text(
                            s.pageShortOf(book.lastPage, book.pageCount),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        percent >= 100 ? s.completed : '$percent%',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3.5,
                      backgroundColor: theme.colorScheme.primary.withValues(
                        alpha: 0.13,
                      ),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        percent >= 100
                            ? theme.colorScheme.secondary
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.arrow_forward_ios_rounded,
                size: 11.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

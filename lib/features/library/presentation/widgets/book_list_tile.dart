import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/utils/file_utils.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';

class BookListTile extends StatelessWidget {
  const BookListTile({
    super.key,
    required this.book,
    required this.onTap,
    required this.onMorePressed,
    this.onMoreAnchorPressed,
    this.onLongPress,
    this.selectionMode = false,
    this.isSelected = false,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onMorePressed;
  final ValueChanged<BuildContext>? onMoreAnchorPressed;
  final VoidCallback? onLongPress;
  final bool selectionMode;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final progress = bookProgressRatio(book);
    final percent = (progress * 100).round();
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: AppDesignTokens.fast,
        curve: AppDesignTokens.easeOut,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.08)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusCard),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : AppDesignTokens.subtleBorder(theme),
            width: isSelected ? 1.5 : 0.85,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: PressableScale(
                onTap: onTap,
                onLongPress: onLongPress ?? onMorePressed,
                scale: 0.985,
                child: Row(
                  children: [
                    AnimatedCollapse(
                      visible: selectionMode,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10),
                        child: CircularCheckToggle(
                          selected: isSelected,
                          onTap: onTap,
                        ),
                      ),
                    ),
                    // Flat 2D cover thumbnail with hairline spine crease
                    SizedBox(
                      width: 48,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Stack(
                          children: [
                            BookCoverImage(
                              title: book.title,
                              coverPath: book.coverPath,
                              borderRadius: 6,
                              showSpine: false,
                            ),
                            Positioned.fill(
                              child: Align(
                                alignment: isRtl
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  width: 5,
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.22 : 0.10,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  book.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (book.isFavorite) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.bookmark_rounded,
                                  size: 15,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (book.pageCount > 0)
                                s.pagesCount(book.pageCount),
                              if (book.fileSizeBytes > 0)
                                FileUtils.formatBytes(
                                  book.fileSizeBytes,
                                  isArabic: s.isArabic,
                                ),
                            ].join(' • '),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 3.2,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  alignment: AlignmentDirectional.centerStart,
                                  child: FractionallySizedBox(
                                    widthFactor: progress.clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: percent >= 100
                                            ? theme.colorScheme.secondary
                                            : theme.colorScheme.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                percent >= 100 ? s.completed : '$percent%',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!selectionMode) ...[
              const SizedBox(width: 8),
              _ListMoreButton(
                onPressed: (moreCtx) {
                  if (onMoreAnchorPressed != null) {
                    onMoreAnchorPressed!(moreCtx);
                  } else {
                    onMorePressed();
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ListMoreButton extends StatefulWidget {
  const _ListMoreButton({required this.onPressed});
  final ValueChanged<BuildContext> onPressed;

  @override
  State<_ListMoreButton> createState() => _ListMoreButtonState();
}

class _ListMoreButtonState extends State<_ListMoreButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.lightImpact();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () => widget.onPressed(context),
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 95),
          curve: AppDesignTokens.springOut,
          child: AnimatedContainer(
            duration: AppDesignTokens.fast,
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _pressed
                  ? theme.colorScheme.primary.withValues(
                      alpha: isDark ? 0.24 : 0.16,
                    )
                  : (_hovered
                        ? theme.colorScheme.surfaceContainerHigh
                        : theme.colorScheme.surfaceContainer),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _pressed || _hovered
                    ? theme.colorScheme.primary.withValues(alpha: 0.35)
                    : AppDesignTokens.subtleBorder(theme),
                width: 0.8,
              ),
            ),
            child: Icon(
              Icons.more_horiz_rounded,
              color: _pressed
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}

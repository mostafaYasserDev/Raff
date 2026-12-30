import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/widgets/book_cover_image.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/database/app_database.dart';
import 'package:raff/features/library/controllers/library_controller.dart';

/// Clean, balanced, museum-grade book card for the Library grid:
/// - Rounded cover with subtle hairline border & quiet grounded feel
/// - Independent floating `...` button in the cover corner with
///   [HapticFeedback.lightImpact] & hover/press highlight (never shrinks card!)
/// - Clean Arabic/English page counter (`ص 1 من 209`) with ZERO RTL reversal
/// - Minimal progress pill shown only when the user has meaningfully started reading
class BookGridCard extends StatelessWidget {
  const BookGridCard({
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

    final subtitleText = percent >= 100
        ? s.completed
        : (book.pageCount > 0
              ? s.pageShortOf(book.lastPage, book.pageCount)
              : 'PDF');

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Cover ─────────────────────────────────────────────────────────
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                PressableScale(
                  onTap: onTap,
                  onLongPress: onLongPress ?? onMorePressed,
                  scale: 0.968,
                  child: AnimatedContainer(
                    duration: AppDesignTokens.fast,
                    curve: AppDesignTokens.easeOut,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: isSelected
                          ? Border.all(
                              color: theme.colorScheme.primary,
                              width: 2.0,
                            )
                          : Border.all(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.34 : 0.09,
                              ),
                              width: 0.75,
                            ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.24 : 0.07,
                          ),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(isSelected ? 8 : 9),
                      child: BookCoverImage(
                        title: book.title,
                        coverPath: book.coverPath,
                        borderRadius: 0,
                      ),
                    ),
                  ),
                ),

                // Isolated tactile `...` button in top-end corner of cover
                if (!selectionMode)
                  PositionedDirectional(
                    top: 5,
                    end: 5,
                    child: _CoverMoreButton(
                      onPressed: (btnCtx) {
                        if (onMoreAnchorPressed != null) {
                          onMoreAnchorPressed!(btnCtx);
                        } else {
                          onMorePressed();
                        }
                      },
                    ),
                  ),

                // Favorite heart badge in top-start corner of cover
                if (book.isFavorite && !selectionMode)
                  PositionedDirectional(
                    top: 5,
                    start: 5,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.52),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        size: 11.5,
                        color: Color(0xFFFFD1A9),
                      ),
                    ),
                  ),

                // Quiet progress pill only when started (avoids noisy 1px specks)
                if (!selectionMode && percent >= 2)
                  PositionedDirectional(
                    bottom: 5,
                    start: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.64),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        percent >= 100 ? s.completed : '$percent%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                // Multi-select circular toggle
                if (selectionMode)
                  PositionedDirectional(
                    top: 7,
                    start: 7,
                    child: CircularCheckToggle(
                      selected: isSelected,
                      overlayStyle: true,
                      size: 24,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // ── Clean Editorial Title + Natural Page Label ────────────────────
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Independent tactile circular `...` button overlaid cleanly on the cover corner
/// with explicit [HapticFeedback.lightImpact] and hover/pressed visual state.
class _CoverMoreButton extends StatefulWidget {
  const _CoverMoreButton({required this.onPressed});
  final ValueChanged<BuildContext> onPressed;

  @override
  State<_CoverMoreButton> createState() => _CoverMoreButtonState();
}

class _CoverMoreButtonState extends State<_CoverMoreButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _pressed
        ? Colors.black.withValues(alpha: 0.78)
        : (_hovered
              ? Colors.black.withValues(alpha: 0.64)
              : Colors.black.withValues(alpha: 0.46));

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
          scale: _pressed ? 0.86 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: AppDesignTokens.springOut,
          child: AnimatedContainer(
            duration: AppDesignTokens.fast,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: _hovered ? 0.44 : 0.24),
                width: 0.75,
              ),
            ),
            child: const Icon(
              Icons.more_horiz_rounded,
              size: 14.5,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

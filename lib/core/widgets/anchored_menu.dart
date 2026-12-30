import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';

/// Describes a single row or separator inside [showAnchoredMenu].
class AnchoredMenuEntry<T> {
  const AnchoredMenuEntry.item({
    required this.value,
    required this.label,
    required this.icon,
    this.subtitle,
    this.selected = false,
    this.isDestructive = false,
    this.iconColor,
    this.trailing,
  }) : isDivider = false;

  const AnchoredMenuEntry.divider()
    : isDivider = true,
      value = null,
      label = '',
      icon = Icons.remove,
      subtitle = null,
      selected = false,
      isDestructive = false,
      iconColor = null,
      trailing = null;

  final bool isDivider;
  final T? value;
  final String label;
  final String? subtitle;
  final IconData icon;
  final bool selected;
  final bool isDestructive;
  final Color? iconColor;
  final Widget? trailing;
}

/// Shows a sleek Telegram/Apple iOS floating popover card that springs out
/// directly from [anchorContext] (or [anchorRect]), with smart RTL/LTR
/// viewport clamping and keyboard inset awareness.
///
/// If neither [anchorContext] nor [anchorRect] is provided, the popover
/// springs gracefully from the center of the screen.
Future<T?> showAnchoredPopover<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  BuildContext? anchorContext,
  Rect? anchorRect,
  double minWidth = 220,
  double maxWidth = 310,
  double? maxHeight,
  bool enableHaptics = true,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final overlayBox = overlay.context.findRenderObject() as RenderBox?;
  Rect? resolvedRect = anchorRect;

  if (resolvedRect == null && anchorContext != null && overlayBox != null) {
    final targetBox = anchorContext.findRenderObject() as RenderBox?;
    if (targetBox != null && targetBox.hasSize) {
      final topLeft = targetBox.localToGlobal(
        Offset.zero,
        ancestor: overlayBox,
      );
      resolvedRect = topLeft & targetBox.size;
    }
  }

  if (enableHaptics) {
    HapticFeedback.selectionClick();
  }

  final isDark = Theme.of(context).brightness == Brightness.dark;
  final barrierColor = isDark
      ? Colors.black.withValues(alpha: 0.36)
      : Colors.black.withValues(alpha: 0.14);

  return Navigator.of(context, rootNavigator: true).push<T>(
    _AnchoredPopoverRoute<T>(
      anchorRect: resolvedRect,
      minWidth: minWidth,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      barrierColor: barrierColor,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: builder,
    ),
  );
}

/// Convenience helper for displaying a list of crisp action rows springing
/// directly out of the tapped button (e.g. book `...`, shelf pill, sort icon).
Future<T?> showAnchoredMenu<T>({
  required BuildContext anchorContext,
  required List<AnchoredMenuEntry<T>> entries,
  BuildContext? rootContext,
  String? headerTitle,
  String? headerSubtitle,
  Widget? customHeader,
  double minWidth = 224,
  double maxWidth = 276,
}) {
  final ctx = rootContext ?? anchorContext;
  final theme = Theme.of(ctx);

  return showAnchoredPopover<T>(
    context: ctx,
    anchorContext: anchorContext,
    minWidth: minWidth,
    maxWidth: maxWidth,
    builder: (popCtx) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (headerTitle != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headerTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (headerSubtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      headerSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 0.7,
              color: theme.colorScheme.outline.withValues(alpha: 0.5),
            ),
          ],
          if (customHeader != null) ...[
            customHeader,
            Divider(
              height: 1,
              thickness: 0.7,
              color: theme.colorScheme.outline.withValues(alpha: 0.5),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in entries)
                  if (entry.isDivider)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 12,
                      ),
                      child: Divider(
                        height: 1,
                        thickness: 0.7,
                        color: theme.colorScheme.outline.withValues(
                          alpha: 0.45,
                        ),
                      ),
                    )
                  else
                    _AnchoredMenuRow<T>(
                      entry: entry,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(popCtx).pop(entry.value);
                      },
                    ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _AnchoredMenuRow<T> extends StatelessWidget {
  const _AnchoredMenuRow({required this.entry, required this.onTap});

  final AnchoredMenuEntry<T> entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor =
        entry.iconColor ??
        (entry.isDestructive
            ? theme.colorScheme.error
            : (entry.selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant));

    final titleColor = entry.isDestructive
        ? AppDesignTokens.softDestructiveFg(theme)
        : (entry.selected
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurface);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      child: PressableScale(
        scale: 0.972,
        enableHaptics: false,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            splashColor: entry.isDestructive
                ? AppDesignTokens.softDestructiveBg(theme)
                : theme.colorScheme.primary.withValues(alpha: 0.08),
            highlightColor: entry.isDestructive
                ? AppDesignTokens.softDestructiveBg(theme)
                : theme.colorScheme.primary.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
              child: Row(
                children: [
                  SquircleIconBadge(
                    icon: entry.icon,
                    color: accentColor,
                    size: 30,
                    iconSize: 16.5,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: titleColor,
                            fontWeight: entry.selected || entry.isDestructive
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 13.5,
                          ),
                        ),
                        if (entry.subtitle != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            entry.subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (entry.trailing != null) ...[
                    const SizedBox(width: 8),
                    entry.trailing!,
                  ] else if (entry.selected) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnchoredPopoverRoute<T> extends PopupRoute<T> {
  _AnchoredPopoverRoute({
    required this.anchorRect,
    required this.minWidth,
    required this.maxWidth,
    required this.maxHeight,
    required this.barrierColor,
    required this.barrierLabel,
    required this.builder,
  });

  final Rect? anchorRect;
  final double minWidth;
  final double maxWidth;
  final double? maxHeight;
  @override
  final Color barrierColor;
  @override
  final String barrierLabel;
  final WidgetBuilder builder;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 230);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 145);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final disableAnim = media.disableAnimations;

    final safePadding = media.padding;
    final viewInsets = media.viewInsets;
    final screen = media.size;
    final availWidth = screen.width - 24;
    final clampedMaxW = math.min(maxWidth, availWidth);
    final clampedMinW = math.min(minWidth, clampedMaxW);

    final bottomLimit =
        screen.height - math.max(safePadding.bottom, viewInsets.bottom) - 12;
    final topLimit = safePadding.top + 12;
    final availHeight = math.max(120.0, bottomLimit - topLimit);
    final resolvedMaxH = maxHeight != null
        ? math.min(maxHeight!, availHeight)
        : availHeight;

    final rect = anchorRect;
    final bool showBelow;
    final bool alignEnd;
    if (rect == null) {
      showBelow = true;
      alignEnd = false;
    } else {
      final spaceBelow = bottomLimit - rect.bottom;
      final spaceAbove = rect.top - topLimit;
      showBelow = spaceBelow >= 210 || spaceBelow >= spaceAbove;
      final centerX = rect.center.dx;
      alignEnd = isRtl
          ? centerX < screen.width * 0.55
          : centerX > screen.width * 0.45;
    }

    final scaleOrigin = rect == null
        ? Alignment.center
        : Alignment(
            alignEnd ? (isRtl ? -0.92 : 0.92) : (isRtl ? 0.92 : -0.92),
            showBelow ? -0.92 : 0.92,
          );

    final scaleAnim = disableAnim
        ? const AlwaysStoppedAnimation<double>(1.0)
        : CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic,
          ).drive(Tween<double>(begin: 0.80, end: 1.0));

    final fadeAnim = disableAnim
        ? const AlwaysStoppedAnimation<double>(1.0)
        : CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeIn,
          );

    final card = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: clampedMinW,
        maxWidth: clampedMaxW,
        maxHeight: resolvedMaxH,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.44 : 0.14),
              blurRadius: 28,
              spreadRadius: -2,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppDesignTokens.subtleBorder(theme),
                width: 0.85,
              ),
            ),
            child: SingleChildScrollView(child: builder(context)),
          ),
        ),
      ),
    );

    final animatedCard = FadeTransition(
      opacity: fadeAnim,
      child: ScaleTransition(
        scale: scaleAnim,
        alignment: scaleOrigin,
        child: card,
      ),
    );

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: CustomSingleChildLayout(
          delegate: _AnchoredPositionDelegate(
            anchorRect: rect,
            screenSize: screen,
            topLimit: topLimit,
            // Padding above already subtracted viewInsets.bottom, so the visible
            // bottom limit inside this layout is simply screen.height - viewInsets.bottom - safePad - 12
            bottomLimit: math.max(topLimit + 120.0, bottomLimit),
            showBelow: showBelow,
            alignEnd: alignEnd,
            isRtl: isRtl,
          ),
          child: animatedCard,
        ),
      ),
    );
  }
}

class _AnchoredPositionDelegate extends SingleChildLayoutDelegate {
  _AnchoredPositionDelegate({
    required this.anchorRect,
    required this.screenSize,
    required this.topLimit,
    required this.bottomLimit,
    required this.showBelow,
    required this.alignEnd,
    required this.isRtl,
  });

  final Rect? anchorRect;
  final Size screenSize;
  final double topLimit;
  final double bottomLimit;
  final bool showBelow;
  final bool alignEnd;
  final bool isRtl;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints(
      maxWidth: math.max(0, constraints.maxWidth - 24),
      maxHeight: math.max(0, bottomLimit - topLimit),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final rect = anchorRect;
    if (rect == null) {
      return Offset(
        (size.width - childSize.width) / 2,
        math.max(topLimit, (size.height - childSize.height) / 2),
      );
    }

    const gap = 8.0;
    const edgePad = 12.0;

    double dx;
    if (alignEnd) {
      dx = isRtl ? rect.left : rect.right - childSize.width;
    } else {
      dx = isRtl ? rect.right - childSize.width : rect.left;
    }
    dx = dx.clamp(
      edgePad,
      math.max(edgePad, size.width - childSize.width - edgePad),
    );

    double dy = showBelow
        ? rect.bottom + gap
        : rect.top - childSize.height - gap;
    dy = dy.clamp(topLimit, math.max(topLimit, bottomLimit - childSize.height));

    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(covariant _AnchoredPositionDelegate old) {
    return old.anchorRect != anchorRect ||
        old.screenSize != screenSize ||
        old.topLimit != topLimit ||
        old.bottomLimit != bottomLimit ||
        old.showBelow != showBelow ||
        old.alignEnd != alignEnd ||
        old.isRtl != isRtl;
  }
}

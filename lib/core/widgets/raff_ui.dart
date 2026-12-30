import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/anchored_menu.dart';
import 'package:raff/core/widgets/motion_widgets.dart';

export 'package:raff/core/widgets/anchored_menu.dart';

/// Soft iOS/Telegram inset-grouped card container with subtle hairline border
/// and rounded corners.
class InsetGroupedCard extends StatelessWidget {
  const InsetGroupedCard({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.borderRadius = AppDesignTokens.radiusCard,
    this.dividerIndent = 56,
    this.addDividers = false,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double borderRadius;
  final double dividerIndent;
  final bool addDividers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (addDividers && i < children.length - 1) {
        items.add(
          Divider(
            height: 1,
            thickness: 0.7,
            indent: dividerIndent,
            endIndent: 14,
            color: theme.colorScheme.outline.withValues(alpha: 0.55),
          ),
        );
      }
    }

    return Material(
      color: color ?? theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(borderRadius),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: borderColor ?? AppDesignTokens.subtleBorder(theme),
            width: 0.85,
          ),
        ),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          ),
        ),
      ),
    );
  }
}

/// Clean row tile designed to sit inside an [InsetGroupedCard].
class InsetGroupedTile extends StatelessWidget {
  const InsetGroupedTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.isDestructive = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isDestructive;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleColor = isDestructive
        ? AppDesignTokens.softDestructiveFg(theme)
        : theme.colorScheme.onSurface;

    final row = Padding(
      padding: padding,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: theme.textTheme.titleSmall!.copyWith(
                    color: titleColor,
                    fontWeight: FontWeight.w600,
                  ),
                  child: title,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  DefaultTextStyle.merge(
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    child: subtitle!,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );

    if (onTap == null && onLongPress == null) return row;

    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!.call();
            },
      onLongPress: onLongPress,
      splashColor: isDestructive
          ? AppDesignTokens.softDestructiveBg(theme)
          : theme.colorScheme.primary.withValues(alpha: 0.08),
      highlightColor: isDestructive
          ? AppDesignTokens.softDestructiveBg(theme)
          : theme.colorScheme.primary.withValues(alpha: 0.05),
      child: row,
    );
  }
}

/// Soft squircle badge container for icons (Telegram / iOS Settings aesthetic).
class SquircleIconBadge extends StatelessWidget {
  const SquircleIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 34,
    this.iconSize = 18,
    this.isFilled = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final bool isFilled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isFilled
        ? color
        : AppDesignTokens.badgeBg(color, isDark: isDark);
    final fg = isFilled
        ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
              ? Colors.white
              : const Color(0xFF161311))
        : color;

    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size * 0.30),
        ),
      ),
      child: Center(
        child: Icon(icon, size: iconSize, color: fg),
      ),
    );
  }
}

/// Smooth pill filter/action chip replacing sharp Material ChoiceChip/ActionChip.
class SelectablePill extends StatelessWidget {
  const SelectablePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.icon,
    this.badgeText,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = selected
        ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.24 : 0.14)
        : theme.colorScheme.surfaceContainer;
    final border = selected
        ? theme.colorScheme.primary.withValues(alpha: 0.55)
        : AppDesignTokens.subtleBorder(theme);
    final fg = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;

    return PressableScale(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: 0.95,
      child: AnimatedContainer(
        duration: AppDesignTokens.fast,
        curve: AppDesignTokens.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusPill),
          border: Border.all(color: border, width: selected ? 1.1 : 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12.2,
                ),
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 5),
              Text(
                badgeText!,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: fg.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum SoftButtonTone { primary, secondary, destructive, neutral }

/// Calm, low-glare button replacing harsh ElevatedButton/FilledButton colors.
class SoftActionButton extends StatelessWidget {
  const SoftActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = SoftButtonTone.primary,
    this.filled = false,
    this.expand = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SoftButtonTone tone;
  final bool filled;
  final bool expand;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onPressed != null;

    final Color accent;
    switch (tone) {
      case SoftButtonTone.primary:
        accent = theme.colorScheme.primary;
      case SoftButtonTone.secondary:
        accent = theme.colorScheme.secondary;
      case SoftButtonTone.destructive:
        accent = theme.colorScheme.error;
      case SoftButtonTone.neutral:
        accent = theme.colorScheme.onSurfaceVariant;
    }

    final bg = filled
        ? accent
        : (tone == SoftButtonTone.neutral
              ? theme.colorScheme.surfaceContainer
              : accent.withValues(alpha: isDark ? 0.18 : 0.12));
    final fg = filled
        ? (ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
              ? Colors.white
              : const Color(0xFF161311))
        : (tone == SoftButtonTone.neutral
              ? theme.colorScheme.onSurface
              : accent);

    final button = PressableScale(
      onTap: enabled ? onPressed : null,
      scale: 0.96,
      child: AnimatedOpacity(
        duration: AppDesignTokens.fast,
        opacity: enabled ? 1.0 : 0.48,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(13),
            border: filled
                ? null
                : Border.all(
                    color: tone == SoftButtonTone.neutral
                        ? AppDesignTokens.subtleBorder(theme)
                        : accent.withValues(alpha: 0.22),
                    width: 0.85,
                  ),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Circular animated check toggle replacing square Material [Checkbox].
class CircularCheckToggle extends StatelessWidget {
  const CircularCheckToggle({
    super.key,
    required this.selected,
    this.onTap,
    this.size = 24,
    this.activeColor,
    this.overlayStyle = false,
  });

  final bool selected;
  final VoidCallback? onTap;
  final double size;
  final Color? activeColor;
  final bool overlayStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = activeColor ?? theme.colorScheme.primary;

    final circle = AnimatedContainer(
      duration: AppDesignTokens.fast,
      curve: AppDesignTokens.springOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected
            ? fill
            : (overlayStyle
                  ? Colors.black.withValues(alpha: 0.36)
                  : Colors.transparent),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? fill
              : (overlayStyle
                    ? Colors.white.withValues(alpha: 0.92)
                    : theme.colorScheme.outline),
          width: selected ? 0 : 1.7,
        ),
      ),
      child: AnimatedScale(
        duration: AppDesignTokens.fast,
        curve: AppDesignTokens.springOut,
        scale: selected ? 1.0 : 0.0,
        child: Icon(
          Icons.check_rounded,
          size: size * 0.62,
          color: Colors.white,
        ),
      ),
    );

    if (onTap == null) return circle;
    return PressableScale(onTap: onTap, scale: 0.9, child: circle);
  }
}

/// Horizontal scrolling list with gentle fading edges so pills never look hard-clipped.
class EdgeFadeHorizontalList extends StatelessWidget {
  const EdgeFadeHorizontalList({
    super.key,
    required this.children,
    this.height = 46,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.spacing = 8,
  });

  final List<Widget> children;
  final double height;
  final EdgeInsetsGeometry padding;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0.0, 0.035, 0.965, 1.0],
        ).createShader(bounds),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          reverse: false,
          padding: padding,
          itemCount: children.length,
          separatorBuilder: (_, _) => SizedBox(width: spacing),
          itemBuilder: (_, index) => Center(
            child: Directionality(
              textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: children[index],
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified header for Raff bottom sheets with a subtle grabber handle,
/// swash-enabled title, optional subtitle, and soft close pill button.
class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showClose = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(
              color: theme.colorScheme.outline.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontFeatures: AppTheme.swashFeatures,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (showClose) ...[
                const SizedBox(width: 6),
                PressableScale(
                  onTap: () => Navigator.of(context).pop(),
                  scale: 0.9,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens a rounded Telegram/iOS bottom sheet using [AppDesignTokens.radiusSheet].
Future<T?> showRaffBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    showDragHandle: false,
    backgroundColor: theme.colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppDesignTokens.radiusSheet),
      ),
    ),
    builder: builder,
  );
}

class AnchoredMenuItem<T> {
  const AnchoredMenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.selected = false,
    this.isDestructive = false,
  });

  final T value;
  final String label;
  final IconData icon;
  final bool selected;
  final bool isDestructive;
}

/// Shows an anchored, spring-animated rounded contextual menu near [anchorContext].
Future<T?> showAnchoredSettingsMenu<T>({
  required BuildContext anchorContext,
  required List<AnchoredMenuItem<T>> items,
}) {
  return showAnchoredMenu<T>(
    anchorContext: anchorContext,
    entries: [
      for (final item in items)
        AnchoredMenuEntry<T>.item(
          value: item.value,
          label: item.label,
          icon: item.icon,
          selected: item.selected,
          isDestructive: item.isDestructive,
        ),
    ],
  );
}

/// Unified calm floating toast/snackbar with optional Undo action.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> appSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = AppDesignTokens.undoGrace,
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  messenger.hideCurrentSnackBar();
  return messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: duration,
      elevation: 4,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: actionLabel != null ? 8 : 12,
      ),
      backgroundColor: isError
          ? (isDark ? const Color(0xFF472525) : const Color(0xFF3E1F1F))
          : (isDark ? const Color(0xFF2B2A27) : const Color(0xFF23211E)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusSnack),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.7,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 13.5,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: const Color(0xFFF2D06B),
              onPressed: () {
                HapticFeedback.selectionClick();
                onAction();
              },
            )
          : null,
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_logo.dart';

/// Adaptive navigation shell for Raff:
/// - **Phone:** Sleek floating 5-slot pill bottom bar with 4 balanced tabs
///   (`الرفّ • المفضلة • (+) • العلامات • الإعدادات`) around a distinctive
///   elevated circular Warm Wood `+` button.
/// - **Tablet:** Calm `NavigationRail` with the circular `+` button at the top.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.onAddBookPressed,
    required this.pages,
    this.hideBottomBar = false,
  });

  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final ValueChanged<BuildContext> onAddBookPressed;
  final List<Widget> pages;
  final bool hideBottomBar;

  /// Exact bottom scroll clearance so content always clears the floating pill
  /// bar on phones (including Android 3-button nav) without wasting tablet space.
  static double bottomClearance(BuildContext context) {
    if (LayoutBreakpoints.isTablet(context)) return 24;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return 76 + (bottomInset > 0 ? bottomInset : 12) + 18;
  }

  void _handleSelect(int index) {
    if (index != currentIndex) {
      HapticFeedback.selectionClick();
    }
    onDestinationSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isTablet = LayoutBreakpoints.isTablet(context);
    final theme = Theme.of(context);

    final body = IndexedStack(index: currentIndex, children: pages);

    if (isTablet) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: currentIndex,
              onDestinationSelected: _handleSelect,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 18),
                child: Column(
                  children: [
                    const RaffLogo(size: 46, variant: RaffLogoVariant.icon),
                    const SizedBox(height: 6),
                    Text(
                      s.appName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.swashFeatures,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Builder(
                      builder: (btnCtx) => _CenterAddCircle(
                        size: 46,
                        onPressed: () => onAddBookPressed(btnCtx),
                      ),
                    ),
                  ],
                ),
              ),
              destinations: [
                NavigationRailDestination(
                  icon: const Icon(Icons.auto_stories_outlined),
                  selectedIcon: const Icon(Icons.auto_stories_rounded),
                  label: Text(s.navLibrary),
                ),
                NavigationRailDestination(
                  icon: const Icon(Icons.favorite_border_rounded),
                  selectedIcon: const Icon(Icons.favorite_rounded),
                  label: Text(s.favorites),
                ),
                NavigationRailDestination(
                  icon: const Icon(Icons.bookmarks_outlined),
                  selectedIcon: const Icon(Icons.bookmarks_rounded),
                  label: Text(s.navSaved),
                ),
                NavigationRailDestination(
                  icon: const Icon(Icons.tune_outlined),
                  selectedIcon: const Icon(Icons.tune_rounded),
                  label: Text(s.navSettings),
                ),
              ],
            ),
            VerticalDivider(
              width: 1,
              color: AppDesignTokens.subtleBorder(theme),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: body,
      bottomNavigationBar: hideBottomBar
          ? null
          : _FloatingPillNavBar(
              currentIndex: currentIndex,
              onSelect: _handleSelect,
              onAddPressed: onAddBookPressed,
            ),
    );
  }
}

class _FloatingPillNavBar extends StatelessWidget {
  const _FloatingPillNavBar({
    required this.currentIndex,
    required this.onSelect,
    required this.onAddPressed,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<BuildContext> onAddPressed;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        bottomInset > 0 ? bottomInset : 12,
      ),
      child: SizedBox(
        height: 76,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            // Sleek floating pill bar
            Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(31),
                border: Border.all(
                  color: AppDesignTokens.subtleBorder(theme),
                  width: 0.9,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _NavBarSlot(
                      icon: Icons.auto_stories_outlined,
                      selectedIcon: Icons.auto_stories_rounded,
                      label: s.navLibrary,
                      selected: currentIndex == 0,
                      onTap: () => onSelect(0),
                    ),
                  ),
                  Expanded(
                    child: _NavBarSlot(
                      icon: Icons.favorite_border_rounded,
                      selectedIcon: Icons.favorite_rounded,
                      label: s.favorites,
                      selected: currentIndex == 1,
                      onTap: () => onSelect(1),
                    ),
                  ),
                  // Balanced spacer reserved for the elevated center circular '+' button
                  const SizedBox(width: 64),
                  Expanded(
                    child: _NavBarSlot(
                      icon: Icons.bookmarks_outlined,
                      selectedIcon: Icons.bookmarks_rounded,
                      label: s.navSaved,
                      selected: currentIndex == 2,
                      onTap: () => onSelect(2),
                    ),
                  ),
                  Expanded(
                    child: _NavBarSlot(
                      icon: Icons.tune_outlined,
                      selectedIcon: Icons.tune_rounded,
                      label: s.navSettings,
                      selected: currentIndex == 3,
                      onTap: () => onSelect(3),
                    ),
                  ),
                ],
              ),
            ),

            // Elevated distinctive circular '+' button in the exact center
            Positioned(
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  shape: BoxShape.circle,
                ),
                child: Builder(
                  builder: (btnCtx) => _CenterAddCircle(
                    size: 52,
                    onPressed: () => onAddPressed(btnCtx),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterAddCircle extends StatefulWidget {
  const _CenterAddCircle({required this.size, required this.onPressed});

  final double size;
  final VoidCallback onPressed;

  @override
  State<_CenterAddCircle> createState() => _CenterAddCircleState();
}

class _CenterAddCircleState extends State<_CenterAddCircle> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fg = isDark ? const Color(0xFF161311) : Colors.white;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.mediumImpact();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.89 : (_hovered ? 1.05 : 1.0),
          duration: const Duration(milliseconds: 110),
          curve: AppDesignTokens.springOut,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(
                    alpha: isDark ? 0.42 : 0.34,
                  ),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Icon(Icons.add_rounded, size: 28, color: fg),
          ),
        ),
      ),
    );
  }
}

class _NavBarSlot extends StatelessWidget {
  const _NavBarSlot({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fg = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return PressableScale(
      onTap: onTap,
      scale: 0.92,
      child: AnimatedContainer(
        duration: AppDesignTokens.fast,
        curve: AppDesignTokens.easeOut,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primary.withValues(
                  alpha: isDark ? 0.20 : 0.11,
                )
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: AppDesignTokens.fast,
              curve: AppDesignTokens.springOut,
              scale: selected ? 1.08 : 1.0,
              child: Icon(selected ? selectedIcon : icon, size: 21, color: fg),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

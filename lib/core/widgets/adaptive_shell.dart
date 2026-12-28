import 'package:flutter/material.dart';
import 'package:raff/core/constants/layout_breakpoints.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/raff_logo.dart';

class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.pages,
  });

  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<Widget> pages;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isTablet = LayoutBreakpoints.isTablet(context);

    final body = IndexedStack(
      index: currentIndex,
      children: pages,
    );

    if (isTablet) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: currentIndex,
              onDestinationSelected: onDestinationSelected,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 20),
                child: Column(
                  children: [
                    const RaffLogo(size: 46, variant: RaffLogoVariant.icon),
                    const SizedBox(height: 6),
                    Text(
                      s.appName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTheme.swashFeatures,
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
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.7),
              width: 0.8,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onDestinationSelected,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.auto_stories_outlined),
              selectedIcon: const Icon(Icons.auto_stories_rounded),
              label: s.navLibrary,
            ),
            NavigationDestination(
              icon: const Icon(Icons.bookmarks_outlined),
              selectedIcon: const Icon(Icons.bookmarks_rounded),
              label: s.navSaved,
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(Icons.tune_rounded),
              label: s.navSettings,
            ),
          ],
        ),
      ),
    );
  }
}

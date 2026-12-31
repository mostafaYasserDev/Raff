import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/adaptive_shell.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/l10n/app_localizations.dart';
import 'package:raff/features/bookmarks/presentation/bookmarks_screen.dart';
import 'package:raff/features/library/controllers/library_controller.dart';
import 'package:raff/features/library/presentation/library_screen.dart';
import 'package:raff/features/library/presentation/widgets/import_menu.dart';
import 'package:raff/features/settings/presentation/settings_screen.dart';
import 'package:raff/features/sync/controllers/auto_sync_controller.dart';

class RaffApp extends ConsumerWidget {
  const RaffApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    // Keep silent debounced Cloudflare auto-sync active while app is open.
    ref.watch(autoSyncControllerProvider);

    return MaterialApp(
      title: 'رفّ — Raff',
      debugShowCheckedModeBanner: false,
      locale: Locale(settings.localeCode),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.build(
        palette: AppThemePalette.paper,
        accent: settings.accentChoice,
      ),
      darkTheme: AppTheme.build(
        palette: AppThemePalette.dark,
        accent: settings.accentChoice,
      ),
      themeMode: switch (settings.appThemeMode) {
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.system => ThemeMode.system,
      },
      home: const _RootNavigation(),
    );
  }
}

class _RootNavigation extends ConsumerStatefulWidget {
  const _RootNavigation();

  @override
  ConsumerState<_RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends ConsumerState<_RootNavigation> {
  int _tabIndex = 0;

  void _openImportFromNav(BuildContext anchorContext) {
    final scanNotifier = ref.read(scanStateProvider.notifier);
    showRaffImportMenu(
      context: context,
      ref: ref,
      anchorContext: anchorContext,
      onScanStart: () {
        if (_tabIndex != 0) setState(() => _tabIndex = 0);
        scanNotifier.start();
      },
      onProgress: scanNotifier.update,
      onScanEnd: scanNotifier.finish,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectionActive = ref.watch(
      librarySelectionProvider.select((s) => s.isActive),
    );

    return AdaptiveShell(
      currentIndex: _tabIndex,
      hideBottomBar: selectionActive && _tabIndex == 0,
      onDestinationSelected: (i) => setState(() => _tabIndex = i),
      onAddBookPressed: _openImportFromNav,
      pages: const [
        LibraryScreen(),
        FavoritesScreen(),
        SavedScreen(),
        SettingsScreen(),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/adaptive_shell.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/bookmarks/presentation/bookmarks_screen.dart';
import 'package:raff/features/library/presentation/library_screen.dart';
import 'package:raff/features/settings/presentation/settings_screen.dart';

class RaffApp extends ConsumerWidget {
  const RaffApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return MaterialApp(
      title: 'رفّ — Raff',
      debugShowCheckedModeBanner: false,
      locale: Locale(settings.localeCode),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.build(
        palette: settings.themePalette,
        accent: settings.accentChoice,
      ),
      home: const _RootNavigation(),
    );
  }
}

class _RootNavigation extends StatefulWidget {
  const _RootNavigation();

  @override
  State<_RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<_RootNavigation> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AdaptiveShell(
      currentIndex: _tabIndex,
      onDestinationSelected: (i) => setState(() => _tabIndex = i),
      pages: const [
        LibraryScreen(),
        SavedScreen(),
        SettingsScreen(),
      ],
    );
  }
}

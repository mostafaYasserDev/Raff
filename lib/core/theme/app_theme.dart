import 'package:flutter/material.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_design_tokens.dart';
import 'package:raff/core/theme/reading_mode.dart';

class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'ThmanyahSans';

  /// OpenType features enabling Thmanyah swash (`swsh`) and standard ligatures
  /// for expressive Arabic display text and brand headers.
  static const List<FontFeature> swashFeatures = [
    FontFeature.enable('swsh'),
    FontFeature.enable('liga'),
    FontFeature.enable('calt'),
  ];

  static const List<FontFeature> bodyFeatures = [
    FontFeature.enable('liga'),
    FontFeature.enable('calt'),
  ];

  static Color primaryFor(AppAccentChoice accent, {required bool isDark}) {
    if (accent == AppAccentChoice.ink) {
      return isDark ? AppColors.inkBlueLight : AppColors.inkBlue;
    }
    return isDark ? AppColors.warmWoodLight : AppColors.warmWood;
  }

  static Color secondaryFor(AppAccentChoice accent, {required bool isDark}) {
    if (accent == AppAccentChoice.ink) {
      return isDark ? AppColors.warmWoodLight : AppColors.warmWood;
    }
    return isDark ? AppColors.inkBlueLight : AppColors.inkBlue;
  }

  static ThemeData build({
    required AppThemePalette palette,
    required AppAccentChoice accent,
  }) {
    switch (palette) {
      case AppThemePalette.paper:
        return _createTheme(
          brightness: Brightness.light,
          background: AppColors.paperBg,
          surface: AppColors.paperSurface,
          surfaceAlt: AppColors.paperSurfaceAlt,
          border: AppColors.paperBorder,
          text: AppColors.paperText,
          textSecondary: AppColors.paperTextSecondary,
          primary: primaryFor(accent, isDark: false),
          secondary: secondaryFor(accent, isDark: false),
        );
      case AppThemePalette.sepia:
        return _createTheme(
          brightness: Brightness.light,
          background: AppColors.sepiaBg,
          surface: AppColors.sepiaSurface,
          surfaceAlt: AppColors.sepiaSurfaceAlt,
          border: AppColors.sepiaBorder,
          text: AppColors.sepiaText,
          textSecondary: AppColors.sepiaTextSecondary,
          primary: primaryFor(accent, isDark: false),
          secondary: secondaryFor(accent, isDark: false),
        );
      case AppThemePalette.dark:
        return _createTheme(
          brightness: Brightness.dark,
          background: AppColors.darkBg,
          surface: AppColors.darkSurface,
          surfaceAlt: AppColors.darkSurfaceAlt,
          border: AppColors.darkBorder,
          text: AppColors.darkText,
          textSecondary: AppColors.darkTextSecondary,
          primary: primaryFor(accent, isDark: true),
          secondary: secondaryFor(accent, isDark: true),
        );
    }
  }

  static ThemeData _createTheme({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceAlt,
    required Color border,
    required Color text,
    required Color textSecondary,
    required Color primary,
    required Color secondary,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: isDark ? const Color(0xFF161311) : Colors.white,
      primaryContainer: primary.withValues(alpha: isDark ? 0.24 : 0.12),
      onPrimaryContainer: isDark ? text : primary,
      secondary: secondary,
      onSecondary: isDark ? const Color(0xFF10151C) : Colors.white,
      secondaryContainer: secondary.withValues(alpha: isDark ? 0.24 : 0.12),
      onSecondaryContainer: isDark ? text : secondary,
      error: isDark ? const Color(0xFFEF9A9A) : const Color(0xFFB33A3A),
      onError: isDark ? const Color(0xFF2B0E0E) : Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceAlt,
      surfaceContainerHigh: surfaceAlt,
      surfaceContainerHighest: border,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.7),
    );

    final baseTextTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: text,
        fontFeatures: swashFeatures,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: text,
        fontFeatures: swashFeatures,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: text,
        fontFeatures: swashFeatures,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: text,
        fontFeatures: swashFeatures,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: text,
        fontFeatures: bodyFeatures,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: text,
        fontFeatures: bodyFeatures,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: text,
        fontFeatures: bodyFeatures,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: text,
        fontFeatures: bodyFeatures,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: textSecondary,
        fontFeatures: bodyFeatures,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: text,
        fontFeatures: bodyFeatures,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textSecondary,
        fontFeatures: bodyFeatures,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: baseTextTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusCard),
          side: BorderSide(color: border.withValues(alpha: 0.72), width: 0.85),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 0.8, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: isDark ? 0.24 : 0.13),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? primary : textSecondary,
            fontFeatures: bodyFeatures,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : textSecondary,
            size: 22,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: isDark ? 0.24 : 0.13),
        selectedIconTheme: IconThemeData(color: primary, size: 22),
        unselectedIconTheme: IconThemeData(color: textSecondary, size: 22),
        selectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: primary,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: textSecondary,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceAlt,
        selectedColor: secondary.withValues(alpha: isDark ? 0.28 : 0.14),
        side: BorderSide(color: border, width: 0.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: text,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: border.withValues(alpha: 0.6),
            width: 0.8,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.3),
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          color: textSecondary,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: isDark ? const Color(0xFF161311) : Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppDesignTokens.radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusDialog),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF2B2A27) : AppColors.paperText,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusSnack),
        ),
      ),
    );
  }
}

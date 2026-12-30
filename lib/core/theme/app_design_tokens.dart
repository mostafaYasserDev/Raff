import 'package:flutter/material.dart';

/// Unified design tokens for Raff's calm Telegram + Apple iOS visual language.
/// Keep animations GPU-friendly (Transform/Opacity/AnimatedSize) and avoid
/// heavy blur inside scrollable lists so budget phones stay at 60fps.
class AppDesignTokens {
  const AppDesignTokens._();

  // Corner radii
  static const double radiusCard = 16;
  static const double radiusSheet = 26;
  static const double radiusDialog = 22;
  static const double radiusPill = 20;
  static const double radiusBadge = 10;
  static const double radiusSnack = 14;
  static const double radiusMenu = 16;
  static const double radiusInput = 14;

  // Spacing scale
  static const double spaceXs = 6;
  static const double spaceSm = 10;
  static const double spaceMd = 14;
  static const double spaceLg = 20;
  static const double spaceXl = 28;

  // Motion durations
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration entrance = Duration(milliseconds: 360);
  static const Duration undoGrace = Duration(seconds: 3);

  // Motion curves
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve springOut = Curves.easeOutBack;
  static const Curve standard = Curves.easeInOutCubic;

  // Soft destructive palette helpers
  static Color softDestructiveBg(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return theme.colorScheme.error.withValues(alpha: isDark ? 0.16 : 0.11);
  }

  static Color softDestructiveFg(ThemeData theme) {
    return theme.colorScheme.error;
  }

  static Color badgeBg(Color accent, {required bool isDark}) {
    return accent.withValues(alpha: isDark ? 0.18 : 0.13);
  }

  static Color subtleBorder(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return theme.colorScheme.outline.withValues(alpha: isDark ? 0.55 : 0.72);
  }
}

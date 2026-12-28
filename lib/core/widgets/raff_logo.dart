import 'package:flutter/material.dart';

enum RaffLogoVariant {
  /// Adapts automatically to current light/dark theme using transparent cutout.
  auto,

  /// Rounded official app icon (cream #FAF8F4 or dark #182230).
  icon,

  /// Official warm wood & ink blue transparent cutout.
  transparentLight,

  /// Official cream & warm wood transparent cutout (for dark surfaces).
  transparentDark,
}

/// Official Raff (رفّ) wordmark logo rendered in Thmanyah Sans Black with
/// OpenType swash holding 3 minimalist books inside the sweeping bowl of «ف».
class RaffLogo extends StatelessWidget {
  const RaffLogo({
    super.key,
    this.size = 36,
    this.variant = RaffLogoVariant.auto,
    this.borderRadius,
  });

  final double size;
  final RaffLogoVariant variant;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    switch (variant) {
      case RaffLogoVariant.auto:
        return Image.asset(
          isDark
              ? 'assets/brand/raff_logo_transparent_dark.png'
              : 'assets/brand/raff_logo_transparent.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
      case RaffLogoVariant.transparentLight:
        return Image.asset(
          'assets/brand/raff_logo_transparent.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
      case RaffLogoVariant.transparentDark:
        return Image.asset(
          'assets/brand/raff_logo_transparent_dark.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
      case RaffLogoVariant.icon:
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius ?? (size * 0.24)),
          child: Image.asset(
            isDark
                ? 'assets/brand/raff_icon_dark.png'
                : 'assets/brand/raff_icon_primary.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        );
    }
  }
}

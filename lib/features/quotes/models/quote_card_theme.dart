import 'package:flutter/material.dart';

enum QuoteCardMode { text, clip }

enum QuoteCardAspect { auto, square, story }

enum QuoteCardThemeId { paper, sepia, inkNight, charcoal, coverWash }

/// Visual specification for a Quote Card background & typography palette.
class QuoteCardThemeSpec {
  const QuoteCardThemeSpec({
    required this.id,
    required this.bgTop,
    required this.bgBottom,
    required this.textColor,
    required this.mutedColor,
    required this.accentColor,
    required this.borderColor,
    required this.isDark,
  });

  final QuoteCardThemeId id;
  final Color bgTop;
  final Color bgBottom;
  final Color textColor;
  final Color mutedColor;
  final Color accentColor;
  final Color borderColor;
  final bool isDark;

  static QuoteCardThemeSpec resolve(QuoteCardThemeId id, {Color? coverHue}) {
    switch (id) {
      case QuoteCardThemeId.paper:
        return const QuoteCardThemeSpec(
          id: QuoteCardThemeId.paper,
          bgTop: Color(0xFFFDFBF7),
          bgBottom: Color(0xFFF3ECE0),
          textColor: Color(0xFF221D18),
          mutedColor: Color(0xFF706458),
          accentColor: Color(0xFF7B4F32),
          borderColor: Color(0x1F221D18),
          isDark: false,
        );
      case QuoteCardThemeId.sepia:
        return const QuoteCardThemeSpec(
          id: QuoteCardThemeId.sepia,
          bgTop: Color(0xFFF6EDD6),
          bgBottom: Color(0xFFE7D8B7),
          textColor: Color(0xFF2E2216),
          mutedColor: Color(0xFF6B5640),
          accentColor: Color(0xFF8A562F),
          borderColor: Color(0x26593E23),
          isDark: false,
        );
      case QuoteCardThemeId.inkNight:
        return const QuoteCardThemeSpec(
          id: QuoteCardThemeId.inkNight,
          bgTop: Color(0xFF1D324A),
          bgBottom: Color(0xFF101D2D),
          textColor: Color(0xFFF5EFE4),
          mutedColor: Color(0xFFAEBAC7),
          accentColor: Color(0xFFD8BE8B),
          borderColor: Color(0x28D8BE8B),
          isDark: true,
        );
      case QuoteCardThemeId.charcoal:
        return const QuoteCardThemeSpec(
          id: QuoteCardThemeId.charcoal,
          bgTop: Color(0xFF23201E),
          bgBottom: Color(0xFF141210),
          textColor: Color(0xFFF4ECE2),
          mutedColor: Color(0xFFA79C90),
          accentColor: Color(0xFFD6AE82),
          borderColor: Color(0x22FFFFFF),
          isDark: true,
        );
      case QuoteCardThemeId.coverWash:
        final base = coverHue ?? const Color(0xFF4A6378);
        final hsl = HSLColor.fromColor(base);
        final top = hsl
            .withSaturation(hsl.saturation.clamp(0.20, 0.42))
            .withLightness(0.28)
            .toColor();
        final bottom = hsl
            .withSaturation(hsl.saturation.clamp(0.22, 0.46))
            .withLightness(0.16)
            .toColor();
        return QuoteCardThemeSpec(
          id: QuoteCardThemeId.coverWash,
          bgTop: top,
          bgBottom: bottom,
          textColor: const Color(0xFFF7F2E8),
          mutedColor: const Color(0xFFD0C9BC),
          accentColor: const Color(0xFFE7CA94),
          borderColor: Colors.white.withValues(alpha: 0.16),
          isDark: true,
        );
    }
  }
}

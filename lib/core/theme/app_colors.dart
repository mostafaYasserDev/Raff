import 'package:flutter/material.dart';

/// Harmonized color palette for Raff (رفّ):
/// Primary Accent: Warm Wood (#8B5E3C) — inspired by bookshelves & warm paper
/// Secondary Accent: Ink Blue (#2C4A6E) — classic, calm ink accent
class AppColors {
  const AppColors._();

  // Brand Dual Accents
  static const Color warmWood = Color(0xFF8B5E3C);
  static const Color warmWoodLight = Color(0xFFB88A66);
  static const Color warmWoodDark = Color(0xFF6B462B);
  static const Color warmWoodTint = Color(0xFFF3ECE4);

  static const Color inkBlue = Color(0xFF2C4A6E);
  static const Color inkBlueLight = Color(0xFF5D7FA8);
  static const Color inkBlueDark = Color(0xFF1F3550);
  static const Color inkBlueTint = Color(0xFFE8EEF5);

  // Paper Light Palette (Default)
  static const Color paperBg = Color(0xFFFAF8F4);
  static const Color paperSurface = Color(0xFFFFFFFF);
  static const Color paperSurfaceAlt = Color(0xFFF2EEE7);
  static const Color paperBorder = Color(0xFFE5DFD5);
  static const Color paperText = Color(0xFF1E1D1B);
  static const Color paperTextSecondary = Color(0xFF6E6A63);

  // Sepia Palette (Long Reading)
  static const Color sepiaBg = Color(0xFFF4ECD8);
  static const Color sepiaSurface = Color(0xFFEFE4CA);
  static const Color sepiaSurfaceAlt = Color(0xFFE6D8B8);
  static const Color sepiaBorder = Color(0xFFD8C7A4);
  static const Color sepiaText = Color(0xFF2E261C);
  static const Color sepiaTextSecondary = Color(0xFF70624F);

  // Night Dark Palette
  static const Color darkBg = Color(0xFF141413);
  static const Color darkSurface = Color(0xFF1E1E1C);
  static const Color darkSurfaceAlt = Color(0xFF272724);
  static const Color darkBorder = Color(0xFF32322E);
  static const Color darkText = Color(0xFFEAE6DF);
  static const Color darkTextSecondary = Color(0xFF9A958C);

  // Calm Highlight Swatches (for PDF text highlighting)
  static const List<HighlightColorOption> highlightColors = [
    HighlightColorOption(
      key: 'sand',
      hex: '#F2D06B',
      color: Color(0xFFF2D06B),
      labelAr: 'رملي',
      labelEn: 'Sand',
    ),
    HighlightColorOption(
      key: 'sage',
      hex: '#8EC5A0',
      color: Color(0xFF8EC5A0),
      labelAr: 'مريمي',
      labelEn: 'Sage',
    ),
    HighlightColorOption(
      key: 'ink',
      hex: '#8FB4D9',
      color: Color(0xFF8FB4D9),
      labelAr: 'حبري',
      labelEn: 'Ink',
    ),
    HighlightColorOption(
      key: 'rose',
      hex: '#E5A3A3',
      color: Color(0xFFE5A3A3),
      labelAr: 'وردي ورقي',
      labelEn: 'Paper Rose',
    ),
  ];

  static Color fromHex(String hex) {
    final cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    return Color(int.parse(cleaned, radix: 16));
  }
}

class HighlightColorOption {
  const HighlightColorOption({
    required this.key,
    required this.hex,
    required this.color,
    required this.labelAr,
    required this.labelEn,
  });

  final String key;
  final String hex;
  final Color color;
  final String labelAr;
  final String labelEn;
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';

class BookCoverImage extends StatelessWidget {
  const BookCoverImage({
    super.key,
    required this.title,
    this.coverPath,
    this.borderRadius = 10,
    this.showSpine = true,
  });

  final String title;
  final String? coverPath;
  final double borderRadius;
  final bool showSpine;

  Color _fallbackColor(String seed, Brightness brightness) {
    const lightPalette = [
      Color(0xFF8B5E3C),
      Color(0xFF2C4A6E),
      Color(0xFF5A6B5C),
      Color(0xFF7A5550),
      Color(0xFF4D5E73),
      Color(0xFF6B5E4B),
    ];
    final hash = seed.codeUnits.fold<int>(0, (acc, e) => acc + e);
    final base = lightPalette[hash % lightPalette.length];
    return brightness == Brightness.dark
        ? base.withValues(alpha: 0.72)
        : base;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final hasFile = coverPath != null &&
        coverPath!.isNotEmpty &&
        File(coverPath!).existsSync();

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: AspectRatio(
        aspectRatio: 0.69,
        child: hasFile
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(coverPath!),
                    fit: BoxFit.cover,
                    cacheWidth: 320,
                    filterQuality: FilterQuality.low,
                    errorBuilder: (_, _, _) => _buildFallback(brightness),
                  ),
                  if (showSpine) _buildSpineOverlay(),
                ],
              )
            : _buildFallback(brightness),
      ),
    );
  }

  Widget _buildSpineOverlay() {
    return Positioned.directional(
      textDirection: TextDirection.rtl,
      top: 0,
      bottom: 0,
      start: 0,
      width: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.black.withValues(alpha: 0.16),
              Colors.transparent,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFallback(Brightness brightness) {
    final bg = _fallbackColor(title, brightness);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 0.8,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            left: 0,
            child: Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          Center(
            child: Text(
              title,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: AppColors.paperBg,
                fontFeatures: AppTheme.swashFeatures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

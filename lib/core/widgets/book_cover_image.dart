import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/data/repositories/settings_repository.dart';

class BookCoverImage extends ConsumerWidget {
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
      Color(0xFF7B4F32),
      Color(0xFF1E344D),
      Color(0xFF4F6F5F),
      Color(0xFF9F6850),
      Color(0xFF4D647A),
      Color(0xFF393734),
    ];
    final hash = seed.codeUnits.fold<int>(0, (acc, e) => acc + e);
    final base = lightPalette[hash % lightPalette.length];
    return brightness == Brightness.dark ? base.withValues(alpha: 0.78) : base;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final showCovers = ref.watch(
      settingsProvider.select((s) => s.showBookCovers),
    );
    final hasPath = showCovers && coverPath != null && coverPath!.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: AspectRatio(
        aspectRatio: 0.69,
        child: hasPath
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
                  if (showSpine) _buildSpineOverlay(context),
                ],
              )
            : _buildFallback(brightness),
      ),
    );
  }

  Widget _buildSpineOverlay(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return PositionedDirectional(
      top: 0,
      bottom: 0,
      start: 0,
      width: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: isRtl ? Alignment.centerRight : Alignment.centerLeft,
            end: isRtl ? Alignment.centerLeft : Alignment.centerRight,
            colors: [Colors.black.withValues(alpha: 0.16), Colors.transparent],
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
              color: Colors.white.withValues(alpha: 0.24),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            left: 0,
            child: Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.24),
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

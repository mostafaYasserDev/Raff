import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/raff_logo.dart';
import 'package:raff/features/quotes/models/quote_card_theme.dart';

/// Pure editorial Quote Card widget designed for crisp 3x PNG export.
/// Supports both Text/OCR quotes (Thmanyah Sans + optional swash) and
/// scanned non-OCR Paper Clip cards seamlessly.
class QuoteCardWidget extends StatelessWidget {
  const QuoteCardWidget({
    super.key,
    required this.mode,
    required this.themeSpec,
    required this.aspect,
    required this.quoteText,
    required this.bookTitle,
    this.author,
    this.pageNumber,
    this.clipBytes,
    this.isLoadingClip = false,
    this.useSwash = true,
    this.showPageNumber = true,
    this.showHighlight = true,
    this.blurOutsideHighlight = false,
    this.highlightColor = const Color(0xFFF2D06B),
    this.clipRelativeRects = const [],
  });

  final QuoteCardMode mode;
  final QuoteCardThemeSpec themeSpec;
  final QuoteCardAspect aspect;
  final String quoteText;
  final String bookTitle;
  final String? author;
  final int? pageNumber;
  final Uint8List? clipBytes;
  final bool isLoadingClip;
  final bool useSwash;
  final bool showPageNumber;
  final bool showHighlight;
  final bool blurOutsideHighlight;
  final Color highlightColor;
  final List<Rect> clipRelativeRects;

  double _fontSizeForLength(int len) {
    if (len < 90) return 20.5;
    if (len < 220) return 17.2;
    return 14.5;
  }

  @override
  Widget build(BuildContext context) {
    final cardBody = Container(
      width: 340,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [themeSpec.bgTop, themeSpec.bgBottom],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: themeSpec.borderColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: themeSpec.isDark ? 0.36 : 0.10,
            ),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(26, 26, 26, 22),
      child: Column(
        mainAxisSize: aspect == QuoteCardAspect.auto
            ? MainAxisSize.min
            : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: aspect == QuoteCardAspect.auto
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceBetween,
        children: [
          // Top subtle decorative quote mark
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '«',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 38,
                height: 0.72,
                fontWeight: FontWeight.w900,
                color: themeSpec.accentColor.withValues(alpha: 0.55),
              ),
            ),
          ),

          // Main Quote Area (Text OR Paper Clip)
          if (aspect != QuoteCardAspect.auto)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: _buildCenterContent(),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: _buildCenterContent(),
            ),

          // Divider + Metadata Footer + Official Raff Logo
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  width: 44,
                  height: 2,
                  decoration: BoxDecoration(
                    color: themeSpec.accentColor.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bookTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: themeSpec.textColor,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            if (author != null && author!.trim().isNotEmpty)
                              Text(
                                author!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: themeSpec.mutedColor,
                                ),
                              ),
                            if (showPageNumber &&
                                pageNumber != null &&
                                pageNumber! > 0)
                              Text(
                                'ص $pageNumber',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: themeSpec.accentColor,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Opacity(
                    opacity: 0.85,
                    child: RaffLogo(
                      size: 26,
                      variant: themeSpec.isDark
                          ? RaffLogoVariant.transparentDark
                          : RaffLogoVariant.transparentLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    if (aspect == QuoteCardAspect.square) {
      return AspectRatio(aspectRatio: 1, child: cardBody);
    }
    if (aspect == QuoteCardAspect.story) {
      return AspectRatio(aspectRatio: 9 / 16, child: cardBody);
    }
    return cardBody;
  }

  Widget _buildCenterContent() {
    if (mode == QuoteCardMode.clip) {
      if (isLoadingClip) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: themeSpec.accentColor,
              ),
            ),
          ),
        );
      }
      if (clipBytes != null) {
        // Paper-clip aesthetic: warm paper mat, crisp hairline edge, soft shadow
        final paperTint = themeSpec.id == QuoteCardThemeId.sepia
            ? const Color(0xFFF6ECD3)
            : themeSpec.id == QuoteCardThemeId.paper
            ? const Color(0xFFFCF9F3)
            : const Color(0xFFFAF6EE);

        return Container(
          decoration: BoxDecoration(
            color: paperTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.black.withValues(
                alpha: themeSpec.isDark ? 0.16 : 0.08,
              ),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: themeSpec.isDark ? 0.34 : 0.11,
                ),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Stack(
              children: [
                ColorFiltered(
                  colorFilter: ColorFilter.mode(paperTint, BlendMode.multiply),
                  child: Image.memory(
                    clipBytes!,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                // Optional exact-region highlight overlay (keeps ink crisp!)
                if (showHighlight && clipRelativeRects.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ClipHighlightPainter(
                          rects: clipRelativeRects,
                          color: highlightColor,
                        ),
                      ),
                    ),
                  ),
                // Optional professional blur/veil mask outside highlighted words
                if (blurOutsideHighlight && clipRelativeRects.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipPath(
                        clipper: _OutsideHighlightClipper(clipRelativeRects),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 2.3, sigmaY: 2.3),
                          child: ColoredBox(
                            color: paperTint.withValues(alpha: 0.56),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }
    }

    final cleanText = quoteText.trim();
    return Text(
      cleanText.isEmpty ? '...' : cleanText,
      textAlign: TextAlign.right,
      style: TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: _fontSizeForLength(cleanText.length),
        height: 1.72,
        fontWeight: FontWeight.w600,
        color: themeSpec.textColor,
        fontFeatures: useSwash ? AppTheme.swashFeatures : AppTheme.bodyFeatures,
      ),
    );
  }
}

class _ClipHighlightPainter extends CustomPainter {
  const _ClipHighlightPainter({required this.rects, required this.color});
  final List<Rect> rects;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.42)
      ..blendMode = BlendMode.multiply;
    for (final r in rects) {
      final px = Rect.fromLTRB(
        r.left * size.width,
        r.top * size.height,
        r.right * size.width,
        r.bottom * size.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(px, const Radius.circular(3)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ClipHighlightPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.rects != rects;
}

class _OutsideHighlightClipper extends CustomClipper<Path> {
  const _OutsideHighlightClipper(this.rects);
  final List<Rect> rects;

  @override
  Path getClip(Size size) {
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path();
    for (final r in rects) {
      final px = Rect.fromLTRB(
        (r.left * size.width) - 2,
        (r.top * size.height) - 1,
        (r.right * size.width) + 2,
        (r.bottom * size.height) + 1,
      );
      inner.addRRect(RRect.fromRectAndRadius(px, const Radius.circular(4)));
    }
    return Path.combine(PathOperation.difference, outer, inner);
  }

  @override
  bool shouldReclip(covariant _OutsideHighlightClipper oldClipper) =>
      oldClipper.rects != rects;
}

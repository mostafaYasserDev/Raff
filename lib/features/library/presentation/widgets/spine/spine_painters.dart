import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:raff/features/library/presentation/widgets/spine/spine_shelf_layout.dart';

class ShelfBayPainter extends CustomPainter {
  const ShelfBayPainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const cheekW = SpineShelfLayout.sideCheekWidth;
    const contentH = SpineShelfLayout.rowContentHeight;
    const plankH = SpineShelfLayout.plankHeight;

    final cheekBase = isDark
        ? const Color(0xFF342C25)
        : const Color(0xFFD0BBA2);
    final cheekInner = isDark
        ? const Color(0xFF231D18)
        : const Color(0xFFB59E84);
    final plankTop = isDark ? const Color(0xFF4A3E33) : const Color(0xFFD9C3A8);
    final plankBottom = isDark
        ? const Color(0xFF2E2620)
        : const Color(0xFFAC9276);

    // 1. Soft recessed back-wall shadow inside the shelf bay
    final backRect = Rect.fromLTWH(
      cheekW,
      10,
      size.width - cheekW * 2,
      contentH - 10,
    );
    final backPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
          Colors.black.withValues(alpha: isDark ? 0.34 : 0.09),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(backRect);
    canvas.drawRect(backRect, backPaint);

    // 2. Integrated side cheeks connected flush to the plank
    final leftCheek = RRect.fromLTRBAndCorners(
      0,
      14,
      cheekW,
      contentH + plankH,
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(2),
      bottomLeft: const Radius.circular(4),
    );
    final leftPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [cheekBase, cheekInner],
      ).createShader(leftCheek.outerRect);
    canvas.drawRRect(leftCheek, leftPaint);

    final rightCheek = RRect.fromLTRBAndCorners(
      size.width - cheekW,
      14,
      size.width,
      contentH + plankH,
      topLeft: const Radius.circular(2),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    final rightPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [cheekInner, cheekBase],
      ).createShader(rightCheek.outerRect);
    canvas.drawRRect(rightCheek, rightPaint);

    // Soft inner cheek ambient shadow onto the bay
    final leftShade = Rect.fromLTWH(cheekW, 20, 10, contentH - 20);
    canvas.drawRect(
      leftShade,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.26 : 0.08),
            Colors.transparent,
          ],
        ).createShader(leftShade),
    );
    final rightShade = Rect.fromLTWH(
      size.width - cheekW - 10,
      20,
      10,
      contentH - 20,
    );
    canvas.drawRect(
      rightShade,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.26 : 0.08),
          ],
        ).createShader(rightShade),
    );

    // 3. Soft wall drop shadow cast beneath the wooden plank
    final shadowRect = Rect.fromLTWH(
      4,
      contentH + plankH - 1,
      size.width - 8,
      11,
    );
    canvas.drawRect(
      shadowRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.48 : 0.18),
            Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(shadowRect),
    );

    // 4. Sculpted wooden plank with chamfered highlight & subtle grain lines
    final plankRect = RRect.fromLTRBAndCorners(
      0,
      contentH,
      size.width,
      contentH + plankH,
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(
      plankRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [plankTop, plankBottom],
        ).createShader(plankRect.outerRect),
    );

    // Subtle procedural horizontal wood fibers
    final grainPaint = Paint()
      ..color = (isDark ? Colors.black : const Color(0xFF7B5939)).withValues(
        alpha: isDark ? 0.18 : 0.12,
      )
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(cheekW, contentH + 4.0),
      Offset(size.width - cheekW, contentH + 4.0),
      grainPaint,
    );
    canvas.drawLine(
      Offset(cheekW + 18, contentH + 7.5),
      Offset(size.width - cheekW - 12, contentH + 7.5),
      grainPaint,
    );

    // Crisp chamfered top bevel catching light
    canvas.drawLine(
      Offset(0, contentH + 0.7),
      Offset(size.width, contentH + 0.7),
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.13 : 0.56)
        ..strokeWidth = 1.2,
    );

    // Subtle front-lip underside crease
    canvas.drawLine(
      Offset(2, contentH + plankH - 0.7),
      Offset(size.width - 2, contentH + plankH - 0.7),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.42 : 0.18)
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant ShelfBayPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class DashedRule extends StatelessWidget {
  const DashedRule({super.key, required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final count = (constraints.maxWidth / 5).floor().clamp(2, 16);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: 2.5, height: 1.2, color: color),
          ),
        );
      },
    );
  }
}

class LeatherGrainPainter extends CustomPainter {
  const LeatherGrainPainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed * 499 + 13);
    final lightDot = Paint()..color = Colors.white.withValues(alpha: 0.055);
    final darkDot = Paint()..color = Colors.black.withValues(alpha: 0.11);
    final count = ((size.width * size.height) / 52).round().clamp(36, 170);
    for (var i = 0; i < count; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      final r = 0.45 + rng.nextDouble() * 0.55;
      canvas.drawCircle(Offset(dx, dy), r, i.isEven ? darkDot : lightDot);
    }
  }

  @override
  bool shouldRepaint(covariant LeatherGrainPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

class FrenchGroovePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()
      ..color = Colors.black.withValues(alpha: 0.36)
      ..strokeWidth = 0.9;
    final light = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;

    // Left groove
    canvas.drawLine(Offset(3.5, 0), Offset(3.5, size.height), dark);
    canvas.drawLine(Offset(4.5, 0), Offset(4.5, size.height), light);

    // Right groove
    canvas.drawLine(
      Offset(size.width - 3.5, 0),
      Offset(size.width - 3.5, size.height),
      dark,
    );
    canvas.drawLine(
      Offset(size.width - 4.5, 0),
      Offset(size.width - 4.5, size.height),
      light,
    );
  }

  @override
  bool shouldRepaint(covariant FrenchGroovePainter oldDelegate) => false;
}

class HeadbandPainter extends CustomPainter {
  const HeadbandPainter({required this.threadA, required this.threadB});
  final Color threadA;
  final Color threadB;

  @override
  void paint(Canvas canvas, Size size) {
    final paintA = Paint()..color = threadA.withValues(alpha: 0.92);
    final paintB = Paint()..color = threadB.withValues(alpha: 0.95);
    const step = 2.6;
    var index = 0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, step, size.height),
        index.isEven ? paintA : paintB,
      );
      index++;
    }
    // Soft bottom shadow grounding headband onto leather
    final shadow = Paint()..color = Colors.black.withValues(alpha: 0.48);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 0.8, size.width, 0.8),
      shadow,
    );
  }

  @override
  bool shouldRepaint(covariant HeadbandPainter oldDelegate) =>
      oldDelegate.threadA != threadA || oldDelegate.threadB != threadB;
}

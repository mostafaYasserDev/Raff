import 'dart:math';

import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';

/// Lightweight zero-dependency HSV Color Wheel picker with live highlighter
/// preview over sample text and quick preset swatches.
class ColorWheelDialog extends StatefulWidget {
  const ColorWheelDialog({
    super.key,
    required this.initialColor,
  });

  final Color initialColor;

  static Future<Color?> show(BuildContext context, Color initialColor) {
    return showDialog<Color>(
      context: context,
      builder: (_) => ColorWheelDialog(initialColor: initialColor),
    );
  }

  @override
  State<ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<ColorWheelDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
    if (_hsv.value < 0.25) {
      _hsv = _hsv.withValue(0.95);
    }
  }

  Color get _selected => _hsv.toColor();

  void _updateFromWheel(Offset localPos, double size) {
    final radius = size / 2;
    final dx = localPos.dx - radius;
    final dy = localPos.dy - radius;
    final dist = sqrt(dx * dx + dy * dy);
    final sat = (dist / radius).clamp(0.0, 1.0);
    var hue = atan2(dy, dx) * 180 / pi;
    if (hue < 0) hue += 360;
    setState(() {
      _hsv = _hsv.withHue(hue).withSaturation(sat);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    const wheelSize = 220.0;

    return AlertDialog(
      title: Text(s.colorWheelTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live sample text preview with selected highlighter color
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _selected.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    s.highlightPreviewSample,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // HSV Color Wheel
            GestureDetector(
              onPanStart: (d) => _updateFromWheel(d.localPosition, wheelSize),
              onPanUpdate: (d) => _updateFromWheel(d.localPosition, wheelSize),
              onTapDown: (d) => _updateFromWheel(d.localPosition, wheelSize),
              child: SizedBox(
                width: wheelSize,
                height: wheelSize,
                child: CustomPaint(
                  painter: _ColorWheelPainter(
                    hue: _hsv.hue,
                    saturation: _hsv.saturation,
                    value: _hsv.value,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Brightness / Lightness slider
            Row(
              children: [
                Icon(
                  Icons.brightness_6_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Slider(
                    min: 0.35,
                    max: 1.0,
                    value: _hsv.value.clamp(0.35, 1.0),
                    activeColor: _selected,
                    onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Quick calm swatches
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final swatch in AppColors.highlightColors)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(
                        () => _hsv = HSVColor.fromColor(swatch.color),
                      ),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: swatch.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.16),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: Text(s.chooseColor),
        ),
      ],
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  const _ColorWheelPainter({
    required this.hue,
    required this.saturation,
    required this.value,
  });

  final double hue;
  final double saturation;
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Sweep gradient for hue
    final hueShader = const SweepGradient(
      colors: [
        Color(0xFFFF0000),
        Color(0xFFFFFF00),
        Color(0xFF00FF00),
        Color(0xFF00FFFF),
        Color(0xFF0000FF),
        Color(0xFFFF00FF),
        Color(0xFFFF0000),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, Paint()..shader = hueShader);

    // Radial gradient for saturation (white center -> saturated edge)
    final satShader = const RadialGradient(
      colors: [Colors.white, Color(0x00FFFFFF)],
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, Paint()..shader = satShader);

    // Value dimming overlay
    if (value < 1.0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withValues(alpha: 1.0 - value),
      );
    }

    // Subtle outer border
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.black.withValues(alpha: 0.14),
    );

    // Active handle indicator
    final rad = hue * pi / 180;
    final handle = Offset(
      center.dx + cos(rad) * saturation * radius,
      center.dy + sin(rad) * saturation * radius,
    );
    canvas.drawCircle(
      handle,
      11,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      handle,
      8.5,
      Paint()..color = HSVColor.fromAHSV(1, hue, saturation, value).toColor(),
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter old) =>
      old.hue != hue || old.saturation != saturation || old.value != value;
}

String colorToHex(Color color) {
  final r = (color.r * 255).round().toRadixString(16).padLeft(2, '0');
  final g = (color.g * 255).round().toRadixString(16).padLeft(2, '0');
  final b = (color.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#${r.toUpperCase()}${g.toUpperCase()}${b.toUpperCase()}';
}

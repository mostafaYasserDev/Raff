import 'dart:math';

import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_colors.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';

/// Lightweight zero-dependency HSV Color Wheel picker presented as a calm
/// rounded Telegram/iOS bottom sheet with live highlighter preview.
class ColorWheelDialog extends StatefulWidget {
  const ColorWheelDialog({super.key, required this.initialColor});

  final Color initialColor;

  static Future<Color?> show(
    BuildContext context,
    Color initialColor, {
    BuildContext? anchorContext,
  }) {
    return showAnchoredPopover<Color>(
      context: context,
      anchorContext: anchorContext,
      minWidth: 268,
      maxWidth: 300,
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
    const wheelSize = 204.0;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.colorWheelTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PressableScale(
                onTap: () => Navigator.pop(context),
                scale: 0.9,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Live sample text preview with selected highlighter color
          InsetGroupedCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            color: theme.colorScheme.surfaceContainer,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _selected.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    s.highlightPreviewSample,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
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
          const SizedBox(height: 8),
          // Quick calm swatches
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final swatch in AppColors.highlightColors)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: PressableScale(
                    scale: 0.9,
                    onTap: () =>
                        setState(() => _hsv = HSVColor.fromColor(swatch.color)),
                    child: Container(
                      width: 32,
                      height: 32,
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
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: SoftActionButton(
                  label: s.cancel,
                  tone: SoftButtonTone.neutral,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SoftActionButton(
                  label: s.chooseColor,
                  filled: true,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () => Navigator.pop(context, _selected),
                ),
              ),
            ],
          ),
        ],
      ),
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

    final satShader = const RadialGradient(
      colors: [Colors.white, Color(0x00FFFFFF)],
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, Paint()..shader = satShader);

    if (value < 1.0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.black.withValues(alpha: 1.0 - value),
      );
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.black.withValues(alpha: 0.14),
    );

    final rad = hue * pi / 180;
    final handle = Offset(
      center.dx + cos(rad) * saturation * radius,
      center.dy + sin(rad) * saturation * radius,
    );
    canvas.drawCircle(handle, 11, Paint()..color = Colors.white);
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

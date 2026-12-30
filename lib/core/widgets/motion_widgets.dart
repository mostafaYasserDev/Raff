import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raff/core/theme/app_design_tokens.dart';

/// Subtle tactile scale-down feedback on press with optional haptic click.
/// Automatically respects [MediaQuery.disableAnimationsOf].
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.968,
    this.enableHaptics = true,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool enableHaptics;
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isInteractive = widget.onTap != null || widget.onLongPress != null;

    final content = disableAnim
        ? widget.child
        : AnimatedScale(
            scale: _pressed ? widget.scale : 1.0,
            duration: _pressed
                ? const Duration(milliseconds: 95)
                : AppDesignTokens.fast,
            curve: _pressed ? Curves.easeOut : AppDesignTokens.springOut,
            child: widget.child,
          );

    if (!isInteractive) return content;

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.enableHaptics) {
                  HapticFeedback.selectionClick();
                }
                widget.onTap?.call();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                if (widget.enableHaptics) {
                  HapticFeedback.lightImpact();
                }
                widget.onLongPress?.call();
              },
        child: content,
      ),
    );
  }
}

/// Gentle staggered fade + subtle upward slide for list/grid items.
/// Caps stagger delay at 8 items so long lists stay snappy.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.offsetY = 12,
    this.duration = AppDesignTokens.entrance,
  });

  final Widget child;
  final int index;
  final double offsetY;
  final Duration duration;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppDesignTokens.easeOut,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }
    final delayMs = math.min(widget.index, 8) * 32;
    if (delayMs == 0) {
      _controller.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Smooth expand/collapse wrapper for conditional settings, filters, and bars.
class AnimatedCollapse extends StatelessWidget {
  const AnimatedCollapse({
    super.key,
    required this.visible,
    required this.child,
    this.duration = AppDesignTokens.normal,
    this.alignment = Alignment.topCenter,
  });

  final bool visible;
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return visible ? child : const SizedBox.shrink();
    }
    return ClipRect(
      child: AnimatedSize(
        duration: duration,
        curve: AppDesignTokens.easeOut,
        alignment: alignment,
        child: AnimatedSwitcher(
          duration: AppDesignTokens.fast,
          switchInCurve: AppDesignTokens.easeOut,
          switchOutCurve: Curves.easeIn,
          child: visible
              ? KeyedSubtree(key: const ValueKey('shown'), child: child)
              : const SizedBox.shrink(key: ValueKey('hidden')),
        ),
      ),
    );
  }
}

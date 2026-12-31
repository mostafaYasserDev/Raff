import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Calculated 3D page-turn transform parameters for a single page inside a
/// horizontal `PageView`.
class PaperPageTurnState {
  const PaperPageTurnState({
    required this.rotationY,
    required this.shadowOpacity,
    required this.scale,
    required this.translateX,
    required this.isLeaving,
  });

  final double rotationY;
  final double shadowOpacity;
  final double scale;
  final double translateX;
  final bool isLeaving;
}

/// Pure GPU-light math powering Raff's optional 3D paper page-turn effect
/// across PDF, Reflow (EPUB/DOCX/TXT/MD/FB2), and CBZ readers.
class PaperPageTurnMath {
  const PaperPageTurnMath._();

  static const double maxRotationRad = 1.28; // ~73 degrees
  static const double maxShadowOpacity = 0.36;

  /// Computes transform parameters from `pageDelta = controller.page - index`.
  /// - `pageDelta == 0`: page is resting flat in the viewport.
  /// - `pageDelta > 0`: leaving page lifts & rotates around the book spine.
  /// - `pageDelta < 0`: incoming page beneath receives a subtle crease shadow.
  static PaperPageTurnState compute({
    required double pageDelta,
    required bool isRtl,
    double viewportWidth = 0.0,
  }) {
    final clamped = pageDelta.clamp(-1.0, 1.0);
    if (clamped.abs() < 0.0005) {
      return const PaperPageTurnState(
        rotationY: 0.0,
        shadowOpacity: 0.0,
        scale: 1.0,
        translateX: 0.0,
        isLeaving: false,
      );
    }

    final isLeaving = clamped > 0;
    final t = clamped.abs(); // 0..1
    final eased = math.sin(t * math.pi * 0.5);

    if (isLeaving) {
      // Hinge on the book spine edge and fold gracefully away.
      final sign = isRtl ? -1.0 : 1.0;
      return PaperPageTurnState(
        rotationY: sign * eased * maxRotationRad,
        shadowOpacity: (eased * maxShadowOpacity * 0.72).clamp(
          0.0,
          maxShadowOpacity,
        ),
        scale: 1.0 - eased * 0.025,
        translateX: 0.0,
        isLeaving: true,
      );
    }

    // Incoming revealed page stays mostly flat beneath, scaling gently in.
    final revealScale = 0.965 + (1.0 - t) * 0.035;
    return PaperPageTurnState(
      rotationY: 0.0,
      shadowOpacity: (t * maxShadowOpacity).clamp(0.0, maxShadowOpacity),
      scale: revealScale,
      translateX: isRtl
          ? -clamped * viewportWidth * 0.14
          : clamped * viewportWidth * 0.14,
      isLeaving: false,
    );
  }
}

/// Wraps a `PageView.builder` child with a lightweight 60fps 3D paper-turn
/// perspective rotation and dynamic spine shadow when [enabled] is true.
class PaperPageTurnItem extends StatelessWidget {
  const PaperPageTurnItem({
    super.key,
    required this.controller,
    required this.index,
    required this.isRtl,
    required this.enabled,
    required this.child,
  });

  final PageController controller;
  final int index;
  final bool isRtl;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return AnimatedBuilder(
          animation: controller,
          child: child,
          builder: (context, staticChild) {
            final page =
                (controller.hasClients && controller.position.haveDimensions)
                ? (controller.page ?? controller.initialPage.toDouble())
                : index.toDouble();
            final delta = page - index;
            final state = PaperPageTurnMath.compute(
              pageDelta: delta,
              isRtl: isRtl,
              viewportWidth: width,
            );

            if (delta.abs() < 0.0005) {
              return staticChild!;
            }

            final pivot = state.isLeaving
                ? (isRtl ? Alignment.centerRight : Alignment.centerLeft)
                : Alignment.center;

            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.00115)
              ..translateByDouble(state.translateX, 0.0, 0.0, 1.0)
              ..scaleByDouble(state.scale, state.scale, 1.0, 1.0)
              ..rotateY(state.rotationY);

            final shadowBegin = isRtl
                ? Alignment.centerRight
                : Alignment.centerLeft;
            final shadowEnd = isRtl
                ? Alignment.centerLeft
                : Alignment.centerRight;

            return Transform(
              alignment: pivot,
              transform: matrix,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  staticChild!,
                  if (state.shadowOpacity > 0.01)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: shadowBegin,
                            end: shadowEnd,
                            colors: [
                              Colors.black.withValues(
                                alpha: state.shadowOpacity,
                              ),
                              Colors.black.withValues(
                                alpha: state.shadowOpacity * 0.25,
                              ),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.28, 1.0],
                          ),
                        ),
                      ),
                    ),
                  if (state.isLeaving && state.shadowOpacity > 0.02)
                    IgnorePointer(
                      child: Align(
                        alignment: isRtl
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Container(
                          width: 2.0,
                          color: Colors.black.withValues(
                            alpha: state.shadowOpacity * 0.55,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

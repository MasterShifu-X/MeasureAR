import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';

/// Authentic Apple Measure center reticle with interruptible spring transitions:
/// - Scanning: wider gentle ring + hollow target
/// - Surface locked: contracts smoothly with glowing Apple Measure yellow core + hairline ticks
/// - Corner snapped: magnetic halo indicating exact endpoint alignment
class AppleReticle extends StatefulWidget {
  final bool isSurfaceLocked;
  final bool isMeasuring;
  final bool isSnappedToCorner;
  final Offset? snapOffsetFromCenter;

  const AppleReticle({
    super.key,
    required this.isSurfaceLocked,
    required this.isMeasuring,
    this.isSnappedToCorner = false,
    this.snapOffsetFromCenter,
  });

  @override
  State<AppleReticle> createState() => _AppleReticleState();
}

class _AppleReticleState extends State<AppleReticle>
    with TickerProviderStateMixin {
  late final AnimationController _lockSpring;
  late final AnimationController _snapSpring;
  late final AnimationController _breatheController;

  @override
  void initState() {
    super.initState();
    _lockSpring = AnimationController.unbounded(
      vsync: this,
      value: widget.isSurfaceLocked ? 1.0 : 0.0,
    );
    _snapSpring = AnimationController.unbounded(
      vsync: this,
      value: widget.isSnappedToCorner ? 1.0 : 0.0,
    );
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AppleReticle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = AppleAccessibility.reduceMotion(context);

    if (oldWidget.isSurfaceLocked != widget.isSurfaceLocked) {
      final target = widget.isSurfaceLocked ? 1.0 : 0.0;
      if (reduceMotion) {
        _lockSpring.value = target;
      } else {
        _lockSpring.animateWith(
          SpringSimulation(
            AppleMotion.uiSpring,
            _lockSpring.value,
            target,
            _lockSpring.velocity,
          ),
        );
      }
    }

    if (oldWidget.isSnappedToCorner != widget.isSnappedToCorner) {
      final target = widget.isSnappedToCorner ? 1.0 : 0.0;
      if (reduceMotion) {
        _snapSpring.value = target;
      } else {
        _snapSpring.animateWith(
          SpringSimulation(
            AppleMotion.snappySpring,
            _snapSpring.value,
            target,
            _snapSpring.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _lockSpring.dispose();
    _snapSpring.dispose();
    _breatheController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppleAccessibility.reduceMotion(context);
    final translate = widget.isSnappedToCorner && widget.snapOffsetFromCenter != null
        ? widget.snapOffsetFromCenter!
        : Offset.zero;

    return AnimatedBuilder(
      animation: Listenable.merge([_lockSpring, _snapSpring, _breatheController]),
      builder: (context, _) {
        final lockT = _lockSpring.value.clamp(0.0, 1.15);
        final snapT = _snapSpring.value.clamp(0.0, 1.15);
        final breathe = reduceMotion
            ? 0.0
            : (1.0 - lockT.clamp(0.0, 1.0)) * (_breatheController.value * 4.5);

        // Outer ring shrinks smoothly from 56 -> 42 when locked, expands slightly when snapped
        final ringSize = (54.0 - (12.0 * lockT) + (6.0 * snapT)) + breathe;
        final ringColor = Color.lerp(
          Colors.white.withValues(alpha: 0.72),
          snapT > 0.5
              ? AppleColors.measureYellow
              : (widget.isMeasuring
                  ? AppleColors.measureYellow
                  : Colors.white.withValues(alpha: 0.94)),
          lockT.clamp(0.0, 1.0),
        )!;

        return Transform.translate(
          offset: translate,
          child: SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Magnetic snap glow halo
                if (snapT > 0.05)
                  Container(
                    width: ringSize + 12 * snapT,
                    height: ringSize + 12 * snapT,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppleColors.measureYellow
                            .withValues(alpha: 0.45 * snapT.clamp(0.0, 1.0)),
                        width: 2.0,
                      ),
                    ),
                  ),

                // Main outer circular reticle
                Container(
                  width: ringSize,
                  height: ringSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ringColor,
                      width: 2.0 + (0.6 * snapT),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),

                // Subtle hairline center ticks when surface is locked
                if (lockT > 0.3)
                  Opacity(
                    opacity: lockT.clamp(0.0, 1.0) * 0.7,
                    child: CustomPaint(
                      size: Size(ringSize, ringSize),
                      painter: _ReticleTicksPainter(color: ringColor),
                    ),
                  ),

                // Inner center dot (hollow while scanning -> solid yellow when locked)
                Container(
                  width: 7.5 + (1.5 * snapT),
                  height: 7.5 + (1.5 * snapT),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: lockT > 0.5
                        ? AppleColors.measureYellow
                        : Colors.transparent,
                    border: lockT > 0.5
                        ? Border.all(color: Colors.black54, width: 0.8)
                        : Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 1.5,
                          ),
                    boxShadow: lockT > 0.5
                        ? [
                            BoxShadow(
                              color: AppleColors.measureYellow
                                  .withValues(alpha: 0.55),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ReticleTicksPainter extends CustomPainter {
  final Color color;

  _ReticleTicksPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    const tick = 4.0;

    // Top, Bottom, Left, Right subtle inner ticks
    canvas.drawLine(Offset(c.dx, c.dy - r + 2), Offset(c.dx, c.dy - r + 2 + tick), paint);
    canvas.drawLine(Offset(c.dx, c.dy + r - 2), Offset(c.dx, c.dy + r - 2 - tick), paint);
    canvas.drawLine(Offset(c.dx - r + 2, c.dy), Offset(c.dx - r + 2 + tick, c.dy), paint);
    canvas.drawLine(Offset(c.dx + r - 2, c.dy), Offset(c.dx + r - 2 - tick, c.dy), paint);
  }

  @override
  bool shouldRepaint(covariant _ReticleTicksPainter oldDelegate) =>
      oldDelegate.color != color;
}


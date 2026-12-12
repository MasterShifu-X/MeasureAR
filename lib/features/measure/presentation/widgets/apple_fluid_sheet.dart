import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';

/// Displays an Apple-grade, interruptible spring-driven sheet with 1:1 drag,
/// momentum projection, rubber-banding, and translucent frosted glass material.
Future<T?> showAppleFluidSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return _AppleFluidSheetRouteWrapper(
          child: builder(ctx),
        );
      },
    ),
  );
}

class _AppleFluidSheetRouteWrapper extends StatefulWidget {
  final Widget child;

  const _AppleFluidSheetRouteWrapper({required this.child});

  @override
  State<_AppleFluidSheetRouteWrapper> createState() =>
      _AppleFluidSheetRouteWrapperState();
}

class _AppleFluidSheetRouteWrapperState
    extends State<_AppleFluidSheetRouteWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _offsetController;
  bool _isDismissing = false;
  double _sheetHeight = 480.0;

  @override
  void initState() {
    super.initState();
    _offsetController = AnimationController.unbounded(
      vsync: this,
      value: 520.0,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion = AppleAccessibility.reduceMotion(context);
      if (reduceMotion) {
        _offsetController.value = 0.0;
      } else {
        final sim = SpringSimulation(
          AppleMotion.uiSpring,
          _offsetController.value,
          0.0,
          0.0,
        );
        _offsetController.animateWith(sim);
      }
    });
  }

  @override
  void dispose() {
    _offsetController.dispose();
    super.dispose();
  }

  void _animateToRest({double velocity = 0.0}) {
    if (!mounted) return;
    if (AppleAccessibility.reduceMotion(context)) {
      _offsetController.value = 0.0;
      return;
    }
    final spring = velocity.abs() > 220
        ? AppleMotion.momentumSpring
        : AppleMotion.uiSpring;
    final sim = SpringSimulation(
      spring,
      _offsetController.value,
      0.0,
      velocity,
    );
    _offsetController.animateWith(sim);
  }

  Future<void> _dismiss({double velocity = 0.0}) async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;

    if (AppleAccessibility.reduceMotion(context)) {
      Navigator.of(context).pop();
      return;
    }

    final target = _sheetHeight + 60.0;
    final sim = SpringSimulation(
      AppleMotion.uiSpring,
      _offsetController.value,
      target,
      velocity.clamp(0.0, 4000.0),
    );
    await _offsetController.animateWith(sim);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (_isDismissing) return;
    _offsetController.stop();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_isDismissing) return;
    final nextRaw = _offsetController.value + details.delta.dy;
    if (nextRaw < 0) {
      // Progressive rubber-band resistance above top edge
      _offsetController.value = -AppleMotion.rubberband(
        nextRaw.abs(),
        _sheetHeight,
      );
    } else {
      _offsetController.value = nextRaw;
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_isDismissing) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    final current = _offsetController.value;
    final projected = current + AppleMotion.projectMomentum(velocity);

    // Dismiss if projected landing crosses threshold or strong downward flick
    if (projected > _sheetHeight * 0.36 || velocity > 900) {
      _dismiss(velocity: velocity);
    } else {
      _animateToRest(velocity: velocity);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final maxSheetHeight = screenHeight * 0.84;
    final highContrast = AppleAccessibility.highContrast(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismiss();
      },
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: _offsetController,
          builder: (context, child) {
            final offset = _offsetController.value;
            final progress =
                (1.0 - (offset / maxSheetHeight)).clamp(0.0, 1.0);

            return Stack(
              children: [
                // Dimming scrim proportional to sheet presentation
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _dismiss(),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.52 * progress),
                    ),
                  ),
                ),

                // Sheet container anchored at bottom
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Transform.translate(
                    offset: Offset(0, offset),
                    child: _MeasuredSize(
                      onChange: (size) {
                        if (size.height > 0) {
                          _sheetHeight = size.height;
                        }
                      },
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: maxSheetHeight),
                        child: GestureDetector(
                          onVerticalDragStart: _handleDragStart,
                          onVerticalDragUpdate: _handleDragUpdate,
                          onVerticalDragEnd: _handleDragEnd,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                            child: BackdropFilter(
                              filter: highContrast
                                  ? ImageFilter.blur(sigmaX: 0, sigmaY: 0)
                                  : ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: highContrast
                                      ? const Color(0xF5141416)
                                      : AppleColors.glassDarkHeavy,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(28),
                                  ),
                                  border: Border(
                                    top: BorderSide(
                                      color: highContrast
                                          ? Colors.white.withValues(alpha: 0.45)
                                          : AppleColors.glassBorder,
                                      width: 1.0,
                                    ),
                                  ),
                                ),
                                child: SafeArea(
                                  top: false,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Authentic iOS Sheet Grabber
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 10,
                                          bottom: 4,
                                        ),
                                        child: Container(
                                          width: 38,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.28),
                                            borderRadius:
                                                BorderRadius.circular(3),
                                          ),
                                        ),
                                      ),
                                      Flexible(child: widget.child),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MeasuredSize extends StatefulWidget {
  final Widget child;
  final ValueChanged<Size> onChange;

  const _MeasuredSize({required this.child, required this.onChange});

  @override
  State<_MeasuredSize> createState() => _MeasuredSizeState();
}

class _MeasuredSizeState extends State<_MeasuredSize> {
  Size? _lastSize;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ro = context.findRenderObject();
      if (ro is RenderBox && ro.hasSize && ro.size != _lastSize) {
        _lastSize = ro.size;
        widget.onChange(ro.size);
      }
    });
    return widget.child;
  }
}


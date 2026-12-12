import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';

/// Tactile Apple-style button that responds immediately on pointer-down (zero tap delay),
/// tracks drag-outside cancellation smoothly, and settles with an interruptible critically damped spring.
class AppleSpringButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final double pressedScale;
  final String? semanticLabel;
  final HitTestBehavior behavior;

  const AppleSpringButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.pressedScale = 0.92,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<AppleSpringButton> createState() => _AppleSpringButtonState();
}

class _AppleSpringButtonState extends State<AppleSpringButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  bool _isPointerInside = false;
  int? _activePointer;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (!mounted) return;
    if (AppleAccessibility.reduceMotion(context)) {
      _scaleController.value = target;
      return;
    }

    final simulation = SpringSimulation(
      AppleMotion.snappySpring,
      _scaleController.value,
      target,
      _scaleController.velocity,
    );
    _scaleController.animateWith(simulation);
  }

  bool _containsLocalPosition(Offset localPos) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox) return false;
    // Allow ~10px hit padding around the target (WWDC gesture feel checklist)
    const hitPad = 10.0;
    final rect = Rect.fromLTWH(
      -hitPad,
      -hitPad,
      renderObject.size.width + hitPad * 2,
      renderObject.size.height + hitPad * 2,
    );
    return rect.contains(localPos);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.onPressed == null || _activePointer != null) return;
    _activePointer = event.pointer;
    _isPointerInside = true;
    _animateTo(widget.pressedScale);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final inside = _containsLocalPosition(event.localPosition);
    if (inside != _isPointerInside) {
      _isPointerInside = inside;
      _animateTo(inside ? widget.pressedScale : 1.0);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final shouldCommit =
        _isPointerInside && _containsLocalPosition(event.localPosition);
    _activePointer = null;
    _isPointerInside = false;
    _animateTo(1.0);
    if (shouldCommit) {
      widget.onPressed?.call();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    _isPointerInside = false;
    _animateTo(1.0);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: enabled ? () {} : null,
        child: Listener(
          behavior: widget.behavior,
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerCancel,
          child: AnimatedBuilder(
            animation: _scaleController,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleController.value.clamp(0.82, 1.05),
                child: child,
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

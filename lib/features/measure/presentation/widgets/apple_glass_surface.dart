import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';

/// Translucent Apple-style frosted glass surface with vibrancy border.
/// Adapts automatically when system high-contrast mode is active.
class AppleGlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;

  const AppleGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding,
    this.blurSigma = 20.0,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final highContrast = AppleAccessibility.highContrast(context);
    final effectiveTint = highContrast
        ? const Color(0xEB141416)
        : (tintColor ?? AppleColors.glassDark);
    final effectiveBorder = highContrast
        ? Colors.white.withValues(alpha: 0.45)
        : (borderColor ?? AppleColors.glassBorder);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveTint,
        borderRadius: borderRadius,
        border: Border.all(color: effectiveBorder, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (highContrast || blurSigma <= 0) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: inner,
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: inner,
      ),
    );
  }
}


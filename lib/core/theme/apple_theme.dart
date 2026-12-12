import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Apple Human Interface Guidelines & Fluid Interfaces design tokens for MeasureAR.
class AppleColors {
  AppleColors._();

  static const Color measureYellow = Color(0xFFFFD60A);
  static const Color measureYellowSoft = Color(0x40FFD60A);
  static const Color systemBlue = Color(0xFF0A84FF);
  static const Color systemGreen = Color(0xFF30D158);
  static const Color systemOrange = Color(0xFFFF9F0A);
  static const Color systemRed = Color(0xFFFF453A);

  static const Color background = Color(0xFF000000);
  static const Color sheetSurface = Color(0xFF1C1C1E);
  static const Color elevatedSurface = Color(0xFF2C2C2E);
  static const Color tertiarySurface = Color(0xFF3A3A3C);

  static const Color labelPrimary = Color(0xFFFFFFFF);
  static const Color labelSecondary = Color(0xB3FFFFFF); // 70% white for vibrancy
  static const Color labelTertiary = Color(0x73FFFFFF); // 45% white

  static const Color glassDark = Color(0xA6161618); // ~65% smoked glass
  static const Color glassDarkHeavy = Color(0xCC1C1C1E); // ~80% heavy sheet glass
  static const Color glassBorder = Color(0x33FFFFFF); // ~20% light-catching rim
  static const Color hairlineDivider = Color(0x22FFFFFF);
}

/// Optical typography discipline: size-specific tracking, leading, and tabular figures
/// so live measurement numbers never jitter horizontally while updating.
class AppleTypography {
  AppleTypography._();

  static TextStyle displayDistance({double fontSize = 32}) => TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.05,
        letterSpacing: -0.025 * fontSize,
        color: AppleColors.labelPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle pillDistance({Color color = AppleColors.labelPrimary}) =>
      TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.1,
        letterSpacing: -0.25,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static const TextStyle sheetTitle = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w700,
    height: 1.18,
    letterSpacing: -0.45,
    color: AppleColors.labelPrimary,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: -0.2,
    color: AppleColors.labelPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: 0.0,
    color: AppleColors.labelSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0.1,
    color: AppleColors.labelPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle microBadge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: 0.35,
    color: AppleColors.labelSecondary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Physics helpers implementing WWDC "Designing Fluid Interfaces" equations.
class AppleMotion {
  AppleMotion._();

  /// Critically damped UI spring (dampingRatio = 1.0, response ~0.32s) — zero bounce.
  static final SpringDescription uiSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 2.0 * math.sqrt(380.0),
  );

  /// Fast critically damped spring for tactile button press & reticle snap.
  static final SpringDescription snappySpring = SpringDescription(
    mass: 1.0,
    stiffness: 560.0,
    damping: 2.0 * math.sqrt(560.0),
  );

  /// Gently under-damped spring (dampingRatio ~0.82) reserved for momentum-driven sheet flicks.
  static final SpringDescription momentumSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 0.82 * 2.0 * math.sqrt(340.0),
  );

  /// Apple's exponential-decay scroll/sheet momentum projection:
  /// project(v) = (v / 1000) * d / (1 - d)
  static double projectMomentum(
    double velocityPxPerSec, {
    double decelerationRate = 0.996,
  }) {
    return (velocityPxPerSec / 1000.0) *
        decelerationRate /
        (1.0 - decelerationRate);
  }

  /// Progressive boundary rubber-banding:
  /// rubberband(overshoot) = (overshoot * dim * c) / (dim + c * |overshoot|)
  static double rubberband(
    double overshoot,
    double dimension, {
    double constant = 0.55,
  }) {
    if (dimension <= 0) return 0.0;
    return (overshoot * dimension * constant) /
        (dimension + constant * overshoot.abs());
  }
}

/// Accessibility checks for reduced motion, high contrast, and transparency preferences.
class AppleAccessibility {
  AppleAccessibility._();

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static bool highContrast(BuildContext context) {
    return MediaQuery.maybeHighContrastOf(context) ?? false;
  }
}

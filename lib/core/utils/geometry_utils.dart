import 'dart:math' as math;

/// Supported measurement display units (PRD FR-057).
enum MeasurementUnit {
  mm('mm', 'Millimeters'),
  cm('cm', 'Centimeters'),
  m('m', 'Meters'),
  inch('in', 'Inches'),
  feet('ft', 'Feet & Inches');

  final String shortLabel;
  final String fullLabel;

  const MeasurementUnit(this.shortLabel, this.fullLabel);
}

/// Utility class for AR 3D metric Euclidean geometry calculations and unit conversions.
/// Kept completely independent of Flutter widgets and AR rendering for unit testability.
class GeometryUtils {
  GeometryUtils._();

  static const double minValidatedMeters = 0.01; // 1 cm
  static const double maxValidatedMeters = 15.0; // 15 m

  /// Calculates the 3D Euclidean distance between two points (in meters):
  /// distance = sqrt((x2 - x1)^2 + (y2 - y1)^2 + (z2 - z1)^2)
  static double calculateDistanceMeters({
    required double x1,
    required double y1,
    required double z1,
    required double x2,
    required double y2,
    required double z2,
  }) {
    if (x1.isNaN ||
        y1.isNaN ||
        z1.isNaN ||
        x2.isNaN ||
        y2.isNaN ||
        z2.isNaN ||
        x1.isInfinite ||
        y1.isInfinite ||
        z1.isInfinite ||
        x2.isInfinite ||
        y2.isInfinite ||
        z2.isInfinite) {
      throw ArgumentError('Coordinates must be finite numbers');
    }

    final dx = x2 - x1;
    final dy = y2 - y1;
    final dz = z2 - z1;

    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  /// Converts meters to centimeters.
  static double metersToCentimeters(double meters) => meters * 100.0;

  /// Converts meters to millimeters.
  static double metersToMillimeters(double meters) => meters * 1000.0;

  /// Converts meters to inches (1 inch = 25.4 mm = 0.0254 m).
  static double metersToInches(double meters) => meters * 39.37007874;

  /// Converts meters to feet (1 foot = 12 inches = 0.3048 m).
  static double metersToFeet(double meters) => meters * 3.280839895;

  /// Checks whether a measured distance lies inside the validated everyday AR range.
  static bool isWithinRecommendedRange(double meters) {
    if (meters.isNaN || meters.isInfinite || meters < 0) return false;
    return meters >= minValidatedMeters && meters <= maxValidatedMeters;
  }

  /// Formats canonical metric distance into the selected display unit
  /// with sensible precision that avoids false sub-millimeter claims (PRD FR-047).
  static String formatDistance(double meters, MeasurementUnit unit) {
    if (meters.isNaN || meters.isInfinite || meters < 0) {
      return '--';
    }

    switch (unit) {
      case MeasurementUnit.mm:
        return '${metersToMillimeters(meters).round()} mm';
      case MeasurementUnit.cm:
        return '${metersToCentimeters(meters).toStringAsFixed(1)} cm';
      case MeasurementUnit.m:
        return '${meters.toStringAsFixed(2)} m';
      case MeasurementUnit.inch:
        return '${metersToInches(meters).toStringAsFixed(1)} in';
      case MeasurementUnit.feet:
        final totalInches = metersToInches(meters);
        int feet = totalInches ~/ 12;
        double remainingInches = totalInches - (feet * 12);
        // Handle rounding carry (e.g., 11.96 -> 12.0 becomes next foot)
        if (remainingInches >= 11.95) {
          feet += 1;
          remainingInches = 0.0;
        }
        return "$feet' ${remainingInches.toStringAsFixed(1)}\"";
    }
  }
}

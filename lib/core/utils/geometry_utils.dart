import 'dart:math' as math;

/// Utility class for AR 3D metric Euclidean geometry calculations.
class GeometryUtils {
  GeometryUtils._();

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

  /// Converts meters to centimeters
  static double metersToCentimeters(double meters) => meters * 100.0;

  /// Converts meters to millimeters
  static double metersToMillimeters(double meters) => meters * 1000.0;

  /// Converts meters to inches (1 inch = 0.0254 meters)
  static double metersToInches(double meters) => meters * 39.37007874;

  /// Converts meters to feet (1 foot = 0.3048 meters)
  static double metersToFeet(double meters) => meters * 3.280839895;
}


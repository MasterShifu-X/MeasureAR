import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';

void main() {
  group('GeometryUtils 3D Euclidean Distance Tests', () {
    test('Identical points return zero distance', () {
      final d = GeometryUtils.calculateDistanceMeters(
        x1: 1.25,
        y1: -0.5,
        z1: 2.0,
        x2: 1.25,
        y2: -0.5,
        z2: 2.0,
      );
      expect(d, closeTo(0.0, 1e-9));
    });

    test('1 meter on X axis (0,0,0) to (1,0,0) returns 1.0 meter', () {
      final d = GeometryUtils.calculateDistanceMeters(
        x1: 0,
        y1: 0,
        z1: 0,
        x2: 1,
        y2: 0,
        z2: 0,
      );
      expect(d, closeTo(1.0, 1e-9));
    });

    test('3-4-5 Pythagorean triangle (0,0,0) to (0,3,4) returns 5.0 meters', () {
      final d = GeometryUtils.calculateDistanceMeters(
        x1: 0,
        y1: 0,
        z1: 0,
        x2: 0,
        y2: 3,
        z2: 4,
      );
      expect(d, closeTo(5.0, 1e-9));
    });

    test('Unit conversions match PRD specifications', () {
      const oneMeter = 1.0;
      expect(GeometryUtils.metersToCentimeters(oneMeter), closeTo(100.0, 1e-6));
      expect(GeometryUtils.metersToMillimeters(oneMeter), closeTo(1000.0, 1e-6));
      expect(GeometryUtils.metersToInches(oneMeter), closeTo(39.37007874, 1e-4));
      expect(GeometryUtils.metersToFeet(oneMeter), closeTo(3.280839895, 1e-4));
    });

    test('formatDistance handles all five units and feet carry-over', () {
      expect(GeometryUtils.formatDistance(0.426, MeasurementUnit.mm), '426 mm');
      expect(GeometryUtils.formatDistance(0.426, MeasurementUnit.cm), '42.6 cm');
      expect(GeometryUtils.formatDistance(1.234, MeasurementUnit.m), '1.23 m');
      expect(GeometryUtils.formatDistance(0.254, MeasurementUnit.inch), '10.0 in');
      expect(GeometryUtils.formatDistance(0.3048, MeasurementUnit.feet), "1' 0.0\"");
      // Just below 12 inches -> carry cleanly to 1' 0.0" rather than 0' 12.0"
      expect(GeometryUtils.formatDistance(0.3045, MeasurementUnit.feet), "1' 0.0\"");
      expect(GeometryUtils.formatDistance(double.nan, MeasurementUnit.cm), '--');
    });

    test('isWithinRecommendedRange validates bounds', () {
      expect(GeometryUtils.isWithinRecommendedRange(0.005), isFalse);
      expect(GeometryUtils.isWithinRecommendedRange(0.35), isTrue);
      expect(GeometryUtils.isWithinRecommendedRange(20.0), isFalse);
      expect(GeometryUtils.isWithinRecommendedRange(double.nan), isFalse);
    });

    test('Throws on NaN or Infinity coordinates', () {
      expect(
        () => GeometryUtils.calculateDistanceMeters(
          x1: double.nan,
          y1: 0,
          z1: 0,
          x2: 1,
          y2: 0,
          z2: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => GeometryUtils.calculateDistanceMeters(
          x1: 0,
          y1: 0,
          z1: 0,
          x2: double.infinity,
          y2: 0,
          z2: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}

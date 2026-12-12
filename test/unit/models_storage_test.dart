import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/core/services/storage_service.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('StorageService & Domain Models Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Settings persist and reload accurately', () async {
      final storage = StorageService();
      const updated = AppSettings(
        defaultUnit: MeasurementUnit.inch,
        hapticsEnabled: false,
        showPlaneVisualization: false,
        onboardingCompleted: true,
      );

      await storage.saveSettings(updated);
      final loaded = await storage.loadSettings();

      expect(loaded.defaultUnit, MeasurementUnit.inch);
      expect(loaded.hapticsEnabled, isFalse);
      expect(loaded.showPlaneVisualization, isFalse);
      expect(loaded.onboardingCompleted, isTrue);
    });

    test('Saved sessions persist newest-first and support delete/clear', () async {
      final storage = StorageService();
      final t1 = DateTime(2026, 12, 12, 10, 0);
      final t2 = DateTime(2026, 12, 12, 11, 0);

      final ptA = CapturedPoint(
        id: 'p1',
        x: 0,
        y: 0,
        z: 0,
        distanceToCamera: 0.5,
        createdAt: t1,
      );
      final ptB = CapturedPoint(
        id: 'p2',
        x: 0.5,
        y: 0,
        z: 0,
        distanceToCamera: 0.5,
        createdAt: t1,
      );

      final older = MeasurementSession(
        id: 's1',
        title: 'Desk Width',
        createdAt: t1,
        measurements: [
          CompletedMeasurement(
            id: 'm1',
            sequenceNumber: 1,
            distanceMeters: 0.5,
            startPoint: ptA,
            endPoint: ptB,
            qualityStatus: 'Ready',
            createdAt: t1,
          ),
        ],
      );

      final newer = MeasurementSession(
        id: 's2',
        title: 'Box Height',
        createdAt: t2,
        measurements: [
          CompletedMeasurement(
            id: 'm2',
            sequenceNumber: 1,
            distanceMeters: 0.3,
            startPoint: ptA,
            endPoint: ptB,
            qualityStatus: 'Ready',
            createdAt: t2,
          ),
        ],
      );

      await storage.saveSession(older);
      await storage.saveSession(newer);

      final loaded = await storage.loadSessions();
      expect(loaded.length, 2);
      expect(loaded.first.id, 's2');
      expect(loaded.last.id, 's1');

      await storage.deleteSession('s2');
      final afterDelete = await storage.loadSessions();
      expect(afterDelete.length, 1);
      expect(afterDelete.first.id, 's1');

      await storage.clearAllSessions();
      expect(await storage.loadSessions(), isEmpty);
    });
  });

  group('AppleMotion Physics Helpers', () {
    test('projectMomentum projects exponentially in velocity direction', () {
      expect(AppleMotion.projectMomentum(0), 0.0);
      expect(AppleMotion.projectMomentum(1000), greaterThan(100));
      expect(AppleMotion.projectMomentum(-1000), lessThan(-100));
    });

    test('rubberband applies progressive diminishing resistance', () {
      final small = AppleMotion.rubberband(10, 400);
      final large = AppleMotion.rubberband(1000, 400);
      expect(small, greaterThan(0));
      expect(large, lessThan(400));
      expect(large / 1000, lessThan(small / 10));
    });
  });
}


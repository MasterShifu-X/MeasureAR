import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/core/services/storage_service.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
  });

  StorageService createTempStorage() {
    final tempDir = Directory.systemTemp.createTempSync('measure_ar_db_test_');
    final storage = StorageService(
      databasePathOverride: p.join(tempDir.path, 'measure_ar_test.db'),
      databaseFactoryOverride: databaseFactoryFfiNoIsolate,
      deviceModel: 'Infinix Note 50X 5G',
    );
    addTearDown(() async {
      await storage.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    return storage;
  }

  group('StorageService & Domain Models Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Settings persist and reload accurately', () async {
      final storage = createTempStorage();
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

    test(
      'Saved sessions persist in SQLite newest-first, cascade delete, and clear',
      () async {
        final storage = createTempStorage();
        final t1 = DateTime(2026, 12, 12, 10, 0);
        final t2 = DateTime(2026, 12, 12, 11, 0);

        final ptA = CapturedPoint(
          id: 'p1',
          x: 0.1,
          y: -0.2,
          z: -0.8,
          distanceToCamera: 0.83,
          hitType: HitQualityType.planePolygon,
          planeOrientation: 'horizontal_up',
          createdAt: t1,
        );
        final ptB = CapturedPoint(
          id: 'p2',
          x: 0.6,
          y: -0.2,
          z: -0.8,
          distanceToCamera: 1.0,
          hitType: HitQualityType.depth,
          planeOrientation: 'surface',
          createdAt: t1,
        );

        final older = MeasurementSession(
          id: 's1',
          title: 'Desk Width',
          note: 'Wooden surface',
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
              note: 'Front edge',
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
        expect(loaded.last.note, 'Wooden surface');
        expect(loaded.last.measurements.first.startPoint.x, closeTo(0.1, 1e-6));
        expect(
          loaded.last.measurements.first.startPoint.hitType,
          HitQualityType.planePolygon,
        );
        expect(
          loaded.last.measurements.first.endPoint.hitType,
          HitQualityType.depth,
        );

        await storage.deleteSession('s2');
        final afterDelete = await storage.loadSessions();
        expect(afterDelete.length, 1);
        expect(afterDelete.first.id, 's1');

        final db = await storage.databaseForTesting;
        final orphanedRows = await db.query(
          'measurements',
          where: 'session_id = ?',
          whereArgs: ['s2'],
        );
        expect(orphanedRows, isEmpty);

        await storage.clearAllSessions();
        expect(await storage.loadSessions(), isEmpty);
        expect(await db.query('measurements'), isEmpty);
      },
    );

    test('Migrates legacy SharedPreferences JSON sessions into SQLite once',
        () async {
      final t1 = DateTime(2026, 12, 12, 9, 30);
      final legacySession = MeasurementSession(
        id: 'legacy_s1',
        title: 'Legacy Session',
        createdAt: t1,
        measurements: [
          CompletedMeasurement(
            id: 'legacy_m1',
            sequenceNumber: 1,
            distanceMeters: 1.25,
            startPoint: CapturedPoint(
              id: 'lp1',
              x: 0,
              y: 0,
              z: -1,
              distanceToCamera: 1,
              createdAt: t1,
            ),
            endPoint: CapturedPoint(
              id: 'lp2',
              x: 1.25,
              y: 0,
              z: -1,
              distanceToCamera: 1.6,
              createdAt: t1,
            ),
            qualityStatus: 'Ready',
            createdAt: t1,
          ),
        ],
      );

      SharedPreferences.setMockInitialValues({
        'measure_ar_sessions_v1': jsonEncode([legacySession.toJson()]),
      });

      final storage = createTempStorage();
      final sessions = await storage.loadSessions();

      expect(sessions.length, 1);
      expect(sessions.first.id, 'legacy_s1');
      expect(sessions.first.measurements.first.distanceMeters, 1.25);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('measure_ar_sessions_v1'), isNull);
    });

    test('Schema script and sample seed SQL execute cleanly in SQLite',
        () async {
      final storage = createTempStorage();
      final db = await storage.databaseForTesting;

      final schemaTables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name ASC",
      );
      final tableNames = schemaTables.map((r) => r['name'] as String).toSet();
      expect(tableNames, containsAll(['measurement_sessions', 'measurements']));

      final seedScript = await File('database/sample_seed.sql').readAsString();
      final seedStatements = StorageService.splitSqlStatements(seedScript);
      expect(seedStatements.length, greaterThanOrEqualTo(3));

      for (final statement in seedStatements) {
        if (statement.toUpperCase().startsWith('SELECT')) {
          final rows = await db.rawQuery(statement);
          expect(rows.length, 1);
          expect(rows.first['measurement_count'], 2);
          expect(rows.first['total_distance_m'], closeTo(1.8, 1e-4));
        } else {
          await db.execute(statement);
        }
      }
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

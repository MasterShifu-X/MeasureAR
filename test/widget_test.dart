import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/core/services/ar_capability_service.dart';
import 'package:measure_ar/core/services/storage_service.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:measure_ar/features/measure/presentation/screens/measure_screen.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_spring_button.dart';
import 'package:measure_ar/features/measure/presentation/widgets/history_sheet.dart';
import 'package:measure_ar/features/measure/presentation/widgets/settings_guide_sheet.dart';
import 'package:measure_ar/main.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeUnsupportedArService extends ArCapabilityService {
  @override
  Future<ArDiagnostics> checkDeviceCapabilities() async {
    return const ArDiagnostics(
      availability: ArAvailabilityStatus.unsupported,
      rawAvailabilityCode: 'UNSUPPORTED_DEVICE_NOT_CAPABLE',
      depthSupported: false,
    );
  }
}

class _FakeNeedsInstallArService extends ArCapabilityService {
  @override
  Future<ArDiagnostics> checkDeviceCapabilities() async {
    return const ArDiagnostics(
      availability: ArAvailabilityStatus.supportedNeedsInstall,
      rawAvailabilityCode: 'SUPPORTED_NOT_INSTALLED',
      depthSupported: false,
    );
  }
}

class _MemoryTestStorageService extends StorageService {
  AppSettings _settings = const AppSettings();
  final List<MeasurementSession> _sessions = [];

  @override
  Future<AppSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<List<MeasurementSession>> loadSessions() async =>
      List.unmodifiable(_sessions);

  @override
  Future<void> saveSession(MeasurementSession session) async {
    _sessions.removeWhere((s) => s.id == session.id);
    _sessions.insert(0, session);
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    _sessions.removeWhere((s) => s.id == sessionId);
  }

  @override
  Future<void> clearAllSessions() async {
    _sessions.clear();
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MeasureArApp builds cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const MeasureArApp());
    expect(find.byType(MeasureArApp), findsOneWidget);
  });

  testWidgets(
      'AppleSpringButton triggers on tap and cancels when dragged outside',
      (WidgetTester tester) async {
    int count = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppleSpringButton(
              onPressed: () => count++,
              child: const SizedBox(width: 80, height: 80),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(AppleSpringButton));
    await tester.pumpAndSettle();
    expect(count, 1);

    final center = tester.getCenter(find.byType(AppleSpringButton));
    final gesture = await tester.startGesture(center);
    await gesture.moveTo(center + const Offset(200, 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(count, 1);
  });

  StorageService createTestStorage() {
    final tempDir = Directory.systemTemp.createTempSync('measure_ar_widget_');
    final storage = StorageService(
      databasePathOverride: p.join(tempDir.path, 'widget_measure_ar.db'),
      databaseFactoryOverride: databaseFactoryFfiNoIsolate,
    );
    addTearDown(() async {
      await storage.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    return storage;
  }

  testWidgets('Permission denied renders Apple camera access fallback UI',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MeasureScreen(
          capabilityService: _FakeUnsupportedArService(),
          storageService: _MemoryTestStorageService(),
          checkCameraPermission: () async => PermissionStatus.denied,
          requestCameraPermission: () async => PermissionStatus.denied,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera Access Needed'), findsOneWidget);
    expect(find.text('Allow Camera Access'), findsOneWidget);
  });

  testWidgets('Unsupported ARCore device displays clear Apple fallback UI',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MeasureScreen(
          capabilityService: _FakeUnsupportedArService(),
          storageService: _MemoryTestStorageService(),
          checkCameraPermission: () async => PermissionStatus.granted,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AR Measurement Unavailable'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('Missing ARCore services shows install button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MeasureScreen(
          capabilityService: _FakeNeedsInstallArService(),
          storageService: _MemoryTestStorageService(),
          checkCameraPermission: () async => PermissionStatus.granted,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Google Play Services for AR Required'), findsOneWidget);
    expect(find.text('Install AR Services'), findsOneWidget);
  });

  testWidgets('SettingsGuideSheetContent switches units cleanly',
      (WidgetTester tester) async {
    AppSettings latest = const AppSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsGuideSheetContent(
            settings: latest,
            diagnostics: const ArDiagnostics(
              availability: ArAvailabilityStatus.supportedInstalled,
              rawAvailabilityCode: 'SUPPORTED_INSTALLED',
              depthSupported: true,
            ),
            detectedPlaneCount: 2,
            onUpdateSettings: (s) => latest = s,
            onReplayGuide: () {},
          ),
        ),
      ),
    );

    expect(find.text('SUPPORTED_INSTALLED'), findsOneWidget);
    expect(find.text('Supported (Automatic)'), findsOneWidget);

    await tester.tap(find.text('in'));
    await tester.pumpAndSettle();
    expect(latest.defaultUnit, MeasurementUnit.inch);
  });

  testWidgets('HistorySheetContent shows measurements and total length',
      (WidgetTester tester) async {
    final now = DateTime(2026, 12, 12, 14, 30);
    final ptA = CapturedPoint(
      id: 'p1',
      x: 0,
      y: 0,
      z: 0,
      distanceToCamera: 0.4,
      createdAt: now,
    );
    final ptB = CapturedPoint(
      id: 'p2',
      x: 0.25,
      y: 0,
      z: 0,
      distanceToCamera: 0.4,
      createdAt: now,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistorySheetContent(
            activeMeasurements: [
              CompletedMeasurement(
                id: 'm1',
                sequenceNumber: 1,
                distanceMeters: 0.25,
                startPoint: ptA,
                endPoint: ptB,
                qualityStatus: 'Ready',
                createdAt: now,
              ),
            ],
            savedSessions: const [],
            selectedUnit: MeasurementUnit.cm,
            onDeleteActiveMeasurement: (_) {},
            onSelectActiveMeasurement: (_) {},
            onSaveCurrentSession: (_, _) async {},
            onDeleteSavedSession: (_) async {},
            onClearSavedHistory: () async {},
            onCopyAllActive: () {},
          ),
        ),
      ),
    );

    expect(find.text('25.0 cm'), findsNWidgets(2));
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('MeasureScreen displays SQLite-persisted sessions in History',
      (WidgetTester tester) async {
    final storage = createTestStorage();

    final now = DateTime(2026, 12, 14, 15, 0);
    await tester.runAsync(() async {
      await storage.saveSession(
        MeasurementSession(
          id: 'sql_s1',
          title: 'Monitor Width',
          createdAt: now,
          measurements: [
            CompletedMeasurement(
              id: 'sql_m1',
              sequenceNumber: 1,
              distanceMeters: 0.61,
              startPoint: CapturedPoint(
                id: 'sp1',
                x: 0,
                y: 0,
                z: -0.9,
                distanceToCamera: 0.9,
                createdAt: now,
              ),
              endPoint: CapturedPoint(
                id: 'sp2',
                x: 0.61,
                y: 0,
                z: -0.9,
                distanceToCamera: 1.09,
                createdAt: now,
              ),
              qualityStatus: 'Ready',
              createdAt: now,
            ),
          ],
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MeasureScreen(
          capabilityService: _FakeUnsupportedArService(),
          storageService: storage,
          checkCameraPermission: () async => PermissionStatus.granted,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Monitor Width'), findsOneWidget);
    expect(find.textContaining('Total 61.0 cm'), findsOneWidget);

    await tester.tap(find.text('Monitor Width'));
    await tester.pumpAndSettle();

    expect(find.text('61.0 cm'), findsOneWidget);
  });
}

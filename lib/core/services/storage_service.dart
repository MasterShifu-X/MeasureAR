import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Local-first storage combining [SharedPreferences] for lightweight settings
/// with an on-device SQLite database (`measure_ar.db`) initialized from
/// `database/measure_ar.sql` for saved sessions and measurements.
class StorageService {
  static const String _settingsKey = 'measure_ar_settings_v1';
  static const String _legacySessionsKey = 'measure_ar_sessions_v1';
  static const String _sessionsMigratedKey = 'measure_ar_sessions_migrated_v1';
  static const String databaseFileName = 'measure_ar.db';
  static const String schemaAssetPath = 'database/measure_ar.sql';
  static const int databaseVersion = 1;
  static const String _defaultAppVersion = '1.0.0+1';

  final String? _databasePathOverride;
  final DatabaseFactory? _databaseFactoryOverride;
  final AssetBundle? _assetBundle;
  final String? _deviceModel;
  final String _appVersion;

  Database? _database;
  Future<Database>? _openingDatabase;

  StorageService({
    this._databasePathOverride,
    this._databaseFactoryOverride,
    this._assetBundle,
    this._deviceModel,
    this._appVersion = _defaultAppVersion,
  });

  Future<AppSettings> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw == null || raw.isEmpty) {
        return const AppSettings();
      }
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<MeasurementSession>> loadSessions() async {
    try {
      final db = await _getDatabase();
      await _migrateLegacyJsonSessionsIfNeeded(db);

      final sessionRows = await db.query(
        'measurement_sessions',
        orderBy: 'created_at DESC',
      );
      if (sessionRows.isEmpty) {
        return const [];
      }

      final measurementRows = await db.query(
        'measurements',
        orderBy: 'session_id ASC, sequence_number ASC, created_at ASC',
      );

      final measurementsBySession = <String, List<CompletedMeasurement>>{};
      for (final row in measurementRows) {
        final sessionId = row['session_id'] as String? ?? '';
        if (sessionId.isEmpty) continue;
        measurementsBySession
            .putIfAbsent(sessionId, () => <CompletedMeasurement>[])
            .add(_measurementFromRow(row));
      }

      final sessions = sessionRows.map((row) {
        final sessionId = row['id'] as String;
        return MeasurementSession(
          id: sessionId,
          title: row['title'] as String? ?? 'Saved Session',
          createdAt: _parseDateTime(row['created_at'] as String?),
          measurements: List.unmodifiable(
            measurementsBySession[sessionId] ?? const <CompletedMeasurement>[],
          ),
          note: row['note'] as String?,
        );
      }).toList();

      sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sessions;
    } catch (e) {
      debugPrint('StorageService.loadSessions error: $e');
      return const [];
    }
  }

  Future<void> saveSession(MeasurementSession session) async {
    final db = await _getDatabase();
    await _saveSessionToDatabase(db, session);
  }

  Future<void> deleteSession(String sessionId) async {
    try {
      final db = await _getDatabase();
      await db.delete(
        'measurement_sessions',
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    } catch (e) {
      debugPrint('StorageService.deleteSession error: $e');
    }
  }

  Future<void> clearAllSessions() async {
    try {
      final db = await _getDatabase();
      await db.transaction((txn) async {
        await txn.delete('measurements');
        await txn.delete('measurement_sessions');
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacySessionsKey);
      await prefs.setBool(_sessionsMigratedKey, true);
    } catch (e) {
      debugPrint('StorageService.clearAllSessions error: $e');
    }
  }

  Future<void> close() async {
    final pending = _openingDatabase;
    if (pending != null) {
      try {
        final db = await pending;
        await db.close();
      } catch (_) {}
      _openingDatabase = null;
      _database = null;
      return;
    }
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  @visibleForTesting
  Future<Database> get databaseForTesting => _getDatabase();

  @visibleForTesting
  static List<String> splitSqlStatements(String script) {
    final uncommented = script
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('--'))
        .join('\n');
    return uncommented
        .split(';')
        .map((stmt) => stmt.trim())
        .where((stmt) => stmt.isNotEmpty)
        .toList();
  }

  Future<Database> _getDatabase() async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final pending = _openingDatabase;
    if (pending != null) {
      return pending;
    }

    final future = _openDatabase();
    _openingDatabase = future;
    try {
      final db = await future;
      _database = db;
      return db;
    } finally {
      _openingDatabase = null;
    }
  }

  Future<Database> _openDatabase() async {
    final factory = _databaseFactoryOverride;
    final dbPath = _databasePathOverride ??
        p.join(
          factory != null
              ? await factory.getDatabasesPath()
              : await getDatabasesPath(),
          databaseFileName,
        );
    final options = OpenDatabaseOptions(
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        final script =
            await (_assetBundle ?? rootBundle).loadString(schemaAssetPath);
        final statements = splitSqlStatements(script);
        final batch = db.batch();
        for (final statement in statements) {
          batch.execute(statement);
        }
        await batch.commit(noResult: true);
      },
    );
    if (factory != null) {
      return factory.openDatabase(dbPath, options: options);
    }
    return openDatabase(
      dbPath,
      version: options.version,
      onConfigure: options.onConfigure,
      onCreate: options.onCreate,
    );
  }

  Future<void> _saveSessionToDatabase(
    DatabaseExecutor executor,
    MeasurementSession session, {
    ConflictAlgorithm conflictAlgorithm = ConflictAlgorithm.replace,
  }) async {
    final createdIso = session.createdAt.toIso8601String();
    final sessionRow = <String, Object?>{
      'id': session.id,
      'title': session.title,
      'created_at': createdIso,
      'updated_at': DateTime.now().toIso8601String(),
      'device_model': _deviceModel ?? 'Android ARCore Device',
      'app_version': _appVersion,
      'note': session.note,
    };

    if (executor is Database) {
      await executor.transaction((txn) async {
        await _writeSessionRows(txn, session, sessionRow, conflictAlgorithm);
      });
    } else {
      await _writeSessionRows(
        executor,
        session,
        sessionRow,
        conflictAlgorithm,
      );
    }
  }

  Future<void> _writeSessionRows(
    DatabaseExecutor txn,
    MeasurementSession session,
    Map<String, Object?> sessionRow,
    ConflictAlgorithm conflictAlgorithm,
  ) async {
    await txn.insert(
      'measurement_sessions',
      sessionRow,
      conflictAlgorithm: conflictAlgorithm,
    );
    if (conflictAlgorithm == ConflictAlgorithm.replace) {
      await txn.delete(
        'measurements',
        where: 'session_id = ?',
        whereArgs: [session.id],
      );
    }
    for (final measurement in session.measurements) {
      await txn.insert(
        'measurements',
        _measurementToRow(session.id, measurement),
        conflictAlgorithm: conflictAlgorithm,
      );
    }
  }

  Future<void> _migrateLegacyJsonSessionsIfNeeded(Database db) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_sessionsMigratedKey) == true) {
        return;
      }

      final raw = prefs.getString(_legacySessionsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final legacySessions = decoded
            .map(
              (e) => MeasurementSession.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
        if (legacySessions.isNotEmpty) {
          await db.transaction((txn) async {
            for (final session in legacySessions) {
              await _saveSessionToDatabase(
                txn,
                session,
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          });
        }
        await prefs.remove(_legacySessionsKey);
      }
      await prefs.setBool(_sessionsMigratedKey, true);
    } catch (e) {
      debugPrint('Legacy session migration skipped: $e');
    }
  }

  Map<String, Object?> _measurementToRow(
    String sessionId,
    CompletedMeasurement measurement,
  ) {
    return <String, Object?>{
      'id': measurement.id,
      'session_id': sessionId,
      'sequence_number': measurement.sequenceNumber,
      'start_point_id': measurement.startPoint.id,
      'start_x_m': measurement.startPoint.x,
      'start_y_m': measurement.startPoint.y,
      'start_z_m': measurement.startPoint.z,
      'start_distance_to_camera_m': measurement.startPoint.distanceToCamera,
      'hit_type_start': measurement.startPoint.hitType.name,
      'start_plane_orientation': measurement.startPoint.planeOrientation,
      'start_created_at': measurement.startPoint.createdAt.toIso8601String(),
      'end_point_id': measurement.endPoint.id,
      'end_x_m': measurement.endPoint.x,
      'end_y_m': measurement.endPoint.y,
      'end_z_m': measurement.endPoint.z,
      'end_distance_to_camera_m': measurement.endPoint.distanceToCamera,
      'hit_type_end': measurement.endPoint.hitType.name,
      'end_plane_orientation': measurement.endPoint.planeOrientation,
      'end_created_at': measurement.endPoint.createdAt.toIso8601String(),
      'distance_m': measurement.distanceMeters,
      'quality_status': measurement.qualityStatus,
      'created_at': measurement.createdAt.toIso8601String(),
      'note': measurement.note,
    };
  }

  CompletedMeasurement _measurementFromRow(Map<String, Object?> row) {
    final createdAt = _parseDateTime(row['created_at'] as String?);
    final startPoint = CapturedPoint(
      id: row['start_point_id'] as String? ?? '',
      x: (row['start_x_m'] as num).toDouble(),
      y: (row['start_y_m'] as num).toDouble(),
      z: (row['start_z_m'] as num).toDouble(),
      distanceToCamera:
          (row['start_distance_to_camera_m'] as num?)?.toDouble() ?? 0.0,
      hitType: _parseHitQuality(row['hit_type_start'] as String?),
      planeOrientation:
          row['start_plane_orientation'] as String? ?? 'surface',
      createdAt: _parseDateTime(row['start_created_at'] as String?, createdAt),
    );
    final endPoint = CapturedPoint(
      id: row['end_point_id'] as String? ?? '',
      x: (row['end_x_m'] as num).toDouble(),
      y: (row['end_y_m'] as num).toDouble(),
      z: (row['end_z_m'] as num).toDouble(),
      distanceToCamera:
          (row['end_distance_to_camera_m'] as num?)?.toDouble() ?? 0.0,
      hitType: _parseHitQuality(row['hit_type_end'] as String?),
      planeOrientation: row['end_plane_orientation'] as String? ?? 'surface',
      createdAt: _parseDateTime(row['end_created_at'] as String?, createdAt),
    );

    return CompletedMeasurement(
      id: row['id'] as String,
      sequenceNumber: (row['sequence_number'] as num?)?.toInt() ?? 1,
      distanceMeters: (row['distance_m'] as num).toDouble(),
      startPoint: startPoint,
      endPoint: endPoint,
      qualityStatus: row['quality_status'] as String? ?? 'Ready',
      createdAt: createdAt,
      note: row['note'] as String?,
    );
  }

  HitQualityType _parseHitQuality(String? raw) {
    return HitQualityType.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => HitQualityType.unknown,
    );
  }

  DateTime _parseDateTime(String? raw, [DateTime? fallback]) {
    return DateTime.tryParse(raw ?? '') ?? fallback ?? DateTime.now();
  }
}

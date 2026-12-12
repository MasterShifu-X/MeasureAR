import 'dart:convert';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local-first storage for app preferences and saved measurement sessions.
class StorageService {
  static const String _settingsKey = 'measure_ar_settings_v1';
  static const String _sessionsKey = 'measure_ar_sessions_v1';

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
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionsKey);
      if (raw == null || raw.isEmpty) {
        return const [];
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      final sessions = decoded
          .map(
            (e) => MeasurementSession.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();
      sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return sessions;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveSession(MeasurementSession session) async {
    final existing = await loadSessions();
    final updated = [
      session,
      ...existing.where((s) => s.id != session.id),
    ];
    await _persistSessions(updated);
  }

  Future<void> deleteSession(String sessionId) async {
    final existing = await loadSessions();
    final updated = existing.where((s) => s.id != sessionId).toList();
    await _persistSessions(updated);
  }

  Future<void> clearAllSessions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionsKey);
  }

  Future<void> _persistSessions(List<MeasurementSession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(sessions.map((s) => s.toJson()).toList());
    await prefs.setString(_sessionsKey, encoded);
  }
}


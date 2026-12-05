import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Offline-first local storage (Android, iOS, Web/PWA via localStorage).
/// Nothing is sent to any server. Children's data never leaves the device.
///
/// Repository boundary: the rest of the app only talks to [LocalStore], so this can be
/// swapped for Drift/SQLite + Supabase sync later without touching the UI (see DEVELOPMENT_STATUS.md).
class LocalStore {
  static const _key = 'focuslock_data_v1';
  static const schemaVersion = 1;

  Future<Map<String, dynamic>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    data['schemaVersion'] = schemaVersion;
    data['savedAt'] = DateTime.now().toUtc().toIso8601String();
    await prefs.setString(_key, jsonEncode(data));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

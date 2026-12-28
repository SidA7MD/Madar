import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded in `main()` before the first frame and injected with an override.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider in main()'),
);

final storageProvider = Provider<Storage>(
  (ref) => Storage(ref.watch(sharedPreferencesProvider)),
);

/// Thin wrapper over [SharedPreferences] that owns the storage keys.
class Storage {
  Storage(this._prefs);

  final SharedPreferences _prefs;

  static const currentSchemaVersion = 1;

  static const kSchemaVersion = 'schema_version';
  static const kPrayers = 'prayers';
  static const kCounters = 'counters';
  static const kSettings = 'settings';

  int? get schemaVersion => _prefs.getInt(kSchemaVersion);
  Future<void> setSchemaVersion(int v) => _prefs.setInt(kSchemaVersion, v);

  List<Map<String, dynamic>>? readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded.whereType<Map<String, dynamic>>().toList();
    } on FormatException {
      return null;
    }
  }

  Map<String, dynamic>? readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> writeJson(String key, Object value) =>
      _prefs.setString(key, jsonEncode(value));
}

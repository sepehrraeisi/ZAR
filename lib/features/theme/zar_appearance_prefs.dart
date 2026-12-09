import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'zar_appearance.dart';

/// Per-user appearance preferences. No secrets / financial snapshots.
class ZarAppearancePrefs {
  ZarAppearancePrefs({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static String keyFor(String userId) =>
      'zar_appearance_v1_${userId.trim()}';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<ZarAppearanceSettings> read(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) return const ZarAppearanceSettings();
    final prefs = await _store();
    final raw = prefs.getString(keyFor(id));
    if (raw == null || raw.isEmpty) return const ZarAppearanceSettings();
    try {
      final map = Map<String, Object?>.from(jsonDecode(raw) as Map);
      return ZarAppearanceSettings.fromMap(map);
    } on Object {
      return const ZarAppearanceSettings();
    }
  }

  Future<void> write(String userId, ZarAppearanceSettings settings) async {
    final id = userId.trim();
    if (id.isEmpty) return;
    final prefs = await _store();
    await prefs.setString(keyFor(id), jsonEncode(settings.toMap()));
  }
}

/// In-memory store for widget/unit tests.
class InMemoryZarAppearancePrefs {
  final Map<String, ZarAppearanceSettings> _values = {};

  ZarAppearanceSettings read(String userId) =>
      _values[userId.trim()] ?? const ZarAppearanceSettings();

  void write(String userId, ZarAppearanceSettings settings) {
    _values[userId.trim()] = settings;
  }
}

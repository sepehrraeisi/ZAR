import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/accounting/zar_accounting_types.dart';

/// Per-user UI mode preference — never mutates accounting data or permissions.
class ZarAccountingModePrefs {
  ZarAccountingModePrefs({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static String keyFor(String userId) =>
      'zar_accounting_ui_mode_${userId.trim()}';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<ZarAccountingUiMode> read(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) return ZarAccountingUiMode.simple;
    final prefs = await _store();
    final raw = prefs.getString(keyFor(id));
    if (raw == null || raw.isEmpty) return ZarAccountingUiMode.simple;
    return ZarAccountingUiMode.values.firstWhere(
      (m) => m.name == raw,
      orElse: () => ZarAccountingUiMode.simple,
    );
  }

  Future<void> write(String userId, ZarAccountingUiMode mode) async {
    final id = userId.trim();
    if (id.isEmpty) return;
    final prefs = await _store();
    await prefs.setString(keyFor(id), mode.name);
  }
}

/// In-memory prefs for widget/unit tests without platform channels.
class InMemoryZarAccountingModePrefs {
  final Map<String, ZarAccountingUiMode> _modes = {};

  ZarAccountingUiMode read(String userId) =>
      _modes[userId.trim()] ?? ZarAccountingUiMode.simple;

  void write(String userId, ZarAccountingUiMode mode) {
    _modes[userId.trim()] = mode;
  }
}

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/zar_cashbox.dart';
import 'zar_cashbox_picker_field.dart';

/// Workspace-scoped "active till" used as the default on every new document.
class ZarActiveCashboxPrefs {
  ZarActiveCashboxPrefs({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static String keyFor(String businessId) =>
      'zar_active_cashbox_${businessId.trim()}';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<String?> read(String businessId) async {
    final id = businessId.trim();
    if (id.isEmpty) return null;
    final prefs = await _store();
    final raw = prefs.getString(keyFor(id))?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> write(String businessId, String cashboxId) async {
    final workspace = businessId.trim();
    final till = cashboxId.trim();
    if (workspace.isEmpty || till.isEmpty) return;
    final prefs = await _store();
    await prefs.setString(keyFor(workspace), till);
  }

  /// Resolves preferred id against active tills (falls back to default/main).
  Future<String> resolve(
    String businessId,
    Iterable<ZarCashbox> cashboxes,
  ) async {
    final preferred = await read(businessId);
    return zarInitialCashboxSelection(cashboxes, preferredId: preferred);
  }
}

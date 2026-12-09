import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_home_widget_models.dart';
import 'zar_home_widget_registry.dart';

/// Per-user + workspace Home layout. UI-only — no financial side effects.
class ZarHomeLayoutPrefs {
  ZarHomeLayoutPrefs({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static String keyFor({
    required String userId,
    required String workspaceId,
    String layoutClass = 'phone',
  }) =>
      'zar_home_layout_v1_${userId.trim()}_${workspaceId.trim()}_$layoutClass';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<ZarHomeLayout> read({
    required String userId,
    required String workspaceId,
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
    String layoutClass = 'phone',
  }) async {
    final prefs = await _store();
    final raw = prefs.getString(
      keyFor(
        userId: userId,
        workspaceId: workspaceId,
        layoutClass: layoutClass,
      ),
    );
    if (raw == null || raw.isEmpty) {
      return ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: activities,
        permissions: permissions,
      );
    }
    try {
      final map = Map<String, Object?>.from(jsonDecode(raw) as Map);
      return ZarHomeWidgetRegistry.sanitize(
        ZarHomeLayout.fromMap(map),
        activities: activities,
        permissions: permissions,
      );
    } on Object {
      return ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: activities,
        permissions: permissions,
      );
    }
  }

  Future<void> write({
    required String userId,
    required String workspaceId,
    required ZarHomeLayout layout,
    String layoutClass = 'phone',
  }) async {
    final id = userId.trim();
    final ws = workspaceId.trim();
    if (id.isEmpty || ws.isEmpty) return;
    final prefs = await _store();
    await prefs.setString(
      keyFor(userId: id, workspaceId: ws, layoutClass: layoutClass),
      jsonEncode(layout.toMap()),
    );
  }

  Future<void> clear({
    required String userId,
    required String workspaceId,
    String layoutClass = 'phone',
  }) async {
    final prefs = await _store();
    await prefs.remove(
      keyFor(
        userId: userId,
        workspaceId: workspaceId,
        layoutClass: layoutClass,
      ),
    );
  }
}

class InMemoryZarHomeLayoutPrefs {
  final Map<String, ZarHomeLayout> _values = {};

  ZarHomeLayout read({
    required String userId,
    required String workspaceId,
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
    String layoutClass = 'phone',
  }) {
    final key = ZarHomeLayoutPrefs.keyFor(
      userId: userId,
      workspaceId: workspaceId,
      layoutClass: layoutClass,
    );
    return ZarHomeWidgetRegistry.sanitize(
      _values[key],
      activities: activities,
      permissions: permissions,
    );
  }

  void write({
    required String userId,
    required String workspaceId,
    required ZarHomeLayout layout,
    String layoutClass = 'phone',
  }) {
    final key = ZarHomeLayoutPrefs.keyFor(
      userId: userId,
      workspaceId: workspaceId,
      layoutClass: layoutClass,
    );
    _values[key] = layout;
  }

  void clear({
    required String userId,
    required String workspaceId,
    String layoutClass = 'phone',
  }) {
    _values.remove(
      ZarHomeLayoutPrefs.keyFor(
        userId: userId,
        workspaceId: workspaceId,
        layoutClass: layoutClass,
      ),
    );
  }
}

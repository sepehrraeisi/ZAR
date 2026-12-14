import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/local/zar_accounting_sqlite.dart';
import '../../domain/industry/zar_industry.dart';

/// Durable industry configuration persistence (workspace + user scoped).
///
/// Production path: [ZarSqliteIndustryConfigurationRepository] using the
/// existing `zar_acct_industry_config` / `zar_acct_user_prefs` tables.
///
/// Multi-device shared PocketBase industry config remains unavailable (E3).
abstract class ZarIndustryConfigurationRepository {
  Future<ZarWorkspaceCapabilities?> loadWorkspaceCapabilities(
    String workspaceId,
  );

  /// Returns false if the write did not persist (caller must not treat as success).
  Future<bool> saveWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities capabilities,
  );

  Future<ZarUserExperiencePreferences> loadUserPreferences({
    required String workspaceId,
    required String userId,
  });

  Future<bool> saveUserPreferences({
    required String workspaceId,
    required String userId,
    required ZarUserExperiencePreferences preferences,
  });
}

/// Real durable store — reuses existing accounting SQLite schema.
class ZarSqliteIndustryConfigurationRepository
    implements ZarIndustryConfigurationRepository {
  ZarSqliteIndustryConfigurationRepository(this.db);

  final ZarAccountingSqlite db;

  @override
  Future<ZarWorkspaceCapabilities?> loadWorkspaceCapabilities(
    String workspaceId,
  ) async {
    final id = workspaceId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    final raw = db.loadIndustryConfig(id);
    if (raw == null) return null;
    try {
      return ZarWorkspaceCapabilities.fromMap(raw);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'پیکربندی فضای کاری خراب است و به دارایی پیش‌فرض تغییر نمی‌کند.',
      );
    }
  }

  @override
  Future<bool> saveWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities capabilities,
  ) async {
    final id = workspaceId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    try {
      db.saveIndustryConfig(id, capabilities.toMap());
      final loaded = db.loadIndustryConfig(id);
      if (loaded == null) return false;
      final roundtrip = ZarWorkspaceCapabilities.fromMap(loaded);
      // Semantic equality (set/map key order may differ in JSON encoding).
      return roundtrip.configuredActivities.length ==
              capabilities.configuredActivities.length &&
          roundtrip.configuredActivities.containsAll(
            capabilities.configuredActivities,
          ) &&
          roundtrip.tradingAssets.identities.map((a) => a.key).toSet().containsAll(
                capabilities.tradingAssets.identities.map((a) => a.key),
              ) &&
          roundtrip.historicallySeenAssetKeys.containsAll(
            capabilities.historicallySeenAssetKeys,
          );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ZarUserExperiencePreferences> loadUserPreferences({
    required String workspaceId,
    required String userId,
  }) async {
    final ws = workspaceId.trim();
    final uid = userId.trim();
    if (ws.isEmpty || uid.isEmpty) {
      throw const FormatException('شناسه فضای کاری/کاربر نامعتبر است.');
    }
    final raw = db.loadUserPrefs(ws, uid);
    if (raw == null) return ZarUserExperiencePreferences.newUserDefaults();
    try {
      return ZarUserExperiencePreferences.fromMap(raw);
    } catch (_) {
      throw const FormatException(
        'ترجیحات کاربر خراب است و حالت طلا به‌صورت ضمنی انتخاب نمی‌شود.',
      );
    }
  }

  @override
  Future<bool> saveUserPreferences({
    required String workspaceId,
    required String userId,
    required ZarUserExperiencePreferences preferences,
  }) async {
    final ws = workspaceId.trim();
    final uid = userId.trim();
    if (ws.isEmpty || uid.isEmpty) {
      throw const FormatException('شناسه فضای کاری/کاربر نامعتبر است.');
    }
    try {
      db.saveUserPrefs(ws, uid, preferences.toMap());
      final loaded = db.loadUserPrefs(ws, uid);
      if (loaded == null) return false;
      return jsonEncode(ZarUserExperiencePreferences.fromMap(loaded).toMap()) ==
          jsonEncode(preferences.toMap());
    } catch (_) {
      return false;
    }
  }
}

/// Unit-test / in-process mock only — NOT evidence of durable disk restart.
class ZarMockSharedPreferencesIndustryConfigurationRepository
    implements ZarIndustryConfigurationRepository {
  ZarMockSharedPreferencesIndustryConfigurationRepository({
    SharedPreferences? prefs,
  }) : _prefs = prefs;

  SharedPreferences? _prefs;

  static const _wsPrefix = 'zar_industry_ws_caps_v1_';
  static const _userPrefix = 'zar_industry_user_prefs_v1_';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<ZarWorkspaceCapabilities?> loadWorkspaceCapabilities(
    String workspaceId,
  ) async {
    final prefs = await _store();
    final raw = prefs.getString('$_wsPrefix${workspaceId.trim()}');
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) {
        throw const FormatException('پیکربندی فضای کاری نامعتبر است.');
      }
      return ZarWorkspaceCapabilities.fromMap(Map<String, Object?>.from(map));
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'پیکربندی فضای کاری خراب است و به دارایی پیش‌فرض تغییر نمی‌کند.',
      );
    }
  }

  @override
  Future<bool> saveWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities capabilities,
  ) async {
    final id = workspaceId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    final prefs = await _store();
    await prefs.setString('$_wsPrefix$id', jsonEncode(capabilities.toMap()));
    final loaded = await loadWorkspaceCapabilities(id);
    return loaded != null &&
        jsonEncode(loaded.toMap()) == jsonEncode(capabilities.toMap());
  }

  @override
  Future<ZarUserExperiencePreferences> loadUserPreferences({
    required String workspaceId,
    required String userId,
  }) async {
    final prefs = await _store();
    final raw = prefs.getString(
      '$_userPrefix${workspaceId.trim()}_${userId.trim()}',
    );
    if (raw == null || raw.trim().isEmpty) {
      return ZarUserExperiencePreferences.newUserDefaults();
    }
    final map = jsonDecode(raw);
    if (map is! Map) {
      throw const FormatException('ترجیحات کاربر نامعتبر است.');
    }
    return ZarUserExperiencePreferences.fromMap(Map<String, Object?>.from(map));
  }

  @override
  Future<bool> saveUserPreferences({
    required String workspaceId,
    required String userId,
    required ZarUserExperiencePreferences preferences,
  }) async {
    final prefs = await _store();
    final key = '$_userPrefix${workspaceId.trim()}_${userId.trim()}';
    await prefs.setString(key, jsonEncode(preferences.toMap()));
    final loaded = await loadUserPreferences(
      workspaceId: workspaceId,
      userId: userId,
    );
    return jsonEncode(loaded.toMap()) == jsonEncode(preferences.toMap());
  }
}

/// @Deprecated Use [ZarMockSharedPreferencesIndustryConfigurationRepository].
typedef ZarSharedPreferencesIndustryConfigurationRepository =
    ZarMockSharedPreferencesIndustryConfigurationRepository;

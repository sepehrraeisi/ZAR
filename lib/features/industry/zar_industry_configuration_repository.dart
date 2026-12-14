import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/industry/zar_industry.dart';

/// Durable industry configuration persistence (workspace + user scoped).
///
/// SharedPreferences is the existing local prefs path (appearance/lab pattern).
/// Multi-device shared workspace config via PocketBase is NOT implemented here —
/// no zar_workspaces industry CAS field exists yet (documented limitation).
abstract class ZarIndustryConfigurationRepository {
  Future<ZarWorkspaceCapabilities?> loadWorkspaceCapabilities(
    String workspaceId,
  );

  Future<void> saveWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities capabilities,
  );

  Future<ZarUserExperiencePreferences> loadUserPreferences(String userId);

  Future<void> saveUserPreferences(
    String userId,
    ZarUserExperiencePreferences preferences,
  );

  /// Optional permission snapshot isolation (never mutated by profile writes).
  Future<ZarUserPermissionSnapshot?> loadPermissions(String userId);

  Future<void> savePermissions(ZarUserPermissionSnapshot snapshot);
}

/// Injectable SharedPreferences-backed repository for restart/roundtrip tests.
class ZarSharedPreferencesIndustryConfigurationRepository
    implements ZarIndustryConfigurationRepository {
  ZarSharedPreferencesIndustryConfigurationRepository({
    SharedPreferences? prefs,
  }) : _prefs = prefs;

  SharedPreferences? _prefs;

  static const _wsPrefix = 'zar_industry_ws_caps_v1_';
  static const _userPrefix = 'zar_industry_user_prefs_v1_';
  static const _permPrefix = 'zar_industry_user_perms_v1_';

  Future<SharedPreferences> _store() async =>
      _prefs ??= await SharedPreferences.getInstance();

  String _wsKey(String workspaceId) => '$_wsPrefix${workspaceId.trim()}';
  String _userKey(String userId) => '$_userPrefix${userId.trim()}';
  String _permKey(String userId) => '$_permPrefix${userId.trim()}';

  @override
  Future<ZarWorkspaceCapabilities?> loadWorkspaceCapabilities(
    String workspaceId,
  ) async {
    final prefs = await _store();
    final raw = prefs.getString(_wsKey(workspaceId));
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) {
        throw const FormatException('پیکربندی فضای کاری نامعتبر است.');
      }
      return ZarWorkspaceCapabilities.fromMap(
        Map<String, Object?>.from(map),
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'پیکربندی فضای کاری خراب است و به دارایی پیش‌فرض تغییر نمی‌کند.',
      );
    }
  }

  @override
  Future<void> saveWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities capabilities,
  ) async {
    final id = workspaceId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    final prefs = await _store();
    await prefs.setString(_wsKey(id), jsonEncode(capabilities.toMap()));
  }

  @override
  Future<ZarUserExperiencePreferences> loadUserPreferences(
    String userId,
  ) async {
    final prefs = await _store();
    final raw = prefs.getString(_userKey(userId));
    if (raw == null || raw.trim().isEmpty) {
      return ZarUserExperiencePreferences.newUserDefaults();
    }
    try {
      final map = jsonDecode(raw);
      if (map is! Map) {
        throw const FormatException('ترجیحات کاربر نامعتبر است.');
      }
      return ZarUserExperiencePreferences.fromMap(
        Map<String, Object?>.from(map),
      );
    } catch (_) {
      throw const FormatException(
        'ترجیحات کاربر خراب است و حالت طلا به‌صورت ضمنی انتخاب نمی‌شود.',
      );
    }
  }

  @override
  Future<void> saveUserPreferences(
    String userId,
    ZarUserExperiencePreferences preferences,
  ) async {
    final id = userId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه کاربر نامعتبر است.');
    }
    final prefs = await _store();
    await prefs.setString(_userKey(id), jsonEncode(preferences.toMap()));
  }

  @override
  Future<ZarUserPermissionSnapshot?> loadPermissions(String userId) async {
    final prefs = await _store();
    final raw = prefs.getString(_permKey(userId));
    if (raw == null || raw.trim().isEmpty) return null;
    final map = jsonDecode(raw);
    if (map is! Map) return null;
    final m = Map<String, Object?>.from(map);
    return ZarUserPermissionSnapshot(
      userId: m['userId']! as String,
      canPostManualJournal: m['canPostManualJournal'] as bool? ?? false,
      canManageMembers: m['canManageMembers'] as bool? ?? false,
      canViewSensitiveFinancial:
          m['canViewSensitiveFinancial'] as bool? ?? false,
      canViewProfessionalReports:
          m['canViewProfessionalReports'] as bool? ?? false,
      workspaceId: m['workspaceId'] as String?,
      role: m['role'] as String?,
    );
  }

  @override
  Future<void> savePermissions(ZarUserPermissionSnapshot snapshot) async {
    final prefs = await _store();
    await prefs.setString(
      _permKey(snapshot.userId),
      jsonEncode({
        'userId': snapshot.userId,
        'canPostManualJournal': snapshot.canPostManualJournal,
        'canManageMembers': snapshot.canManageMembers,
        'canViewSensitiveFinancial': snapshot.canViewSensitiveFinancial,
        'canViewProfessionalReports': snapshot.canViewProfessionalReports,
        'workspaceId': snapshot.workspaceId,
        'role': snapshot.role,
      }),
    );
  }
}

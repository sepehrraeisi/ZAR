import '../../domain/industry/zar_industry.dart';

/// In-memory store for workspace industry config + user prefs.
///
/// Durable persistence: use [ZarSharedPreferencesIndustryConfigurationRepository].
/// This class remains for unit tests and in-process caching only.
class ZarIndustryPrefsStore {
  final Map<String, ZarWorkspaceCapabilities> _workspaceCaps = {};
  final Map<String, ZarUserExperiencePreferences> _userPrefs = {};
  final Map<String, ZarUserPermissionSnapshot> _permissions = {};

  ZarWorkspaceCapabilities? workspaceCapabilities(String workspaceId) =>
      _workspaceCaps[workspaceId.trim()];

  ZarUserExperiencePreferences userPreferences(String userId) =>
      _userPrefs[userId.trim()] ??
      ZarUserExperiencePreferences.newUserDefaults();

  ZarUserPermissionSnapshot? permissions(String userId) =>
      _permissions[userId.trim()];

  void putWorkspaceCapabilities(
    String workspaceId,
    ZarWorkspaceCapabilities caps,
  ) {
    _workspaceCaps[workspaceId.trim()] = caps;
  }

  void putUserPreferences(
    String userId,
    ZarUserExperiencePreferences prefs,
  ) {
    _userPrefs[userId.trim()] = prefs;
  }

  void putPermissions(ZarUserPermissionSnapshot snapshot) {
    _permissions[snapshot.userId.trim()] = snapshot;
  }

  ZarBusinessProfile profileFor({
    required String workspaceId,
    required String userId,
  }) {
    final caps = _workspaceCaps[workspaceId.trim()];
    if (caps == null) {
      throw const FormatException('پروفایل صنفی فضای کاری تعریف نشده است.');
    }
    return ZarBusinessProfile(
      workspaceId: workspaceId,
      capabilities: caps,
      userPreferences: userPreferences(userId),
    );
  }

  /// Profile / experience changes must not touch permission snapshots.
  ZarUserPermissionSnapshot requireUnchangedPermissions({
    required String userId,
    required ZarUserPermissionSnapshot before,
  }) {
    final after = _permissions[userId.trim()];
    if (after == null || after != before) {
      throw const FormatException(
        'تغییر پروفایل نباید مجوز امنیتی را تغییر دهد.',
      );
    }
    return after;
  }
}

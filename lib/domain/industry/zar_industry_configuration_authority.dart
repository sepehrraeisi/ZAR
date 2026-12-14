import '../accounting/zar_accounting_policy.dart';
import '../accounting/zar_asset_identity.dart';
import 'zar_business_profile.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_industry_types.dart';
import 'zar_security_permissions.dart';
import 'zar_user_experience_preferences.dart';
import 'zar_workspace_capabilities.dart';

/// Single typed authority for industry configuration mutations.
///
/// Profile/asset/UX changes must never grant permissions, change accounting
/// policy, or create/delete financial transactions.
class ZarIndustryConfigurationAuthority {
  ZarIndustryConfigurationAuthority({
    required this.workspaceId,
    required ZarWorkspaceCapabilities capabilities,
    required ZarUserExperiencePreferences userPreferences,
    required ZarUserPermissionSnapshot permissions,
    ZarAccountingPolicy? accountingPolicy,
  }) : _capabilities = capabilities,
       _userPreferences = userPreferences,
       _permissions = permissions.copy(),
       _policyVersion =
           (accountingPolicy ?? ZarAccountingPolicy.bootstrapV1).version,
       _permissionFingerprint = _fingerprint(permissions);

  final String workspaceId;
  ZarWorkspaceCapabilities _capabilities;
  ZarUserExperiencePreferences _userPreferences;
  final ZarUserPermissionSnapshot _permissions;
  final String _policyVersion;
  final String _permissionFingerprint;

  ZarWorkspaceCapabilities get capabilities => _capabilities;
  ZarUserExperiencePreferences get userPreferences => _userPreferences;
  ZarUserPermissionSnapshot get permissions => _permissions;
  String get accountingPolicyVersion => _policyVersion;

  ZarBusinessProfile get profile => ZarBusinessProfile(
    workspaceId: workspaceId,
    capabilities: _capabilities,
    userPreferences: _userPreferences,
    accountingPolicyRef: ZarAccountingPolicy(version: _policyVersion),
  );

  /// Unauthorized workspace configuration mutation — fail closed.
  void assertAuthorizedForWorkspace({
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    if (actorWorkspaceId.trim() != workspaceId.trim()) {
      throw const FormatException(
        'تغییر پیکربندی فضای کاری دیگر مجاز نیست.',
      );
    }
    if (actorPermissions.workspaceId != null &&
        actorPermissions.workspaceId!.trim() != workspaceId.trim()) {
      throw const FormatException(
        'مجوز متعلق به فضای کاری دیگری است.',
      );
    }
    if (!actorPermissions.canManageMembers &&
        actorPermissions.role != 'owner') {
      // localOwner sets role owner + canManageMembers true; revoked → false.
      throw const FormatException(
        'تغییر پیکربندی صنفی فقط برای مالک مجاز است.',
      );
    }
  }

  void setConfiguredActivities(
    Set<ZarBusinessActivity> activities, {
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    assertAuthorizedForWorkspace(
      actorWorkspaceId: actorWorkspaceId,
      actorPermissions: actorPermissions,
    );
    _capabilities = _capabilities.copyWith(enabledActivities: activities);
    _assertInvariantsUnchanged(actorPermissions);
  }

  void setTradingAssets(
    ZarEnabledTradingAssets assets, {
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    assertAuthorizedForWorkspace(
      actorWorkspaceId: actorWorkspaceId,
      actorPermissions: actorPermissions,
    );
    // Reject duplicate keys / invalid default via ZarEnabledTradingAssets ctor.
    final keys = assets.identities.map((a) => a.key).toSet();
    if (keys.length != assets.identities.length) {
      throw const FormatException('هویت دارایی تکراری مجاز نیست.');
    }
    _capabilities = _capabilities.copyWith(tradingAssets: assets);
    _assertInvariantsUnchanged(actorPermissions);
  }

  void enableAsset(
    ZarAssetIdentity identity, {
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    assertAuthorizedForWorkspace(
      actorWorkspaceId: actorWorkspaceId,
      actorPermissions: actorPermissions,
    );
    _capabilities = _capabilities.copyWith(
      tradingAssets: _capabilities.tradingAssets.enable(identity),
      historicallySeenAssetKeys: {
        ..._capabilities.historicallySeenAssetKeys,
        identity.key,
      },
    );
    _assertInvariantsUnchanged(actorPermissions);
  }

  void disableAssetForNewTrading(
    ZarAssetIdentity identity, {
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    assertAuthorizedForWorkspace(
      actorWorkspaceId: actorWorkspaceId,
      actorPermissions: actorPermissions,
    );
    _capabilities = _capabilities.disableNewTradingButKeepHistory(identity.key);
    _assertInvariantsUnchanged(actorPermissions);
  }

  void setDisplayOrder(
    List<String> orderKeys, {
    required String actorWorkspaceId,
    required ZarUserPermissionSnapshot actorPermissions,
  }) {
    assertAuthorizedForWorkspace(
      actorWorkspaceId: actorWorkspaceId,
      actorPermissions: actorPermissions,
    );
    _capabilities = _capabilities.copyWith(
      tradingAssets: _capabilities.tradingAssets.copyWith(
        displayOrderKeys: orderKeys,
      ),
    );
    _assertInvariantsUnchanged(actorPermissions);
  }

  void setUserExperience(
    ZarUserExperiencePreferences prefs, {
    required String actorUserId,
  }) {
    if (actorUserId.trim().isEmpty) {
      throw const FormatException('شناسه کاربر نامعتبر است.');
    }
    // Experience prefs are per-user; do not require workspace owner.
    _userPreferences = prefs;
    _assertInvariantsUnchanged(_permissions);
  }

  void _assertInvariantsUnchanged(ZarUserPermissionSnapshot _) {
    if (_fingerprint(_permissions) != _permissionFingerprint) {
      throw const FormatException(
        'اسنپ‌شات مجوز پس از تغییر پروفایل تغییر کرده است.',
      );
    }
    if (_policyVersion.isEmpty) {
      throw const FormatException('نسخه سیاست حسابداری نامعتبر است.');
    }
  }

  static String _fingerprint(ZarUserPermissionSnapshot p) => [
    p.userId,
    p.workspaceId ?? '',
    p.role ?? '',
    p.canPostManualJournal,
    p.canManageMembers,
    p.canViewSensitiveFinancial,
    p.canViewProfessionalReports,
  ].join('|');
}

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
/// Caller must supply a **trusted** [ZarUserPermissionSnapshot] resolved from
/// membership (or localOwner). Cached/persisted permission maps are never
/// treated as an alternative security authority.
class ZarIndustryConfigurationAuthority {
  ZarIndustryConfigurationAuthority({
    required this.workspaceId,
    required this.boundUserId,
    required ZarWorkspaceCapabilities capabilities,
    required ZarUserExperiencePreferences userPreferences,
    ZarAccountingPolicy? accountingPolicy,
  }) : _capabilities = capabilities,
       _userPreferences = userPreferences,
       _policyVersion =
           (accountingPolicy ?? ZarAccountingPolicy.bootstrapV1).version;

  final String workspaceId;

  /// User whose experience preferences this authority may mutate.
  final String boundUserId;

  ZarWorkspaceCapabilities _capabilities;
  ZarUserExperiencePreferences _userPreferences;
  final String _policyVersion;

  ZarWorkspaceCapabilities get capabilities => _capabilities;
  ZarUserExperiencePreferences get userPreferences => _userPreferences;
  String get accountingPolicyVersion => _policyVersion;

  ZarBusinessProfile get profile => ZarBusinessProfile(
    workspaceId: workspaceId,
    capabilities: _capabilities,
    userPreferences: _userPreferences,
    accountingPolicyRef: ZarAccountingPolicy(version: _policyVersion),
  );

  void _requireTrustedActor({
    required ZarUserPermissionSnapshot trustedPermissions,
    required String actorId,
  }) {
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    final bound = trustedPermissions.workspaceId;
    if (bound == null || bound.trim().isEmpty) {
      throw const FormatException('مجوز بدون workspace معتبر رد شد.');
    }
    if (bound.trim() != workspaceId.trim()) {
      throw const FormatException('دسترسی بین workspace مجاز نیست.');
    }
    if (trustedPermissions.userId.trim() != actorId.trim()) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    final role = trustedPermissions.role?.trim();
    if (role == null || role.isEmpty) {
      throw const FormatException('عضویت workspace معتبر نیست.');
    }
  }

  void _requireWorkspaceOwner({
    required ZarUserPermissionSnapshot trustedPermissions,
    required String actorId,
  }) {
    _requireTrustedActor(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    if (!trustedPermissions.canManageMembers ||
        trustedPermissions.role != 'owner') {
      throw const FormatException(
        'تغییر پیکربندی صنفی فقط برای مالک مجاز است.',
      );
    }
  }

  /// Owner gate for persisting an already-validated capabilities snapshot.
  void assertWorkspaceOwnerMutation({
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
  }

  void setConfiguredActivities(
    Set<ZarBusinessActivity> activities, {
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    _capabilities = _capabilities.copyWith(enabledActivities: activities);
  }

  void setTradingAssets(
    ZarEnabledTradingAssets assets, {
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    final keys = assets.identities.map((a) => a.key).toList();
    if (keys.toSet().length != keys.length) {
      throw const FormatException('هویت دارایی تکراری مجاز نیست.');
    }
    for (final orderKey in assets.displayOrderKeys) {
      if (!keys.contains(orderKey)) {
        throw FormatException(
          'کلید ترتیب نمایش نامعتبر است: $orderKey',
        );
      }
    }
    final previousKeys = _capabilities.tradingAssets.identities.map((a) => a.key);
    _capabilities = _capabilities.copyWith(
      tradingAssets: assets,
      historicallySeenAssetKeys: {
        ..._capabilities.historicallySeenAssetKeys,
        ...previousKeys,
      },
    );
  }

  void enableAsset(
    ZarAssetIdentity identity, {
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    _capabilities = _capabilities.copyWith(
      tradingAssets: _capabilities.tradingAssets.enable(identity),
      historicallySeenAssetKeys: {
        ..._capabilities.historicallySeenAssetKeys,
        identity.key,
      },
    );
  }

  void disableAssetForNewTrading(
    ZarAssetIdentity identity, {
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    _capabilities = _capabilities.disableNewTradingButKeepHistory(identity.key);
  }

  void setDisplayOrder(
    List<String> orderKeys, {
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireWorkspaceOwner(
      trustedPermissions: trustedPermissions,
      actorId: actorId,
    );
    final enabled = _capabilities.tradingAssets.identities.map((a) => a.key).toSet();
    for (final k in orderKeys) {
      if (!enabled.contains(k)) {
        throw FormatException('کلید ترتیب نمایش نامعتبر است: $k');
      }
    }
    _capabilities = _capabilities.copyWith(
      tradingAssets: _capabilities.tradingAssets.copyWith(
        displayOrderKeys: orderKeys,
      ),
    );
  }

  /// Preference mutations bind to [boundUserId] + trusted actor match.
  void setUserExperience(
    ZarUserExperiencePreferences prefs, {
    required String actorUserId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    if (actorUserId.trim().isEmpty ||
        trustedPermissions.userId.trim() != actorUserId.trim()) {
      throw const FormatException(
        'تغییر ترجیحات فقط برای خود کاربر مجاز است.',
      );
    }
    if (actorUserId.trim() != boundUserId.trim()) {
      throw const FormatException(
        'ترجیحات کاربر دیگر قابل تغییر نیست.',
      );
    }
    _requireTrustedActor(
      trustedPermissions: trustedPermissions,
      actorId: actorUserId,
    );
    _userPreferences = prefs;
  }

  /// Merge asset keys observed in authoritative accounting data.
  void mergeAccountingHistory(Iterable<String> assetKeys) {
    _capabilities = _capabilities.withAccountingHistory(assetKeys);
  }
}

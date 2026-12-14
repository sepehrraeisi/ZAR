import '../../domain/industry/zar_industry_configuration_authority.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/industry/zar_user_experience_preferences.dart';
import '../../domain/industry/zar_workspace_capabilities.dart';
import '../../features/industry/zar_industry_configuration_repository.dart';
import '../accounting/zar_financial_commands.dart';

/// Authorized application mutation path for industry configuration.
///
/// Connects trusted membership → workspace/user binding → validation →
/// persistence. Low-level [ZarIndustryConfigurationRepository] saves remain
/// data-layer primitives; application callers must use this boundary.
class ZarIndustryConfigurationCommands {
  ZarIndustryConfigurationCommands({
    required this.repository,
  });

  final ZarIndustryConfigurationRepository repository;

  /// Persist workspace capabilities after owner authorization + validation.
  Future<ZarFinancialCommandResult<ZarWorkspaceCapabilities>>
      saveWorkspaceCapabilities({
    required String workspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required ZarWorkspaceCapabilities capabilities,
    required String boundUserId,
    ZarUserExperiencePreferences? currentUserPreferences,
  }) async {
    try {
      // Construction validates activities/assets/order/default invariants.
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: workspaceId,
        boundUserId: boundUserId,
        capabilities: capabilities,
        userPreferences:
            currentUserPreferences ??
            ZarUserExperiencePreferences.newUserDefaults(),
      );
      auth.assertWorkspaceOwnerMutation(
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );
      // Capabilities already validated by constructors / fromMap; persist as-is.
      final ok = await repository.saveWorkspaceCapabilities(
        workspaceId,
        auth.capabilities,
      );
      if (!ok) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_persist_failed',
          denialFa: 'ذخیره پیکربندی صنفی ناموفق بود.',
        );
      }
      final loaded = await repository.loadWorkspaceCapabilities(workspaceId);
      if (loaded == null) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_persist_failed',
          denialFa: 'ذخیره پیکربندی صنفی تأیید نشد.',
        );
      }
      return ZarFinancialCommandResult.ok(loaded);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_denied',
        denialFa: e.message,
      );
    }
  }

  /// Persist user experience preferences for the bound user only.
  Future<ZarFinancialCommandResult<ZarUserExperiencePreferences>>
      saveUserPreferences({
    required String workspaceId,
    required String actorUserId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required ZarUserExperiencePreferences preferences,
    required ZarWorkspaceCapabilities capabilities,
  }) async {
    try {
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: workspaceId,
        boundUserId: actorUserId,
        capabilities: capabilities,
        userPreferences: preferences,
      );
      auth.setUserExperience(
        preferences,
        actorUserId: actorUserId,
        trustedPermissions: trustedPermissions,
      );
      final ok = await repository.saveUserPreferences(
        workspaceId: workspaceId,
        userId: actorUserId,
        preferences: auth.userPreferences,
      );
      if (!ok) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_prefs_persist_failed',
          denialFa: 'ذخیره ترجیحات کاربر ناموفق بود.',
        );
      }
      final loaded = await repository.loadUserPreferences(
        workspaceId: workspaceId,
        userId: actorUserId,
      );
      return ZarFinancialCommandResult.ok(loaded);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_prefs_denied',
        denialFa: e.message,
      );
    }
  }

  /// Disable an asset for new trading and persist when authorized.
  ///
  /// Always authorizes the actor first, then mutates the **authoritative**
  /// persisted configuration (never a caller-supplied stale snapshot).
  /// Absent enabled assets are an authorized no-op — no invented history keys.
  Future<ZarFinancialCommandResult<ZarWorkspaceCapabilities>>
      disableAssetForNewTrading({
    required String workspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String assetKey,
    required String boundUserId,
    @Deprecated('Ignored — authoritative SQLite config is loaded instead')
    ZarWorkspaceCapabilities? current,
  }) async {
    try {
      final authoritative =
          await repository.loadWorkspaceCapabilities(workspaceId);
      if (authoritative == null) {
        // Still enforce owner gate before reporting missing config.
        ZarIndustryConfigurationAuthority(
          workspaceId: workspaceId,
          boundUserId: boundUserId,
          capabilities: ZarWorkspaceCapabilities.currencyUsdOnly(),
          userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        ).assertWorkspaceOwnerMutation(
          actorId: actorId,
          trustedPermissions: trustedPermissions,
        );
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_unavailable',
          denialFa: 'پیکربندی صنفی فضای کاری برای تغییر موجود نیست.',
        );
      }

      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: workspaceId,
        boundUserId: boundUserId,
        capabilities: authoritative,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      // Authorize before either present/absent branch and before any persist.
      auth.assertWorkspaceOwnerMutation(
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );

      final match = authoritative.tradingAssets.identities
          .where((a) => a.key == assetKey.trim())
          .toList();
      if (match.isEmpty) {
        // Authorized no-op: do not inject arbitrary history keys or rewrite.
        return ZarFinancialCommandResult.ok(authoritative);
      }

      auth.disableAssetForNewTrading(
        match.single,
        actorId: actorId,
        trustedPermissions: trustedPermissions,
      );
      final ok = await repository.saveWorkspaceCapabilities(
        workspaceId,
        auth.capabilities,
      );
      if (!ok) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_persist_failed',
          denialFa: 'ذخیره پیکربندی صنفی ناموفق بود.',
        );
      }
      final loaded = await repository.loadWorkspaceCapabilities(workspaceId);
      if (loaded == null) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'industry_config_persist_failed',
          denialFa: 'ذخیره پیکربندی صنفی تأیید نشد.',
        );
      }
      return ZarFinancialCommandResult.ok(loaded);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_denied',
        denialFa: e.message,
      );
    }
  }
}

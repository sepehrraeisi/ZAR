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
  Future<ZarFinancialCommandResult<ZarWorkspaceCapabilities>>
      disableAssetForNewTrading({
    required String workspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required ZarWorkspaceCapabilities current,
    required String assetKey,
    required String boundUserId,
  }) async {
    try {
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: workspaceId,
        boundUserId: boundUserId,
        capabilities: current,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final match = current.tradingAssets.identities
          .where((a) => a.key == assetKey)
          .toList();
      if (match.isEmpty) {
        auth.mergeAccountingHistory([assetKey]);
      } else {
        auth.disableAssetForNewTrading(
          match.single,
          actorId: actorId,
          trustedPermissions: trustedPermissions,
        );
      }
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

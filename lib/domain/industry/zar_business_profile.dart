import '../accounting/zar_accounting_policy.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_industry_types.dart';
import 'zar_user_experience_preferences.dart';
import 'zar_workspace_capabilities.dart';

/// Composite industry profile for a workspace + optional user overlay.
///
/// Does **not** replace [ZarAccountingPolicy]. Changing this object must never
/// silently mutate cost methods, base currency, or revenue recognition.
class ZarBusinessProfile {
  ZarBusinessProfile({
    required this.workspaceId,
    required this.capabilities,
    required this.userPreferences,
    ZarAccountingPolicy? accountingPolicyRef,
  }) : accountingPolicyVersion =
           (accountingPolicyRef ?? ZarAccountingPolicy.bootstrapV1).version;

  final String workspaceId;
  final ZarWorkspaceCapabilities capabilities;
  final ZarUserExperiencePreferences userPreferences;

  /// Snapshot of policy version at profile bind time — not editable via UI profile.
  final String accountingPolicyVersion;

  Set<ZarBusinessActivity> get activities => capabilities.enabledActivities;

  ZarEnabledTradingAssets get tradingAssets => capabilities.tradingAssets;

  ZarBusinessProfile copyWith({
    ZarWorkspaceCapabilities? capabilities,
    ZarUserExperiencePreferences? userPreferences,
  }) => ZarBusinessProfile(
    workspaceId: workspaceId,
    capabilities: capabilities ?? this.capabilities,
    userPreferences: userPreferences ?? this.userPreferences,
    accountingPolicyRef: ZarAccountingPolicy(
      version: accountingPolicyVersion,
    ),
  );

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'capabilities': capabilities.toMap(),
    'userPreferences': userPreferences.toMap(),
    'accountingPolicyVersion': accountingPolicyVersion,
  };

  factory ZarBusinessProfile.fromMap(Map<String, Object?> map) {
    final policyVersion =
        map['accountingPolicyVersion'] as String? ?? 'policy-v1-draft';
    return ZarBusinessProfile(
      workspaceId: map['workspaceId']! as String,
      capabilities: ZarWorkspaceCapabilities.fromMap(
        Map<String, Object?>.from(map['capabilities']! as Map),
      ),
      userPreferences: ZarUserExperiencePreferences.fromMap(
        Map<String, Object?>.from(map['userPreferences']! as Map),
      ),
      accountingPolicyRef: ZarAccountingPolicy(version: policyVersion),
    );
  }

  factory ZarBusinessProfile.currencyUsdSimple({
    required String workspaceId,
  }) => ZarBusinessProfile(
    workspaceId: workspaceId,
    capabilities: ZarWorkspaceCapabilities.currencyUsdOnly(),
    userPreferences: ZarUserExperiencePreferences.newUserDefaults().copyWith(
      defaultBuyAssetKey: 'currency:USD',
      defaultSellAssetKey: 'currency:USD',
      quickAddAssetOrder: const ['currency:USD'],
    ),
  );

  factory ZarBusinessProfile.meltedGoldSimple({
    required String workspaceId,
    String fineness = '750',
  }) => ZarBusinessProfile(
    workspaceId: workspaceId,
    capabilities: ZarWorkspaceCapabilities.meltedGoldOnly(fineness: fineness),
    userPreferences: ZarUserExperiencePreferences.newUserDefaults().copyWith(
      defaultBuyAssetKey: 'gold:$fineness',
      defaultSellAssetKey: 'gold:$fineness',
      quickAddAssetOrder: ['gold:$fineness'],
    ),
  );
}

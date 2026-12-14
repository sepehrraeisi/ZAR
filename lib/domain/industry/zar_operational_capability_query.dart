import '../accounting/zar_accounting_ledger_store.dart';
import '../accounting/zar_asset_identity.dart';
import 'zar_adaptive_experience.dart';
import 'zar_business_profile.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_trading_eligibility.dart';
import 'zar_industry_types.dart';
import 'zar_report_configuration.dart';
import 'zar_trade_form_configuration.dart';
import 'zar_workspace_capabilities.dart';

/// New-trading operation kinds exposed to later industry packages / UI.
enum ZarNewTradingOperation {
  buy,
  sell,
}

/// Typed capability/query snapshot — readiness-honest, not a finished product UI.
class ZarOperationalCapabilitySnapshot {
  ZarOperationalCapabilitySnapshot({
    required Set<ZarBusinessActivity> configuredActivities,
    required Set<ZarBusinessActivity> operationalActivities,
    required this.isMixedComposition,
    required List<ZarAssetIdentity> newTradingAssetCandidates,
    required Set<ZarNewTradingOperation> availableNewTradingOperations,
    required this.tradeFormBuy,
    required this.tradeFormSell,
    required Set<ZarAdaptiveReportKind> availableReports,
    required Set<String> inventoryVisibleAssetKeys,
    required this.historicalFullLedgerAvailable,
    required Map<ZarBusinessActivity, ZarCapabilityReadiness> activityReadiness,
  }) : configuredActivities = Set.unmodifiable(configuredActivities),
       operationalActivities = Set.unmodifiable(operationalActivities),
       newTradingAssetCandidates = List.unmodifiable(newTradingAssetCandidates),
       availableNewTradingOperations = Set.unmodifiable(
         availableNewTradingOperations,
       ),
       availableReports = Set.unmodifiable(availableReports),
       inventoryVisibleAssetKeys = Set.unmodifiable(inventoryVisibleAssetKeys),
       activityReadiness = Map.unmodifiable(activityReadiness);

  final Set<ZarBusinessActivity> configuredActivities;
  final Set<ZarBusinessActivity> operationalActivities;
  final bool isMixedComposition;
  final List<ZarAssetIdentity> newTradingAssetCandidates;
  final Set<ZarNewTradingOperation> availableNewTradingOperations;
  final ZarTradeFormConfiguration tradeFormBuy;
  final ZarTradeFormConfiguration tradeFormSell;
  final Set<ZarAdaptiveReportKind> availableReports;
  final Set<String> inventoryVisibleAssetKeys;
  final bool historicalFullLedgerAvailable;
  final Map<ZarBusinessActivity, ZarCapabilityReadiness> activityReadiness;

  bool allowsNewTradingFor(ZarAssetIdentity asset) =>
      newTradingAssetCandidates.any((a) => a.key == asset.key);

  bool get allConfiguredActivitiesFullyOperational {
    final core = configuredActivities.intersection(
      ZarBusinessActivityCore.tradingSix,
    );
    if (core.isEmpty) return false;
    return core.every(ZarFeatureRegistry.isActivityReady);
  }

  bool isActivityFullyOperational(ZarBusinessActivity activity) =>
      ZarFeatureRegistry.isActivityReady(activity) &&
      operationalActivities.contains(activity);
}

/// Resolves operational capability contracts from a [ZarBusinessProfile].
abstract final class ZarOperationalCapabilityQuery {
  static ZarOperationalCapabilitySnapshot resolve(
    ZarBusinessProfile profile, {
    ZarAccountingLedgerStore? ledger,
  }) {
    final ledgerKeys = ledger == null
        ? const <String>{}
        : ZarIndustryTradingEligibility.accountingObservedAssetKeys(ledger);
    final caps = profile.capabilities.withAccountingHistory(ledgerKeys);
    final reports = ZarReportConfiguration.resolve(
      caps,
      ledgerAssetKeys: ledgerKeys,
    );
    final operational = caps.operationalActivities;
    final candidates = ZarIndustryTradingEligibility.eligibleNewTradingAssets(
      capabilities: caps,
      operationalActivities: operational,
    );

    final ops = <ZarNewTradingOperation>{};
    if (candidates.isNotEmpty) {
      ops.addAll({ZarNewTradingOperation.buy, ZarNewTradingOperation.sell});
    }

    final readiness = <ZarBusinessActivity, ZarCapabilityReadiness>{
      for (final a in ZarBusinessActivityCore.tradingSix)
        a: ZarFeatureRegistry.activityReadiness(a),
    };

    final filteredProfile = ZarBusinessProfile(
      workspaceId: profile.workspaceId,
      capabilities: caps.copyWith(
        tradingAssets: ZarEnabledTradingAssets(
          identities: candidates,
          defaultTradingAssetKey:
              candidates.any((a) => a.key == caps.tradingAssets.defaultTradingAssetKey)
                  ? caps.tradingAssets.defaultTradingAssetKey
                  : (candidates.length == 1 ? candidates.single.key : null),
          displayOrderKeys: [
            for (final k in caps.tradingAssets.displayOrderKeys)
              if (candidates.any((a) => a.key == k)) k,
          ],
        ),
      ),
      userPreferences: profile.userPreferences,
    );

    return ZarOperationalCapabilitySnapshot(
      configuredActivities: caps.configuredActivities,
      operationalActivities: operational,
      isMixedComposition: caps.isMixedComposition,
      newTradingAssetCandidates: candidates,
      availableNewTradingOperations: ops,
      tradeFormBuy: ZarAdaptiveExperience.tradeFormForBuy(
        filteredProfile,
        eligibleAssets: candidates,
        operationalActivities: operational,
      ),
      tradeFormSell: ZarAdaptiveExperience.tradeFormForSell(
        filteredProfile,
        eligibleAssets: candidates,
        operationalActivities: operational,
      ),
      availableReports: reports.offeredReadyReports,
      inventoryVisibleAssetKeys: reports.assetKeysVisibleInFinancialReports,
      historicalFullLedgerAvailable: reports.includeAllLedgerRegardlessOfProfile,
      activityReadiness: readiness,
    );
  }
}

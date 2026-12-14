import '../accounting/zar_asset_identity.dart';
import 'zar_business_profile.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';
import 'zar_report_configuration.dart';
import 'zar_trade_form_configuration.dart';
import 'zar_adaptive_experience.dart';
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

  /// True only when every configured core activity is ready (mixed of ready FX+melted ok).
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
///
/// Never posts accounting events and never elevates permissions.
abstract final class ZarOperationalCapabilityQuery {
  static ZarOperationalCapabilitySnapshot resolve(ZarBusinessProfile profile) {
    final caps = profile.capabilities;
    final reports = ZarReportConfiguration.resolve(caps);
    final operational = caps.operationalActivities;
    final hasOperationalTrading = operational
        .intersection(ZarBusinessActivityCore.tradingSix)
        .isNotEmpty;

    // New trading candidates: enabled assets only when some operational activity exists.
    // Do not substitute generic gold for jewelry/silver/coin workflows.
    final candidates = <ZarAssetIdentity>[];
    if (hasOperationalTrading) {
      for (final asset in caps.tradingAssets.orderedForUi()) {
        if (_assetCompatibleWithOperational(asset, operational)) {
          candidates.add(asset);
        }
      }
    }

    final ops = <ZarNewTradingOperation>{};
    if (candidates.isNotEmpty) {
      ops.addAll({ZarNewTradingOperation.buy, ZarNewTradingOperation.sell});
    }

    final readiness = <ZarBusinessActivity, ZarCapabilityReadiness>{
      for (final a in ZarBusinessActivityCore.tradingSix)
        a: ZarFeatureRegistry.activityReadiness(a),
    };

    return ZarOperationalCapabilitySnapshot(
      configuredActivities: caps.configuredActivities,
      operationalActivities: operational,
      isMixedComposition: caps.isMixedComposition,
      newTradingAssetCandidates: candidates,
      availableNewTradingOperations: ops,
      tradeFormBuy: ZarAdaptiveExperience.tradeFormForBuy(profile),
      tradeFormSell: ZarAdaptiveExperience.tradeFormForSell(profile),
      availableReports: reports.offeredReadyReports,
      inventoryVisibleAssetKeys: reports.assetKeysVisibleInFinancialReports,
      historicalFullLedgerAvailable: reports.includeAllLedgerRegardlessOfProfile,
      activityReadiness: readiness,
    );
  }

  static bool _assetCompatibleWithOperational(
    ZarAssetIdentity asset,
    Set<ZarBusinessActivity> operational,
  ) {
    final key = asset.key;
    if (key.startsWith('currency:')) {
      return operational.contains(ZarBusinessActivity.currencyFx);
    }
    if (key.startsWith('gold:')) {
      // Melted-gold ready path only — never stand in for jewelry/silver/coin.
      return operational.contains(ZarBusinessActivity.meltedGold) ||
          operational.contains(ZarBusinessActivity.manufacturedGold);
    }
    if (key.startsWith('silver:')) {
      return operational.contains(ZarBusinessActivity.silver);
    }
    if (key.startsWith('coin:')) {
      return operational.contains(ZarBusinessActivity.coinsBars);
    }
    if (key.startsWith('jewelry:')) {
      return operational.contains(ZarBusinessActivity.jewelry);
    }
    // Unknown identity: fail closed for new trading.
    return false;
  }
}

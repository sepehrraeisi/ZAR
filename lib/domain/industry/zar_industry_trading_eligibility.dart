import '../accounting/zar_accounting_feature_flags.dart';
import '../accounting/zar_accounting_ledger_store.dart';
import '../accounting/zar_asset_identity.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';
import 'zar_workspace_capabilities.dart';

/// Shared eligibility helpers (no UI / no circular adaptive imports).
abstract final class ZarIndustryTradingEligibility {
  static List<ZarAssetIdentity> eligibleNewTradingAssets({
    required ZarWorkspaceCapabilities capabilities,
    required Set<ZarBusinessActivity> operationalActivities,
  }) {
    final jewelryDev =
        ZarAccountingFeatureFlags.jewelryFinancialPostingEnabled &&
        capabilities.enabledActivities.contains(ZarBusinessActivity.jewelry);
    final hasOperationalTrading =
        operationalActivities
            .intersection(ZarBusinessActivityCore.tradingSix)
            .isNotEmpty ||
        jewelryDev;
    if (!hasOperationalTrading) return const [];
    final out = <ZarAssetIdentity>[];
    for (final asset in capabilities.tradingAssets.orderedForUi()) {
      if (assetCompatibleWithOperational(
        asset,
        operationalActivities,
        configuredActivities: capabilities.enabledActivities,
      )) {
        out.add(asset);
      }
    }
    return out;
  }

  static bool assetCompatibleWithOperational(
    ZarAssetIdentity asset,
    Set<ZarBusinessActivity> operational, {
    Set<ZarBusinessActivity>? configuredActivities,
  }) {
    final key = asset.key;
    if (key.startsWith('currency:')) {
      return operational.contains(ZarBusinessActivity.currencyFx);
    }
    // Melted vs manufactured are never interchangeable (E2-B1).
    if (key.startsWith('mgold:')) {
      return operational.contains(ZarBusinessActivity.manufacturedGold);
    }
    if (key.startsWith('gold:')) {
      return operational.contains(ZarBusinessActivity.meltedGold);
    }
    if (key.startsWith('silver:')) {
      return operational.contains(ZarBusinessActivity.silver);
    }
    if (key.startsWith('coin:')) {
      return operational.contains(ZarBusinessActivity.coinsBars);
    }
    if (key.startsWith('jewelry:')) {
      if (operational.contains(ZarBusinessActivity.jewelry)) return true;
      return ZarAccountingFeatureFlags.jewelryFinancialPostingEnabled &&
          (configuredActivities ?? operational).contains(
            ZarBusinessActivity.jewelry,
          );
    }
    return false;
  }

  static Set<String> accountingObservedAssetKeys(ZarAccountingLedgerStore store) {
    final keys = <String>{};
    for (final layer in store.costLayers.values) {
      keys.add(layer.assetIdentityKey);
    }
    for (final o in store.obligations.values) {
      keys.add(o.assetIdentity.key);
    }
    for (final m in store.movements.values) {
      keys.add(m.assetIdentity.key);
    }
    keys.removeWhere((k) => k.trim().isEmpty);
    return keys;
  }

  static bool isReadyOperational(
    ZarBusinessActivity activity,
    Set<ZarBusinessActivity> operational,
  ) =>
      ZarFeatureRegistry.isActivityReady(activity) &&
      operational.contains(activity);
}

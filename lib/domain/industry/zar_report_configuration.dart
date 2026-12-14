import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';
import 'zar_workspace_capabilities.dart';

/// Which reports the UI may offer — never hides canonical ledger data.
class ZarReportConfiguration {
  ZarReportConfiguration({
    required Set<ZarAdaptiveReportKind> offeredReadyReports,
    required Set<String> assetKeysVisibleInFinancialReports,
    required this.includeAllLedgerRegardlessOfProfile,
  }) : offeredReadyReports = Set.unmodifiable(offeredReadyReports),
       assetKeysVisibleInFinancialReports = Set.unmodifiable(
         assetKeysVisibleInFinancialReports,
       );

  /// Ready adaptive/specialized reports suitable for shortcuts.
  final Set<ZarAdaptiveReportKind> offeredReadyReports;

  /// Trading + historically seen assets that still appear in financial views.
  final Set<String> assetKeysVisibleInFinancialReports;

  /// Professional financial coverage is always full ledger (profile-agnostic).
  final bool includeAllLedgerRegardlessOfProfile;

  factory ZarReportConfiguration.resolve(
    ZarWorkspaceCapabilities caps, {
    Set<String>? ledgerAssetKeys,
  }) {
    final offered = <ZarAdaptiveReportKind>{};
    for (final kind in ZarAdaptiveReportKind.values) {
      if (!ZarFeatureRegistry.isReportReady(kind)) continue;
      offered.add(kind);
    }
    final visible = <String>{
      ...caps.tradingAssets.identities.map((a) => a.key),
      ...caps.historicallySeenAssetKeys,
      ...?ledgerAssetKeys,
    };
    return ZarReportConfiguration(
      offeredReadyReports: offered,
      assetKeysVisibleInFinancialReports: visible,
      includeAllLedgerRegardlessOfProfile: true,
    );
  }
}

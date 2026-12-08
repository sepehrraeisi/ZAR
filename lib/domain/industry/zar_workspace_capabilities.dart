import '../accounting/zar_asset_identity.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';

/// Workspace-level enabled business activities (Axis B).
/// Independent of per-user Experience Mode and of AccountingPolicy.
class ZarWorkspaceCapabilities {
  ZarWorkspaceCapabilities({
    required Set<ZarBusinessActivity> enabledActivities,
    required this.tradingAssets,
    Set<String>? historicallySeenAssetKeys,
  }) : enabledActivities = Set.unmodifiable(enabledActivities),
       historicallySeenAssetKeys = Set.unmodifiable(
         historicallySeenAssetKeys ?? const <String>{},
       ) {
    if (enabledActivities.isEmpty) {
      throw const FormatException('حداقل یک زمینه فعالیت لازم است.');
    }
    for (final a in enabledActivities) {
      if (!ZarFeatureRegistry.isActivityReady(a) &&
          a != ZarBusinessActivity.mixed &&
          a != ZarBusinessActivity.custom) {
        throw FormatException(
          'فعالیت ${a.name} هنوز آمادهٔ محصول نیست و قابل فعال‌سازی نیست.',
        );
      }
    }
  }

  final Set<ZarBusinessActivity> enabledActivities;
  final ZarEnabledTradingAssets tradingAssets;

  /// Asset keys that ever had balances / journals — kept visible after disable.
  final Set<String> historicallySeenAssetKeys;

  bool hasActivity(ZarBusinessActivity activity) =>
      enabledActivities.contains(activity);

  bool get isCurrencyFocused {
    final trading = enabledActivities.intersection({
      ZarBusinessActivity.currencyFx,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.manufacturedGold,
      ZarBusinessActivity.jewelry,
      ZarBusinessActivity.silver,
      ZarBusinessActivity.coinsBars,
    });
    return trading.length == 1 &&
        trading.single == ZarBusinessActivity.currencyFx &&
        tradingAssets.identities.every((a) => a.key.startsWith('currency:'));
  }

  bool get isMeltedGoldFocused {
    final trading = enabledActivities.intersection({
      ZarBusinessActivity.currencyFx,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.manufacturedGold,
      ZarBusinessActivity.jewelry,
      ZarBusinessActivity.silver,
      ZarBusinessActivity.coinsBars,
    });
    return trading.length == 1 &&
        trading.single == ZarBusinessActivity.meltedGold &&
        tradingAssets.identities.every((a) => a.key.startsWith('gold:'));
  }

  ZarWorkspaceCapabilities copyWith({
    Set<ZarBusinessActivity>? enabledActivities,
    ZarEnabledTradingAssets? tradingAssets,
    Set<String>? historicallySeenAssetKeys,
  }) => ZarWorkspaceCapabilities(
    enabledActivities: enabledActivities ?? this.enabledActivities,
    tradingAssets: tradingAssets ?? this.tradingAssets,
    historicallySeenAssetKeys:
        historicallySeenAssetKeys ?? this.historicallySeenAssetKeys,
  );

  /// Record that an asset appeared in financial data (never cleared by disable).
  ZarWorkspaceCapabilities rememberAsset(String assetKey) {
    final key = assetKey.trim();
    if (key.isEmpty || historicallySeenAssetKeys.contains(key)) return this;
    return copyWith(
      historicallySeenAssetKeys: {...historicallySeenAssetKeys, key},
    );
  }

  /// Disable new trading for [assetKey] while preserving historical visibility.
  ZarWorkspaceCapabilities disableNewTradingButKeepHistory(String assetKey) {
    final match = tradingAssets.identities
        .where((a) => a.key == assetKey)
        .toList();
    if (match.isEmpty) {
      return rememberAsset(assetKey);
    }
    return copyWith(
      tradingAssets: tradingAssets.disableTrading(match.single),
      historicallySeenAssetKeys: {...historicallySeenAssetKeys, assetKey},
    );
  }

  factory ZarWorkspaceCapabilities.currencyUsdOnly() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [ZarAssetIdentity.currency('USD')],
      defaultTradingAssetKey: 'currency:USD',
      displayOrderKeys: const ['currency:USD'],
    ),
  );

  factory ZarWorkspaceCapabilities.meltedGoldOnly({String fineness = '750'}) =>
      ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.meltedGold},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.gold(fineness: fineness)],
          defaultTradingAssetKey: 'gold:$fineness',
          displayOrderKeys: ['gold:$fineness'],
        ),
      );

  factory ZarWorkspaceCapabilities.mixedCurrencyAndGold({
    String fineness = '750',
  }) => ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.currencyFx,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.mixed,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        ZarAssetIdentity.currency('USD'),
        ZarAssetIdentity.gold(fineness: fineness),
      ],
      defaultTradingAssetKey: 'currency:USD',
      displayOrderKeys: ['currency:USD', 'gold:$fineness'],
    ),
  );

  Map<String, Object?> toMap() => {
    'enabledActivities': enabledActivities.map((e) => e.name).toList(),
    'tradingAssets': tradingAssets.toMap(),
    'historicallySeenAssetKeys': historicallySeenAssetKeys.toList(),
  };

  factory ZarWorkspaceCapabilities.fromMap(Map<String, Object?> map) {
    final activities = (map['enabledActivities'] as List? ?? const [])
        .map(
          (e) => ZarBusinessActivity.values.firstWhere(
            (a) => a.name == e,
            orElse: () => ZarBusinessActivity.custom,
          ),
        )
        .toSet();
    return ZarWorkspaceCapabilities(
      enabledActivities: activities,
      tradingAssets: ZarEnabledTradingAssets.fromMap(
        Map<String, Object?>.from(map['tradingAssets']! as Map),
      ),
      historicallySeenAssetKeys: {
        for (final e in (map['historicallySeenAssetKeys'] as List? ?? const []))
          e as String,
      },
    );
  }
}

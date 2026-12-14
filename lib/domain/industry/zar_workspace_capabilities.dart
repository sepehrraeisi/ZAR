import '../accounting/zar_asset_identity.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';

/// Workspace-level industry configuration (Axis B).
///
/// [configuredActivities] may include undeveloped/roadmap industries so a shop
/// can record intended composition without claiming unfinished workflows are
/// operational. [operationalActivities] is readiness-gated.
///
/// Independent of per-user Experience Mode and of AccountingPolicy.
class ZarWorkspaceCapabilities {
  ZarWorkspaceCapabilities({
    required Set<ZarBusinessActivity> enabledActivities,
    required this.tradingAssets,
    Set<String>? historicallySeenAssetKeys,
  }) : configuredActivities = Set.unmodifiable(
         _normalizeConfigured(enabledActivities),
       ),
       historicallySeenAssetKeys = Set.unmodifiable(
         historicallySeenAssetKeys ?? const <String>{},
       ) {
    if (configuredActivities
        .intersection(ZarBusinessActivityCore.tradingSix)
        .isEmpty) {
      throw const FormatException('حداقل یک زمینه فعالیت لازم است.');
    }
  }

  /// Requested/configured activities (may include undeveloped/roadmap).
  ///
  /// Legacy field name [enabledActivities] is preserved as a getter alias.
  final Set<ZarBusinessActivity> configuredActivities;

  /// Alias for [configuredActivities] (historical API).
  Set<ZarBusinessActivity> get enabledActivities => configuredActivities;

  final ZarEnabledTradingAssets tradingAssets;

  /// Asset keys that ever had balances / journals — kept visible after disable.
  final Set<String> historicallySeenAssetKeys;

  /// Activities that are both configured and implementation-ready.
  Set<ZarBusinessActivity> get operationalActivities => configuredActivities
      .where(ZarFeatureRegistry.isActivityReady)
      .where((a) => a != ZarBusinessActivity.custom)
      .toSet();

  /// True when two or more of the six core trading activities are configured.
  bool get isMixedComposition =>
      configuredActivities
          .intersection(ZarBusinessActivityCore.tradingSix)
          .length >=
      2;

  bool hasActivity(ZarBusinessActivity activity) =>
      configuredActivities.contains(activity);

  bool hasOperationalActivity(ZarBusinessActivity activity) =>
      operationalActivities.contains(activity);

  bool get isCurrencyFocused {
    final trading = configuredActivities.intersection(
      ZarBusinessActivityCore.tradingSix,
    );
    return trading.length == 1 &&
        trading.single == ZarBusinessActivity.currencyFx &&
        tradingAssets.identities.every((a) => a.key.startsWith('currency:'));
  }

  bool get isMeltedGoldFocused {
    final trading = configuredActivities.intersection(
      ZarBusinessActivityCore.tradingSix,
    );
    return trading.length == 1 &&
        trading.single == ZarBusinessActivity.meltedGold &&
        tradingAssets.identities.every((a) => a.key.startsWith('gold:'));
  }

  ZarWorkspaceCapabilities copyWith({
    Set<ZarBusinessActivity>? enabledActivities,
    ZarEnabledTradingAssets? tradingAssets,
    Set<String>? historicallySeenAssetKeys,
  }) => ZarWorkspaceCapabilities(
    enabledActivities: enabledActivities ?? configuredActivities,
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

  /// Merge asset keys observed in authoritative accounting data.
  ZarWorkspaceCapabilities withAccountingHistory(Iterable<String> assetKeys) {
    final next = {...historicallySeenAssetKeys};
    for (final raw in assetKeys) {
      final key = raw.trim();
      if (key.isNotEmpty) next.add(key);
    }
    if (next.length == historicallySeenAssetKeys.length) return this;
    return copyWith(historicallySeenAssetKeys: next);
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
    'enabledActivities': configuredActivities.map((e) => e.name).toList(),
    'tradingAssets': tradingAssets.toMap(),
    'historicallySeenAssetKeys': historicallySeenAssetKeys.toList(),
  };

  factory ZarWorkspaceCapabilities.fromMap(Map<String, Object?> map) {
    if (!map.containsKey('enabledActivities') ||
        !map.containsKey('tradingAssets')) {
      throw const FormatException('فیلدهای الزامی پیکربندی صنفی موجود نیست.');
    }
    final activities = <ZarBusinessActivity>{};
    for (final e in (map['enabledActivities'] as List? ?? const [])) {
      if (e is! String) {
        throw const FormatException('شناسه فعالیت نامعتبر است.');
      }
      final match = ZarBusinessActivity.values.where((a) => a.name == e);
      if (match.isEmpty) {
        throw FormatException('شناسه فعالیت ناشناخته: $e');
      }
      activities.add(match.first);
    }
    final tradingRaw = map['tradingAssets'];
    if (tradingRaw is! Map) {
      throw const FormatException('فهرست دارایی معاملاتی نامعتبر است.');
    }
    final trading = ZarEnabledTradingAssets.fromMap(
      Map<String, Object?>.from(tradingRaw),
    );
    for (final orderKey in trading.displayOrderKeys) {
      if (!trading.identities.any((a) => a.key == orderKey)) {
        throw FormatException('کلید ترتیب نمایش نامعتبر است: $orderKey');
      }
    }
    return ZarWorkspaceCapabilities(
      enabledActivities: activities,
      tradingAssets: trading,
      historicallySeenAssetKeys: {
        for (final e in (map['historicallySeenAssetKeys'] as List? ?? const []))
          e as String,
      },
    );
  }

  static Set<ZarBusinessActivity> _normalizeConfigured(
    Set<ZarBusinessActivity> raw,
  ) {
    final core = raw.intersection(ZarBusinessActivityCore.tradingSix);
    final out = <ZarBusinessActivity>{...core};
    for (final a in raw) {
      if (a == ZarBusinessActivity.custom) out.add(a);
    }
    if (core.length >= 2) {
      out.add(ZarBusinessActivity.mixed);
    } else {
      out.remove(ZarBusinessActivity.mixed);
    }
    return out;
  }
}

/// The six independent shop activities (mixed is derived, not a 7th ledger).
abstract final class ZarBusinessActivityCore {
  static const Set<ZarBusinessActivity> tradingSix = {
    ZarBusinessActivity.manufacturedGold,
    ZarBusinessActivity.meltedGold,
    ZarBusinessActivity.currencyFx,
    ZarBusinessActivity.coinsBars,
    ZarBusinessActivity.silver,
    ZarBusinessActivity.jewelry,
  };

  /// All 63 nonempty subsets of [tradingSix].
  static Iterable<Set<ZarBusinessActivity>> nonemptyCombinations() sync* {
    final list = tradingSix.toList(growable: false);
    final n = list.length;
    final total = 1 << n;
    for (var mask = 1; mask < total; mask++) {
      final set = <ZarBusinessActivity>{};
      for (var i = 0; i < n; i++) {
        if ((mask & (1 << i)) != 0) set.add(list[i]);
      }
      yield set;
    }
  }
}

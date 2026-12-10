import '../../domain/industry/zar_industry_types.dart';

/// Stable widget identifiers for the in-app Home dashboard (not OS widgets).
enum ZarHomeWidgetId {
  cashBalance,
  receivables,
  payables,
  pendingDeliveries,
  custody,
  periodProfit,
  bookEquity,
  marketNetWorth,
  goldEquivalent,
  marketRates,
  recentActivity,
  duesReminders,
  quickShortcuts,
  syncStatus,
  /// Melted / manufactured gold weight inventory (canonical qty when available).
  meltedGoldInventory,
  manufacturedGoldInventory,
  /// FX multi-currency balances summary.
  fxInventory,
  /// Coin quantity by identity.
  coinInventory,
  /// Silver weight inventory.
  silverInventory,
  /// Jewelry piece catalog count / status.
  jewelryCatalog,
}

/// Supported tile sizes for v1 (one/two column flow — not freeform canvas).
enum ZarHomeWidgetSize { single, doubleWide }

/// Catalog definition — typed, permission-aware, profile-relevant.
class ZarHomeWidgetDefinition {
  const ZarHomeWidgetDefinition({
    required this.id,
    required this.titleFa,
    required this.defaultRank,
    required this.requiresSensitive,
    required this.relevantActivities,
    this.requiresProfessional = false,
    this.unitHintFa,
    this.supportedSizes = const [ZarHomeWidgetSize.single],
  });

  final ZarHomeWidgetId id;
  final String titleFa;
  final String? unitHintFa;
  final int defaultRank;
  final bool requiresSensitive;
  final bool requiresProfessional;
  final Set<ZarBusinessActivity> relevantActivities;
  final List<ZarHomeWidgetSize> supportedSizes;
}

/// Persisted instance in a user's layout.
class ZarHomeWidgetInstance {
  const ZarHomeWidgetInstance({
    required this.id,
    required this.order,
    this.visible = true,
    this.size = ZarHomeWidgetSize.single,
  });

  final ZarHomeWidgetId id;
  final int order;
  final bool visible;
  final ZarHomeWidgetSize size;

  ZarHomeWidgetInstance copyWith({
    int? order,
    bool? visible,
    ZarHomeWidgetSize? size,
  }) =>
      ZarHomeWidgetInstance(
        id: id,
        order: order ?? this.order,
        visible: visible ?? this.visible,
        size: size ?? this.size,
      );

  Map<String, Object?> toMap() => {
        'id': id.name,
        'order': order,
        'visible': visible,
        'size': size.name,
      };

  factory ZarHomeWidgetInstance.fromMap(Map<String, Object?> map) {
    final idName = map['id'] as String? ?? '';
    final id = ZarHomeWidgetId.values.firstWhere(
      (e) => e.name == idName,
      orElse: () => ZarHomeWidgetId.cashBalance,
    );
    final sizeName = map['size'] as String? ?? ZarHomeWidgetSize.single.name;
    final size = ZarHomeWidgetSize.values.firstWhere(
      (e) => e.name == sizeName,
      orElse: () => ZarHomeWidgetSize.single,
    );
    return ZarHomeWidgetInstance(
      id: id,
      order: (map['order'] as num?)?.toInt() ?? 0,
      visible: map['visible'] as bool? ?? true,
      size: size,
    );
  }
}

/// Schema-versioned layout document.
class ZarHomeLayout {
  const ZarHomeLayout({
    required this.schemaVersion,
    required this.widgets,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final List<ZarHomeWidgetInstance> widgets;

  List<ZarHomeWidgetInstance> get visibleOrdered {
    final list = widgets.where((w) => w.visible).toList(growable: false)
      ..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  ZarHomeLayout copyWith({List<ZarHomeWidgetInstance>? widgets}) =>
      ZarHomeLayout(
        schemaVersion: schemaVersion,
        widgets: widgets ?? this.widgets,
      );

  Map<String, Object?> toMap() => {
        'schemaVersion': schemaVersion,
        'widgets': widgets.map((w) => w.toMap()).toList(growable: false),
      };

  factory ZarHomeLayout.fromMap(Map<String, Object?> map) {
    final version = (map['schemaVersion'] as num?)?.toInt() ?? 1;
    final raw = map['widgets'] as List? ?? const [];
    final widgets = <ZarHomeWidgetInstance>[];
    final seen = <ZarHomeWidgetId>{};
    for (final item in raw) {
      if (item is! Map) continue;
      final instance =
          ZarHomeWidgetInstance.fromMap(Map<String, Object?>.from(item));
      if (!seen.add(instance.id)) continue; // no duplicates
      widgets.add(instance);
    }
    return ZarHomeLayout(schemaVersion: version, widgets: widgets);
  }
}

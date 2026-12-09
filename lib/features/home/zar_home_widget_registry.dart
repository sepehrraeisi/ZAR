import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_home_widget_models.dart';

/// Catalog + default layouts for six industries and mixed profiles.
class ZarHomeWidgetRegistry {
  ZarHomeWidgetRegistry._();

  static const _allActivities = {
    ZarBusinessActivity.currencyFx,
    ZarBusinessActivity.meltedGold,
    ZarBusinessActivity.manufacturedGold,
    ZarBusinessActivity.jewelry,
    ZarBusinessActivity.silver,
    ZarBusinessActivity.coinsBars,
    ZarBusinessActivity.mixed,
  };

  static const catalog = <ZarHomeWidgetDefinition>[
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.syncStatus,
      titleFa: 'وضعیت همگام‌سازی',
      defaultRank: 0,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.cashBalance,
      titleFa: 'موجودی صندوق',
      unitHintFa: 'تومان',
      defaultRank: 10,
      requiresSensitive: false,
      relevantActivities: _allActivities,
      supportedSizes: [ZarHomeWidgetSize.single, ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.receivables,
      titleFa: 'طلب',
      unitHintFa: 'تومان',
      defaultRank: 20,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.payables,
      titleFa: 'بدهی',
      unitHintFa: 'تومان',
      defaultRank: 30,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.pendingDeliveries,
      titleFa: 'تحویل معلق',
      defaultRank: 40,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.custody,
      titleFa: 'امانت',
      defaultRank: 50,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.periodProfit,
      titleFa: 'سود خالص دوره',
      unitHintFa: 'تومان',
      defaultRank: 60,
      requiresSensitive: true,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.bookEquity,
      titleFa: 'حقوق دفتری',
      unitHintFa: 'تومان',
      defaultRank: 70,
      requiresSensitive: true,
      relevantActivities: _allActivities,
      supportedSizes: [ZarHomeWidgetSize.single, ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.marketNetWorth,
      titleFa: 'ارزش روز بازار',
      unitHintFa: 'تومان',
      defaultRank: 80,
      requiresSensitive: true,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.goldEquivalent,
      titleFa: 'معادل طلا',
      defaultRank: 90,
      requiresSensitive: true,
      relevantActivities: {
        ZarBusinessActivity.meltedGold,
        ZarBusinessActivity.manufacturedGold,
        ZarBusinessActivity.mixed,
      },
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.marketRates,
      titleFa: 'نرخ بازار',
      defaultRank: 100,
      requiresSensitive: true,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.duesReminders,
      titleFa: 'سررسیدها',
      defaultRank: 110,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.recentActivity,
      titleFa: 'فعالیت اخیر',
      defaultRank: 120,
      requiresSensitive: false,
      relevantActivities: _allActivities,
      supportedSizes: [ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.quickShortcuts,
      titleFa: 'میانبرهای روزانه',
      defaultRank: 130,
      requiresSensitive: false,
      relevantActivities: _allActivities,
    ),
  ];

  static ZarHomeWidgetDefinition? definition(ZarHomeWidgetId id) {
    for (final item in catalog) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Whether a widget may render for this profile + permission set.
  static bool isAllowed({
    required ZarHomeWidgetDefinition def,
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
  }) {
    if (def.requiresSensitive && !permissions.canViewSensitiveFinancial) {
      return false;
    }
    if (def.requiresProfessional && !permissions.canViewProfessionalReports) {
      return false;
    }
    if (activities.isEmpty) return true;
    if (activities.contains(ZarBusinessActivity.mixed)) return true;
    return def.relevantActivities.any(activities.contains) ||
        def.relevantActivities.contains(ZarBusinessActivity.mixed);
  }

  /// Adaptive defaults — does not remove access to historical holdings elsewhere.
  static ZarHomeLayout defaultLayoutFor({
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
  }) {
    final ranked = catalog
        .where(
          (def) => isAllowed(
            def: def,
            activities: activities,
            permissions: permissions,
          ),
        )
        .toList(growable: false)
      ..sort((a, b) => a.defaultRank.compareTo(b.defaultRank));

    // Keep home usable: sync + cash + AR/AP + dues + shortcuts always prefer
    // front ranks when allowed.
    final widgets = <ZarHomeWidgetInstance>[];
    for (var i = 0; i < ranked.length; i++) {
      widgets.add(
        ZarHomeWidgetInstance(
          id: ranked[i].id,
          order: i * 10,
          visible: i < 8 ||
              ranked[i].id == ZarHomeWidgetId.syncStatus ||
              ranked[i].id == ZarHomeWidgetId.quickShortcuts,
        ),
      );
    }
    return ZarHomeLayout(
      schemaVersion: ZarHomeLayout.currentSchemaVersion,
      widgets: widgets,
    );
  }

  /// Merge persisted layout with catalog; drop unknown duplicates; keep order.
  static ZarHomeLayout sanitize(
    ZarHomeLayout? persisted, {
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
  }) {
    final fallback = defaultLayoutFor(
      activities: activities,
      permissions: permissions,
    );
    if (persisted == null || persisted.widgets.isEmpty) return fallback;

    final byId = <ZarHomeWidgetId, ZarHomeWidgetInstance>{};
    for (final instance in persisted.widgets) {
      final def = definition(instance.id);
      if (def == null) continue;
      if (!isAllowed(
        def: def,
        activities: activities,
        permissions: permissions,
      )) {
        continue;
      }
      byId.putIfAbsent(instance.id, () => instance);
    }

    // Ensure sync status cannot be eliminated from the catalog set.
    final syncDef = definition(ZarHomeWidgetId.syncStatus)!;
    if (isAllowed(
          def: syncDef,
          activities: activities,
          permissions: permissions,
        ) &&
        !byId.containsKey(ZarHomeWidgetId.syncStatus)) {
      byId[ZarHomeWidgetId.syncStatus] = const ZarHomeWidgetInstance(
        id: ZarHomeWidgetId.syncStatus,
        order: -10,
        visible: true,
      );
    }

    final merged = byId.values.toList(growable: false)
      ..sort((a, b) => a.order.compareTo(b.order));
    return ZarHomeLayout(
      schemaVersion: ZarHomeLayout.currentSchemaVersion,
      widgets: [
        for (var i = 0; i < merged.length; i++)
          merged[i].copyWith(order: i * 10),
      ],
    );
  }
}

import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_home_widget_models.dart';

/// Catalog + default layouts for six industries and mixed profiles.
class ZarHomeWidgetRegistry {
  ZarHomeWidgetRegistry._();

  static const _shared = {
    ZarBusinessActivity.currencyFx,
    ZarBusinessActivity.meltedGold,
    ZarBusinessActivity.manufacturedGold,
    ZarBusinessActivity.jewelry,
    ZarBusinessActivity.silver,
    ZarBusinessActivity.coinsBars,
  };

  /// Expand profile activities for matching: `mixed` alone ⇒ all six industries.
  static Set<ZarBusinessActivity> resolveProfileActivities(
    Set<ZarBusinessActivity> activities,
  ) {
    if (activities.isEmpty) return {..._shared};
    if (activities.contains(ZarBusinessActivity.mixed) &&
        activities
            .where((a) => a != ZarBusinessActivity.mixed && a != ZarBusinessActivity.custom)
            .isEmpty) {
      return {..._shared};
    }
    final out = <ZarBusinessActivity>{};
    for (final a in activities) {
      if (a == ZarBusinessActivity.mixed) {
        out.addAll(_shared);
      } else if (a != ZarBusinessActivity.custom) {
        out.add(a);
      }
    }
    return out.isEmpty ? {..._shared} : out;
  }

  static const catalog = <ZarHomeWidgetDefinition>[
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.syncStatus,
      titleFa: 'وضعیت همگام‌سازی',
      defaultRank: 0,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.cashBalance,
      titleFa: 'موجودی صندوق',
      unitHintFa: 'تومان',
      defaultRank: 10,
      requiresSensitive: false,
      relevantActivities: _shared,
      supportedSizes: [ZarHomeWidgetSize.single, ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.receivables,
      titleFa: 'طلب',
      unitHintFa: 'تومان',
      defaultRank: 20,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.payables,
      titleFa: 'بدهی',
      unitHintFa: 'تومان',
      defaultRank: 30,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.pendingDeliveries,
      titleFa: 'تحویل معلق',
      defaultRank: 40,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.custody,
      titleFa: 'امانت',
      defaultRank: 50,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.meltedGoldInventory,
      titleFa: 'موجودی آب‌شده',
      unitHintFa: 'گرم',
      defaultRank: 55,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.meltedGold},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.manufacturedGoldInventory,
      titleFa: 'موجودی مصنوعات',
      unitHintFa: 'گرم / قطعه',
      defaultRank: 56,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.manufacturedGold},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.fxInventory,
      titleFa: 'موجودی ارز',
      defaultRank: 57,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.currencyFx},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.coinInventory,
      titleFa: 'موجودی سکه',
      unitHintFa: 'عدد',
      defaultRank: 58,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.coinsBars},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.silverInventory,
      titleFa: 'موجودی نقره',
      unitHintFa: 'گرم',
      defaultRank: 59,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.silver},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.jewelryCatalog,
      titleFa: 'کاتالوگ جواهر',
      unitHintFa: 'قطعه',
      defaultRank: 60,
      requiresSensitive: false,
      relevantActivities: {ZarBusinessActivity.jewelry},
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.periodProfit,
      titleFa: 'سود خالص دوره',
      unitHintFa: 'تومان',
      defaultRank: 70,
      requiresSensitive: true,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.bookEquity,
      titleFa: 'حقوق دفتری',
      unitHintFa: 'تومان',
      defaultRank: 80,
      requiresSensitive: true,
      relevantActivities: _shared,
      supportedSizes: [ZarHomeWidgetSize.single, ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.marketNetWorth,
      titleFa: 'ارزش روز بازار',
      unitHintFa: 'تومان',
      defaultRank: 90,
      requiresSensitive: true,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.goldEquivalent,
      titleFa: 'معادل طلا',
      defaultRank: 100,
      requiresSensitive: true,
      relevantActivities: {
        ZarBusinessActivity.meltedGold,
        ZarBusinessActivity.manufacturedGold,
      },
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.marketRates,
      titleFa: 'نرخ بازار',
      defaultRank: 110,
      requiresSensitive: true,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.duesReminders,
      titleFa: 'سررسیدها',
      defaultRank: 120,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.recentActivity,
      titleFa: 'فعالیت اخیر',
      defaultRank: 130,
      requiresSensitive: false,
      relevantActivities: _shared,
      supportedSizes: [ZarHomeWidgetSize.doubleWide],
    ),
    ZarHomeWidgetDefinition(
      id: ZarHomeWidgetId.quickShortcuts,
      titleFa: 'میانبرهای روزانه',
      defaultRank: 140,
      requiresSensitive: false,
      relevantActivities: _shared,
    ),
  ];

  static ZarHomeWidgetDefinition? definition(ZarHomeWidgetId id) {
    for (final item in catalog) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Whether a widget may render for this profile + permission set.
  ///
  /// Listing `mixed` on a widget definition is ignored — relevance is only
  /// against concrete industries after [resolveProfileActivities].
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
    final profile = resolveProfileActivities(activities);
    final widgetIndustries = def.relevantActivities
        .where((a) => a != ZarBusinessActivity.mixed && a != ZarBusinessActivity.custom)
        .toSet();
    if (widgetIndustries.isEmpty) return true;
    return widgetIndustries.any(profile.contains);
  }

  /// Industry-adaptive defaults — distinct primary inventory widgets per trade.
  static ZarHomeLayout defaultLayoutFor({
    required Set<ZarBusinessActivity> activities,
    required ZarUserPermissionSnapshot permissions,
  }) {
    final profile = resolveProfileActivities(activities);
    final preferredVisible = <ZarHomeWidgetId>{
      ZarHomeWidgetId.syncStatus,
      ZarHomeWidgetId.cashBalance,
      ZarHomeWidgetId.receivables,
      ZarHomeWidgetId.payables,
      ZarHomeWidgetId.duesReminders,
      ZarHomeWidgetId.quickShortcuts,
      if (profile.contains(ZarBusinessActivity.meltedGold))
        ZarHomeWidgetId.meltedGoldInventory,
      if (profile.contains(ZarBusinessActivity.manufacturedGold))
        ZarHomeWidgetId.manufacturedGoldInventory,
      if (profile.contains(ZarBusinessActivity.currencyFx))
        ZarHomeWidgetId.fxInventory,
      if (profile.contains(ZarBusinessActivity.coinsBars))
        ZarHomeWidgetId.coinInventory,
      if (profile.contains(ZarBusinessActivity.silver))
        ZarHomeWidgetId.silverInventory,
      if (profile.contains(ZarBusinessActivity.jewelry))
        ZarHomeWidgetId.jewelryCatalog,
      if (permissions.canViewSensitiveFinancial) ...{
        ZarHomeWidgetId.bookEquity,
        ZarHomeWidgetId.periodProfit,
      },
    };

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

    final widgets = <ZarHomeWidgetInstance>[];
    for (var i = 0; i < ranked.length; i++) {
      final id = ranked[i].id;
      widgets.add(
        ZarHomeWidgetInstance(
          id: id,
          order: i * 10,
          visible: preferredVisible.contains(id) ||
              id == ZarHomeWidgetId.syncStatus ||
              id == ZarHomeWidgetId.quickShortcuts,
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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/features/experience/zar_experience_mode_toggle.dart';
import 'package:flutter_app/features/home/zar_home_layout_prefs.dart';
import 'package:flutter_app/features/home/zar_home_widget_dashboard.dart';
import 'package:flutter_app/features/home/zar_home_widget_models.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/theme/zar_appearance.dart';
import 'package:flutter_app/domain/accounting/zar_accounting_types.dart';

void main() {
  final owner = ZarUserPermissionSnapshot.localOwner(
    userId: 'u1',
    workspaceId: 'ws1',
  );
  final restricted = ZarUserPermissionSnapshot.denied('u2');

  group('ZarAppearanceSettings', () {
    test('round-trip map and defaults to Atelier/system', () {
      const settings = ZarAppearanceSettings(
        family: ZarVisualFamily.pulse,
        brightness: ZarAppearanceBrightnessPreference.dark,
        reduceTransparency: true,
        reduceMotion: true,
      );
      final restored = ZarAppearanceSettings.fromMap(settings.toMap());
      expect(restored.family, ZarVisualFamily.pulse);
      expect(restored.brightness, ZarAppearanceBrightnessPreference.dark);
      expect(restored.reduceTransparency, isTrue);
      expect(restored.themeMode, ThemeMode.dark);
      expect(const ZarAppearanceSettings().family, ZarVisualFamily.atelier);
    });

    test('three families build light and dark themes', () {
      for (final family in ZarVisualFamily.values) {
        final light = zarBuildThemeForFamily(
          brightness: Brightness.light,
          family: family,
        );
        final dark = zarBuildThemeForFamily(
          brightness: Brightness.dark,
          family: family,
          reduceTransparency: true,
        );
        expect(light.brightness, Brightness.light);
        expect(dark.brightness, Brightness.dark);
        expect(light.extension<ZarGlassTokens>(), isNotNull);
      }
    });
  });

  group('ZarHomeWidgetRegistry', () {
    test('six-industry defaults include sync and cash', () {
      for (final activity in [
        ZarBusinessActivity.manufacturedGold,
        ZarBusinessActivity.meltedGold,
        ZarBusinessActivity.currencyFx,
        ZarBusinessActivity.coinsBars,
        ZarBusinessActivity.silver,
        ZarBusinessActivity.jewelry,
        ZarBusinessActivity.mixed,
      ]) {
        final layout = ZarHomeWidgetRegistry.defaultLayoutFor(
          activities: {activity},
          permissions: owner,
        );
        expect(
          layout.widgets.any((w) => w.id == ZarHomeWidgetId.syncStatus),
          isTrue,
        );
        expect(
          layout.widgets.any((w) => w.id == ZarHomeWidgetId.cashBalance),
          isTrue,
        );
      }
    });

    test('industry-specific inventory widgets differ by activity', () {
      final melted = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {ZarBusinessActivity.meltedGold},
        permissions: owner,
      );
      final fx = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {ZarBusinessActivity.currencyFx},
        permissions: owner,
      );
      final coins = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {ZarBusinessActivity.coinsBars},
        permissions: owner,
      );
      expect(
        melted.widgets.any(
          (w) => w.id == ZarHomeWidgetId.meltedGoldInventory && w.visible,
        ),
        isTrue,
      );
      expect(
        melted.widgets.any((w) => w.id == ZarHomeWidgetId.fxInventory),
        isFalse,
      );
      expect(
        fx.widgets.any((w) => w.id == ZarHomeWidgetId.fxInventory && w.visible),
        isTrue,
      );
      expect(
        fx.widgets.any((w) => w.id == ZarHomeWidgetId.meltedGoldInventory),
        isFalse,
      );
      expect(
        coins.widgets
            .any((w) => w.id == ZarHomeWidgetId.coinInventory && w.visible),
        isTrue,
      );
      expect(
        coins.widgets.any((w) => w.id == ZarHomeWidgetId.jewelryCatalog),
        isFalse,
      );
    });

    test('mixed-on-definition does not allow industry-only widget everywhere',
        () {
      final meltedDef = ZarHomeWidgetRegistry.definition(
        ZarHomeWidgetId.meltedGoldInventory,
      )!;
      expect(
        ZarHomeWidgetRegistry.isAllowed(
          def: meltedDef,
          activities: {ZarBusinessActivity.currencyFx},
          permissions: owner,
        ),
        isFalse,
      );
      expect(
        ZarHomeWidgetRegistry.isAllowed(
          def: meltedDef,
          activities: {ZarBusinessActivity.meltedGold},
          permissions: owner,
        ),
        isTrue,
      );
    });

    test('sensitive widgets hidden when permission denied', () {
      final layout = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {ZarBusinessActivity.mixed},
        permissions: restricted,
      );
      expect(
        layout.widgets.any((w) => w.id == ZarHomeWidgetId.periodProfit),
        isFalse,
      );
      expect(
        layout.widgets.any((w) => w.id == ZarHomeWidgetId.bookEquity),
        isFalse,
      );
    });

    test('sanitize drops duplicates and unknown-safe fallback', () {
      final dirty = ZarHomeLayout(
        schemaVersion: 1,
        widgets: const [
          ZarHomeWidgetInstance(id: ZarHomeWidgetId.cashBalance, order: 1),
          ZarHomeWidgetInstance(id: ZarHomeWidgetId.cashBalance, order: 2),
          ZarHomeWidgetInstance(id: ZarHomeWidgetId.periodProfit, order: 3),
          ZarHomeWidgetInstance(
            id: ZarHomeWidgetId.meltedGoldInventory,
            order: 4,
          ),
        ],
      );
      final clean = ZarHomeWidgetRegistry.sanitize(
        dirty,
        activities: {ZarBusinessActivity.currencyFx},
        permissions: restricted,
      );
      expect(
        clean.widgets.where((w) => w.id == ZarHomeWidgetId.cashBalance).length,
        1,
      );
      expect(
        clean.widgets.any((w) => w.id == ZarHomeWidgetId.periodProfit),
        isFalse,
      );
      expect(
        clean.widgets.any((w) => w.id == ZarHomeWidgetId.meltedGoldInventory),
        isFalse,
      );
      expect(
        clean.widgets.any((w) => w.id == ZarHomeWidgetId.syncStatus),
        isTrue,
      );
    });
  });

  group('InMemoryZarHomeLayoutPrefs', () {
    test('persist save cancel reset isolation by user/workspace', () {
      final prefs = InMemoryZarHomeLayoutPrefs();
      final layout = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {ZarBusinessActivity.meltedGold},
        permissions: owner,
      );
      final edited = layout.copyWith(
        widgets: [
          for (final w in layout.widgets)
            if (w.id == ZarHomeWidgetId.receivables)
              w.copyWith(visible: false)
            else
              w,
        ],
      );
      prefs.write(userId: 'u1', workspaceId: 'ws1', layout: edited);
      final other = prefs.read(
        userId: 'u1',
        workspaceId: 'ws2',
        activities: {ZarBusinessActivity.meltedGold},
        permissions: owner,
      );
      expect(
        other.widgets
            .firstWhere((w) => w.id == ZarHomeWidgetId.receivables)
            .visible,
        isTrue,
      );
      final saved = prefs.read(
        userId: 'u1',
        workspaceId: 'ws1',
        activities: {ZarBusinessActivity.meltedGold},
        permissions: owner,
      );
      expect(
        saved.widgets
            .firstWhere((w) => w.id == ZarHomeWidgetId.receivables)
            .visible,
        isFalse,
      );
      prefs.clear(userId: 'u1', workspaceId: 'ws1');
      final reset = prefs.read(
        userId: 'u1',
        workspaceId: 'ws1',
        activities: {ZarBusinessActivity.meltedGold},
        permissions: owner,
      );
      expect(
        reset.widgets
            .firstWhere((w) => w.id == ZarHomeWidgetId.receivables)
            .visible,
        isTrue,
      );
    });
  });

  testWidgets('dashboard shows market unavailable without book substitute',
      (tester) async {
    final layout = ZarHomeWidgetRegistry.defaultLayoutFor(
      activities: {ZarBusinessActivity.mixed},
      permissions: owner,
    );
    // Force market widget visible.
    final withMarket = layout.copyWith(
      widgets: [
        for (final w in layout.widgets)
          if (w.id == ZarHomeWidgetId.marketNetWorth)
            w.copyWith(visible: true, order: 5)
          else
            w,
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: zarBuildThemeForFamily(brightness: Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ZarHomeWidgetDashboard(
              layout: withMarket,
              values: ZarHomeWidgetValues(
                cashToman: BigInt.from(570000000),
                bookEquityToman: BigInt.from(2040000000),
                marketAvailable: false,
                periodProfitToman: BigInt.from(50000000),
              ),
              permissions: owner,
              activities: const {ZarBusinessActivity.mixed},
              formatToman: (v) => v.toString(),
              onSaveLayout: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('ناموجود'), findsWidgets);
    expect(find.textContaining('جایگزین دفتری'), findsOneWidget);
    expect(find.text('570000000'), findsOneWidget);
    expect(find.text('2040000000'), findsOneWidget);
    expect(find.text('50000000'), findsOneWidget);
  });

  testWidgets('experience mode toggle does not require rebuild of draft',
      (tester) async {
    var mode = ZarAccountingUiMode.simple;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ZarExperienceModeToggle(
              mode: mode,
              onChanged: (next) => setState(() => mode = next),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('نمای حرفه‌ای'));
    await tester.pumpAndSettle();
    expect(mode, ZarAccountingUiMode.professional);
  });
}

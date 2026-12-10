import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/features/home/zar_home_widget_models.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/industry/zar_lab_industry_profile.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';

void main() {
  final owner = ZarUserPermissionSnapshot.localOwner(
    userId: 'u1',
    workspaceId: 'ws1',
  );

  test('lab walk list covers six industries plus mixed', () {
    expect(zarLabWalkActivities, hasLength(7));
    expect(
      zarLabWalkActivities.toSet(),
      containsAll({
        ZarBusinessActivity.manufacturedGold,
        ZarBusinessActivity.meltedGold,
        ZarBusinessActivity.currencyFx,
        ZarBusinessActivity.coinsBars,
        ZarBusinessActivity.silver,
        ZarBusinessActivity.jewelry,
        ZarBusinessActivity.mixed,
      }),
    );
  });

  test('each lab profile yields distinct primary inventory widget', () {
    ZarHomeWidgetId? primaryOf(ZarBusinessActivity a) {
      final layout = ZarHomeWidgetRegistry.defaultLayoutFor(
        activities: {a},
        permissions: owner,
      );
      final visible = layout.widgets.where((w) => w.visible).map((w) => w.id);
      const inventory = {
        ZarHomeWidgetId.manufacturedGoldInventory,
        ZarHomeWidgetId.meltedGoldInventory,
        ZarHomeWidgetId.fxInventory,
        ZarHomeWidgetId.coinInventory,
        ZarHomeWidgetId.silverInventory,
        ZarHomeWidgetId.jewelryCatalog,
      };
      for (final id in visible) {
        if (inventory.contains(id)) return id;
      }
      return null;
    }

    expect(
      primaryOf(ZarBusinessActivity.meltedGold),
      ZarHomeWidgetId.meltedGoldInventory,
    );
    expect(
      primaryOf(ZarBusinessActivity.currencyFx),
      ZarHomeWidgetId.fxInventory,
    );
    expect(
      primaryOf(ZarBusinessActivity.coinsBars),
      ZarHomeWidgetId.coinInventory,
    );
    expect(
      primaryOf(ZarBusinessActivity.silver),
      ZarHomeWidgetId.silverInventory,
    );
    expect(
      primaryOf(ZarBusinessActivity.jewelry),
      ZarHomeWidgetId.jewelryCatalog,
    );
    expect(
      primaryOf(ZarBusinessActivity.manufacturedGold),
      ZarHomeWidgetId.manufacturedGoldInventory,
    );
    // Mixed shows multiple industry inventories as visible defaults.
    final mixed = ZarHomeWidgetRegistry.defaultLayoutFor(
      activities: {ZarBusinessActivity.mixed},
      permissions: owner,
    );
    final mixedVisible = mixed.widgets
        .where((w) => w.visible)
        .map((w) => w.id)
        .toSet();
    expect(mixedVisible, contains(ZarHomeWidgetId.meltedGoldInventory));
    expect(mixedVisible, contains(ZarHomeWidgetId.fxInventory));
  });

  test('lab titles are non-empty Persian', () {
    for (final a in zarLabWalkActivities) {
      expect(zarLabIndustryTitleFa(a).trim(), isNotEmpty);
    }
  });
}

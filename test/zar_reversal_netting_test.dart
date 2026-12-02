import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/operational_daily_report_projector.dart';
import 'package:flutter_app/application/operational_inventory_projector.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

ZarDeal _deal({
  required String id,
  required ZarDealType type,
  required DateTime dealAt,
  ZarDealStatus status = ZarDealStatus.completed,
  String? reversesId,
}) {
  return ZarDeal(
    id: id,
    businessId: 'biz',
    type: type,
    personId: 'person',
    amount: ZarCurrencyAssetAmount(
      ZarCurrencyAmount(code: 'USD', minorUnits: 10000, minorUnitScale: 2),
    ),
    pricing: null,
    dealAt: dealAt,
    status: status,
    createdBy: 'owner',
    createdAt: dealAt,
    updatedAt: dealAt,
    reversesId: reversesId,
  );
}

void main() {
  test('deal reversal pair nets out of inventory and daily report', () {
    final day = DateTime(2026, 12, 6);
    final original = _deal(
      id: 'd1',
      type: ZarDealType.buy,
      dealAt: DateTime.utc(2026, 12, 6, 12),
    );
    final reversal = _deal(
      id: 'd1r',
      type: ZarDealType.sell,
      dealAt: DateTime.utc(2026, 12, 6, 14),
      reversesId: 'd1',
    );
    final deals = [original, reversal];

    expect(zarDealReversalNetOutIds(deals), {'d1', 'd1r'});

    final inventory = const ZarOperationalInventoryProjector().project(
      deals: deals,
      settlements: const [],
      allocations: const [],
    );
    expect(inventory.currencyInventory, isEmpty);

    final report = const ZarOperationalDailyReportProjector().project(
      deals: deals,
      settlements: const [],
      selectedDay: day,
    );
    expect(report.dealCount, 0);
  });
}

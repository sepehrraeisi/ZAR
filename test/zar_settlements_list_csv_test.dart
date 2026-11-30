import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_app/application/zar_settlements_list_csv.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build emits BOM and receive/deliver rows with person name', () {
    final at = DateTime.utc(2026, 6, 1, 12);
    final open = ZarSettlement(
      id: 's1',
      businessId: 'w1',
      dealId: 'd1',
      personId: 'p1',
      direction: ZarSettlementDirection.receive,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'USD', minorUnits: 10000, minorUnitScale: 2),
      ),
      scheduledAt: at,
      hasTime: true,
      status: ZarSettlementStatus.open,
      note: 'تست',
      cashboxId: 'cashbox-main',
      createdBy: 'u1',
      createdAt: at,
      updatedAt: at,
    );
    final csv = const ZarSettlementsListCsv().build(
      settlements: [open],
      personName: (_) => 'علی',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('s1'), isTrue);
    expect(csv.contains('دریافت'), isTrue);
    expect(csv.contains('علی'), isTrue);
    expect(csv.contains('d1'), isTrue);
    expect(csv.contains('currency:USD'), isTrue);
    expect(csv.contains('باز'), isTrue);
    expect(csv.contains('cashbox-main'), isTrue);
    expect(csv.contains('تست'), isTrue);
  });

  test('empty list still emits header and placeholder note', () {
    final csv = const ZarSettlementsListCsv().build(
      settlements: const [],
      personName: (_) => '',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('شناسه'), isTrue);
    expect(csv.contains('بدون تعهد'), isTrue);
  });

  test('status labels cover completed and cancelled', () {
    final at = DateTime.utc(2026, 7, 1);
    final completed = ZarSettlement(
      id: 's2',
      businessId: 'w1',
      personId: 'p1',
      direction: ZarSettlementDirection.deliver,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'AED', minorUnits: 500, minorUnitScale: 2),
      ),
      scheduledAt: at,
      hasTime: false,
      status: ZarSettlementStatus.completed,
      completedAt: at.add(const Duration(hours: 1)),
      createdBy: 'u1',
      createdAt: at,
      updatedAt: at,
    );
    final cancelled = ZarSettlement(
      id: 's3',
      businessId: 'w1',
      personId: 'p2',
      direction: ZarSettlementDirection.receive,
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'TOMAN', minorUnits: 1000, minorUnitScale: 0),
      ),
      scheduledAt: at,
      hasTime: false,
      status: ZarSettlementStatus.cancelled,
      createdBy: 'u1',
      createdAt: at,
      updatedAt: at,
    );
    final csv = const ZarSettlementsListCsv().build(
      settlements: [completed, cancelled],
      personName: (id) => id == 'p1' ? 'رضا' : 'مینا',
    );
    expect(csv.contains('تحویل'), isTrue);
    expect(csv.contains('تکمیل‌شده'), isTrue);
    expect(csv.contains('لغو‌شده'), isTrue);
  });
}

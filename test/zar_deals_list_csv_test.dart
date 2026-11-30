import 'package:flutter_app/application/zar_deals_list_csv.dart';
import 'package:flutter_app/application/zar_people_balance_csv.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build emits BOM and buy/sell rows with person name', () {
    final at = DateTime.utc(2026, 6, 1, 12);
    final deal = ZarDeal(
      id: 'd1',
      businessId: 'w1',
      type: ZarDealType.sell,
      personId: 'p1',
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'USD', minorUnits: 10000, minorUnitScale: 2),
      ),
      dealAt: at,
      status: ZarDealStatus.active,
      note: 'تست',
      createdBy: 'u1',
      createdAt: at,
      updatedAt: at,
    );
    final csv = const ZarDealsListCsv().build(
      deals: [deal],
      personName: (_) => 'علی',
    );
    expect(csv.startsWith(ZarPeopleBalanceCsv.bom), isTrue);
    expect(csv.contains('d1'), isTrue);
    expect(csv.contains('فروش'), isTrue);
    expect(csv.contains('علی'), isTrue);
    expect(csv.contains('currency:USD'), isTrue);
    expect(csv.contains('تست'), isTrue);
  });
}
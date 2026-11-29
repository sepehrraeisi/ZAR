import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('official coin seeds carry market weight and fineness', () {
    final coins = zarInitialCoinTypes(now: DateTime.utc(2026, 1, 1));
    ZarCoinType byId(String id) => coins.singleWhere((row) => row.id == id);

    expect(byId('coin-emami').defaultWeightGrams, '8.133');
    expect(byId('coin-emami').defaultFineness, '900');
    expect(byId('coin-half').defaultWeightGrams, '4.067');
    expect(byId('coin-quarter').defaultWeightGrams, '2.034');
    expect(byId('coin-one-gram').defaultWeightGrams, '1');
    expect(byId('coin-one-gram').defaultFineness, '999');
  });

  test('currency seeds include TOMAN, USD, and AED', () {
    final codes = zarInitialCurrencyTypes(
      now: DateTime.utc(2026, 1, 1),
    ).map((row) => row.code).toSet();
    expect(codes.containsAll({'TOMAN', 'USD', 'AED'}), isTrue);
  });
}

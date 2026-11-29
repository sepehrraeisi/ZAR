import 'package:flutter_app/domain/zar_cash_entry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('silver amount round-trips through domain map', () {
    final original = ZarSilverAssetAmount(
      ZarSilverQuantity(
        decimal: '12.5',
        unit: ZarGoldUnit.gram,
        purity: '999',
      ),
    );
    final restored =
        ZarAssetAmount.fromMap(original.toMap()) as ZarSilverAssetAmount;
    expect(restored.value.decimal, '12.5');
    expect(restored.value.unit, ZarGoldUnit.gram);
    expect(restored.value.purity, '999');
  });

  test('silver pricing calculate uses weight fineness reference', () {
    final pricing = ZarSilverDealPricing.calculate(
      fineness: '925',
      priceReferenceFineness: '925',
      inputWeight: '100',
      inputWeightUnit: ZarGoldUnit.gram,
      priceUnit: ZarGoldUnit.gram,
      pricePerUnitToman: ZarTomanAmount(50000),
    );
  expect(pricing.totalToman.wholeTomans, 5000000);
    final restored =
        ZarDealPricing.fromMap(pricing.toMap()) as ZarSilverDealPricing;
    expect(restored.fineness, '925');
    expect(restored.totalToman.wholeTomans, pricing.totalToman.wholeTomans);
  });

  test('gold and silver cashQuantities use distinct bucket keys', () {
    final gold = cashQuantities(
      ZarGoldAssetAmount(
        ZarGoldQuantity(decimal: '10', unit: ZarGoldUnit.gram, purity: '750'),
      ),
    );
    final silver = cashQuantities(
      ZarSilverAssetAmount(
        ZarSilverQuantity(decimal: '10', unit: ZarGoldUnit.gram, purity: '925'),
      ),
    );
    expect(gold.keys.single, 'gold:750');
    expect(silver.keys.single, 'silver:925');
    expect(gold.keys.single, isNot(silver.keys.single));
  });

  test('925 and 999 silver purities stay separate identities', () {
    final a = cashQuantities(
      ZarSilverAssetAmount(
        ZarSilverQuantity(decimal: '5', unit: ZarGoldUnit.gram, purity: '925'),
      ),
    );
    final b = cashQuantities(
      ZarSilverAssetAmount(
        ZarSilverQuantity(decimal: '5', unit: ZarGoldUnit.gram, purity: '999'),
      ),
    );
    expect(a.keys.single, 'silver:925');
    expect(b.keys.single, 'silver:999');
    expect(a.keys.single, isNot(b.keys.single));
  });
}
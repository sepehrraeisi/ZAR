import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  final bridge = ZarLegacyPresentationBridge(
    businessId: 'biz',
    userId: 'user',
  );

  test('silver deal UI round-trips through bridge', () {
    final deal = ZarDeal(
      id: 'd-silver',
      businessId: 'biz',
      type: ZarDealType.buy,
      personId: 'p1',
      amount: ZarSilverAssetAmount(
        ZarSilverQuantity(
          decimal: '10',
          unit: ZarGoldUnit.gram,
          purity: zarDefaultSilverFineness,
        ),
      ),
      pricing: ZarSilverDealPricing.calculate(
        fineness: zarDefaultSilverFineness,
        inputWeight: '10',
        inputWeightUnit: ZarGoldUnit.gram,
        priceUnit: ZarGoldUnit.gram,
        pricePerUnitToman: ZarTomanAmount(100000),
      ),
      dealAt: DateTime.utc(2026, 11, 30, 12),
      createdBy: 'user',
      createdAt: DateTime.utc(2026, 11, 30, 12),
      updatedAt: DateTime.utc(2026, 11, 30, 12),
    );

    final ui = bridge.dealToUi(deal);
    expect(ui.assetLabel, 'گرم نقره');
    expect(ui.goldFineness, zarDefaultSilverFineness);

    final back = bridge.dealFromUi(ui);
    expect(back.amount, isA<ZarSilverAssetAmount>());
    expect(back.pricing, isA<ZarSilverDealPricing>());
    final amount = back.amount as ZarSilverAssetAmount;
    expect(amount.value.purity, zarDefaultSilverFineness);
  });

  test('silver AppRecord maps to silver settlement amount', () {
    final record = AppRecord(
      id: 's1',
      type: RecordType.settlement,
      operationLabel: 'دریافت',
      personId: 'p1',
      amountDisplay: '۵',
      assetLabel: 'گرم نقره',
      date: Jalali(1404, 9, 9),
      time: const TimeOfDay(hour: 10, minute: 0),
      goldFineness: '999',
      goldInputWeight: '5',
      goldInputUnit: ZarGoldUnit.gram.name,
    );
    final settlement = bridge.settlementFromUi(record);
    expect(settlement.amount, isA<ZarSilverAssetAmount>());
    expect(
      (settlement.amount as ZarSilverAssetAmount).value.purity,
      '999',
    );
  });
}

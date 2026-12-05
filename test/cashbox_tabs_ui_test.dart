import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';

final _at = DateTime.utc(2026, 10, 2, 12);

ZarAssetAmount _gold(String value) =>
    ZarGoldAssetAmount(ZarGoldQuantity(decimal: value, purity: '750'));

ZarAssetAmount _money(int value) => ZarCurrencyAssetAmount(
      ZarCurrencyAmount(code: 'TOMAN', minorUnits: value, minorUnitScale: 0),
    );

ZarPerson _person() => ZarPerson(
      id: 'p1',
      displayName: 'رضا محمدی',
      createdAt: _at,
      updatedAt: _at,
      createdBy: 'u',
    );

ZarDeal _pendingDeal() => ZarDeal(
      id: 'd1',
      businessId: 'b',
      type: ZarDealType.buy,
      personId: 'p1',
      amount: _gold('10'),
      pricing: ZarGoldDealPricing.calculate(
        fineness: '750',
        inputWeight: '10',
        inputWeightUnit: ZarGoldUnit.gram,
        priceUnit: ZarGoldUnit.gram,
        pricePerUnitToman: ZarTomanAmount(10),
      ),
      dealAt: _at,
      createdBy: 'u',
      createdAt: _at,
      updatedAt: _at,
    );

ZarSettlement _openSettlement({required DateTime scheduledAt}) => ZarSettlement(
      id: 's1',
      businessId: 'b',
      personId: 'p1',
      direction: ZarSettlementDirection.receive,
      amount: _money(500000),
      scheduledAt: scheduledAt,
      hasTime: true,
      status: ZarSettlementStatus.open,
      createdBy: 'u',
      createdAt: _at,
      updatedAt: _at,
    );

Future<ZarPhaseA2Store> _storeWith(ZarDomainSnapshot snapshot) async {
  final repo = InMemoryZarDomainRepository();
  await repo.replaceCompleteSnapshot(snapshot);
  final store = ZarPhaseA2Store(
    repository: repo,
    bridge: ZarLegacyPresentationBridge(businessId: 'b', userId: 'u'),
  );
  await store.refresh();
  return store;
}

Future<void> _pumpCashbox(
  WidgetTester tester, {
  required ZarPhaseA2Store store,
  int initialTab = 0,
}) async {
  tester.view.physicalSize = const Size(720, 1544);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: CashboxScreen(
          store: store,
          businessId: 'b',
          onOpenRecord: (_) {},
          onChanged: () {},
          initialTab: initialTab,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('delivery tab shows empty state when nothing is pending', (
    tester,
  ) async {
    final store = await _storeWith(
      const ZarDomainSnapshot(people: [], deals: [], settlements: []),
    );
    await _pumpCashbox(tester, store: store, initialTab: 1);

    expect(find.byKey(const ValueKey('cashbox-delivery-empty')), findsOneWidget);
    expect(find.text('معامله‌ای در انتظار تحویل نیست.'), findsOneWidget);
    expect(find.text('ثبت تحویل'), findsNothing);
  });

  testWidgets('delivery tab lists under-delivered deals with CTA', (
    tester,
  ) async {
    final store = await _storeWith(
      ZarDomainSnapshot(
        people: [_person()],
        deals: [_pendingDeal()],
        settlements: const [],
        cashboxes: [
          ZarCashbox(
            id: zarDefaultCashboxId,
            name: zarDefaultCashboxName,
            createdAt: _at,
            updatedAt: _at,
            createdBy: 'u',
          ),
        ],
      ),
    );
    await _pumpCashbox(tester, store: store, initialTab: 1);

    expect(find.text('خرید از رضا محمدی'), findsOneWidget);
    expect(find.text('ثبت تحویل'), findsOneWidget);
    expect(find.text('باقی‌مانده'), findsOneWidget);
    expect(find.textContaining('مورد در انتظار تحویل'), findsOneWidget);
    expect(find.byKey(const ValueKey('cashbox-delivery-empty')), findsNothing);
  });

  testWidgets('obligation tab shows empty state when no open settlements', (
    tester,
  ) async {
    final store = await _storeWith(
      const ZarDomainSnapshot(people: [], deals: [], settlements: []),
    );
    await _pumpCashbox(tester, store: store, initialTab: 2);

    expect(
      find.byKey(const ValueKey('cashbox-obligation-empty')),
      findsOneWidget,
    );
    expect(find.text('تعهد بازی برای آینده ثبت نشده.'), findsOneWidget);
  });

  testWidgets('obligation tab sorts overdue open settlements with pills', (
    tester,
  ) async {
    final overdueAt = DateTime.now().toUtc().subtract(const Duration(days: 2));
    final store = await _storeWith(
      ZarDomainSnapshot(
        people: [_person()],
        deals: const [],
        settlements: [_openSettlement(scheduledAt: overdueAt)],
        cashboxes: [
          ZarCashbox(
            id: zarDefaultCashboxId,
            name: zarDefaultCashboxName,
            createdAt: _at,
            updatedAt: _at,
            createdBy: 'u',
          ),
        ],
      ),
    );
    await _pumpCashbox(tester, store: store, initialTab: 2);

    expect(find.text('دریافت'), findsOneWidget);
    expect(find.text('رضا محمدی'), findsOneWidget);
    expect(find.text('عقب‌افتاده'), findsOneWidget);
    expect(find.textContaining('مورد ·'), findsOneWidget);
    expect(find.textContaining('عقب‌افتاده'), findsWidgets);
    expect(
      find.byKey(const ValueKey('cashbox-obligation-empty')),
      findsNothing,
    );
  });
}

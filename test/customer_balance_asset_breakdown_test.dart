import 'package:flutter_app/application/customer_operational_balance_projector.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/zar_payment_allocation.dart';
import 'package:flutter_test/flutter_test.dart';

final _at = DateTime.utc(2026, 9, 11, 12);

ZarSettlement _settlement(
  String id,
  ZarSettlementDirection direction,
  ZarAssetAmount amount, {
  ZarSettlementStatus status = ZarSettlementStatus.completed,
}) => ZarSettlement(
  id: id,
  businessId: 'business',
  personId: 'person',
  direction: direction,
  amount: amount,
  scheduledAt: _at,
  hasTime: true,
  status: status,
  completedAt: status == ZarSettlementStatus.completed ? _at : null,
  createdBy: 'user',
  createdAt: _at,
  updatedAt: _at,
);

void main() {
  const projector = ZarCustomerOperationalBalanceProjector();

  test('groups completed movements by currency and gold fineness', () {
    final value = projector.project(
      personId: 'person',
      deals: const [],
      settlements: [
        _settlement(
          'usd',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'USD',
              minorUnits: 10000,
              minorUnitScale: 0,
            ),
          ),
        ),
        _settlement(
          'eur',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'EUR',
              minorUnits: 45000,
              minorUnitScale: 0,
            ),
          ),
        ),
        _settlement(
          'gold-750',
          ZarSettlementDirection.receive,
          ZarGoldAssetAmount(ZarGoldQuantity(decimal: '100', purity: '750')),
        ),
        _settlement(
          'gold-740',
          ZarSettlementDirection.receive,
          ZarGoldAssetAmount(ZarGoldQuantity(decimal: '25.5', purity: '740')),
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    expect(
      value.payableAssetBuckets.map((item) => item.currencyCode),
      containsAll(<String?>['USD', 'EUR']),
    );
    expect(
      value.payableAssetBuckets.map((item) => item.goldFineness),
      containsAll(<String?>['750', '740']),
    );
    expect(value.payableAssetBuckets, hasLength(4));
  });

  test('keeps coin variants separate and folds open non-toman obligations', () {
    final imam = ZarCoinLine(
      id: 'line-1',
      coinTypeId: 'imam',
      coinTypeNameSnapshot: 'سکه امامی',
      quantity: 2,
    );
    final quarter = ZarCoinLine(
      id: 'line-2',
      coinTypeId: 'quarter',
      coinTypeNameSnapshot: 'ربع‌سکه',
      quantity: 3,
      weightPerPieceGrams: '0.5',
      fineness: '750',
    );
    final completed = ZarSettlement(
      id: 'completed',
      businessId: 'business',
      personId: 'person',
      direction: ZarSettlementDirection.receive,
      amount: ZarCoinBundleAmount([imam]),
      scheduledAt: _at,
      hasTime: true,
      status: ZarSettlementStatus.completed,
      completedAt: _at,
      createdBy: 'user',
      createdAt: _at,
      updatedAt: _at,
    );
    final value = projector.project(
      personId: 'person',
      deals: const [],
      settlements: [
        completed,
        _settlement(
          'open-coins',
          ZarSettlementDirection.deliver,
          ZarCoinBundleAmount([quarter]),
          status: ZarSettlementStatus.open,
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    // Completed receive credits the counterparty (payable imami coins).
    expect(
      value.payableAssetBuckets.map((item) => item.displayName),
      contains(contains('سکه امامی')),
    );
    expect(
      value.payableAssetBuckets
          .firstWhere((item) => item.displayName?.contains('سکه امامی') ?? false)
          .amount,
      '2',
    );
    // Open deliver keeps obligation direction (also payable / we owe them).
    expect(
      value.payableAssetBuckets.map((item) => item.displayName),
      contains(contains('ربع‌سکه')),
    );
  });

  test('standalone open TOMAN receive (no dealId) appears as live receivable', () {
    final value = projector.project(
      personId: 'person',
      deals: const [],
      settlements: [
        _settlement(
          'open-toman',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'TOMAN',
              minorUnits: 5000000,
              minorUnitScale: 0,
            ),
          ),
          status: ZarSettlementStatus.open,
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    expect(value.receivableToman, BigInt.from(5000000));
    expect(value.receivableAssetBuckets.single.currencyCode, 'TOMAN');
    expect(value.receivableAssetBuckets.single.amount, '5000000');
  });

  test('open TOMAN with dealId stays live when linked deal is cancelled', () {
    final cancelledDeal = ZarDeal(
      id: 'deal-cancelled',
      businessId: 'business',
      type: ZarDealType.sell,
      personId: 'person',
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'USD', minorUnits: 100, minorUnitScale: 0),
      ),
      pricing: ZarCurrencyDealPricing(
        tomanPerUnit: '100000',
        totalToman: ZarTomanAmount(10000000),
      ),
      dealAt: _at,
      status: ZarDealStatus.cancelled,
      createdBy: 'user',
      createdAt: _at,
      updatedAt: _at,
    );
    final value = projector.project(
      personId: 'person',
      deals: [cancelledDeal],
      settlements: [
        ZarSettlement(
          id: 'open-linked',
          businessId: 'business',
          dealId: 'deal-cancelled',
          personId: 'person',
          direction: ZarSettlementDirection.receive,
          amount: ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'TOMAN',
              minorUnits: 3000000,
              minorUnitScale: 0,
            ),
          ),
          scheduledAt: _at,
          hasTime: true,
          status: ZarSettlementStatus.open,
          createdBy: 'user',
          createdAt: _at,
          updatedAt: _at,
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    expect(value.receivableToman, BigInt.from(3000000));
    expect(
      value.obligations.map((o) => o.targetId),
      contains('open-linked'),
    );
    expect(
      value.obligations.any((o) => o.targetId == 'deal-cancelled'),
      isFalse,
    );
  });

  test('priced active deal excludes linked open TOMAN from allocation targets', () {
    final deal = ZarDeal(
      id: 'deal-active',
      businessId: 'business',
      type: ZarDealType.sell,
      personId: 'person',
      amount: ZarCurrencyAssetAmount(
        ZarCurrencyAmount(code: 'USD', minorUnits: 100, minorUnitScale: 0),
      ),
      pricing: ZarCurrencyDealPricing(
        tomanPerUnit: '100000',
        totalToman: ZarTomanAmount(10000000),
      ),
      dealAt: _at,
      status: ZarDealStatus.active,
      createdBy: 'user',
      createdAt: _at,
      updatedAt: _at,
    );
    final value = projector.project(
      personId: 'person',
      deals: [deal],
      settlements: [
        ZarSettlement(
          id: 'open-installment',
          businessId: 'business',
          dealId: 'deal-active',
          personId: 'person',
          direction: ZarSettlementDirection.receive,
          amount: ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'TOMAN',
              minorUnits: 3000000,
              minorUnitScale: 0,
            ),
          ),
          scheduledAt: _at,
          hasTime: true,
          status: ZarSettlementStatus.open,
          createdBy: 'user',
          createdAt: _at,
          updatedAt: _at,
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    expect(value.receivableToman, BigInt.from(10000000));
    expect(value.obligations.map((o) => o.targetId), ['deal-active']);
  });

  test('live ledger provenance includes open USD receive', () {
    final ledger = const ZarCustomerLedgerProjector().project(
      personId: 'person',
      deals: const [],
      settlements: [
        _settlement(
          'open-usd',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'USD',
              minorUnits: 10000,
              minorUnitScale: 0,
            ),
          ),
          status: ZarSettlementStatus.open,
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
      includeOpenObligations: true,
    );
    final lines = ledger.statementFor('currency:USD');
    expect(lines, isNotEmpty);
    expect(lines.last.runningDirection, ZarSettlementDirection.receive);
    expect(lines.last.runningAmount, '10000');
    expect(lines.single.posting.sourceLabel, 'تعهد دریافت');
  });

  test('open USD receive appears as live receivable on the person', () {
    final value = projector.project(
      personId: 'person',
      deals: const [],
      settlements: [
        _settlement(
          'open-usd',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(
              code: 'USD',
              minorUnits: 10000,
              minorUnitScale: 0,
            ),
          ),
          status: ZarSettlementStatus.open,
        ),
        _settlement(
          'completed-usd-credit',
          ZarSettlementDirection.receive,
          ZarCurrencyAssetAmount(
            ZarCurrencyAmount(code: 'USD', minorUnits: 1000, minorUnitScale: 0),
          ),
        ),
      ],
      allocations: const <ZarPaymentAllocation>[],
    );

    // Open 10_000 receive = طلب; completed 1_000 receive = بدهی credit.
    // Net: 9_000 receivable USD.
    expect(value.receivableAssetBuckets.single.currencyCode, 'USD');
    expect(value.receivableAssetBuckets.single.amount, '9000');
    expect(value.payableAssetBuckets, isEmpty);
  });
}

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mandatory independent numerical scenario — Expected Values from P5 brief.
void main() {
  const ws = 'ws-p5-acc';
  const actor = 'owner-1';
  const cashA = 'cash-a';
  const cashB = 'cash-b';
  final openAt = DateTime.utc(2026, 8, 1, 8);
  final opsStart = DateTime.utc(2026, 8, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA, cashB], actorId: actor);
    return repo;
  }

  test('P5 acceptance scenario Expected Values', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');

    // Opening: cash 1B + gold 100g carrying 1B → equity 2B
    w.repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'open-cash',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: openAt,
        payload: {
          'amountToman': '1000000000',
          'cashboxId': cashA,
        },
      ),
    );
    w.postOpeningInventory(
      asset: gold,
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'open-gold',
    );

    // 1. Buy 50g for 600M paid cash
    final buy = w.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: gold,
      quantity: '50',
      amountToman: BigInt.from(600000000),
      actorId: actor,
      effectiveAt: opsStart,
      tradeId: 't-buy',
      idempotencyKey: 'op1-trade',
    );
    w.postDelivery(
      obligationId: buy.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '50',
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(minutes: 1)),
      settleAmountToman: BigInt.from(600000000),
      idempotencyKey: 'op1-dlv',
    );

    // 2. Sell 30g for 390M on credit
    final sell = w.postTradeAgreement(
      personId: 'cust-1',
      side: 'sell',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 1)),
      tradeId: 't-sell',
      idempotencyKey: 'op2-trade',
    );
    w.postDelivery(
      obligationId: sell.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '30',
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 1, minutes: 1)),
      idempotencyKey: 'op2-dlv',
    );

    // 3. Collect 150M
    w.postCollection(
      personId: 'cust-1',
      cashboxId: cashA,
      amountToman: BigInt.from(150000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 2)),
      idempotencyKey: 'op3-col',
    );

    // 4. Expense 20M
    w.postExpense(
      cashboxId: cashA,
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 3)),
      idempotencyKey: 'op4-exp',
    );

    // 5. Owner withdrawal 10M
    w.postWithdrawal(
      cashboxId: cashA,
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 4)),
      idempotencyKey: 'op5-draw',
    );

    // 6. Customer deposit 50M
    w.postDeposit(
      personId: 'cust-2',
      cashboxId: cashA,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 5)),
      idempotencyKey: 'op6-dep',
    );

    // 7. Internal transfer 50M A→B
    w.postTransfer(
      fromCashboxId: cashA,
      toCashboxId: cashB,
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 6)),
      amountToman: BigInt.from(50000000),
      idempotencyKey: 'op7-xfer',
    );

    final store = repo.memoryStore;
    final reports = ZarAccountingReports(store);
    final layer = store.costLayerForAsset('gold:750')!;

    expect(layer.remainingQuantity, '120');
    expect(layer.carryingCostToman, BigInt.from(1280000000));

    final cashTotal = BigInt.parse(
          store.cashboxQuantity(
            cashboxId: cashA,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ) +
        BigInt.parse(
          store.cashboxQuantity(
            cashboxId: cashB,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        );
    expect(cashTotal, BigInt.from(570000000));

    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    expect(
      store.accountBalanceToman(ar.accountId),
      BigInt.from(240000000),
    );

    final pl = reports.profitAndLoss();
    expect(pl.revenue, BigInt.from(390000000));
    expect(pl.cogs, BigInt.from(320000000));
    expect(pl.grossProfit, BigInt.from(70000000));
    expect(pl.operatingExpenses, BigInt.from(20000000));
    expect(pl.netProfit, BigInt.from(50000000));
    expect(
      pl.cogsSales.every((s) => s.status != ZarCogsSaleStatus.missing),
      isTrue,
    );

    final bs = reports.balanceSheet();
    expect(bs.totalAssets, BigInt.from(2090000000));
    expect(
      bs.liabilities
          .where((r) => r.accountId ==
              store.requireRole(ZarAccountSystemRole.customerDeposits).accountId)
          .single
          .balanceToman,
      BigInt.from(50000000),
    );
    expect(bs.totalEquity, BigInt.from(2040000000));
    expect(bs.difference, BigInt.zero);

    final period = ZarReportPeriod.custom(
      fromInclusive: opsStart,
      toInclusive: opsStart.add(const Duration(days: 1)),
      label: 'ops',
    );
    final cf = reports.cashFlow(period: period);
    expect(cf.operating, BigInt.from(-420000000));
    expect(cf.financing, BigInt.from(-10000000));
    expect(cf.netMovement, BigInt.from(-430000000));
    expect(cf.transferEliminated, BigInt.from(50000000));

    // Market valuation (managerial) — no journal mutation.
    final journalCountBefore = store.journals.length;
    final quote = ZarMarketRateQuote(
      quoteId: 'q-gold-750',
      workspaceId: ws,
      assetIdentity: gold,
      unitPriceToman: BigInt.from(12000000),
      quotedAt: opsStart.add(const Duration(hours: 7)),
      sourceKind: ZarMarketRateSourceKind.manual,
      fineness: '750',
    );
    repo.db.upsertMarketRateQuote(quote);
    expect(repo.db.listMarketRateQuotes(ws), hasLength(1));

    final inv = reports.inventoryValuation(
      marketUnitPriceByAssetKey: {
        'gold:750': BigInt.from(12000000),
      },
    );
    final goldRow = inv.rows.singleWhere((r) => r.asset.key == 'gold:750');
    expect(goldRow.marketValueToman, BigInt.from(1440000000));
    expect(goldRow.unrealizedDifferenceToman, BigInt.from(160000000));

    final book = reports.bookEquity();
    expect(book.bookEquityToman, BigInt.from(2040000000));
    final market = reports.marketNetWorth(quotes: [quote]);
    expect(market.unrealizedGapToman, BigInt.from(160000000));
    expect(market.marketNetWorthToman, BigInt.from(2200000000));
    final registered = reports.ownerCapitalStatement();
    expect(registered.withdrawalsToman, BigInt.from(10000000));
    final goldEq = reports.goldEquivalentCapital(
      book: book,
      market: market,
      registered: registered,
      referenceRateTomanPerGram: BigInt.from(12000000),
    );
    expect(goldEq.bookEquityGrams, '170');
    expect(goldEq.marketNetWorthGrams.startsWith('183.333'), isTrue);

    expect(store.journals.length, journalCountBefore);
    expect(pl.netProfit, BigInt.from(50000000));
  });
}

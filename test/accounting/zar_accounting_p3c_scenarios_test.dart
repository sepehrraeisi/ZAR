import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p3c';
  const actor = 'user-1';
  const cash = 'cash-main';
  final day = DateTime.utc(2026, 7, 1, 12);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  void seedCash(ZarCanonicalLiveWriter live, BigInt amount) {
    live.repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'seed-cash-${amount}',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day,
        payload: {'amountToman': amount.toString(), 'cashboxId': cash},
      ),
    );
  }

  test('Scenario A — agreement only', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    seedCash(live, BigInt.from(1000000000));

    final trade = live.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-a',
      idempotencyKey: 'a-trade',
    );
    expect(trade.journals, isEmpty);
    expect(
      repo.db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cash,
        assetIdentityKey: 'gold:750',
      ),
      '0',
    );
    expect(repo.memoryStore.costLayerForAsset('gold:750'), isNull);
    expect(repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo), BigInt.zero);
    final gold = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750');
    final money = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'currency:TOMAN');
    expect(gold.remainingQuantity, '100');
    expect(money.remainingQuantity, '1000000000');
    expect(gold.economicKind, ZarObligationEconomicKind.executoryTrade);
    expect(
      repo.memoryStore.obligations.values.where((o) => o.isRecognizedPayable),
      isEmpty,
    );
  });

  test('Scenario B — partial delivery, pay, complete', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    seedCash(live, BigInt.from(1000000000));
    final trade = live.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-b',
      idempotencyKey: 'b-trade',
    );
    final goldObl = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750');

    final d1 = live.postDelivery(
      obligationId: goldObl.obligationId,
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'b-dlv-40',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'gold:750'),
      '40',
    );
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman, BigInt.from(400000000));
    final ap1 = d1.obligationsCreated.singleWhere((o) => o.isRecognizedPayable);
    expect(ap1.remainingQuantity, '400000000');

    live.postPayablePayment(
      personId: 'p1',
      cashboxId: cash,
      amountToman: BigInt.from(300000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: ap1.obligationId,
      idempotencyKey: 'b-pay-300',
    );
    expect(repo.memoryStore.obligations[ap1.obligationId]!.remainingQuantity, '100000000');
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:TOMAN'),
      '700000000',
    );

    live.postDelivery(
      obligationId: goldObl.obligationId,
      quantity: '60',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      idempotencyKey: 'b-dlv-60',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'gold:750'),
      '100',
    );
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman, BigInt.from(1000000000));

    // Pay remaining recognized AP (100M from first + 600M from second).
    final openAp = repo.memoryStore.obligations.values
        .where((o) => o.isRecognizedPayable && o.isOpen)
        .toList();
    var remainingAp = BigInt.zero;
    for (final o in openAp) {
      remainingAp += BigInt.parse(o.remainingQuantity);
    }
    expect(remainingAp, BigInt.from(700000000));
    for (final o in openAp) {
      live.postPayablePayment(
        personId: 'p1',
        cashboxId: cash,
        amountToman: BigInt.parse(o.remainingQuantity),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 4)),
        obligationId: o.obligationId,
        idempotencyKey: 'b-pay-${o.obligationId}',
      );
    }
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:TOMAN'),
      '0',
    );
    expect(
      repo.memoryStore.obligations.values.where((o) => o.isOpen),
      isEmpty,
    );
  });

  test('Scenario C — prepayment before delivery', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    seedCash(live, BigInt.from(1000000000));
    live.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-c',
      idempotencyKey: 'c-trade',
    );
    live.postSupplierPrepayment(
      personId: 'p1',
      cashboxId: cash,
      amountToman: BigInt.from(300000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't-c',
      idempotencyKey: 'c-prepay',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:TOMAN'),
      '700000000',
    );
    expect(repo.memoryStore.obligations.values.where((o) => o.isRecognizedPayable), isEmpty);
    expect(repo.memoryStore.costLayerForAsset('gold:750'), isNull);
    expect(
      repo.requireRole(ZarAccountSystemRole.supplierAdvances).letBalance(repo),
      BigInt.from(300000000),
    );
  });

  test('Scenario D — cash sale with COGS', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'd-oinv',
    );
    final trade = live.postTradeAgreement(
      personId: 'p2',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '30',
      amountToman: BigInt.from(360000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't-d',
      idempotencyKey: 'd-trade',
    );
    final goldObl = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750');
    live.postDelivery(
      obligationId: goldObl.obligationId,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(360000000),
      settleCashboxId: cash,
      idempotencyKey: 'd-dlv',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'gold:750'),
      '70',
    );
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman, BigInt.from(700000000));
    expect(
      repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo),
      BigInt.from(360000000),
    );
    expect(
      repo.requireRole(ZarAccountSystemRole.cogs).letBalance(repo),
      BigInt.from(300000000),
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:TOMAN'),
      '360000000',
    );
  });

  test('Scenario E — credit sale then collection', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'e-oinv',
    );
    final trade = live.postTradeAgreement(
      personId: 'p2',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '30',
      amountToman: BigInt.from(360000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-e',
      idempotencyKey: 'e-trade',
    );
    final goldObl = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750');
    final dlv = live.postDelivery(
      obligationId: goldObl.obligationId,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'e-dlv',
    );
    final ar = dlv.obligationsCreated.singleWhere((o) => o.isRecognizedReceivable);
    expect(ar.remainingQuantity, '360000000');
    final revBefore = repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo);
    live.postCollection(
      personId: 'p2',
      cashboxId: cash,
      amountToman: BigInt.from(360000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 'e-col',
    );
    expect(repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo), revBefore);
    expect(repo.requireRole(ZarAccountSystemRole.cogs).letBalance(repo), BigInt.from(300000000));
  });

  test('Scenario F — advance before delivery', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'f-oinv',
    );
    live.postTradeAgreement(
      personId: 'p2',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '30',
      amountToman: BigInt.from(360000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-f',
      idempotencyKey: 'f-trade',
    );
    live.postCustomerAdvance(
      personId: 'p2',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't-f',
      idempotencyKey: 'f-adv',
    );
    expect(repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo), BigInt.zero);
    expect(repo.requireRole(ZarAccountSystemRole.cogs).letBalance(repo), BigInt.zero);
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'gold:750'),
      '100',
    );
    expect(
      repo.requireRole(ZarAccountSystemRole.customerAdvances).letBalance(repo),
      BigInt.from(100000000),
    );
  });

  test('Scenario G — missing cost basis blocks sale', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    final trade = live.postTradeAgreement(
      personId: 'p2',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '30',
      amountToman: BigInt.from(360000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-g',
      idempotencyKey: 'g-trade',
    );
    final goldObl = trade.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750');
    expect(
      () => live.postDelivery(
        obligationId: goldObl.obligationId,
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'g-dlv',
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('Weighted average acceptance', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    // Buy 100g @ 10M/g = 1B
    seedCash(live, BigInt.from(2000000000));
    final t1 = live.postTradeAgreement(
      personId: 'sup',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'w1',
      idempotencyKey: 'w-buy1',
    );
    live.postDelivery(
      obligationId: t1.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750').obligationId,
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'w-dlv1',
    );
    // Buy 50g @ 12M = 600M
    final t2 = live.postTradeAgreement(
      personId: 'sup',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '50',
      amountToman: BigInt.from(600000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'w2',
      idempotencyKey: 'w-buy2',
    );
    live.postDelivery(
      obligationId: t2.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750').obligationId,
      quantity: '50',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'w-dlv2',
    );
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity, '150');
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman, BigInt.from(1600000000));

    final sell = live.postTradeAgreement(
      personId: 'cust',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'w-sell',
      idempotencyKey: 'w-sell',
    );
    live.postDelivery(
      obligationId: sell.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'gold:750').obligationId,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(390000000),
      idempotencyKey: 'w-sell-dlv',
    );
    expect(repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo), BigInt.from(390000000));
    expect(repo.requireRole(ZarAccountSystemRole.cogs).letBalance(repo), BigInt.from(320000000));
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity, '120');
    expect(repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman, BigInt.from(1280000000));
  });

  test('USD managerial trade fixture', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    seedCash(live, BigInt.from(100000000));
    final buy = live.postTradeAgreement(
      personId: 'fx',
      side: 'buy',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      unit: 'USD',
      tradeId: 'usd-buy',
      idempotencyKey: 'usd-buy',
    );
    live.postDelivery(
      obligationId: buy.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'currency:USD').obligationId,
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'usd-dlv-buy',
    );
    // Pay AP for full amount
    final ap = repo.memoryStore.obligations.values.singleWhere((o) => o.isRecognizedPayable && o.isOpen);
    live.postPayablePayment(
      personId: 'fx',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 'usd-pay',
    );
    final sell = live.postTradeAgreement(
      personId: 'fx2',
      side: 'sell',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'usd-sell',
      idempotencyKey: 'usd-sell',
    );
    live.postDelivery(
      obligationId: sell.obligationsCreated.firstWhere((o) => o.assetIdentity.key == 'currency:USD').obligationId,
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(44000000),
      idempotencyKey: 'usd-dlv-sell',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:USD'),
      '600',
    );
    expect(
      repo.db.cashboxQuantity(workspaceId: ws, cashboxId: cash, assetIdentityKey: 'currency:TOMAN'),
      '44000000',
    );
    expect(repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman, BigInt.from(60000000));
    // Managerial margin = 4M — not asserted as statutory FX P&L.
    // P5: FX delivery credits acct-4400 (فروش ارز), not gold sales role 4100.
    expect(
      repo.memoryStore.accountBalanceToman('acct-4400'),
      BigInt.from(44000000),
    );
    expect(
      repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo),
      BigInt.zero,
    );
    expect(repo.requireRole(ZarAccountSystemRole.cogs).letBalance(repo), BigInt.from(40000000));
  });

  test('Quick Add bridge posts through canonical writer', () {
    final repo = boot();
    final live = ZarCanonicalLiveWriter(repo);
    seedCash(live, BigInt.from(1000000000));
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'qa-oinv',
    );
    final bridge = ZarQuickAddCanonicalBridge(live);
    final summary = bridge.postFromQuickAddDraft(
      opsDocumentId: 'deal-qa-1',
      operation: 'فروش',
      assetLabel: 'طلا',
      personId: 'p-qa',
      amount: '30',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.from(360000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '30',
      settledToman: BigInt.from(360000000),
    );
    expect(summary.receipts, isNotEmpty);
    expect(summary.persianLines, isNotEmpty);
    expect(summary.idempotencyRoot, 'qa:deal-qa-1');
    expect(repo.requireRole(ZarAccountSystemRole.revenueSales).letBalance(repo), BigInt.from(360000000));
  });
}

extension on ZarAccount {
  BigInt letBalance(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.accountBalanceToman(accountId);
}

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_app/application/zar_financial_report_export.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/industry/zar_business_profile.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-C4 reporting and capital integrity.
/// RPT-01–RPT-13, CAP-01–CAP-06, historical honesty of ACC-24.
/// Expected amounts are independent literals. E1-C4 stays NOT ACCEPTED.
void main() {
  const ws = 'ws-c4';
  const actor = 'owner-c4';
  const cashA = 'cash-a';
  const cashB = 'cash-b';
  final openAt = DateTime.utc(2026, 8, 1, 8);
  final opsStart = DateTime.utc(2026, 8, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot({
    List<String> cashboxes = const [cashA, cashB],
    bool outbox = false,
  }) {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: outbox,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actor);
    return repo;
  }

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  void p5Activity(ZarCanonicalLiveWriter w) {
    final gold = ZarAssetIdentity.gold(fineness: '750');
    w.repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'c4-open-cash',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: openAt,
        payload: {'amountToman': '1000000000', 'cashboxId': cashA},
      ),
    );
    w.postOpeningInventory(
      asset: gold,
      quantity: '100',
      carryingCostToman: BigInt.from(1000000000),
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'c4-open-gold',
    );
    final buy = w.postTradeAgreement(
      personId: 'sup-1',
      side: 'buy',
      asset: gold,
      quantity: '50',
      amountToman: BigInt.from(600000000),
      actorId: actor,
      effectiveAt: opsStart,
      tradeId: 't-buy',
      idempotencyKey: 'c4-buy',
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
      idempotencyKey: 'c4-buy-dlv',
    );
    final sell = w.postTradeAgreement(
      personId: 'cust-1',
      side: 'sell',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 1)),
      tradeId: 't-sell',
      idempotencyKey: 'c4-sell',
    );
    w.postDelivery(
      obligationId: sell.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '30',
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 1, minutes: 1)),
      idempotencyKey: 'c4-sell-dlv',
    );
    w.postCollection(
      personId: 'cust-1',
      cashboxId: cashA,
      amountToman: BigInt.from(150000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 2)),
      idempotencyKey: 'c4-col',
    );
    w.postExpense(
      cashboxId: cashA,
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 3)),
      idempotencyKey: 'c4-exp',
    );
    w.postWithdrawal(
      cashboxId: cashA,
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 4)),
      idempotencyKey: 'c4-draw',
    );
    w.postDeposit(
      personId: 'cust-2',
      cashboxId: cashA,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 5)),
      idempotencyKey: 'c4-dep',
    );
    w.postTransfer(
      fromCashboxId: cashA,
      toCashboxId: cashB,
      actorId: actor,
      effectiveAt: opsStart.add(const Duration(hours: 6)),
      amountToman: BigInt.from(50000000),
      idempotencyKey: 'c4-xfer',
    );
  }

  group('P5 reconciliation fixture', () {
    test('authoritative reports match the independent P5 literals', () async {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      p5Activity(w);
      final store = repo.memoryStore;
      final reports = ZarAccountingReports(store);
      final journalsBefore = store.journals.length;

      expect(
        store.costLayerForAsset('gold:750')!.remainingQuantity,
        '120',
      );
      expect(
        store.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(1280000000),
      );

      final pl = reports.profitAndLoss();
      expect(pl.revenue, BigInt.from(390000000));
      expect(pl.returns, BigInt.zero);
      expect(pl.netSales, BigInt.from(390000000));
      expect(pl.cogs, BigInt.from(320000000));
      expect(pl.grossProfit, BigInt.from(70000000));
      expect(pl.operatingExpenses, BigInt.from(20000000));
      expect(pl.otherIncomeExpense, BigInt.zero);
      expect(pl.netProfit, BigInt.from(50000000));
      expect(pl.completeness, ZarReportCompleteness.complete);
      expect(pl.grossMarginPercent, isNotNull);

      final bs = reports.balanceSheet();
      expect(bs.totalAssets, BigInt.from(2090000000));
      expect(bs.totalLiabilities, BigInt.from(50000000));
      expect(bs.totalEquity, BigInt.from(2040000000));
      expect(bs.difference, BigInt.zero);
      expect(bs.isBalanced, isTrue);

      final capital = reports.ownerCapitalStatement();
      expect(capital.closingRegisteredCapitalToman, BigInt.from(1990000000));
      expect(capital.withdrawalsToman, BigInt.from(10000000));
      final book = reports.bookEquity();
      expect(book.bookEquityToman, BigInt.from(2040000000));
      expect(
        book.bookEquityToman - capital.closingRegisteredCapitalToman,
        pl.netProfit,
      );

      final period = ZarReportPeriod.custom(
        fromInclusive: opsStart,
        toInclusive: opsStart.add(const Duration(days: 1)),
        label: 'ops',
      );
      final cf = reports.cashFlow(period: period);
      expect(cf.operating, BigInt.from(-420000000));
      expect(cf.investing, BigInt.zero);
      expect(cf.financing, BigInt.from(-10000000));
      expect(cf.netMovement, BigInt.from(-430000000));
      expect(cf.transferEliminated, BigInt.from(50000000));
      expect(cf.openingCash, BigInt.from(1000000000));
      expect(cf.closingCash, BigInt.from(570000000));
      expect(cf.openingCash + cf.netMovement, cf.closingCash);
      expect(
        cf.lines.where((l) => l.economicType == ZarSettlementEconomicType.opening),
        isEmpty,
      );

      final tb = reports.trialBalanceSixColumn(period: period);
      expect(tb.totalOpeningDebit, tb.totalOpeningCredit);
      expect(tb.totalPeriodDebit, tb.totalPeriodCredit);
      expect(tb.totalClosingDebit, tb.totalClosingCredit);
      expect(tb.rows.every((r) => r.code != '1000'), isTrue);

      final gl = reports.generalLedger();
      final assets = gl.accounts.singleWhere((a) => a.code == '1000');
      expect(assets.isRollup, isTrue);
      expect(assets.lines, isEmpty);
      expect(assets.closingBalanceToman, bs.totalAssets);
      final postingSum = gl.accounts
          .where((a) => !a.isRollup && a.code.startsWith('1'))
          .fold(BigInt.zero, (s, a) => s + a.closingBalanceToman);
      expect(assets.closingBalanceToman, postingSum);

      final journal = reports.generalJournal();
      expect(journal.lines, isNotEmpty);
      expect(journal.lines.every((l) => l.actorId == actor), isTrue);
      expect(journal.lines.every((l) => l.createdAt != null), isTrue);

      final recon = reports.controlReconciliation();
      expect(recon.trialBalanceBalanced, isTrue);
      expect(
        recon.subledgersReconciled,
        isTrue,
        reason:
            '${recon.pairs.map((p) => '${p.name} gl=${p.generalLedgerToman} sub=${p.subledgerToman} ok=${p.matched}').join('; ')}; '
            '${recon.inventory.map((r) => '${r.assetKey} match=${r.quantityMatched} cost=${r.carryingAvailable}').join('; ')}',
      );
      expect(recon.completeness, ZarReportCompleteness.complete);
      expect(
        recon.pairs.singleWhere((p) => p.name == 'cash').generalLedgerToman,
        BigInt.from(570000000),
      );
      expect(
        recon.pairs.singleWhere((p) => p.name == 'recognized_ar').subledgerToman,
        BigInt.from(240000000),
      );
      expect(
        recon.pairs
            .singleWhere((p) => p.name == 'customer_deposits')
            .subledgerToman,
        BigInt.from(50000000),
      );

      final quote = ZarMarketRateQuote(
        quoteId: 'q-c4',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
        unitPriceToman: BigInt.from(12000000),
        quotedAt: opsStart.add(const Duration(hours: 7)),
        sourceKind: ZarMarketRateSourceKind.manual,
        fineness: '750',
        sourceLabel: 'synthetic',
      );
      final market = reports.marketNetWorth(quotes: [quote]);
      expect(market.status, ZarMarketValuationStatus.complete);
      expect(market.inventoryMarketToman, BigInt.from(1440000000));
      expect(market.unrealizedGapToman, BigInt.from(160000000));
      expect(market.marketNetWorthToman, BigInt.from(2200000000));
      expect(market.bookEquityToman, BigInt.from(2040000000));
      final goldEq = reports.goldEquivalentCapital(
        book: book,
        market: market,
        registered: capital,
        referenceRateTomanPerGram: BigInt.from(12000000),
      );
      expect(goldEq.bookEquityGrams, '170');
      expect(goldEq.marketNetWorthGrams.startsWith('183.333333'), isTrue);
      expect(
        goldEq.display(
          unit: ZarGoldEquivalentDisplayUnit.toman,
          toman: book.bookEquityToman,
        ),
        '2040000000',
      );
      expect(
        goldEq.display(
          unit: ZarGoldEquivalentDisplayUnit.rial,
          toman: book.bookEquityToman,
        ),
        '20400000000',
      );
      expect(reports.profitAndLoss().netProfit, BigInt.from(50000000));
      expect(store.journals.length, journalsBefore);

      final csv = const ZarFinancialReportExport().profitAndLossCsv(pl);
      expect(csv, contains('390000000'));
      expect(csv, contains('320000000'));
      expect(csv, contains('50000000'));
      expect(csv, contains(pl.completeness.name));

      final backup = repo.db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
      );
      restored.bootstrap(
        cashboxIds: const [cashA, cashB],
        actorId: actor,
        authorizeActorToPost: true,
      );
      final again = ZarAccountingReports(restored.memoryStore);
      expect(again.profitAndLoss().netProfit, BigInt.from(50000000));
      expect(again.balanceSheet().difference, BigInt.zero);
      expect(again.bookEquity().bookEquityToman, BigInt.from(2040000000));
      expect(
        again.controlReconciliation().subledgersReconciled,
        isTrue,
      );
    });

    test('a balanced trial balance does not prove an unexplained subledger', () {
      final repo = boot();
      p5Activity(ZarCanonicalLiveWriter(repo));
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable &&
            o.assetIdentity.key == 'currency:TOMAN',
      );
      repo.memoryStore.obligations[ar.obligationId] =
          ar.copyWithRemaining('1');
      final recon = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      expect(recon.trialBalanceBalanced, isTrue);
      expect(recon.subledgersReconciled, isFalse);
      expect(recon.completeness, ZarReportCompleteness.incomplete);
    });
  });

  group('C3 return reaches the reports', () {
    test('return after collection keeps refund, cash, and cutoffs distinct', () async {
      final repo = boot(cashboxes: const [cashA]);
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final soldOn = DateTime.utc(2026, 6, 1, 12);
      final beforeCollection = DateTime.utc(2026, 6, 5, 12);
      final collectedOn = DateTime.utc(2026, 6, 10, 12);
      final beforeReturn = DateTime.utc(2026, 6, 12, 12);
      final returnedOn = DateTime.utc(2026, 6, 15, 12);

      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(50000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: soldOn.subtract(const Duration(hours: 1)),
        idempotencyKey: 'c4r-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-r',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: soldOn,
          tradeId: 't-r',
          idempotencyKey: 'c4r-sale',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-r' && o.assetIdentity.key == gold.key,
      );
      final delivered = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: sold.obligationId,
        quantity: '10',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: soldOn.add(const Duration(hours: 1)),
        idempotencyKey: 'c4r-dlv',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-r' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );

      final early = ZarAccountingReports(repo.memoryStore);
      final earlyPl = early.profitAndLoss(asOf: beforeCollection);
      expect(earlyPl.revenue, BigInt.from(100000000));
      expect(earlyPl.returns, BigInt.zero);
      expect(earlyPl.cogs, BigInt.from(50000000));
      expect(early.cashOnHandToman(asOf: beforeCollection), BigInt.zero);
      expect(
        early.subsidiaryLedger(asOf: beforeCollection).subsidiaryArToman,
        BigInt.from(100000000),
      );

      expect(
        cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-r',
          cashboxId: cashA,
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: collectedOn,
          obligationId: ar.obligationId,
          idempotencyKey: 'c4r-col',
        ).allowed,
        isTrue,
      );
      final mid = ZarAccountingReports(repo.memoryStore);
      expect(mid.cashOnHandToman(asOf: beforeReturn), BigInt.from(100000000));
      expect(
        mid.subsidiaryLedger(asOf: beforeReturn).subsidiaryArToman,
        BigInt.zero,
      );
      expect(mid.profitAndLoss(asOf: beforeReturn).returns, BigInt.zero);

      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered.value!.event.eventId,
        personId: 'cust-r',
        quantity: '4',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: returnedOn,
        reason: 'برگشت بعد از وصول',
        idempotencyKey: 'c4r-ret',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);

      final reports = ZarAccountingReports(repo.memoryStore);
      final pl = reports.profitAndLoss();
      expect(pl.revenue, BigInt.from(100000000));
      expect(pl.returns, BigInt.from(40000000));
      expect(pl.netSales, BigInt.from(60000000));
      expect(pl.cogs, BigInt.from(30000000));
      expect(pl.grossProfit, BigInt.from(30000000));
      expect(pl.netProfit, BigInt.from(30000000));
      expect(reports.cashOnHandToman(), BigInt.from(100000000));
      expect(
        reports.subsidiaryLedger().subsidiaryArToman,
        BigInt.zero,
      );
      expect(
        reports.subsidiaryLedger().subsidiaryApToman,
        BigInt.from(40000000),
      );
      final bs = reports.balanceSheet();
      expect(bs.totalAssets, BigInt.from(120000000));
      expect(bs.totalLiabilities, BigInt.from(40000000));
      expect(bs.totalEquity, BigInt.from(80000000));
      expect(bs.difference, BigInt.zero);
      expect(
        storeLayer(repo, gold.key).remainingQuantity,
        '4',
      );
      expect(storeLayer(repo, gold.key).carryingCostToman, BigInt.from(20000000));

      final retJournal = reports.generalJournal().lines.where(
        (l) => l.eventId == returned.value!.event.eventId,
      );
      expect(retJournal, isNotEmpty);
      expect(retJournal.every((l) => l.actorId == actor), isTrue);
      expect(retJournal.any((l) => l.personId == 'cust-r'), isTrue);

      final flow = reports.cashFlow(
        period: ZarReportPeriod.custom(
          fromInclusive: collectedOn.subtract(const Duration(hours: 1)),
          toInclusive: returnedOn,
          label: 'collect-return',
        ),
      );
      expect(flow.operating, BigInt.from(100000000));
      expect(flow.netMovement, BigInt.from(100000000));
      expect(flow.openingCash + flow.netMovement, flow.closingCash);
      expect(reports.controlReconciliation().subledgersReconciled, isTrue);

      final tb = reports.trialBalanceSixColumn(
        period: ZarReportPeriod.custom(
          fromInclusive: soldOn.subtract(const Duration(days: 1)),
          toInclusive: returnedOn,
          label: 'all',
        ),
      );
      final returnsRow = tb.rows.singleWhere((r) => r.code == '4190');
      expect(returnsRow.closingDebit, BigInt.from(40000000));
      expect(returnsRow.unusualBalance, isFalse);
      expect(tb.totalClosingDebit, tb.totalClosingCredit);

      final backup = repo.db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
      );
      restored.bootstrap(
        cashboxIds: const [cashA],
        actorId: actor,
        authorizeActorToPost: true,
      );
      expect(
        ZarAccountingReports(restored.memoryStore).profitAndLoss().netProfit,
        BigInt.from(30000000),
      );
    });
  });

  group('decisive report boundaries', () {
    test('confirmed and operational packs differ when a post is provisional', () {
      final repo = boot(outbox: true, cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4-prov-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '100000000', 'cashboxId': cashA},
        ),
      );
      w.postExpense(
        cashboxId: cashA,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: opsStart,
        idempotencyKey: 'c4-prov-exp',
      );
      repo.memoryStore.eventSyncStatus[repo.memoryStore.events.values
          .firstWhere((e) => e.economicType == ZarSettlementEconomicType.expense)
          .eventId] = ZarAccountingLedgerStore.syncProvisional;
      final confirmed = ZarAccountingReports(repo.memoryStore);
      final operational = ZarAccountingReports(
        repo.memoryStore,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(confirmed.profitAndLoss().operatingExpenses, BigInt.zero);
      expect(
        operational.profitAndLoss().operatingExpenses,
        BigInt.from(20000000),
      );
      expect(
        operational.profitAndLoss().completeness,
        ZarReportCompleteness.incomplete,
      );
    });

    test('settlement after cutoff leaves both receivables open historically', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '20',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4-two-open',
      );
      for (final id in ['a', 'b']) {
        final sell = w.postTradeAgreement(
          personId: 'cust-$id',
          side: 'sell',
          asset: gold,
          quantity: '5',
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: opsStart,
          tradeId: 't-$id',
          idempotencyKey: 'c4-two-$id',
        );
        w.postDelivery(
          obligationId: sell.obligationsCreated
              .firstWhere((o) => o.assetIdentity.key == gold.key)
              .obligationId,
          quantity: '5',
          cashboxId: cashA,
          actorId: actor,
          effectiveAt: opsStart.add(const Duration(minutes: 1)),
          idempotencyKey: 'c4-two-dlv-$id',
        );
      }
      final firstAr = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-a' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      w.postCollection(
        personId: 'cust-a',
        cashboxId: cashA,
        amountToman: BigInt.from(10000000),
        actorId: actor,
        effectiveAt: opsStart.add(const Duration(days: 3)),
        idempotencyKey: 'c4-two-col',
        obligationId: firstAr.obligationId,
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      final cutoff = opsStart.add(const Duration(days: 1));
      expect(
        reports.subsidiaryLedger(asOf: cutoff).subsidiaryArToman,
        BigInt.from(20000000),
      );
      expect(
        reports.subsidiaryLedger().subsidiaryArToman,
        BigInt.from(10000000),
      );
    });

    test('contaminated or missing carrying is unavailable, not zero cost', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(10000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4-cost-open',
      );
      final eventId = repo.memoryStore.events.values
          .firstWhere(
            (e) => e.economicType == ZarSettlementEconomicType.openingInventory,
          )
          .eventId;
      repo.memoryStore.eventSyncStatus[eventId] =
          ZarAccountingLedgerStore.syncRejected;
      final row = ZarAccountingReports(repo.memoryStore)
          .inventoryValuation()
          .rows
          .singleWhere((r) => r.asset.key == gold.key);
      expect(row.carryingAvailable, isFalse);
      expect(row.marketValueToman, isNull);
      expect(
        ZarAccountingReports(repo.memoryStore).inventoryValuation().completeness,
        ZarReportCompleteness.incomplete,
      );
    });

    test('two gold assets do not borrow one pooled historical carrying figure', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        carryingCostToman: BigInt.from(10000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4-g750',
      );
      w.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '999'),
        quantity: '10',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt.add(const Duration(minutes: 1)),
        idempotencyKey: 'c4-g999',
      );
      final hist = ZarAccountingReports(repo.memoryStore).inventoryValuation(
        asOf: openAt.add(const Duration(hours: 1)),
      );
      expect(hist.completeness, ZarReportCompleteness.incomplete);
      expect(
        hist.rows.every((r) => r.carryingAvailable == false),
        isTrue,
      );
      expect(hist.rows.every((r) => r.weightedAverageUnitCost == null), isTrue);
      final current = ZarAccountingReports(repo.memoryStore).inventoryValuation();
      expect(
        current.rows
            .singleWhere((r) => r.asset.key == 'gold:750')
            .carryingCostToman,
        BigInt.from(10000000),
      );
      expect(
        current.rows
            .singleWhere((r) => r.asset.key == 'gold:999')
            .carryingCostToman,
        BigInt.from(20000000),
      );
    });

    test('missing, invalid, and future quotes leave book equity unchanged', () {
      final repo = boot(cashboxes: const [cashA]);
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        carryingCostToman: BigInt.from(10000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4-q-open',
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      final before = reports.bookEquity().bookEquityToman;
      final journals = repo.memoryStore.journals.length;
      final asOf = openAt.add(const Duration(days: 1));
      final missing = reports.marketNetWorth(asOf: asOf, quotes: const []);
      expect(missing.status, ZarMarketValuationStatus.unavailable);
      expect(missing.marketNetWorthToman, BigInt.zero);
      final future = reports.marketNetWorth(
        asOf: asOf,
        quotes: [
          ZarMarketRateQuote(
            quoteId: 'future',
            workspaceId: ws,
            assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
            unitPriceToman: BigInt.from(1000),
            quotedAt: asOf.add(const Duration(days: 1)),
            sourceKind: ZarMarketRateSourceKind.external,
            fineness: '750',
          ),
        ],
      );
      expect(future.status, ZarMarketValuationStatus.unavailable);
      final mithqal = reports.marketNetWorth(
        asOf: asOf,
        quotes: [
          ZarMarketRateQuote(
            quoteId: 'bad-unit',
            workspaceId: ws,
            assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
            unitPriceToman: BigInt.from(1000),
            quotedAt: asOf.subtract(const Duration(hours: 1)),
            sourceKind: ZarMarketRateSourceKind.manual,
            fineness: '750',
            unitLabel: 'mithqal',
          ),
        ],
      );
      expect(mithqal.status, ZarMarketValuationStatus.unavailable);
      expect(reports.bookEquity().bookEquityToman, before);
      expect(repo.memoryStore.journals.length, journals);
    });

    test('drawings beyond opening capital leave equity negative and the sheet balanced', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4-neg-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '10000000', 'cashboxId': cashA},
        ),
      );
      w.postDeposit(
        personId: 'cust-d',
        cashboxId: cashA,
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: opsStart,
        idempotencyKey: 'c4-neg-dep',
      );
      w.postWithdrawal(
        cashboxId: cashA,
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: opsStart.add(const Duration(hours: 1)),
        idempotencyKey: 'c4-neg-draw',
      );
      final bs = ZarAccountingReports(repo.memoryStore).balanceSheet();
      expect(bs.totalEquity < BigInt.zero, isTrue);
      expect(bs.totalEquity, BigInt.from(-30000000));
      expect(bs.totalAssets, BigInt.from(20000000));
      expect(bs.totalLiabilities, BigInt.from(50000000));
      expect(bs.difference, BigInt.zero);
    });

    test('a sale return is not a second equity plug', () async {
      final repo = boot(cashboxes: const [cashA]);
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(50000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4-plug-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-p',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: opsStart,
          tradeId: 't-plug',
          idempotencyKey: 'c4-plug-sale',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-plug' && o.assetIdentity.key == gold.key,
      );
      final delivered = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: sold.obligationId,
        quantity: '10',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: opsStart.add(const Duration(minutes: 1)),
        idempotencyKey: 'c4-plug-dlv',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered.value!.event.eventId,
        personId: 'cust-p',
        quantity: '4',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: opsStart.add(const Duration(hours: 2)),
        reason: 'برگشت جزئی',
        idempotencyKey: 'c4-plug-ret',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);
      final reports = ZarAccountingReports(repo.memoryStore);
      final re = repo.memoryStore.findRole(ZarAccountSystemRole.retainedEarnings);
      expect(
        repo.memoryStore.accountBalanceToman(re!.accountId),
        BigInt.zero,
      );
      expect(reports.profitAndLoss().returns, BigInt.from(40000000));
      expect(reports.balanceSheet().difference, BigInt.zero);
      expect(
        reports.balanceSheet().totalEquity,
        reports.ownerCapitalStatement().closingRegisteredCapitalToman +
            reports.profitAndLoss().netProfit,
      );
    });

    test('manual-journal reversal stays in its own reporting period', () {
      final repo = boot(cashboxes: const [cashA]);
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final posted = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 6, 1, 12),
        reason: 'هزینه مستقل',
        idempotencyKey: 'c4-mj',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '20000000',
          },
          {'accountId': 'acct-4900', 'creditToman': '20000000'},
        ],
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final original = posted.value!.journals.single;
      final reversed = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: original,
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 7, 1, 12),
        idempotencyKey: 'c4-mj-rev',
        reason: 'ابطال دوره بعد',
      );
      expect(reversed.allowed, isTrue, reason: reversed.denialFa);
      final reports = ZarAccountingReports(repo.memoryStore);
      final june = ZarReportPeriod.custom(
        fromInclusive: DateTime.utc(2026, 6, 1),
        toInclusive: DateTime.utc(2026, 6, 30),
        label: 'june',
      );
      final july = ZarReportPeriod.custom(
        fromInclusive: DateTime.utc(2026, 7, 1),
        toInclusive: DateTime.utc(2026, 7, 31),
        label: 'july',
      );
      expect(
        reports.profitAndLoss(period: june).operatingExpenses,
        BigInt.from(20000000),
      );
      expect(
        reports.profitAndLoss(period: june).revenue,
        BigInt.from(20000000),
      );
      expect(
        reports.profitAndLoss(period: july).operatingExpenses,
        BigInt.from(-20000000),
      );
      expect(reports.profitAndLoss().netProfit, BigInt.zero);
      expect(
        reports.generalJournal().lines.any(
          (l) => l.reversesJournalId == original.journalId,
        ),
        isTrue,
      );
    });

    test('internal transfer does not change entity cash', () {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4-xfer-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '100000000', 'cashboxId': cashA},
        ),
      );
      w.postTransfer(
        fromCashboxId: cashA,
        toCashboxId: cashB,
        actorId: actor,
        effectiveAt: opsStart,
        amountToman: BigInt.from(40000000),
        idempotencyKey: 'c4-xfer-only',
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      final cf = reports.cashFlow(
        period: ZarReportPeriod.custom(
          fromInclusive: opsStart,
          toInclusive: opsStart.add(const Duration(hours: 1)),
          label: 'xfer',
        ),
      );
      expect(cf.netMovement, BigInt.zero);
      expect(cf.transferEliminated, BigInt.from(40000000));
      expect(cf.openingCash, BigInt.from(100000000));
      expect(cf.closingCash, BigInt.from(100000000));
      expect(
        reports.controlReconciliation().pairs.singleWhere((p) => p.name == 'cash').matched,
        isTrue,
      );
    });

    test('custody is off the balance sheet and has no owned cost', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final agreed = w.postTradeAgreement(
        personId: 'sup-c',
        side: 'buy',
        asset: gold,
        quantity: '8',
        amountToman: BigInt.from(8000000),
        actorId: actor,
        effectiveAt: opsStart,
        tradeId: 't-custody',
        idempotencyKey: 'c4-cus-ag',
      );
      w.postDelivery(
        obligationId: agreed.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == gold.key)
            .obligationId,
        quantity: '8',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: opsStart.add(const Duration(minutes: 1)),
        idempotencyKey: 'c4-cus-dlv',
        transferControl: false,
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      final row = reports.inventoryValuation().rows.singleWhere(
        (r) => r.asset.key == gold.key,
      );
      expect(ZarExactDecimal.parse(row.ownedQuantity).unscaled, BigInt.zero);
      expect(ZarExactDecimal.parse(row.custodyQuantity).unscaled, BigInt.from(8));
      expect(row.carryingAvailable, isFalse);
      expect(
        reports.balanceSheet().offSheet.any((i) => i.kind == 'custodyPhysical'),
        isTrue,
      );
      expect(
        reports.balanceSheet().assets.where(
          (a) => a.accountId ==
              repo.memoryStore
                  .requireRole(ZarAccountSystemRole.inventoryGold)
                  .accountId,
        ),
        isEmpty,
      );
      expect(reports.balanceSheet().difference, BigInt.zero);
    });

    test('sensitive profit stays withheld and mode or profile does not change it', () {
      final repo = boot();
      p5Activity(ZarCanonicalLiveWriter(repo));
      final reports = ZarAccountingReports(repo.memoryStore);
      final profit = reports.profitAndLoss().netProfit;
      expect(profit, BigInt.from(50000000));
      final queries = ZarFinancialQueries();
      final owner = queries.getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cashA,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(owner.value!.periodProfitToman, profit);
      final restricted = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canViewSensitiveFinancial: false,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewProfessionalReports: false,
      );
      final hidden = queries.getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: restricted,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cashA,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(hidden.value!.periodProfitToman, isNull);
      expect(hidden.value!.bookEquityToman, isNull);
      final goldProfile = ZarBusinessProfile.meltedGoldSimple(workspaceId: ws);
      final fxProfile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      for (final profile in [goldProfile, fxProfile]) {
        for (final mode in ZarAccountingUiMode.values) {
          final gate = ZarFinancialPermissionGate.requireAccess(
            permissions: ownerPerms(),
            workspaceId: ws,
            actorId: actor,
            uiMode: mode,
            profile: profile,
          );
          expect(gate.allowed, isTrue);
        }
      }
      expect(reports.profitAndLoss().netProfit, profit);
      expect(
        ZarAccountingReports(repo.memoryStore).bookEquity().bookEquityToman,
        BigInt.from(2040000000),
      );
    });

    test('a disabled account keeps its historical ledger lines', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4-dis-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '30000000', 'cashboxId': cashA},
        ),
      );
      w.postExpense(
        cashboxId: cashA,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: opsStart,
        idempotencyKey: 'c4-dis-exp',
      );
      final expense = repo.memoryStore.requireRole(
        ZarAccountSystemRole.expenseOperating,
      );
      repo.memoryStore.accounts[expense.accountId] = ZarAccount(
        accountId: expense.accountId,
        workspaceId: expense.workspaceId,
        code: expense.code,
        name: expense.name,
        accountType: expense.accountType,
        normalBalance: expense.normalBalance,
        parentAccountId: expense.parentAccountId,
        controlAccount: expense.controlAccount,
        systemRole: expense.systemRole,
        postingAllowed: expense.postingAllowed,
        active: false,
      );
      final row = ZarAccountingReports(repo.memoryStore)
          .generalLedger()
          .accounts
          .singleWhere((a) => a.accountId == expense.accountId);
      expect(row.lines, isNotEmpty);
      expect(row.closingBalanceToman, BigInt.from(5000000));
    });
  });

  group('C4 bounded reporting integrity gate', () {
    test('equal inventory quantity with a smaller layer fails by 100M', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-inv',
      );
      // In-memory layer edit. This is not a corrupted-database recovery.
      storeLayer(repo, gold.key).carryingCostToman = BigInt.from(900000000);
      final recon = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      final row = recon.inventory.singleWhere((r) => r.assetKey == gold.key);
      expect(row.quantityMatched, isTrue);
      expect(ZarExactDecimal.parse(row.ownedQuantity).toString(), '100');
      final pair = recon.pairs.singleWhere(
        (p) => p.name.startsWith('inventory:'),
      );
      expect(pair.generalLedgerToman, BigInt.from(1000000000));
      expect(pair.subledgerToman, BigInt.from(900000000));
      expect(pair.differenceToman, BigInt.from(100000000));
      expect(pair.matched, isFalse);
      expect(recon.trialBalanceBalanced, isTrue);
      expect(recon.subledgersReconciled, isFalse);
      expect(recon.completeness, ZarReportCompleteness.incomplete);
    });

    test('opposite cashbox gaps do not cancel into a matched total', () {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4g-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '200000000', 'cashboxId': cashA},
        ),
      );
      w.postTransfer(
        fromCashboxId: cashA,
        toCashboxId: cashB,
        actorId: actor,
        effectiveAt: opsStart,
        amountToman: BigInt.from(100000000),
        idempotencyKey: 'c4g-xfer',
      );
      final eventId = repo.memoryStore.events.values.first.eventId;
      // In-memory movements. Not a recovery workflow.
      repo.memoryStore.movements['inj-a'] = ZarPhysicalAssetMovement(
        movementId: 'inj-a',
        workspaceId: ws,
        eventId: eventId,
        cashboxId: cashA,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        quantityDelta: '100000000',
        ownership: ZarOwnershipKind.owned,
        effectiveAt: openAt,
      );
      repo.memoryStore.movements['inj-b'] = ZarPhysicalAssetMovement(
        movementId: 'inj-b',
        workspaceId: ws,
        eventId: eventId,
        cashboxId: cashB,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        quantityDelta: '-100000000',
        ownership: ZarOwnershipKind.owned,
        effectiveAt: openAt,
      );
      final recon = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      final total = recon.pairs.singleWhere((p) => p.name == 'cash');
      final boxA = recon.pairs.singleWhere((p) => p.name == 'cash:$cashA');
      final boxB = recon.pairs.singleWhere((p) => p.name == 'cash:$cashB');
      expect(total.differenceToman, BigInt.zero);
      expect(total.matched, isFalse);
      expect(boxA.matched, isFalse);
      expect(boxB.matched, isFalse);
      expect(boxA.differenceToman! + boxB.differenceToman!, BigInt.zero);
      expect(recon.subledgersReconciled, isFalse);
    });

    test('historical inventory cutoff does not use a later layer', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-h-open',
      );
      final later = openAt.add(const Duration(days: 2));
      final mid = openAt.add(const Duration(days: 1));
      final buy = w.postTradeAgreement(
        personId: 'sup-h',
        side: 'buy',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(200000000),
        actorId: actor,
        effectiveAt: later,
        tradeId: 't-h',
        idempotencyKey: 'c4g-h-buy',
      );
      w.postDelivery(
        obligationId: buy.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == gold.key)
            .obligationId,
        quantity: '10',
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: later,
        settleAmountToman: BigInt.from(200000000),
        idempotencyKey: 'c4g-h-dlv',
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      final before = reports.inventoryValuation(asOf: mid);
      final beforeRow = before.rows.single;
      expect(beforeRow.carryingAvailable, isTrue);
      expect(beforeRow.carryingCostToman, BigInt.from(1000000000));
      expect(ZarExactDecimal.parse(beforeRow.ownedQuantity).toString(), '100');
      final beforeRecon = reports.controlReconciliation(asOf: mid);
      final beforeInv = beforeRecon.pairs.singleWhere(
        (p) => p.name.startsWith('inventory:'),
      );
      expect(beforeInv.available, isFalse);
      expect(beforeInv.subledgerToman, isNull);
      expect(beforeRecon.completeness, ZarReportCompleteness.incomplete);

      final after = reports.inventoryValuation(
        asOf: later.add(const Duration(hours: 1)),
      );
      final afterRow = after.rows.single;
      expect(afterRow.carryingCostToman, BigInt.from(1200000000));
      expect(ZarExactDecimal.parse(afterRow.ownedQuantity).toString(), '110');
      final afterInv = reports
          .controlReconciliation(asOf: later.add(const Duration(hours: 1)))
          .pairs
          .singleWhere((p) => p.name.startsWith('inventory:'));
      expect(afterInv.matched, isTrue);
      expect(afterInv.generalLedgerToman, BigInt.from(1200000000));
      expect(afterInv.subledgerToman, BigInt.from(1200000000));
    });

    test('gold and silver share one inventory account without borrowing', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
      );
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final silver = ZarAssetIdentity.silver();
      w.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(10000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-gold',
      );
      w.postOpeningInventory(
        asset: silver,
        quantity: '10',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-silver',
      );
      // Reconstruct the accepted historical C4 fixture: both identities posted
      // to 1400 before dedicated 1410 mapping. Journals stay immutable after
      // this historical seed; new silver posts remain on 1410.
      final goldId = repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryGold)
          .accountId;
      final silverId = repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventorySilver)
          .accountId;
      db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET account_id = ? WHERE account_id = ?',
        [goldId, silverId],
      );
      repo.rehydrateFromSqlite();
      final reports = ZarAccountingReports(repo.memoryStore);
      final hist = reports.inventoryValuation(
        asOf: openAt.add(const Duration(hours: 1)),
      );
      expect(hist.completeness, ZarReportCompleteness.incomplete);
      expect(hist.rows.every((r) => !r.carryingAvailable), isTrue);
      expect(hist.rows.every((r) => r.weightedAverageUnitCost == null), isTrue);
      final current = reports.inventoryValuation();
      expect(
        current.rows.singleWhere((r) => r.asset.key == gold.key).carryingCostToman,
        BigInt.from(10000000),
      );
      expect(
        current.rows
            .singleWhere((r) => r.asset.key == silver.key)
            .carryingCostToman,
        BigInt.from(20000000),
      );
      final pairs = reports
          .controlReconciliation()
          .pairs
          .where((p) => p.name.startsWith('inventory:'))
          .toList();
      expect(pairs, hasLength(1));
      expect(pairs.single.generalLedgerToman, BigInt.from(30000000));
      expect(pairs.single.subledgerToman, BigInt.from(30000000));
      expect(pairs.single.matched, isTrue);
    });

    test('confirmed and operational capital stay on the requested scope', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4g-cap-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '1000000000', 'cashboxId': cashA},
        ),
      );
      final added = w.postContribution(
        cashboxId: cashA,
        amountToman: BigInt.from(200000000),
        actorId: actor,
        effectiveAt: opsStart,
        idempotencyKey: 'c4g-cap-add',
      );
      repo.memoryStore.eventSyncStatus[added.event.eventId] =
          ZarAccountingLedgerStore.syncProvisional;
      const queries = ZarFinancialQueries();
      final confirmed = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.confirmed,
        uiMode: ZarAccountingUiMode.simple,
        profile: ZarBusinessProfile.meltedGoldSimple(workspaceId: ws),
      );
      final professional = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.confirmed,
        uiMode: ZarAccountingUiMode.professional,
        profile: ZarBusinessProfile.currencyUsdSimple(workspaceId: ws),
      );
      final operational = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.operational,
        uiMode: ZarAccountingUiMode.simple,
        profile: ZarBusinessProfile.meltedGoldSimple(workspaceId: ws),
      );
      expect(confirmed.value, isNotNull);
      expect(professional.value, isNotNull);
      expect(operational.value, isNotNull);
      expect(
        confirmed.value!.ownerCapital.closingRegisteredCapitalToman,
        BigInt.from(1000000000),
      );
      expect(
        confirmed.value!.bookEquity.bookEquityToman,
        BigInt.from(1000000000),
      );
      expect(
        professional.value!.ownerCapital.closingRegisteredCapitalToman,
        confirmed.value!.ownerCapital.closingRegisteredCapitalToman,
      );
      expect(
        professional.value!.bookEquity.bookEquityToman,
        confirmed.value!.bookEquity.bookEquityToman,
      );
      expect(
        professional.value!.profitAndLoss.netProfit,
        confirmed.value!.profitAndLoss.netProfit,
      );
      expect(
        operational.value!.ownerCapital.closingRegisteredCapitalToman,
        BigInt.from(1200000000),
      );
      expect(
        operational.value!.bookEquity.bookEquityToman,
        BigInt.from(1200000000),
      );
      expect(
        operational.value!.ownerCapital.completeness,
        ZarReportCompleteness.incomplete,
      );
      expect(operational.value!.definitive, isFalse);
      expect(operational.value!.profitAndLossCsv, contains('operational'));
      expect(operational.value!.profitAndLossCsv, contains('TOMAN'));
      expect(operational.value!.profitAndLossCsv, contains('incomplete'));
      expect(operational.value!.profitAndLossCsv, contains('خیر'));
      final inventory = ZarAccountingReports(
        repo.memoryStore,
        scope: ZarAccountingEffectScope.operational,
      ).inventoryValuation();
      expect(inventory.completeness, ZarReportCompleteness.incomplete);
    });

    test('person gaps that cancel in total still fail reconciliation', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '20',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-p-inv',
      );
      for (final person in ['p1', 'p2']) {
        final sell = w.postTradeAgreement(
          personId: person,
          side: 'sell',
          asset: gold,
          quantity: '5',
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: opsStart,
          tradeId: 't-$person',
          idempotencyKey: 'c4g-p-$person',
        );
        w.postDelivery(
          obligationId: sell.obligationsCreated
              .firstWhere((o) => o.assetIdentity.key == gold.key)
              .obligationId,
          quantity: '5',
          cashboxId: cashA,
          actorId: actor,
          effectiveAt: opsStart,
          idempotencyKey: 'c4g-p-$person-dlv',
        );
      }
      final arAccount = repo.memoryStore.requireRole(
        ZarAccountSystemRole.arControl,
      );
      var moved = false;
      for (final journal in repo.memoryStore.journals.values) {
        final index = journal.lines.indexWhere(
          (line) =>
              line.accountId == arAccount.accountId &&
              line.personId == 'p1' &&
              line.debitToman > BigInt.zero,
        );
        if (index < 0) continue;
        final line = journal.lines[index];
        // In-memory person stamp. Not a recovery workflow.
        journal.lines[index] = ZarJournalLine(
          lineId: line.lineId,
          accountId: line.accountId,
          debitToman: line.debitToman,
          creditToman: line.creditToman,
          personId: 'p2',
          cashboxId: line.cashboxId,
          memo: line.memo,
        );
        moved = true;
      }
      expect(moved, isTrue);
      final recon = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      final control = recon.pairs.singleWhere((p) => p.name == 'recognized_ar');
      expect(control.matched, isTrue);
      expect(control.differenceToman, BigInt.zero);
      final person1 = recon.pairs.singleWhere(
        (p) => p.name == 'person:recognized_ar:p1',
      );
      final person2 = recon.pairs.singleWhere(
        (p) => p.name == 'person:recognized_ar:p2',
      );
      expect(person1.matched, isFalse);
      expect(person2.matched, isFalse);
      expect(person1.differenceToman! + person2.differenceToman!, BigInt.zero);
      expect(recon.subledgersReconciled, isFalse);
    });

    testWidgets('incomplete reconciliation reaches the hub and the csv', (
      tester,
    ) async {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4g-csv-inv',
      );
      storeLayer(repo, gold.key).carryingCostToman = BigInt.from(900000000);
      const queries = ZarFinancialQueries();
      final snap = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
      );
      expect(snap.value!.definitive, isFalse);
      expect(snap.value!.profitAndLossCsv, contains('confirmed'));
      expect(snap.value!.profitAndLossCsv, contains('TOMAN'));
      expect(snap.value!.profitAndLossCsv, contains('incomplete'));
      expect(snap.value!.profitAndLossCsv, contains('خیر'));
      expect(snap.value!.profitAndLossCsv, contains('سود خالص,0'));
      final hiddenPerms = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      );
      final hidden = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: hiddenPerms,
        workspaceId: ws,
        actorId: actor,
      );
      expect(hidden.isUnavailable, isTrue);
      expect(hidden.value, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: FinancialReportsHubScreen(
            store: repo.memoryStore,
            uiMode: ZarAccountingUiMode.professional,
            permissions: ownerPerms(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('report-definitive')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('report-definitive'))).data,
        'ناقص',
      );
      expect(find.textContaining('ناقص'), findsWidgets);

      await tester.pumpWidget(
        MaterialApp(
          home: FinancialReportsHubScreen(
            store: repo.memoryStore,
            uiMode: ZarAccountingUiMode.simple,
            permissions: hiddenPerms,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('دسترسی به گزارش‌های مالی برای این کاربر مجاز نیست.'),
        findsOneWidget,
      );
    });
  });

  group('C4 residual valuation and snapshot', () {
    ZarMarketRateQuote quoteFor(ZarAssetIdentity asset, DateTime at) {
      return ZarMarketRateQuote(
        quoteId: 'q-${asset.key}',
        workspaceId: ws,
        assetIdentity: asset,
        unitPriceToman: BigInt.from(12000000),
        quotedAt: at,
        sourceKind: ZarMarketRateSourceKind.manual,
        fineness: '750',
        unitLabel: 'g',
        sourceLabel: 'residual',
      );
    }

    test('all quotes valid with unavailable carrying do not publish 2.2B', () {
      final repo = boot(cashboxes: const [cashA]);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4r-carry-open',
      );
      // In-memory removal of the layer. The journal and movement stay.
      // This is not a corrupted-database recovery workflow.
      repo.memoryStore.costLayers.removeWhere(
        (_, layer) => layer.assetIdentityKey == gold.key,
      );
      final reports = ZarAccountingReports(repo.memoryStore);
      expect(reports.bookEquity().bookEquityToman, BigInt.from(1000000000));
      final market = reports.marketNetWorth(
        quotes: [quoteFor(gold, openAt)],
      );
      expect(market.carryingAttributed, isFalse);
      expect(market.missingAssetKeys, isEmpty);
      expect(market.inventoryMarketToman, BigInt.from(1200000000));
      expect(market.quotedAssets.single.marketValueToman, BigInt.from(1200000000));
      expect(market.status, isNot(ZarMarketValuationStatus.complete));
      expect(market.completeness, ZarReportCompleteness.incomplete);
      expect(market.marketNetWorthToman, isNot(BigInt.from(2200000000)));
      expect(market.marketNetWorthToman, BigInt.zero);
      expect(market.unrealizedGapToman, BigInt.zero);
      final goldEq = reports.goldEquivalentCapital(
        book: reports.bookEquity(),
        market: market,
        registered: reports.ownerCapitalStatement(),
        referenceRateTomanPerGram: BigInt.from(12000000),
      );
      expect(goldEq.marketAvailable, isFalse);
      expect(goldEq.sourceTomanMarket, isNull);
      expect(goldEq.marketNetWorthGrams, 'unavailable');
      expect(goldEq.completeness, ZarReportCompleteness.incomplete);
      expect(goldEq.sourceTomanBook, BigInt.from(1000000000));
      expect(
        goldEq.display(
          unit: ZarGoldEquivalentDisplayUnit.toman,
          toman: goldEq.sourceTomanBook,
        ),
        '1000000000',
      );
    });

    test('equal quantity with a GL carrying mismatch withholds the adjustment', () {
      final repo = boot(cashboxes: const [cashA]);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4r-gap-open',
      );
      // In-memory layer edit. Not a recovery workflow.
      storeLayer(repo, gold.key).carryingCostToman = BigInt.from(900000000);
      final reports = ZarAccountingReports(repo.memoryStore);
      final market = reports.marketNetWorth(
        quotes: [quoteFor(gold, openAt)],
      );
      expect(market.carryingAttributed, isTrue);
      expect(market.inventoryCarryingToman, BigInt.from(900000000));
      expect(market.inventoryMarketToman, BigInt.from(1200000000));
      expect(market.bookEquityToman, BigInt.from(1000000000));
      expect(market.status, isNot(ZarMarketValuationStatus.complete));
      expect(market.marketNetWorthToman, BigInt.zero);
      expect(market.unrealizedGapToman, BigInt.zero);
      expect(market.marketNetWorthToman, isNot(BigInt.from(1300000000)));
      expect(market.marketNetWorthToman, isNot(BigInt.from(2200000000)));
      final goldEq = reports.goldEquivalentCapital(
        book: reports.bookEquity(),
        market: market,
        registered: reports.ownerCapitalStatement(),
        referenceRateTomanPerGram: BigInt.from(12000000),
      );
      expect(goldEq.completeness, ZarReportCompleteness.incomplete);
      expect(goldEq.marketNetWorthGrams, 'unavailable');
    });

    test('operational figures can stay numeric without becoming definitive', () {
      final repo = boot(cashboxes: const [cashA]);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4r-ops-open',
      );
      final reports = ZarAccountingReports(
        repo.memoryStore,
        scope: ZarAccountingEffectScope.operational,
      );
      final market = reports.marketNetWorth(
        quotes: [quoteFor(gold, openAt)],
      );
      expect(market.status, ZarMarketValuationStatus.complete);
      expect(market.completeness, ZarReportCompleteness.incomplete);
      expect(market.inventoryCarryingToman, BigInt.from(1000000000));
      expect(market.inventoryMarketToman, BigInt.from(1200000000));
      expect(market.unrealizedGapToman, BigInt.from(200000000));
      expect(market.marketNetWorthToman, BigInt.from(1200000000));
      final goldEq = reports.goldEquivalentCapital(
        book: reports.bookEquity(),
        market: market,
        registered: reports.ownerCapitalStatement(),
        referenceRateTomanPerGram: BigInt.from(12000000),
      );
      expect(goldEq.marketAvailable, isTrue);
      expect(goldEq.sourceTomanMarket, BigInt.from(1200000000));
      expect(goldEq.marketNetWorthGrams.startsWith('100'), isTrue);
      expect(goldEq.completeness, ZarReportCompleteness.incomplete);
      expect(goldEq.sourceTomanBook, BigInt.from(1000000000));
    });

    test('nonzero inventory GL without layer evidence stays unreconciled', () {
      final repo = boot(cashboxes: const [cashA]);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4r-orphan-open',
      );
      final before = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      expect(
        before.pairs.where((p) => p.name.startsWith('inventory:')).single.matched,
        isTrue,
      );
      // In-memory removal of movement and layer evidence. The posted journal
      // remains. This is not a corrupted-database recovery workflow.
      repo.memoryStore.movements.clear();
      repo.memoryStore.costLayers.clear();
      final recon = ZarAccountingReports(repo.memoryStore).controlReconciliation();
      final pairs = recon.pairs.where((p) => p.name.startsWith('inventory:')).toList();
      expect(pairs, hasLength(1));
      expect(pairs.single.generalLedgerToman, BigInt.from(1000000000));
      expect(pairs.single.subledgerToman, isNull);
      expect(pairs.single.available, isFalse);
      expect(pairs.single.matched, isFalse);
      expect(recon.subledgersReconciled, isFalse);
    });

    test('a frozen snapshot ignores a later persisted post', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4r-snap-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '1000000000', 'cashboxId': cashA},
        ),
      );
      final asOf = openAt.add(const Duration(minutes: 30));
      final period = ZarReportPeriod.custom(
        fromInclusive: openAt.subtract(const Duration(hours: 1)),
        toInclusive: asOf,
        label: 'مقطع آزمون',
      );
      const queries = ZarFinancialQueries();
      final first = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        asOf: asOf,
        period: period,
      );
      final snap = first.value!;
      expect(snap.bookEquity.bookEquityToman, BigInt.from(1000000000));
      expect(snap.profitAndLoss.netProfit, BigInt.zero);
      expect(snap.asOf, asOf);
      expect(snap.period!.label, 'مقطع آزمون');
      expect(snap.profitAndLossCsv, contains('مقطع آزمون'));
      expect(snap.profitAndLossCsv, contains('TOMAN'));
      expect(snap.balanceSheetCsv, contains('confirmed'));
      expect(snap.balanceSheetCsv, contains('TOMAN'));
      expect(snap.cashFlow.closingCash, BigInt.from(1000000000));
      final frozenCsv = snap.profitAndLossCsv;
      final frozenEquity = snap.bookEquity.bookEquityToman;
      final frozenProfit = snap.profitAndLoss.netProfit;
      final frozenCash = snap.cashFlow.closingCash;
      w.postExpense(
        cashboxId: cashA,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: openAt.add(const Duration(hours: 2)),
        idempotencyKey: 'c4r-snap-exp',
      );
      expect(snap.bookEquity.bookEquityToman, frozenEquity);
      expect(snap.profitAndLoss.netProfit, frozenProfit);
      expect(snap.profitAndLossCsv, frozenCsv);
      expect(snap.cashFlow.closingCash, frozenCash);
      final laterAsOf = openAt.add(const Duration(hours: 3));
      final fresh = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        asOf: laterAsOf,
        period: ZarReportPeriod.custom(
          fromInclusive: openAt.subtract(const Duration(hours: 1)),
          toInclusive: laterAsOf,
          label: 'بعد از هزینه',
        ),
      );
      expect(fresh.value!.bookEquity.bookEquityToman, BigInt.from(980000000));
      expect(fresh.value!.profitAndLoss.netProfit, BigInt.from(-20000000));
      expect(fresh.value!.cashFlow.closingCash, BigInt.from(980000000));
      expect(fresh.value!.profitAndLossCsv, contains('بعد از هزینه'));
      expect(fresh.value!.profitAndLossCsv, isNot(frozenCsv));
    });

    testWidgets('incomplete snapshot blocks a definitive export', (tester) async {
      ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
      final repo = boot(cashboxes: const [cashA]);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cashA,
        actorId: actor,
        effectiveAt: openAt,
        idempotencyKey: 'c4r-ui-open',
      );
      storeLayer(repo, gold.key).carryingCostToman = BigInt.from(900000000);
      const queries = ZarFinancialQueries();
      final snap = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
      );
      expect(snap.value!.definitive, isFalse);
      expect(snap.value!.pdfExportAllowed, isFalse);
      expect(snap.value!.profitAndLossCsv, contains('incomplete'));
      expect(snap.value!.profitAndLossCsv, contains('خیر'));
      expect(snap.value!.balanceSheetCsv, contains('incomplete'));
      expect(snap.value!.balanceSheetCsv, contains('confirmed'));
      expect(snap.value!.balanceSheetCsv, contains('TOMAN'));
      expect(snap.value!.cashFlowCsv, contains('خیر'));
      final hiddenPerms = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      );
      final hidden = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: hiddenPerms,
        workspaceId: ws,
        actorId: actor,
      );
      expect(hidden.isUnavailable, isTrue);

      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: FinancialReportsHubScreen(
            store: repo.memoryStore,
            uiMode: ZarAccountingUiMode.professional,
            permissions: ownerPerms(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pdf = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'PDF سود و زیان'),
      );
      expect(pdf.onPressed, isNull);
      await tester.scrollUntilVisible(
        find.text('سود و زیان'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('سود و زیان'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ناقص'), findsWidgets);
      expect(find.text('سود خالص'), findsOneWidget);
    });
  });

  group('C4 temporal consistency gate', () {
    test('conflicting asOf and period end are rejected', () {
      final repo = boot(cashboxes: const [cashA]);
      final w = ZarCanonicalLiveWriter(repo);
      final june1 = DateTime.utc(2026, 6, 1, 8);
      final june5 = DateTime.utc(2026, 6, 5, 12);
      final june10 = DateTime.utc(2026, 6, 10, 12);
      final june30 = DateTime.utc(2026, 6, 30, 23, 59, 59);
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4t-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: june1,
          payload: {'amountToman': '1000000000', 'cashboxId': cashA},
        ),
      );
      w.postExpense(
        cashboxId: cashA,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: june10,
        idempotencyKey: 'c4t-exp',
      );
      const queries = ZarFinancialQueries();
      final conflict = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        asOf: june5,
        period: ZarReportPeriod.custom(
          fromInclusive: june1.subtract(const Duration(hours: 1)),
          toInclusive: june30,
          label: 'خرداد ناسازگار',
        ),
      );
      expect(conflict.isUnavailable, isTrue);
      expect(conflict.value, isNull);
      expect(conflict.reasonFa, contains('سازگار'));

      final cutoffOnly = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        asOf: june5,
      );
      expect(cutoffOnly.value, isNotNull);
      final cut = cutoffOnly.value!;
      expect(cut.asOf, june5.toUtc());
      expect(cut.cashFlowPeriod.toInclusive.toUtc(), june5.toUtc());
      expect(cut.cashOnHandToman, BigInt.from(1000000000));
      expect(cut.cashFlow.closingCash, BigInt.from(1000000000));
      expect(cut.cashOnHandToman, cut.cashFlow.closingCash);
      expect(cut.bookEquity.bookEquityToman, BigInt.from(1000000000));
      expect(cut.profitAndLoss.netProfit, BigInt.zero);
      expect(cut.profitAndLossCsv, contains(june5.toUtc().toIso8601String()));
      expect(cut.profitAndLossCsv, contains('تا مقطع'));
      expect(cut.cashFlowCsv, contains(june5.toUtc().toIso8601String()));
      expect(cut.balanceSheetCsv, contains(june5.toUtc().toIso8601String()));

      final periodOnly = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        period: ZarReportPeriod.custom(
          fromInclusive: june1.subtract(const Duration(hours: 1)),
          toInclusive: june30,
          label: 'خرداد کامل',
        ),
      );
      expect(periodOnly.value, isNotNull);
      final full = periodOnly.value!;
      expect(full.asOf, june30.toUtc());
      expect(full.cashFlowPeriod.toInclusive.toUtc(), june30.toUtc());
      expect(full.cashOnHandToman, BigInt.from(980000000));
      expect(full.cashFlow.closingCash, BigInt.from(980000000));
      expect(full.cashOnHandToman, full.cashFlow.closingCash);
      expect(full.profitAndLoss.netProfit, BigInt.from(-20000000));
      expect(full.profitAndLossCsv, contains('خرداد کامل'));
      expect(full.profitAndLossCsv, contains(june30.toUtc().toIso8601String()));
      expect(full.balanceSheetCsv, contains('خرداد کامل'));
      expect(full.cashFlowCsv, contains('خرداد کامل'));
    });

    test('incomplete cash flow cannot label CSV definitive', () {
      final repo = boot(cashboxes: const [cashA]);
      ZarCanonicalLiveWriter(repo).repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c4t-ops-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '1000000000', 'cashboxId': cashA},
        ),
      );
      const queries = ZarFinancialQueries();
      final operational = queries.authoritativeReport(
        store: repo.memoryStore,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.operational,
        asOf: openAt.add(const Duration(hours: 1)),
      );
      expect(operational.value, isNotNull);
      final snap = operational.value!;
      expect(snap.cashFlow.completeness, ZarReportCompleteness.incomplete);
      expect(snap.definitive, isFalse);
      expect(snap.profitAndLossCsv, contains('خیر'));
      expect(snap.cashFlowCsv, contains('خیر'));
      expect(snap.balanceSheetCsv, contains('خیر'));
      expect(snap.profitAndLossCsv, isNot(contains('قطعی,بله')));
      expect(snap.cashFlowCsv, isNot(contains('قطعی,بله')));
    });
  });
}

ZarCostBasisLayer storeLayer(
  ZarPersistentAccountingRepository repo,
  String key,
) {
  return repo.memoryStore.costLayers.values.singleWhere(
    (l) => l.assetIdentityKey == key,
  );
}

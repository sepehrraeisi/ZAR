import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p5-edge';
  const actor = 'u1';
  const cash = 'cash-main';
  const cashB = 'cash-b';
  final day = DateTime.utc(2026, 9, 1, 12);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot({List<String> boxes = const [cash]}) {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: boxes, actorId: actor);
    return repo;
  }

  void seedCash(ZarCanonicalLiveWriter w, BigInt amount) {
    w.repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'seed-$amount',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day,
        payload: {'amountToman': amount.toString(), 'cashboxId': cash},
      ),
    );
  }

  test('advance without delivery does not recognize revenue', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    seedCash(w, BigInt.from(500000000));
    w.postTradeAgreement(
      personId: 'c1',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't-adv',
      idempotencyKey: 'adv-trade',
    );
    w.postCustomerAdvance(
      personId: 'c1',
      cashboxId: cash,
      amountToman: BigInt.from(40000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'adv-cash',
    );
    final pl = ZarAccountingReports(repo.memoryStore).profitAndLoss();
    expect(pl.revenue, BigInt.zero);
    expect(pl.netProfit, BigInt.zero);
  });

  test('deposit refund restores liability without P&L', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    seedCash(w, BigInt.from(100000000));
    w.postDeposit(
      personId: 'c2',
      cashboxId: cash,
      amountToman: BigInt.from(25000000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'dep1',
    );
    w.postDepositRefund(
      personId: 'c2',
      cashboxId: cash,
      amountToman: BigInt.from(25000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'dep-ref',
    );
    final dep = repo.requireRole(ZarAccountSystemRole.customerDeposits);
    expect(repo.memoryStore.accountBalanceToman(dep.accountId), BigInt.zero);
    final pl = ZarAccountingReports(repo.memoryStore).profitAndLoss();
    expect(pl.revenue, BigInt.zero);
    expect(pl.operatingExpenses, BigInt.zero);
  });

  test('multi-cashbox transfer nets zero in entity cash flow', () {
    final repo = boot(boxes: const [cash, cashB]);
    final w = ZarCanonicalLiveWriter(repo);
    seedCash(w, BigInt.from(200000000));
    final ops = day.add(const Duration(hours: 2));
    w.postTransfer(
      fromCashboxId: cash,
      toCashboxId: cashB,
      amountToman: BigInt.from(75000000),
      actorId: actor,
      effectiveAt: ops,
      idempotencyKey: 'xfer-edge',
    );
    final cf = ZarAccountingReports(repo.memoryStore).cashFlow(
      period: ZarReportPeriod.custom(
        fromInclusive: ops.subtract(const Duration(minutes: 1)),
        toInclusive: ops.add(const Duration(hours: 1)),
      ),
    );
    expect(cf.operating, BigInt.zero);
    expect(cf.financing, BigInt.zero);
    expect(cf.netMovement, BigInt.zero);
    expect(cf.transferEliminated, BigInt.from(75000000));
  });

  test('missing market rate marks market net worth incomplete', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    w.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      carryingCostToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'oinv',
    );
    final m = ZarAccountingReports(repo.memoryStore).marketNetWorth(quotes: []);
    expect(m.completeness, ZarReportCompleteness.incomplete);
  });

  test('Simple and Professional report objects share same store totals', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    seedCash(w, BigInt.from(1000000));
    w.postExpense(
      cashboxId: cash,
      amountToman: BigInt.from(250000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'e1',
    );
    final reports = ZarAccountingReports(repo.memoryStore);
    final simple = reports.basicIncomeStatement();
    final pro = reports.profitAndLoss();
    expect(simple.netIncome, pro.netProfit);
    expect(simple.revenue, pro.netSales);
  });

  test('trade agreement alone stays off P&L (executory)', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    seedCash(w, BigInt.from(1000000000));
    final trade = w.postTradeAgreement(
      personId: 's1',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '5',
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'exec',
      idempotencyKey: 'exec-trade',
    );
    expect(trade.journals, isEmpty);
    final pl = ZarAccountingReports(repo.memoryStore).profitAndLoss();
    expect(pl.revenue, BigInt.zero);
    expect(pl.cogs, BigInt.zero);
    final bs = ZarAccountingReports(repo.memoryStore).balanceSheet();
    expect(
      bs.offSheet.any((o) => o.kind == 'executoryTrade'),
      isTrue,
    );
  });
}

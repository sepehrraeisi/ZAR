import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p5-cap';
  const actor = 'user-1';
  const cash = 'cash-main';
  final day = DateTime.utc(2026, 8, 1, 12);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  BigInt bal(ZarPersistentAccountingRepository repo, String accountId) =>
      repo.memoryStore.accountBalanceToman(accountId);

  test('P5 contribution credits capital; withdrawal hits drawings not expense', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);

    w.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'p5-cont',
    );
    final capital = repo.requireRole(ZarAccountSystemRole.capital).accountId;
    final drawings = repo.requireRole(ZarAccountSystemRole.drawings).accountId;
    final expense =
        repo.requireRole(ZarAccountSystemRole.expenseOperating).accountId;

    expect(bal(repo, capital), BigInt.from(5000000));
    expect(
      repo.db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cash,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '5000000',
    );
    expect(bal(repo, drawings), BigInt.zero);
    expect(bal(repo, expense), BigInt.zero);

    w.postWithdrawal(
      cashboxId: cash,
      amountToman: BigInt.from(1500000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'p5-draw',
    );

    expect(bal(repo, capital), BigInt.from(5000000));
    expect(bal(repo, drawings), BigInt.from(1500000));
    expect(bal(repo, expense), BigInt.zero);
    expect(
      repo.db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cash,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '3500000',
    );

    final income = ZarAccountingReports(repo.memoryStore).basicIncomeStatement();
    expect(income.expenses, BigInt.zero);
    expect(income.revenue, BigInt.zero);
  });

  test('P5 FX sale delivery credits acct-4400 not gold sales 4100', () {
    final repo = boot();
    final w = ZarCanonicalLiveWriter(repo);
    final usd = ZarAssetIdentity.currency('USD');

    w.postOpeningInventory(
      asset: usd,
      quantity: '100',
      carryingCostToman: BigInt.from(60000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'p5-usd-open',
    );

    final trade = w.postTradeAgreement(
      personId: 'p-fx',
      side: 'sell',
      asset: usd,
      quantity: '40',
      amountToman: BigInt.from(28000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't-fx',
      idempotencyKey: 'p5-fx-trade',
    );
    final usdObl = trade.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == 'currency:USD',
    );

    w.postDelivery(
      obligationId: usdObl.obligationId,
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'p5-fx-dlv',
    );

    expect(bal(repo, 'acct-4400'), BigInt.from(28000000));
    expect(bal(repo, 'acct-4100'), BigInt.zero);
    // Role revenueSales still points at 4100; FX must not inflate that role alone.
    expect(
      bal(repo, repo.requireRole(ZarAccountSystemRole.revenueSales).accountId),
      BigInt.zero,
    );
  });
}

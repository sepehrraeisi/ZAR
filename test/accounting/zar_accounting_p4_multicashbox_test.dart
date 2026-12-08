import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_asset_identity.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.foundationEnabled = true;
    ZarAccountingFeatureFlags.legacyFinancialWritersActive = false;
  });

  tearDown(() {
    ZarAccountingFeatureFlags.foundationEnabled = false;
    ZarAccountingFeatureFlags.legacyFinancialWritersActive = true;
  });

  test('P4 multi-cashbox gold+cash transfer; wrong-box sale blocked', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(
        cashboxIds: const ['tehran', 'shahrekord'],
        actorId: 'actor-1',
      );
    final w = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final at = DateTime.utc(2026, 5, 1);

    w.postOpeningInventory(
      asset: gold,
      quantity: '100',
      carryingCostToman: BigInt.parse('1000000000'),
      cashboxId: 'tehran',
      actorId: 'actor-1',
      effectiveAt: at,
      idempotencyKey: 'open-teh-gold',
    );
    // Seed toman via opening capital style: use transfer-compatible cash by
    // posting opening inventory is gold-only; seed cash with expense reverse —
    // use contribution via opening on TOMAN inventory path is wrong.
    // Direct: post opening inventory for TOMAN is odd. Use store movement via
    // transfer after seeding with a buy... Simpler: use expense-inverse by
    // posting opening capital through command if available.
    // Seed cash as physical TOMAN opening via custom postOpeningInventory of currency:
    w.postOpeningInventory(
      asset: ZarAssetIdentity.currency('TOMAN'),
      quantity: '500000000',
      carryingCostToman: BigInt.parse('500000000'),
      cashboxId: 'tehran',
      actorId: 'actor-1',
      effectiveAt: at,
      idempotencyKey: 'open-teh-cash',
    );
    w.postOpeningInventory(
      asset: gold,
      quantity: '20',
      carryingCostToman: BigInt.parse('200000000'),
      cashboxId: 'shahrekord',
      actorId: 'actor-1',
      effectiveAt: at,
      idempotencyKey: 'open-sk-gold',
    );
    w.postOpeningInventory(
      asset: ZarAssetIdentity.currency('TOMAN'),
      quantity: '100000000',
      carryingCostToman: BigInt.parse('100000000'),
      cashboxId: 'shahrekord',
      actorId: 'actor-1',
      effectiveAt: at,
      idempotencyKey: 'open-sk-cash',
    );

    w.postTransfer(
      fromCashboxId: 'tehran',
      toCashboxId: 'shahrekord',
      actorId: 'actor-1',
      effectiveAt: at,
      asset: gold,
      quantity: '30',
      idempotencyKey: 'xfer-gold-30',
    );
    w.postTransfer(
      fromCashboxId: 'shahrekord',
      toCashboxId: 'tehran',
      actorId: 'actor-1',
      effectiveAt: at,
      amountToman: BigInt.parse('50000000'),
      // Synthetic correlation id (not a credential).
      idempotencyKey: 'xfer-cash-fifty-million',
    );

    final store = repo.memoryStore;
    expect(
      store.cashboxQuantity(cashboxId: 'tehran', identity: gold),
      '70',
    );
    expect(
      store.cashboxQuantity(
        cashboxId: 'tehran',
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '550000000',
    );
    expect(
      store.cashboxQuantity(cashboxId: 'shahrekord', identity: gold),
      '50',
    );
    expect(
      store.cashboxQuantity(
        cashboxId: 'shahrekord',
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '50000000',
    );

    // Global carrying unchanged.
    final layer = store.costLayerForAsset(gold.key)!;
    expect(layer.carryingCostToman, BigInt.parse('1200000000'));
    expect(layer.remainingQuantity, '120');

    // Wrong cashbox sale: shahrekord has 50g; try sell 60 from tehran after
    // leaving only 70 — sell 80 from shahrekord should fail.
    final sell = w.postTradeAgreement(
      personId: 'p1',
      side: 'sell',
      asset: gold,
      quantity: '80',
      amountToman: BigInt.parse('900000000'),
      actorId: 'actor-1',
      effectiveAt: at,
      tradeId: 'sell-wrong',
      dealId: 'sell-wrong',
      idempotencyKey: 'sell-wrong-trade',
    );
    final obl = sell.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    expect(
      () => w.postDelivery(
        obligationId: obl.obligationId,
        quantity: '80',
        cashboxId: 'shahrekord',
        actorId: 'actor-1',
        effectiveAt: at,
        transferControl: true,
        idempotencyKey: 'sell-wrong-dlv',
      ),
      throwsA(isA<FormatException>()),
    );

    db.close();
  });
}

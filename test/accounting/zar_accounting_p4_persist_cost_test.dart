import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_asset_identity.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_app/domain/accounting/zar_cost_basis.dart';
import 'package:flutter_app/domain/accounting/zar_quick_add_canonical_bridge.dart';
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

  test('P4 residual proportional consideration sums to contract total', () {
    final a = zarProportionalConsideration(
      totalQuantity: '3',
      portionQuantity: '1',
      totalConsiderationToman: BigInt.from(100),
      alreadyAllocated: BigInt.zero,
      remainingQuantityAfterPortion: '2',
    );
    final b = zarProportionalConsideration(
      totalQuantity: '3',
      portionQuantity: '1',
      totalConsiderationToman: BigInt.from(100),
      alreadyAllocated: a,
      remainingQuantityAfterPortion: '1',
    );
    final c = zarProportionalConsideration(
      totalQuantity: '3',
      portionQuantity: '1',
      totalConsiderationToman: BigInt.from(100),
      alreadyAllocated: a + b,
      remainingQuantityAfterPortion: '0',
    );
    expect(a + b + c, BigInt.from(100));
    expect(c, BigInt.from(34));
  });

  test('P4 allocateCogs fractional 0.345g without scale error', () {
    final layer = ZarCostBasisLayer(
      layerId: 'cbl-1',
      workspaceId: 'ws',
      assetIdentityKey: 'gold:750',
      originalQuantity: '100',
      remainingQuantity: '100',
      carryingCostToman: BigInt.parse('1000000000'),
      method: 'mwa',
      policyVersion: '1',
      acquisitionEventId: 'e1',
      effectiveAt: DateTime.utc(2026, 1, 1),
    );
    final cogs = ZarMovingWeightedAverage.allocateCogs(
      layer: layer,
      soldQuantity: '0.345',
    );
    expect(cogs, BigInt.parse('3450000'));
    expect(layer.remainingQuantity, '99.655');
    expect(layer.carryingCostToman, BigInt.parse('996550000'));
  });

  test('P4 cost basis survives reopen hydrate from SQLite', () {
    final pathDb = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: pathDb,
      workspaceId: 'ws-p4',
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final writer = ZarCanonicalLiveWriter(repo);
    final at = DateTime.utc(2026, 3, 1);

    writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      carryingCostToman: BigInt.parse('1000000000'),
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: at,
      idempotencyKey: 'open-inv',
    );

    final layerBefore = repo.memoryStore.costLayerForAsset('gold:750')!;
    expect(layerBefore.carryingCostToman, BigInt.parse('1000000000'));
    expect(layerBefore.remainingQuantity, '100');

    final repo2 = ZarPersistentAccountingRepository(
      db: pathDb,
      workspaceId: 'ws-p4',
    );
    repo2.bootstrap(
      cashboxIds: const ['main'],
      actorId: 'actor-1',
      authorizeActorToPost: true,
    );
    final layerAfter = repo2.memoryStore.costLayerForAsset('gold:750');
    expect(layerAfter, isNotNull);
    expect(layerAfter!.remainingQuantity, '100');
    expect(layerAfter.carryingCostToman, BigInt.parse('1000000000'));

    final rows = pathDb.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_cost_basis WHERE workspace_id = ?',
      ['ws-p4'],
    );
    expect(rows, isNotEmpty);

    pathDb.close();
  });

  test('P4 WAC buy/restart/buy/restart/sell/restart numbers', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');

    writer.postOpeningInventory(
      asset: gold,
      quantity: '100',
      carryingCostToman: BigInt.parse('1000000000'),
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 1, 1),
      idempotencyKey: 'b1',
    );

    final repo2 = ZarPersistentAccountingRepository(db: db, workspaceId: 'ws-p4')
      ..bootstrap(
        cashboxIds: const ['main'],
        actorId: 'actor-1',
        authorizeActorToPost: true,
      );
    final w2 = ZarCanonicalLiveWriter(repo2);
    final trade = w2.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: gold,
      quantity: '50',
      amountToman: BigInt.parse('600000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 1, 2),
      tradeId: 't2',
      dealId: 't2',
      idempotencyKey: 't2-trade',
    );
    final assetObl = trade.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    w2.postDelivery(
      obligationId: assetObl.obligationId,
      quantity: '50',
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 1, 2),
      transferControl: true,
      idempotencyKey: 't2-dlv',
    );

    final layer2 = repo2.memoryStore.costLayerForAsset(gold.key)!;
    expect(layer2.remainingQuantity, '150');
    expect(layer2.carryingCostToman, BigInt.parse('1600000000'));

    final repo3 = ZarPersistentAccountingRepository(db: db, workspaceId: 'ws-p4')
      ..bootstrap(
        cashboxIds: const ['main'],
        actorId: 'actor-1',
        authorizeActorToPost: true,
      );
    final w3 = ZarCanonicalLiveWriter(repo3);
    final sell = w3.postTradeAgreement(
      personId: 'p2',
      side: 'sell',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.parse('390000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 1, 3),
      tradeId: 't3',
      dealId: 't3',
      idempotencyKey: 't3-trade',
    );
    final sellObl = sell.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    w3.postDelivery(
      obligationId: sellObl.obligationId,
      quantity: '30',
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 1, 3),
      transferControl: true,
      idempotencyKey: 't3-dlv',
    );

    final layer3 = repo3.memoryStore.costLayerForAsset(gold.key)!;
    expect(layer3.remainingQuantity, '120');
    expect(layer3.carryingCostToman, BigInt.parse('1280000000'));

    final cogsAcct = repo3.requireRole(ZarAccountSystemRole.cogs);
    final revAcct = repo3.requireRole(ZarAccountSystemRole.revenueSales);
    BigInt bal(String accountId, {bool credit = false}) {
      var d = BigInt.zero;
      var c = BigInt.zero;
      for (final j in repo3.memoryStore.journals.values) {
        for (final l in j.lines) {
          if (l.accountId == accountId) {
            d += l.debitToman;
            c += l.creditToman;
          }
        }
      }
      return credit ? c - d : d - c;
    }

    expect(bal(cogsAcct.accountId), BigInt.parse('320000000'));
    expect(bal(revAcct.accountId, credit: true), BigInt.parse('390000000'));
    expect(
      bal(revAcct.accountId, credit: true) - bal(cogsAcct.accountId),
      BigInt.parse('70000000'),
    );

    final repo4 = ZarPersistentAccountingRepository(db: db, workspaceId: 'ws-p4')
      ..bootstrap(
        cashboxIds: const ['main'],
        actorId: 'actor-1',
        authorizeActorToPost: true,
      );
    final layer4 = repo4.memoryStore.costLayerForAsset(gold.key)!;
    expect(layer4.remainingQuantity, '120');
    expect(layer4.carryingCostToman, BigInt.parse('1280000000'));

    final backup = db.exportBackup('ws-p4');
    final db2 = ZarAccountingSqlite.memory();
    ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: 'ws-p4',
    ).bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    db2.restoreBackup(backup, targetWorkspaceId: 'ws-p4');
    final repo5 = ZarPersistentAccountingRepository(db: db2, workspaceId: 'ws-p4')
      ..bootstrap(
        cashboxIds: const ['main'],
        actorId: 'actor-1',
        authorizeActorToPost: true,
      );
    final layer5 = repo5.memoryStore.costLayerForAsset(gold.key)!;
    expect(layer5.remainingQuantity, '120');
    expect(layer5.carryingCostToman, BigInt.parse('1280000000'));

    db.close();
    db2.close();
  });

  test('P4 bridge: full pay without delivery is prepay, not delivery', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final bridge = ZarQuickAddCanonicalBridge(ZarCanonicalLiveWriter(repo));

    final summary = bridge.postFromQuickAddDraft(
      opsDocumentId: 'deal-prepay',
      operation: 'خرید',
      assetLabel: 'طلا',
      personId: 'p1',
      amount: '100',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.parse('1000000000'),
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      deliveredQuantity: '',
      settledToman: BigInt.parse('1000000000'),
    );

    expect(
      summary.receipts.any(
        (r) =>
            r.event.economicType ==
            ZarSettlementEconomicType.supplierPrepayment,
      ),
      isTrue,
    );
    expect(
      summary.receipts.any(
        (r) => r.event.economicType == ZarSettlementEconomicType.delivery,
      ),
      isFalse,
    );
    expect(summary.persianLines.any((l) => l.contains('پیش‌پرداخت')), isTrue);
    expect(summary.persianLines.any((l) => l.contains('تحویل خرید')), isFalse);
    expect(repo.memoryStore.costLayerForAsset('gold:750'), isNull);

    db.close();
  });

  test('P4 purchase delivery with simultaneous settle posts cash', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final trade = writer.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: gold,
      quantity: '100',
      amountToman: BigInt.parse('1000000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      tradeId: 'buy1',
      dealId: 'buy1',
      idempotencyKey: 'buy1-trade',
    );
    final obl = trade.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    final dlv = writer.postDelivery(
      obligationId: obl.obligationId,
      quantity: '100',
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      transferControl: true,
      settleAmountToman: BigInt.parse('1000000000'),
      settleCashboxId: 'main',
      idempotencyKey: 'buy1-dlv',
    );

    expect(
      dlv.movements.any(
        (m) =>
            m.assetIdentity.key == 'currency:TOMAN' &&
            m.quantityDelta == '-1000000000',
      ),
      isTrue,
    );
    final openAp = repo.memoryStore.obligations.values.where(
      (o) =>
          o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
          o.isOpen,
    );
    expect(openAp, isEmpty);
    final layer = repo.memoryStore.costLayerForAsset(gold.key)!;
    expect(layer.remainingQuantity, '100');
    expect(layer.carryingCostToman, BigInt.parse('1000000000'));

    db.close();
  });

  test('P4 prepay then partial delivery — remaining payment 700M', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final trade = writer.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: gold,
      quantity: '100',
      amountToman: BigInt.parse('1000000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      tradeId: 'buy-adv',
      dealId: 'buy-adv',
      idempotencyKey: 'buy-adv-trade',
    );
    writer.postSupplierPrepayment(
      personId: 'p1',
      cashboxId: 'main',
      amountToman: BigInt.parse('300000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      tradeId: 'buy-adv',
      idempotencyKey: 'buy-adv-prepay',
    );
    final obl = trade.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    writer.postDelivery(
      obligationId: obl.obligationId,
      quantity: '40',
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 2),
      transferControl: true,
      idempotencyKey: 'buy-adv-dlv40',
    );

    final store = repo.memoryStore;
    final remainingPhysical = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-adv' &&
          o.assetIdentity.key == gold.key &&
          o.isOpen,
    );
    expect(remainingPhysical.single.remainingQuantity, '60');

    final ap = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-adv' &&
          o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
          o.isOpen,
    );
    expect(ap.single.remainingQuantity, '100000000');

    final execMoney = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-adv' &&
          o.economicKind == ZarObligationEconomicKind.executoryTrade &&
          o.assetIdentity.key == 'currency:TOMAN' &&
          o.isOpen,
    );
    expect(execMoney.single.remainingQuantity, '600000000');

    final advanceLeft = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-adv' &&
          o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
          o.isOpen,
    );
    expect(advanceLeft, isEmpty);

    final totalRemainingPayment =
        BigInt.parse(ap.single.remainingQuantity) +
            BigInt.parse(execMoney.single.remainingQuantity);
    expect(totalRemainingPayment, BigInt.parse('700000000'));

    final layer = store.costLayerForAsset(gold.key)!;
    expect(layer.remainingQuantity, '40');
    expect(layer.carryingCostToman, BigInt.parse('400000000'));

    db.close();
  });

  test('P4-Final partial delivery + full settle → AP=0 advance=600M', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-p4f',
    )..bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
    final writer = ZarCanonicalLiveWriter(repo);
    final gold = ZarAssetIdentity.gold(fineness: '750');
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: 'ws-p4f',
        idempotencyKey: 'open-cash',
        actorId: 'actor-1',
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: DateTime.utc(2026, 2, 1),
        payload: {
          'cashboxId': 'main',
          'amountToman': '2000000000',
        },
      ),
    );
    final trade = writer.postTradeAgreement(
      personId: 'p1',
      side: 'buy',
      asset: gold,
      quantity: '100',
      amountToman: BigInt.parse('1000000000'),
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 1),
      tradeId: 'buy-fullpay',
      dealId: 'buy-fullpay',
      idempotencyKey: 'buy-fullpay-trade',
    );
    final obl = trade.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == gold.key,
    );
    writer.postDelivery(
      obligationId: obl.obligationId,
      quantity: '40',
      cashboxId: 'main',
      actorId: 'actor-1',
      effectiveAt: DateTime.utc(2026, 2, 2),
      transferControl: true,
      settleAmountToman: BigInt.parse('1000000000'),
      idempotencyKey: 'buy-fullpay-dlv40',
    );
    final store = repo.memoryStore;
    expect(store.costLayerForAsset(gold.key)!.carryingCostToman,
        BigInt.parse('400000000'));
    final ap = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-fullpay' &&
          o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
          o.isOpen,
    );
    expect(ap, isEmpty);
    final adv = store.obligations.values.where(
      (o) =>
          o.linkedTradeId == 'buy-fullpay' &&
          o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
          o.isOpen,
    );
    expect(adv.single.remainingQuantity, '600000000');
    db.close();
  });

  test('P4-Final file-based reopen survives purchase then sale WAC', () async {
    final dir = await Directory.systemTemp.createTemp('zar-p4f-file-');
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final gold = ZarAssetIdentity.gold(fineness: '750');

    Future<ZarPersistentAccountingRepository> openRepo() async {
      final db = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-file',
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'actor-1');
      return repo;
    }

    {
      final repo = await openRepo();
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.parse('1000000000'),
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 1),
        idempotencyKey: 'file-open',
      );
      await repo.db.closeAsync();
    }
    {
      final repo = await openRepo();
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: gold,
        quantity: '50',
        carryingCostToman: BigInt.parse('600000000'),
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 2),
        idempotencyKey: 'file-acq2',
      );
      await repo.db.closeAsync();
    }
    {
      final repo = await openRepo();
      final w = ZarCanonicalLiveWriter(repo);
      final trade = w.postTradeAgreement(
        personId: 'p1',
        side: 'sell',
        asset: gold,
        quantity: '30',
        amountToman: BigInt.parse('390000000'),
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 3),
        tradeId: 'file-sell',
        dealId: 'file-sell',
        idempotencyKey: 'file-sell-trade',
      );
      final obl = trade.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == gold.key,
      );
      w.postDelivery(
        obligationId: obl.obligationId,
        quantity: '30',
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 3),
        transferControl: true,
        idempotencyKey: 'file-sell-dlv',
      );
      // Retry same keys — no duplicate effects.
      w.postDelivery(
        obligationId: obl.obligationId,
        quantity: '30',
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 3),
        transferControl: true,
        idempotencyKey: 'file-sell-dlv',
      );
      await repo.db.closeAsync();
    }
    {
      final repo = await openRepo();
      final layer = repo.memoryStore.costLayerForAsset(gold.key)!;
      expect(layer.remainingQuantity, '120');
      expect(layer.carryingCostToman, BigInt.parse('1280000000'));
      // Idempotent reopen retry of opening.
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.parse('1000000000'),
        cashboxId: 'main',
        actorId: 'actor-1',
        effectiveAt: DateTime.utc(2026, 3, 1),
        idempotencyKey: 'file-open',
      );
      expect(
        repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        BigInt.parse('1280000000'),
      );
      await repo.db.closeAsync();
    }
    await dir.delete(recursive: true);
  });
}

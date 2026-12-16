import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5.1 — Canonical manufactured reporting / GL reconciliation.
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 16, 15);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    required String n,
    String g = '5.000',
    String s = '1.000',
    String f = '750',
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: ws,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  ZarManufacturedPricingInput weightInput({
    required ZarAssetIdentity identity,
    required String n,
  }) =>
      ZarManufacturedPricingInput(
        identity: identity,
        netAlloyGrams: n,
        fineness: '750',
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(3000000),
        labourMode: ZarManufacturedLabourMode.weight,
        labourRateTomanPerGram: BigInt.from(200000),
        pricingPolicyVersion: 'pp-v1',
      );

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
      })> boot({BigInt? seedCash}) async {
    final dir = await Directory.systemTemp.createTemp('e2b5-r-');
    final path = '${dir.path}/acct.db';
    addTearDown(() async {
      try {
        await Directory(dir.path).delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash, 'other-box'], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    live.postContribution(
      cashboxId: cash,
      amountToman: seedCash ?? BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 3)),
      idempotencyKey: 'seed-cash',
    );
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100.000',
      carryingCostToman: BigInt.from(200000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-melted',
    );
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    return (db: db, repo: repo, live: live, owner: owner);
  }

  void sealAndSnap({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
  }) {
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
    final snap = zarBuildManufacturedPricingSnapshot(
      workspaceId: ws,
      snapshotId: snapshotId,
      sealedPiece: piece,
      policyInput: weightInput(identity: piece.identity, n: piece.netAlloyGrams),
      actorId: actor,
      capturedAt: day,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: snap,
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
  }

  void acquireOwned({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    required DateTime at,
  }) {
    final snap = db.loadAuthorizedManufacturedPricingSnapshot(
      boundWorkspaceId: ws,
      snapshotId: snapshotId,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    final cat = db.loadAuthorizedManufacturedCatalogRow(
      boundWorkspaceId: ws,
      identityKey: piece.identity.key,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    live.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'buy-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat.toMap(),
      pricingSnapshot: snap.toMap(),
    );
    final obl = live.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.receive &&
          o.isOpen,
    );
    live.postDelivery(
      obligationId: obl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-buy-$tradeId',
    );
    final ap = live.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == tradeId && o.isRecognizedPayable && o.isOpen,
    );
    live.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: BigInt.parse(ap.remainingQuantity),
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-$tradeId',
    );
  }

  void sellCollected({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt revenue,
    required DateTime at,
  }) {
    final snap = db
        .loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: ws,
          snapshotId: snapshotId,
          actorId: actor,
          trustedPermissions: owner,
        )!
        .toMap();
    final cat = db
        .loadAuthorizedManufacturedCatalogRow(
          boundWorkspaceId: ws,
          identityKey: piece.identity.key,
          actorId: actor,
          trustedPermissions: owner,
        )!
        .toMap();
    live.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: revenue,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'sell-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat,
      pricingSnapshot: snap,
    );
    final obl = live.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.deliver &&
          o.isOpen,
    );
    live.postDelivery(
      obligationId: obl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-sell-$tradeId',
    );
    final ar = live.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == tradeId && o.isOpen && o.isRecognizedReceivable,
    );
    live.postCollection(
      personId: customer,
      cashboxId: cash,
      amountToman: revenue,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 'col-$tradeId',
    );
  }

  void ackAll(ZarAccountingLedgerStore store) {
    for (final id in store.events.keys) {
      store.eventSyncStatus[id] = ZarAccountingLedgerStore.syncAcknowledged;
    }
  }

  Map<String, ZarManufacturedPieceRecord> catalogOf(
    ZarAccountingSqlite db,
    ZarUserPermissionSnapshot owner,
  ) =>
      db.loadAuthorizedManufacturedCatalog(
        boundWorkspaceId: ws,
        actorId: actor,
        trustedPermissions: owner,
      );

  group('B5.1 manufactured reporting', () {
    test('D-state GL inventory_gold = melted 200M + manufactured 32M', () async {
      final b = await boot(seedCash: BigInt.from(50000000));
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA', n: '4.000');
      final pB = sealedPiece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
      sealAndSnap(db: b.db, owner: b.owner, piece: pA, snapshotId: 'snap-A');
      sealAndSnap(db: b.db, owner: b.owner, piece: pB, snapshotId: 'snap-B');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'BUY-A',
        consideration: BigInt.from(12800000),
        at: day.subtract(const Duration(hours: 4)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        tradeId: 'BUY-B',
        consideration: BigInt.from(19200000),
        at: day.subtract(const Duration(hours: 3)),
      );
      ackAll(b.repo.memoryStore);
      final cat = catalogOf(b.db, b.owner);
      final reports = ZarAccountingReports(b.repo.memoryStore);
      final dash = reports.manufacturedDashboard(catalogByIdentityKey: cat);
      expect(dash.ownedPieceCount, 2);
      expect(dash.ownedCarryingCostToman, BigInt.from(32000000));
      expect(dash.carryingAvailable, isTrue);
      expect(dash.soldPieceCount, 0);
      expect(dash.recognizedRevenueToman, BigInt.zero);
      expect(dash.completeness, ZarReportCompleteness.complete);

      final inv = reports.manufacturedInventory(catalogByIdentityKey: cat);
      expect(inv.rows.length, 2);
      expect(inv.rows.every((r) => r.isOwned && r.catalogBound), isTrue);
      expect(
        inv.rows.map((r) => r.carryingCostToman).fold<BigInt>(BigInt.zero, (a, b) => a + b),
        BigInt.from(32000000),
      );

      final gl = reports.manufacturedGoldGlReconciliation();
      expect(gl.available, isTrue);
      expect(gl.matched, isTrue);
      expect(gl.meltedCarryingToman, BigInt.from(200000000));
      expect(gl.manufacturedCarryingToman, BigInt.from(32000000));
      expect(gl.inventoryGoldGlToman, BigInt.from(232000000));
      expect(gl.completeness, ZarReportCompleteness.complete);

      // Shared inventory valuation still includes both families.
      final val = reports.inventoryValuation();
      final melted = val.rows.where((r) => r.asset.isMeltedGold).single;
      expect(melted.carryingCostToman, BigInt.from(200000000));
      final mfgCarry = val.rows
          .where((r) => r.asset.isManufacturedGold)
          .map((r) => r.carryingCostToman)
          .fold<BigInt>(BigInt.zero, (a, b) => a + b);
      expect(mfgCarry, BigInt.from(32000000));
    });

    test('M dual sales — piece GP 2.2M/0.8M; GL melted 200M; owned mgold 0', () async {
      final b = await boot(seedCash: BigInt.from(50000000));
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA', n: '4.000');
      final pB = sealedPiece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
      sealAndSnap(db: b.db, owner: b.owner, piece: pA, snapshotId: 'snap-A');
      sealAndSnap(db: b.db, owner: b.owner, piece: pB, snapshotId: 'snap-B');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'BUY-A',
        consideration: BigInt.from(12800000),
        at: day.subtract(const Duration(hours: 4)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        tradeId: 'BUY-B',
        consideration: BigInt.from(19200000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: BigInt.from(15000000),
        at: day,
      );
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        tradeId: 'SELL-B',
        revenue: BigInt.from(20000000),
        at: day.add(const Duration(hours: 1)),
      );
      ackAll(b.repo.memoryStore);
      final cat = catalogOf(b.db, b.owner);
      final reports = ZarAccountingReports(b.repo.memoryStore);
      final dash = reports.manufacturedDashboard(catalogByIdentityKey: cat);
      expect(dash.ownedPieceCount, 0);
      expect(dash.ownedCarryingCostToman, BigInt.zero);
      expect(dash.soldPieceCount, 2);
      expect(dash.recognizedRevenueToman, BigInt.from(35000000));
      expect(dash.actualSidCogsToman, BigInt.from(32000000));
      expect(dash.grossProfitToman, BigInt.from(3000000));

      final profit = reports.manufacturedProfitability();
      expect(profit.rows.length, 2);
      final rowA = profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pA');
      final rowB = profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pB');
      expect(rowA.grossProfitToman, BigInt.from(2200000));
      expect(rowB.grossProfitToman, BigInt.from(800000));
      expect(rowA.saleEventIds, isNotEmpty);
      expect(profit.totalGrossProfitToman, BigInt.from(3000000));

      final inv = reports.manufacturedInventory(catalogByIdentityKey: cat);
      expect(inv.rows.where((r) => r.isOwned), isEmpty);

      final gl = reports.manufacturedGoldGlReconciliation();
      expect(gl.matched, isTrue);
      expect(gl.manufacturedCarryingToman, BigInt.zero);
      expect(gl.meltedCarryingToman, BigInt.from(200000000));
      expect(gl.inventoryGoldGlToman, BigInt.from(200000000));

      final pnl = reports.profitAndLoss();
      expect(pnl.revenue, BigInt.from(35000000));
      expect(pnl.cogs, BigInt.from(32000000));
      expect(pnl.grossProfit, BigInt.from(3000000));
    });

    test('incomplete when catalog binding missing for owned piece', () async {
      final b = await boot(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pMiss', n: '4.000');
      sealAndSnap(db: b.db, owner: b.owner, piece: pA, snapshotId: 'snap-miss');
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-miss',
        tradeId: 'BUY-miss',
        consideration: BigInt.from(12800000),
        at: day.subtract(const Duration(hours: 1)),
      );
      ackAll(b.repo.memoryStore);
      final reports = ZarAccountingReports(b.repo.memoryStore);
      final dash = reports.manufacturedDashboard(catalogByIdentityKey: const {});
      expect(dash.ownedPieceCount, 1);
      expect(dash.completeness, ZarReportCompleteness.incomplete);
      expect(dash.note, isNotNull);
    });
  });
}

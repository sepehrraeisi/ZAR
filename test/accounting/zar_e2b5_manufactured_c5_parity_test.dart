import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_queries.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5.4 — manufactured C5 addendum.
///
/// Expected toman amounts are design-contract literals (E2-B §8). They are not
/// computed by subtracting one engine total from another.
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 16, 16);

  // Design §8 literals.
  final pACost = BigInt.from(12800000);
  final pBCost = BigInt.from(19200000);
  final mfgCarry = BigInt.from(32000000);
  final meltedCarry = BigInt.from(200000000);
  final glAfterD = BigInt.from(232000000);
  final cashAfterD = BigInt.from(18000000);
  final glAfterM = BigInt.from(200000000);
  final cashAfterM = BigInt.from(53000000);
  final revM = BigInt.from(35000000);
  final cogsM = BigInt.from(32000000);
  final gpM = BigInt.from(3000000);
  final gpA = BigInt.from(2200000);
  final gpB = BigInt.from(800000);
  final revA = BigInt.from(15000000);
  final revB = BigInt.from(20000000);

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
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: '750',
    );
    return ZarManufacturedPieceRecord(
      workspaceId: ws,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: '750',
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  ZarManufacturedPricingInput weightInput({
    required ZarAssetIdentity identity,
    required String n,
  }) {
    return ZarManufacturedPricingInput(
      identity: identity,
      netAlloyGrams: n,
      fineness: '750',
      referenceFineness: '750',
      referenceRateTomanPerGram: BigInt.from(3000000),
      labourMode: ZarManufacturedLabourMode.weight,
      labourRateTomanPerGram: BigInt.from(200000),
      pricingPolicyVersion: 'pp-v1',
    );
  }

  int pendingOutbox(ZarAccountingSqlite db) {
    return db.rawDatabase.select(
      "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
    ).first['c'] as int;
  }

  int lifecycleEventCount(ZarAccountingLedgerStore store) {
    const kinds = {
      ZarSettlementEconomicType.tradeAgreement,
      ZarSettlementEconomicType.supplierPrepayment,
      ZarSettlementEconomicType.delivery,
      ZarSettlementEconomicType.payablePayment,
    };
    return store.events.values.where((e) => kinds.contains(e.economicType)).length;
  }

  String tomanQty(ZarAccountingLedgerStore store) {
    return ZarExactDecimal.parse(
      store.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
    ).toString();
  }

  BigInt roleBalance(ZarAccountingLedgerStore store, String role) {
    return store.accountBalanceToman(store.requireRole(role).accountId);
  }

  void expectToman(String actual, String literal) {
    expect(
      ZarExactDecimal.parse(actual).toString(),
      ZarExactDecimal.parse(literal).toString(),
    );
  }

  String durableCanonical(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    Object? outbox;
    if (ops is Map) outbox = ops['syncOutbox'];
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'costBasis': full['costBasis'],
      'syncOutbox': outbox,
    });
  }

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
        int seedEvents,
      })> boot({BigInt? seedCash, bool file = false}) async {
    final ZarAccountingSqlite db;
    if (file) {
      final dir = await Directory.systemTemp.createTemp('e2b5-c5-');
      addTearDown(() async {
        try {
          await Directory(dir.path).delete(recursive: true);
        } catch (_) {}
      });
      db = await ZarAccountingSqlite.openUnifiedFile('${dir.path}/acct.db');
    } else {
      db = await ZarAccountingSqlite.openUnifiedMemory();
    }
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
      carryingCostToman: meltedCarry,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-melted',
    );
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    return (
      db: db,
      repo: repo,
      live: live,
      owner: owner,
      seedEvents: repo.memoryStore.events.length,
    );
  }

  void seal({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    ZarManufacturedPricingInput? input,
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
      policyInput: input ??
          weightInput(identity: piece.identity, n: piece.netAlloyGrams),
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

  void postBuy({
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
      idempotencyKey: 'agr-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat.toMap(),
      pricingSnapshot: snap.toMap(),
    );
  }

  ZarTradeObligation assetObl(ZarAccountingLedgerStore store, String tradeId) {
    return store.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.receive &&
          o.economicKind == ZarObligationEconomicKind.executoryTrade,
    );
  }

  ZarTradeObligation openAp(ZarAccountingLedgerStore store, String tradeId) {
    return store.obligations.values.firstWhere(
      (o) => o.linkedTradeId == tradeId && o.isRecognizedPayable && o.isOpen,
    );
  }

  /// Agreement, complete receipt, then payment of the recognized AP.
  void acquirePaid({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    required DateTime at,
  }) {
    postBuy(
      live: live,
      db: db,
      owner: owner,
      piece: piece,
      snapshotId: snapshotId,
      tradeId: tradeId,
      consideration: consideration,
      at: at,
    );
    final store = live.repo.memoryStore;
    live.postDelivery(
      obligationId: assetObl(store, tradeId).obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-$tradeId',
    );
    final ap = openAp(store, tradeId);
    live.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-$tradeId',
    );
  }

  /// Fixture A–D: two agreements, 5M prepay on L1, both receipts, two AP payments.
  void postFixtureAD({
    required ZarAccountingSqlite db,
    required ZarCanonicalLiveWriter live,
    required ZarUserPermissionSnapshot owner,
  }) {
    final pieceA = sealedPiece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
    final pieceB = sealedPiece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
    seal(db: db, owner: owner, piece: pieceA, snapshotId: 'snap-A');
    seal(db: db, owner: owner, piece: pieceB, snapshotId: 'snap-B');
    final store = live.repo.memoryStore;
    postBuy(
      live: live,
      db: db,
      owner: owner,
      piece: pieceA,
      snapshotId: 'snap-A',
      tradeId: 'L1',
      consideration: pACost,
      at: day,
    );
    postBuy(
      live: live,
      db: db,
      owner: owner,
      piece: pieceB,
      snapshotId: 'snap-B',
      tradeId: 'L2',
      consideration: pBCost,
      at: day.add(const Duration(minutes: 1)),
    );
    live.postSupplierPrepayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'L1',
      idempotencyKey: 'prepay-L1',
    );
    live.postDelivery(
      obligationId: assetObl(store, 'L1').obligationId,
      quantity: '4.000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      idempotencyKey: 'dlv-L1',
    );
    live.postDelivery(
      obligationId: assetObl(store, 'L2').obligationId,
      quantity: '6.000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'dlv-L2',
    );
    final apA = openAp(store, 'L1');
    final apB = openAp(store, 'L2');
    live.runAtomic((postOne) {
      postOne(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'pay-apA',
          actorId: actor,
          economicType: ZarSettlementEconomicType.payablePayment,
          effectiveAt: day.add(const Duration(minutes: 5)),
          payload: {
            'personId': supplier,
            'cashboxId': cash,
            'amountToman': '7800000',
            'obligationId': apA.obligationId,
          },
        ),
      );
      postOne(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'pay-apB',
          actorId: actor,
          economicType: ZarSettlementEconomicType.payablePayment,
          effectiveAt: day.add(const Duration(minutes: 6)),
          payload: {
            'personId': supplier,
            'cashboxId': cash,
            'amountToman': '19200000',
            'obligationId': apB.obligationId,
          },
        ),
      );
    });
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
      idempotencyKey: 'dlv-$tradeId',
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
  ) {
    return db.loadAuthorizedManufacturedCatalog(
      boundWorkspaceId: ws,
      actorId: actor,
      trustedPermissions: owner,
    );
  }

  void persistAck(ZarAccountingSqlite db, ZarAccountingLedgerStore store) {
    for (final id in store.events.keys.toList()) {
      db.markEventSyncStatus(id, ZarAccountingLedgerStore.syncAcknowledged);
    }
  }

  group('B5.4 manufactured C5 parity', () {
    test('A–D purchase lifecycle final literals', () async {
      expect(
        ZarAccountingFeatureFlags.manufacturedFinancialPostingEnabled,
        isFalse,
      );
      final b = await boot();
      addTearDown(b.db.closeAsync);
      postFixtureAD(db: b.db, live: b.live, owner: b.owner);
      final store = b.repo.memoryStore;

      expect(lifecycleEventCount(store), 7);
      expect(store.events.length, b.seedEvents + 7);
      expect(pendingOutbox(b.db), 7);
      expect(
        BigInt.parse(ZarExactDecimal.parse(tomanQty(store)).toString()),
        cashAfterD,
      );
      expect(roleBalance(store, ZarAccountSystemRole.apControl), BigInt.zero);
      expect(roleBalance(store, ZarAccountSystemRole.arControl), BigInt.zero);
      expect(
        roleBalance(store, ZarAccountSystemRole.supplierAdvances),
        BigInt.zero,
      );
      expect(roleBalance(store, ZarAccountSystemRole.revenueSales), BigInt.zero);
      expect(roleBalance(store, ZarAccountSystemRole.cogs), BigInt.zero);
      expect(
        store.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
        pACost,
      );
      expect(
        store.costLayerForAsset('mgold:piece:pB')!.carryingCostToman,
        pBCost,
      );
      expect(
        store.costLayerForAsset('mgold:piece:pA')!.method,
        'specific_identification',
      );
      expect(
        store.costLayerForAsset('mgold:piece:pB')!.method,
        'specific_identification',
      );
      expect(store.costLayerForAsset('gold:750')!.carryingCostToman, meltedCarry);
      expect(
        roleBalance(store, ZarAccountSystemRole.inventoryGold),
        glAfterD,
      );

      ackAll(store);
      final cat = catalogOf(b.db, b.owner);
      final dash = ZarManufacturedReports.dashboard(
        store: store,
        catalogByIdentityKey: cat,
      );
      expect(dash.completeness, ZarReportCompleteness.complete);
      expect(dash.ownedPieceCount, 2);
      expect(dash.ownedCarryingCostToman, mfgCarry);
      expect(dash.recognizedRevenueToman, BigInt.zero);
      expect(dash.actualSidCogsToman, BigInt.zero);
      expect(dash.grossProfitToman, BigInt.zero);
      expect(dash.recognizedPayableToman, BigInt.zero);
      final gl = ZarManufacturedReports.goldInventoryGlReconciliation(
        store: store,
      );
      expect(gl.completeness, ZarReportCompleteness.complete);
      expect(gl.matched, isTrue);
      expect(gl.meltedCarryingToman, meltedCarry);
      expect(gl.manufacturedCarryingToman, mfgCarry);
      expect(gl.inventoryGoldGlToman, glAfterD);
      expect(gl.differenceToman, BigInt.zero);
    });

    test('M after D — dual sale literals and piece GP', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      postFixtureAD(db: b.db, live: b.live, owner: b.owner);
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final beforeSales = b.repo.memoryStore.events.length;
      final pieceA = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: 'mgold:piece:pA',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      final pieceB = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: 'mgold:piece:pB',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: revA,
        at: day.add(const Duration(hours: 2)),
      );
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceB,
        snapshotId: 'snap-B',
        tradeId: 'SELL-B',
        revenue: revB,
        at: day.add(const Duration(hours: 3)),
      );
      final store = b.repo.memoryStore;
      expect(store.events.length - beforeSales, 6);
      expect(pendingOutbox(b.db), 6);
      expect(
        BigInt.parse(ZarExactDecimal.parse(tomanQty(store)).toString()),
        cashAfterM,
      );
      expect(store.costLayerForAsset('mgold:piece:pA'), isNull);
      expect(store.costLayerForAsset('mgold:piece:pB'), isNull);
      expect(store.costLayerForAsset('gold:750')!.carryingCostToman, meltedCarry);

      ackAll(store);
      final cat = catalogOf(b.db, b.owner);
      final profit = ZarManufacturedReports.pieceProfitability(store: store);
      expect(profit.completeness, ZarReportCompleteness.complete);
      final rowA = profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pA');
      final rowB = profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pB');
      expect(rowA.recognizedRevenueToman, revA);
      expect(rowA.historicalSidCogsToman, pACost);
      expect(rowA.grossProfitToman, gpA);
      expect(rowB.recognizedRevenueToman, revB);
      expect(rowB.historicalSidCogsToman, pBCost);
      expect(rowB.grossProfitToman, gpB);
      expect(profit.totalRevenueToman, revM);
      expect(profit.totalCogsToman, cogsM);
      expect(profit.totalGrossProfitToman, gpM);

      final dash = ZarManufacturedReports.dashboard(
        store: store,
        catalogByIdentityKey: cat,
      );
      expect(dash.ownedPieceCount, 0);
      expect(dash.ownedCarryingCostToman, BigInt.zero);
      expect(dash.recognizedRevenueToman, revM);
      expect(dash.actualSidCogsToman, cogsM);
      expect(dash.grossProfitToman, gpM);
      final gl = ZarManufacturedReports.goldInventoryGlReconciliation(
        store: store,
      );
      expect(gl.matched, isTrue);
      expect(gl.manufacturedCarryingToman, BigInt.zero);
      expect(gl.meltedCarryingToman, meltedCarry);
      expect(gl.inventoryGoldGlToman, glAfterM);
      final pnl = ZarAccountingReports(store).profitAndLoss();
      expect(pnl.revenue, revM);
      expect(pnl.cogs, cogsM);
      expect(pnl.grossProfit, gpM);
    });

    test('J/K full collection return then refund payment', () async {
      final b = await boot(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pJ', n: '6.000', g: '7.000', s: '1.000');
      seal(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-J');
      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-J',
        tradeId: 'BUY-J',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      expectToman(tomanQty(b.repo.memoryStore), '50000000');

      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-J',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-J',
        pricingSnapshotId: 'snap-J',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-J',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-J' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-J',
      );
      expectToman(tomanQty(b.repo.memoryStore), '50000000');
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-J' && o.isOpen && o.isRecognizedReceivable,
      );
      expect(ar.remainingQuantity, '11000000');
      ackAll(b.repo.memoryStore);
      final beforeReturn = ZarManufacturedReports.pieceProfitability(
        store: b.repo.memoryStore,
      );
      final sold = beforeReturn.rows.singleWhere(
        (r) => r.asset.key == 'mgold:piece:pJ',
      );
      expect(sold.recognizedRevenueToman, BigInt.from(11000000));
      expect(sold.historicalSidCogsToman, BigInt.from(9000000));
      expect(sold.grossProfitToman, BigInt.from(2000000));

      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-J',
      );
      expectToman(tomanQty(b.repo.memoryStore), '61000000');

      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'full-return',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-J',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pJ')!.carryingCostToman,
        BigInt.from(9000000),
      );
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pJ')!.method,
        'specific_identification',
      );
      expectToman(tomanQty(b.repo.memoryStore), '61000000');
      final refund = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.isOpen &&
            o.isRecognizedPayable &&
            o.personId == customer &&
            o.remainingQuantity == '11000000',
      );
      expect(refund.remainingQuantity, '11000000');
      ackAll(b.repo.memoryStore);
      final afterReturn = ZarManufacturedReports.pieceProfitability(
        store: b.repo.memoryStore,
      );
      expect(afterReturn.completeness, ZarReportCompleteness.complete);
      expect(afterReturn.totalSalesReturnsToman, BigInt.from(11000000));
      expect(afterReturn.totalCogsReversalsToman, BigInt.from(9000000));
      final returned = afterReturn.rows.single;
      expect(returned.salesReturnsToman, BigInt.from(11000000));
      expect(returned.cogsReversalsToman, BigInt.from(9000000));

      b.live.postPayablePayment(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        obligationId: refund.obligationId,
        idempotencyKey: 'refund-J',
      );
      expectToman(tomanQty(b.repo.memoryStore), '50000000');
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.apControl), BigInt.zero);
    });

    test('J/K partial collection 4M — AR removed, refund payable, no cash refund',
        () async {
      final b = await boot(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pPart', n: '6.000', g: '7.000', s: '1.000');
      seal(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-part');
      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-part',
        tradeId: 'BUY-part',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-part',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-part',
        pricingSnapshotId: 'snap-part',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-part',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-part' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-part',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-part' &&
            o.isOpen &&
            o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(4000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-part',
      );
      expect(
        b.repo.memoryStore.obligations[ar.obligationId]!.remainingQuantity,
        '7000000',
      );
      expectToman(tomanQty(b.repo.memoryStore), '54000000');

      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'partial-collected',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-part',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(9000000),
      );
      expect(
        b.repo.memoryStore.obligations.values.where(
          (o) =>
              o.linkedTradeId == 'SELL-part' &&
              o.isOpen &&
              o.isRecognizedReceivable,
        ),
        isEmpty,
      );
      final refund = b.repo.memoryStore.obligations.values.singleWhere(
        (o) =>
            o.isOpen &&
            o.isRecognizedPayable &&
            o.personId == customer,
      );
      expect(refund.remainingQuantity, '4000000');
      expectToman(tomanQty(b.repo.memoryStore), '54000000');
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.apControl), BigInt.from(4000000));
    });

    test('H hypothetical tax preview — no tax GL, ACC-21 stays open', () async {
      final b = await boot(seedCash: BigInt.from(60000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pE', n: '4.000', g: '5.000', s: '1.000');
      seal(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-E',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(5000000),
          labourMode: ZarManufacturedLabourMode.none,
          discountToman: BigInt.from(2000000),
          taxPreviewMode: ZarManufacturedTaxPreviewMode.percent,
          taxPreviewPercent: ZarExactDecimal.parse('10'),
          taxPolicyVersion: 'tax-preview-vH1',
          pricingPolicyVersion: 'pp-vH1',
        ),
      );
      final snap = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-E',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      expect(snap.pricing.preTaxCommercialToman, BigInt.from(18000000));
      expect(snap.pricing.hypotheticalTaxToman, BigInt.from(1800000));
      expect(snap.pricing.taxInclusivePreviewToman, BigInt.from(19800000));

      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-E',
        tradeId: 'BUY-E',
        consideration: BigInt.from(10000000),
        at: day.subtract(const Duration(hours: 2)),
      );

      expect(
        () => sellCollected(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-E',
          tradeId: 'SELL-E-TAX',
          revenue: BigInt.from(19800000),
          at: day,
        ),
        throwsFormatException,
      );

      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-E',
        tradeId: 'SELL-E',
        revenue: BigInt.from(18000000),
        at: day.add(const Duration(minutes: 10)),
      );
      final store = b.repo.memoryStore;
      expectToman(tomanQty(store), '68000000');
      ackAll(store);
      final profit = ZarManufacturedReports.pieceProfitability(store: store);
      final row = profit.rows.single;
      expect(row.recognizedRevenueToman, BigInt.from(18000000));
      expect(row.historicalSidCogsToman, BigInt.from(10000000));
      expect(row.grossProfitToman, BigInt.from(8000000));
      final pnl = ZarAccountingReports(store).profitAndLoss();
      expect(pnl.revenue, BigInt.from(18000000));
      expect(pnl.cogs, BigInt.from(10000000));
      expect(pnl.grossProfit, BigInt.from(8000000));

      for (final journal in store.journals.values) {
        for (final line in journal.lines) {
          final account = store.accounts[line.accountId];
          final role = account?.systemRole ?? '';
          expect(role.contains('tax'), isFalse);
          expect(account?.code == 'tax_payable', isFalse);
        }
      }
      expect(
        store.accounts.values.any((a) => (a.systemRole ?? '').contains('tax')),
        isFalse,
      );
    });

    test('Q validation rejects stay fail-closed', () async {
      final b = await boot(seedCash: BigInt.from(58000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pQ', n: '5.000', g: '6.000', s: '1.000');
      seal(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-pQ');
      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-pQ',
        tradeId: 'BUY-pQ',
        consideration: BigInt.from(8000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      expectToman(tomanQty(b.repo.memoryStore), '50000000');
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pQ')!.carryingCostToman,
        BigInt.from(8000000),
      );

      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-pQ',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();

      final frozen = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: ZarAssetIdentity.manufacturedSku('skuWac'),
          quantity: '2',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SKU-WAC',
          idempotencyKey: 'sku-wac',
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-NOSNAP',
          idempotencyKey: 'sell-nosnap',
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: '2.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-FRAC',
          pricingSnapshotId: 'snap-pQ',
          catalogPiece: cat,
          pricingSnapshot: snap,
          idempotencyKey: 'sell-frac',
        ),
        throwsFormatException,
      );
      expect(
        () => ZarManufacturedPieceRecord(
          workspaceId: ws,
          identity: ZarAssetIdentity.manufacturedPiece('pBadN'),
          pieceCount: 1,
          grossGrams: '5.000',
          nonMetalGrams: '5.000',
          netAlloyGrams: '0.000',
          fineness: '750',
          pureMetalGrams: '0.000',
          ownership: ZarOwnershipKind.owned,
          cashboxId: cash,
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), frozen);
      expectToman(tomanQty(b.repo.memoryStore), '50000000');
      expect(
        b.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        meltedCarry,
      );
    });

    test('missing sale journal line → reporting incomplete, not a zero COGS',
        () async {
      final b = await boot(file: true);
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
      seal(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-A');
      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: pACost,
        at: day,
      );
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: revA,
        at: day.add(const Duration(hours: 1)),
      );
      persistAck(b.db, b.repo.memoryStore);
      b.repo.rehydrateFromSqlite();
      final cat = catalogOf(b.db, b.owner);
      final before = ZarManufacturedReports.pieceProfitability(
        store: b.repo.memoryStore,
      );
      expect(before.completeness, ZarReportCompleteness.complete);
      expect(before.totalRevenueToman, revA);
      expect(before.totalCogsToman, pACost);

      final invId = b.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryGold)
          .accountId;
      final revId = b.repo.memoryStore
          .requireRole(ZarAccountSystemRole.revenueSales)
          .accountId;
      final credit = b.db.rawDatabase.select(
        '''SELECT line_id, journal_id, credit_toman FROM zar_acct_journal_lines
           WHERE workspace_id = ? AND account_id = ? AND credit_toman != '0' ''',
        [ws, invId],
      ).single;
      final removed = BigInt.parse(credit['credit_toman'] as String);
      final revLine = b.db.rawDatabase.select(
        '''SELECT line_id, credit_toman FROM zar_acct_journal_lines
           WHERE journal_id = ? AND account_id = ?''',
        [credit['journal_id'], revId],
      ).single;
      final restated = (BigInt.parse(revLine['credit_toman'] as String) + removed)
          .toString();
      // Drop the inventory credit and park the same credit on revenue so the
      // journal stays balanced. COGS no longer matches an inventory credit.
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
        [restated, revLine['line_id']],
      );
      b.db.rawDatabase.execute(
        'DELETE FROM zar_acct_journal_lines WHERE line_id = ?',
        [credit['line_id']],
      );
      b.repo.rehydrateFromSqlite();
      final after = ZarManufacturedReports.pieceProfitability(
        store: b.repo.memoryStore,
      );
      expect(after.completeness, ZarReportCompleteness.incomplete);
      expect(after.note, isNotNull);
      expect(after.totalCogsToman, pACost);
      expect(after.totalRevenueToman, isNot(BigInt.zero));
      final dash = ZarManufacturedReports.dashboard(
        store: b.repo.memoryStore,
        catalogByIdentityKey: cat,
      );
      expect(dash.completeness, ZarReportCompleteness.incomplete);
      expect(dash.recognizedRevenueToman, isNot(BigInt.zero));
    });

    test('corrupt SID method → carrying and GL unavailable, not a fake zero',
        () async {
      final b = await boot(file: true);
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
      seal(db: b.db, owner: b.owner, piece: piece, snapshotId: 'snap-A');
      acquirePaid(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: pACost,
        at: day,
      );
      persistAck(b.db, b.repo.memoryStore);
      b.repo.rehydrateFromSqlite();
      final layer = b.repo.memoryStore.costLayerForAsset('mgold:piece:pA')!;
      final corrupt = Map<String, Object?>.from(layer.toMap())
        ..['method'] = 'moving_weighted_average';
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_cost_basis
           SET method = ?, payload_json = ?
           WHERE workspace_id = ? AND basis_id = ?''',
        [
          'moving_weighted_average',
          jsonEncode(corrupt),
          ws,
          layer.layerId,
        ],
      );
      b.repo.rehydrateFromSqlite();
      final cat = catalogOf(b.db, b.owner);
      final inv = ZarManufacturedReports.inventory(
        store: b.repo.memoryStore,
        catalogByIdentityKey: cat,
      );
      expect(inv.completeness, ZarReportCompleteness.incomplete);
      final row = inv.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pA');
      expect(row.costMethod, 'moving_weighted_average');
      expect(row.carryingAvailable, isFalse);
      final dash = ZarManufacturedReports.dashboard(
        store: b.repo.memoryStore,
        catalogByIdentityKey: cat,
      );
      expect(dash.completeness, ZarReportCompleteness.incomplete);
      expect(dash.ownedCarryingCostToman, isNull);
      expect(dash.carryingAvailable, isFalse);
      final gl = ZarManufacturedReports.goldInventoryGlReconciliation(
        store: b.repo.memoryStore,
      );
      expect(gl.available, isFalse);
      expect(gl.completeness, ZarReportCompleteness.incomplete);
      expect(gl.inventoryGoldGlToman, isNull);
      expect(gl.manufacturedCarryingToman, isNull);
      expect(gl.note, isNotNull);
    });

    test('inventory GL mismatch is incomplete and not a zero difference', () async {
      final b = await boot(file: true);
      addTearDown(b.db.closeAsync);
      postFixtureAD(db: b.db, live: b.live, owner: b.owner);
      persistAck(b.db, b.repo.memoryStore);
      b.repo.rehydrateFromSqlite();
      final before = ZarManufacturedReports.goldInventoryGlReconciliation(
        store: b.repo.memoryStore,
      );
      expect(before.matched, isTrue);
      expect(before.inventoryGoldGlToman, glAfterD);
      expect(before.subledgerTotalToman, glAfterD);

      final invId = b.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryGold)
          .accountId;
      final debit = b.db.rawDatabase.select(
        '''SELECT line_id, journal_id, debit_toman FROM zar_acct_journal_lines
           WHERE workspace_id = ? AND account_id = ? AND debit_toman != '0'
           LIMIT 1''',
        [ws, invId],
      ).single;
      final contra = b.db.rawDatabase.select(
        '''SELECT line_id, credit_toman FROM zar_acct_journal_lines
           WHERE journal_id = ? AND credit_toman != '0'
           LIMIT 1''',
        [debit['journal_id']],
      ).single;
      final bumpedDebit =
          (BigInt.parse(debit['debit_toman'] as String) + BigInt.one).toString();
      final bumpedCredit =
          (BigInt.parse(contra['credit_toman'] as String) + BigInt.one).toString();
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET debit_toman = ? WHERE line_id = ?',
        [bumpedDebit, debit['line_id']],
      );
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
        [bumpedCredit, contra['line_id']],
      );
      b.repo.rehydrateFromSqlite();
      final gl = ZarManufacturedReports.goldInventoryGlReconciliation(
        store: b.repo.memoryStore,
      );
      expect(gl.completeness, ZarReportCompleteness.incomplete);
      expect(gl.matched, isFalse);
      expect(gl.differenceToman, BigInt.one);
      expect(gl.inventoryGoldGlToman, BigInt.from(232000001));
      expect(gl.subledgerTotalToman, glAfterD);
      expect(gl.note, isNotNull);
    });

    test('five-path smoke via reports and adapters', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      postFixtureAD(db: b.db, live: b.live, owner: b.owner);
      final store = b.repo.memoryStore;
      ackAll(store);
      final cat = catalogOf(b.db, b.owner);
      final reports = ZarAccountingReports(store);
      const queries = ZarFinancialQueries();

      // Path 1 — dashboard (application query adapter).
      final dashRead = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(dashRead.hasValue, isTrue, reason: dashRead.reasonFa);
      final dash = dashRead.value!;
      expect(dash.ownedPieceCount, 2);
      expect(dash.ownedCarryingCostToman, mfgCarry);
      expect(dash.recognizedRevenueToman, BigInt.zero);
      expect(dash.grossProfitToman, BigInt.zero);
      expect(dash.completeness, ZarReportCompleteness.complete);

      // Path 2 — cashbox / inventory projection via adapters.
      final boxes = reports.cashboxTomanBalances(cashboxIds: const [cash]);
      expect(
        BigInt.parse(ZarExactDecimal.parse(boxes[cash]!).toString()),
        cashAfterD,
      );
      final invRead = queries.projectManufacturedInventory(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(invRead.hasValue, isTrue, reason: invRead.reasonFa);
      final inv = invRead.value!;
      expect(inv.completeness, ZarReportCompleteness.complete);
      expect(inv.rows.length, 2);
      expect(
        inv.rows.map((r) => r.carryingCostToman).fold<BigInt>(
              BigInt.zero,
              (a, c) => a + c,
            ),
        mfgCarry,
      );
      final mfgSummary = queries.projectCanonicalManufacturedInventorySummary(
        foundationEnabled: true,
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      );
      expect(mfgSummary.hasValue, isTrue, reason: mfgSummary.reasonFa);
      expect(mfgSummary.value, isNot(contains('ناموجود')));
      final meltedSummary = queries.projectCanonicalGoldInventorySummary(
        foundationEnabled: true,
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      );
      expect(meltedSummary.value, isNot(equals(mfgSummary.value)));
      final valuation = reports.inventoryValuation();
      final meltedRow = valuation.rows.where((r) => r.asset.isMeltedGold).single;
      expect(meltedRow.carryingCostToman, meltedCarry);

      // Path 3 — purchase effects already posted (A–D).
      expect(lifecycleEventCount(store), 7);
      expect(pendingOutbox(b.db), 7);
      expect(roleBalance(store, ZarAccountSystemRole.apControl), BigInt.zero);
      expect(roleBalance(store, ZarAccountSystemRole.inventoryGold), glAfterD);
      expect(store.costLayerForAsset('mgold:piece:pA')!.carryingCostToman, pACost);
      expect(store.costLayerForAsset('mgold:piece:pB')!.carryingCostToman, pBCost);

      // Path 4 — sale effects.
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final beforeSales = store.events.length;
      final pieceA = cat['mgold:piece:pA']!;
      final pieceB = cat['mgold:piece:pB']!;
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: revA,
        at: day.add(const Duration(hours: 4)),
      );
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceB,
        snapshotId: 'snap-B',
        tradeId: 'SELL-B',
        revenue: revB,
        at: day.add(const Duration(hours: 5)),
      );
      ackAll(store);
      expect(store.events.length - beforeSales, 6);
      expect(pendingOutbox(b.db), 6);
      expect(
        BigInt.parse(ZarExactDecimal.parse(tomanQty(store)).toString()),
        cashAfterM,
      );
      final saleDash = ZarManufacturedReports.dashboard(
        store: store,
        catalogByIdentityKey: cat,
      );
      expect(saleDash.ownedPieceCount, 0);
      expect(saleDash.ownedCarryingCostToman, BigInt.zero);
      expect(saleDash.recognizedRevenueToman, revM);
      expect(saleDash.actualSidCogsToman, cogsM);
      expect(saleDash.grossProfitToman, gpM);

      // Path 5 — reports (application profitability adapter).
      final profitRead = queries.projectManufacturedProfitability(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(profitRead.hasValue, isTrue, reason: profitRead.reasonFa);
      final profit = profitRead.value!;
      expect(profit.totalRevenueToman, revM);
      expect(profit.totalCogsToman, cogsM);
      expect(profit.totalGrossProfitToman, gpM);
      expect(
        profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pA').grossProfitToman,
        gpA,
      );
      expect(
        profit.rows.singleWhere((r) => r.asset.key == 'mgold:piece:pB').grossProfitToman,
        gpB,
      );
      final pnl = reports.profitAndLoss();
      expect(pnl.revenue, revM);
      expect(pnl.cogs, cogsM);
      expect(pnl.grossProfit, gpM);
      final gl = reports.manufacturedGoldGlReconciliation();
      expect(gl.matched, isTrue);
      expect(gl.inventoryGoldGlToman, glAfterM);
      expect(gl.meltedCarryingToman, meltedCarry);
      expect(gl.manufacturedCarryingToman, BigInt.zero);
    });
  });
}

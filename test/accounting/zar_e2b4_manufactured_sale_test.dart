import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B4 — Manufactured sale / SID COGS / settlement / returns (DEV).
/// Independent expected literals from design fixtures E–M.
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 16, 12);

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
    BigInt? rate,
    BigInt? labourPerGram,
  }) =>
      ZarManufacturedPricingInput(
        identity: identity,
        netAlloyGrams: n,
        fineness: '750',
        referenceFineness: '750',
        referenceRateTomanPerGram: rate ?? BigInt.from(3000000),
        labourMode: ZarManufacturedLabourMode.weight,
        labourRateTomanPerGram: labourPerGram ?? BigInt.from(200000),
        pricingPolicyVersion: 'pp-v1',
      );

  int pendingOutbox(ZarAccountingSqlite db) => db.rawDatabase
      .select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      )
      .first['c'] as int;

  String durableCanonical(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    Object? outbox;
    Object? deals;
    if (ops is Map) {
      outbox = ops['syncOutbox'];
      deals = ops['deals'];
    }
    final catalog = db.rawDatabase.select(
      '''SELECT workspace_id, identity_key, payload_json, sealed_at, actor_id
         FROM zar_acct_mgold_catalog
         WHERE workspace_id = ?
         ORDER BY identity_key ASC''',
      [ws],
    );
    final snaps = db.rawDatabase.select(
      '''SELECT workspace_id, snapshot_id, identity_key, payload_json,
                content_fingerprint, captured_at, actor_id
         FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ?
         ORDER BY snapshot_id ASC''',
      [ws],
    );
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'fulfilments': full['fulfilments'],
      'costBasis': full['costBasis'],
      'deals': deals,
      'outbox': outbox,
      'catalog': catalog,
      'snaps': snaps,
    });
  }

  BigInt roleBalance(ZarAccountingLedgerStore store, String role) {
    final acct = store.requireRole(role);
    var d = BigInt.zero;
    var c = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.workspaceId != ws) continue;
      for (final l in j.lines) {
        if (l.accountId != acct.accountId) continue;
        d += l.debitToman;
        c += l.creditToman;
      }
    }
    return d - c;
  }

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
      })> boot({BigInt? seedCash}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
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
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    return (db: db, repo: repo, live: live, owner: owner);
  }

  void sealAndSnap({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required ZarManufacturedPricingInput input,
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
      policyInput: input,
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

  /// Genuine B3 acquisition → owned SID layer.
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
    required String customerId,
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
      personId: customerId,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: revenue,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'sell-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat.toMap(),
      pricingSnapshot: snap.toMap(),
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
      (o) =>
          o.linkedTradeId == tradeId &&
          o.isOpen &&
          o.isRecognizedReceivable,
    );
    live.postCollection(
      personId: customerId,
      cashboxId: cash,
      amountToman: revenue,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 'col-$tradeId',
    );
  }

  group('Fixture E — sale pA after D-like seed', () {
    test('COGS 12.8M GP0 cash 30.8M inv pB 19.2M', () async {
      final b = await boot(seedCash: BigInt.from(50000000));
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
      final pB = sealedPiece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        input: weightInput(identity: pA.identity, n: '4.000'),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        input: weightInput(identity: pB.identity, n: '6.000'),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'BUY-A',
        consideration: BigInt.from(12800000),
        at: day.subtract(const Duration(hours: 6)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        tradeId: 'BUY-B',
        consideration: BigInt.from(19200000),
        at: day.subtract(const Duration(hours: 5)),
      );
      // Match Fixture D cash 18M after dual pays from 50M seed.
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('18000000').toString(),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final beforeEvents = b.repo.memoryStore.events.length;

      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: BigInt.from(12800000),
        at: day,
        customerId: customer,
      );

      expect(pendingOutbox(b.db), 3);
      expect(b.repo.memoryStore.events.length - beforeEvents, 3);
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('30800000').toString(),
      );
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pA'), isNull);
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pB')!.carryingCostToman,
        BigInt.from(19200000),
      );
      expect(
        b.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(200000000),
      );
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.cogs), BigInt.from(12800000));
      expect(
        roleBalance(b.repo.memoryStore, ZarAccountSystemRole.revenueSales),
        -BigInt.from(12800000),
      );
    });
  });

  group('Fixtures F/G/H/I/J/K/L/M', () {
    test('F fixed labour GP 1M cash 66M', () async {
      // Seed 65M so after genuine paid B3 acquire @15M opening cash = 50M.
      final b = await boot(seedCash: BigInt.from(65000000));
      addTearDown(b.db.closeAsync);
      final pC = sealedPiece(pieceId: 'pC', n: '5.000', g: '6.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pC,
        snapshotId: 'snap-C',
        input: ZarManufacturedPricingInput(
          identity: pC.identity,
          netAlloyGrams: '5.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pC,
        snapshotId: 'snap-C',
        tradeId: 'BUY-C',
        consideration: BigInt.from(15000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pC,
        snapshotId: 'snap-C',
        tradeId: 'SELL-C',
        revenue: BigInt.from(16000000),
        at: day,
        customerId: customer,
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('66000000').toString(),
      );
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.cogs), BigInt.from(15000000));
      expect(
        roleBalance(b.repo.memoryStore, ZarAccountSystemRole.revenueSales),
        -BigInt.from(16000000),
      );
      expect(pendingOutbox(b.db), 3);
    });

    test('G percent labour GP 4M cash 72M', () async {
      // Seed 68M so after genuine paid B3 acquire @18M opening cash = 50M.
      final b = await boot(seedCash: BigInt.from(68000000));
      addTearDown(b.db.closeAsync);
      final pD = sealedPiece(pieceId: 'pD', n: '5.000', g: '6.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pD,
        snapshotId: 'snap-D',
        input: ZarManufacturedPricingInput(
          identity: pD.identity,
          netAlloyGrams: '5.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(4000000),
          labourMode: ZarManufacturedLabourMode.percent,
          labourPercent: ZarExactDecimal.parse('10'),
          labourPercentBase: ZarManufacturedPercentBase.materialRef,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pD,
        snapshotId: 'snap-D',
        tradeId: 'BUY-D',
        consideration: BigInt.from(18000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pD,
        snapshotId: 'snap-D',
        tradeId: 'SELL-D',
        revenue: BigInt.from(22000000),
        at: day,
        customerId: customer,
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('72000000').toString(),
      );
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.cogs), BigInt.from(18000000));
      expect(pendingOutbox(b.db), 3);
    });

    test('H discount + hypothetical tax — recognize 18M not 19.8M', () async {
      // Seed 60M so after genuine paid B3 acquire @10M opening cash = 50M.
      final b = await boot(seedCash: BigInt.from(60000000));
      addTearDown(b.db.closeAsync);
      final pE = sealedPiece(pieceId: 'pE', n: '4.000', g: '5.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pE,
        snapshotId: 'snap-E',
        input: ZarManufacturedPricingInput(
          identity: pE.identity,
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

      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pE,
        snapshotId: 'snap-E',
        tradeId: 'BUY-E',
        consideration: BigInt.from(10000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');

      expect(
        () => sellCollected(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pE,
          snapshotId: 'snap-E',
          tradeId: 'SELL-E-BAD',
          revenue: BigInt.from(19800000),
          at: day,
          customerId: customer,
        ),
        throwsFormatException,
      );

      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pE,
        snapshotId: 'snap-E',
        tradeId: 'SELL-E',
        revenue: BigInt.from(18000000),
        at: day,
        customerId: customer,
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('68000000').toString(),
      );
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.cogs), BigInt.from(10000000));
      expect(
        roleBalance(b.repo.memoryStore, ZarAccountSystemRole.revenueSales),
        -BigInt.from(18000000),
      );
    });

    test('I unequal SID — sell 10M keep 14M', () async {
      // Seed 74M so after paid acquires 10M+14M opening cash = 50M.
      final b = await boot(seedCash: BigInt.from(74000000));
      addTearDown(b.db.closeAsync);
      final p1 = sealedPiece(pieceId: 'pI1', n: '8.000', g: '9.000', s: '1.000');
      final p2 = sealedPiece(pieceId: 'pI2', n: '8.000', g: '9.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: p1,
        snapshotId: 'snap-I1',
        input: weightInput(identity: p1.identity, n: '8.000'),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: p2,
        snapshotId: 'snap-I2',
        input: weightInput(identity: p2.identity, n: '8.000'),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: p1,
        snapshotId: 'snap-I1',
        tradeId: 'BUY-I1',
        consideration: BigInt.from(10000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: p2,
        snapshotId: 'snap-I2',
        tradeId: 'BUY-I2',
        consideration: BigInt.from(14000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: p1,
        snapshotId: 'snap-I1',
        tradeId: 'SELL-I1',
        revenue: BigInt.from(10000000),
        at: day,
        customerId: customer,
      );
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pI2')!.carryingCostToman,
        BigInt.from(14000000),
      );
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pI1'), isNull);
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('60000000').toString(),
      );
    });

    test('J credit then collection; K sale return + refund', () async {
      // Seed 59M so after genuine paid B3 acquire @9M opening cash = 50M.
      final b = await boot(seedCash: BigInt.from(59000000));
      addTearDown(b.db.closeAsync);
      final pJ = sealedPiece(pieceId: 'pJ', n: '6.000', g: '7.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pJ,
        snapshotId: 'snap-J',
        input: weightInput(identity: pJ.identity, n: '6.000'),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pJ,
        snapshotId: 'snap-J',
        tradeId: 'BUY-J',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');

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
            identityKey: pJ.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: pJ.identity,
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
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('50000000').toString(),
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-J' && o.isOpen && o.isRecognizedReceivable,
      );
      expect(ar.remainingQuantity, '11000000');
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-J',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('61000000').toString(),
      );

      b.live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'full-return',
        assetIdentityKey: pJ.identity.key,
        idempotencyKey: 'sret-J',
      );
      expect(
        b.repo.memoryStore.costLayerForAsset('mgold:piece:pJ')!.carryingCostToman,
        BigInt.from(9000000),
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('61000000').toString(),
      );
      final refund = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.isOpen &&
            o.isRecognizedPayable &&
            o.personId == customer &&
            o.remainingQuantity == '11000000',
      );
      b.live.postPayablePayment(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        obligationId: refund.obligationId,
        idempotencyKey: 'refund-J',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('50000000').toString(),
      );
    });

    test('L cancel / unpaid purchase return / paid purchase return', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);

      // L-cancel
      final pL0 = sealedPiece(pieceId: 'pL0', n: '3.000', g: '4.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pL0,
        snapshotId: 'snap-L0',
        input: weightInput(identity: pL0.identity, n: '3.000'),
      );
      final snap0 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-L0',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat0 = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: pL0.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      b.live.postTradeAgreement(
        personId: supplier,
        side: 'buy',
        asset: pL0.identity,
        quantity: '3.000',
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'L0',
        pricingSnapshotId: 'snap-L0',
        catalogPiece: cat0,
        pricingSnapshot: snap0,
        idempotencyKey: 'agr-L0',
      );
      b.live.postAgreementCancellation(
        tradeId: 'L0',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        reason: 'exec-only',
        idempotencyKey: 'cx-L0',
      );
      expect(
        b.repo.memoryStore.obligations.values
            .where((o) => o.linkedTradeId == 'L0' && o.isOpen),
        isEmpty,
      );

      // L-unpaid return
      final pL1 = sealedPiece(pieceId: 'pL1', n: '4.000', g: '5.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pL1,
        snapshotId: 'snap-L1',
        input: weightInput(identity: pL1.identity, n: '4.000'),
      );
      final snap1 = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-L1',
            actorId: actor,
            trustedPermissions: b.owner,
          )!;
      final cat1 = b.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: pL1.identity.key,
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      b.live.postTradeAgreement(
        personId: supplier,
        side: 'buy',
        asset: pL1.identity,
        quantity: '4.000',
        amountToman: BigInt.from(7000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'L1',
        pricingSnapshotId: 'snap-L1',
        catalogPiece: cat1.toMap(),
        pricingSnapshot: snap1.toMap(),
        idempotencyKey: 'agr-L1',
      );
      final oblL1 = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive,
      );
      final dlvL1 = b.live.postDelivery(
        obligationId: oblL1.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1, minutes: 1)),
        idempotencyKey: 'dlv-L1',
      );
      expect(
        b.repo.memoryStore.obligations.values
            .where((o) => o.linkedTradeId == 'L1' && o.isRecognizedPayable && o.isOpen)
            .single
            .remainingQuantity,
        '7000000',
      );
      b.live.postPurchaseReturn(
        originalEventId: dlvL1.event.eventId,
        personId: supplier,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1, minutes: 2)),
        reason: 'unpaid-return',
        assetIdentityKey: pL1.identity.key,
        idempotencyKey: 'pret-L1',
      );
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pL1'), isNull);
      expect(
        b.repo.memoryStore.obligations.values.where(
          (o) => o.linkedTradeId == 'L1' && o.isRecognizedPayable && o.isOpen,
        ),
        isEmpty,
      );

      // L-paid return + collection
      final pL2 = sealedPiece(pieceId: 'pL2', n: '4.000', g: '5.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pL2,
        snapshotId: 'snap-L2',
        input: weightInput(identity: pL2.identity, n: '4.000'),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pL2,
        snapshotId: 'snap-L2',
        tradeId: 'L2',
        consideration: BigInt.from(7000000),
        at: day.add(const Duration(hours: 2)),
      );
      // Force cash to 43M as fixture opening (50M - 7M paid).
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('43000000').toString(),
      );
      final dlvL2 = b.repo.memoryStore.events.values.lastWhere(
        (e) => e.economicType == ZarSettlementEconomicType.delivery,
      );
      b.live.postPurchaseReturn(
        originalEventId: dlvL2.eventId,
        personId: supplier,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2, minutes: 10)),
        reason: 'paid-return',
        assetIdentityKey: pL2.identity.key,
        idempotencyKey: 'pret-L2',
      );
      final supplierAr = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.isOpen &&
            o.personId == supplier &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.direction == ZarObligationDirection.receive &&
            o.remainingQuantity == '7000000',
      );
      b.live.postCollection(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(7000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2, minutes: 11)),
        obligationId: supplierAr.obligationId,
        idempotencyKey: 'col-L2',
      );
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('50000000').toString(),
      );
    });

    test('M dual sales GP 3M cash 53M melted 200M', () async {
      final b = await boot(seedCash: BigInt.from(50000000));
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA', n: '4.000', g: '5.000', s: '1.000');
      final pB = sealedPiece(pieceId: 'pB', n: '6.000', g: '7.500', s: '1.500');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        input: weightInput(identity: pA.identity, n: '4.000'),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        input: weightInput(identity: pB.identity, n: '6.000'),
      );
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
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final before = b.repo.memoryStore.events.length;
      sellCollected(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'SELL-A',
        revenue: BigInt.from(15000000),
        at: day,
        customerId: customer,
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
        customerId: customer,
      );
      expect(b.repo.memoryStore.events.length - before, 6);
      expect(pendingOutbox(b.db), 6);
      expect(
        ZarExactDecimal.parse(
          b.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('TOMAN'),
          ),
        ).toString(),
        ZarExactDecimal.parse('53000000').toString(),
      );
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pA'), isNull);
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pB'), isNull);
      expect(
        b.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(200000000),
      );
      expect(roleBalance(b.repo.memoryStore, ZarAccountSystemRole.cogs), BigInt.from(32000000));
      expect(
        roleBalance(b.repo.memoryStore, ZarAccountSystemRole.revenueSales),
        -BigInt.from(35000000),
      );
    });
  });

  group('E2-B4 integrity / isolation', () {
    Future<
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarCanonicalLiveWriter live,
          ZarUserPermissionSnapshot owner,
          ZarManufacturedPieceRecord piece,
        })> ownedPiece({
      String pieceId = 'pQ',
      String n = '5.000',
      BigInt? consideration,
      BigInt? seedCash,
    }) async {
      final cost = consideration ?? BigInt.from(8000000);
      final b = await boot(
        seedCash: seedCash ?? (BigInt.from(50000000) + cost),
      );
      final piece = sealedPiece(pieceId: pieceId, n: n, g: '6.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-$pieceId',
        input: weightInput(identity: piece.identity, n: n),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-$pieceId',
        tradeId: 'BUY-$pieceId',
        consideration: cost,
        at: day.subtract(const Duration(hours: 2)),
      );
      b.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      return (
        db: b.db,
        repo: b.repo,
        live: b.live,
        owner: b.owner,
        piece: piece,
      );
    }

    test('Q-style rejects: fractional / wrong box / duplicate sale / tax preview',
        () async {
      final b = await ownedPiece();
      addTearDown(b.db.closeAsync);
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
            identityKey: b.piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();

      final beforeFrac = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: b.piece.identity,
          quantity: '2.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-frac',
          pricingSnapshotId: 'snap-pQ',
          catalogPiece: cat,
          pricingSnapshot: snap,
          idempotencyKey: 'sell-frac',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeFrac);

      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: b.piece.identity,
        quantity: '5.000',
        amountToman: BigInt.from(8000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-Q1',
        pricingSnapshotId: 'snap-pQ',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-Q1',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-Q1' &&
            o.direction == ZarObligationDirection.deliver &&
            o.isOpen,
      );
      final beforeBadLoc = durableCanonical(b.db);
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '5.000',
          cashboxId: 'other-box',
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-bad-loc',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeBadLoc);

      final beforeFracDlv = durableCanonical(b.db);
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '2.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-frac',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeFracDlv);

      b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '5.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-Q1',
      );
      final ar = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-Q1' && o.isOpen && o.isRecognizedReceivable,
      );
      b.live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(8000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-Q1',
      );
      expect(pendingOutbox(b.db), 3);
      final afterSale = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: b.piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 'SELL-Q1-dup',
          pricingSnapshotId: 'snap-pQ',
          catalogPiece: cat,
          pricingSnapshot: snap,
          idempotencyKey: 'sell-Q1-dup',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterSale);
    });

    test('purchase-only flag denies new sale; SKU/opening/transfer remain denied',
        () async {
      ZarAccountingFeatureFlags.resetToSafeDefaults();
      ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
      final b = await boot(seedCash: BigInt.from(58000000));
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'pGate', n: '5.000', g: '6.000', s: '1.000');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-gate',
        input: weightInput(identity: piece.identity, n: '5.000'),
      );
      acquireOwned(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-gate',
        tradeId: 'BUY-gate',
        consideration: BigInt.from(8000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      final before = durableCanonical(b.db);
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-gate',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = piece.toMap();
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'sell-denied',
          pricingSnapshotId: 'snap-gate',
          catalogPiece: cat,
          pricingSnapshot: snap,
          idempotencyKey: 'sell-denied',
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postOpeningInventory(
          asset: piece.identity,
          quantity: '5.000',
          carryingCostToman: BigInt.from(8000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTransfer(
          fromCashboxId: cash,
          toCashboxId: cash,
          asset: piece.identity,
          quantity: '1',
          actorId: actor,
          effectiveAt: day,
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);
    });

    test('idempotent sale replay + changed-payload conflict; outbox pending', () async {
      final b = await ownedPiece(pieceId: 'pIdem', consideration: BigInt.from(9000000));
      addTearDown(b.db.closeAsync);
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-pIdem',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final cat = b.db
          .loadAuthorizedManufacturedCatalogRow(
            boundWorkspaceId: ws,
            identityKey: b.piece.identity.key,
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      final r1 = b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: b.piece.identity,
        quantity: '5.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-idem',
        pricingSnapshotId: 'snap-pIdem',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-idem-exact',
      );
      final after = durableCanonical(b.db);
      final r2 = b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: b.piece.identity,
        quantity: '5.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-idem',
        pricingSnapshotId: 'snap-pIdem',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-idem-exact',
      );
      expect(r2.replayed, isTrue);
      expect(r2.event.eventId, r1.event.eventId);
      expect(durableCanonical(b.db), after);
      expect(pendingOutbox(b.db), greaterThanOrEqualTo(1));
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: b.piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(12000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-idem',
          pricingSnapshotId: 'snap-pIdem',
          catalogPiece: cat,
          pricingSnapshot: snap,
          idempotencyKey: 'sell-idem-exact',
        ),
        throwsA(anything),
      );
      expect(durableCanonical(b.db), after);
    });

    test('unrelated workspace isolation + period-lock reject', () async {
      final b = await ownedPiece(pieceId: 'pWs');
      addTearDown(b.db.closeAsync);
      const otherWs = 'ws-other';
      final otherOwner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: otherWs,
      );
      final otherPiece = ZarManufacturedPieceRecord(
        workspaceId: otherWs,
        identity: ZarAssetIdentity.manufacturedPiece('pWs'),
        pieceCount: 1,
        grossGrams: '6.000',
        nonMetalGrams: '1.000',
        netAlloyGrams: '5.000',
        fineness: '750',
        pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '5.000',
          fineness: '750',
        ),
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
      );
      expect(
        () => b.db.insertAuthorizedManufacturedCatalogRow(
          record: otherPiece,
          actorId: actor,
          trustedPermissions: otherOwner,
          boundWorkspaceId: otherWs,
        ),
        returnsNormally,
      );
      final before = durableCanonical(b.db);
      final snap = b.db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-pWs',
            actorId: actor,
            trustedPermissions: b.owner,
          )!
          .toMap();
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: b.piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-cross-ws',
          pricingSnapshotId: 'snap-pWs',
          catalogPiece: otherPiece.toMap(),
          pricingSnapshot: snap,
          idempotencyKey: 'sell-cross-ws',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);

      final open = b.repo.memoryStore.openPeriod!;
      final locked = ZarAccountingOpenPeriod(
        periodId: open.periodId,
        workspaceId: open.workspaceId,
        label: open.label,
        startsAt: open.startsAt,
        endsAt: open.endsAt,
        locked: true,
      );
      b.repo.memoryStore.periods
        ..clear()
        ..add(locked);
      b.repo.memoryStore.openPeriod = locked;
      b.db.upsertPeriod(locked);
      final beforeLock = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: b.piece.identity,
          quantity: '5.000',
          amountToman: BigInt.from(8000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-locked',
          pricingSnapshotId: 'snap-pWs',
          catalogPiece: b.db
              .loadAuthorizedManufacturedCatalogRow(
                boundWorkspaceId: ws,
                identityKey: b.piece.identity.key,
                actorId: actor,
                trustedPermissions: b.owner,
              )!
              .toMap(),
          pricingSnapshot: snap,
          idempotencyKey: 'sell-locked',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeLock);
    });

    test('disk reopen after sale+return; atomic rollback before_commit', () async {
      final dir = await Directory.systemTemp.createTemp('e2b4-reopen-');
      final path = '${dir.path}/acct.db';
      addTearDown(() async {
        try {
          await Directory(dir.path).delete(recursive: true);
        } catch (_) {}
      });

      ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
      final db = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      final live = ZarCanonicalLiveWriter(repo);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      live.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(59000000),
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
      final piece = sealedPiece(pieceId: 'pRe', n: '6.000', g: '7.000', s: '1.000');
      sealAndSnap(
        db: db,
        owner: owner,
        piece: piece,
        snapshotId: 'snap-re',
        input: weightInput(identity: piece.identity, n: '6.000'),
      );
      acquireOwned(
        live: live,
        db: db,
        owner: owner,
        piece: piece,
        snapshotId: 'snap-re',
        tradeId: 'BUY-re',
        consideration: BigInt.from(9000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final snap = db
          .loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: ws,
            snapshotId: 'snap-re',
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
        quantity: '6.000',
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-re',
        pricingSnapshotId: 'snap-re',
        catalogPiece: cat,
        pricingSnapshot: snap,
        idempotencyKey: 'sell-re',
      );
      final obl = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-re' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final dlv = live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-re',
      );
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'SELL-re' && o.isOpen && o.isRecognizedReceivable,
      );
      live.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'col-re',
      );
      live.postSaleReturn(
        originalEventId: dlv.event.eventId,
        personId: customer,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'full-return',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-re',
      );
      expect(
        repo.memoryStore.costLayerForAsset('mgold:piece:pRe')!.carryingCostToman,
        BigInt.from(9000000),
      );
      final afterReturn = durableCanonical(db);

      final beforeFail = durableCanonical(db);
      expect(
        () => live.runAtomic(
          (postOne) {
            final refund = repo.memoryStore.obligations.values.firstWhere(
              (o) =>
                  o.isOpen &&
                  o.isRecognizedPayable &&
                  o.personId == customer &&
                  o.remainingQuantity == '11000000',
            );
            postOne(
              ZarPostAccountingCommand(
                workspaceId: ws,
                idempotencyKey: 'refund-fail',
                actorId: actor,
                economicType: ZarSettlementEconomicType.payablePayment,
                effectiveAt: day.add(const Duration(minutes: 4)),
                payload: {
                  'personId': customer,
                  'cashboxId': cash,
                  'amountToman': '11000000',
                  'obligationId': refund.obligationId,
                },
              ),
            );
          },
          debugFailAt: 'before_commit',
        ),
        throwsA(anything),
      );
      repo.rehydrateFromSqlite();
      expect(durableCanonical(db), beforeFail);

      await db.closeAsync();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo2.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      repo2.bindManufacturedAuthSession(owner);
      expect(
        repo2.memoryStore.costLayerForAsset('mgold:piece:pRe')!.carryingCostToman,
        BigInt.from(9000000),
      );
      expect(
        ZarExactDecimal.parse(
          repo2.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.manufacturedPiece('pRe'),
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ).toString(),
        ZarExactDecimal.parse('6').toString(),
      );
      expect(durableCanonical(db2), afterReturn);
      await db2.closeAsync();
    });

    test('Fixture P (Quick Add) still does not require broad financial flag', () {
      // B5.3 implements Fixture P under narrow purchase/sale gates.
      expect(ZarAccountingFeatureFlags.manufacturedFinancialPostingEnabled, isFalse);
      expect(ZarAccountingFeatureFlags.manufacturedSaleReturnsEnabled, isTrue);
    });
  });
}

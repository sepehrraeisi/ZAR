import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B3 targeted integrity closures B3-R1…R6.
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  final day = DateTime.utc(2026, 12, 15, 12);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    String n = '4.000',
    String g = '5.000',
    String s = '1.000',
    String f = '750',
    String workspaceId = ws,
    String cashboxId = cash,
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cashboxId,
    );
  }

  ZarManufacturedPricingInput weightLabour({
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

  /// B3-R5: real SQLite catalog/pricing/deals + accounting slice — no null keys.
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
      'receipts': full['receipts'],
      'syncOutbox': outbox,
      'opsDeals': deals,
      'mgoldCatalogRows': [
        for (final r in catalog)
          {
            'workspace_id': r['workspace_id'],
            'identity_key': r['identity_key'],
            'payload_json': r['payload_json'],
            'sealed_at': r['sealed_at'],
            'actor_id': r['actor_id'],
          },
      ],
      'mgoldPricingRows': [
        for (final r in snaps)
          {
            'workspace_id': r['workspace_id'],
            'snapshot_id': r['snapshot_id'],
            'identity_key': r['identity_key'],
            'payload_json': r['payload_json'],
            'content_fingerprint': r['content_fingerprint'],
            'captured_at': r['captured_at'],
            'actor_id': r['actor_id'],
          },
      ],
    });
  }

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
      })> boot() async {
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
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-cash',
    );
    live.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100.000',
      carryingCostToman: BigInt.from(200000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 1)),
      idempotencyKey: 'seed-melted',
    );
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    return (db: db, repo: repo, live: live, owner: owner);
  }

  void seal({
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
      policyInput: weightLabour(
        identity: piece.identity,
        n: piece.netAlloyGrams,
      ),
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

  ZarPostingReceipt postBuy({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    String? idempotencyKey,
    Map<String, Object?>? catalogOverride,
    Map<String, Object?>? snapshotOverride,
  }) {
    final snap = db.loadAuthorizedManufacturedPricingSnapshot(
      boundWorkspaceId: ws,
      snapshotId: snapshotId,
      actorId: actor,
      trustedPermissions: owner,
    );
    final cat = db.loadAuthorizedManufacturedCatalogRow(
      boundWorkspaceId: ws,
      identityKey: piece.identity.key,
      actorId: actor,
      trustedPermissions: owner,
    );
    return live.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: day,
      tradeId: tradeId,
      idempotencyKey: idempotencyKey ?? 'agr-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: catalogOverride ?? cat?.toMap(),
      pricingSnapshot: snapshotOverride ?? snap?.toMap(),
    );
  }

  group('B3-R1 authoritative durable binding', () {
    test('fabricated / unpersisted / changed caller / corrupt / authz / replay',
        () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final before = durableCanonical(b.db);
      expect(before.contains('mgoldCatalogRows'), isTrue);

      final fabPiece = sealedPiece(pieceId: 'fab');
      final fabSnap = zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: 'fab-snap',
        sealedPiece: fabPiece,
        policyInput: weightLabour(identity: fabPiece.identity, n: '4.000'),
        actorId: actor,
        capturedAt: day,
      );
      // 1. Neither persisted
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: fabPiece.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'L-fab',
          pricingSnapshotId: 'fab-snap',
          catalogPiece: fabPiece.toMap(),
          pricingSnapshot: fabSnap.toMap(),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);

      // Persist piece only
      final pieceA = sealedPiece(pieceId: 'pA');
      b.db.insertAuthorizedManufacturedCatalogRow(
        record: pieceA,
        actorId: actor,
        trustedPermissions: b.owner,
        boundWorkspaceId: ws,
      );
      final afterCat = durableCanonical(b.db);
      // 2. Persisted piece + fabricated snapshot
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: pieceA.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'L-nosnap',
          pricingSnapshotId: 'missing-snap',
          catalogPiece: pieceA.toMap(),
          pricingSnapshot: fabSnap.toMap(),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterCat);

      // Persist authoritative snapshot for the durable piece (already catalogued).
      final snapA = zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: 'snap-A',
        sealedPiece: pieceA,
        policyInput: weightLabour(identity: pieceA.identity, n: '4.000'),
        actorId: actor,
        capturedAt: day,
      );
      b.db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snapA,
        actorId: actor,
        trustedPermissions: b.owner,
        boundWorkspaceId: ws,
      );
      final afterOk = durableCanonical(b.db);
      final realSnap = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-A',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;

      // 3. Durable piece sealed attributes changed; fabricated matching snap
      final tamperedPiece = sealedPiece(
        pieceId: 'pA',
        n: '4.500',
        g: '5.500',
        s: '1.000',
      );
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_catalog
           SET payload_json = ?
           WHERE workspace_id = ? AND identity_key = ?''',
        [jsonEncode(tamperedPiece.toMap()), ws, pieceA.identity.key],
      );
      final afterTamper = durableCanonical(b.db);
      final fabMatch = zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: 'fab-match-A',
        sealedPiece: tamperedPiece,
        policyInput: weightLabour(
          identity: tamperedPiece.identity,
          n: '4.500',
        ),
        actorId: actor,
        capturedAt: day,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: pieceA.identity,
          quantity: '4.500',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'L-seal-tamper',
          pricingSnapshotId: 'snap-A',
          catalogPiece: tamperedPiece.toMap(),
          pricingSnapshot: fabMatch.toMap(),
        ),
        throwsFormatException,
      );
      // Denial must not add financial mutations on top of the lab tamper.
      expect(durableCanonical(b.db), afterTamper);
      // Lab reset sealed catalog so later authoritative cases can proceed.
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_catalog
           SET payload_json = ?
           WHERE workspace_id = ? AND identity_key = ?''',
        [jsonEncode(pieceA.toMap()), ws, pieceA.identity.key],
      );
      expect(durableCanonical(b.db), afterOk);

      // 4. Existing snapshot ID with changed caller content
      final mutated = Map<String, Object?>.from(realSnap.toMap());
      mutated['contentFingerprint'] = 'deadbeef';
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L-mut',
          consideration: BigInt.from(12800000),
          snapshotOverride: mutated,
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterOk);

      // 7. Unauthorized actor
      b.repo.bindManufacturedAuthSession(
        ZarUserPermissionSnapshot.denied('nobody'),
      );
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L-unauth',
          consideration: BigInt.from(12800000),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterOk);
      b.repo.bindManufacturedAuthSession(b.owner);

      // 6. Foreign workspace session
      b.repo.bindManufacturedAuthSession(
        ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: 'ws-other',
        ),
      );
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L-foreign',
          consideration: BigInt.from(12800000),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterOk);
      b.repo.bindManufacturedAuthSession(b.owner);

      // 8. Valid authoritative agreement + identical replay
      final r1 = postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-L1-exact',
      );
      expect(r1.replayed, isFalse);
      final afterAgr = durableCanonical(b.db);
      final r2 = postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-L1-exact',
      );
      expect(r2.replayed, isTrue);
      expect(durableCanonical(b.db), afterAgr);

      // 9. Changed-content replay rejects
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L1',
          consideration: BigInt.from(12900000),
          idempotencyKey: 'agr-L1-exact',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterAgr);

      // 5. Corrupt durable snapshot fingerprint
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET content_fingerprint = 'corrupt'
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [ws, 'snap-A'],
      );
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L-corr',
          consideration: BigInt.from(12800000),
          idempotencyKey: 'agr-corr',
        ),
        throwsFormatException,
      );
    });
  });

  group('B3-R2 custody receipt denied', () {
    test('transferControl=false rejects with durable equality', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final pieceA = sealedPiece(pieceId: 'pA');
      seal(db: b.db, owner: b.owner, piece: pieceA, snapshotId: 'snap-A');
      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive,
      );
      final before = durableCanonical(b.db);
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '4.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          transferControl: false,
          idempotencyKey: 'cust-deny',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);
      expect(obl.isOpen, isTrue);
      expect(b.repo.memoryStore.costLayerForAsset('mgold:piece:pA'), isNull);
    });
  });

  group('B3-R3 unique tradeId + linked settlement', () {
    test('ambiguous tradeId / wrong supplier / L1 advance isolation', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA');
      final pB = sealedPiece(
        pieceId: 'pB',
        n: '6.000',
        g: '7.500',
        s: '1.500',
      );
      seal(db: b.db, owner: b.owner, piece: pA, snapshotId: 'snap-A');
      seal(db: b.db, owner: b.owner, piece: pB, snapshotId: 'snap-B');
      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      final before = durableCanonical(b.db);
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pB,
          snapshotId: 'snap-B',
          tradeId: 'L1',
          consideration: BigInt.from(19200000),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);

      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pB,
        snapshotId: 'snap-B',
        tradeId: 'L2',
        consideration: BigInt.from(19200000),
      );
      b.live.postSupplierPrepayment(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'L1',
        idempotencyKey: 'prepay-L1',
      );
      // Wrong supplier
      final beforeWrong = durableCanonical(b.db);
      expect(
        () => b.live.postSupplierPrepayment(
          personId: 'sup-other',
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 'L1',
          idempotencyKey: 'prepay-wrong',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeWrong);

      // Invalid trade identity
      expect(
        () => b.live.postSupplierPrepayment(
          personId: supplier,
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 'L-missing',
          idempotencyKey: 'prepay-miss',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeWrong);

      // Cancel L2 then reuse L2 tradeId must reject
      b.live.postAgreementCancellation(
        tradeId: 'L2',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'exec-only',
        idempotencyKey: 'cx-L2',
      );
      final beforeReuse = durableCanonical(b.db);
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pB,
          snapshotId: 'snap-B',
          tradeId: 'L2',
          consideration: BigInt.from(19200000),
          idempotencyKey: 'agr-L2-reuse',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeReuse);

      // Customer advance linked to manufactured purchase — unsupported
      expect(
        () => b.live.postCustomerAdvance(
          personId: 'cust-1',
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          tradeId: 'L1',
          idempotencyKey: 'cad-deny',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeReuse);

      // Excess prepayment beyond consideration — reject (no silent invent refund)
      expect(
        () => b.live.postSupplierPrepayment(
          personId: supplier,
          cashboxId: cash,
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          tradeId: 'L1',
          idempotencyKey: 'prepay-excess',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforeReuse);

      // Receive L1 — L1 advance applies only to L1 (not L2)
      final oblA = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive &&
            o.isOpen,
      );
      b.live.postDelivery(
        obligationId: oblA.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'dlv-L1',
      );
      final apA = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'L1' && o.isRecognizedPayable && o.isOpen,
      );
      expect(apA.remainingQuantity, '7800000');

      // Post-receipt prepayment against closed purchase line — reject
      final beforePostReceipt = durableCanonical(b.db);
      expect(
        () => b.live.postSupplierPrepayment(
          personId: supplier,
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 5)),
          tradeId: 'L1',
          idempotencyKey: 'prepay-after-receipt',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforePostReceipt);

      // Overpayment of recognized AP — reject
      expect(
        () => b.live.postPayablePayment(
          personId: supplier,
          cashboxId: cash,
          amountToman: BigInt.from(9000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 6)),
          obligationId: apA.obligationId,
          idempotencyKey: 'pay-over',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), beforePostReceipt);
    });
  });

  group('B3-R4 specific identification policy', () {
    test('non-SID jewelryCostMethod rejects; A–D layers preserved', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final pA = sealedPiece(pieceId: 'pA');
      seal(db: b.db, owner: b.owner, piece: pA, snapshotId: 'snap-A');
      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      b.repo.memoryStore.policy = ZarAccountingPolicy(
        version: b.repo.memoryStore.policy.version,
        meltedGoldCostMethod: b.repo.memoryStore.policy.meltedGoldCostMethod,
        jewelryCostMethod: 'moving_weighted_average',
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive,
      );
      final before = durableCanonical(b.db);
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '4.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-bad-policy',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);

      b.repo.memoryStore.policy = ZarAccountingPolicy.bootstrapV1;
      b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'dlv-sid',
      );
      final layer = b.repo.memoryStore.costLayerForAsset('mgold:piece:pA')!;
      expect(layer.method, 'specific_identification');
      expect(layer.carryingCostToman, BigInt.from(12800000));
    });
  });

  group('B3-R5 reopen after receipt + mid-tx rollback', () {
    test('close/reopen preserves SID receipt; fail after receipt rolls back',
        () async {
      final dir = await Directory.systemTemp.createTemp('e2b3-r5-');
      final path = '${dir.path}/acct.db';
      addTearDown(() async {
        try {
          await Directory(dir.path).delete(recursive: true);
        } catch (_) {}
      });

      ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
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
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.subtract(const Duration(days: 2)),
        idempotencyKey: 'seed-cash',
      );
      live.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100.000',
        carryingCostToman: BigInt.from(200000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.subtract(const Duration(days: 1)),
        idempotencyKey: 'seed-melted',
      );
      db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final pieceA = sealedPiece(pieceId: 'pA');
      seal(db: db, owner: owner, piece: pieceA, snapshotId: 'snap-A');
      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      live.postSupplierPrepayment(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'L1',
        idempotencyKey: 'prepay-L1',
      );
      final obl = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L1' &&
            o.direction == ZarObligationDirection.receive,
      );
      live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'dlv-L1',
      );
      final afterReceipt = durableCanonical(db);
      expect(
        repo.memoryStore.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
        BigInt.from(12800000),
      );

      // Forced failure after receipt effects in a subsequent atomic txn
      final beforeFail = durableCanonical(db);
      expect(
        () => live.runAtomic(
          (postOne) {
            final ap = repo.memoryStore.obligations.values.firstWhere(
              (o) => o.linkedTradeId == 'L1' && o.isRecognizedPayable && o.isOpen,
            );
            postOne(
              ZarPostAccountingCommand(
                workspaceId: ws,
                idempotencyKey: 'pay-fail',
                actorId: actor,
                economicType: ZarSettlementEconomicType.payablePayment,
                effectiveAt: day.add(const Duration(minutes: 3)),
                payload: {
                  'personId': supplier,
                  'cashboxId': cash,
                  'amountToman': '7800000',
                  'obligationId': ap.obligationId,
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
        ZarExactDecimal.parse(
          repo2.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.manufacturedPiece('pA'),
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ).toString(),
        ZarExactDecimal.parse('4').toString(),
      );
      expect(
        repo2.memoryStore.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
        BigInt.from(12800000),
      );
      expect(
        repo2.memoryStore.costLayerForAsset('mgold:piece:pA')!.method,
        'specific_identification',
      );
      final ap = repo2.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'L1' && o.isRecognizedPayable && o.isOpen,
      );
      expect(ap.remainingQuantity, '7800000');
      expect(durableCanonical(db2), afterReceipt);
      await db2.closeAsync();
    });
  });

  group('B3-F1 bidirectional manufactured tradeId protection', () {
    test('legacy↔manufactured L1 collisions / cancel reuse / advance isolation',
        () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final pieceA = sealedPiece(pieceId: 'pA');
      seal(db: b.db, owner: b.owner, piece: pieceA, snapshotId: 'snap-A');

      // A. Legacy purchase L1 then manufactured purchase L1 → reject
      b.live.postTradeAgreement(
        personId: supplier,
        side: 'buy',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1.000',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'L1',
        idempotencyKey: 'legacy-L1-first',
      );
      final afterLegacy = durableCanonical(b.db);
      expect(
        () => postBuy(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L1',
          consideration: BigInt.from(12800000),
          idempotencyKey: 'mgold-after-legacy',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterLegacy);

      // Use distinct manufactured L1 on a fresh trade id path for B–G:
      // cancel the legacy L1 monetary/asset pair is not required — use L1b for mgold.
      final pieceB = sealedPiece(
        pieceId: 'pB',
        n: '6.000',
        g: '7.500',
        s: '1.500',
      );
      seal(db: b.db, owner: b.owner, piece: pieceB, snapshotId: 'snap-B');
      final rMg = postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'LM1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-LM1-exact',
      );
      expect(rMg.replayed, isFalse);
      final afterMg = durableCanonical(b.db);

      // G. Exact valid replay of original LM1
      final rReplay = postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'LM1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-LM1-exact',
      );
      expect(rReplay.replayed, isTrue);
      expect(durableCanonical(b.db), afterMg);

      // B. Manufactured LM1 then legacy melted LM1 → reject
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '2.000',
          amountToman: BigInt.from(2000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 'LM1',
          idempotencyKey: 'legacy-after-mgold',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterMg);

      // C. FX / silver / coin / legacy sale with LM1 → reject
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: ZarAssetIdentity.currency('USD'),
          quantity: '10.00',
          amountToman: BigInt.from(500000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 'LM1',
          idempotencyKey: 'fx-after-mgold',
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: ZarAssetIdentity.silver(fineness: '999'),
          quantity: '5.000',
          amountToman: BigInt.from(600000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 'LM1',
          idempotencyKey: 'silver-after-mgold',
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: 'cust-1',
          side: 'sell',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '1.000',
          amountToman: BigInt.from(1500000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 'LM1',
          idempotencyKey: 'sale-after-mgold',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterMg);

      // E. Manufactured LM1 + legacy L2 same supplier → accepted
      b.live.postTradeAgreement(
        personId: supplier,
        side: 'buy',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '3.000',
        amountToman: BigInt.from(3000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'L2',
        idempotencyKey: 'legacy-L2-ok',
      );
      final afterL2 = durableCanonical(b.db);

      // F. Linked advance for manufactured LM1 cannot be applied to legacy L2
      b.live.postSupplierPrepayment(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'LM1',
        idempotencyKey: 'prepay-LM1',
      );
      final oblA = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'LM1' &&
            o.direction == ZarObligationDirection.receive &&
            o.isOpen,
      );
      b.live.postDelivery(
        obligationId: oblA.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'dlv-LM1',
      );
      final apA = b.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 'LM1' && o.isRecognizedPayable && o.isOpen,
      );
      expect(apA.remainingQuantity, '7800000');
      final moneyL2 = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L2' &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.isOpen,
      );
      expect(moneyL2.remainingQuantity, '3000000');

      // D. Cancel manufactured piece-B line then legacy reuse of that tradeId → reject
      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceB,
        snapshotId: 'snap-B',
        tradeId: 'LC1',
        consideration: BigInt.from(19200000),
        idempotencyKey: 'agr-LC1',
      );
      b.live.postAgreementCancellation(
        tradeId: 'LC1',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'exec-only',
        idempotencyKey: 'cx-LC1',
      );
      final afterCancel = durableCanonical(b.db);
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '1.000',
          amountToman: BigInt.from(900000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 7)),
          tradeId: 'LC1',
          idempotencyKey: 'legacy-reuse-cancelled',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterCancel);
      // afterL2 still distinct; ensure LM1 path did not silently mutate L2 money.
      expect(
        b.repo.memoryStore.obligations.values
            .firstWhere(
              (o) =>
                  o.linkedTradeId == 'L2' &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .remainingQuantity,
        '3000000',
      );
      expect(afterL2.contains('L2'), isTrue);
    });
  });

  group('B3-R6 financial scope denials', () {
    test('sales returns transfers opening QA SKU remain denied', () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final pieceA = sealedPiece(pieceId: 'pA');
      seal(db: b.db, owner: b.owner, piece: pieceA, snapshotId: 'snap-A');
      final before = durableCanonical(b.db);

      expect(
        () => b.live.postTradeAgreement(
          personId: 'cust-1',
          side: 'sell',
          asset: pieceA.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'sell-x',
          pricingSnapshotId: 'snap-A',
          catalogPiece: pieceA.toMap(),
          pricingSnapshot: b.db
              .loadAuthorizedManufacturedPricingSnapshot(
                boundWorkspaceId: ws,
                snapshotId: 'snap-A',
                actorId: actor,
                trustedPermissions: b.owner,
              )!
              .toMap(),
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postOpeningInventory(
          asset: pieceA.identity,
          quantity: '4.000',
          carryingCostToman: BigInt.from(12800000),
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
          asset: pieceA.identity,
          quantity: '1',
          actorId: actor,
          effectiveAt: day,
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postPurchaseReturn(
          originalEventId: 'none',
          personId: supplier,
          quantity: '4.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          reason: 'n/a',
          assetIdentityKey: pieceA.identity.key,
        ),
        throwsA(anything),
      );
      expect(
        () => b.live.postSaleReturn(
          originalEventId: 'none',
          personId: 'cust-1',
          quantity: '4.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          reason: 'n/a',
          assetIdentityKey: pieceA.identity.key,
        ),
        throwsA(anything),
      );
      final cmds = ZarFinancialCommands(writer: b.live);
      final qa = cmds.postQuickAdd(
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'qa-x',
        operation: 'خرید',
        assetLabel: 'mgold:piece:pA',
        personId: supplier,
        amount: '4.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(12800000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
      );
      expect(qa.allowed, isFalse);
      expect(qa.denialCode, 'manufactured_financial_unavailable');

      final sku = ZarAssetIdentity.manufacturedSku('sku1');
      expect(
        () => b.live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: sku,
          quantity: '2',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'sku-x',
          pricingSnapshotId: 'snap-A',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), before);

      // Bounded: genuine received manufactured piece — B4 purchase-return gate
      postBuy(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L-ret',
        consideration: BigInt.from(12800000),
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'L-ret' &&
            o.direction == ZarObligationDirection.receive,
      );
      final dlv = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-for-return-gate',
      );
      final afterReceipt = durableCanonical(b.db);
      expect(
        () => b.live.postPurchaseReturn(
          originalEventId: dlv.event.eventId,
          personId: supplier,
          quantity: '4.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          reason: 'b4-gate',
          assetIdentityKey: pieceA.identity.key,
        ),
        throwsFormatException,
      );
      expect(durableCanonical(b.db), afterReceipt);
    });
  });
}

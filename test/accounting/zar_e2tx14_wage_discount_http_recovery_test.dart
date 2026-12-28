import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-TX-14 HTTP recovery: drain, H2, lost ACK, backup, authorization.
void main() {
  const cash = 'main';
  const supplier = 'sup-f9';
  const customer = 'cust-f9';
  final day = DateTime.utc(2026, 12, 20, 12);
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-14 recovery lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-14 recovery not executed');
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedTx14ForIsolatedTests();
  });
  tearDown(() async {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    await pb?.close();
    pb = null;
  });

  ZarManufacturedPieceRecord pieceFor(String workspaceId, String pieceId) {
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: '4.000',
      fineness: '750',
      pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
        netAlloyGrams: '4.000',
        fineness: '750',
      ),
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  Future<void> seedServerPiece({
    required ZarPocketBaseClient client,
    required String workspaceId,
    required String pieceId,
    required String snapshotId,
    required String consideration,
    required Map<String, Object?> pricing,
  }) {
    const net = '4.000';
    const pure = '3.000';
    const gross = '5.000';
    const stone = '1.000';
    final identity = 'mgold:piece:$pieceId';
    return client.requestJson(
      'POST',
      '/api/zar/accounting/test/manufactured-seed',
      body: {
        'workspaceId': workspaceId,
        'identityKey': identity,
        'pieceCount': 1,
        'grossGrams': gross,
        'nonMetalGrams': stone,
        'netAlloyGrams': net,
        'fineness': '750',
        'pureMetalGrams': pure,
        'ownership': 'owned',
        'cashboxId': cash,
        'snapshotId': snapshotId,
        'sealedAttributeFingerprint': [
          identity,
          net,
          '750',
          pure,
          gross,
          stone,
          '1',
          cash,
          'owned',
          '',
        ].join('|'),
        'policyVersion': 'pp-tx14',
        'contractualConsiderationToman': consideration,
        'pricing': pricing,
        ...pricing,
      },
    );
  }

  Map<String, Object?> buyPricing() => {
    'materialRefToman': '12000000',
    'nonMetalCommercialToman': '0',
    'labourToman': '0',
    'markupToman': '0',
    'discountToman': '0',
    'preTaxCommercialToman': '12000000',
  };

  Map<String, Object?> sellPricing() => {
    'materialRefToman': '10000000',
    'nonMetalCommercialToman': '0',
    'labourToman': '1500000',
    'markupToman': '500000',
    'discountToman': '1000000',
    'preTaxCommercialToman': '11000000',
  };

  Future<
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
  >
  boot(String label) async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(
      manufacturedDev: true,
      tx14Dev: true,
    );
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2tx14-rec-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    addTearDown(db.closeAsync);
    for (final person in [supplier, customer]) {
      db.rawDatabase.execute(
        '''INSERT OR IGNORE INTO zar_people
           (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
           VALUES (?, ?, 0, 1, 1, ?)''',
        [person, person, lab.userId],
      );
    }
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: lab.userId);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: lab.userId,
      workspaceId: lab.workspaceId,
    );
    repo.bindManufacturedAuthSession(owner);
    final client = ZarPocketBaseClient(
      baseUrl: lab.baseUrl,
      requireHttps: false,
    )..authToken = lab.token;
    return (
      path: path,
      db: db,
      repo: repo,
      writer: ZarCanonicalLiveWriter(repo),
      remote: ZarPocketBaseRepository(
        client: client,
        workspaceId: lab.workspaceId,
        businessId: lab.workspaceId,
      ),
      client: client,
      owner: owner,
    );
  }

  ZarCloudOfflineRepository cloudFor({
    required ZarAccountingSqlite db,
    required ZarPersistentAccountingRepository repo,
    required ZarPocketBaseRepository remote,
  }) {
    return ZarCloudOfflineRepository(
      remote: remote,
      local: ZarLocalRepository(db.local!),
      outbox: ZarSyncOutbox(db.local!),
      accounting: db,
      onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
    );
  }

  String financialIdentity(ZarAccountingSqlite db, String workspaceId) {
    final backup = db.exportBackup(workspaceId);
    return jsonEncode({
      'events': backup['events'],
      'journals': backup['journals'],
      'lines': backup['lines'],
      'movements': backup['movements'],
      'obligations': backup['obligations'],
      'fulfilments': backup['fulfilments'],
      'receipts': backup['receipts'],
      'costBasis': backup['costBasis'],
      'accounts': backup['accounts'],
      'mgoldCatalog': backup['mgoldCatalog'],
      'mgoldPricingSnapshots': backup['mgoldPricingSnapshots'],
    });
  }

  Future<void> drain(
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
    h,
  ) async {
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await cloud.drainOutbox();
    final snap = await h.remote.fetchAccountingSnapshot();
    h.db.applyServerAccountingSnapshot(snap, workspaceId: pb!.workspaceId);
    h.repo.bindManufacturedAuthSession(h.owner);
    h.repo.rehydrateFromSqlite();
  }

  void seedLocalSnapshots({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
  }) {
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: pb!.workspaceId,
        snapshotId: 'snap-buy-P1',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.none,
          pricingPolicyVersion: 'pp-tx14',
        ),
        actorId: pb!.userId,
        capturedAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: pb!.workspaceId,
        snapshotId: 'snap-sell-P1',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        actorId: pb!.userId,
        capturedAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
  }

  BigInt accountNetCredit(ZarAccountingLedgerStore store, String code) {
    final ids = store.accounts.values
        .where((a) => a.code == code)
        .map((a) => a.accountId)
        .toSet();
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final j in store.journals.values) {
      for (final l in j.lines) {
        if (!ids.contains(l.accountId)) continue;
        credit += l.creditToman;
        debit += l.debitToman;
      }
    }
    return credit - debit;
  }

  Future<void> acquirePaid(
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
    h,
    ZarManufacturedPieceRecord piece,
  ) async {
    await seedServerPiece(
      client: h.client,
      workspaceId: pb!.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-buy-P1',
      consideration: '12000000',
      pricing: buyPricing(),
    );
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(days: 1)),
      idempotencyKey: 'tx14-rec-cash',
    );
    h.writer.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: BigInt.from(12000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(hours: 3)),
      tradeId: 'BUY-P1',
      idempotencyKey: 'tx14-rec-buy',
      pricingSnapshotId: 'snap-buy-P1',
    );
    await drain(h);
    final buyObl = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'BUY-P1' &&
          o.direction == ZarObligationDirection.receive &&
          o.assetIdentity.isManufacturedPiece &&
          o.remainingQuantity != '0',
    );
    h.writer.postDelivery(
      obligationId: buyObl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(hours: 2)),
      idempotencyKey: 'tx14-rec-dlv-buy',
    );
    await drain(h);
    final ap = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == 'BUY-P1' && o.isRecognizedPayable && o.isOpen,
    );
    h.writer.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: BigInt.from(12000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(hours: 1)),
      obligationId: ap.obligationId,
      idempotencyKey: 'tx14-rec-pay',
    );
    await drain(h);
  }

  test('TX-14 drain remap keeps 4100/4500 split and replay is exact', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('drain');
    final piece = pieceFor(pb!.workspaceId, 'P1');
    seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
    await acquirePaid(h, piece);
    await seedServerPiece(
      client: h.client,
      workspaceId: pb!.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    h.writer.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: BigInt.from(11000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: 'SELL-P1',
      idempotencyKey: 'tx14-rec-sell',
      pricingSnapshotId: 'snap-sell-P1',
    );
    await drain(h);
    expect(accountNetCredit(h.repo.memoryStore, '4100'), BigInt.zero);
    expect(accountNetCredit(h.repo.memoryStore, '4500'), BigInt.zero);
    final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'SELL-P1' &&
          o.direction == ZarObligationDirection.deliver &&
          o.assetIdentity.isManufacturedPiece &&
          o.remainingQuantity != '0',
    );
    h.writer.postDelivery(
      obligationId: sellObl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx14-rec-dlv-sell',
    );
    await drain(h);
    expect(accountNetCredit(h.repo.memoryStore, '4100'), BigInt.from(9500000));
    expect(accountNetCredit(h.repo.memoryStore, '4500'), BigInt.from(1500000));
    final events = h.repo.memoryStore.events.length;
    await drain(h);
    expect(h.repo.memoryStore.events.length, events);
    expect(accountNetCredit(h.repo.memoryStore, '4100'), BigInt.from(9500000));
    expect(accountNetCredit(h.repo.memoryStore, '4500'), BigInt.from(1500000));
  });

  test(
    'lost acknowledgement after TX-14 collection replays without extra effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      final piece = pieceFor(pb!.workspaceId, 'P1');
      seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
      await acquirePaid(h, piece);
      await seedServerPiece(
        client: h.client,
        workspaceId: pb!.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      h.writer.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'SELL-P1',
        idempotencyKey: 'tx14-ack-sell',
        pricingSnapshotId: 'snap-sell-P1',
      );
      await drain(h);
      final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-P1' &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.isManufacturedPiece &&
            o.remainingQuantity != '0',
      );
      h.writer.postDelivery(
        obligationId: sellObl.obligationId,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'tx14-ack-dlv',
      );
      await drain(h);
      final ar = h.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-P1' &&
            o.isRecognizedReceivable &&
            o.isOpen,
      );
      h.writer.postCollection(
        personId: customer,
        cashboxId: cash,
        amountToman: BigInt.from(11000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ar.obligationId,
        idempotencyKey: 'tx14-ack-col',
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterAccountingPostIdempotencyKey = 'tx14-ack-col';
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), 0);
      expect(
        accountNetCredit(h.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(h.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      final snap = await h.remote.fetchAccountingSnapshot();
      final collections =
          [
            for (final raw in (snap['events'] as List? ?? const []))
              Map<String, Object?>.from(raw as Map),
          ].where((e) {
            final data = Map<String, Object?>.from((e['data'] as Map?) ?? e);
            return '${data['idempotencyKey'] ?? e['idempotencyKey'] ?? ''}' ==
                'tx14-ack-col';
          });
      expect(collections.length, 1);
    },
  );

  test(
    'H2 distinct checkpoints recover TX-14 sale delivery without extra wage',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final stages = <String, String>{};

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
        required int Function(ZarCloudOfflineRepository cloud) remaining,
      }) async {
        final h = await boot(label);
        final piece = pieceFor(pb!.workspaceId, 'P1');
        seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
        await acquirePaid(h, piece);
        await seedServerPiece(
          client: h.client,
          workspaceId: pb!.workspaceId,
          pieceId: 'P1',
          snapshotId: 'snap-sell-P1',
          consideration: '11000000',
          pricing: sellPricing(),
        );
        h.writer.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.from(11000000),
          actorId: pb!.userId,
          effectiveAt: day,
          tradeId: 'SELL-P1',
          idempotencyKey: '$label-sell',
          pricingSnapshotId: 'snap-sell-P1',
        );
        final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.linkedTradeId == 'SELL-P1' &&
              o.direction == ZarObligationDirection.deliver &&
              o.assetIdentity.isManufacturedPiece &&
              o.remainingQuantity != '0',
        );
        h.writer.postDelivery(
          obligationId: sellObl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: '$label-dlv',
        );
        expect(
          accountNetCredit(h.repo.memoryStore, '4500'),
          BigInt.from(1500000),
        );
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expect(
          remaining(cloud),
          0,
          reason: 'H2 inject did not fire for $label',
        );
        expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
        stages[label] =
            '${sellObl.obligationId}|${await ZarSyncOutbox(h.db.local!).pendingCount()}';
        await h.db.closeAsync();
        final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        addTearDown(db2.closeAsync);
        final repo2 = ZarPersistentAccountingRepository(
          db: db2,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo2.bindManufacturedAuthSession(h.owner);
        repo2.rehydrateFromSqlite();
        cloud = cloudFor(db: db2, repo: repo2, remote: h.remote);
        await cloud.drainOutbox();
        final snap = await h.remote.fetchAccountingSnapshot();
        db2.applyServerAccountingSnapshot(snap, workspaceId: pb!.workspaceId);
        repo2.rehydrateFromSqlite();
        expect(
          accountNetCredit(repo2.memoryStore, '4100'),
          BigInt.from(9500000),
        );
        expect(
          accountNetCredit(repo2.memoryStore, '4500'),
          BigInt.from(1500000),
        );
        expect(await ZarSyncOutbox(db2.local!).pendingCount(), 0);
      }

      await checkpoint(
        label: 'pre',
        inject: (cloud) => cloud.debugFailAuthoritativePullRemaining = 1,
        remaining: (cloud) => cloud.debugFailAuthoritativePullRemaining,
      );
      await checkpoint(
        label: 'postsnap',
        inject: (cloud) =>
            cloud.debugFailAfterAuthoritativeSnapshotRemaining = 1,
        remaining: (cloud) =>
            cloud.debugFailAfterAuthoritativeSnapshotRemaining,
      );
      await checkpoint(
        label: 'postcmt',
        inject: (cloud) => cloud.debugFailAfterCommittedRemapRemaining = 1,
        remaining: (cloud) => cloud.debugFailAfterCommittedRemapRemaining,
      );
      expect(stages.keys.toSet(), {'pre', 'postsnap', 'postcmt'});
      expect(
        {
          'pre|${stages['pre']}',
          'postsnap|${stages['postsnap']}',
          'postcmt|${stages['postcmt']}',
        }.length,
        3,
      );
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test('backup restore after TX-14 cloud pull keeps wage lineage', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('bak');
    final piece = pieceFor(pb!.workspaceId, 'P1');
    seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
    await acquirePaid(h, piece);
    await seedServerPiece(
      client: h.client,
      workspaceId: pb!.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    h.writer.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: BigInt.from(11000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: 'SELL-P1',
      idempotencyKey: 'tx14-bak-sell',
      pricingSnapshotId: 'snap-sell-P1',
    );
    await drain(h);
    final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'SELL-P1' &&
          o.direction == ZarObligationDirection.deliver &&
          o.assetIdentity.isManufacturedPiece &&
          o.remainingQuantity != '0',
    );
    h.writer.postDelivery(
      obligationId: sellObl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx14-bak-dlv',
    );
    await drain(h);
    final backup = h.db.exportBackup(pb!.workspaceId);
    final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(restoredDb.closeAsync);
    restoredDb.restoreBackup(backup, targetWorkspaceId: pb!.workspaceId);
    final restored = ZarPersistentAccountingRepository(
      db: restoredDb,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: false,
    );
    restored.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
    restored.bindManufacturedAuthSession(h.owner);
    restored.rehydrateFromSqlite();
    expect(
      accountNetCredit(restored.memoryStore, '4100'),
      BigInt.from(9500000),
    );
    expect(
      accountNetCredit(restored.memoryStore, '4500'),
      BigInt.from(1500000),
    );
    expect(
      restored.memoryStore.journals.values.any(
        (j) => (j.memo ?? '').contains('tx14:1'),
      ),
      isTrue,
    );
  });

  test(
    'TX14-R2a cloud pull freezes wage downgrade with stripped memo',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r2a');
      final piece = pieceFor(pb!.workspaceId, 'P1');
      seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
      await acquirePaid(h, piece);
      await seedServerPiece(
        client: h.client,
        workspaceId: pb!.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      h.writer.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'SELL-P1',
        idempotencyKey: 'tx14-r2a-sell',
        pricingSnapshotId: 'snap-sell-P1',
      );
      await drain(h);
      final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-P1' &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.isManufacturedPiece &&
            o.remainingQuantity != '0',
      );
      h.writer.postDelivery(
        obligationId: sellObl.obligationId,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'tx14-r2a-dlv',
      );
      await drain(h);
      expect(
        accountNetCredit(h.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(h.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'tx14WageDowngradeStripMemo',
        },
      );
      final corrupted = await h.remote.fetchAccountingSnapshot();
      final before = jsonEncode(h.db.exportBackup(pb!.workspaceId));
      expect(() {
        h.db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        );
        h.repo.bindManufacturedAuthSession(h.owner);
        h.repo.rehydrateFromSqlite();
      }, throwsFormatException);
      expect(jsonEncode(h.db.exportBackup(pb!.workspaceId)), before);
    },
  );

  test('TX14-R2c cloud pull reconstructs return after memo strip', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('r2c');
    final piece = pieceFor(pb!.workspaceId, 'P1');
    seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
    await acquirePaid(h, piece);
    await seedServerPiece(
      client: h.client,
      workspaceId: pb!.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    h.writer.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: BigInt.from(11000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: 'SELL-P1',
      idempotencyKey: 'tx14-r2c-sell',
      pricingSnapshotId: 'snap-sell-P1',
    );
    await drain(h);
    final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'SELL-P1' &&
          o.direction == ZarObligationDirection.deliver &&
          o.assetIdentity.isManufacturedPiece &&
          o.remainingQuantity != '0',
    );
    final deliveryId = h.writer
        .postDelivery(
          obligationId: sellObl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'tx14-r2c-dlv',
        )
        .event
        .eventId;
    await drain(h);
    final remappedDelivery = h.repo.memoryStore.events.values.firstWhere(
      (e) =>
          e.economicType == ZarSettlementEconomicType.delivery &&
          h.repo.memoryStore.movements.values.any(
            (m) =>
                m.eventId == e.eventId && m.assetIdentity.isManufacturedPiece,
          ),
    );
    h.writer.postSaleReturn(
      originalEventId: remappedDelivery.eventId,
      personId: customer,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 2)),
      reason: 'full-return',
      assetIdentityKey: piece.identity.key,
      idempotencyKey: 'tx14-r2c-ret',
    );
    await drain(h);
    expect(
      accountNetCredit(h.repo.memoryStore, '4190'),
      BigInt.from(-11000000),
    );
    final dash = ZarManufacturedReports.dashboard(store: h.repo.memoryStore);
    expect(dash.recognizedGoodsRevenueToman, BigInt.zero);
    expect(dash.recognizedWageRevenueToman, BigInt.zero);
    await h.client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {'workspaceId': pb!.workspaceId, 'kind': 'tx14StripReturnMemo'},
    );
    final stripped = await h.remote.fetchAccountingSnapshot();
    h.db.applyServerAccountingSnapshot(stripped, workspaceId: pb!.workspaceId);
    h.repo.bindManufacturedAuthSession(h.owner);
    h.repo.rehydrateFromSqlite();
    final after = ZarManufacturedReports.dashboard(store: h.repo.memoryStore);
    expect(after.recognizedGoodsRevenueToman, BigInt.zero);
    expect(after.recognizedWageRevenueToman, BigInt.zero);
    expect(
      accountNetCredit(h.repo.memoryStore, '4190'),
      BigInt.from(-11000000),
    );
    expect(deliveryId, isNotEmpty);
  });

  test(
    'TX14-R2a-final cloud pull freezes missing booking and contradictory IDs',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> pullFreeze(String label, String kind) async {
        final h = await boot(label);
        final piece = pieceFor(pb!.workspaceId, 'P1');
        seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
        await acquirePaid(h, piece);
        await seedServerPiece(
          client: h.client,
          workspaceId: pb!.workspaceId,
          pieceId: 'P1',
          snapshotId: 'snap-sell-P1',
          consideration: '11000000',
          pricing: sellPricing(),
        );
        h.writer.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.from(11000000),
          actorId: pb!.userId,
          effectiveAt: day,
          tradeId: 'SELL-P1',
          idempotencyKey: 'tx14-$label-sell',
          pricingSnapshotId: 'snap-sell-P1',
        );
        await drain(h);
        final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.linkedTradeId == 'SELL-P1' &&
              o.direction == ZarObligationDirection.deliver &&
              o.assetIdentity.isManufacturedPiece &&
              o.remainingQuantity != '0',
        );
        h.writer.postDelivery(
          obligationId: sellObl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'tx14-$label-dlv',
        );
        await drain(h);
        expect(
          accountNetCredit(h.repo.memoryStore, '4100'),
          BigInt.from(9500000),
        );
        expect(
          accountNetCredit(h.repo.memoryStore, '4500'),
          BigInt.from(1500000),
        );
        await h.client.requestJson(
          'POST',
          '/api/zar/accounting/test/inject-corruption',
          body: {'workspaceId': pb!.workspaceId, 'kind': kind},
        );
        final corrupted = await h.remote.fetchAccountingSnapshot();
        final before = jsonEncode(h.db.exportBackup(pb!.workspaceId));
        expect(() {
          h.db.applyServerAccountingSnapshot(
            corrupted,
            workspaceId: pb!.workspaceId,
          );
          h.repo.bindManufacturedAuthSession(h.owner);
          h.repo.rehydrateFromSqlite();
        }, throwsFormatException);
        expect(jsonEncode(h.db.exportBackup(pb!.workspaceId)), before);
      }

      await pullFreeze('miss', 'tx14StripBookingKeepMemoStripped');
      await pullFreeze('eid', 'tx14BookingEventIdMismatch');
      await pullFreeze('oid', 'tx14BookingObligationIdMismatch');
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'TX14-R2a-final-c production cloud pull freezes marked lineage with incomplete snapshot',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> productionPullFreeze(String label, String kind) async {
        final h = await boot(label);
        final piece = pieceFor(pb!.workspaceId, 'P1');
        seedLocalSnapshots(db: h.db, owner: h.owner, piece: piece);
        await acquirePaid(h, piece);
        await seedServerPiece(
          client: h.client,
          workspaceId: pb!.workspaceId,
          pieceId: 'P1',
          snapshotId: 'snap-sell-P1',
          consideration: '11000000',
          pricing: sellPricing(),
        );
        h.writer.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.from(11000000),
          actorId: pb!.userId,
          effectiveAt: day,
          tradeId: 'SELL-P1',
          idempotencyKey: 'tx14-$label-sell',
          pricingSnapshotId: 'snap-sell-P1',
        );
        await drain(h);
        final sellObl = h.repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.linkedTradeId == 'SELL-P1' &&
              o.direction == ZarObligationDirection.deliver &&
              o.assetIdentity.isManufacturedPiece &&
              o.remainingQuantity != '0',
        );
        h.writer.postDelivery(
          obligationId: sellObl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'tx14-$label-dlv',
        );
        await drain(h);
        expect(
          accountNetCredit(h.repo.memoryStore, '4100'),
          BigInt.from(9500000),
        );
        expect(
          accountNetCredit(h.repo.memoryStore, '4500'),
          BigInt.from(1500000),
        );
        await h.client.requestJson(
          'POST',
          '/api/zar/accounting/test/inject-corruption',
          body: {'workspaceId': pb!.workspaceId, 'kind': kind},
        );
        final before = financialIdentity(h.db, pb!.workspaceId);
        final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        try {
          await cloud.loadCompleteSnapshot();
        } on Object {
          // Production pull may surface or swallow; durable identity must hold.
        }
        expect(financialIdentity(h.db, pb!.workspaceId), before);
        expect(cloud.accountingSyncError.value, isNotNull);
        final corrupted = await h.remote.fetchAccountingSnapshot();
        expect(() {
          h.db.applyServerAccountingSnapshot(
            corrupted,
            workspaceId: pb!.workspaceId,
          );
          h.repo.bindManufacturedAuthSession(h.owner);
          h.repo.rehydrateFromSqlite();
        }, throwsFormatException);
        expect(financialIdentity(h.db, pb!.workspaceId), before);

        final deliveryId = h.repo.memoryStore.events.values
            .firstWhere((e) => e.idempotencyKey == 'tx14-$label-dlv')
            .eventId;
        h.db.rawDatabase.execute(
          "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
          [deliveryId],
        );
        final rows = h.db.rawDatabase.select(
          'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
          [deliveryId],
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${rows.first['payload_json']}') as Map,
        );
        payload.remove('tx14Booking');
        h.db.rawDatabase.execute(
          'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
          [jsonEncode(payload), deliveryId],
        );
        if (kind == 'tx14StripBookingMemoMissingSnapshot') {
          h.db.rawDatabase.execute(
            'DELETE FROM zar_acct_mgold_pricing_snapshots WHERE snapshot_id = ?',
            ['snap-sell-P1'],
          );
        } else {
          final oblRows = h.db.rawDatabase.select(
            "SELECT obligation_id, payload_json FROM zar_acct_obligations WHERE remaining_quantity = '0'",
          );
          for (final row in oblRows) {
            final oblPayload = Map<String, Object?>.from(
              jsonDecode('${row['payload_json']}') as Map,
            );
            if ('${oblPayload['tx14Version'] ?? ''}' != 'tx14-dev-v1') {
              continue;
            }
            oblPayload['pricingSnapshotId'] = 'snap-tx14-mismatch';
            h.db.rawDatabase.execute(
              'UPDATE zar_acct_obligations SET payload_json = ? WHERE obligation_id = ?',
              [jsonEncode(oblPayload), row['obligation_id']],
            );
          }
        }
        final mutated = h.db.exportBackup(pb!.workspaceId);
        final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
        addTearDown(restoredDb.closeAsync);
        expect(
          () => restoredDb.restoreBackup(
            mutated,
            targetWorkspaceId: pb!.workspaceId,
          ),
          throwsFormatException,
        );
        expect(
          restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
          isEmpty,
        );
      }

      await productionPullFreeze(
        'snapmiss',
        'tx14StripBookingMemoMissingSnapshot',
      );
      await productionPullFreeze(
        'snapmis',
        'tx14StripBookingMemoMismatchedSnapshot',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('unauthorized and foreign workspace posts fail closed', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(
      manufacturedDev: true,
      tx14Dev: true,
    );
    final anon = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    await expectLater(
      anon.requestJson(
        'POST',
        '/api/zar/accounting/post',
        body: {
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx14-anon',
          'economicType': 'contribution',
          'effectiveAt': day.toIso8601String(),
          'payload': {'cashboxId': 'main', 'amountToman': '1000'},
        },
      ),
      throwsA(anything),
    );
    final ws2 = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['sup-ws2', 'cust-ws2'],
    );
    final foreign = ZarPocketBaseRepository(
      client: ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
        ..authToken = ws2.token,
      workspaceId: pb!.workspaceId,
      businessId: pb!.workspaceId,
    );
    await expectLater(foreign.fetchAccountingSnapshot(), throwsA(anything));
    await expectLater(
      foreign.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx14-foreign',
        'economicType': 'contribution',
        'effectiveAt': day.toIso8601String(),
        'payload': {'cashboxId': 'main', 'amountToman': '1000'},
      }),
      throwsA(anything),
    );
  });
}

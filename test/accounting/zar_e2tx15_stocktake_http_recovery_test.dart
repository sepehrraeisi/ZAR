import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/local/zar_accounting_outbox.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-TX-15 recovery: drain, lost ACK, reopen, backup, corruption pull.
void main() {
  const cash = 'vitrine-1';
  final openingAt = DateTime.utc(2026, 12, 28, 8);
  final cutoff = DateTime.utc(2026, 12, 28, 10);
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-15 recovery lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-15 recovery not executed');
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableStocktakeCaptureForIsolatedTests();
  });
  tearDown(() async {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    await pb?.close();
    pb = null;
  });

  String financialIdentity(ZarAccountingSqlite db, String workspaceId) {
    final backup = db.exportBackup(workspaceId);
    Object? canonicalize(Object? value) {
      if (value is Map) {
        final keys = value.keys.map((k) => '$k').toList()..sort();
        return {for (final k in keys) k: canonicalize(value[k])};
      }
      if (value is List) {
        final items = [for (final item in value) canonicalize(item)];
        items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
        return items;
      }
      if (value is String && value.startsWith('{')) {
        try {
          return canonicalize(jsonDecode(value));
        } on FormatException {
          return value;
        }
      }
      return value;
    }

    return jsonEncode(
      canonicalize({
        'events': backup['events'],
        'journals': backup['journals'],
        'lines': backup['lines'],
        'movements': backup['movements'],
        'obligations': backup['obligations'],
        'fulfilments': backup['fulfilments'],
        'receipts': backup['receipts'],
        'costBasis': backup['costBasis'],
        'accounts': backup['accounts'],
      }),
    );
  }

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
    pb = await ZarE2c5DisposablePocketBase.start(tx15Dev: true);
    final lab = pb!;
    final client = ZarPocketBaseClient(
      baseUrl: lab.baseUrl,
      requireHttps: false,
    )..authToken = lab.token;
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_cashboxes',
        'id': cash,
        'workspaceId': lab.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'tx15-rec-cashbox-$label-seed',
        'data': {
          'id': cash,
          'name': cash,
          'archived': false,
          'createdAt': openingAt.toIso8601String(),
          'updatedAt': openingAt.toIso8601String(),
          'createdBy': lab.userId,
        },
      },
    );
    final dir = await Directory.systemTemp.createTemp('e2tx15-rec-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    addTearDown(db.closeAsync);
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
    final writer = ZarCanonicalLiveWriter(repo);
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: lab.userId,
      effectiveAt: openingAt,
      idempotencyKey: 'tx15-rec-cash',
    );
    writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '75.000',
      carryingCostToman: BigInt.from(1500000000),
      cashboxId: cash,
      actorId: lab.userId,
      effectiveAt: openingAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx15-rec-open',
    );
    return (
      path: path,
      db: db,
      repo: repo,
      writer: writer,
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
    await cloud.loadCompleteSnapshot();
    h.repo.rehydrateFromSqlite();
  }

  ZarStocktakeCaptureRequest request({
    required String workspaceId,
    required String actorId,
    String key = 'tx15-rec-a',
  }) {
    return ZarStocktakeCaptureRequest(
      workspaceId: workspaceId,
      cashboxId: cash,
      assetIdentityKey: 'gold:750',
      unit: 'gram',
      ownership: ZarOwnershipKind.owned,
      cutoffAt: cutoff,
      observedQuantity: '74.500',
      reason: 'شمارش ویترین',
      actorId: actorId,
      idempotencyKey: key,
      recordedAt: cutoff.add(const Duration(minutes: 5)),
      effectScope: ZarAccountingEffectScope.confirmed,
    );
  }

  test(
    'lost acknowledgement replays one observation and zero financial effect',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterStocktakeObserveIdempotencyKey = 'tx15-rec-a';
      await cloud.drainOutbox();
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(h.repo.listStocktakeObservations(), hasLength(1));
      expect(
        ZarExactDecimal.parse(
          h.repo.listStocktakeObservations().single.bookQuantity,
        ).toString(),
        '75',
      );
      expect(financialIdentity(h.db, pb!.workspaceId), before);
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), 0);
      final snap = await h.remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List).length, 1);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'backup restore and SQLite reopen preserve historical observation',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('restore');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      h.writer.postTradeAgreement(
        personId: 'cust-f9',
        side: 'sell',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1.000',
        amountToman: BigInt.from(25000000),
        actorId: pb!.userId,
        effectiveAt: cutoff.add(const Duration(hours: 1)),
        tradeId: 'tx15-rec-sale',
        idempotencyKey: 'tx15-rec-sale',
      );
      final goldLeg = h.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'tx15-rec-sale' &&
            o.assetIdentity.key == 'gold:750',
      );
      h.writer.postDelivery(
        obligationId: goldLeg.obligationId,
        quantity: '1.000',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: cutoff.add(const Duration(hours: 1, minutes: 1)),
        idempotencyKey: 'tx15-rec-dlv',
      );
      await drain(h);
      final backup = h.db.exportBackup(pb!.workspaceId);
      h.db.restoreBackup(backup, targetWorkspaceId: pb!.workspaceId);
      h.repo.rehydrateFromSqlite();
      final restored = h.repo.listStocktakeObservations().single;
      expect(restored.cutoffAt, cutoff);
      expect(ZarExactDecimal.parse(restored.bookQuantity).toString(), '75');
      expect(
        ZarExactDecimal.parse(restored.observedQuantity).toString(),
        '74.5',
      );
      expect(
        ZarExactDecimal.parseSigned(restored.difference).toString(),
        '-0.5',
      );
      expect(restored.cashboxId, cash);
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.gold(fineness: '750'),
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '74',
      );
      await h.db.closeAsync();
      final reopened = await ZarAccountingSqlite.openUnifiedFile(h.path);
      addTearDown(reopened.closeAsync);
      final repo2 = ZarPersistentAccountingRepository(
        db: reopened,
        workspaceId: pb!.workspaceId,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      final again = repo2.listStocktakeObservations().single;
      expect(ZarExactDecimal.parse(again.bookQuantity).toString(), '75');
      expect(ZarExactDecimal.parseSigned(again.difference).toString(), '-0.5');
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('corrupted observation snapshot cannot become authoritative', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('corrupt');
    await drain(h);
    await h.repo.recordStocktakeCapture(
      request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    await drain(h);
    final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
    final beforeObs = h.repo.listStocktakeObservations().single;
    final snap = await h.remote.fetchAccountingSnapshot();
    final rows = [
      for (final raw in snap['stocktakeObservations'] as List)
        Map<String, Object?>.from(raw as Map),
    ];
    final rawData = rows.first['data'];
    final data = rawData is Map
        ? Map<String, Object?>.from(rawData)
        : Map<String, Object?>.from(rows.first);
    data['difference'] = '9.999';
    data['assetIdentityKey'] = 'gold:740';
    rows.first['data'] = data;
    snap['stocktakeObservations'] = rows;
    expect(
      () => h.db.applyServerAccountingSnapshot(
        snap,
        workspaceId: pb!.workspaceId,
      ),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
    final after = h.repo.listStocktakeObservations().single;
    expect(after.difference, beforeObs.difference);
    expect(after.assetIdentityKey, 'gold:750');
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R3 production loadCompleteSnapshot keeps acknowledged observation',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('pull');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(h.repo.listStocktakeObservations(), hasLength(1));
      expect(
        h.repo.listStocktakeObservations().single.assetIdentityKey,
        'gold:750',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R3 omitted acknowledged observation fails closed on production pull',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('omit');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      final rows = snap['stocktakeObservations'] as List;
      expect(rows, isNotEmpty);
      final observationId = '${(rows.first as Map)['id']}';
      final dbPath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
      final labDb = sqlite3.open(dbPath);
      try {
        labDb.execute(
          'DELETE FROM zar_accounting_stocktake_observations WHERE id = ?',
          [observationId],
        );
      } finally {
        labDb.close();
      }
      final omitted = await h.remote.fetchAccountingSnapshot();
      expect((omitted['stocktakeObservations'] as List?) ?? const [], isEmpty);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
      expect(h.repo.listStocktakeObservations(), hasLength(1));
      expect(
        h.repo.listStocktakeObservations().single.assetIdentityKey,
        'gold:750',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R3 identity-only production snapshot corruption fails closed',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('idonly');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      final rows = [
        for (final raw in snap['stocktakeObservations'] as List)
          Map<String, Object?>.from(raw as Map),
      ];
      final data = Map<String, Object?>.from(rows.first['data'] as Map);
      data['assetIdentityKey'] = 'gold:740';
      rows.first['data'] = data;
      snap['stocktakeObservations'] = rows;
      expect(
        () => h.db.applyServerAccountingSnapshot(
          snap,
          workspaceId: pb!.workspaceId,
        ),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
      expect(
        h.repo.listStocktakeObservations().single.assetIdentityKey,
        'gold:750',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('R4 stranded observation recovers outbox after reopen', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('strand');
    await drain(h);
    final before = financialIdentity(h.db, pb!.workspaceId);
    final recorded = await h.repo.recordStocktakeCapture(
      request: request(
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        key: 'tx15-strand-a',
      ),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    h.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    expect(h.repo.listStocktakeObservations(), hasLength(1));
    await h.db.closeAsync();
    final reopened = await ZarAccountingSqlite.openUnifiedFile(h.path);
    addTearDown(reopened.closeAsync);
    final repo2 = ZarPersistentAccountingRepository(
      db: reopened,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: true,
    );
    repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
    expect(repo2.listStocktakeObservations(), hasLength(1));
    expect(
      reopened.rawDatabase
          .select(
            "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE entity_type = 'stocktake_observation'",
          )
          .first['c'],
      1,
    );
    final remote = h.remote;
    final cloud = ZarCloudOfflineRepository(
      remote: remote,
      local: ZarLocalRepository(reopened.local!),
      outbox: ZarSyncOutbox(reopened.local!),
      accounting: reopened,
      onAccountingSnapshotApplied: repo2.rehydrateFromSqlite,
    );
    await cloud.drainOutbox();
    await cloud.loadCompleteSnapshot();
    repo2.rehydrateFromSqlite();
    expect(repo2.listStocktakeObservations(), hasLength(1));
    expect(
      repo2.listStocktakeObservations().single.observationId,
      recorded.observationId,
    );
    expect(financialIdentity(reopened, pb!.workspaceId), before);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R4 ACK then interrupted outbox removal recovers one observation',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ackrm');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-ack-rm',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterStocktakeAckIdempotencyKey = 'tx15-ack-rm';
      await cloud.drainOutbox();
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(h.repo.listStocktakeObservations(), hasLength(1));
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), 0);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('R4 effectScope-only same key conflict is rejected', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('scope');
    await drain(h);
    await h.repo.recordStocktakeCapture(
      request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: ZarStocktakeCaptureRequest(
          workspaceId: pb!.workspaceId,
          cashboxId: cash,
          assetIdentityKey: 'gold:750',
          unit: 'gram',
          ownership: ZarOwnershipKind.owned,
          cutoffAt: cutoff,
          observedQuantity: '74.500',
          reason: 'شمارش ویترین',
          actorId: pb!.userId,
          idempotencyKey: 'tx15-rec-a',
          recordedAt: cutoff.add(const Duration(minutes: 5)),
          effectScope: ZarAccountingEffectScope.operational,
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    expect(
      h.repo.listStocktakeObservations().single.effectScope,
      ZarAccountingEffectScope.confirmed.name,
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R4 stocktake key does not overwrite unrelated financial outbox',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('collide');
      await drain(h);
      const collide = 'tx15-collide-financial-key';
      await ZarSyncOutbox(h.db.local!).enqueue(
        entityType: ZarAccountingOutbox.entityType,
        entityId: 'evt-collide',
        op: 'post',
        payload: {
          'syncUnit': 'accounting_event',
          'command': {'idempotencyKey': collide},
        },
        baseRevision: 1,
        idempotencyKey: collide,
      );
      await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: collide,
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final rows = h.db.rawDatabase.select(
        'SELECT id, entity_type FROM zar_sync_outbox_entries',
      );
      expect(
        rows.any(
          (r) =>
              '${r['id']}' == collide &&
              '${r['entity_type']}' == ZarAccountingOutbox.entityType,
        ),
        isTrue,
      );
      expect(
        rows.any((r) => '${r['entity_type']}' == 'stocktake_observation'),
        isTrue,
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  Future<Map<String, Object?>> completeAckMap(
    ZarStocktakeObservation local,
  ) async {
    final recordedAt = DateTime.now().toUtc();
    return {
      ...local.toMap(),
      'syncStatus': ZarAccountingLedgerStore.syncAcknowledged,
      'recordedAt': recordedAt.toIso8601String(),
      'authoritySeal': ZarStocktakeCapture.authoritySealFor(
        observationId: local.observationId,
        payloadFingerprint: local.payloadFingerprint,
        recordedAt: recordedAt,
      ),
    };
  }

  Future<void> postServer(
    ZarPocketBaseRepository remote, {
    required String key,
    required String type,
    required Map<String, Object?> payload,
    DateTime? at,
  }) {
    return remote.syncAccountingPost({
      'workspaceId': remote.workspaceId,
      'idempotencyKey': key,
      'economicType': type,
      'effectiveAt': (at ?? openingAt).toIso8601String(),
      'payload': payload,
    });
  }

  Future<void> expectDrainRejected({
    required ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
    h,
    required Map<String, Object?> observation,
  }) async {
    final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
    final before = h.repo.listStocktakeObservations().single;
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    cloud.debugStocktakeObserveResponseOverride = {
      'replayed': false,
      'observation': observation,
    };
    await cloud.drainOutbox();
    h.repo.rehydrateFromSqlite();
    expect(
      h.repo.listStocktakeObservations().single.syncStatus,
      isNot(ZarAccountingLedgerStore.syncAcknowledged),
    );
    expect(
      h.repo.listStocktakeObservations().single.observationId,
      before.observationId,
    );
    expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
    expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
  }

  test('R4 incomplete observe response does not ACK or drop outbox', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('badack');
    await drain(h);
    await h.repo.recordStocktakeCapture(
      request: request(
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        key: 'tx15-bad-ack',
      ),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    cloud.debugStocktakeObserveResponseOverride = {'replayed': false};
    await cloud.drainOutbox();
    expect(
      h.repo.listStocktakeObservations().single.syncStatus,
      isNot(ZarAccountingLedgerStore.syncAcknowledged),
    );
    expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R4a production drain rejects incomplete and contradictory ACK maps',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> withPending(
        String label,
        Future<void> Function(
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
          ZarStocktakeObservation local,
        )
        body,
      ) async {
        final h = await boot(label);
        await drain(h);
        await h.repo.recordStocktakeCapture(
          request: request(
            workspaceId: pb!.workspaceId,
            actorId: pb!.userId,
            key: 'tx15-r4a-$label',
          ),
          permissions: h.owner,
          knownCashboxIds: {cash},
        );
        await body(h, h.repo.listStocktakeObservations().single);
      }

      await withPending('partial', (h, local) async {
        await expectDrainRejected(
          h: h,
          observation: {
            'workspaceId': local.workspaceId,
            'cashboxId': local.cashboxId,
            'assetIdentityKey': local.assetIdentityKey,
            'idempotencyKey': local.idempotencyKey,
            'effectScope': local.effectScope,
            'observedQuantity': local.observedQuantity,
            'bookQuantity': local.bookQuantity,
            'difference': local.difference,
          },
        );
      });
      await withPending('own', (h, local) async {
        final map = await completeAckMap(local);
        map['ownership'] = 'consignment';
        await expectDrainRejected(h: h, observation: map);
      });
      await withPending('cut', (h, local) async {
        final map = await completeAckMap(local);
        map['cutoffAt'] = cutoff
            .add(const Duration(hours: 1))
            .toIso8601String();
        await expectDrainRejected(h: h, observation: map);
      });
      await withPending('oid', (h, local) async {
        final map = await completeAckMap(local);
        map['observationId'] = 'stk0000000000000000000000000000';
        await expectDrainRejected(h: h, observation: map);
      });
      await withPending('fp', (h, local) async {
        final map = await completeAckMap(local);
        map['payloadFingerprint'] = '0' * 64;
        await expectDrainRejected(h: h, observation: map);
      });
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );

  test('R4a contradictory stocktake outbox payload fails closed', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('outbox');
    await drain(h);
    final recorded = await h.repo.recordStocktakeCapture(
      request: request(
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        key: 'tx15-outbox-mismatch',
      ),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    final outboxId = ZarStocktakeCapture.outboxIdFor(
      workspaceId: recorded.workspaceId,
      idempotencyKey: recorded.idempotencyKey,
    );
    h.db.rawDatabase.execute(
      'UPDATE zar_sync_outbox_entries SET payload_json = ? WHERE id = ?',
      [
        jsonEncode({
          'syncUnit': 'stocktake_observation',
          'observation': {...recorded.toMap(), 'observedQuantity': '1'},
        }),
        outboxId,
      ],
    );
    expect(
      () => h.repo.recoverStrandedStocktakeObservations(),
      throwsFormatException,
    );
    expect(
      ZarExactDecimal.parse(
        h.repo.listStocktakeObservations().single.observedQuantity,
      ).toString(),
      '74.5',
    );
    expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('R3a production pull rejects replaced observation IDs', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('idr3a');
    await drain(h);
    await h.repo.recordStocktakeCapture(
      request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    await drain(h);
    final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
    final original = h.repo.listStocktakeObservations().single;
    final snap = await h.remote.fetchAccountingSnapshot();
    final rows = [
      for (final raw in snap['stocktakeObservations'] as List)
        Map<String, Object?>.from(raw as Map),
    ];
    final data = Map<String, Object?>.from(rows.first['data'] as Map);
    final serverId = '${rows.first['id']}';
    const fakeId = 'stk0000000000000000000000000000';
    data['observationId'] = fakeId;
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        'UPDATE zar_accounting_stocktake_observations SET id = ?, data = ? WHERE id = ?',
        [fakeId, jsonEncode(data), serverId],
      );
      final mutated = labDb.select(
        'SELECT id FROM zar_accounting_stocktake_observations',
      );
      expect(mutated, isNotEmpty);
      expect('${mutated.first['id']}', fakeId);
    } finally {
      labDb.close();
    }
    await expectLater(
      h.remote.fetchAccountingSnapshot(),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await cloud.loadCompleteSnapshot();
    expect(cloud.accountingSyncError.value, isNotNull);
    h.repo.rehydrateFromSqlite();
    expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
    expect(
      h.repo.listStocktakeObservations().single.observationId,
      original.observationId,
    );
    expect(
      h.repo.listStocktakeObservations().single.observationId,
      isNot(fakeId),
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('R3a production pull freezes mutated authoritative recordedAt', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('recr3a');
    await drain(h);
    await h.repo.recordStocktakeCapture(
      request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
      permissions: h.owner,
      knownCashboxIds: {cash},
    );
    await drain(h);
    final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
    final original = h.repo.listStocktakeObservations().single;
    final snap = await h.remote.fetchAccountingSnapshot();
    final rows = [
      for (final raw in snap['stocktakeObservations'] as List)
        Map<String, Object?>.from(raw as Map),
    ];
    final data = Map<String, Object?>.from(rows.first['data'] as Map);
    final serverId = '${rows.first['id']}';
    data['recordedAt'] = cutoff.add(const Duration(days: 1)).toIso8601String();
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        'UPDATE zar_accounting_stocktake_observations SET data = ? WHERE id = ?',
        [jsonEncode(data), serverId],
      );
    } finally {
      labDb.close();
    }
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await cloud.loadCompleteSnapshot();
    expect(cloud.accountingSyncError.value, isNotNull);
    h.repo.rehydrateFromSqlite();
    expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
    expect(
      h.repo.listStocktakeObservations().single.recordedAt.toUtc(),
      original.recordedAt.toUtc(),
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R3a later backdated movement preserves sealed observation on pull and restore',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('hist');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(workspaceId: pb!.workspaceId, actorId: pb!.userId),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '25.000',
        carryingCostToman: BigInt.from(500000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: cutoff.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'tx15-rec-later-25',
      );
      await drain(h);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      final pulled = h.repo.listStocktakeObservations().single;
      expect(ZarExactDecimal.parse(pulled.bookQuantity).toString(), '75');
      expect(ZarExactDecimal.parseSigned(pulled.difference).toString(), '-0.5');
      final backup = h.db.exportBackup(pb!.workspaceId);
      h.db.restoreBackup(backup, targetWorkspaceId: pb!.workspaceId);
      h.repo.rehydrateFromSqlite();
      expect(
        ZarExactDecimal.parse(
          h.repo.listStocktakeObservations().single.bookQuantity,
        ).toString(),
        '75',
      );
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'R3a-final first ACK accepts different local and server recording times',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('times');
      await drain(h);
      final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r3af-times',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final provisional = recorded.recordedAt.toUtc();
      await drain(h);
      final acknowledged = h.repo.listStocktakeObservations().single;
      expect(
        acknowledged.syncStatus,
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      expect(acknowledged.authoritySeal, isNotEmpty);
      expect(
        acknowledged.authoritySeal,
        ZarStocktakeCapture.authoritySealFor(
          observationId: acknowledged.observationId,
          payloadFingerprint: acknowledged.payloadFingerprint,
          recordedAt: acknowledged.recordedAt,
        ),
      );
      expect(acknowledged.recordedAt.toUtc(), isNot(provisional));
      expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R3a-final fresh production pull rejects mutated authoritative recordedAt',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('freshpull');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r3af-fresh',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      await drain(h);
      final original = h.repo.listStocktakeObservations().single;
      final snap = await h.remote.fetchAccountingSnapshot();
      final rows = [
        for (final raw in snap['stocktakeObservations'] as List)
          Map<String, Object?>.from(raw as Map),
      ];
      final data = Map<String, Object?>.from(rows.first['data'] as Map);
      final originalSeal = '${data['authoritySeal'] ?? ''}';
      data['recordedAt'] = '2030-01-01T00:00:00.000Z';
      final dbPath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
      final labDb = sqlite3.open(dbPath);
      try {
        labDb.execute(
          'UPDATE zar_accounting_stocktake_observations SET data = ? WHERE id = ?',
          [jsonEncode(data), '${rows.first['id']}'],
        );
      } finally {
        labDb.close();
      }
      final dir = await Directory.systemTemp.createTemp('e2tx15-fresh-pull-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final freshPath = '${dir.path}${Platform.pathSeparator}fresh.sqlite';
      final freshDb = await ZarAccountingSqlite.openUnifiedFile(freshPath);
      addTearDown(freshDb.closeAsync);
      final freshRepo = ZarPersistentAccountingRepository(
        db: freshDb,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      freshRepo.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      final cloud = cloudFor(db: freshDb, repo: freshRepo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      freshRepo.rehydrateFromSqlite();
      expect(freshRepo.listStocktakeObservations(), isEmpty);
      final labDb2 = sqlite3.open(dbPath);
      try {
        final stored = labDb2.select(
          'SELECT data FROM zar_accounting_stocktake_observations WHERE id = ?',
          ['${rows.first['id']}'],
        );
        final storedData = jsonDecode('${stored.first['data']}') as Map;
        expect('${storedData['authoritySeal']}', originalSeal);
        expect('${storedData['observationId']}', original.observationId);
      } finally {
        labDb2.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'R3a-final interrupted ACK replay with contradictory recordedAt is rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('acktime');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r3af-ack',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterStocktakeAckIdempotencyKey = 'tx15-r3af-ack';
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final acknowledged = h.repo.listStocktakeObservations().single;
      expect(
        acknowledged.syncStatus,
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
      final mutatedAt = DateTime.utc(2030, 1, 1);
      cloud.debugStocktakeObserveResponseOverride = {
        'replayed': true,
        'observation': {
          ...acknowledged.toMap(),
          'syncStatus': ZarAccountingLedgerStore.syncAcknowledged,
          'recordedAt': mutatedAt.toIso8601String(),
          'authoritySeal': ZarStocktakeCapture.authoritySealFor(
            observationId: acknowledged.observationId,
            payloadFingerprint: acknowledged.payloadFingerprint,
            recordedAt: mutatedAt,
          ),
        },
      };
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final after = h.repo.listStocktakeObservations().single;
      expect(after.syncStatus, ZarAccountingLedgerStore.syncAcknowledged);
      expect(after.recordedAt.toUtc(), acknowledged.recordedAt.toUtc());
      expect(after.authoritySeal, acknowledged.authoritySeal);
      expect(after.observationId, acknowledged.observationId);
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a-final pending observation rejects equal-quantity different capture basis',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('basisb');
      await drain(h);
      await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r4af-b',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final pending = h.repo.listStocktakeObservations().single;
      expect(
        pending.syncStatus,
        isNot(ZarAccountingLedgerStore.syncAcknowledged),
      );
      await postServer(
        h.remote,
        key: 'tx15-r4af-b-plus',
        type: 'openingInventory',
        payload: {
          'assetIdentityKey': 'gold:750',
          'quantity': '25.000',
          'carryingCostToman': '500000000',
          'cashboxId': cash,
        },
        at: cutoff.subtract(const Duration(minutes: 3)),
      );
      await postServer(
        h.remote,
        key: 'tx15-r4af-b-sale',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'gold:750',
          'quantity': '25.000',
          'amountToman': '625000000',
          'tradeId': 'tx15-r4af-b-sale',
        },
        at: cutoff.subtract(const Duration(minutes: 2)),
      );
      final mid = await h.remote.fetchAccountingSnapshot();
      String? obligationId;
      for (final raw in (mid['obligations'] as List)) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['linkedTradeId'] ?? ''}' == 'tx15-r4af-b-sale') {
          obligationId = '${map['id']}';
        }
      }
      expect(obligationId, isNotNull);
      await postServer(
        h.remote,
        key: 'tx15-r4af-b-dlv',
        type: 'delivery',
        payload: {
          'obligationId': obligationId,
          'quantity': '25.000',
          'cashboxId': cash,
          'transferControl': true,
        },
        at: cutoff.subtract(const Duration(minutes: 1)),
      );
      final beforeServerObs =
          ((await h.remote.fetchAccountingSnapshot())['stocktakeObservations']
                  as List)
              .length;
      final beforeLocalFinancial = financialIdentity(h.db, pb!.workspaceId);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final after = h.repo.listStocktakeObservations().single;
      expect(
        after.syncStatus,
        isNot(ZarAccountingLedgerStore.syncAcknowledged),
      );
      expect(after.observationId, pending.observationId);
      expect(after.payloadFingerprint, pending.payloadFingerprint);
      expect(jsonEncode(after.captureBasis), jsonEncode(pending.captureBasis));
      final held = h.db.rawDatabase.select(
        "SELECT id, status, last_error FROM zar_sync_outbox_entries WHERE entity_type = 'stocktake_observation'",
      );
      expect(held, isNotEmpty);
      expect(
        held.any(
          (row) =>
              '${row['status']}' == 'pending' ||
              '${row['status']}' == 'parked' ||
              '${row['status']}' == 'rejected' ||
              '${row['status']}' == 'conflict',
        ),
        isTrue,
      );
      expect(
        '${held.first['last_error']}'.toLowerCase(),
        contains('capture basis'),
      );
      expect(financialIdentity(h.db, pb!.workspaceId), beforeLocalFinancial);
      final snap = await h.remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List).length, beforeServerObs);
      expect((snap['stocktakeObservations'] as List), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'R4a-final captureBasis-only outbox mutation fails closed before reuse',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('basisd');
      await drain(h);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r4af-d',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final outboxId = ZarStocktakeCapture.outboxIdFor(
        workspaceId: recorded.workspaceId,
        idempotencyKey: recorded.idempotencyKey,
      );
      h.db.rawDatabase.execute(
        'UPDATE zar_sync_outbox_entries SET payload_json = ? WHERE id = ?',
        [
          jsonEncode({
            'syncUnit': 'stocktake_observation',
            'observation': {
              ...recorded.toMap(),
              'captureBasis': ['key-other'],
            },
          }),
          outboxId,
        ],
      );
      expect(
        () => h.repo.recoverStrandedStocktakeObservations(),
        throwsFormatException,
      );
      expect(
        h.repo.listStocktakeObservations().single.payloadFingerprint,
        recorded.payloadFingerprint,
      );
      expect(
        jsonEncode(h.repo.listStocktakeObservations().single.captureBasis),
        jsonEncode(recorded.captureBasis),
      );
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a-final production drain rejects captureBasis-only outbox corruption',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('basise');
      await drain(h);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          key: 'tx15-r4af-e',
        ),
        permissions: h.owner,
        knownCashboxIds: {cash},
      );
      final beforeFinancial = financialIdentity(h.db, pb!.workspaceId);
      final outboxId = ZarStocktakeCapture.outboxIdFor(
        workspaceId: recorded.workspaceId,
        idempotencyKey: recorded.idempotencyKey,
      );
      h.db.rawDatabase.execute(
        'UPDATE zar_sync_outbox_entries SET payload_json = ? WHERE id = ?',
        [
          jsonEncode({
            'syncUnit': 'stocktake_observation',
            'observation': {
              ...recorded.toMap(),
              'captureBasis': ['key-other'],
            },
          }),
          outboxId,
        ],
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.drainOutbox();
      expect(() => h.repo.rehydrateFromSqlite(), throwsFormatException);
      expect(
        h.db.listStocktakeObservations(pb!.workspaceId).single.syncStatus,
        isNot(ZarAccountingLedgerStore.syncAcknowledged),
      );
      expect(
        h.db.listStocktakeObservations(pb!.workspaceId).single.observationId,
        recorded.observationId,
      );
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), greaterThan(0));
      expect(financialIdentity(h.db, pb!.workspaceId), beforeFinancial);
      final snap = await h.remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List), isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'H2 accounting event checkpoints are not the stocktake command path',
    () {
      // Stocktake is not an accounting_event post, so event H2 checkpoints
      // (before/after journal, movement, receipt) are not reached. The durable
      // recovery boundary for this command is local persist + outbox drain +
      // exact-key replay, exercised by the lost-acknowledgement witness.
      expect('stocktake_observation', isNot(ZarAccountingOutbox.entityType));
    },
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-C5 F9 — real HTTP compound recovery. Independent oracle:
/// 4 fresh events; remaining native gold deliver obligation 10; duplicates 0.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 21, 10);
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  setUpAll(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDownAll(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  Future<void> startIsolatedLab() async {
    await pb?.close();
    pb = null;
    if (ZarE2c5DisposablePocketBase.findBinary() == null) {
      if (requireLive()) {
        fail('PocketBase binary required for F9 HTTP recovery');
      }
      return;
    }
    pb = await ZarE2c5DisposablePocketBase.start();
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase F9 lab was not started');
    }
    markTestSkipped('PocketBase binary absent; F9 HTTP recovery not executed');
  }

  ZarWorkspaceCapabilities meltedCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.meltedGold},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [ZarAssetIdentity.gold(fineness: '750')],
      defaultTradingAssetKey: 'gold:750',
      displayOrderKeys: const ['gold:750'],
    ),
  );

  Future<
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarMeltedLotRepository lots,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
    })
  >
  boot(String label) async {
    await startIsolatedLab();
    if (pb == null) {
      throw StateError('PocketBase F9 lab was not started');
    }
    addTearDown(() async {
      await pb?.close();
      pb = null;
    });
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2c5-f9-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, meltedCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: lab.userId);
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
    );
    final client = ZarPocketBaseClient(
      baseUrl: lab.baseUrl,
      requireHttps: false,
    );
    client.authToken = lab.token;
    final remote = ZarPocketBaseRepository(
      client: client,
      workspaceId: lab.workspaceId,
      businessId: lab.workspaceId,
    );
    return (
      path: path,
      db: db,
      repo: repo,
      cmds: cmds,
      writer: writer,
      lots: ZarMeltedLotRepository(db, workspaceId: lab.workspaceId),
      remote: remote,
      client: client,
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

  ZarUserPermissionSnapshot owner() => ZarUserPermissionSnapshot.localOwner(
    userId: pb!.userId,
    workspaceId: pb!.workspaceId,
  );

  String goldObl(ZarPostingReceipt receipt) => receipt.obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == 'gold:750')
      .obligationId;

  String goldDeliverRemain(ZarPersistentAccountingRepository repo) {
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != 'cust-f9') continue;
      if (o.assetIdentity.key != 'gold:750') continue;
      if (o.direction != ZarObligationDirection.deliver) continue;
      if (!o.isOpen) continue;
      return o.remainingQuantity;
    }
    return '0';
  }

  String executoryTomanRemain(ZarPersistentAccountingRepository repo) {
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != 'cust-f9') continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (!o.isOpen) continue;
      return o.remainingQuantity;
    }
    return '0';
  }

  String cashQty(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      );

  Future<int> pendingCount(ZarAccountingSqlite db) =>
      ZarSyncOutbox(db.local!).pendingCount();

  Future<List<Map<String, Object?>>> serverEvents(
    ZarPocketBaseRepository remote,
  ) async {
    final snap = await remote.fetchAccountingSnapshot();
    return [
      for (final raw in (snap['events'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ];
  }

  Future<void> seedAndDrainOpening({
    required ZarCanonicalLiveWriter writer,
    required ZarCloudOfflineRepository cloud,
    required ZarPersistentAccountingRepository repo,
    required ZarPocketBaseRepository remote,
    required String key,
  }) async {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: key,
    );
    await cloud.drainOutbox();
    repo.rehydrateFromSqlite();
    expect(await pendingCount(repo.db), 0);
  }

  Future<void> postF9Compound({
    required dynamic h,
    required String lotId,
    required String prefix,
  }) async {
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: pb!.workspaceId,
        lotId: lotId,
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '100',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: pb!.userId,
        createdAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner(),
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-b',
      idempotencyKey: '$prefix-ba',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: goldObl(buy.value!),
      quantity: '100',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: '$prefix-bd',
      meltedLotId: lotId,
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      cashboxId: cash,
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: '$prefix-bp',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'cust-f9',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: '$prefix-s',
      idempotencyKey: '$prefix-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
  }

  Future<void> replayF9Commands({
    required dynamic h,
    required String lotId,
    required String prefix,
  }) async {
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-b',
      idempotencyKey: '$prefix-ba',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: goldObl(buy.value!),
      quantity: '100',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: '$prefix-bd',
      meltedLotId: lotId,
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final payRows = h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_events WHERE idempotency_key = ?',
      ['$prefix-bp'],
    );
    final payPayload = Map<String, Object?>.from(
      jsonDecode('${payRows.single['payload_json']}') as Map,
    );
    final remappedPayObl = '${payPayload['obligationId'] ?? ''}'.trim();
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      cashboxId: cash,
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: '$prefix-bp',
      obligationId: remappedPayObl.isEmpty ? null : remappedPayObl,
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'cust-f9',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: '$prefix-s',
      idempotencyKey: '$prefix-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
  }

  Future<void> expectF9Recovered({
    required ZarPersistentAccountingRepository repo,
    required ZarAccountingSqlite db,
    required ZarPocketBaseRepository remote,
    required String lotId,
    required int setupServerEvents,
  }) async {
    repo.rehydrateFromSqlite();
    expect(goldDeliverRemain(repo), '10');
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '100',
    );
    expect(
      repo.memoryStore.costLayerForAsset('gold:750')?.carryingCostToman,
      BigInt.from(1000000000),
    );
    expect(cashQty(repo), '0');
    expect(await pendingCount(db), 0);
    expect(db.loadMeltedLotBindings(pb!.workspaceId), isNotEmpty);
    expect(repo.meltedLotRemainingGrams(lotId), '100');
    expect(executoryTomanRemain(repo), '100000000');
    final events = await serverEvents(remote);
    expect(events.length, setupServerEvents + 4);
    final keys = {for (final e in events) '${e['idempotencyKey'] ?? ''}'};
    expect(keys.length, events.length);
    final localByKey = {
      for (final e in repo.memoryStore.events.values) e.idempotencyKey: e,
    };
    for (final raw in events) {
      final key = '${raw['idempotencyKey'] ?? ''}';
      if (key.isEmpty) continue;
      final local = localByKey[key];
      expect(local, isNotNull, reason: 'missing local event $key');
      expect(
        local!.payloadFingerprint,
        '${raw['payloadFingerprint'] ?? ''}',
        reason: 'fingerprint drift for $key',
      );
    }
    final snap = await remote.fetchAccountingSnapshot();
    expect('${snap['workspaceId'] ?? ''}', pb!.workspaceId);
    expect(snap['complete'] == false, isFalse);
    var goldMove = ZarExactDecimal.parse('0');
    final serverGoldMoves = <String>[];
    for (final raw in (snap['movements'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final key = '${data['assetIdentityKey'] ?? ''}';
      if (!key.startsWith('gold:')) continue;
      final qty = '${data['quantityDelta'] ?? '0'}';
      serverGoldMoves.add(qty);
      goldMove = goldMove.add(ZarExactDecimal.parseSigned(qty));
    }
    expect(
      ZarObligationScope.quantitiesEqual(goldMove.toString(), '100'),
      isTrue,
    );
    expect(
      serverGoldMoves.any((q) => ZarObligationScope.quantitiesEqual(q, '100')),
      isTrue,
    );
    final localGoldMoves = [
      for (final m in repo.memoryStore.movements.values)
        if (m.assetIdentity.key.startsWith('gold:')) m.quantityDelta,
    ];
    expect(localGoldMoves.length, serverGoldMoves.length);
    for (final qty in serverGoldMoves) {
      expect(
        localGoldMoves.any((lq) => ZarObligationScope.quantitiesEqual(lq, qty)),
        isTrue,
      );
    }
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '100',
    );
  }

  test(
    'F9 real HTTP compound drain remaps native gold obligation remaining 10',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ok');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await seedAndDrainOpening(
        writer: h.writer,
        cloud: cloud,
        repo: h.repo,
        remote: h.remote,
        key: 'f9-open-ok',
      );
      final setupEvents = (await serverEvents(h.remote)).length;
      await postF9Compound(h: h, lotId: 'lotF9', prefix: 'f9ok');
      expect(await pendingCount(h.db), 4);
      expect((await serverEvents(h.remote)).length, setupEvents);
      expect(goldDeliverRemain(h.repo), '10');
      expect(executoryTomanRemain(h.repo), '100000000');
      final localObl = h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.personId == 'cust-f9' &&
                o.assetIdentity.key == 'gold:750' &&
                o.isOpen,
          )
          .obligationId;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      await expectF9Recovered(
        repo: h.repo,
        db: h.db,
        remote: h.remote,
        lotId: 'lotF9',
        setupServerEvents: setupEvents,
      );
      final remapped = h.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.personId == 'cust-f9' &&
            o.assetIdentity.key == 'gold:750' &&
            o.isOpen,
      );
      expect(remapped.remainingQuantity, '10');
      expect(remapped.obligationId, isNot(localObl));
      expect(remapped.assetIdentity.key, 'gold:750');
      final afterFirst = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expect(goldDeliverRemain(h.repo), '10');
      await replayF9Commands(h: h, lotId: 'lotF9', prefix: 'f9ok');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expect(goldDeliverRemain(h.repo), '10');
      expect(executoryTomanRemain(h.repo), '100000000');
      expect(h.repo.memoryStore.events.length, greaterThanOrEqualTo(4));

      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      expect(goldDeliverRemain(repo2), '10');
      expect(repo2.meltedLotRemainingGrams('lotF9'), '100');
      expect(db2.loadMeltedLotBindings(pb!.workspaceId).single.lotId, 'lotF9');
      final cloud2 = cloudFor(db: db2, repo: repo2, remote: h.remote);
      await cloud2.loadCompleteSnapshot();
      repo2.rehydrateFromSqlite();
      expect(goldDeliverRemain(repo2), '10');
      expect((await serverEvents(h.remote)).length, afterFirst);
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'F9 H2 pre-snapshot / post-snapshot / post-committed checkpoints',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
      }) async {
        final h = await boot(label);
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await seedAndDrainOpening(
          writer: h.writer,
          cloud: cloud,
          repo: h.repo,
          remote: h.remote,
          key: 'f9-open-$label',
        );
        final setupEvents = (await serverEvents(h.remote)).length;
        await postF9Compound(h: h, lotId: 'lot-$label', prefix: label);
        expect(await pendingCount(h.db), 4);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expect(goldDeliverRemain(h.repo), '10');
        expect(executoryTomanRemain(h.repo), '100000000');
        expect(await pendingCount(h.db), 3);
        final mid = await serverEvents(h.remote);
        expect(mid.length, setupEvents + 2);
        final midKeys = {for (final e in mid) '${e['idempotencyKey'] ?? ''}'};
        expect(midKeys.contains('$label-ba'), isTrue);
        expect(midKeys.contains('$label-sa'), isTrue);
        expect(midKeys.contains('$label-bd'), isFalse);
        expect(midKeys.contains('$label-bp'), isFalse);
        final interrupted = await ZarSyncOutbox(h.db.local!).pending(limit: 50);
        expect(
          {for (final row in interrupted) row.id},
          {'$label-ba', '$label-bd', '$label-bp'},
        );
        expect(
          interrupted.every((row) => row.status == ZarSyncOutbox.statusPending),
          isTrue,
        );
        final localEvents = {
          for (final r in h.db.rawDatabase.select(
            'SELECT idempotency_key, economic_type, payload_fingerprint, sync_status, payload_json FROM zar_acct_events',
          ))
            '${r['idempotency_key']}': r,
        };
        expect(localEvents['$label-ba']!['sync_status'], 'acknowledged');
        expect(localEvents['$label-sa']!['sync_status'], 'acknowledged');
        expect(localEvents['$label-bd']!['sync_status'], 'provisional');
        expect(localEvents['$label-bp']!['sync_status'], 'provisional');
        for (final key in [
          '$label-ba',
          '$label-bd',
          '$label-bp',
          '$label-sa',
        ]) {
          expect(
            '${localEvents[key]!['payload_fingerprint'] ?? ''}'.length,
            greaterThan(16),
          );
        }
        final deliveryPayload = Map<String, Object?>.from(
          jsonDecode('${localEvents['$label-bd']!['payload_json']}') as Map,
        );
        final deliveryObl = '${deliveryPayload['obligationId'] ?? ''}'.trim();
        expect(deliveryObl, isNotEmpty);
        if (label == 'pre') {
          expect(deliveryObl.startsWith('tob-'), isTrue);
          final goldFul = h.db.rawDatabase.select(
            '''SELECT quantity FROM zar_acct_obligation_fulfilments
               WHERE quantity = ?''',
            ['100'],
          );
          expect(goldFul, isNotEmpty);
        }
        if (label == 'postcmt') {
          expect(deliveryObl.startsWith('tob-'), isFalse);
        }
        h.db.close();
        final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        final repo2 = ZarPersistentAccountingRepository(
          db: db2,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo2.rehydrateFromSqlite();
        cloud = cloudFor(db: db2, repo: repo2, remote: h.remote);
        await cloud.drainOutbox();
        await expectF9Recovered(
          repo: repo2,
          db: db2,
          remote: h.remote,
          lotId: 'lot-$label',
          setupServerEvents: setupEvents,
        );
        db2.close();
      }

      await checkpoint(
        label: 'pre',
        inject: (cloud) => cloud.debugFailAuthoritativePullRemaining = 1,
      );
      await checkpoint(
        label: 'postsnap',
        inject: (cloud) =>
            cloud.debugFailAfterAuthoritativeSnapshotRemaining = 1,
      );
      await checkpoint(
        label: 'postcmt',
        inject: (cloud) => cloud.debugFailAfterCommittedRemapRemaining = 1,
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'F9 interrupted acknowledgement recovers without duplicate accounting',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await seedAndDrainOpening(
        writer: h.writer,
        cloud: cloud,
        repo: h.repo,
        remote: h.remote,
        key: 'f9-open-ack',
      );
      final setupEvents = (await serverEvents(h.remote)).length;
      await postF9Compound(h: h, lotId: 'lotAck', prefix: 'ack');
      expect(await pendingCount(h.db), 4);
      cloud.debugFailAfterAccountingPostRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final midEvents = await serverEvents(h.remote);
      expect(midEvents.length, setupEvents + 2);
      expect(midEvents.any((e) => e['idempotencyKey'] == 'ack-ba'), isTrue);
      expect(midEvents.any((e) => e['idempotencyKey'] == 'ack-sa'), isTrue);
      expect(midEvents.any((e) => e['idempotencyKey'] == 'ack-bd'), isFalse);
      expect(await pendingCount(h.db), greaterThanOrEqualTo(3));
      final ackBuy = h.db.rawDatabase.select(
        'SELECT sync_status, payload_fingerprint FROM zar_acct_events WHERE idempotency_key = ?',
        ['ack-ba'],
      );
      expect(ackBuy.single['sync_status'], isNot('acknowledged'));
      expect('${ackBuy.single['payload_fingerprint']}'.length, greaterThan(16));
      expect(goldDeliverRemain(h.repo), '10');
      expect(executoryTomanRemain(h.repo), '100000000');
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      final cloud2 = cloudFor(db: db2, repo: repo2, remote: h.remote);
      await cloud2.drainOutbox();
      await cloud2.loadCompleteSnapshot();
      repo2.rehydrateFromSqlite();
      await expectF9Recovered(
        repo: repo2,
        db: db2,
        remote: h.remote,
        lotId: 'lotAck',
        setupServerEvents: setupEvents,
      );
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'F9 unrelated traffic advances while C3 remap recovers; negatives freeze',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('neg');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await seedAndDrainOpening(
        writer: h.writer,
        cloud: cloud,
        repo: h.repo,
        remote: h.remote,
        key: 'f9-open-neg',
      );
      final setupEvents = (await serverEvents(h.remote)).length;
      await postF9Compound(h: h, lotId: 'lotNeg', prefix: 'f9neg');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(2500),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'f9-unrelated',
      );
      cloud.debugFailAuthoritativePullRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final afterInterrupt = await serverEvents(h.remote);
      expect(
        afterInterrupt.any((e) => e['idempotencyKey'] == 'f9-unrelated'),
        isTrue,
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(goldDeliverRemain(h.repo), '10');
      expect(h.repo.meltedLotRemainingGrams('lotNeg'), '100');
      expect(await pendingCount(h.db), 0);
      expect((await serverEvents(h.remote)).length, setupEvents + 5);

      final snap = await h.remote.fetchAccountingSnapshot();
      expect(
        () => h.db.applyServerAccountingSnapshot({
          ...snap,
          'workspaceId': 'ws-foreign',
        }, workspaceId: pb!.workspaceId),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expect(goldDeliverRemain(h.repo), '10');

      final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
      final movements = [
        for (final raw in (corrupted['movements'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      expect(movements, isNotEmpty);
      final goldIndex = movements.indexWhere((m) {
        final data = Map<String, Object?>.from((m['data'] as Map?) ?? const {});
        return '${data['assetIdentityKey'] ?? ''}'.startsWith('gold:');
      });
      expect(goldIndex, isNonNegative);
      final first = Map<String, Object?>.from(movements[goldIndex]);
      final data = Map<String, Object?>.from(first['data'] as Map);
      data['quantityDelta'] = '999';
      first['data'] = data;
      first['id'] = 'mov-corrupt';
      corrupted['movements'] = [
        for (var i = 0; i < movements.length; i++)
          if (i == goldIndex) first else movements[i],
      ];
      expect(
        () => h.db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        ),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expect(goldDeliverRemain(h.repo), '10');
      expect(h.repo.meltedLotRemainingGrams('lotNeg'), '100');
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'C5 real HTTP bound sale, return and settlement persist and recover',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('c3http');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await seedAndDrainOpening(
        writer: h.writer,
        cloud: cloud,
        repo: h.repo,
        remote: h.remote,
        key: 'c3http-open',
      );
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: pb!.workspaceId,
          lotId: 'lotC3Http',
          economicAssetKey: 'gold:750',
          observationalAlloyGrams: '100',
          declaredFineness: '750',
          ownership: ZarOwnershipKind.owned,
          cashboxId: cash,
          actorId: pb!.userId,
          createdAt: day,
        ),
        actorId: pb!.userId,
        trustedPermissions: owner(),
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'c3http-b',
        idempotencyKey: 'c3http-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: goldObl(buy.value!),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'c3http-bd',
        meltedLotId: 'lotC3Http',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final pay = h.cmds.postPayment(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3http-bp',
      );
      expect(pay.allowed, isTrue, reason: pay.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'c3http-s',
        idempotencyKey: 'c3http-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: goldObl(sell.value!),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'c3http-sd',
        meltedLotId: 'lotC3Http',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final collect = h.cmds.postCollection(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'c3http-col',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: pay.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'payablePayment'},
          eventId: pay.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: collect.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'collection'},
          eventId: collect.value!.event.eventId,
        ),
        isFalse,
      );
      final ret = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        originalEventId: sdlv.value!.event.eventId,
        personId: 'cust-f9',
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'برگشت فروش C5 HTTP',
        idempotencyKey: 'c3http-ret',
        meltedLotId: 'lotC3Http',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      final pendingBefore = await pendingCount(h.db);
      expect(pendingBefore > 0, isTrue);
      final setupEvents = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final after = (await serverEvents(h.remote)).length;
      expect(after, greaterThan(setupEvents));
      expect(await pendingCount(h.db), 0);
      expect(h.db.loadMeltedLotBindings(pb!.workspaceId), isNotEmpty);
      expect(h.repo.meltedLotRemainingGrams('lotC3Http'), '100');
      final httpSnap = await h.remote.fetchAccountingSnapshot();
      var httpGold = ZarExactDecimal.parse('0');
      final signedMoves = <String>[];
      for (final raw in (httpSnap['movements'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from(
          (row['data'] as Map?) ?? const {},
        );
        if (!'${data['assetIdentityKey'] ?? ''}'.startsWith('gold:')) continue;
        final qty = '${data['quantityDelta'] ?? ''}';
        signedMoves.add(qty);
        httpGold = httpGold.add(ZarExactDecimal.parseSigned(qty));
      }
      expect(
        ZarObligationScope.quantitiesEqual(httpGold.toString(), '100'),
        isTrue,
      );
      expect(
        signedMoves.any((q) => ZarObligationScope.quantitiesEqual(q, '-10')),
        isTrue,
      );
      expect(
        signedMoves.any((q) => ZarObligationScope.quantitiesEqual(q, '10')),
        isTrue,
      );
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      final cloud2 = cloudFor(db: db2, repo: repo2, remote: h.remote);
      await cloud2.loadCompleteSnapshot();
      repo2.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, after);
      expect(repo2.meltedLotRemainingGrams('lotC3Http'), '100');
      expect(db2.loadMeltedLotBindings(pb!.workspaceId), isNotEmpty);
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'C5 real HTTP clean linked-trade settlements drain remap and recover',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('c3clean');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await seedAndDrainOpening(
        writer: h.writer,
        cloud: cloud,
        repo: h.repo,
        remote: h.remote,
        key: 'c3clean-open',
      );
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: pb!.workspaceId,
          lotId: 'lotC3Clean',
          economicAssetKey: 'gold:750',
          observationalAlloyGrams: '8',
          declaredFineness: '750',
          ownership: ZarOwnershipKind.owned,
          cashboxId: cash,
          actorId: pb!.userId,
          createdAt: day,
        ),
        actorId: pb!.userId,
        trustedPermissions: owner(),
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'c3clean-b',
        idempotencyKey: 'c3clean-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: goldObl(buy.value!),
        quantity: '8',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'c3clean-bd',
        meltedLotId: 'lotC3Clean',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final pay = h.cmds.postPayment(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        cashboxId: cash,
        amountToman: BigInt.from(80000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3clean-bp',
      );
      expect(pay.allowed, isTrue, reason: pay.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'c3clean-s',
        idempotencyKey: 'c3clean-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: goldObl(sell.value!),
        quantity: '5',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'c3clean-sd',
        meltedLotId: 'lotC3Clean',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final collect = h.cmds.postCollection(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'c3clean-sc',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: pay.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'payablePayment'},
          eventId: pay.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: collect.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'collection'},
          eventId: collect.value!.event.eventId,
        ),
        isFalse,
      );
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      Map httpEvent(String key) => h.db.rawDatabase.select(
        'SELECT event_id, sync_status FROM zar_acct_events WHERE idempotency_key = ?',
        [key],
      ).single;
      final payRow = httpEvent('c3clean-bp');
      final collectRow = httpEvent('c3clean-sc');
      expect(payRow['sync_status'], ZarAccountingLedgerStore.syncAcknowledged);
      expect(
        collectRow['sync_status'],
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      expect('${payRow['event_id']}', isNot(pay.value!.event.eventId));
      expect('${collectRow['event_id']}', isNot(collect.value!.event.eventId));
      final serverKeys = {
        for (final e in await serverEvents(h.remote))
          '${e['idempotencyKey'] ?? ''}',
      };
      expect(serverKeys.contains('c3clean-bp'), isTrue);
      expect(serverKeys.contains('c3clean-sc'), isTrue);
      final fulfilments = h.db.rawDatabase.select(
        'SELECT event_id FROM zar_acct_obligation_fulfilments',
      );
      expect(
        fulfilments.any((f) => f['event_id'] == payRow['event_id']),
        isTrue,
      );
      expect(
        fulfilments.any((f) => f['event_id'] == collectRow['event_id']),
        isTrue,
      );
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: '${payRow['event_id']}',
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'payablePayment'},
          eventId: '${payRow['event_id']}',
        ),
        isFalse,
      );
      expect(
        h.db.eventIsC4Held(
          workspaceId: pb!.workspaceId,
          eventId: '${collectRow['event_id']}',
        ),
        isFalse,
      );
      expect(
        cloud.debugIsC4HeldAccountingCommand(
          command: const {'economicType': 'collection'},
          eventId: '${collectRow['event_id']}',
        ),
        isFalse,
      );
      expect(
        h.repo.memoryStore.obligations.values
            .where(
              (o) =>
                  o.personId == 'sup-f9' &&
                  o.assetIdentity.key == 'currency:TOMAN' &&
                  o.isOpen,
            )
            .fold<String>('0', (_, o) => o.remainingQuantity),
        '0',
      );
      expect(
        h.repo.memoryStore.obligations.values
            .where(
              (o) =>
                  o.personId == 'cust-f9' &&
                  o.assetIdentity.key == 'currency:TOMAN' &&
                  o.isOpen,
            )
            .fold<String>('0', (_, o) => o.remainingQuantity),
        '0',
      );
      expect(cashQty(h.repo), '970000000');
      expect(h.repo.meltedLotRemainingGrams('lotC3Clean'), '3');
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      final cloud2 = cloudFor(db: db2, repo: repo2, remote: h.remote);
      await cloud2.loadCompleteSnapshot();
      repo2.rehydrateFromSqlite();
      expect(await pendingCount(db2), 0);
      expect(cashQty(repo2), '970000000');
      expect(repo2.meltedLotRemainingGrams('lotC3Clean'), '3');
      expect(
        db2.rawDatabase.select(
          'SELECT sync_status FROM zar_acct_events WHERE idempotency_key = ?',
          ['c3clean-bp'],
        ).single['sync_status'],
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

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
    final events = await serverEvents(remote);
    expect(events.length, setupServerEvents + 4);
    final keys = {for (final e in events) '${e['idempotencyKey'] ?? ''}'};
    expect(keys.length, events.length);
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
        expect(await pendingCount(h.db) > 0, isTrue);
        final interrupted = await ZarSyncOutbox(h.db.local!).pending(limit: 50);
        expect(interrupted.any((row) => row.id.startsWith(label)), isTrue);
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
}

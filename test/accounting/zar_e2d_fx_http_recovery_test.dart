import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_fx_five_path_queries.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-D real HTTP recovery. Independent T05 oracle after drain/remap:
/// USD 600, cash 44,000,000, carrying 60,000,000, duplicates 0.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 22, 10);
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  setUpAll(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDownAll(ZarAccountingFeatureFlags.resetToSafeDefaults);

  Future<void> startIsolatedLab() async {
    await pb?.close();
    pb = null;
    if (ZarE2c5DisposablePocketBase.findBinary() == null) {
      if (requireLive()) {
        fail('PocketBase binary required for E2-D HTTP recovery');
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
      fail('PocketBase E2-D lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-D HTTP recovery not executed');
  }

  ZarWorkspaceCapabilities usdCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [ZarAssetIdentity.currency('USD')],
      defaultTradingAssetKey: 'currency:USD',
      displayOrderKeys: const ['currency:USD'],
    ),
  );

  Future<
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
    })
  >
  boot(String label) async {
    await startIsolatedLab();
    if (pb == null) {
      throw StateError('PocketBase E2-D lab was not started');
    }
    addTearDown(() async {
      await pb?.close();
      pb = null;
    });
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2d-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, usdCaps().toMap());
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
      remote: remote,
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

  String fxObl(ZarPostingReceipt receipt, ZarObligationDirection dir) => receipt
      .obligationsCreated
      .firstWhere(
        (o) =>
            o.assetIdentity.key == 'currency:USD' && o.direction == dir,
      )
      .obligationId;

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

  Future<void> postT05({
    required dynamic h,
    required String prefix,
  }) async {
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: '$prefix-cash',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: fxObl(buy.value!, ZarObligationDirection.receive),
      quantity: '1000',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: '$prefix-bd',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final ap = h.repo.memoryStore.obligations.values.singleWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: pb!.userId,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: '$prefix-bp',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'cust-f9',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: '$prefix-sell',
      idempotencyKey: '$prefix-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: fxObl(sell.value!, ZarObligationDirection.deliver),
      quantity: '400',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(44000000),
      idempotencyKey: '$prefix-sd',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
  }

  void expectT05(ZarPersistentAccountingRepository repo) {
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '600',
    );
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '44000000',
    );
    expect(
      repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
      BigInt.from(60000000),
    );
    final snap = const ZarFxFivePathQueries().project(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      actorId: pb!.userId,
      cashboxId: cash,
      usdOnlyWorkspace: true,
    );
    expect(snap.managerialMarginToman, BigInt.from(4000000));
    expect(snap.fxAllocatedCogsToman, BigInt.from(40000000));
  }

  test(
    'T05 HTTP drain remaps native USD identity and replay adds zero',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t05');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postT05(h: h, prefix: 't05');
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '600',
      );
      expect(await pendingCount(h.db), greaterThan(0));
      final localUsdObl = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'currency:USD')
          .map((o) => o.obligationId)
          .toSet();
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expectT05(h.repo);
      final remapped = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'currency:USD')
          .toList();
      expect(remapped, isNotEmpty);
      expect(
        remapped.every((o) => o.assetIdentity.key == 'currency:USD'),
        isTrue,
      );
      expect(
        remapped.any((o) => localUsdObl.contains(o.obligationId)),
        isFalse,
      );
      final snap = await h.remote.fetchAccountingSnapshot();
      expect('${snap['workspaceId'] ?? ''}', pb!.workspaceId);
      expect(snap['complete'] == false, isFalse);
      final serverByKey = {
        for (final raw in (snap['events'] as List? ?? const []))
          '${(raw as Map)['idempotencyKey'] ?? ''}': Map<String, Object?>.from(
            raw,
          ),
      };
      for (final r in h.db.rawDatabase.select(
        'SELECT idempotency_key, payload_fingerprint FROM zar_acct_events',
      )) {
        final key = '${r['idempotency_key'] ?? ''}';
        final server = serverByKey[key];
        expect(server, isNotNull, reason: 'missing server event $key');
        expect(
          '${server!['payloadFingerprint'] ?? ''}',
          '${r['payload_fingerprint'] ?? ''}',
          reason: 'fingerprint drift for $key',
        );
      }
      var usdMove = '0';
      for (final raw in (snap['movements'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
        if ('${data['assetIdentityKey'] ?? ''}' != 'currency:USD') continue;
        usdMove = (ZarExactDecimal.parseSigned(usdMove).add(
          ZarExactDecimal.parseSigned('${data['quantityDelta'] ?? '0'}'),
        )).toString();
      }
      expect(usdMove, '600');
      final afterFirst = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterFirst);
      await postT05(h: h, prefix: 't05');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expectT05(h.repo);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'E2-D H2 pre-snapshot / post-snapshot / post-committed checkpoints',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
      }) async {
        final h = await boot(label);
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await postT05(h: h, prefix: label);
        expectT05(h.repo);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expectT05(h.repo);
        expect(await pendingCount(h.db), greaterThan(0));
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
        repo2.rehydrateFromSqlite();
        expectT05(repo2);
        expect(await pendingCount(db2), 0);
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
    'E2-D interrupted acknowledgement recovers without duplicate T05 effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postT05(h: h, prefix: 'ack');
      cloud.debugFailAfterAccountingPostRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectT05(h.repo);
      expect(await pendingCount(h.db), greaterThan(0));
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
      expectT05(repo2);
      expect(await pendingCount(db2), 0);
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'malformed snapshot rejected and T05 durable state preserved',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('mal');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postT05(h: h, prefix: 'mal');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectT05(h.repo);
      final snap = await h.remote.fetchAccountingSnapshot();
      expect(
        () => h.db.applyServerAccountingSnapshot({
          ...snap,
          'workspaceId': 'ws-foreign',
        }, workspaceId: pb!.workspaceId),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expectT05(h.repo);

      final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
      final movements = [
        for (final raw in (corrupted['movements'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      expect(movements, isNotEmpty);
      final usdIndex = movements.indexWhere((m) {
        final data = Map<String, Object?>.from((m['data'] as Map?) ?? const {});
        return '${data['assetIdentityKey'] ?? ''}' == 'currency:USD';
      });
      expect(usdIndex, isNonNegative);
      final first = Map<String, Object?>.from(movements[usdIndex]);
      final data = Map<String, Object?>.from(first['data'] as Map);
      data['quantityDelta'] = '999';
      first['data'] = data;
      first['id'] = 'mov-corrupt';
      corrupted['movements'] = [
        for (var i = 0; i < movements.length; i++)
          if (i == usdIndex) first else movements[i],
      ];
      expect(
        () => h.db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        ),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expectT05(h.repo);

      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        idempotencyKey: 'unrelated-cash',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '600',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '44001000',
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

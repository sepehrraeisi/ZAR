import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_coin_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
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

/// E2-E real HTTP recovery. Independent T05-style coin oracle after drain:
/// Emami 6, carrying 300,000,000, 1420 journals, duplicates 0.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 23, 10);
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
        fail('PocketBase binary required for E2-E HTTP recovery');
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
      fail('PocketBase E2-E lab was not started');
    }
    markTestSkipped(
      'PocketBase binary absent; E2-E HTTP recovery not executed',
    );
  }

  ZarCoinType emamiType() => ZarCoinType(
    id: 'emami',
    name: 'امامی',
    category: ZarCoinCategory.official,
    defaultWeightGrams: '8.133',
    defaultFineness: '900',
    defaultPricingMethod: ZarCoinPricingMethod.perPiece,
    createdAt: day,
    updatedAt: day,
  );

  ZarCoinType baharType() => ZarCoinType(
    id: 'bahar-old',
    name: 'بهار آزادی طرح قدیم',
    category: ZarCoinCategory.official,
    defaultWeightGrams: '8.133',
    defaultFineness: '900',
    defaultPricingMethod: ZarCoinPricingMethod.perPiece,
    createdAt: day,
    updatedAt: day,
  );

  ZarWorkspaceCapabilities coinCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.coinsBars},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        ZarAssetIdentity.coin('emami'),
        ZarAssetIdentity.coin('bahar-old'),
      ],
      defaultTradingAssetKey: 'coin:emami',
      displayOrderKeys: const ['coin:emami', 'coin:bahar-old'],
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
  openLocal(
    String label, {
    bool startLab = false,
    bool seedCatalog = true,
  }) async {
    if (startLab) await startIsolatedLab();
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2e-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, coinCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: lab.userId);
    for (final pid in const ['sup-f9', 'cust-f9']) {
      db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$pid', '$pid', 0, 1, 1, '${lab.userId}')
''');
    }
    final writer = ZarCanonicalLiveWriter(repo);
    final types = [emamiType(), baharType()];
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
      coinCatalog: ZarMemoryCoinCatalogAuthority.fromTypes(
        workspaceId: lab.workspaceId,
        types: types,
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
    if (seedCatalog) {
      try {
        await remote.saveCoinType(emamiType());
      } catch (_) {}
      try {
        await remote.saveCoinType(baharType());
      } catch (_) {}
    }
    return (
      path: path,
      db: db,
      repo: repo,
      cmds: cmds,
      writer: writer,
      remote: remote,
    );
  }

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
      throw StateError('PocketBase E2-E lab was not started');
    }
    addTearDown(() async {
      await pb?.close();
      pb = null;
    });
    return openLocal(label, startLab: false);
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

  String coinObl(ZarPostingReceipt receipt, ZarObligationDirection dir) =>
      receipt.obligationsCreated
          .firstWhere(
            (o) => o.assetIdentity.key == 'coin:emami' && o.direction == dir,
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

  List<String> financialIdentity(ZarAccountingSqlite db) {
    String dump(String sql) => [
      for (final r in db.rawDatabase.select(sql))
        r.values.map((v) => '$v').join('|'),
    ].join(';');
    return [
      dump('''SELECT event_id, economic_type, idempotency_key,
                  payload_fingerprint, effective_at, posting_seq
           FROM zar_acct_events ORDER BY event_id'''),
      dump('''SELECT journal_id, account_id, debit_toman, credit_toman,
                  asset_identity_key
           FROM zar_acct_journal_lines
           ORDER BY journal_id, account_id, debit_toman, credit_toman'''),
      dump('''SELECT event_id, asset_identity_key, quantity_delta, cashbox_id
           FROM zar_acct_movements
           ORDER BY event_id, asset_identity_key, quantity_delta'''),
      dump('''SELECT basis_id, asset_identity_key, payload_json
           FROM zar_acct_cost_basis ORDER BY basis_id'''),
    ];
  }

  ({String remaining, BigInt carrying}) serverCostLayer(
    Map<String, Object?> snap,
    String assetKey,
  ) {
    for (final raw in (snap['costBasis'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final key = '${row['assetIdentityKey'] ?? data['assetIdentityKey'] ?? ''}'
          .trim();
      if (key != assetKey) continue;
      return (
        remaining: '${data['remainingQuantity'] ?? data['quantity'] ?? ''}',
        carrying: BigInt.parse('${data['carryingCostToman'] ?? '0'}'),
      );
    }
    throw StateError('server cost layer missing for $assetKey');
  }

  BigInt journalAccountTotal(
    Map<String, Object?> snap,
    String accountId, {
    required bool debit,
  }) {
    var sum = BigInt.zero;
    for (final raw in (snap['journals'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        final id = '${line['accountId'] ?? line['account_id'] ?? ''}';
        final role = '${line['accountRole'] ?? line['account_role'] ?? ''}';
        final matches =
            id == accountId ||
            (accountId == 'acct-1420' && role == 'inventory_coin') ||
            (accountId == 'acct-1400' && role == 'inventory_gold');
        if (!matches) continue;
        sum += BigInt.parse(
          '${debit ? line['debitToman'] : line['creditToman'] ?? '0'}',
        );
      }
    }
    return sum;
  }

  Future<void> postFundedCoinLifecycle({
    required dynamic h,
    required String prefix,
  }) async {
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(2000000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: '$prefix-cash',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      asset: ZarAssetIdentity.coin('emami'),
      quantity: '10',
      amountToman: BigInt.from(500000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: coinObl(buy.value!, ZarObligationDirection.receive),
      quantity: '10',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: '$prefix-bd',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    ZarTradeObligation? ap;
    for (final o in h.repo.memoryStore.obligations.values) {
      if (!o.isRecognizedPayable) continue;
      if (o.isOpen) {
        ap = o;
        break;
      }
      ap ??= o;
    }
    expect(ap, isNotNull);
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      cashboxId: cash,
      amountToman: BigInt.from(500000000),
      actorId: pb!.userId,
      effectiveAt: day,
      obligationId: ap!.obligationId,
      idempotencyKey: '$prefix-bp',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'cust-f9',
      asset: ZarAssetIdentity.coin('emami'),
      quantity: '4',
      amountToman: BigInt.from(220000000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: '$prefix-sell',
      idempotencyKey: '$prefix-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: coinObl(sell.value!, ZarObligationDirection.deliver),
      quantity: '4',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(220000000),
      idempotencyKey: '$prefix-sd',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
  }

  void expectLifecycle(ZarPersistentAccountingRepository repo) {
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.coin('emami'),
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '6',
    );
    expect(
      repo.memoryStore.costLayerForAsset('coin:emami')!.carryingCostToman,
      BigInt.from(300000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventoryCoin)
            .accountId,
      ),
      BigInt.from(300000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventoryGold)
            .accountId,
      ),
      BigInt.zero,
    );
    final snap = const ZarCoinFivePathQueries().project(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      actorId: pb!.userId,
      cashboxId: cash,
      coinOnlyWorkspace: true,
    );
    expect(snap.managerialMarginToman, BigInt.from(20000000));
    expect(snap.coinAllocatedCogsToman, BigInt.from(200000000));
  }

  test(
    'T05 HTTP drain remaps native coin identity and replay adds zero',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t05');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postFundedCoinLifecycle(h: h, prefix: 't05');
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.coin('emami'),
        ),
        '6',
      );
      expect(await pendingCount(h.db), greaterThan(0));
      final localCoinObl = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'coin:emami')
          .map((o) => o.obligationId)
          .toSet();
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expectLifecycle(h.repo);
      final remapped = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'coin:emami')
          .toList();
      expect(remapped, isNotEmpty);
      expect(
        remapped.any((o) => localCoinObl.contains(o.obligationId)),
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
      var coinMove = '0';
      for (final raw in (snap['movements'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from(
          (row['data'] as Map?) ?? const {},
        );
        if ('${data['assetIdentityKey'] ?? ''}' != 'coin:emami') continue;
        final qty = '${data['quantityDelta'] ?? '0'}';
        expect(qty.contains('.'), isFalse, reason: 'fractional coin qty $qty');
        coinMove = ZarExactDecimal.parseSigned(
          coinMove,
        ).add(ZarExactDecimal.parseSigned(qty)).toString();
      }
      expect(coinMove, '6');
      expect(serverCostLayer(snap, 'coin:emami').remaining, '6');
      expect(
        serverCostLayer(snap, 'coin:emami').carrying,
        BigInt.from(300000000),
      );
      expect(
        journalAccountTotal(snap, 'acct-1420', debit: true) -
            journalAccountTotal(snap, 'acct-1420', debit: false),
        BigInt.from(300000000),
      );
      expect(journalAccountTotal(snap, 'acct-1400', debit: true), BigInt.zero);
      expect(journalAccountTotal(snap, 'acct-1400', debit: false), BigInt.zero);
      final afterFirst = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterFirst);
      await postFundedCoinLifecycle(h: h, prefix: 't05');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expectLifecycle(h.repo);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'E2-E H2 pre-snapshot / post-snapshot / post-committed checkpoints',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final fingerprints = <String, String>{};

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
      }) async {
        final h = await boot(label);
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await postFundedCoinLifecycle(h: h, prefix: label);
        expectLifecycle(h.repo);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expectLifecycle(h.repo);
        expect(await pendingCount(h.db), greaterThan(0));
        final midServer = await serverEvents(h.remote);
        fingerprints[label] = [
          midServer.map((e) => '${e['id']}').toList()..sort(),
          [
            for (final r in h.db.rawDatabase.select(
              'SELECT event_id, sync_status, idempotency_key FROM zar_acct_events',
            ))
              '${r['event_id']}|${r['sync_status']}|${r['idempotency_key']}',
          ]..sort(),
          h.repo.memoryStore
              .costLayerForAsset('coin:emami')!
              .carryingCostToman
              .toString(),
        ].join('||');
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
        expectLifecycle(repo2);
        expect(await pendingCount(db2), 0);
        final recoveredEvents = (await serverEvents(h.remote)).length;
        await cloud.drainOutbox();
        expect((await serverEvents(h.remote)).length, recoveredEvents);
        final snap = await h.remote.fetchAccountingSnapshot();
        db2.applyServerAccountingSnapshot(snap, workspaceId: pb!.workspaceId);
        repo2.rehydrateFromSqlite();
        expectLifecycle(repo2);
        db2.close();
        final db3 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        final repo3 = ZarPersistentAccountingRepository(
          db: db3,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo3.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo3.rehydrateFromSqlite();
        expectLifecycle(repo3);
        db3.close();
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
      expect(fingerprints['pre'], isNot(equals(fingerprints['postsnap'])));
      expect(fingerprints['postsnap'], isNot(equals(fingerprints['postcmt'])));
      expect(fingerprints['pre'], isNot(equals(fingerprints['postcmt'])));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'interrupted acknowledgement recovers without duplicate coin effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postFundedCoinLifecycle(h: h, prefix: 'ack');
      cloud.debugFailAfterAccountingPostRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectLifecycle(h.repo);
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
      expectLifecycle(repo2);
      expect(await pendingCount(db2), 0);
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'lost acknowledgement after depleted coin sale replays without extra effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('dep');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(2000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'dep-cash',
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.coin('emami'),
        quantity: '10',
        amountToman: BigInt.from(500000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'dep-buy',
        idempotencyKey: 'dep-buy',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: coinObl(buy.value!, ZarObligationDirection.receive),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'dep-bd',
      );
      final ap = h.repo.memoryStore.obligations.values.firstWhere(
        (o) => o.isRecognizedPayable && o.isOpen,
      );
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        cashboxId: cash,
        amountToman: BigInt.from(500000000),
        actorId: pb!.userId,
        effectiveAt: day,
        obligationId: ap.obligationId,
        idempotencyKey: 'dep-bp',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.coin('emami'),
        quantity: '10',
        amountToman: BigInt.from(550000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'dep-sell',
        idempotencyKey: 'dep-sell',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: coinObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(550000000),
        idempotencyKey: 'dep-sd',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.coin('emami'),
        ),
        '0',
      );
      expect(
        h.repo.memoryStore.costLayerForAsset('coin:emami')?.carryingCostToman ??
            BigInt.zero,
        BigInt.zero,
      );
      cloud.debugFailAfterAccountingPostIdempotencyKey = 'dep-sd';
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(h.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('dep-sd'),
        isTrue,
      );
      expect(await pendingCount(h.db), greaterThan(0));
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expect(
        (await serverEvents(
          h.remote,
        )).where((e) => e['idempotencyKey'] == 'dep-sd').length,
        1,
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.coin('emami'),
        ),
        '0',
      );
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'coin:emami',
        ).remaining,
        '0',
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'atomic coin sale hold after concurrent same-pool receipt; independent pool continues',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('atom');
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      a.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(2000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'atom-cash',
      );
      final buy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.coin('emami'),
        quantity: '10',
        amountToman: BigInt.from(500000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'atom-buy',
        idempotencyKey: 'atom-buy',
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: coinObl(buy.value!, ZarObligationDirection.receive),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'atom-bd',
      );
      final baharBuy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.coin('bahar-old'),
        quantity: '4',
        amountToman: BigInt.from(180000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'atom-bahar-buy',
        idempotencyKey: 'atom-bahar-buy',
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: baharBuy.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'coin:bahar-old' &&
                  o.direction == ZarObligationDirection.receive,
            )
            .obligationId,
        quantity: '4',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'atom-bahar-bd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();

      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.coin('emami'),
        quantity: '4',
        amountToman: BigInt.from(220000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'atom-sell',
        idempotencyKey: 'atom-sell',
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: coinObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '4',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(220000000),
        idempotencyKey: 'atom-sd',
      );
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'atom-sd'",
        ))
          '${r['event_id']}',
      ].single;
      final localCarry = a.repo.memoryStore
          .costLayerForAsset('coin:emami')!
          .carryingCostToman;

      final b = await openLocal('atom-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      cloudA.debugAfterFxSalePreflight = () async {
        final serverSnap = await b.remote.fetchAccountingSnapshot();
        expect(serverCostLayer(serverSnap, 'coin:emami').remaining, '10');
        b.db.applyServerAccountingSnapshot(
          serverSnap,
          workspaceId: pb!.workspaceId,
        );
        b.repo.rehydrateFromSqlite();
        final buy2 = b.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          personId: 'sup-f9',
          asset: ZarAssetIdentity.coin('emami'),
          quantity: '10',
          amountToman: BigInt.from(600000000),
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          tradeId: 'atom-buy2',
          idempotencyKey: 'atom-buy2',
        );
        expect(buy2.allowed, isTrue, reason: buy2.denialFa);
        b.cmds.postDelivery(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          obligationId: coinObl(buy2.value!, ZarObligationDirection.receive),
          quantity: '10',
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          idempotencyKey: 'atom-bd2',
        );
        await cloudB.drainOutbox();
        b.repo.rehydrateFromSqlite();
        expect(
          serverCostLayer(
            await b.remote.fetchAccountingSnapshot(),
            'coin:emami',
          ).remaining,
          '20',
        );
      };

      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      final after = await a.remote.fetchAccountingSnapshot();
      expect(
        [
          for (final e in (after['events'] as List? ?? const []))
            '${(e as Map)['idempotencyKey'] ?? ''}',
        ].contains('atom-sd'),
        isFalse,
      );
      expect(serverCostLayer(after, 'coin:emami').remaining, '20');
      expect(
        a.repo.memoryStore.costLayerForAsset('coin:emami')!.carryingCostToman,
        localCarry,
      );
      expect(
        [
          for (final r in a.db.rawDatabase.select(
            "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'atom-sd'",
          ))
            '${r['event_id']}',
        ].single,
        saleEventId,
      );
      expect(await pendingCount(a.db), greaterThan(0));

      final baharSell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.coin('bahar-old'),
        quantity: '2',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'atom-bahar-sell',
        idempotencyKey: 'atom-bahar-sell',
      );
      expect(baharSell.allowed, isTrue, reason: baharSell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: baharSell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'coin:bahar-old' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '2',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        settleAmountToman: BigInt.from(100000000),
        idempotencyKey: 'atom-bahar-sd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('atom-bahar-sd'),
        isTrue,
      );
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('atom-sd'),
        isFalse,
      );
      a.db.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'corrupted carrying, fractional quantity, and legacy writer are rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('neg');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postFundedCoinLifecycle(h: h, prefix: 'neg');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectLifecycle(h.repo);
      final snap = await h.remote.fetchAccountingSnapshot();
      final before = financialIdentity(h.db);

      final fractional = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
      final movements = [
        for (final raw in (fractional['movements'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      final coinIndex = movements.indexWhere((m) {
        final data = Map<String, Object?>.from((m['data'] as Map?) ?? const {});
        return '${data['assetIdentityKey'] ?? ''}' == 'coin:emami';
      });
      expect(coinIndex, isNonNegative);
      final first = Map<String, Object?>.from(movements[coinIndex]);
      final data = Map<String, Object?>.from(first['data'] as Map);
      data['quantityDelta'] = '1.5';
      first['data'] = data;
      fractional['movements'] = [
        for (var i = 0; i < movements.length; i++)
          if (i == coinIndex) first else movements[i],
      ];
      expect(
        () => h.db.applyServerAccountingSnapshot(
          fractional,
          workspaceId: pb!.workspaceId,
        ),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expectLifecycle(h.repo);
      expect(financialIdentity(h.db), before);

      final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
      final layers = [
        for (final raw in (corrupted['costBasis'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      final layerIndex = layers.indexWhere((row) {
        final payload = Map<String, Object?>.from(
          (row['data'] as Map?) ?? const {},
        );
        return '${row['assetIdentityKey'] ?? payload['assetIdentityKey'] ?? ''}' ==
            'coin:emami';
      });
      expect(layerIndex, isNonNegative);
      final layer = Map<String, Object?>.from(layers[layerIndex]);
      final payload = Map<String, Object?>.from((layer['data'] as Map?) ?? {});
      payload['carryingCostToman'] = '1';
      layer['data'] = payload;
      corrupted['costBasis'] = [
        for (var i = 0; i < layers.length; i++)
          if (i == layerIndex) layer else layers[i],
      ];
      expect(
        () => h.db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        ),
        throwsFormatException,
      );
      h.repo.rehydrateFromSqlite();
      expectLifecycle(h.repo);

      h.repo.insertOpsDealRaw(
        id: 'legacy-coin-1',
        businessId: pb!.workspaceId,
        type: 'buy',
        personId: 'sup-f9',
        assetType: 'coin',
        dealAtMicros: day.microsecondsSinceEpoch,
        status: 'active',
        createdBy: pb!.userId,
        createdAtMicros: day.microsecondsSinceEpoch,
        updatedAtMicros: day.microsecondsSinceEpoch,
        pricingKind: 'coin',
        totalToman: 100000000,
        cashboxId: cash,
      );
      h.repo.insertOpsDealCoinLineRaw(
        dealId: 'legacy-coin-1',
        lineId: 'legacy-line-1',
        position: 0,
        coinTypeId: 'emami',
        coinTypeNameSnapshot: 'امامی',
        quantity: 2,
        pricingMethod: 'perPiece',
        unitPriceToman: 50000000,
        rowTotalToman: 100000000,
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectLifecycle(h.repo);
      expect(
        (await serverEvents(h.remote)).length,
        (snap['events'] as List).length,
      );

      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'frac-http',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'actorId': pb!.userId,
          'payload': {
            'personId': 'sup-f9',
            'tradeId': 'frac-http',
            'assetIdentityKey': 'coin:emami',
            'quantity': '1.5',
            'amountToman': '50000000',
            'direction': 'buy',
          },
        }),
        throwsA(isA<Exception>()),
      );
      expect(
        (await serverEvents(h.remote)).length,
        (snap['events'] as List).length,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  Future<void> expectHttpRejected({
    required ZarPocketBaseRepository remote,
    required Map<String, Object?> body,
  }) async {
    final before = (await serverEvents(remote)).length;
    await expectLater(
      remote.syncAccountingPost(body),
      throwsA(isA<Exception>()),
    );
    expect((await serverEvents(remote)).length, before);
  }

  test('R1 HTTP catalog authority fail-closed and archive replay', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startIsolatedLab();
    if (pb == null) {
      throw StateError('PocketBase E2-E lab was not started');
    }
    addTearDown(() async {
      await pb?.close();
      pb = null;
    });

    final empty = await openLocal('r1-empty', seedCatalog: false);
    await expectHttpRejected(
      remote: empty.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-empty-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-empty-http',
          'assetIdentityKey': 'coin:emami',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );
    empty.db.close();

    final h = await openLocal('r1-http');
    await expectHttpRejected(
      remote: h.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-unk-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-unk-http',
          'assetIdentityKey': 'coin:no-such',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );

    final suffix = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final otherEmail = 'e2e-other-$suffix@example.test';
    final otherSecret =
        'E2eOth-$suffix-${String.fromCharCodes(const <int>[0x41, 0x61, 0x31, 0x21])}';
    final guest = ZarPocketBaseClient(
      baseUrl: pb!.baseUrl,
      requireHttps: false,
    );
    await guest.requestJson(
      'POST',
      '/api/collections/users/records',
      body: {
        'email': otherEmail,
        'password': otherSecret,
        'passwordConfirm': otherSecret,
      },
    );
    final otherAuth = await guest.authWithPassword(
      'users',
      identity: otherEmail,
      password: otherSecret,
    );
    final otherClient = ZarPocketBaseClient(
      baseUrl: pb!.baseUrl,
      requireHttps: false,
    );
    otherClient.authToken = otherAuth.token;
    final other = await otherClient.requestJson(
      'POST',
      '/api/zar/bootstrap/workspace',
      body: {'displayName': 'E2-E other coin ws'},
    );
    final otherWs = '${other['workspaceId'] ?? ''}';
    expect(otherWs, isNotEmpty);
    expect(otherWs, isNot(pb!.workspaceId));
    final otherRemote = ZarPocketBaseRepository(
      client: otherClient,
      workspaceId: otherWs,
      businessId: otherWs,
    );
    await otherRemote.saveCoinType(
      ZarCoinType(
        id: 'only-other',
        name: 'فقط فضای دیگر',
        category: ZarCoinCategory.official,
        defaultWeightGrams: '8.133',
        defaultFineness: '900',
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        createdAt: day,
        updatedAt: day,
      ),
    );
    await expectHttpRejected(
      remote: h.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-foreign-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-foreign-http',
          'assetIdentityKey': 'coin:only-other',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );

    await expectLater(
      otherRemote.saveCoinType(emamiType()),
      throwsA(isA<Exception>()),
    );
    final identical = await h.remote.syncAccountingPost({
      'workspaceId': pb!.workspaceId,
      'idempotencyKey': 'r1-same-http',
      'economicType': 'tradeAgreement',
      'effectiveAt': day.toIso8601String(),
      'actorId': pb!.userId,
      'payload': {
        'personId': 'sup-f9',
        'tradeId': 'r1-same-http',
        'assetIdentityKey': 'coin:emami',
        'quantity': '1',
        'amountToman': '50000000',
        'direction': 'buy',
      },
    });
    expect(identical['replayed'] == true, isFalse);

    await h.remote.saveCoinType(
      ZarCoinType(
        id: 'parsian-miss',
        name: 'پارسیان ناقص',
        category: ZarCoinCategory.parsian,
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        createdAt: day,
        updatedAt: day,
      ),
    );
    await h.remote.saveCoinType(
      ZarCoinType(
        id: 'parsian-gram',
        name: 'پارسیان گرمی',
        category: ZarCoinCategory.parsian,
        defaultWeightGrams: '1.000',
        defaultFineness: '750',
        defaultPricingMethod: ZarCoinPricingMethod.perGram,
        createdAt: day,
        updatedAt: day,
      ),
    );
    await expectHttpRejected(
      remote: h.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-parsian-gram-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-parsian-gram-http',
          'assetIdentityKey': 'coin:parsian-gram',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );
    await expectHttpRejected(
      remote: h.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-parsian-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-parsian-http',
          'assetIdentityKey': 'coin:parsian-miss',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );

    final committed = await h.remote.syncAccountingPost({
      'workspaceId': pb!.workspaceId,
      'idempotencyKey': 'r1-arch-http',
      'economicType': 'tradeAgreement',
      'effectiveAt': day.toIso8601String(),
      'actorId': pb!.userId,
      'payload': {
        'personId': 'sup-f9',
        'tradeId': 'r1-arch-http',
        'assetIdentityKey': 'coin:emami',
        'quantity': '2',
        'amountToman': '100000000',
        'direction': 'buy',
      },
    });
    await h.remote.archiveCoinType(emamiType());
    await expectHttpRejected(
      remote: h.remote,
      body: {
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-arch-new',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-arch-new',
          'assetIdentityKey': 'coin:emami',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      },
    );
    final replay = await h.remote.syncAccountingPost({
      'workspaceId': pb!.workspaceId,
      'idempotencyKey': 'r1-arch-http',
      'economicType': 'tradeAgreement',
      'effectiveAt': day.toIso8601String(),
      'actorId': pb!.userId,
      'payload': {
        'personId': 'sup-f9',
        'tradeId': 'r1-arch-http',
        'assetIdentityKey': 'coin:emami',
        'quantity': '2',
        'amountToman': '100000000',
        'direction': 'buy',
      },
    });
    expect(replay['replayed'], isTrue);
    expect('${replay['eventId']}', '${committed['eventId']}');
    await expectLater(
      h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'r1-arch-http',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'r1-arch-http',
          'assetIdentityKey': 'coin:emami',
          'quantity': '3',
          'amountToman': '100000000',
          'direction': 'buy',
        },
      }),
      throwsA(isA<Exception>()),
    );
    h.db.close();
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'Residual HTTP Parsian metadata rejects with zero durable financial delta',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startIsolatedLab();
      if (pb == null) {
        throw StateError('PocketBase E2-E lab was not started');
      }
      addTearDown(() async {
        await pb?.close();
        pb = null;
      });

      final h = await openLocal('res-meta');
      Future<void> upsertMalformed({
        required String id,
        required String weight,
        required String fineness,
      }) {
        return h.remote.syncCasUpsert(
          collection: 'zar_coin_types',
          id: id,
          expectedRevision: 0,
          idempotencyKey: 'res-meta-upsert-$id',
          data: {
            'id': id,
            'name': id,
            'category': 'parsian',
            'defaultWeightGrams': weight,
            'defaultFineness': fineness,
            'defaultPricingMethod': 'perPiece',
            'archived': false,
            'createdAt': day.toIso8601String(),
            'updatedAt': day.toIso8601String(),
          },
        );
      }

      Future<void> expectRejectedTrade(String catalogId) async {
        await expectHttpRejected(
          remote: h.remote,
          body: {
            'workspaceId': pb!.workspaceId,
            'idempotencyKey': 'res-http-$catalogId',
            'economicType': 'tradeAgreement',
            'effectiveAt': day.toIso8601String(),
            'actorId': pb!.userId,
            'payload': {
              'personId': 'sup-f9',
              'tradeId': 'res-http-$catalogId',
              'assetIdentityKey': 'coin:$catalogId',
              'quantity': '1',
              'amountToman': '50000000',
              'direction': 'buy',
            },
          },
        );
      }

      await upsertMalformed(id: 'pbadw', weight: 'abc', fineness: '750');
      await upsertMalformed(id: 'pnegw', weight: '-1', fineness: '750');
      await upsertMalformed(id: 'pzerow', weight: '0', fineness: '750');
      await upsertMalformed(id: 'pbadf', weight: '1.000', fineness: 'abc');
      await upsertMalformed(id: 'pzerof', weight: '1.000', fineness: '0');
      await upsertMalformed(id: 'phighf', weight: '1.000', fineness: '1001');
      await expectRejectedTrade('pbadw');
      await expectRejectedTrade('pnegw');
      await expectRejectedTrade('pzerow');
      await expectRejectedTrade('pbadf');
      await expectRejectedTrade('pzerof');
      await expectRejectedTrade('phighf');

      await h.remote.saveCoinType(
        ZarCoinType(
          id: 'parsian-ok-http',
          name: 'پارسیان معتبر',
          category: ZarCoinCategory.parsian,
          defaultWeightGrams: '1.000',
          defaultFineness: '750',
          defaultPricingMethod: ZarCoinPricingMethod.perPiece,
          createdAt: day,
          updatedAt: day,
        ),
      );
      final committed = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'res-http-parsian-ok',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'actorId': pb!.userId,
        'payload': {
          'personId': 'sup-f9',
          'tradeId': 'res-http-parsian-ok',
          'assetIdentityKey': 'coin:parsian-ok-http',
          'quantity': '1',
          'amountToman': '50000000',
          'direction': 'buy',
        },
      });
      expect(committed['replayed'] == true, isFalse);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

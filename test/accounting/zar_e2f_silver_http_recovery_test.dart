import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_silver_five_path_queries.dart';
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

/// E2-F real HTTP recovery. Independent T05-style silver oracle after drain:
/// 925 remaining 60g, carrying 3,000,000, 1410 journals, duplicates 0.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 24, 10);
  ZarE2c5DisposablePocketBase? pb;
  final s925 = ZarAssetIdentity.silver(fineness: '925');
  final s999 = ZarAssetIdentity.silver(fineness: '999');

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
        fail('PocketBase binary required for E2-F HTTP recovery');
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
      fail('PocketBase E2-F lab was not started');
    }
    markTestSkipped(
      'PocketBase binary absent; E2-F HTTP recovery not executed',
    );
  }

  ZarWorkspaceCapabilities silverCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.silver},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [s925, s999],
      defaultTradingAssetKey: s925.key,
      displayOrderKeys: [s925.key, s999.key],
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
  openLocal(String label, {bool startLab = false}) async {
    if (startLab) await startIsolatedLab();
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2f-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, silverCaps().toMap());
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
      throw StateError('PocketBase E2-F lab was not started');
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

  String silverObl(
    ZarPostingReceipt receipt,
    String key,
    ZarObligationDirection dir,
  ) => receipt.obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key && o.direction == dir)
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
      dump('''SELECT obligation_id, remaining_quantity, is_open
           FROM zar_acct_obligations ORDER BY obligation_id'''),
      dump('''SELECT fulfilment_id, obligation_id, quantity
           FROM zar_acct_obligation_fulfilments ORDER BY fulfilment_id'''),
      dump(
        '''SELECT audit_id, event_id FROM zar_acct_audits ORDER BY audit_id''',
      ),
      dump('''SELECT id, status, payload_json FROM zar_sync_outbox_entries
           ORDER BY id'''),
    ];
  }

  Object? canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => '$k').toList()..sort();
      return {for (final k in keys) k: canonicalize(value[k])};
    }
    if (value is List) {
      return [for (final item in value) canonicalize(item)];
    }
    return value;
  }

  List<String> serverFinancialIdentity(Map<String, Object?> snap) {
    String dump(String key) {
      final rows = [
        for (final raw in (snap[key] as List? ?? const []))
          jsonEncode(canonicalize(raw)),
      ]..sort();
      return rows.join(';');
    }

    return [
      dump('events'),
      dump('journals'),
      dump('movements'),
      dump('obligations'),
      dump('fulfilments'),
      dump('costBasis'),
      dump('audits'),
    ];
  }

  Future<Map<String, Object?>> injectLab(Map<String, Object?> body) async {
    final client = ZarPocketBaseClient(
      baseUrl: pb!.baseUrl,
      requireHttps: false,
    );
    client.authToken = pb!.token;
    return client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {'workspaceId': pb!.workspaceId, ...body},
    );
  }

  int remapCorrelationCount(ZarAccountingSqlite db) {
    var n = 0;
    for (final r in db.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries',
    )) {
      if ('${r['payload_json'] ?? ''}'.contains('remapCorrelation')) n += 1;
    }
    return n;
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
        if ('${line['accountId'] ?? ''}' != accountId) continue;
        sum += BigInt.parse(
          '${debit ? line['debitToman'] : line['creditToman'] ?? '0'}',
        );
      }
    }
    return sum;
  }

  Future<void> postFundedSilverLifecycle({
    required ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
    })
    h,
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
      asset: s925,
      quantity: '100',
      amountToman: BigInt.from(5000000),
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
      silverFinenessConfirmed: true,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: silverObl(
        buy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '100',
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
      amountToman: BigInt.from(5000000),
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
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(2400000),
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: '$prefix-sell',
      idempotencyKey: '$prefix-sell',
      silverFinenessConfirmed: true,
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(2400000),
      idempotencyKey: '$prefix-sd',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
  }

  void expectLifecycle(ZarPersistentAccountingRepository repo) {
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: s925,
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '60',
    );
    expect(
      repo.memoryStore.costLayerForAsset('silver:925')!.carryingCostToman,
      BigInt.from(3000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventorySilver)
            .accountId,
      ),
      BigInt.from(3000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventoryGold)
            .accountId,
      ),
      BigInt.zero,
    );
    final snap = const ZarSilverFivePathQueries().project(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      actorId: pb!.userId,
      cashboxId: cash,
      silverOnlyWorkspace: true,
    );
    expect(snap.managerialMarginToman, BigInt.from(400000));
    expect(snap.silverAllocatedCogsToman, BigInt.from(2000000));
  }

  test(
    'T05 HTTP drain remaps native silver identity and replay adds zero',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t05');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postFundedSilverLifecycle(h: h, prefix: 't05');
      expect(
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: s925),
        '60',
      );
      expect(await pendingCount(h.db), greaterThan(0));
      final localObl = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'silver:925')
          .map((o) => o.obligationId)
          .toSet();
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expectLifecycle(h.repo);
      final remapped = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'silver:925')
          .toList();
      expect(remapped, isNotEmpty);
      expect(remapped.any((o) => localObl.contains(o.obligationId)), isFalse);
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
      var silverMove = '0';
      for (final raw in (snap['movements'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from(
          (row['data'] as Map?) ?? const {},
        );
        if ('${data['assetIdentityKey'] ?? ''}' != 'silver:925') continue;
        silverMove = ZarExactDecimal.parseSigned(silverMove)
            .add(ZarExactDecimal.parseSigned('${data['quantityDelta'] ?? '0'}'))
            .toString();
      }
      expect(silverMove, '60');
      expect(serverCostLayer(snap, 'silver:925').remaining, '60');
      expect(
        serverCostLayer(snap, 'silver:925').carrying,
        BigInt.from(3000000),
      );
      expect(
        journalAccountTotal(snap, 'acct-1410', debit: true) -
            journalAccountTotal(snap, 'acct-1410', debit: false),
        BigInt.from(3000000),
      );
      expect(journalAccountTotal(snap, 'acct-1400', debit: true), BigInt.zero);
      expect(journalAccountTotal(snap, 'acct-1400', debit: false), BigInt.zero);
      final afterFirst = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterFirst);
      await postFundedSilverLifecycle(h: h, prefix: 't05');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expectLifecycle(h.repo);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'E2-F H2 pre-snapshot / post-snapshot / post-committed checkpoints',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final stages = <String, Map<String, Object?>>{};

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
        required int Function(ZarCloudOfflineRepository cloud) remaining,
      }) async {
        final h = await boot(label);
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await postFundedSilverLifecycle(h: h, prefix: label);
        expectLifecycle(h.repo);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expectLifecycle(h.repo);
        expect(
          remaining(cloud),
          0,
          reason: 'H2 inject did not fire for $label',
        );
        expect(await pendingCount(h.db), greaterThan(0));
        final obligationIds = [
          for (final r in h.db.rawDatabase.select(
            'SELECT obligation_id FROM zar_acct_obligations',
          ))
            '${r['obligation_id'] ?? ''}',
        ];
        stages[label] = {
          'pending': await pendingCount(h.db),
          'remapCorrelation': remapCorrelationCount(h.db),
          'serverEvents': (await serverEvents(h.remote)).length,
          'localTobObligations': obligationIds
              .where((id) => id.startsWith('tob-'))
              .length,
          'serverMintedObligations': obligationIds
              .where((id) => id.length == 15)
              .length,
          'localOwned': h.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: s925,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          'localCarry': h.repo.memoryStore
              .costLayerForAsset('silver:925')!
              .carryingCostToman
              .toString(),
        };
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
      expect(stages['pre']!['remapCorrelation'], greaterThan(0));
      expect(stages['postsnap']!['remapCorrelation'], greaterThan(0));
      expect(stages['postcmt']!['remapCorrelation'], 0);
      expect(stages['pre']!['localTobObligations'], greaterThan(0));
      expect(stages['postsnap']!['serverMintedObligations'], greaterThan(0));
      expect(stages['postcmt']!['serverMintedObligations'], greaterThan(0));
      expect(stages['pre']!['localOwned'], '60');
      expect(stages['postsnap']!['localOwned'], '60');
      expect(stages['postcmt']!['localOwned'], '60');
      expect(stages['pre']!['localCarry'], '3000000');
      expect(stages['postsnap']!['localCarry'], '3000000');
      expect(stages['postcmt']!['localCarry'], '3000000');
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'interrupted acknowledgement recovers without duplicate silver effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postFundedSilverLifecycle(h: h, prefix: 'ack');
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
    'lost acknowledgement after depleted silver sale replays without extra effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('dep');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'dep-cash',
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: s925,
        quantity: '100',
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'dep-buy',
        idempotencyKey: 'dep-buy',
        silverFinenessConfirmed: true,
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          buy.value!,
          s925.key,
          ZarObligationDirection.receive,
        ),
        quantity: '100',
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
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: day,
        obligationId: ap.obligationId,
        idempotencyKey: 'dep-bp',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: s925,
        quantity: '100',
        amountToman: BigInt.from(6000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'dep-sell',
        idempotencyKey: 'dep-sell',
        silverFinenessConfirmed: true,
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          sell.value!,
          s925.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(6000000),
        idempotencyKey: 'dep-sd',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: s925),
        '0',
      );
      expect(
        h.repo.memoryStore.costLayerForAsset('silver:925')?.carryingCostToman ??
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
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: s925),
        '0',
      );
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'silver:925',
        ).remaining,
        '0',
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'atomic silver sale hold after concurrent same-pool receipt; independent pool continues',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('atom');
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      cloudA.debugCaptureAccountingPosts = true;
      a.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'atom-cash',
      );
      final buy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: s925,
        quantity: '100',
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'atom-buy',
        idempotencyKey: 'atom-buy',
        silverFinenessConfirmed: true,
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          buy.value!,
          s925.key,
          ZarObligationDirection.receive,
        ),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'atom-bd',
      );
      final buy999 = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: s999,
        quantity: '10',
        amountToman: BigInt.from(900000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'atom-999-buy',
        idempotencyKey: 'atom-999-buy',
        silverFinenessConfirmed: true,
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          buy999.value!,
          s999.key,
          ZarObligationDirection.receive,
        ),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'atom-999-bd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();

      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: s925,
        quantity: '40',
        amountToman: BigInt.from(2400000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'atom-sell',
        idempotencyKey: 'atom-sell',
        silverFinenessConfirmed: true,
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          sell.value!,
          s925.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '40',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(2400000),
        idempotencyKey: 'atom-sd',
      );
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'atom-sd'",
        ))
          '${r['event_id']}',
      ].single;
      final localCarry = a.repo.memoryStore
          .costLayerForAsset('silver:925')!
          .carryingCostToman;

      final b = await openLocal('atom-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      cloudA.debugAfterFxSalePreflight = () async {
        final serverSnap = await b.remote.fetchAccountingSnapshot();
        expect(serverCostLayer(serverSnap, 'silver:925').remaining, '100');
        b.db.applyServerAccountingSnapshot(
          serverSnap,
          workspaceId: pb!.workspaceId,
        );
        b.repo.rehydrateFromSqlite();
        final buy2 = b.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          personId: 'sup-f9',
          asset: s925,
          quantity: '100',
          amountToman: BigInt.from(7000000),
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          tradeId: 'atom-buy2',
          idempotencyKey: 'atom-buy2',
          silverFinenessConfirmed: true,
        );
        expect(buy2.allowed, isTrue, reason: buy2.denialFa);
        b.cmds.postDelivery(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          obligationId: silverObl(
            buy2.value!,
            s925.key,
            ZarObligationDirection.receive,
          ),
          quantity: '100',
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
            'silver:925',
          ).remaining,
          '200',
        );
      };

      var precheckSawHundred = false;
      List<String>? afterConcurrentIdentity;
      final previous = cloudA.debugAfterFxSalePreflight;
      cloudA.debugAfterFxSalePreflight = () async {
        final beforeConcurrent = await a.remote.fetchAccountingSnapshot();
        expect(
          serverCostLayer(beforeConcurrent, 'silver:925').remaining,
          '100',
        );
        precheckSawHundred = true;
        await previous!();
        final afterConcurrent = await a.remote.fetchAccountingSnapshot();
        expect(serverCostLayer(afterConcurrent, 'silver:925').remaining, '200');
        afterConcurrentIdentity = serverFinancialIdentity(afterConcurrent);
      };

      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(precheckSawHundred, isTrue);
      expect(afterConcurrentIdentity, isNotNull);
      final stalePosts = [
        for (final capture in cloudA.debugAccountingPostCaptures)
          if ('${capture.body['expectedCogsToman'] ?? ''}'.trim().isNotEmpty)
            capture,
      ];
      expect(stalePosts, isNotEmpty);
      final stale = stalePosts.last;
      expect('${stale.body['expectedCogsToman']}', '2000000');
      expect(stale.error, isA<ZarPocketBaseException>());
      expect(
        (stale.error as ZarPocketBaseException).message,
        contains('sale COGS precondition failed'),
      );
      final afterReject = await a.remote.fetchAccountingSnapshot();
      expect(serverFinancialIdentity(afterReject), afterConcurrentIdentity);
      expect(
        [
          for (final e in (afterReject['events'] as List? ?? const []))
            '${(e as Map)['idempotencyKey'] ?? ''}',
        ].contains('atom-sd'),
        isFalse,
      );
      expect(serverCostLayer(afterReject, 'silver:925').remaining, '200');
      expect(
        a.repo.memoryStore.costLayerForAsset('silver:925')!.carryingCostToman,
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

      final sell999 = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: s999,
        quantity: '4',
        amountToman: BigInt.from(400000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'atom-999-sell',
        idempotencyKey: 'atom-999-sell',
        silverFinenessConfirmed: true,
      );
      expect(sell999.allowed, isTrue, reason: sell999.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          sell999.value!,
          s999.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        settleAmountToman: BigInt.from(400000),
        idempotencyKey: 'atom-999-sd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('atom-999-sd'),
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

  test('corrupted carrying snapshot is rejected atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('neg');
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await postFundedSilverLifecycle(h: h, prefix: 'neg');
    await cloud.drainOutbox();
    h.repo.rehydrateFromSqlite();
    expectLifecycle(h.repo);
    final snap = await h.remote.fetchAccountingSnapshot();
    final before = financialIdentity(h.db);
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
          'silver:925';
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
    expect(financialIdentity(h.db), before);

    await injectLab({
      'kind': 'costLayer',
      'assetIdentityKey': 'silver:925',
      'carryingCostToman': '1',
    });
    final corruptSnap = await h.remote.fetchAccountingSnapshot();
    expect(serverCostLayer(corruptSnap, 'silver:925').carrying, BigInt.one);
    final beforeSync = financialIdentity(h.db);
    Object? pullError;
    try {
      await cloud.loadCompleteSnapshot();
    } on Object catch (error) {
      pullError = error;
    }
    expect(
      cloud.syncStatus.value == ZarCloudSyncStatus.degraded ||
          pullError != null,
      isTrue,
    );
    expect('${cloud.accountingSyncError.value ?? pullError ?? ''}', isNotEmpty);
    h.repo.rehydrateFromSqlite();
    expectLifecycle(h.repo);
    expect(financialIdentity(h.db), beforeSync);
    h.db.close();
  }, timeout: const Timeout(Duration(minutes: 3)));

  test(
    'historical 1400 silver hold rejects new inventory posts atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('hist');
      h.db.saveIndustryConfig(pb!.workspaceId, {
        ...silverCaps().toMap(),
        ...ZarWorkspaceCapabilities(
          enabledActivities: {
            ZarBusinessActivity.silver,
            ZarBusinessActivity.meltedGold,
            ZarBusinessActivity.currencyFx,
          },
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              s925,
              s999,
              ZarAssetIdentity.gold(fineness: '750'),
              ZarAssetIdentity.currency('USD'),
            ],
            defaultTradingAssetKey: s925.key,
            displayOrderKeys: [s925.key, s999.key, 'gold:750', 'currency:USD'],
          ),
        ).toMap(),
      });
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'hist-cash-open',
      );
      h.writer.postOpeningInventory(
        asset: s925,
        quantity: '10',
        carryingCostToman: BigInt.from(20000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'hist-silver-open',
      );
      final histBuy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: s925,
        quantity: '2',
        amountToman: BigInt.from(100000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'hist-pre-buy',
        idempotencyKey: 'hist-pre-buy',
        silverFinenessConfirmed: true,
      );
      expect(histBuy.allowed, isTrue, reason: histBuy.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          histBuy.value!,
          s925.key,
          ZarObligationDirection.receive,
        ),
        quantity: '2',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        settleAmountToman: BigInt.from(100000),
        idempotencyKey: 'hist-pre-bd',
      );
      final histSell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: s925,
        quantity: '1',
        amountToman: BigInt.from(60000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'hist-pre-sell',
        idempotencyKey: 'hist-pre-sell',
        silverFinenessConfirmed: true,
      );
      expect(histSell.allowed, isTrue, reason: histSell.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: silverObl(
          histSell.value!,
          s925.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        settleAmountToman: BigInt.from(60000),
        idempotencyKey: 'hist-pre-sd',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final injected = await injectLab({
        'kind': 'historicalSilverCarryingOnGold',
      });
      expect(injected['injected'], isTrue);
      expect((injected['remappedJournals'] as num?) ?? 0, greaterThan(0));
      final beforeSnap = await h.remote.fetchAccountingSnapshot();
      expect(
        journalAccountTotal(beforeSnap, 'acct-1410', debit: true),
        BigInt.zero,
      );
      expect(
        journalAccountTotal(beforeSnap, 'acct-1400', debit: true) -
            journalAccountTotal(beforeSnap, 'acct-1400', debit: false),
        isNot(BigInt.zero),
      );
      h.db.applyServerAccountingSnapshot(
        beforeSnap,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.historicalSilverCarryingOnGoldUnproven(),
        isTrue,
      );
      final beforeIdentity = serverFinancialIdentity(beforeSnap);

      Future<void> expectDenied(Map<String, Object?> body) async {
        await expectLater(
          h.remote.syncAccountingPost(body),
          throwsA(isA<ZarPocketBaseException>()),
        );
        final after = await h.remote.fetchAccountingSnapshot();
        expect(serverFinancialIdentity(after), beforeIdentity);
      }

      await expectDenied({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-silver-open-denied-01',
        'economicType': 'openingInventory',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'assetIdentityKey': 'silver:925',
          'quantity': '1',
          'carryingCostToman': '1000000',
          'cashboxId': cash,
        },
      });
      await expectDenied({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-silver-bad-id-0001',
        'economicType': 'openingInventory',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'assetIdentityKey': 'silver:925.0',
          'quantity': '1',
          'unit': 'gram',
          'carryingCostToman': '1000000',
          'cashboxId': cash,
        },
      });
      final buyAgree = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-silver-buy-agree-0001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'side': 'buy',
          'assetIdentityKey': 'silver:925',
          'quantity': '2',
          'amountToman': '100000',
          'tradeId': 'hist-silver-buy',
        },
      });
      expect(buyAgree['replayed'] == true, isFalse);
      final afterBuy = await h.remote.fetchAccountingSnapshot();
      String? receiveObl;
      for (final raw in (afterBuy['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
        if ('${data['assetIdentityKey'] ?? ''}' == 'silver:925' &&
            '${data['direction'] ?? ''}' == 'receive' &&
            '${data['linkedTradeId'] ?? data['tradeId'] ?? ''}' ==
                'hist-silver-buy') {
          receiveObl = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(receiveObl, isNotNull);
      final beforeReceipt = serverFinancialIdentity(afterBuy);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'hist-silver-buy-recv-denied',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': receiveObl,
            'quantity': '2',
            'cashboxId': cash,
            'transferControl': true,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeReceipt,
      );

      final sellAgree = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-silver-sell-agree-001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'silver:925',
          'quantity': '1',
          'amountToman': '60000',
          'tradeId': 'hist-silver-sell',
        },
      });
      expect(sellAgree['replayed'] == true, isFalse);
      final afterSell = await h.remote.fetchAccountingSnapshot();
      String? deliverObl;
      for (final raw in (afterSell['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
        if ('${data['assetIdentityKey'] ?? ''}' == 'silver:925' &&
            '${data['direction'] ?? ''}' == 'deliver' &&
            '${data['linkedTradeId'] ?? data['tradeId'] ?? ''}' ==
                'hist-silver-sell') {
          deliverObl = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(deliverObl, isNotNull);
      final beforeSaleDelivery = serverFinancialIdentity(afterSell);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'hist-silver-sell-dlv-denied',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': deliverObl,
            'quantity': '1',
            'cashboxId': cash,
            'transferControl': true,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeSaleDelivery,
      );

      String? eventIdFor(Map<String, Object?> snap, String key) {
        for (final raw in (snap['events'] as List? ?? const [])) {
          final row = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
          if ('${row['idempotencyKey'] ?? data['idempotencyKey'] ?? ''}' ==
              key) {
            return '${row['id'] ?? data['eventId'] ?? ''}';
          }
        }
        return null;
      }

      final remappedEvents = await h.remote.fetchAccountingSnapshot();
      final buyDeliveryId = eventIdFor(remappedEvents, 'hist-pre-bd');
      final saleDeliveryId = eventIdFor(remappedEvents, 'hist-pre-sd');
      expect(buyDeliveryId, isNotNull);
      expect(saleDeliveryId, isNotNull);
      final beforeReturns = serverFinancialIdentity(remappedEvents);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'hist-silver-pret-denied-01',
          'economicType': 'purchaseReturn',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'originalEventId': buyDeliveryId,
            'personId': 'sup-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'historical hold',
            'assetIdentityKey': 'silver:925',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeReturns,
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'hist-silver-sret-denied-01',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'cust-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'historical hold',
            'assetIdentityKey': 'silver:925',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeReturns,
      );

      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-gold-open-continue-01',
        'economicType': 'openingInventory',
        'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
        'payload': {
          'assetIdentityKey': 'gold:750',
          'quantity': '10',
          'carryingCostToman': '10000000',
          'cashboxId': cash,
        },
      });
      expect(gold['replayed'] == true, isFalse);
      final fx = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-fx-open-continue-001',
        'economicType': 'openingInventory',
        'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
        'payload': {
          'assetIdentityKey': 'currency:USD',
          'quantity': '10',
          'carryingCostToman': '1000000',
          'cashboxId': cash,
        },
      });
      expect(fx['replayed'] == true, isFalse);
      final afterEligible = await h.remote.fetchAccountingSnapshot();
      expect(
        journalAccountTotal(afterEligible, 'acct-1400', debit: true),
        greaterThan(BigInt.from(20000000)),
      );
      expect(
        journalAccountTotal(afterEligible, 'acct-1300', debit: true),
        BigInt.from(1000000),
      );
      expect(
        journalAccountTotal(afterEligible, 'acct-1410', debit: true),
        BigInt.zero,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'offset 925/999 carrying corruption freezes through real sync',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('off');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'off-cash-open',
      );
      h.writer.postOpeningInventory(
        asset: s925,
        quantity: '60',
        carryingCostToman: BigInt.from(3000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'off-silver-925',
      );
      h.writer.postOpeningInventory(
        asset: s999,
        quantity: '10',
        carryingCostToman: BigInt.from(900000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'off-silver-999',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'silver:925',
        ).carrying,
        BigInt.from(3000000),
      );
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'silver:999',
        ).carrying,
        BigInt.from(900000),
      );
      await injectLab({
        'kind': 'costLayer',
        'assetIdentityKey': 'silver:925',
        'carryingCostToman': '3100000',
      });
      await injectLab({
        'kind': 'costLayer',
        'assetIdentityKey': 'silver:999',
        'carryingCostToman': '800000',
      });
      final corruptSnap = await h.remote.fetchAccountingSnapshot();
      expect(
        serverCostLayer(corruptSnap, 'silver:925').carrying,
        BigInt.from(3100000),
      );
      expect(
        serverCostLayer(corruptSnap, 'silver:999').carrying,
        BigInt.from(800000),
      );
      final before = financialIdentity(h.db);
      Object? pullError;
      try {
        await cloud.loadCompleteSnapshot();
      } on Object catch (error) {
        pullError = error;
      }
      expect(
        cloud.syncStatus.value == ZarCloudSyncStatus.degraded ||
            pullError != null,
        isTrue,
      );
      expect(
        '${cloud.accountingSyncError.value ?? pullError ?? ''}',
        isNotEmpty,
      );
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.costLayerForAsset('silver:925')!.carryingCostToman,
        BigInt.from(3000000),
      );
      expect(
        h.repo.memoryStore.costLayerForAsset('silver:999')!.carryingCostToman,
        BigInt.from(900000),
      );
      expect(financialIdentity(h.db), before);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'unsupported silver unit is rejected on a fresh eligible workspace',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('unit');
      final before = await h.remote.fetchAccountingSnapshot();
      final beforeIdentity = serverFinancialIdentity(before);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'unit-silver-piece-denied-01',
          'economicType': 'openingInventory',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'assetIdentityKey': 'silver:925',
            'quantity': '1',
            'unit': 'piece',
            'carryingCostToman': '1000000',
            'cashboxId': cash,
          },
        }),
        throwsA(
          isA<ZarPocketBaseException>().having(
            (e) => e.message,
            'message',
            contains('native unit must be gram or mithqal.'),
          ),
        ),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'truncated silver history fail-closes new inventory and preserves gold/FX',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('trunc');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'trunc-cash',
      );
      await cloudFor(db: h.db, repo: h.repo, remote: h.remote).drainOutbox();
      File(
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_accounting_test_truncate_history',
      ).writeAsStringSync('1');
      expect(
        File(
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_accounting_test_truncate_history',
        ).readAsStringSync().trim(),
        '1',
      );
      final injected = await injectLab({
        'kind': 'forceTruncatedAccountingHistory',
      });
      expect(injected['injected'], isTrue);
      expect(injected['truncated'], isTrue);
      final beforeIdentity = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'trunc-silver-open-denied-01',
          'economicType': 'openingInventory',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'assetIdentityKey': 'silver:925',
            'quantity': '1',
            'unit': 'gram',
            'carryingCostToman': '1000000',
            'cashboxId': cash,
          },
        }),
        throwsA(
          isA<ZarPocketBaseException>().having(
            (e) => e.message.toLowerCase(),
            'message',
            contains('truncated'),
          ),
        ),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'trunc-gold-open-continue-01',
        'economicType': 'openingInventory',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'assetIdentityKey': 'gold:750',
          'quantity': '10',
          'carryingCostToman': '10000000',
          'cashboxId': cash,
        },
      });
      expect(gold['replayed'] == true, isFalse);
      final fx = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'trunc-fx-open-continue-001',
        'economicType': 'openingInventory',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'assetIdentityKey': 'currency:USD',
          'quantity': '10',
          'carryingCostToman': '1000000',
          'cashboxId': cash,
        },
      });
      expect(fx['replayed'] == true, isFalse);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'ordinary cloud repository does not retain accounting POST payloads',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('cap');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      expect(cloud.debugCaptureAccountingPosts, isFalse);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'cap-cash',
      );
      await cloud.drainOutbox();
      expect(cloud.debugAccountingPostCaptures, isEmpty);
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '1000000000',
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

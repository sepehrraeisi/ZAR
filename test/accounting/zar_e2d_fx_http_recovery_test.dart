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

  ZarWorkspaceCapabilities usdCaps({
    List<String> codes = const ['USD'],
  }) => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [for (final c in codes) ZarAssetIdentity.currency(c)],
      defaultTradingAssetKey: 'currency:${codes.first}',
      displayOrderKeys: [for (final c in codes) 'currency:$c'],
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
  boot(String label, {List<String> codes = const ['USD']}) async {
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
    db.saveIndustryConfig(lab.workspaceId, usdCaps(codes: codes).toMap());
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

  List<String> durableFingerprint(
    ZarAccountingSqlite db, {
    bool includeOutbox = true,
    bool includeSyncStatus = true,
  }) {
    String dump(String sql) => [
      for (final r in db.rawDatabase.select(sql))
        r.values.map((v) => '$v').join('|'),
    ].join(';');
    return [
      dump(
        includeSyncStatus
            ? '''SELECT event_id, economic_type, sync_status, idempotency_key,
                        payload_fingerprint, effective_at, posting_seq
                 FROM zar_acct_events ORDER BY event_id'''
            : '''SELECT event_id, economic_type, idempotency_key,
                        payload_fingerprint, effective_at, posting_seq
                 FROM zar_acct_events ORDER BY event_id''',
      ),
      dump(
        '''SELECT journal_id, event_id, document_number
           FROM zar_acct_journals ORDER BY journal_id''',
      ),
      dump(
        '''SELECT journal_id, account_id, debit_toman, credit_toman,
                  asset_identity_key
           FROM zar_acct_journal_lines
           ORDER BY journal_id, account_id, debit_toman, credit_toman''',
      ),
      dump(
        '''SELECT event_id, asset_identity_key, quantity_delta, cashbox_id
           FROM zar_acct_movements
           ORDER BY event_id, asset_identity_key, quantity_delta''',
      ),
      dump(
        '''SELECT obligation_id, remaining_quantity, is_open,
                  asset_identity_key, direction, payload_json
           FROM zar_acct_obligations ORDER BY obligation_id''',
      ),
      dump(
        '''SELECT basis_id, asset_identity_key, payload_json
           FROM zar_acct_cost_basis ORDER BY basis_id''',
      ),
      if (includeOutbox)
        dump(
          '''SELECT entity_id, status, last_error
             FROM zar_sync_outbox_entries ORDER BY entity_id, status''',
        ),
    ];
  }

  List<String> financialIdentity(ZarAccountingSqlite db) => durableFingerprint(
    db,
    includeOutbox: false,
    includeSyncStatus: false,
  );

  BigInt localInventoryCredit(ZarAccountingSqlite db, String idempotencyKey) {
    final rows = db.rawDatabase.select(
      '''SELECT l.credit_toman
         FROM zar_acct_journal_lines l
         JOIN zar_acct_journals j ON j.journal_id = l.journal_id
         JOIN zar_acct_events e ON e.event_id = j.event_id
         JOIN zar_acct_accounts a ON a.account_id = l.account_id
         WHERE e.idempotency_key = ? AND a.system_role = 'inventory_fx' ''',
      [idempotencyKey],
    );
    var credit = BigInt.zero;
    for (final r in rows) {
      credit += BigInt.parse('${r['credit_toman'] ?? '0'}');
    }
    return credit;
  }

  BigInt serverSaleCogs(Map<String, Object?> snap, String idempotencyKey) {
    String? eventId;
    for (final raw in (snap['events'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      if ('${row['idempotencyKey'] ?? ''}' == idempotencyKey) {
        eventId = '${row['id'] ?? row['eventId'] ?? ''}';
        break;
      }
    }
    expect(eventId, isNotNull, reason: 'missing server event $idempotencyKey');
    var cogs = BigInt.zero;
    for (final raw in (snap['journals'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      if ('${data['eventId'] ?? ''}' != eventId) continue;
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        if ('${line['accountRole'] ?? ''}' == 'cogs') {
          cogs += BigInt.parse('${line['debitToman'] ?? '0'}');
        }
      }
    }
    return cogs;
  }

  ({String remaining, BigInt carrying}) serverCostLayer(
    Map<String, Object?> snap,
    String assetKey,
  ) {
    for (final raw in (snap['costBasis'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final key =
          '${row['assetIdentityKey'] ?? data['assetIdentityKey'] ?? ''}'.trim();
      if (key != assetKey) continue;
      return (
        remaining: '${data['remainingQuantity'] ?? data['quantity'] ?? ''}',
        carrying: BigInt.parse('${data['carryingCostToman'] ?? '0'}'),
      );
    }
    throw StateError('server cost layer missing for $assetKey');
  }

  Future<List<Map<String, Object?>>> pendingOutbox(ZarAccountingSqlite db) async {
    final rows = await ZarSyncOutbox(db.local!).pending();
    return [
      for (final r in rows)
        {
          'entityId': r.entityId,
          'status': r.status,
          'lastError': r.lastError,
          'payload': r.payloadJson,
        },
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
      amountToman: BigInt.from(100000000),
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
      expect(serverCostLayer(snap, 'currency:USD').remaining, '600');
      expect(
        serverCostLayer(snap, 'currency:USD').carrying,
        BigInt.from(60000000),
      );
      expect(localInventoryCredit(h.db, 't05-sd'), BigInt.from(40000000));
      expect(serverSaleCogs(snap, 't05-sd'), BigInt.from(40000000));
      expect(await pendingCount(h.db), 0);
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
      final fingerprints = <String, String>{};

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
        final midServer = await serverEvents(h.remote);
        final midLocal = [
          for (final r in h.db.rawDatabase.select(
            'SELECT event_id, sync_status, idempotency_key FROM zar_acct_events',
          ))
            '${r['event_id']}|${r['sync_status']}|${r['idempotency_key']}',
        ]..sort();
        final midOutbox = [
          for (final r in h.db.rawDatabase.select(
            'SELECT entity_id, status FROM zar_sync_outbox_entries',
          ))
            '${r['entity_id']}|${r['status']}',
        ]..sort();
        final midNative = [
          for (final r in h.db.rawDatabase.select(
            '''SELECT f.obligation_id, o.asset_identity_key, o.direction
               FROM zar_acct_obligation_fulfilments f
               JOIN zar_acct_obligations o ON o.obligation_id = f.obligation_id
               WHERE o.asset_identity_key = 'currency:USD'
               ORDER BY f.obligation_id''',
          ))
            '${r['obligation_id']}|${r['direction']}',
        ];
        final midToman = [
          for (final r in h.db.rawDatabase.select(
            '''SELECT obligation_id, remaining_quantity, direction
               FROM zar_acct_obligations
               WHERE asset_identity_key = 'currency:TOMAN'
               ORDER BY obligation_id''',
          ))
            '${r['obligation_id']}|${r['remaining_quantity']}|${r['direction']}',
        ];
        fingerprints[label] = [
          midServer.map((e) => '${e['id']}').toList()..sort(),
          midLocal,
          midOutbox,
          midNative,
          midToman,
          h.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman
              .toString(),
        ].join('||');
        expect(midNative, isNotEmpty);
        expect(
          midNative.every((row) => row.contains('|')),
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
        cloud = cloudFor(db: db2, repo: repo2, remote: h.remote);
        await cloud.drainOutbox();
        repo2.rehydrateFromSqlite();
        expectT05(repo2);
        expect(await pendingCount(db2), 0);
        final recoveredEvents = (await serverEvents(h.remote)).length;
        await cloud.drainOutbox();
        expect((await serverEvents(h.remote)).length, recoveredEvents);
        final snap = await h.remote.fetchAccountingSnapshot();
        db2.applyServerAccountingSnapshot(snap, workspaceId: pb!.workspaceId);
        repo2.rehydrateFromSqlite();
        expectT05(repo2);
        db2.close();
        final db3 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        final repo3 = ZarPersistentAccountingRepository(
          db: db3,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo3.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo3.rehydrateFromSqlite();
        expectT05(repo3);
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
  openLocal(String label, {List<String> codes = const ['USD']}) async {
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2d-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, usdCaps(codes: codes).toMap());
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

  test(
    'R4 pending USD delivery plus independent server receipt reconciles or fails closed',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('r4a');
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      a.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'r4a-cash',
      );
      final buy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '1000',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4a-buy',
        idempotencyKey: 'r4a-buy',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy.value!, ZarObligationDirection.receive),
        quantity: '1000',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'r4a-bd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        a.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '1000',
      );
      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '400',
        amountToman: BigInt.from(44000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r4a-sell',
        idempotencyKey: 'r4a-sell',
      );
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '400',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(44000000),
        idempotencyKey: 'r4a-sd',
      );
      expect(await pendingCount(a.db), greaterThan(0));
      final beforeQty = a.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
      );
      final beforeCarry =
          a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman;

      final b = await openLocal('r4a-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      final serverSnap = await b.remote.fetchAccountingSnapshot();
      b.db.applyServerAccountingSnapshot(
        serverSnap,
        workspaceId: pb!.workspaceId,
      );
      b.repo.rehydrateFromSqlite();
      final buy2 = b.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '200',
        amountToman: BigInt.from(20000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'r4a-buy2',
        idempotencyKey: 'r4a-buy2',
      );
      expect(buy2.allowed, isTrue, reason: buy2.denialFa);
      b.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy2.value!, ZarObligationDirection.receive),
        quantity: '200',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'r4a-bd2',
      );
      await cloudB.drainOutbox();
      b.repo.rehydrateFromSqlite();

      Object? failure;
      try {
        final competing = await a.remote.fetchAccountingSnapshot();
        a.db.applyServerAccountingSnapshot(
          competing,
          workspaceId: pb!.workspaceId,
        );
        a.repo.rehydrateFromSqlite();
      } catch (e) {
        failure = e;
      }
      a.repo.rehydrateFromSqlite();
      if (failure != null) {
        expect(
          a.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('USD'),
          ),
          beforeQty,
        );
        expect(
          a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
          beforeCarry,
        );
        expect(await pendingCount(a.db), greaterThan(0));
      } else {
        expect(
          a.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('USD'),
          ),
          '800',
        );
        expect(
          a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
          BigInt.from(80000000),
        );
      }
      a.db.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4 pending USD receipt holds dependent USD sale while EUR delivery proceeds',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4b', codes: const ['USD', 'EUR']);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'r4b-cash',
      );
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '100',
        carryingCostToman: BigInt.from(6000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'r4b-eur-open',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final usdBuy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(10000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'r4b-usd-buy',
        idempotencyKey: 'r4b-usd-buy',
      );
      expect(usdBuy.allowed, isTrue, reason: usdBuy.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: usdBuy.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:USD' &&
                  o.direction == ZarObligationDirection.receive,
            )
            .obligationId,
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r4b-usd-bd',
      );
      final usdSell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '40',
        amountToman: BigInt.from(4400000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'r4b-usd-sell',
        idempotencyKey: 'r4b-usd-sell',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: usdSell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:USD' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '40',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 2)),
        settleAmountToman: BigInt.from(4400000),
        idempotencyKey: 'r4b-usd-sd',
      );
      final eurSell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'r4b-eur-sell',
        idempotencyKey: 'r4b-eur-sell',
      );
      expect(eurSell.allowed, isTrue, reason: eurSell.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: eurSell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:EUR' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 3)),
        settleAmountToman: BigInt.from(700000),
        idempotencyKey: 'r4b-eur-sd',
      );
      cloud.debugFailAfterCommittedRemapRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final mid = await serverEvents(h.remote);
      final usdSalePosted = mid.any((e) => e['idempotencyKey'] == 'r4b-usd-sd');
      final usdReceiptPosted = mid.any((e) => e['idempotencyKey'] == 'r4b-usd-bd');
      if (!usdReceiptPosted) {
        expect(usdSalePosted, isFalse);
      }
      expect(mid.any((e) => e['idempotencyKey'] == 'r4b-eur-sd'), isTrue);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final done = await serverEvents(h.remote);
      expect(done.any((e) => e['idempotencyKey'] == 'r4b-eur-sd'), isTrue);
      expect(done.any((e) => e['idempotencyKey'] == 'r4b-usd-sd'), isTrue);
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('EUR'),
        ),
        '90',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '60',
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4 carrying-only snapshot corruption is rejected atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4c');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postT05(h: h, prefix: 'r4c');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectT05(h.repo);
      final snap = await h.remote.fetchAccountingSnapshot();
      final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
      final layers = [
        for (final raw in (corrupted['costBasis'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      expect(layers, isNotEmpty);
      final usdIndex = layers.indexWhere((row) {
        final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
        return '${row['assetIdentityKey'] ?? data['assetIdentityKey'] ?? ''}' ==
            'currency:USD';
      });
      expect(usdIndex, isNonNegative);
      final first = Map<String, Object?>.from(layers[usdIndex]);
      final data = Map<String, Object?>.from((first['data'] as Map?) ?? first);
      data['carryingCostToman'] = '1';
      first['data'] = data;
      corrupted['costBasis'] = [
        for (var i = 0; i < layers.length; i++)
          if (i == usdIndex) first else layers[i],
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
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  void expectClosedAgreement(
    ZarPersistentAccountingRepository repo,
    String tradeId,
  ) {
    final rows = repo.memoryStore.obligations.values
        .where((o) => o.linkedTradeId == tradeId)
        .toList();
    expect(rows, isNotEmpty);
    expect(rows.every((o) => o.remainingQuantity == '0'), isTrue);
    expect(rows.every((o) => !o.isOpen), isTrue);
    expect(
      repo.memoryStore.obligations.values.any(
        (o) => o.linkedTradeId == tradeId && o.isOpen,
      ),
      isFalse,
    );
  }

  test(
    'R4-A cancelled USD agreement stays closed after snapshot and SQLite reopen',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4a-cancel');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '1000',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4a-fx-cancel',
        idempotencyKey: 'r4a-fx-cancel',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      h.writer.postAgreementCancellation(
        tradeId: 'r4a-fx-cancel',
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 5)),
        reason: 'ابطال توافق اجرایی ارز',
        idempotencyKey: 'r4a-fx-cancel-x',
      );
      expectClosedAgreement(h.repo, 'r4a-fx-cancel');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-fx-cancel');
      final snap = await h.remote.fetchAccountingSnapshot();
      h.db.applyServerAccountingSnapshot(
        snap,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-fx-cancel');
      final eventsAfter = (await serverEvents(h.remote)).length;
      final cancelCount = h.db.rawDatabase
          .select(
            "SELECT COUNT(*) AS n FROM zar_acct_events WHERE economic_type = 'agreementCancellation'",
          )
          .single['n'];
      expect(cancelCount, 1);
      expect(await pendingCount(h.db), 0);
      final snap2 = await h.remote.fetchAccountingSnapshot();
      h.db.applyServerAccountingSnapshot(
        snap2,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-fx-cancel');
      expect((await serverEvents(h.remote)).length, eventsAfter);
      expect(await pendingCount(h.db), 0);
      final path = h.path;
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      expectClosedAgreement(repo2, 'r4a-fx-cancel');
      expect(
        db2.rawDatabase
            .select(
              "SELECT COUNT(*) AS n FROM zar_acct_events WHERE economic_type = 'agreementCancellation'",
            )
            .single['n'],
        1,
      );
      expect(await ZarSyncOutbox(db2.local!).pendingCount(), 0);
      db2.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4-A pending cancellation survives snapshot before drain',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4a-pend-cancel');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '1000',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4a-fx-pend',
        idempotencyKey: 'r4a-fx-pend',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      h.writer.postAgreementCancellation(
        tradeId: 'r4a-fx-pend',
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 5)),
        reason: 'ابطال معلق توافق ارز',
        idempotencyKey: 'r4a-fx-pend-x',
      );
      expect(await pendingCount(h.db), greaterThan(0));
      final snap = await h.remote.fetchAccountingSnapshot();
      h.db.applyServerAccountingSnapshot(
        snap,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-fx-pend');
      expect(await pendingCount(h.db), greaterThan(0));
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-fx-pend');
      expect(await pendingCount(h.db), 0);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4-A cancelled non-FX agreement stays closed after snapshot',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4a-gold-cancel');
      h.db.saveIndustryConfig(
        pb!.workspaceId,
        ZarWorkspaceCapabilities(
          enabledActivities: {
            ZarBusinessActivity.currencyFx,
            ZarBusinessActivity.meltedGold,
          },
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              ZarAssetIdentity.currency('USD'),
              ZarAssetIdentity.gold(fineness: '750'),
            ],
            defaultTradingAssetKey: 'gold:750',
            displayOrderKeys: const ['gold:750', 'currency:USD'],
          ),
        ).toMap(),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4a-gold-cancel',
        idempotencyKey: 'r4a-gold-cancel',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      h.writer.postAgreementCancellation(
        tradeId: 'r4a-gold-cancel',
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 5)),
        reason: 'ابطال توافق اجرایی طلا',
        idempotencyKey: 'r4a-gold-cancel-x',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final snap = await h.remote.fetchAccountingSnapshot();
      h.db.applyServerAccountingSnapshot(
        snap,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      expectClosedAgreement(h.repo, 'r4a-gold-cancel');
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4-B competing same-pool receipt with different unit cost proves or rejects WAC',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> seedPool(dynamic client, String prefix) async {
        client.writer.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(100000000),
          actorId: pb!.userId,
          effectiveAt: day.subtract(const Duration(minutes: 1)),
          idempotencyKey: '$prefix-cash',
        );
        final buy = client.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          personId: 'sup-f9',
          asset: ZarAssetIdentity.currency('USD'),
          quantity: '100',
          amountToman: BigInt.from(1000),
          actorId: pb!.userId,
          effectiveAt: day,
          tradeId: '$prefix-buy',
          idempotencyKey: '$prefix-buy',
        );
        expect(buy.allowed, isTrue, reason: buy.denialFa);
        client.cmds.postDelivery(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          obligationId: fxObl(buy.value!, ZarObligationDirection.receive),
          quantity: '100',
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day,
          idempotencyKey: '$prefix-bd',
        );
      }

      // Case A: sale effective date precedes competing receipt. Local replay
      // may keep 190/3900, but server POST would allocate from current 200/4000.
      // Drain must hold the incompatible sale; no silent reprice.
      final a = await boot('r4b-after', codes: const ['USD', 'EUR']);
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      await seedPool(a, 'r4ba');
      a.writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '50',
        carryingCostToman: BigInt.from(3000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'r4ba-eur-open',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        BigInt.from(1000),
      );
      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '10',
        amountToman: BigInt.from(2000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r4ba-sell',
        idempotencyKey: 'r4ba-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(2000),
        idempotencyKey: 'r4ba-sd',
      );
      expect(await pendingCount(a.db), greaterThan(0));
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        BigInt.from(900),
      );

      final b = await openLocal('r4b-after-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      final serverSnap = await b.remote.fetchAccountingSnapshot();
      b.db.applyServerAccountingSnapshot(
        serverSnap,
        workspaceId: pb!.workspaceId,
      );
      b.repo.rehydrateFromSqlite();
      final buy2 = b.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(3000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'r4ba-buy2',
        idempotencyKey: 'r4ba-buy2',
      );
      expect(buy2.allowed, isTrue, reason: buy2.denialFa);
      b.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy2.value!, ZarObligationDirection.receive),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'r4ba-bd2',
      );
      await cloudB.drainOutbox();
      b.repo.rehydrateFromSqlite();

      final competing = await a.remote.fetchAccountingSnapshot();
      a.db.applyServerAccountingSnapshot(
        competing,
        workspaceId: pb!.workspaceId,
      );
      a.repo.rehydrateFromSqlite();
      expect(
        a.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '190',
      );
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        BigInt.from(3900),
      );
      expect(await pendingCount(a.db), greaterThan(0));
      expect(localInventoryCredit(a.db, 'r4ba-sd'), BigInt.from(100));
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4ba-sd'",
        ))
          '${r['event_id']}',
      ].single;

      final serverBeforeDrain = await a.remote.fetchAccountingSnapshot();
      final serverLayerBefore = serverCostLayer(serverBeforeDrain, 'currency:USD');
      expect(serverLayerBefore.remaining, '200');
      expect(serverLayerBefore.carrying, BigInt.from(4000));
      final serverEventsBefore = [
        for (final e in (serverBeforeDrain['events'] as List? ?? const []))
          '${(e as Map)['idempotencyKey'] ?? ''}',
      ]..sort();
      expect(serverEventsBefore.contains('r4ba-sd'), isFalse);

      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      final serverAfterDrain = await a.remote.fetchAccountingSnapshot();
      final serverEventsAfter = [
        for (final e in await serverEvents(a.remote))
          '${e['idempotencyKey'] ?? ''}',
      ];
      expect(serverEventsAfter.contains('r4ba-sd'), isFalse);
      expect(
        serverCostLayer(serverAfterDrain, 'currency:USD').remaining,
        '200',
      );
      expect(
        serverCostLayer(serverAfterDrain, 'currency:USD').carrying,
        BigInt.from(4000),
      );
      expect(localInventoryCredit(a.db, 'r4ba-sd'), BigInt.from(100));
      expect(
        a.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '190',
      );
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        BigInt.from(3900),
      );
      expect(await pendingCount(a.db), greaterThan(0));
      final held = await pendingOutbox(a.db);
      expect(
        held.any(
          (row) =>
              '${row['payload']}'.contains('r4ba-sd') &&
              '${row['lastError'] ?? ''}'.contains('cost'),
        ),
        isTrue,
      );
      expect(
        [
          for (final r in a.db.rawDatabase.select(
            "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4ba-sd'",
          ))
            '${r['event_id']}',
        ].single,
        saleEventId,
      );

      final eurSell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'r4ba-eur-sell',
        idempotencyKey: 'r4ba-eur-sell',
      );
      expect(eurSell.allowed, isTrue, reason: eurSell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: eurSell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:EUR' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        settleAmountToman: BigInt.from(700000),
        idempotencyKey: 'r4ba-eur-sd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      final afterEur = [
        for (final e in await serverEvents(a.remote))
          '${e['idempotencyKey'] ?? ''}',
      ];
      expect(afterEur.contains('r4ba-eur-sd'), isTrue);
      expect(afterEur.contains('r4ba-sd'), isFalse);
      expect(localInventoryCredit(a.db, 'r4ba-sd'), BigInt.from(100));
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        BigInt.from(3900),
      );
      final holdFinancial = financialIdentity(a.db);

      final snapHold = await a.remote.fetchAccountingSnapshot();
      a.db.applyServerAccountingSnapshot(
        snapHold,
        workspaceId: pb!.workspaceId,
      );
      a.repo.rehydrateFromSqlite();
      expect(localInventoryCredit(a.db, 'r4ba-sd'), BigInt.from(100));
      expect(financialIdentity(a.db), holdFinancial);
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('r4ba-sd'),
        isFalse,
      );
      a.db.close();
      final reopened = await ZarAccountingSqlite.openUnifiedFile(a.path);
      final repo2 = ZarPersistentAccountingRepository(
        db: reopened,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      expect(localInventoryCredit(reopened, 'r4ba-sd'), BigInt.from(100));
      expect(financialIdentity(reopened), holdFinancial);
      expect(await pendingCount(reopened), greaterThan(0));
      final cloud2 = cloudFor(db: reopened, repo: repo2, remote: a.remote);
      final eventsBeforeReplay = (await serverEvents(a.remote)).length;
      await cloud2.drainOutbox();
      expect((await serverEvents(a.remote)).length, eventsBeforeReplay);
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('r4ba-sd'),
        isFalse,
      );
      reopened.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'R4-B receipt ordered before pending sale rejects incompatible WAC merge',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('r4b-before');
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      a.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'r4bb-cash',
      );
      final buy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(1000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4bb-buy',
        idempotencyKey: 'r4bb-buy',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy.value!, ZarObligationDirection.receive),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        settleAmountToman: BigInt.from(1000),
        idempotencyKey: 'r4bb-bd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();

      final b = await openLocal('r4b-before-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      b.db.applyServerAccountingSnapshot(
        await b.remote.fetchAccountingSnapshot(),
        workspaceId: pb!.workspaceId,
      );
      b.repo.rehydrateFromSqlite();
      final buy2 = b.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(3000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 30)),
        tradeId: 'r4bb-buy2',
        idempotencyKey: 'r4bb-buy2',
      );
      expect(buy2.allowed, isTrue, reason: buy2.denialFa);
      b.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy2.value!, ZarObligationDirection.receive),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 30)),
        settleAmountToman: BigInt.from(3000),
        idempotencyKey: 'r4bb-bd2',
      );
      await cloudB.drainOutbox();
      b.repo.rehydrateFromSqlite();

      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '10',
        amountToman: BigInt.from(2000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r4bb-sell',
        idempotencyKey: 'r4bb-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(2000),
        idempotencyKey: 'r4bb-sd',
      );
      final beforeQty = a.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
      );
      final beforeCarry =
          a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman;
      final beforePending = await pendingCount(a.db);
      expect(beforeQty, '90');
      expect(beforeCarry, BigInt.from(900));
      expect(localInventoryCredit(a.db, 'r4bb-sd'), BigInt.from(100));
      final beforeDurable = durableFingerprint(a.db);
      final serverBefore = await a.remote.fetchAccountingSnapshot();
      expect(serverCostLayer(serverBefore, 'currency:USD').remaining, '200');
      expect(
        serverCostLayer(serverBefore, 'currency:USD').carrying,
        BigInt.from(4000),
      );

      Object? failure;
      try {
        a.db.applyServerAccountingSnapshot(
          await a.remote.fetchAccountingSnapshot(),
          workspaceId: pb!.workspaceId,
        );
      } catch (e) {
        failure = e;
      }
      expect(failure, isNotNull);
      a.repo.rehydrateFromSqlite();
      expect(
        a.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        beforeQty,
      );
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        beforeCarry,
      );
      expect(await pendingCount(a.db), beforePending);
      expect(localInventoryCredit(a.db, 'r4bb-sd'), BigInt.from(100));
      expect(durableFingerprint(a.db), beforeDurable);
      final beforeFinancial = financialIdentity(a.db);
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4bb-sd'",
        ))
          '${r['event_id']}',
      ].single;
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('r4bb-sd'),
        isFalse,
      );
      expect(localInventoryCredit(a.db, 'r4bb-sd'), BigInt.from(100));
      expect(
        a.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        beforeQty,
      );
      expect(
        a.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
        beforeCarry,
      );
      expect(await pendingCount(a.db), beforePending);
      expect(financialIdentity(a.db), beforeFinancial);
      expect(
        [
          for (final r in a.db.rawDatabase.select(
            "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4bb-sd'",
          ))
            '${r['event_id']}',
        ].single,
        saleEventId,
      );
      expect(
        serverCostLayer(
          await a.remote.fetchAccountingSnapshot(),
          'currency:USD',
        ).carrying,
        BigInt.from(4000),
      );
      a.db.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'R4-B atomic interleaving holds sale after concurrent same-pool receipt',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('r4b-atom', codes: const ['USD', 'EUR']);
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      a.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'r4bi-cash',
      );
      final buy = a.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(1000),
        actorId: pb!.userId,
        effectiveAt: day,
        tradeId: 'r4bi-buy',
        idempotencyKey: 'r4bi-buy',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy.value!, ZarObligationDirection.receive),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'r4bi-bd',
      );
      a.writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '50',
        carryingCostToman: BigInt.from(3000000),
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'r4bi-eur-open',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        serverCostLayer(
          await a.remote.fetchAccountingSnapshot(),
          'currency:USD',
        ).remaining,
        '100',
      );

      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '10',
        amountToman: BigInt.from(2000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'r4bi-sell',
        idempotencyKey: 'r4bi-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(sell.value!, ZarObligationDirection.deliver),
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(2000),
        idempotencyKey: 'r4bi-sd',
      );
      expect(localInventoryCredit(a.db, 'r4bi-sd'), BigInt.from(100));
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4bi-sd'",
        ))
          '${r['event_id']}',
      ].single;

      final b = await openLocal('r4b-atom-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      cloudA.debugAfterFxSalePreflight = () async {
        final serverSnap = await b.remote.fetchAccountingSnapshot();
        expect(serverCostLayer(serverSnap, 'currency:USD').remaining, '100');
        expect(
          serverCostLayer(serverSnap, 'currency:USD').carrying,
          BigInt.from(1000),
        );
        b.db.applyServerAccountingSnapshot(
          serverSnap,
          workspaceId: pb!.workspaceId,
        );
        b.repo.rehydrateFromSqlite();
        final buy2 = b.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          personId: 'sup-f9',
          asset: ZarAssetIdentity.currency('USD'),
          quantity: '100',
          amountToman: BigInt.from(3000),
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          tradeId: 'r4bi-buy2',
          idempotencyKey: 'r4bi-buy2',
        );
        expect(buy2.allowed, isTrue, reason: buy2.denialFa);
        b.cmds.postDelivery(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          obligationId: fxObl(buy2.value!, ZarObligationDirection.receive),
          quantity: '100',
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          idempotencyKey: 'r4bi-bd2',
        );
        await cloudB.drainOutbox();
        b.repo.rehydrateFromSqlite();
        expect(
          serverCostLayer(
            await b.remote.fetchAccountingSnapshot(),
            'currency:USD',
          ).remaining,
          '200',
        );
      };

      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      final after = await a.remote.fetchAccountingSnapshot();
      expect(
        [
          for (final e in (after['events'] as List? ?? const []))
            '${(e as Map)['idempotencyKey'] ?? ''}',
        ].contains('r4bi-sd'),
        isFalse,
      );
      expect(serverCostLayer(after, 'currency:USD').remaining, '200');
      expect(serverCostLayer(after, 'currency:USD').carrying, BigInt.from(4000));
      expect(localInventoryCredit(a.db, 'r4bi-sd'), BigInt.from(100));
      expect(
        [
          for (final r in a.db.rawDatabase.select(
            "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'r4bi-sd'",
          ))
            '${r['event_id']}',
        ].single,
        saleEventId,
      );
      expect(await pendingCount(a.db), greaterThan(0));
      expect(
        (await pendingOutbox(a.db)).any(
          (row) =>
              '${row['payload']}'.contains('r4bi-sd') &&
              '${row['lastError'] ?? ''}'.contains('cost'),
        ),
        isTrue,
      );

      final eurSell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        amountToman: BigInt.from(700000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'r4bi-eur-sell',
        idempotencyKey: 'r4bi-eur-sell',
      );
      expect(eurSell.allowed, isTrue, reason: eurSell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: eurSell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:EUR' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        settleAmountToman: BigInt.from(700000),
        idempotencyKey: 'r4bi-eur-sd',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      final afterEur = [
        for (final e in await serverEvents(a.remote))
          '${e['idempotencyKey'] ?? ''}',
      ];
      expect(afterEur.contains('r4bi-eur-sd'), isTrue);
      expect(afterEur.contains('r4bi-sd'), isFalse);
      expect(localInventoryCredit(a.db, 'r4bi-sd'), BigInt.from(100));
      a.db.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'R4-B interrupted FX sale acknowledgement replays without cost hold',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r4b-ack');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postT05(h: h, prefix: 'r4back');
      cloud.debugFailAfterAccountingPostIdempotencyKey = 'r4back-sd';
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(h.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('r4back-sd'),
        isTrue,
      );
      expect(await pendingCount(h.db), greaterThan(0));
      final saleEvents = (await serverEvents(h.remote))
          .where((e) => e['idempotencyKey'] == 'r4back-sd')
          .length;
      expect(saleEvents, 1);

      final b = await openLocal('r4b-ack-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      final serverSnap = await b.remote.fetchAccountingSnapshot();
      b.db.applyServerAccountingSnapshot(
        serverSnap,
        workspaceId: pb!.workspaceId,
      );
      b.repo.rehydrateFromSqlite();
      final buy2 = b.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'sup-f9',
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100',
        amountToman: BigInt.from(3000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'r4back-buy2',
        idempotencyKey: 'r4back-buy2',
      );
      expect(buy2.allowed, isTrue, reason: buy2.denialFa);
      b.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: fxObl(buy2.value!, ZarObligationDirection.receive),
        quantity: '100',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'r4back-bd2',
      );
      await cloudB.drainOutbox();

      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expect(
        (await serverEvents(h.remote))
            .where((e) => e['idempotencyKey'] == 'r4back-sd')
            .length,
        1,
      );
      expect(
        (await pendingOutbox(h.db)).any(
          (row) => '${row['lastError'] ?? ''}'.contains('cost'),
        ),
        isFalse,
      );
      final snap = await h.remote.fetchAccountingSnapshot();
      expect(serverSaleCogs(snap, 'r4back-sd'), BigInt.from(40000000));
      final afterReplay = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterReplay);
      h.db.close();
      b.db.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

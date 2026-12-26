import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_jewelry_five_path_queries.dart';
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
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-G real HTTP recovery. Independent T02/T03 jewelry oracle after drain:
/// P-A 8,000,000 and P-B 11,000,000 SID carrying; 1430/4600 journals.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 26, 10);
  ZarE2c5DisposablePocketBase? pb;
  final pA = ZarAssetIdentity.jewelryPiece('P-A');
  final pB = ZarAssetIdentity.jewelryPiece('P-B');
  final pC = ZarAssetIdentity.jewelryPiece('P-C');
  final pD = ZarAssetIdentity.jewelryPiece('P-D');
  final pE = ZarAssetIdentity.jewelryPiece('P-E');
  final pF = ZarAssetIdentity.jewelryPiece('P-F');
  final pH = ZarAssetIdentity.jewelryPiece('P-H');

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  setUpAll(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableJewelryForIsolatedTests();
  });
  tearDownAll(ZarAccountingFeatureFlags.resetToSafeDefaults);

  Future<void> startIsolatedLab() async {
    await pb?.close();
    pb = null;
    if (ZarE2c5DisposablePocketBase.findBinary() == null) {
      if (requireLive()) {
        fail('PocketBase binary required for E2-G HTTP recovery');
      }
      return;
    }
    pb = await ZarE2c5DisposablePocketBase.start();
    final client = ZarPocketBaseClient(
      baseUrl: pb!.baseUrl,
      requireHttps: false,
    );
    client.authToken = pb!.token;
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_cashboxes',
        'id': 'vault',
        'workspaceId': pb!.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'e2g-seed-vault-${pb!.workspaceId}',
        'data': {
          'id': 'vault',
          'name': 'vault',
          'archived': false,
          'createdAt': '2026-12-01T00:00:00.000Z',
          'updatedAt': '2026-12-01T00:00:00.000Z',
          'createdBy': pb!.userId,
        },
      },
    );
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_people',
        'id': 'person-h',
        'workspaceId': pb!.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'e2g-seed-person-h-${pb!.workspaceId}',
        'data': {
          'id': 'person-h',
          'displayName': 'person-h',
          'archived': false,
          'createdAt': '2026-12-01T00:00:00.000Z',
          'updatedAt': '2026-12-01T00:00:00.000Z',
          'createdBy': pb!.userId,
        },
      },
    );
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableJewelryForIsolatedTests();
  });

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-G lab was not started');
    }
    markTestSkipped(
      'PocketBase binary absent; E2-G HTTP recovery not executed',
    );
  }

  Map<String, Object?> pieceAttrs({String box = cash}) => {
    'metalNetGrams': '1',
    'stoneCarats': '0',
    'metalFineness': '750',
    'cashboxId': box,
  };

  ZarWorkspaceCapabilities jewelryCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.jewelry},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [pA, pB, pC, pD, pE, pF, pH],
      defaultTradingAssetKey: pA.key,
      displayOrderKeys: [pA.key, pB.key, pC.key, pD.key, pE.key, pF.key, pH.key],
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
    final dir = await Directory.systemTemp.createTemp('e2g-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(lab.workspaceId, jewelryCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash, 'vault'], actorId: lab.userId);
    for (final pid in const ['sup-f9', 'cust-f9', 'person-h']) {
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
      throw StateError('PocketBase E2-G lab was not started');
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

  String jewelryObl(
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

  Map<String, Object?> snapData(Map raw) {
    final row = Map<String, Object?>.from(raw);
    return Map<String, Object?>.from((row['data'] as Map?) ?? row);
  }

  BigInt serverCash(Map<String, Object?> snap) {
    var qty = BigInt.zero;
    for (final raw in (snap['movements'] as List? ?? const [])) {
      final data = snapData(raw as Map);
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      if ('${data['cashboxId'] ?? ''}' != cash) continue;
      final delta = '${data['quantityDelta'] ?? '0'}';
      if (delta.startsWith('-')) {
        qty -= BigInt.parse(delta.substring(1));
      } else {
        qty += BigInt.parse(delta);
      }
    }
    return qty;
  }

  BigInt serverOpenMoney(
    Map<String, Object?> snap, {
    required String kind,
  }) {
    var sum = BigInt.zero;
    for (final raw in (snap['obligations'] as List? ?? const [])) {
      final data = snapData(raw as Map);
      if ('${data['economicKind'] ?? ''}' != kind) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      final rem = '${data['remainingQuantity'] ?? '0'}';
      if (rem == '0' || rem == '0.0') continue;
      sum += BigInt.parse(rem.split('.').first);
    }
    return sum;
  }

  String serverEventId(Map<String, Object?> snap, String idempotencyKey) {
    for (final raw in (snap['events'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = snapData(row);
      if ('${row['idempotencyKey'] ?? data['idempotencyKey'] ?? ''}' ==
          idempotencyKey) {
        return '${row['id'] ?? data['eventId'] ?? ''}';
      }
    }
    throw StateError('missing server event $idempotencyKey');
  }

  BigInt journalEventAccount(
    Map<String, Object?> snap,
    String eventId,
    String accountId, {
    required bool debit,
  }) {
    var sum = BigInt.zero;
    for (final raw in (snap['journals'] as List? ?? const [])) {
      final data = snapData(raw as Map);
      if ('${data['eventId'] ?? ''}' != eventId) continue;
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

  Future<void> buyPaidPiece({
    required ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
    })
    h,
    required String pieceId,
    required BigInt amount,
    required String prefix,
  }) async {
    final asset = ZarAssetIdentity.jewelryPiece(pieceId);
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      asset: asset,
      quantity: '1',
      amountToman: amount,
      actorId: pb!.userId,
      effectiveAt: day,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
      catalogPiece: pieceAttrs(),
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      obligationId: jewelryObl(
        buy.value!,
        asset.key,
        ZarObligationDirection.receive,
      ),
      quantity: '1',
      cashboxId: cash,
      actorId: pb!.userId,
      effectiveAt: day,
      jewelryAttributes: pieceAttrs(),
      idempotencyKey: '$prefix-bd',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    ZarTradeObligation? ap;
    for (final o in h.repo.memoryStore.obligations.values) {
      if (!o.isRecognizedPayable) continue;
      if (o.assetIdentity.key != asset.key &&
          o.linkedTradeId != '$prefix-buy' &&
          o.sourceDealId != '$prefix-buy') {
        continue;
      }
      if (o.isOpen) {
        ap = o;
        break;
      }
      ap ??= o;
    }
    expect(ap, isNotNull, reason: 'missing jewelry AP for $pieceId');
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      personId: 'sup-f9',
      cashboxId: cash,
      amountToman: amount,
      actorId: pb!.userId,
      effectiveAt: day,
      obligationId: ap!.obligationId,
      idempotencyKey: '$prefix-bp',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
  }

  Future<void> postPaidT02({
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
      amountToman: BigInt.from(1000000000),
      actorId: pb!.userId,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: '$prefix-cash',
    );
    await buyPaidPiece(
      h: h,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: '$prefix-a',
    );
    await buyPaidPiece(
      h: h,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: '$prefix-b',
    );
  }

  void expectT02(ZarPersistentAccountingRepository repo) {
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: pA,
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '1',
    );
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: pB,
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '1',
    );
    expect(
      repo.memoryStore.costLayerForAsset('jewelry:piece:P-A')!.carryingCostToman,
      BigInt.from(8000000),
    );
    expect(
      repo.memoryStore.costLayerForAsset('jewelry:piece:P-B')!.carryingCostToman,
      BigInt.from(11000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore
            .requireRole(ZarAccountSystemRole.inventoryJewelry)
            .accountId,
      ),
      BigInt.from(19000000),
    );
    expect(
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore.requireRole(ZarAccountSystemRole.inventoryGold).accountId,
      ),
      BigInt.zero,
    );
    final snap = const ZarJewelryFivePathQueries().project(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: pb!.workspaceId,
      actorId: pb!.userId,
      cashboxId: cash,
    );
    expect(snap.ownedCount, 2);
    expect(snap.carryingToman, BigInt.from(19000000));
  }

  test(
    'T02 HTTP drain remaps unique jewelry identity and replay adds zero',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t02');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 't02');
      expectT02(h.repo);
      expect(await pendingCount(h.db), greaterThan(0));
      final localObl = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key.startsWith('jewelry:piece:'))
          .map((o) => o.obligationId)
          .toSet();
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expectT02(h.repo);
      final remapped = h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key.startsWith('jewelry:piece:'))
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
      expect(serverCostLayer(snap, 'jewelry:piece:P-A').remaining, '1');
      expect(
        serverCostLayer(snap, 'jewelry:piece:P-A').carrying,
        BigInt.from(8000000),
      );
      expect(serverCostLayer(snap, 'jewelry:piece:P-B').remaining, '1');
      expect(
        serverCostLayer(snap, 'jewelry:piece:P-B').carrying,
        BigInt.from(11000000),
      );
      expect(
        journalAccountTotal(snap, 'acct-1430', debit: true) -
            journalAccountTotal(snap, 'acct-1430', debit: false),
        BigInt.from(19000000),
      );
      expect(journalAccountTotal(snap, 'acct-1400', debit: true), BigInt.zero);
      expect(journalAccountTotal(snap, 'acct-1410', debit: true), BigInt.zero);
      expect(journalAccountTotal(snap, 'acct-1420', debit: true), BigInt.zero);
      final afterFirst = (await serverEvents(h.remote)).length;
      await cloud.drainOutbox();
      expect((await serverEvents(h.remote)).length, afterFirst);
      await postPaidT02(h: h, prefix: 't02');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect((await serverEvents(h.remote)).length, afterFirst);
      expectT02(h.repo);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'E2-G H2 pre-snapshot / post-snapshot / post-committed checkpoints',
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
        await postPaidT02(h: h, prefix: label);
        expectT02(h.repo);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expectT02(h.repo);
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
          'ownedA': h.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: pA,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          'carryA': h.repo.memoryStore
              .costLayerForAsset('jewelry:piece:P-A')!
              .carryingCostToman
              .toString(),
          'carryB': h.repo.memoryStore
              .costLayerForAsset('jewelry:piece:P-B')!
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
        expectT02(repo2);
        expect(await pendingCount(db2), 0);
        final recoveredEvents = (await serverEvents(h.remote)).length;
        await cloud.drainOutbox();
        expect((await serverEvents(h.remote)).length, recoveredEvents);
        final snap = await h.remote.fetchAccountingSnapshot();
        db2.applyServerAccountingSnapshot(snap, workspaceId: pb!.workspaceId);
        repo2.rehydrateFromSqlite();
        expectT02(repo2);
        db2.close();
        final db3 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        final repo3 = ZarPersistentAccountingRepository(
          db: db3,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo3.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo3.rehydrateFromSqlite();
        expectT02(repo3);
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
        inject: (cloud) => cloud.debugFailAfterCommittedRemapRemaining = 2,
        remaining: (cloud) => cloud.debugFailAfterCommittedRemapRemaining,
      );
      expect(stages['pre']!['remapCorrelation'], greaterThan(0));
      expect(stages['postsnap']!['remapCorrelation'], greaterThan(0));
      expect(stages['postcmt']!['remapCorrelation'], 0);
      expect(stages['pre']!['localTobObligations'], greaterThan(0));
      expect(stages['postsnap']!['serverMintedObligations'], greaterThan(0));
      expect(stages['postcmt']!['serverMintedObligations'], greaterThan(0));
      expect(stages['pre']!['ownedA'], '1');
      expect(stages['postsnap']!['ownedA'], '1');
      expect(stages['postcmt']!['ownedA'], '1');
      expect(stages['pre']!['carryA'], '8000000');
      expect(stages['postsnap']!['carryA'], '8000000');
      expect(stages['postcmt']!['carryA'], '8000000');
      expect(stages['pre']!['carryB'], '11000000');
      expect(stages['postsnap']!['carryB'], '11000000');
      expect(stages['postcmt']!['carryB'], '11000000');
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'lost acknowledgement after unique-piece sale replays without extra effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('dep');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'dep');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectT02(h.repo);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pB,
        quantity: '1',
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'dep-sell',
        idempotencyKey: 'dep-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sell.value!,
          pB.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(14000000),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 'dep-sd',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: pB),
        '0',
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
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: pB),
        '0',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: pA),
        '1',
      );
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'jewelry:piece:P-B',
        ).remaining,
        '0',
      );
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'jewelry:piece:P-A',
        ).carrying,
        BigInt.from(8000000),
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'atomic jewelry sale hold after concurrent same-piece sale; independent piece continues',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final a = await boot('atom');
      final cloudA = cloudFor(db: a.db, repo: a.repo, remote: a.remote);
      cloudA.debugCaptureAccountingPosts = true;
      await postPaidT02(h: a, prefix: 'atom');
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expectT02(a.repo);

      final sell = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pB,
        quantity: '1',
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'atom-sell',
        idempotencyKey: 'atom-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sell.value!,
          pB.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 'atom-sd',
      );
      final saleEventId = [
        for (final r in a.db.rawDatabase.select(
          "SELECT event_id FROM zar_acct_events WHERE idempotency_key = 'atom-sd'",
        ))
          '${r['event_id']}',
      ].single;
      expect(
        a.repo.memoryStore
                .costLayerForAsset('jewelry:piece:P-B')
                ?.carryingCostToman ??
            BigInt.zero,
        BigInt.zero,
      );

      final b = await openLocal('atom-b');
      final cloudB = cloudFor(db: b.db, repo: b.repo, remote: b.remote);
      cloudA.debugAfterFxSalePreflight = () async {
        final serverSnap = await b.remote.fetchAccountingSnapshot();
        expect(
          serverCostLayer(serverSnap, 'jewelry:piece:P-B').remaining,
          '1',
        );
        expect(
          serverCostLayer(serverSnap, 'jewelry:piece:P-B').carrying,
          BigInt.from(11000000),
        );
        b.db.applyServerAccountingSnapshot(
          serverSnap,
          workspaceId: pb!.workspaceId,
        );
        b.repo.rehydrateFromSqlite();
        final sellB = b.cmds.postSaleAgreement(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          personId: 'cust-f9',
          asset: pB,
          quantity: '1',
          amountToman: BigInt.from(14000000),
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          tradeId: 'atom-sell-b',
          idempotencyKey: 'atom-sell-b',
        );
        expect(sellB.allowed, isTrue, reason: sellB.denialFa);
        b.cmds.postDelivery(
          permissions: owner(),
          workspaceId: pb!.workspaceId,
          obligationId: jewelryObl(
            sellB.value!,
            pB.key,
            ZarObligationDirection.deliver,
          ),
          quantity: '1',
          cashboxId: cash,
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(hours: 2)),
          jewelryAttributes: pieceAttrs(),
          idempotencyKey: 'atom-sd-b',
        );
        await cloudB.drainOutbox();
        b.repo.rehydrateFromSqlite();
        expect(
          serverCostLayer(
            await b.remote.fetchAccountingSnapshot(),
            'jewelry:piece:P-B',
          ).remaining,
          '0',
        );
      };

      var precheckSawOwned = false;
      List<String>? afterConcurrentIdentity;
      final previous = cloudA.debugAfterFxSalePreflight;
      cloudA.debugAfterFxSalePreflight = () async {
        final beforeConcurrent = await a.remote.fetchAccountingSnapshot();
        expect(
          serverCostLayer(beforeConcurrent, 'jewelry:piece:P-B').remaining,
          '1',
        );
        precheckSawOwned = true;
        await previous!();
        final afterConcurrent = await a.remote.fetchAccountingSnapshot();
        expect(
          serverCostLayer(afterConcurrent, 'jewelry:piece:P-B').remaining,
          '0',
        );
        afterConcurrentIdentity = serverFinancialIdentity(afterConcurrent);
      };

      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(precheckSawOwned, isTrue);
      expect(afterConcurrentIdentity, isNotNull);
      final stalePosts = [
        for (final capture in cloudA.debugAccountingPostCaptures)
          if ('${capture.body['expectedCogsToman'] ?? ''}'.trim().isNotEmpty)
            capture,
      ];
      expect(stalePosts, isNotEmpty);
      final stale = stalePosts.last;
      expect('${stale.body['expectedCogsToman']}', '11000000');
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
      expect(
        [
          for (final e in (afterReject['events'] as List? ?? const []))
            '${(e as Map)['idempotencyKey'] ?? ''}',
        ].contains('atom-sd-b'),
        isTrue,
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
      expect(
        a.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: pA),
        '1',
      );

      final sellA = a.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pA,
        quantity: '1',
        amountToman: BigInt.from(10000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'atom-sell-a',
        idempotencyKey: 'atom-sell-a',
      );
      expect(sellA.allowed, isTrue, reason: sellA.denialFa);
      a.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sellA.value!,
          pA.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 3)),
        settleAmountToman: BigInt.from(10000000),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 'atom-sd-a',
      );
      await cloudA.drainOutbox();
      a.repo.rehydrateFromSqlite();
      expect(
        [
          for (final e in await serverEvents(a.remote))
            '${e['idempotencyKey'] ?? ''}',
        ].contains('atom-sd-a'),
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

  test('per-piece cost-only corruption is rejected atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('neg');
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await postPaidT02(h: h, prefix: 'neg');
    await cloud.drainOutbox();
    h.repo.rehydrateFromSqlite();
    expectT02(h.repo);
    final snap = await h.remote.fetchAccountingSnapshot();
    final before = financialIdentity(h.db);
    final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
    final layers = [
      for (final raw in (corrupted['costBasis'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ];
    Map<String, Object?> mutate(String key, String carrying) {
      final index = layers.indexWhere((row) {
        final payload = Map<String, Object?>.from(
          (row['data'] as Map?) ?? const {},
        );
        return '${row['assetIdentityKey'] ?? payload['assetIdentityKey'] ?? ''}' ==
            key;
      });
      expect(index, isNonNegative);
      final layer = Map<String, Object?>.from(layers[index]);
      final payload = Map<String, Object?>.from((layer['data'] as Map?) ?? {});
      payload['carryingCostToman'] = carrying;
      layer['data'] = payload;
      return layer;
    }

    corrupted['costBasis'] = [
      for (final row in layers)
        if ('${row['assetIdentityKey'] ?? (row['data'] as Map?)?['assetIdentityKey'] ?? ''}' ==
            'jewelry:piece:P-A')
          mutate('jewelry:piece:P-A', '9000000')
        else if ('${row['assetIdentityKey'] ?? (row['data'] as Map?)?['assetIdentityKey'] ?? ''}' ==
            'jewelry:piece:P-B')
          mutate('jewelry:piece:P-B', '10000000')
        else
          row,
    ];
    expect(
      () => h.db.applyServerAccountingSnapshot(
        corrupted,
        workspaceId: pb!.workspaceId,
      ),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    expectT02(h.repo);
    expect(financialIdentity(h.db), before);

    await injectLab({
      'kind': 'costLayer',
      'assetIdentityKey': 'jewelry:piece:P-A',
      'carryingCostToman': '9000000',
    });
    await injectLab({
      'kind': 'costLayer',
      'assetIdentityKey': 'jewelry:piece:P-B',
      'carryingCostToman': '10000000',
    });
    final corruptSnap = await h.remote.fetchAccountingSnapshot();
    expect(
      serverCostLayer(corruptSnap, 'jewelry:piece:P-A').carrying,
      BigInt.from(9000000),
    );
    expect(
      serverCostLayer(corruptSnap, 'jewelry:piece:P-B').carrying,
      BigInt.from(10000000),
    );
    expect(
      serverCostLayer(corruptSnap, 'jewelry:piece:P-A').carrying +
          serverCostLayer(corruptSnap, 'jewelry:piece:P-B').carrying,
      BigInt.from(19000000),
    );
    final beforeSync = financialIdentity(h.db);
    Object? pullError;
    try {
      await cloud.loadCompleteSnapshot();
    } on Object catch (error) {
      pullError = error;
    }
    expect(
      cloud.syncStatus.value == ZarCloudSyncStatus.degraded || pullError != null,
      isTrue,
    );
    expect('${cloud.accountingSyncError.value ?? pullError ?? ''}', isNotEmpty);
    h.repo.rehydrateFromSqlite();
    expectT02(h.repo);
    expect(financialIdentity(h.db), beforeSync);
    h.db.close();
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'backup restore and pull reconstruct unique piece identity and SID cost',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('bak');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'bak');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expectT02(h.repo);
      final backup = h.db.exportBackup(pb!.workspaceId);
      h.db.restoreBackup(backup, targetWorkspaceId: pb!.workspaceId);
      h.repo.rehydrateFromSqlite();
      expectT02(h.repo);
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expectT02(h.repo);
      expect(
        h.repo.memoryStore.jewelryCatalog.lookup('P-A')?.active,
        isTrue,
      );
      expect(
        h.repo.memoryStore.jewelryCatalog.lookup('P-B')?.active,
        isTrue,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'historical 1400 jewelry hold rejects new inventory posts atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('hist');
      h.db.saveIndustryConfig(pb!.workspaceId, {
        ...jewelryCaps().toMap(),
        ...ZarWorkspaceCapabilities(
          enabledActivities: {
            ZarBusinessActivity.jewelry,
            ZarBusinessActivity.meltedGold,
            ZarBusinessActivity.silver,
            ZarBusinessActivity.currencyFx,
          },
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              pA,
              pB,
              pD,
              ZarAssetIdentity.gold(fineness: '750'),
              ZarAssetIdentity.silver(fineness: '925'),
              ZarAssetIdentity.currency('USD'),
            ],
            defaultTradingAssetKey: pA.key,
            displayOrderKeys: [
              pA.key,
              pB.key,
              pD.key,
              'gold:750',
              'silver:925',
              'currency:USD',
            ],
          ),
        ).toMap(),
      });
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'hist');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final injected = await injectLab({
        'kind': 'historicalJewelryCarryingOnGold',
      });
      expect(injected['injected'], isTrue);
      expect((injected['remappedJournals'] as num?) ?? 0, greaterThan(0));
      final beforeSnap = await h.remote.fetchAccountingSnapshot();
      expect(
        journalAccountTotal(beforeSnap, 'acct-1430', debit: true),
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
        h.repo.memoryStore.historicalJewelryCarryingOnGoldUnproven(),
        isTrue,
      );
      final beforeIdentity = serverFinancialIdentity(beforeSnap);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'hist-jewelry-buy-denied-01',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-D',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '9000000',
            'tradeId': 'hist-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-gold-open-continue-01',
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
      final silver = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-silver-open-continue-01',
        'economicType': 'openingInventory',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'assetIdentityKey': 'silver:925',
          'quantity': '10',
          'unit': 'gram',
          'carryingCostToman': '20000000',
          'cashboxId': cash,
          'silverFinenessConfirmed': true,
        },
      });
      expect(silver['replayed'] == true, isFalse);
      final fx = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'hist-fx-open-continue-0001',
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
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'jewelry mapping conflict and truncated history fail closed on server',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('map');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'map-cash',
      );
      await cloud.drainOutbox();
      final injected = await injectLab({'kind': 'jewelryMappingConflict'});
      expect(injected['injected'], isTrue);
      final beforeIdentity = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'map-jewelry-buy-denied-01',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'map-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(
          isA<ZarPocketBaseException>().having(
            (e) => e.message.toLowerCase(),
            'message',
            contains('mapping'),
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
    'truncated jewelry history fail-closes new inventory and preserves gold/FX',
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
          'idempotencyKey': 'trunc-jewelry-buy-denied-01',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'trunc-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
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
    'HTTP T08 jewelry sale return restores SID and refunds cash separately',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t08');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 't08');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pB,
        quantity: '1',
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't08-sell',
        idempotencyKey: 't08-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final delivered = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sell.value!,
          pB.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 't08-sd',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final collect = h.cmds.postCollection(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        cashboxId: cash,
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 2)),
        obligationId: h.repo.memoryStore.obligations.values
            .firstWhere(
              (o) =>
                  o.economicKind ==
                      ZarObligationEconomicKind.recognizedReceivable &&
                  o.isOpen,
            )
            .obligationId,
        idempotencyKey: 't08-col',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      await buyPaidPiece(
        h: h,
        pieceId: 'P-D',
        amount: BigInt.from(9000000),
        prefix: 't08-d',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final beforeSnap = await h.remote.fetchAccountingSnapshot();
      expect(serverCash(beforeSnap), BigInt.from(986000000));
      final saleDeliveryId = serverEventId(beforeSnap, 't08-sd');
      final beforeNeg = serverFinancialIdentity(beforeSnap);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 't08-wrong-person-0001',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 4)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'sup-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'شخص اشتباه',
            'assetIdentityKey': 'jewelry:piece:P-B',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 't08-wrong-piece-00001',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 4)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'cust-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'قطعه اشتباه',
            'assetIdentityKey': 'jewelry:piece:P-A',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 't08-wrong-box-000001',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 4)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'cust-f9',
            'quantity': '1',
            'cashboxId': 'vault',
            'reason': 'صندوق اشتباه',
            'assetIdentityKey': 'jewelry:piece:P-B',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeNeg,
      );
      final ret = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 't08-sale-return-0001',
        'economicType': 'saleReturn',
        'effectiveAt': day.add(const Duration(hours: 4)).toIso8601String(),
        'payload': {
          'originalEventId': saleDeliveryId,
          'personId': 'cust-f9',
          'quantity': '1',
          'cashboxId': cash,
          'reason': 'برگشت کامل فروش جواهر',
          'assetIdentityKey': 'jewelry:piece:P-B',
        },
      });
      expect(ret['replayed'] == true, isFalse);
      final afterRet = await h.remote.fetchAccountingSnapshot();
      expect(
        serverCostLayer(afterRet, 'jewelry:piece:P-B').carrying,
        BigInt.from(11000000),
      );
      expect(
        serverCostLayer(afterRet, 'jewelry:piece:P-A').carrying +
            serverCostLayer(afterRet, 'jewelry:piece:P-B').carrying +
            serverCostLayer(afterRet, 'jewelry:piece:P-D').carrying,
        BigInt.from(28000000),
      );
      expect(
        serverOpenMoney(afterRet, kind: 'recognizedPayable'),
        BigInt.from(14000000),
      );
      expect(serverCash(afterRet), BigInt.from(986000000));
      final retEvent = serverEventId(afterRet, 't08-sale-return-0001');
      expect(
        journalEventAccount(afterRet, retEvent, 'acct-1430', debit: true),
        BigInt.from(11000000),
      );
      expect(
        journalEventAccount(afterRet, retEvent, 'acct-5000', debit: false),
        BigInt.from(11000000),
      );
      expect(
        journalEventAccount(afterRet, retEvent, 'acct-4190', debit: true),
        BigInt.from(14000000),
      );
      expect(
        journalEventAccount(afterRet, retEvent, 'acct-2100', debit: false),
        BigInt.from(14000000),
      );
      for (final acct in const [
        'acct-1400',
        'acct-1410',
        'acct-1420',
        'acct-4100',
        'acct-4200',
        'acct-4300',
        'acct-4400',
        'acct-4500',
      ]) {
        expect(journalEventAccount(afterRet, retEvent, acct, debit: true), BigInt.zero);
        expect(journalEventAccount(afterRet, retEvent, acct, debit: false), BigInt.zero);
      }
      String? apId;
      for (final raw in (afterRet['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['economicKind'] ?? ''}' == 'recognizedPayable' &&
            '${data['remainingQuantity'] ?? ''}' == '14000000') {
          apId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(apId, isNotNull);
      final refund = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 't08-refund-00000001',
        'economicType': 'payablePayment',
        'effectiveAt': day.add(const Duration(hours: 5)).toIso8601String(),
        'payload': {
          'personId': 'cust-f9',
          'cashboxId': cash,
          'amountToman': '14000000',
          'obligationId': apId,
        },
      });
      expect(refund['replayed'] == true, isFalse);
      expect(
        serverCash(await h.remote.fetchAccountingSnapshot()),
        BigInt.from(972000000),
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'HTTP T09 paid jewelry purchase return keeps cash until collection',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t09');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 't09-cash',
      );
      await buyPaidPiece(
        h: h,
        pieceId: 'P-A',
        amount: BigInt.from(8000000),
        prefix: 't09-a',
      );
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final before = await h.remote.fetchAccountingSnapshot();
      expect(serverCash(before), BigInt.from(992000000));
      final recvId = serverEventId(before, 't09-a-bd');
      final pret = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 't09-purchase-return-01',
        'economicType': 'purchaseReturn',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'originalEventId': recvId,
          'personId': 'sup-f9',
          'quantity': '1',
          'cashboxId': cash,
          'reason': 'برگشت کامل خرید جواهر',
          'assetIdentityKey': 'jewelry:piece:P-A',
        },
      });
      expect(pret['replayed'] == true, isFalse);
      final afterRet = await h.remote.fetchAccountingSnapshot();
      expect(serverCostLayer(afterRet, 'jewelry:piece:P-A').remaining, '0');
      expect(
        serverCostLayer(afterRet, 'jewelry:piece:P-A').carrying,
        BigInt.zero,
      );
      expect(
        serverOpenMoney(afterRet, kind: 'recognizedReceivable'),
        BigInt.from(8000000),
      );
      expect(serverCash(afterRet), BigInt.from(992000000));
      expect(journalAccountTotal(afterRet, 'acct-4100', debit: false), BigInt.zero);
      String? arId;
      for (final raw in (afterRet['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['economicKind'] ?? ''}' == 'recognizedReceivable' &&
            '${data['remainingQuantity'] ?? ''}' == '8000000') {
          arId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(arId, isNotNull);
      final collect = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 't09-collect-00000001',
        'economicType': 'collection',
        'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'cashboxId': cash,
          'amountToman': '8000000',
          'obligationId': arId,
        },
      });
      expect(collect['replayed'] == true, isFalse);
      expect(
        serverCash(await h.remote.fetchAccountingSnapshot()),
        BigInt.from(1000000000),
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'HTTP real incompatible jewelry accounts fail closed and gold continues',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('map2');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'map2-cash',
      );
      await cloud.drainOutbox();
      final injected = await injectLab({
        'kind': 'jewelryIncompatibleInventoryAccount',
      });
      expect(injected['injected'], isTrue);
      final beforeIdentity = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'map2-jewelry-buy-denied-01',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'map2-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'map2-gold-open-continue-01',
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
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP real incompatible 4600 mapping fails closed and gold continues',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('map4600');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'map4600-cash',
      );
      await cloud.drainOutbox();
      final injected = await injectLab({
        'kind': 'jewelryIncompatibleRevenueAccount',
      });
      expect(injected['injected'], isTrue);
      final beforeIdentity = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'map4600-jewelry-buy-denied',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'map4600-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'map4600-gold-open-continue',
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
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP jewelry transfer quantity 1 succeeds and fractional is rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('xfer');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'xfer');
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final before = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'xfer-frac-000000001',
          'economicType': 'transfer',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'fromCashboxId': cash,
            'toCashboxId': 'vault',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '0.5',
            'unit': 'piece',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        before,
      );
      final moved = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'xfer-full-000000001',
        'economicType': 'transfer',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'fromCashboxId': cash,
          'toCashboxId': 'vault',
          'assetIdentityKey': 'jewelry:piece:P-A',
          'quantity': '1',
          'unit': 'piece',
        },
      });
      expect(moved['replayed'] == true, isFalse);
      final after = await h.remote.fetchAccountingSnapshot();
      expect(
        serverCostLayer(after, 'jewelry:piece:P-A').carrying,
        BigInt.from(8000000),
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'HTTP jewelry lifecycle rejects reacquisition, serial clash, and isolates workspaces',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('life');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'life-cash',
      );
      final first = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'life-buy-pe-0000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-E',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '7000000',
          'tradeId': 'life-pe',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
          'certificate': 'CERT-1',
          'serial': 'SER 1',
        },
      });
      expect(first['replayed'] == true, isFalse);
      final replay = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'life-buy-pe-0000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-E',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '7000000',
          'tradeId': 'life-pe',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
          'certificate': 'CERT-1',
          'serial': 'SER 1',
        },
      });
      expect(replay['replayed'] == true, isTrue);
      final beforeDup = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'life-pending-dup-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'cust-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-E',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '7000000',
            'tradeId': 'life-pe-dup',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'life-cert-clash-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'cust-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-F',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '7000000',
            'tradeId': 'life-pf',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
            'certificate': ' cert-1 ',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeDup,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'HTTP jewelry custody receive/return rejects wrong owner location and conversion',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('custd');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'custd-cash',
      );
      await cloud.drainOutbox();
      final agree = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'custd-buy-ph-000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'personId': 'person-h',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-H',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '1000000',
          'tradeId': 'custd-ph',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(agree['replayed'] == true, isFalse);
      final snap = await h.remote.fetchAccountingSnapshot();
      String? oblId;
      for (final raw in (snap['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['assetIdentityKey'] ?? ''}' == 'jewelry:piece:P-H' &&
            '${data['direction'] ?? ''}' == 'receive') {
          oblId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(oblId, isNotNull);
      final recv = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'custd-recv-ph-00001',
        'economicType': 'delivery',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'obligationId': oblId,
          'quantity': '1',
          'unit': 'piece',
          'cashboxId': cash,
          'transferControl': false,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(recv['replayed'] == true, isFalse);
      final afterRecv = await h.remote.fetchAccountingSnapshot();
      expect(serverCash(afterRecv), BigInt.from(1000000000));
      expect(
        journalAccountTotal(afterRecv, 'acct-1430', debit: true),
        BigInt.zero,
      );
      String? custodyId;
      for (final raw in (afterRecv['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['economicKind'] ?? ''}' == 'custody' &&
            '${data['assetIdentityKey'] ?? ''}' == 'jewelry:piece:P-H') {
          custodyId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(custodyId, isNotNull);
      final beforeNeg = serverFinancialIdentity(afterRecv);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'custd-wrong-owner-001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': custodyId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'personId': 'cust-f9',
            'transferControl': false,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'custd-wrong-box-0001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': custodyId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': 'vault',
            'personId': 'person-h',
            'transferControl': false,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'custd-convert-000001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': custodyId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'personId': 'person-h',
            'transferControl': true,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeNeg,
      );
      final ret = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'custd-return-ph-0001',
        'economicType': 'delivery',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'obligationId': custodyId,
          'quantity': '1',
          'unit': 'piece',
          'cashboxId': cash,
          'personId': 'person-h',
          'transferControl': false,
        },
      });
      expect(ret['replayed'] == true, isFalse);
      expect(
        serverCash(await h.remote.fetchAccountingSnapshot()),
        BigInt.from(1000000000),
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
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

  test(
    'HTTP T14 missing jewelry cost and attributes fail closed',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('t14');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 't14-cash',
      );
      await cloudFor(db: h.db, repo: h.repo, remote: h.remote).drainOutbox();
      final before = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 't14-zero-amount-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '0',
            'tradeId': 't14-zero',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 't14-missing-metal-001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 't14-metal',
            'cashboxId': cash,
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        before,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP jewelry identity missing does not fall through to gold',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('idfb');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'idfb-cash',
      );
      await cloudFor(db: h.db, repo: h.repo, remote: h.remote).drainOutbox();
      final before = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'idfb-open-jewelry-0001',
          'economicType': 'openingInventory',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'assetType': 'jewelry',
            'fineness': '750',
            'quantity': '10',
            'carryingCostToman': '10000000',
            'cashboxId': cash,
            'metalNetGrams': '1',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'idfb-buy-jewelry-00001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetType': 'jewelry',
            'fineness': '750',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'idfb-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        before,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP historical jewelry hold rejects otherwise-valid delivery and return',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('histd');
      h.db.saveIndustryConfig(pb!.workspaceId, {
        ...jewelryCaps().toMap(),
        ...ZarWorkspaceCapabilities(
          enabledActivities: {
            ZarBusinessActivity.jewelry,
            ZarBusinessActivity.meltedGold,
            ZarBusinessActivity.currencyFx,
          },
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              pA,
              pB,
              pD,
              ZarAssetIdentity.gold(fineness: '750'),
              ZarAssetIdentity.currency('USD'),
            ],
            defaultTradingAssetKey: pA.key,
            displayOrderKeys: [
              pA.key,
              pB.key,
              pD.key,
              'gold:750',
              'currency:USD',
            ],
          ),
        ).toMap(),
      });
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'histd');
      await cloud.drainOutbox();
      final pending = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'histd-buy-pd-000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-D',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '9000000',
          'tradeId': 'histd-pd',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(pending['replayed'] == true, isFalse);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pB,
        quantity: '1',
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'histd-sell',
        idempotencyKey: 'histd-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final delivered = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sell.value!,
          pB.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 'histd-sd',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      final injected = await injectLab({
        'kind': 'historicalJewelryCarryingOnGold',
      });
      expect(injected['injected'], isTrue);
      final beforeSnap = await h.remote.fetchAccountingSnapshot();
      h.db.applyServerAccountingSnapshot(
        beforeSnap,
        workspaceId: pb!.workspaceId,
      );
      h.repo.rehydrateFromSqlite();
      final beforeIdentity = serverFinancialIdentity(beforeSnap);
      String? recvId;
      for (final raw in (beforeSnap['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['assetIdentityKey'] ?? ''}' == 'jewelry:piece:P-D' &&
            '${data['direction'] ?? ''}' == 'receive' &&
            '${data['remainingQuantity'] ?? ''}' != '0') {
          recvId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(recvId, isNotNull);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'histd-recv-denied-001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
          'payload': {
            'obligationId': recvId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final saleDeliveryId = serverEventId(
        await h.remote.fetchAccountingSnapshot(),
        'histd-sd',
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'histd-return-denied-01',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'cust-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'برگشت در تاریخچه ناقص',
            'assetIdentityKey': 'jewelry:piece:P-B',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIdentity,
      );
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'histd-gold-open-continue',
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
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'HTTP truncated jewelry history rejects otherwise-valid return',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('truncr');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await postPaidT02(h: h, prefix: 'truncr');
      await cloud.drainOutbox();
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        personId: 'cust-f9',
        asset: pB,
        quantity: '1',
        amountToman: BigInt.from(14000000),
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'truncr-sell',
        idempotencyKey: 'truncr-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final delivered = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: pb!.workspaceId,
        obligationId: jewelryObl(
          sell.value!,
          pB.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(hours: 1)),
        jewelryAttributes: pieceAttrs(),
        idempotencyKey: 'truncr-sd',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      await cloud.drainOutbox();
      File(
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_accounting_test_truncate_history',
      ).writeAsStringSync('1');
      final injected = await injectLab({
        'kind': 'forceTruncatedAccountingHistory',
      });
      expect(injected['truncated'], isTrue);
      final before = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      final saleDeliveryId = serverEventId(
        await h.remote.fetchAccountingSnapshot(),
        'truncr-sd',
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'truncr-return-denied-1',
          'economicType': 'saleReturn',
          'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
          'payload': {
            'originalEventId': saleDeliveryId,
            'personId': 'cust-f9',
            'quantity': '1',
            'cashboxId': cash,
            'reason': 'برگشت با تاریخچه truncated',
            'assetIdentityKey': 'jewelry:piece:P-B',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        before,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  Map<String, Object?> snapshotAccount(
    Map<String, Object?> snap,
    String logicalAccountId,
  ) {
    for (final raw in (snap['accounts'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = snapData(row);
      if ('${data['accountId'] ?? data['account_id'] ?? ''}' ==
          logicalAccountId) {
        return {'physicalId': '${row['id'] ?? ''}', 'data': data};
      }
    }
    throw StateError('missing logical account $logicalAccountId');
  }

  Future<String> jewelryReceiveObligation(
    ZarPocketBaseRepository remote,
    String assetKey,
  ) async {
    final snap = await remote.fetchAccountingSnapshot();
    for (final raw in (snap['obligations'] as List? ?? const [])) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = snapData(row);
      if ('${data['assetIdentityKey'] ?? ''}' == assetKey &&
          '${data['direction'] ?? ''}' == 'receive') {
        return '${row['id'] ?? data['obligationId'] ?? ''}';
      }
    }
    throw StateError('missing receive obligation for $assetKey');
  }

  test(
    'HTTP two authorized workspaces isolate jewelry mapping on one PocketBase',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('wsiso');
      final firstServer = pb!;
      final second = await firstServer.createAdditionalAuthorizedWorkspace(
        cashboxId: 'main-ws2',
        personIds: const ['sup-ws2', 'cust-ws2'],
      );
      expect(second.workspaceId, isNot(firstServer.workspaceId));
      final remote2 = ZarPocketBaseRepository(
        client: ZarPocketBaseClient(
          baseUrl: firstServer.baseUrl,
          requireHttps: false,
        )..authToken = second.token,
        workspaceId: second.workspaceId,
        businessId: second.workspaceId,
      );

      Future<void> paidCycle({
        required ZarPocketBaseRepository remote,
        required String workspaceId,
        required String personBuy,
        required String personSell,
        required String cashboxId,
        required String prefix,
        required String buyAmount,
        required String sellAmount,
      }) async {
        final cashPost = await remote.syncAccountingPost({
          'workspaceId': workspaceId,
          'idempotencyKey': '$prefix-cash-0000001',
          'economicType': 'contribution',
          'effectiveAt': day.subtract(const Duration(minutes: 1)).toIso8601String(),
          'payload': {'cashboxId': cashboxId, 'amountToman': '1000000000'},
        });
        expect(cashPost['replayed'] == true, isFalse);
        final buy = await remote.syncAccountingPost({
          'workspaceId': workspaceId,
          'idempotencyKey': '$prefix-buy-pe-000001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': personBuy,
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-E',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': buyAmount,
            'tradeId': '$prefix-pe',
            'cashboxId': cashboxId,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
            'certificate': 'CERT-1',
            'serial': 'SER 1',
          },
        });
        expect(buy['replayed'] == true, isFalse);
        final recvId = await jewelryReceiveObligation(
          remote,
          'jewelry:piece:P-E',
        );
        final recv = await remote.syncAccountingPost({
          'workspaceId': workspaceId,
          'idempotencyKey': '$prefix-recv-pe-00001',
          'economicType': 'delivery',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'obligationId': recvId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cashboxId,
            'transferControl': true,
          },
        });
        expect(recv['replayed'] == true, isFalse);
        final afterBuy = await remote.fetchAccountingSnapshot();
        expect(
          serverCostLayer(afterBuy, 'jewelry:piece:P-E').carrying,
          BigInt.parse(buyAmount),
        );
        final sell = await remote.syncAccountingPost({
          'workspaceId': workspaceId,
          'idempotencyKey': '$prefix-sell-pe-00001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'personId': personSell,
            'side': 'sell',
            'assetIdentityKey': 'jewelry:piece:P-E',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': sellAmount,
            'tradeId': '$prefix-pe-sell',
            'cashboxId': cashboxId,
          },
        });
        expect(sell['replayed'] == true, isFalse);
        String? deliverId;
        final sellSnap = await remote.fetchAccountingSnapshot();
        for (final raw in (sellSnap['obligations'] as List? ?? const [])) {
          final row = Map<String, Object?>.from(raw as Map);
          final data = snapData(row);
          if ('${data['assetIdentityKey'] ?? ''}' == 'jewelry:piece:P-E' &&
              '${data['direction'] ?? ''}' == 'deliver') {
            deliverId = '${row['id'] ?? data['obligationId'] ?? ''}';
          }
        }
        expect(deliverId, isNotNull);
        final deliver = await remote.syncAccountingPost({
          'workspaceId': workspaceId,
          'idempotencyKey': '$prefix-deliv-pe-0001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
          'payload': {
            'obligationId': deliverId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cashboxId,
            'transferControl': true,
          },
        });
        expect(deliver['replayed'] == true, isFalse);
      }

      await paidCycle(
        remote: h.remote,
        workspaceId: firstServer.workspaceId,
        personBuy: 'sup-f9',
        personSell: 'cust-f9',
        cashboxId: cash,
        prefix: 'ws1',
        buyAmount: '8000000',
        sellAmount: '14000000',
      );
      await paidCycle(
        remote: remote2,
        workspaceId: second.workspaceId,
        personBuy: 'sup-ws2',
        personSell: 'cust-ws2',
        cashboxId: 'main-ws2',
        prefix: 'ws2',
        buyAmount: '11000000',
        sellAmount: '15000000',
      );

      final snap1 = await h.remote.fetchAccountingSnapshot();
      final snap2 = await remote2.fetchAccountingSnapshot();
      final a1430 = snapshotAccount(snap1, 'acct-1430');
      final a4600 = snapshotAccount(snap1, 'acct-4600');
      final b1430 = snapshotAccount(snap2, 'acct-1430');
      final b4600 = snapshotAccount(snap2, 'acct-4600');
      expect(a1430['physicalId'], isNot(b1430['physicalId']));
      expect(a4600['physicalId'], isNot(b4600['physicalId']));
      expect(
        journalAccountTotal(snap1, 'acct-1430', debit: true),
        BigInt.from(8000000),
      );
      expect(
        journalAccountTotal(snap2, 'acct-1430', debit: true),
        BigInt.from(11000000),
      );
      expect(
        journalAccountTotal(snap1, 'acct-4600', debit: false),
        BigInt.from(14000000),
      );
      expect(
        journalAccountTotal(snap2, 'acct-4600', debit: false),
        BigInt.from(15000000),
      );
      expect(
        journalAccountTotal(snap1, 'acct-5000', debit: true),
        BigInt.from(8000000),
      );
      expect(
        journalAccountTotal(snap2, 'acct-5000', debit: true),
        BigInt.from(11000000),
      );

      final beforeDup = serverFinancialIdentity(snap1);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': firstServer.workspaceId,
          'idempotencyKey': 'ws1-cert-clash-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-F',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '7000000',
            'tradeId': 'ws1-pf',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
            'certificate': 'CERT-1',
            'serial': 'SER 1',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeDup,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'HTTP compatible alternate jewelry ID and occupied canonical ID fail closed',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('mapalt');
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'mapalt-cash',
      );
      await cloud.drainOutbox();
      final injected = await injectLab({
        'kind': 'jewelryAlternateCompatibleOccupiedRevenue',
      });
      expect(injected['injected'], isTrue);
      final beforeSnap = await h.remote.fetchAccountingSnapshot();
      final beforeIdentity = serverFinancialIdentity(beforeSnap);
      final beforeAccounts = jsonEncode(canonicalize(beforeSnap['accounts']));
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'mapalt-jewelry-buy-denied',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetIdentityKey': 'jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'mapalt-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final afterSnap = await h.remote.fetchAccountingSnapshot();
      expect(serverFinancialIdentity(afterSnap), beforeIdentity);
      expect(jsonEncode(canonicalize(afterSnap['accounts'])), beforeAccounts);
      final gold = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'mapalt-gold-open-continue',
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
        'idempotencyKey': 'mapalt-fx-open-continue-01',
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
    'HTTP jewelry intent with explicit gold identity is rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('idmix');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'idmix-cash',
      );
      await cloudFor(db: h.db, repo: h.repo, remote: h.remote).drainOutbox();
      final before = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'idmix-buy-goldkey-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetType': 'jewelry',
            'assetIdentityKey': 'gold:750',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'idmix-buy',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'idmix-buy-ws-key-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetType': 'jewelry',
            'assetIdentityKey': ' jewelry:piece:P-A',
            'quantity': '1',
            'unit': 'piece',
            'amountToman': '8000000',
            'tradeId': 'idmix-ws',
            'cashboxId': cash,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        before,
      );
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP G-R3b padded jewelry intent, delivery identity, custody and exact delivery',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('gr3b');
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000000000),
        actorId: pb!.userId,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'gr3b-cash',
      );
      await cloudFor(db: h.db, repo: h.repo, remote: h.remote).drainOutbox();
      final beforeIntent = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'gr3b-padded-intent-0001',
          'economicType': 'tradeAgreement',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'personId': 'sup-f9',
            'side': 'buy',
            'assetType': ' jewelry ',
            'assetIdentityKey': 'gold:750',
            'quantity': '10',
            'unit': 'gram',
            'amountToman': '8000000',
            'tradeId': 'gr3b-mix',
            'cashboxId': cash,
            'fineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeIntent,
      );

      final buy = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'gr3b-buy-pa-000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'personId': 'sup-f9',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-A',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '8000000',
          'tradeId': 'gr3b-pa',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(buy['replayed'] == true, isFalse);
      final recvId = await jewelryReceiveObligation(
        h.remote,
        'jewelry:piece:P-A',
      );
      final beforePad = serverFinancialIdentity(
        await h.remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'gr3b-pad-deliv-0001',
          'economicType': 'delivery',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'obligationId': recvId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'transferControl': true,
            'assetIdentityKey': ' jewelry:piece:P-A ',
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'gr3b-wrong-piece-001',
          'economicType': 'delivery',
          'effectiveAt': day.toIso8601String(),
          'payload': {
            'obligationId': recvId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'transferControl': true,
            'assetIdentityKey': 'jewelry:piece:P-B',
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforePad,
      );
      final recv = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'gr3b-exact-deliv-001',
        'economicType': 'delivery',
        'effectiveAt': day.toIso8601String(),
        'payload': {
          'obligationId': recvId,
          'quantity': '1',
          'unit': 'piece',
          'cashboxId': cash,
          'transferControl': true,
          'assetIdentityKey': 'jewelry:piece:P-A',
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(recv['replayed'] == true, isFalse);
      expect(
        serverCostLayer(
          await h.remote.fetchAccountingSnapshot(),
          'jewelry:piece:P-A',
        ).carrying,
        BigInt.from(8000000),
      );

      final buyH = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'gr3b-buy-ph-000001',
        'economicType': 'tradeAgreement',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'personId': 'person-h',
          'side': 'buy',
          'assetIdentityKey': 'jewelry:piece:P-H',
          'quantity': '1',
          'unit': 'piece',
          'amountToman': '1000000',
          'tradeId': 'gr3b-ph',
          'cashboxId': cash,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(buyH['replayed'] == true, isFalse);
      final recvHId = await jewelryReceiveObligation(
        h.remote,
        'jewelry:piece:P-H',
      );
      final recvH = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'gr3b-recv-ph-00001',
        'economicType': 'delivery',
        'effectiveAt': day.add(const Duration(hours: 1)).toIso8601String(),
        'payload': {
          'obligationId': recvHId,
          'quantity': '1',
          'unit': 'piece',
          'cashboxId': cash,
          'transferControl': false,
          'assetIdentityKey': 'jewelry:piece:P-H',
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(recvH['replayed'] == true, isFalse);
      String? custodyId;
      final afterRecvH = await h.remote.fetchAccountingSnapshot();
      for (final raw in (afterRecvH['obligations'] as List? ?? const [])) {
        final row = Map<String, Object?>.from(raw as Map);
        final data = snapData(row);
        if ('${data['economicKind'] ?? ''}' == 'custody' &&
            '${data['assetIdentityKey'] ?? ''}' == 'jewelry:piece:P-H') {
          custodyId = '${row['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(custodyId, isNotNull);
      final beforeConvert = serverFinancialIdentity(afterRecvH);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'gr3b-convert-000001',
          'economicType': 'delivery',
          'effectiveAt': day.add(const Duration(hours: 2)).toIso8601String(),
          'payload': {
            'obligationId': custodyId,
            'quantity': '1',
            'unit': 'piece',
            'cashboxId': cash,
            'personId': 'person-h',
            'transferControl': true,
            'metalNetGrams': '1',
            'stoneCarats': '0',
            'metalFineness': '750',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        serverFinancialIdentity(await h.remote.fetchAccountingSnapshot()),
        beforeConvert,
      );
      final retH = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'gr3b-return-ph-0001',
        'economicType': 'delivery',
        'effectiveAt': day.add(const Duration(hours: 3)).toIso8601String(),
        'payload': {
          'obligationId': custodyId,
          'quantity': '1',
          'unit': 'piece',
          'cashboxId': cash,
          'personId': 'person-h',
          'transferControl': false,
          'metalNetGrams': '1',
          'stoneCarats': '0',
          'metalFineness': '750',
        },
      });
      expect(retH['replayed'] == true, isFalse);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_workspace_membership.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Live disposable PocketBase HTTP witnesses for E2-TX-15 capture-only stocktake.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final openingAt = DateTime.utc(2026, 12, 28, 8);
  final cutoff = DateTime.utc(2026, 12, 28, 10);
  final later = DateTime.utc(2026, 12, 28, 11);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-15 lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-15 HTTP not executed');
  }

  Future<void> startLab() async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(tx15Dev: true);
  }

  ZarPocketBaseClient clientFor({String? token}) {
    final client = ZarPocketBaseClient(
      baseUrl: pb!.baseUrl,
      requireHttps: false,
    );
    client.authToken = token ?? pb!.token;
    return client;
  }

  ZarPocketBaseRepository remoteFor({String? token, String? workspaceId}) {
    return ZarPocketBaseRepository(
      client: clientFor(token: token),
      workspaceId: workspaceId ?? pb!.workspaceId,
      businessId: workspaceId ?? pb!.workspaceId,
    );
  }

  Future<Map<String, Object?>> post(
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

  Future<void> seedTillAndOpening(ZarPocketBaseClient client) async {
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_cashboxes',
        'id': 'vitrine-1',
        'workspaceId': pb!.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'seed-vitrine-1-tx15-http',
        'data': {
          'id': 'vitrine-1',
          'name': 'vitrine-1',
          'archived': false,
          'createdAt': openingAt.toIso8601String(),
          'updatedAt': openingAt.toIso8601String(),
          'createdBy': pb!.userId,
        },
      },
    );
    final remote = remoteFor();
    await post(
      remote,
      key: 'tx15-http-cash',
      type: 'contribution',
      payload: {'amountToman': '100000000', 'cashboxId': 'vitrine-1'},
    );
    await post(
      remote,
      key: 'tx15-http-open',
      type: 'openingInventory',
      payload: {
        'assetIdentityKey': 'gold:750',
        'quantity': '75.000',
        'carryingCostToman': '1500000000',
        'cashboxId': 'vitrine-1',
      },
      at: openingAt.add(const Duration(minutes: 1)),
    );
  }

  Map<String, Object?> observeBody({
    String observed = '74.500',
    String? book,
    String? difference,
    String key = 'tx15-http-a',
    String? cutoffAt,
    String reason = 'شمارش ویترین',
    String cashboxId = 'vitrine-1',
    String asset = 'gold:750',
    String unit = 'gram',
    String ownership = 'owned',
    String? workspaceId,
    String effectScope = 'confirmed',
  }) {
    return {
      'workspaceId': workspaceId ?? pb!.workspaceId,
      'cashboxId': cashboxId,
      'assetIdentityKey': asset,
      'unit': unit,
      'ownership': ownership,
      'cutoffAt': cutoffAt ?? cutoff.toIso8601String(),
      'observedQuantity': observed,
      'reason': reason,
      'idempotencyKey': key,
      if (book != null) 'bookQuantity': book,
      if (difference != null) 'difference': difference,
      'effectScope': effectScope,
    };
  }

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
    return value;
  }

  String financialIdentity(Map<String, Object?> snapshot) => jsonEncode(
    canonicalize({
      'events': snapshot['events'],
      'journals': snapshot['journals'],
      'movements': snapshot['movements'],
      'obligations': snapshot['obligations'],
      'fulfilments': snapshot['fulfilments'],
      'costBasis': snapshot['costBasis'],
      'accounts': snapshot['accounts'],
    }),
  );

  Map<String, Object?> observationData(Object? raw) {
    final map = Map<String, Object?>.from(raw as Map);
    final data = map['data'];
    if (data is Map) return Map<String, Object?>.from(data);
    return map;
  }

  String labDbPath() =>
      '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';

  String sqliteTableDump(String dbPath, String table) {
    final db = sqlite3.open(dbPath);
    try {
      final rows = db.select('SELECT id, data FROM $table ORDER BY id');
      return jsonEncode([
        for (final row in rows) {'id': '${row['id']}', 'data': row['data']},
      ]);
    } finally {
      db.close();
    }
  }

  String sqliteFinancialIdentity(String dbPath) {
    return jsonEncode({
      'events': sqliteTableDump(dbPath, 'zar_accounting_events'),
      'journals': sqliteTableDump(dbPath, 'zar_accounting_journals'),
      'movements': sqliteTableDump(dbPath, 'zar_accounting_movements'),
      'obligations': sqliteTableDump(dbPath, 'zar_accounting_obligations'),
      'fulfilments': sqliteTableDump(dbPath, 'zar_accounting_fulfilments'),
    });
  }

  Map<String, Object?> sqliteObservationData(String dbPath, String id) {
    final db = sqlite3.open(dbPath);
    try {
      final stored = db.select(
        'SELECT data FROM zar_accounting_stocktake_observations WHERE id = ?',
        [id],
      );
      return Map<String, Object?>.from(
        jsonDecode('${stored.first['data']}') as Map,
      );
    } finally {
      db.close();
    }
  }

  test('TX15-A HTTP capture-only observation and replay', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final client = clientFor();
    await seedTillAndOpening(client);
    final remote = remoteFor();
    final before = await remote.fetchAccountingSnapshot();
    final observed = await remote.syncStocktakeObserve(
      observeBody(book: '75', difference: '-0.5'),
    );
    final row = Map<String, Object?>.from(observed['observation'] as Map);
    expect('${row['bookQuantity']}', anyOf('75', '75.000'));
    expect('${row['observedQuantity']}', anyOf('74.5', '74.500'));
    expect('${row['difference']}', anyOf('-0.5', '-0.500'));
    final after = await remote.fetchAccountingSnapshot();
    expect(financialIdentity(after), financialIdentity(before));
    expect((after['stocktakeObservations'] as List).length, 1);
    final replay = await remote.syncStocktakeObserve(
      observeBody(book: '75', difference: '-0.5'),
    );
    expect(replay['replayed'], isTrue);
    final replaySnap = await remote.fetchAccountingSnapshot();
    expect((replaySnap['stocktakeObservations'] as List).length, 1);
    expect(financialIdentity(replaySnap), financialIdentity(before));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('TX15-A2 HTTP later sale keeps historical observation', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final client = clientFor();
    await seedTillAndOpening(client);
    final remote = remoteFor();
    await remote.syncStocktakeObserve(observeBody());
    await post(
      remote,
      key: 'tx15-http-sale',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'gold:750',
        'quantity': '1.000',
        'amountToman': '25000000',
        'tradeId': 'tx15-http-sale',
      },
      at: later,
    );
    final mid = await remote.fetchAccountingSnapshot();
    String? obligationId;
    for (final raw in (mid['obligations'] as List)) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['assetIdentityKey'] ?? data['assetIdentity']}' ==
              'gold:750' &&
          '${data['linkedTradeId'] ?? ''}' == 'tx15-http-sale') {
        obligationId = '${map['id']}';
      }
    }
    expect(obligationId, isNotNull);
    await post(
      remote,
      key: 'tx15-http-dlv',
      type: 'delivery',
      payload: {
        'obligationId': obligationId,
        'quantity': '1.000',
        'cashboxId': 'vitrine-1',
        'transferControl': true,
      },
      at: later.add(const Duration(minutes: 1)),
    );
    final after = await remote.fetchAccountingSnapshot();
    final observations = (after['stocktakeObservations'] as List)
        .map(observationData)
        .toList();
    expect(observations, hasLength(1));
    expect('${observations.single['bookQuantity']}', anyOf('75', '75.000'));
    expect(
      '${observations.single['observedQuantity']}',
      anyOf('74.5', '74.500'),
    );
    expect('${observations.single['difference']}', anyOf('-0.5', '-0.500'));
    expect(observations.single['cutoffAt'], cutoff.toIso8601String());
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('HTTP negatives reject atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final client = clientFor();
    await seedTillAndOpening(client);
    final remote = remoteFor();
    final before = financialIdentity(await remote.fetchAccountingSnapshot());

    Future<void> reject(Map<String, Object?> body) async {
      await expectLater(
        remote.syncStocktakeObserve(body),
        throwsA(isA<ZarPocketBaseException>()),
      );
    }

    await reject(observeBody(cutoffAt: '', key: 'no-cutoff'));
    await reject(observeBody(reason: '', key: 'no-reason'));
    await reject(observeBody(cashboxId: 'foreign-till', key: 'foreign-loc'));
    final mainCount = await remote.syncStocktakeObserve(
      observeBody(cashboxId: 'main', key: 'main-loc-basis', observed: '75.000'),
    );
    expect(
      '${(mainCount['observation'] as Map)['bookQuantity']}',
      anyOf('0', '0.000'),
    );
    expect(
      '${(mainCount['observation'] as Map)['difference']}',
      anyOf('75', '75.000'),
    );
    await reject(observeBody(unit: 'piece', key: 'wrong-unit'));
    await reject(observeBody(asset: 'gold:bad', key: 'bad-asset'));
    await reject(observeBody(book: '10', key: 'forged-book'));
    await reject(observeBody(difference: '1', key: 'forged-diff'));
    await reject(observeBody(book: '85', key: 'custody-presented-as-owned'));
    final custody = await remote.syncStocktakeObserve(
      observeBody(
        ownership: 'consignment',
        observed: '10.000',
        key: 'custody-basis-http',
      ),
    );
    expect(
      '${(custody['observation'] as Map)['bookQuantity']}',
      anyOf('0', '0.000'),
    );
    await expectLater(
      client.requestJson(
        'POST',
        '/api/zar/accounting/stocktake/adjust',
        body: {'workspaceId': pb!.workspaceId, 'kind': 'shortage'},
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final anon = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    await expectLater(
      anon.requestJson(
        'POST',
        '/api/zar/accounting/stocktake/observe',
        body: observeBody(key: 'anon'),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final after = await remote.fetchAccountingSnapshot();
    expect(financialIdentity(after), before);
    expect((after['stocktakeObservations'] as List?) ?? const [], hasLength(2));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('HTTP workspace isolation on one disposable PocketBase', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    await seedTillAndOpening(clientFor());
    final other = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'vitrine1ws2',
      personIds: const ['custws2'],
    );
    final otherRemote = remoteFor(
      token: other.token,
      workspaceId: other.workspaceId,
    );
    await expectLater(
      otherRemote.syncStocktakeObserve(
        observeBody(workspaceId: pb!.workspaceId, key: 'cross-ws-observe-key'),
      ),
      throwsA(
        anyOf(
          isA<ZarPocketBaseException>(),
          isA<ZarMembershipRevokedException>(),
        ),
      ),
    );
    final own = await remoteFor().fetchAccountingSnapshot();
    expect((own['stocktakeObservations'] as List?) ?? const [], isEmpty);
    final foreignSnap = await otherRemote.fetchAccountingSnapshot();
    expect(
      (foreignSnap['stocktakeObservations'] as List?) ?? const [],
      isEmpty,
    );

    final member = await pb!.createNonOwnerMember();
    final memberRemote = remoteFor(
      token: member.token,
      workspaceId: pb!.workspaceId,
    );
    final beforeMember = financialIdentity(
      await memberRemote.fetchAccountingSnapshot(),
    );
    await expectLater(
      memberRemote.syncStocktakeObserve(
        observeBody(key: 'non-owner-observe-key'),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final afterMember = await memberRemote.fetchAccountingSnapshot();
    expect(financialIdentity(afterMember), beforeMember);
    expect(
      (afterMember['stocktakeObservations'] as List?) ?? const [],
      isEmpty,
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('R1 HTTP complete basis beyond 5000 movements is 100g', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final client = clientFor();
    await seedTillAndOpening(client);
    final remote = remoteFor();
    final openingSnap = await remote.fetchAccountingSnapshot();
    String? openingEventId;
    for (final raw in openingSnap['events'] as List) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${map['idempotencyKey']}' == 'tx15-http-open') {
        openingEventId = '${map['id']}';
      }
    }
    expect(openingEventId, isNotNull);
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      labDb.execute('BEGIN IMMEDIATE');
      for (var i = 0; i < 4999; i++) {
        final id = 'u${i.toString().padLeft(14, '0')}';
        labDb.execute(
          '''INSERT INTO zar_accounting_movements
             (id, workspace, data, revision, created, updated)
             VALUES (?, ?, ?, 1, ?, ?)''',
          [
            id,
            pb!.workspaceId,
            jsonEncode({
              'eventId': openingEventId,
              'cashboxId': 'vitrine-1',
              'assetIdentity': 'gold:740',
              'quantityDelta': '1',
              'ownership': 'owned',
              'effectiveAt': openingAt
                  .add(Duration(minutes: 2, milliseconds: i))
                  .toIso8601String(),
            }),
            now,
            now,
          ],
        );
      }
      labDb.execute('COMMIT');
    } finally {
      labDb.close();
    }
    await post(
      remote,
      key: 'tx15-http-rel-25',
      type: 'openingInventory',
      payload: {
        'assetIdentityKey': 'gold:750',
        'quantity': '25.000',
        'carryingCostToman': '500000000',
        'cashboxId': 'vitrine-1',
      },
      at: openingAt.add(const Duration(minutes: 4)),
    );
    final observed = await remote.syncStocktakeObserve(
      observeBody(observed: '100.000', key: 'tx15-http-complete-100'),
    );
    expect(
      '${(observed['observation'] as Map)['bookQuantity']}',
      anyOf('100', '100.000'),
    );
  }, timeout: const Timeout(Duration(minutes: 12)));

  test('R1 HTTP before-cutoff delivery rejects stale 75g claim', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    await seedTillAndOpening(clientFor());
    final remote = remoteFor();
    await post(
      remote,
      key: 'tx15-http-before-sale',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'gold:750',
        'quantity': '1.000',
        'amountToman': '25000000',
        'tradeId': 'tx15-http-before-sale',
      },
      at: cutoff.subtract(const Duration(minutes: 2)),
    );
    final mid = await remote.fetchAccountingSnapshot();
    String? obligationId;
    for (final raw in (mid['obligations'] as List)) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['linkedTradeId'] ?? ''}' == 'tx15-http-before-sale' &&
          '${data['assetIdentityKey'] ?? data['assetIdentity']}' ==
              'gold:750') {
        obligationId = '${map['id']}';
      }
    }
    expect(obligationId, isNotNull);
    await post(
      remote,
      key: 'tx15-http-before-dlv',
      type: 'delivery',
      payload: {
        'obligationId': obligationId,
        'quantity': '1.000',
        'cashboxId': 'vitrine-1',
        'transferControl': true,
      },
      at: cutoff.subtract(const Duration(minutes: 1)),
    );
    final before = financialIdentity(await remote.fetchAccountingSnapshot());
    await expectLater(
      remote.syncStocktakeObserve(
        observeBody(book: '75', key: 'tx15-http-stale-75'),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final afterReject = await remote.fetchAccountingSnapshot();
    expect(financialIdentity(afterReject), before);
    expect(
      (afterReject['stocktakeObservations'] as List?) ?? const [],
      isEmpty,
    );
    final fresh = await remote.syncStocktakeObserve(
      observeBody(
        observed: '74.500',
        book: '74',
        difference: '0.5',
        key: 'tx15-http-fresh-74',
      ),
    );
    expect(
      '${(fresh['observation'] as Map)['bookQuantity']}',
      anyOf('74', '74.000'),
    );
    expect(
      '${(fresh['observation'] as Map)['difference']}',
      anyOf('0.5', '0.500'),
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test(
    'R2 HTTP identity and precision negatives plus exact difference',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      Future<void> reject(Map<String, Object?> body) {
        return expectLater(
          remote.syncStocktakeObserve(body),
          throwsA(isA<ZarPocketBaseException>()),
        );
      }

      await reject(
        observeBody(asset: 'gold:750:other', key: 'http-gold-other'),
      );
      await reject(
        observeBody(
          asset: 'jewelry:piece:',
          unit: 'piece',
          observed: '0',
          key: 'http-jwl-empty',
        ),
      );
      await reject(
        observeBody(
          asset: 'mgold:piece:a:b',
          unit: 'piece',
          observed: '0',
          key: 'http-mg-colon',
        ),
      );
      final precise = await remote.syncStocktakeObserve(
        observeBody(observed: '0.000000000000001', key: 'http-precise'),
      );
      expect(
        '${(precise['observation'] as Map)['difference']}',
        '-74.999999999999999',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4 identical logical key in two workspaces stays independent',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final other = await pb!.createAdditionalAuthorizedWorkspace(
        cashboxId: 'vitrine1ws2',
        personIds: const ['custws2'],
      );
      final otherRemote = remoteFor(
        token: other.token,
        workspaceId: other.workspaceId,
      );
      await post(
        otherRemote,
        key: 'tx15-http-cash-ws2',
        type: 'contribution',
        payload: {'amountToman': '100000000', 'cashboxId': 'vitrine1ws2'},
      );
      await post(
        otherRemote,
        key: 'tx15-http-open-ws2',
        type: 'openingInventory',
        payload: {
          'assetIdentityKey': 'gold:750',
          'quantity': '75.000',
          'carryingCostToman': '1500000000',
          'cashboxId': 'vitrine1ws2',
        },
        at: openingAt.add(const Duration(minutes: 1)),
      );
      const shared = 'tx15-shared-logical-key';
      final first = await remoteFor().syncStocktakeObserve(
        observeBody(key: shared),
      );
      final second = await otherRemote.syncStocktakeObserve(
        observeBody(
          key: shared,
          workspaceId: other.workspaceId,
          cashboxId: 'vitrine1ws2',
        ),
      );
      final firstId = '${(first['observation'] as Map)['observationId']}';
      final secondId = '${(second['observation'] as Map)['observationId']}';
      expect(firstId, isNot(secondId));
      expect(
        ((await remoteFor().fetchAccountingSnapshot())['stocktakeObservations']
                as List)
            .length,
        1,
      );
      expect(
        ((await otherRemote.fetchAccountingSnapshot())['stocktakeObservations']
                as List)
            .length,
        1,
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'concurrent later sale does not rewrite historical observation',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      await Future.wait([
        remote.syncStocktakeObserve(observeBody(key: 'tx15-http-race')),
        post(
          remote,
          key: 'tx15-http-race-sale',
          type: 'tradeAgreement',
          payload: {
            'personId': 'cust-f9',
            'side': 'sell',
            'assetIdentityKey': 'gold:750',
            'quantity': '1.000',
            'amountToman': '25000000',
            'tradeId': 'tx15-http-race-sale',
          },
          at: later,
        ),
      ]);
      final snap = await remote.fetchAccountingSnapshot();
      final row = observationData(
        (snap['stocktakeObservations'] as List).first,
      );
      expect('${row['bookQuantity']}', anyOf('75', '75.000'));
      expect('${row['observedQuantity']}', anyOf('74.5', '74.500'));
      expect('${row['cutoffAt']}', cutoff.toIso8601String());
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'R1 HTTP concurrent before-cutoff delivery never accepts stale 75g',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      await post(
        remote,
        key: 'tx15-http-race-sale-before',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'gold:750',
          'quantity': '1.000',
          'amountToman': '25000000',
          'tradeId': 'tx15-http-race-sale-before',
        },
        at: cutoff.subtract(const Duration(minutes: 2)),
      );
      final mid = await remote.fetchAccountingSnapshot();
      String? obligationId;
      for (final raw in (mid['obligations'] as List)) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['linkedTradeId'] ?? ''}' == 'tx15-http-race-sale-before' &&
            '${data['assetIdentityKey'] ?? data['assetIdentity']}' ==
                'gold:750') {
          obligationId = '${map['id']}';
        }
      }
      expect(obligationId, isNotNull);
      Object? observeError;
      await Future.wait([
        remote
            .syncStocktakeObserve(
              observeBody(book: '75', key: 'tx15-http-move-race'),
            )
            .then(
              (_) {},
              onError: (Object error) {
                observeError = error;
              },
            ),
        post(
          remote,
          key: 'tx15-http-race-dlv-before',
          type: 'delivery',
          payload: {
            'obligationId': obligationId,
            'quantity': '1.000',
            'cashboxId': 'vitrine-1',
            'transferControl': true,
          },
          at: cutoff.subtract(const Duration(minutes: 1)),
        ),
      ]);
      final snap = await remote.fetchAccountingSnapshot();
      final observations = (snap['stocktakeObservations'] as List?) ?? const [];
      if (observations.isEmpty) {
        expect(observeError, isNotNull);
      } else {
        final row = observationData(observations.first);
        expect('${row['bookQuantity']}', isNot(anyOf('74', '74.000')));
        expect('${row['bookQuantity']}', anyOf('75', '75.000'));
      }
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(book: '75', key: 'tx15-http-after-race-stale'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('same-key conflicting HTTP replay is rejected', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    await seedTillAndOpening(clientFor());
    final remote = remoteFor();
    await remote.syncStocktakeObserve(observeBody());
    await expectLater(
      remote.syncStocktakeObserve(observeBody(observed: '70.000')),
      throwsA(isA<ZarPocketBaseException>()),
    );
    final snap = await remote.fetchAccountingSnapshot();
    final row = observationData((snap['stocktakeObservations'] as List).first);
    expect('${row['observedQuantity']}', anyOf('74.5', '74.500'));
  }, timeout: const Timeout(Duration(minutes: 3)));

  Future<String> openingEventId(ZarPocketBaseRepository remote) async {
    final snap = await remote.fetchAccountingSnapshot();
    for (final raw in snap['events'] as List) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${map['idempotencyKey']}' == 'tx15-http-open') {
        return '${map['id']}';
      }
    }
    fail('opening event missing');
  }

  Future<void> insertLabMovement({
    required String id,
    required Map<String, Object?> data,
  }) async {
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      labDb.execute(
        '''INSERT INTO zar_accounting_movements
           (id, workspace, data, revision, created, updated)
           VALUES (?, ?, ?, 1, ?, ?)''',
        [id, pb!.workspaceId, jsonEncode(data), now, now],
      );
    } finally {
      labDb.close();
    }
  }

  test(
    'R1a HTTP orphan and missing quantityDelta fail closed in both scopes',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final eventId = await openingEventId(remote);
      await insertLabMovement(
        id: 'tx15orphanmv0001',
        data: {
          'eventId': 'missingevent0001',
          'cashboxId': 'vitrine-1',
          'assetIdentity': 'gold:750',
          'quantityDelta': '25.000',
          'ownership': 'owned',
          'effectiveAt': cutoff
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
        },
      );
      final beforeOrphan = financialIdentity(
        await remote.fetchAccountingSnapshot(),
      );
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(
            observed: '74.500',
            key: 'tx15-http-orphan-op',
            effectScope: 'operational',
          ),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(observed: '74.500', key: 'tx15-http-orphan-cf'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        financialIdentity(await remote.fetchAccountingSnapshot()),
        beforeOrphan,
      );
      expect(
        ((await remote.fetchAccountingSnapshot())['stocktakeObservations']
                as List?) ??
            const [],
        isEmpty,
      );

      await startLab();
      await seedTillAndOpening(clientFor());
      final remoteDelta = remoteFor();
      final openId = await openingEventId(remoteDelta);
      await insertLabMovement(
        id: 'tx15missdelta001',
        data: {
          'eventId': openId,
          'cashboxId': 'vitrine-1',
          'assetIdentity': 'gold:750',
          'ownership': 'owned',
          'effectiveAt': cutoff
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
        },
      );
      final beforeDelta = financialIdentity(
        await remoteDelta.fetchAccountingSnapshot(),
      );
      await expectLater(
        remoteDelta.syncStocktakeObserve(
          observeBody(key: 'tx15-http-delta-op', effectScope: 'operational'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remoteDelta.syncStocktakeObserve(
          observeBody(key: 'tx15-http-delta-cf'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        financialIdentity(await remoteDelta.fetchAccountingSnapshot()),
        beforeDelta,
      );
      expect(eventId, isNotEmpty);

      await startLab();
      await seedTillAndOpening(clientFor());
      final remoteStatus = remoteFor();
      final statusEventId = await openingEventId(remoteStatus);
      final statusDbPath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
      final statusDb = sqlite3.open(statusDbPath);
      try {
        final rows = statusDb.select(
          'SELECT data FROM zar_accounting_events WHERE id = ?',
          [statusEventId],
        );
        final data = Map<String, Object?>.from(
          jsonDecode('${rows.first['data']}') as Map,
        );
        data['syncStatus'] = 'not-a-status';
        statusDb.execute(
          'UPDATE zar_accounting_events SET data = ? WHERE id = ?',
          [jsonEncode(data), statusEventId],
        );
      } finally {
        statusDb.close();
      }
      final beforeStatus = financialIdentity(
        await remoteStatus.fetchAccountingSnapshot(),
      );
      await expectLater(
        remoteStatus.syncStocktakeObserve(
          observeBody(key: 'tx15-http-status-op', effectScope: 'operational'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remoteStatus.syncStocktakeObserve(
          observeBody(key: 'tx15-http-status-cf'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      expect(
        financialIdentity(await remoteStatus.fetchAccountingSnapshot()),
        beforeStatus,
      );
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'R3a-final recordedAt-only snapshot and replay corruption is rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-r3af'),
      );
      final originalRow = Map<String, Object?>.from(
        original['observation'] as Map,
      );
      final before = financialIdentity(await remote.fetchAccountingSnapshot());
      final snap = await remote.fetchAccountingSnapshot();
      final rows = [
        for (final raw in snap['stocktakeObservations'] as List)
          Map<String, Object?>.from(raw as Map),
      ];
      final data = Map<String, Object?>.from(rows.first['data'] as Map);
      final originalSeal = '${data['authoritySeal'] ?? ''}';
      final originalFingerprint = '${data['payloadFingerprint'] ?? ''}';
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
      await expectLater(
        remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(book: '75', difference: '-0.5', key: 'tx15-http-r3af'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final labDb2 = sqlite3.open(dbPath);
      try {
        final stored = labDb2.select(
          'SELECT data FROM zar_accounting_stocktake_observations WHERE id = ?',
          ['${rows.first['id']}'],
        );
        final storedData = jsonDecode('${stored.first['data']}') as Map;
        expect('${storedData['recordedAt']}', '2030-01-01T00:00:00.000Z');
        expect('${storedData['authoritySeal']}', originalSeal);
        expect('${storedData['payloadFingerprint']}', originalFingerprint);
        expect(
          '${storedData['observationId']}',
          '${originalRow['observationId']}',
        );
      } finally {
        labDb2.close();
      }
      expect(before, isNotEmpty);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a-final fresh POST contradictory captureBasis is rejected before commit',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final before = await remote.fetchAccountingSnapshot();
      final body = observeBody(
        book: '75',
        difference: '-0.5',
        key: 'tx15-http-r4af-a',
      );
      body['captureBasis'] = ['key-other'];
      await expectLater(
        remote.syncStocktakeObserve(body),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final after = await remote.fetchAccountingSnapshot();
      expect((after['stocktakeObservations'] as List), isEmpty);
      expect(financialIdentity(after), financialIdentity(before));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a-final captureBasis-only replay with original fingerprint is rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-r4af-c'),
      );
      final originalRow = Map<String, Object?>.from(
        original['observation'] as Map,
      );
      final before = financialIdentity(await remote.fetchAccountingSnapshot());
      final replay = observeBody(
        book: '75',
        difference: '-0.5',
        key: 'tx15-http-r4af-c',
      );
      replay['payloadFingerprint'] = originalRow['payloadFingerprint'];
      replay['captureBasis'] = ['key-other'];
      await expectLater(
        remote.syncStocktakeObserve(replay),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final snap = await remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List).length, 1);
      final row = observationData(
        (snap['stocktakeObservations'] as List).single,
      );
      expect('${row['observationId']}', '${originalRow['observationId']}');
      expect(
        '${row['payloadFingerprint']}',
        '${originalRow['payloadFingerprint']}',
      );
      expect('${row['recordedAt']}', '${originalRow['recordedAt']}');
      expect(financialIdentity(snap), before);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a-final exact replay after later movement keeps original committed basis',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-r4af-f'),
      );
      final originalRow = Map<String, Object?>.from(
        original['observation'] as Map,
      );
      await post(
        remote,
        key: 'tx15-http-r4af-f-plus',
        type: 'openingInventory',
        payload: {
          'assetIdentityKey': 'gold:750',
          'quantity': '25.000',
          'carryingCostToman': '500000000',
          'cashboxId': 'vitrine-1',
        },
        at: cutoff.subtract(const Duration(minutes: 2)),
      );
      final replayBody = observeBody(
        book: '75',
        difference: '-0.5',
        key: 'tx15-http-r4af-f',
      );
      replayBody['payloadFingerprint'] = originalRow['payloadFingerprint'];
      replayBody['captureBasis'] = originalRow['captureBasis'];
      final replay = await remote.syncStocktakeObserve(replayBody);
      expect(replay['replayed'], isTrue);
      final replayRow = Map<String, Object?>.from(replay['observation'] as Map);
      expect('${replayRow['bookQuantity']}', anyOf('75', '75.000'));
      expect(
        jsonEncode(replayRow['captureBasis']),
        jsonEncode(originalRow['captureBasis']),
      );
      expect('${replayRow['recordedAt']}', '${originalRow['recordedAt']}');
      expect(
        '${replayRow['authoritySeal']}',
        '${originalRow['authoritySeal']}',
      );
      expect(
        '${replayRow['observationId']}',
        '${originalRow['observationId']}',
      );
      expect(
        '${replayRow['payloadFingerprint']}',
        '${originalRow['payloadFingerprint']}',
      );
      final snap = await remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List).length, 1);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'sealed-replay captureBasis-only stored corruption rejects snapshot and direct replay',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(
          book: '75',
          difference: '-0.5',
          key: 'tx15-http-sealed-replay',
        ),
      );
      final originalRow = Map<String, Object?>.from(
        original['observation'] as Map,
      );
      final originalBasis = jsonEncode(originalRow['captureBasis']);
      expect(originalBasis, isNot(jsonEncode(['key-corrupted'])));
      final dbPath = labDbPath();
      final beforeFinancial = sqliteFinancialIdentity(dbPath);
      final snap = await remote.fetchAccountingSnapshot();
      final rows = [
        for (final raw in snap['stocktakeObservations'] as List)
          Map<String, Object?>.from(raw as Map),
      ];
      final data = Map<String, Object?>.from(rows.first['data'] as Map);
      final originalSeal = '${data['authoritySeal'] ?? ''}';
      final originalFingerprint = '${data['payloadFingerprint'] ?? ''}';
      data['captureBasis'] = ['key-corrupted'];
      final labDb = sqlite3.open(dbPath);
      try {
        labDb.execute(
          'UPDATE zar_accounting_stocktake_observations SET data = ? WHERE id = ?',
          [jsonEncode(data), '${rows.first['id']}'],
        );
      } finally {
        labDb.close();
      }
      final mutated = sqliteObservationData(dbPath, '${rows.first['id']}');
      expect(
        jsonEncode(mutated['captureBasis']),
        jsonEncode(['key-corrupted']),
      );
      expect('${mutated['authoritySeal']}', originalSeal);
      expect('${mutated['payloadFingerprint']}', originalFingerprint);

      await expectLater(
        remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final afterSnapshot = sqliteObservationData(
        dbPath,
        '${rows.first['id']}',
      );
      expect(
        jsonEncode(afterSnapshot['captureBasis']),
        jsonEncode(['key-corrupted']),
      );
      expect('${afterSnapshot['authoritySeal']}', originalSeal);
      expect('${afterSnapshot['payloadFingerprint']}', originalFingerprint);
      expect(sqliteFinancialIdentity(dbPath), beforeFinancial);

      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(
            book: '75',
            difference: '-0.5',
            key: 'tx15-http-sealed-replay',
          ),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final afterReplay = sqliteObservationData(dbPath, '${rows.first['id']}');
      expect(
        jsonEncode(afterReplay['captureBasis']),
        jsonEncode(['key-corrupted']),
      );
      expect('${afterReplay['authoritySeal']}', originalSeal);
      expect('${afterReplay['payloadFingerprint']}', originalFingerprint);
      expect(
        '${afterReplay['observationId']}',
        '${originalRow['observationId']}',
      );
      expect('${afterReplay['recordedAt']}', '${originalRow['recordedAt']}');
      expect(sqliteFinancialIdentity(dbPath), beforeFinancial);

      final countDb = sqlite3.open(dbPath);
      try {
        final count = countDb.select(
          'SELECT COUNT(*) AS n FROM zar_accounting_stocktake_observations',
        );
        expect(count.first['n'], 1);
      } finally {
        countDb.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'sealed-replay healthy exact replay preserves original authority',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-sealed-ok'),
      );
      final originalRow = Map<String, Object?>.from(
        original['observation'] as Map,
      );
      final replay = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-sealed-ok'),
      );
      expect(replay['replayed'], isTrue);
      final replayRow = Map<String, Object?>.from(replay['observation'] as Map);
      expect(
        '${replayRow['observationId']}',
        '${originalRow['observationId']}',
      );
      expect('${replayRow['recordedAt']}', '${originalRow['recordedAt']}');
      expect(
        jsonEncode(replayRow['captureBasis']),
        jsonEncode(originalRow['captureBasis']),
      );
      expect(
        '${replayRow['payloadFingerprint']}',
        '${originalRow['payloadFingerprint']}',
      );
      expect(
        '${replayRow['authoritySeal']}',
        '${originalRow['authoritySeal']}',
      );
      final snap = await remote.fetchAccountingSnapshot();
      expect((snap['stocktakeObservations'] as List).length, 1);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'R4a HTTP contradictory replay difference unit and scope are rejected',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      await seedTillAndOpening(clientFor());
      final remote = remoteFor();
      final original = await remote.syncStocktakeObserve(
        observeBody(book: '75', difference: '-0.5', key: 'tx15-http-r4a'),
      );
      final before = financialIdentity(await remote.fetchAccountingSnapshot());
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(book: '75', difference: '99', key: 'tx15-http-r4a'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(unit: 'piece', key: 'tx15-http-r4a'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        remote.syncStocktakeObserve(
          observeBody(key: 'tx15-http-bad-scope', effectScope: 'definite'),
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final snap = await remote.fetchAccountingSnapshot();
      expect(financialIdentity(snap), before);
      final row = observationData(
        (snap['stocktakeObservations'] as List).single,
      );
      expect(
        '${row['observationId']}',
        '${(original['observation'] as Map)['observationId']}',
      );
      expect('${row['difference']}', anyOf('-0.5', '-0.500'));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  tearDown(() async {
    await pb?.close();
    pb = null;
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_workspace_membership.dart';
import 'package:flutter_test/flutter_test.dart';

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
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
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
      'effectScope': 'confirmed',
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
      if ('${data['assetIdentityKey'] ?? data['assetIdentity']}' == 'gold:750' &&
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
    expect(
      (after['stocktakeObservations'] as List?) ?? const [],
      hasLength(2),
    );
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
    expect((foreignSnap['stocktakeObservations'] as List?) ?? const [], isEmpty);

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
    expect((afterMember['stocktakeObservations'] as List?) ?? const [], isEmpty);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('concurrent later sale does not rewrite historical observation', () async {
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
    final row = observationData((snap['stocktakeObservations'] as List).first);
    expect('${row['bookQuantity']}', anyOf('75', '75.000'));
    expect('${row['observedQuantity']}', anyOf('74.5', '74.500'));
    expect('${row['cutoffAt']}', cutoff.toIso8601String());
  }, timeout: const Timeout(Duration(minutes: 3)));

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

  tearDown(() async {
    await pb?.close();
    pb = null;
  });
}

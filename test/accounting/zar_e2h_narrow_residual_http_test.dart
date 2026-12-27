import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Disposable PocketBase witnesses for H-R2b chronology.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final d0 = DateTime.utc(2026, 12, 26, 10);
  final d1 = DateTime.utc(2026, 12, 27, 10);
  final d2 = DateTime.utc(2026, 12, 28, 10);
  final d3 = DateTime.utc(2026, 12, 29, 10);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) fail('PocketBase E2-H narrow lab was not started');
    markTestSkipped('PocketBase binary absent; E2-H narrow HTTP not executed');
  }

  Future<void> startLab() async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    client.authToken = pb!.token;
    for (final id in ['C1', 'S1']) {
      await client.requestJson(
        'POST',
        '/api/zar/write/upsert',
        body: {
          'collection': 'zar_people',
          'id': id,
          'workspaceId': pb!.workspaceId,
          'expectedRevision': 0,
          'idempotencyKey': 'e2h-nrw-$id-${pb!.workspaceId}',
          'data': {
            'id': id,
            'displayName': id,
            'archived': false,
            'createdAt': '2026-12-01T00:00:00.000Z',
            'updatedAt': '2026-12-01T00:00:00.000Z',
            'createdBy': pb!.userId,
          },
        },
      );
    }
  }

  ZarPocketBaseRepository remoteFor() {
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    client.authToken = pb!.token;
    return ZarPocketBaseRepository(
      client: client,
      workspaceId: pb!.workspaceId,
      businessId: pb!.workspaceId,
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
      'effectiveAt': (at ?? d0).toIso8601String(),
      'payload': payload,
    });
  }

  Future<Map<String, Object?>> snap(ZarPocketBaseRepository remote) =>
      remote.fetchAccountingSnapshot();

  String canonical(Map<String, Object?> snapshot) {
    Object? norm(Object? raw) {
      if (raw is Map) {
        final keys = raw.keys.map((k) => '$k').toList()..sort();
        return {for (final key in keys) key: norm(raw[key])};
      }
      if (raw is List) {
        final list = [for (final item in raw) norm(item)];
        list.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
        return list;
      }
      return raw;
    }

    return jsonEncode({
      'events': norm(snapshot['events']),
      'journals': norm(snapshot['journals']),
      'movements': norm(snapshot['movements']),
      'obligations': norm(snapshot['obligations']),
      'fulfilments': norm(snapshot['fulfilments']),
    });
  }

  BigInt journalRoleNet(Map<String, Object?> snapshot, String role) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final raw in (snapshot['journals'] as List? ?? const [])) {
      final data = Map<String, Object?>.from(((raw as Map)['data'] as Map?) ?? raw);
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        if ('${line['accountRole'] ?? ''}' != role) continue;
        debit += BigInt.parse('${line['debitToman'] ?? 0}');
        credit += BigInt.parse('${line['creditToman'] ?? 0}');
      }
    }
    return debit - credit;
  }

  String eventIdByKey(Map<String, Object?> snapshot, String key) {
    for (final raw in (snapshot['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['idempotencyKey'] ?? map['idempotencyKey'] ?? ''}' == key) {
        return '${map['id'] ?? data['eventId'] ?? ''}';
      }
    }
    fail('event $key missing');
  }

  String openObligation(Map<String, Object?> snapshot, String personId, String amount) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId']}' == personId &&
          '${data['remainingQuantity']}' == amount) {
        return '${map['id'] ?? data['obligationId']}';
      }
    }
    fail('open obligation $personId $amount missing');
  }

  Future<void> seedBanks(ZarPocketBaseRepository remote, String prefix) async {
    await post(
      remote,
      key: '$prefix-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await post(
      remote,
      key: '$prefix-reg-a',
      type: 'bankAccountRegister',
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
    );
    await post(
      remote,
      key: '$prefix-open-a',
      type: 'bankOpening',
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
    );
  }

  Future<void> reject(
    ZarPocketBaseRepository remote,
    String key,
    String type,
    Map<String, Object?> payload, {
    DateTime? at,
  }) async {
    final before = await snap(remote);
    await expectLater(
      post(remote, key: key, type: type, payload: payload, at: at),
      throwsA(anything),
    );
    final after = await snap(remote);
    expect(canonical(after), canonical(before));
  }

  test('HTTP H-R2b D1 collect/cancel/return after D2 presentation reject atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'hr2b');
    await post(
      remote,
      key: 'hr2b-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'C1', '20000000');
    await post(
      remote,
      key: 'hr2b-rcv',
      type: 'checkReceive',
      payload: {
        'checkId': 'C',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'c',
      },
    );
    await post(
      remote,
      key: 'hr2b-pre',
      type: 'checkPresent',
      at: d2,
      payload: {'checkId': 'C'},
    );
    final origin = eventIdByKey(await snap(remote), 'hr2b-rcv');
    await reject(
      remote,
      'hr2b-col-d1',
      'checkCollect',
      {'checkId': 'C', 'bankAccountId': 'A', 'evidenceRef': 'clr-c'},
      at: d1,
    );
    await reject(
      remote,
      'hr2b-can-d1',
      'checkCancel',
      {'checkId': 'C', 'originalEventId': origin},
      at: d1,
    );
    await reject(
      remote,
      'hr2b-ret-d1',
      'checkReturn',
      {'checkId': 'C', 'originalEventId': origin},
      at: d1,
    );
    final afterReject = await snap(remote);
    expect(journalRoleNet(afterReject, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(afterReject, 'notes_receivable'), BigInt.from(20000000));

    await post(
      remote,
      key: 'hr2b-col-d2',
      type: 'checkCollect',
      at: d2,
      payload: {'checkId': 'C', 'bankAccountId': 'A', 'evidenceRef': 'clr-c'},
    );
    final collected = await snap(remote);
    expect(journalRoleNet(collected, 'bank:A'), BigInt.from(70000000));
    expect(journalRoleNet(collected, 'notes_receivable'), BigInt.zero);
  });

  test('HTTP H-R2b legal closure without presentation remains supported', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'np');
    await post(
      remote,
      key: 'np-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'C1', '20000000');
    await post(
      remote,
      key: 'np-rcv',
      type: 'checkReceive',
      payload: {
        'checkId': 'NP',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'np',
      },
    );
    await post(
      remote,
      key: 'np-col',
      type: 'checkCollect',
      at: d1,
      payload: {'checkId': 'NP', 'bankAccountId': 'A', 'evidenceRef': 'clr-np'},
    );
    final s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(70000000));
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
  });

  test('HTTP H-R2b D1 pay after D2 presentation is rejected atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'pay');
    await post(
      remote,
      key: 'pay-oap',
      type: 'openingPayable',
      payload: {'personId': 'S1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'S1', '20000000');
    await post(
      remote,
      key: 'pay-iss',
      type: 'checkIssue',
      payload: {
        'checkId': 'P',
        'personId': 'S1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '2',
        'number': 'p',
      },
    );
    await post(
      remote,
      key: 'pay-pre',
      type: 'checkPresent',
      at: d2,
      payload: {'checkId': 'P'},
    );
    await reject(
      remote,
      'pay-d1',
      'checkPay',
      {'checkId': 'P', 'bankAccountId': 'A', 'evidenceRef': 'pay-p'},
      at: d1,
    );
    await post(
      remote,
      key: 'pay-d2',
      type: 'checkPay',
      at: d2,
      payload: {'checkId': 'P', 'bankAccountId': 'A', 'evidenceRef': 'pay-p'},
    );
    final s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(30000000));
    expect(journalRoleNet(s, 'notes_payable'), BigInt.zero);
  });

  test(
    'HTTP H-R2b D2 collect after D1 then D3 repeated presentation reject atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      addTearDown(() async => pb?.close());
      final remote = remoteFor();
      await seedBanks(remote, 'rrp');
      await post(
        remote,
        key: 'rrp-oar',
        type: 'openingReceivable',
        payload: {'personId': 'C1', 'amountToman': '20000000'},
      );
      final obl = openObligation(await snap(remote), 'C1', '20000000');
      await post(
        remote,
        key: 'rrp-rcv',
        type: 'checkReceive',
        payload: {
          'checkId': 'RP',
          'personId': 'C1',
          'obligationId': obl,
          'bankAccountId': 'A',
          'amountToman': '20000000',
          'issuerId': 'c1',
          'drawerBank': 'melli',
          'series': '1',
          'number': 'rp',
        },
      );
      await post(
        remote,
        key: 'rrp-pre-d1',
        type: 'checkPresent',
        at: d1,
        payload: {'checkId': 'RP'},
      );
      await post(
        remote,
        key: 'rrp-pre-d3',
        type: 'checkPresent',
        at: d3,
        payload: {'checkId': 'RP'},
      );
      final origin = eventIdByKey(await snap(remote), 'rrp-rcv');
      await reject(
        remote,
        'rrp-col-d2',
        'checkCollect',
        {'checkId': 'RP', 'bankAccountId': 'A', 'evidenceRef': 'clr-rp'},
        at: d2,
      );
      await reject(
        remote,
        'rrp-can-d2',
        'checkCancel',
        {'checkId': 'RP', 'originalEventId': origin},
        at: d2,
      );
      await reject(
        remote,
        'rrp-ret-d2',
        'checkReturn',
        {'checkId': 'RP', 'originalEventId': origin},
        at: d2,
      );
      final afterReject = await snap(remote);
      expect(journalRoleNet(afterReject, 'bank:A'), BigInt.from(50000000));
      expect(journalRoleNet(afterReject, 'notes_receivable'), BigInt.from(20000000));

      final beforeReplay = canonical(afterReject);
      await post(
        remote,
        key: 'rrp-pre-d3',
        type: 'checkPresent',
        at: d3,
        payload: {'checkId': 'RP'},
      );
      expect(canonical(await snap(remote)), beforeReplay);

      await post(
        remote,
        key: 'rrp-col-d3',
        type: 'checkCollect',
        at: d3,
        payload: {'checkId': 'RP', 'bankAccountId': 'A', 'evidenceRef': 'clr-rp'},
      );
      final collected = await snap(remote);
      expect(journalRoleNet(collected, 'bank:A'), BigInt.from(70000000));
      expect(journalRoleNet(collected, 'notes_receivable'), BigInt.zero);
    },
  );

  test(
    'HTTP H-R2b D2 pay after D1 then D3 repeated presentation reject atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      addTearDown(() async => pb?.close());
      final remote = remoteFor();
      await seedBanks(remote, 'rpay');
      await post(
        remote,
        key: 'rpay-oap',
        type: 'openingPayable',
        payload: {'personId': 'S1', 'amountToman': '20000000'},
      );
      final obl = openObligation(await snap(remote), 'S1', '20000000');
      await post(
        remote,
        key: 'rpay-iss',
        type: 'checkIssue',
        payload: {
          'checkId': 'RPP',
          'personId': 'S1',
          'obligationId': obl,
          'bankAccountId': 'A',
          'amountToman': '20000000',
          'issuerId': 'shop',
          'drawerBank': 'melli',
          'series': '2',
          'number': 'rpp',
        },
      );
      await post(
        remote,
        key: 'rpay-pre-d1',
        type: 'checkPresent',
        at: d1,
        payload: {'checkId': 'RPP'},
      );
      await post(
        remote,
        key: 'rpay-pre-d3',
        type: 'checkPresent',
        at: d3,
        payload: {'checkId': 'RPP'},
      );
      await reject(
        remote,
        'rpay-d2',
        'checkPay',
        {'checkId': 'RPP', 'bankAccountId': 'A', 'evidenceRef': 'pay-rpp'},
        at: d2,
      );
      await post(
        remote,
        key: 'rpay-d3',
        type: 'checkPay',
        at: d3,
        payload: {'checkId': 'RPP', 'bankAccountId': 'A', 'evidenceRef': 'pay-rpp'},
      );
      final s = await snap(remote);
      expect(journalRoleNet(s, 'bank:A'), BigInt.from(30000000));
      expect(journalRoleNet(s, 'notes_payable'), BigInt.zero);
    },
  );

  test('HTTP H-R5c pending transfer returns restore bank A to 50000000', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'ret');
    for (final row in [('XA', '20000000'), ('XB', '15000000')]) {
      await post(
        remote,
        key: 'ret-init-${row.$1}',
        type: 'bankTransferInitiate',
        payload: {
          'transferId': row.$1,
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': 'main',
          'amountToman': row.$2,
          'sourceDebitEvidenceRef': 'src-${row.$1}',
          'sourceDebitConfirmed': true,
        },
        at: d0.add(const Duration(minutes: 1)),
      );
    }
    var s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(15000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(35000000));
    for (final id in ['XA', 'XB']) {
      final initId = eventIdByKey(await snap(remote), 'ret-init-$id');
      await post(
        remote,
        key: 'ret-$id',
        type: 'bankTransferReturn',
        at: d1,
        payload: {
          'transferId': id,
          'originalEventId': initId,
          'evidenceRef': 'ret-$id',
        },
      );
    }
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.zero);
  });
}

import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Disposable PocketBase witnesses for H-R1–H-R6.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final day = DateTime.utc(2026, 12, 26, 10);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) fail('PocketBase E2-H correction lab was not started');
    markTestSkipped('PocketBase binary absent; E2-H correction HTTP not executed');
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
          'idempotencyKey': 'e2h-corr-$id-${pb!.workspaceId}',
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
      'effectiveAt': (at ?? day).toIso8601String(),
      'payload': payload,
    });
  }

  Future<Map<String, Object?>> snap(ZarPocketBaseRepository remote) =>
      remote.fetchAccountingSnapshot();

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

  BigInt cashNet(Map<String, Object?> snapshot, String cashboxId) {
    var sum = BigInt.zero;
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = Map<String, Object?>.from(((raw as Map)['data'] as Map?) ?? raw);
      if ('${data['cashboxId'] ?? ''}' != cashboxId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      sum += BigInt.parse('${data['quantityDelta'] ?? 0}');
    }
    return sum;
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
      key: '$prefix-reg-b',
      type: 'bankAccountRegister',
      payload: {'bankAccountId': 'B', 'displayName': 'B'},
    );
    await post(
      remote,
      key: '$prefix-open-a',
      type: 'bankOpening',
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
    );
    await post(
      remote,
      key: '$prefix-open-b',
      type: 'bankOpening',
      payload: {'bankAccountId': 'B', 'amountToman': '20000000'},
    );
  }

  Future<void> reject(
    ZarPocketBaseRepository remote,
    String key,
    String type,
    Map<String, Object?> payload,
  ) async {
    final before = await snap(remote);
    await expectLater(
      post(remote, key: key, type: type, payload: payload),
      throwsA(anything),
    );
    final after = await snap(remote);
    expect((after['events'] as List).length, (before['events'] as List).length);
    expect((after['journals'] as List).length, (before['journals'] as List).length);
    expect((after['movements'] as List).length, (before['movements'] as List).length);
    expect((after['obligations'] as List).length, (before['obligations'] as List).length);
  }

  test('HTTP H-R1 initiation evidence, confirm contradiction, failed POS', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'hr1');
    await reject(remote, 'hr1-fail', 'bankTransferInitiate', {
      'transferId': 'FAIL',
      'sourceKind': 'cashbox',
      'sourceId': 'main',
      'destinationKind': 'bank',
      'destinationId': 'A',
      'amountToman': '10000000',
      'status': 'failed',
    });
    var s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(100000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.zero);

    await post(
      remote,
      key: 'hr1-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'TA',
        'sourceKind': 'cashbox',
        'sourceId': 'main',
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-ta',
        'sourceDebitConfirmed': true,
      },
    );
    s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(90000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(10000000));
    await reject(remote, 'hr1-bad-conf', 'bankTransferConfirm', {
      'transferId': 'TA',
      'originalEventId': 'wrong',
      'destinationId': 'B',
      'amountToman': '1',
      'evidenceRef': 'stmt-bad',
    });
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(10000000));

    await post(
      remote,
      key: 'hr1-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'C1', '20000000');
    await reject(remote, 'hr1-pos-fail', 'posCapture', {
      'captureId': 'POS-FAIL',
      'personId': 'C1',
      'obligationId': obl,
      'bankAccountId': 'A',
      'grossToman': '5000000',
      'feeToman': '50000',
      'netToman': '4950000',
      'status': 'rejected',
    });
    s = await snap(remote);
    expect(openObligation(s, 'C1', '20000000'), obl);
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'revenue_sales'), BigInt.zero);
    expect(journalRoleNet(s, 'merchant_fee_expense'), BigInt.zero);
  });

  test('HTTP H-R2 duplicate return, concurrent return, replay conflict', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'hr2');
    await post(
      remote,
      key: 'hr2-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'C1', '20000000');
    await post(
      remote,
      key: 'hr2-recv',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-R',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'r1',
      },
    );
    var s = await snap(remote);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    final origin = eventIdByKey(s, 'hr2-recv');
    await post(
      remote,
      key: 'hr2-ret',
      type: 'checkReturn',
      payload: {'checkId': 'CHK-R', 'originalEventId': origin},
    );
    s = await snap(remote);
    expect(openObligation(s, 'C1', '20000000'), isNotEmpty);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
    await reject(remote, 'hr2-ret-again', 'checkReturn', {
      'checkId': 'CHK-R',
      'originalEventId': origin,
      'evidenceRef': 'x',
      'bankEvidenceRef': 'y',
    });
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));

    final replay = await post(
      remote,
      key: 'hr2-ret',
      type: 'checkReturn',
      payload: {'checkId': 'CHK-R', 'originalEventId': origin},
    );
    expect(replay['replayed'], isTrue);
    await expectLater(
      post(
        remote,
        key: 'hr2-ret',
        type: 'checkReturn',
        payload: {'checkId': 'CHK-R', 'originalEventId': 'changed'},
      ),
      throwsA(anything),
    );

    await post(
      remote,
      key: 'hr2-oar2',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl2 = openObligation(await snap(remote), 'C1', '20000000');
    await post(
      remote,
      key: 'hr2-recv2',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-CONC',
        'personId': 'C1',
        'obligationId': obl2,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'c1',
      },
    );
    final origin2 = eventIdByKey(await snap(remote), 'hr2-recv2');
    final results = await Future.wait([
      post(
        remote,
        key: 'hr2-conc-1',
        type: 'checkReturn',
        payload: {'checkId': 'CHK-CONC', 'originalEventId': origin2},
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'hr2-conc-2',
        type: 'checkReturn',
        payload: {'checkId': 'CHK-CONC', 'originalEventId': origin2},
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));

    await post(
      remote,
      key: 'hr2-oap',
      type: 'openingPayable',
      payload: {'personId': 'S1', 'amountToman': '15000000'},
    );
    final ap = openObligation(await snap(remote), 'S1', '15000000');
    await post(
      remote,
      key: 'hr2-issue',
      type: 'checkIssue',
      payload: {
        'checkId': 'CHK-P',
        'personId': 'S1',
        'obligationId': ap,
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '9',
        'number': 'p1',
      },
    );
    final originP = eventIdByKey(await snap(remote), 'hr2-issue');
    await post(
      remote,
      key: 'hr2-cancel-p',
      type: 'checkCancel',
      payload: {'checkId': 'CHK-P', 'originalEventId': originP},
    );
    await reject(remote, 'hr2-ret-p', 'checkReturn', {
      'checkId': 'CHK-P',
      'originalEventId': originP,
      'evidenceRef': 'x',
      'bankEvidenceRef': 'y',
    });
  });

  test('HTTP H-R2 future credit cannot fund earlier debit', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await post(
      remote,
      key: 'asof-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await post(
      remote,
      key: 'asof-reg',
      type: 'bankAccountRegister',
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
    );
    await post(
      remote,
      key: 'asof-open',
      type: 'bankOpening',
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      at: day.add(const Duration(days: 1)),
    );
    await reject(remote, 'asof-xfer', 'bankTransferInitiate', {
      'transferId': 'ASOF',
      'sourceKind': 'bank',
      'sourceId': 'A',
      'destinationKind': 'cashbox',
      'destinationId': 'main',
      'amountToman': '10000000',
      'sourceDebitEvidenceRef': 'src',
      'sourceDebitConfirmed': true,
    });
  });
}

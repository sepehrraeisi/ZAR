import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Direct PocketBase HTTP witnesses for E2-H. Independent oracle numbers.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final day = DateTime.utc(2026, 12, 26, 10);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-H lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-H HTTP not executed');
  }

  Future<void> startLab() async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    client.authToken = pb!.token;
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_people',
        'id': 'C1',
        'workspaceId': pb!.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'e2h-seed-c1-${pb!.workspaceId}',
        'data': {
          'id': 'C1',
          'displayName': 'C1',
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
        'id': 'S1',
        'workspaceId': pb!.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'e2h-seed-s1-${pb!.workspaceId}',
        'data': {
          'id': 'S1',
          'displayName': 'S1',
          'archived': false,
          'createdAt': '2026-12-01T00:00:00.000Z',
          'updatedAt': '2026-12-01T00:00:00.000Z',
          'createdBy': pb!.userId,
        },
      },
    );
  }

  ZarPocketBaseRepository remoteFor({String? token, String? workspaceId}) {
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    client.authToken = token ?? pb!.token;
    return ZarPocketBaseRepository(
      client: client,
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
    String? workspaceId,
  }) {
    return remote.syncAccountingPost({
      'workspaceId': workspaceId ?? remote.workspaceId,
      'idempotencyKey': key,
      'economicType': type,
      'effectiveAt': (at ?? day).toIso8601String(),
      'payload': payload,
    });
  }

  Future<Map<String, Object?>> snap(ZarPocketBaseRepository remote) =>
      remote.fetchAccountingSnapshot();

  String initiationEventId(Map<String, Object?> snapshot, String transferId) {
    for (final raw in (snapshot['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['economicType'] ?? ''}' != 'bankTransferInitiate') continue;
      final payload = Map<String, Object?>.from(
        (data['payload'] as Map?) ?? const {},
      );
      if ('${payload['transferId'] ?? ''}' == transferId) {
        return '${map['id'] ?? data['eventId'] ?? ''}';
      }
    }
    fail('initiation event for $transferId missing');
  }

  Map<String, Object?> confirmPayload(
    Map<String, Object?> snapshot,
    String transferId,
    String evidence,
  ) => {
    'transferId': transferId,
    'evidenceRef': evidence,
    'originalEventId': initiationEventId(snapshot, transferId),
  };

  BigInt journalRoleNet(Map<String, Object?> snapshot, String role) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final raw in (snapshot['journals'] as List? ?? const [])) {
      final data = Map<String, Object?>.from(
        ((raw as Map)['data'] as Map?) ?? raw,
      );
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
      final data = Map<String, Object?>.from(
        ((raw as Map)['data'] as Map?) ?? raw,
      );
      if ('${data['cashboxId'] ?? ''}' != cashboxId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      sum += BigInt.parse('${data['quantityDelta'] ?? 0}');
    }
    return sum;
  }

  String obligationId(Map<String, Object?> snapshot, String personId) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId'] ?? ''}' == personId) {
        return '${map['id'] ?? data['obligationId'] ?? ''}';
      }
    }
    fail('obligation for $personId missing');
  }

  String remainingFor(Map<String, Object?> snapshot, String personId) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId'] ?? ''}' == personId &&
          '${data['economicKind'] ?? ''}' == 'recognizedReceivable' &&
          '${data['remainingQuantity'] ?? '0'}' != '0') {
        return '${data['remainingQuantity']}';
      }
    }
    return '0';
  }

  Future<void> seedBanks(
    ZarPocketBaseRepository remote,
    String prefix, {
    String cashboxId = 'main',
  }) async {
    await post(
      remote,
      key: '$prefix-cash',
      type: 'contribution',
      payload: {'cashboxId': cashboxId, 'amountToman': '100000000'},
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

  test('HTTP T-A transfer oracle and same-PocketBase isolation', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'w1');
    await post(
      remote,
      key: 'ta-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'TA',
        'sourceKind': 'cashbox',
        'sourceId': 'main',
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
    );
    var s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(90000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(10000000));
    await post(
      remote,
      key: 'ta-conf',
      type: 'bankTransferConfirm',
      payload: confirmPayload(s, 'TA', 'stmt-ta'),
      at: day.add(const Duration(hours: 1)),
    );
    s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(90000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(60000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.zero);

    final replay = await post(
      remote,
      key: 'ta-conf',
      type: 'bankTransferConfirm',
      payload: confirmPayload(s, 'TA', 'stmt-ta'),
      at: day.add(const Duration(hours: 1)),
    );
    expect(replay['replayed'], isTrue);
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(60000000));

    final w2 = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['C1-w2'],
    );
    final remote2 = remoteFor(token: w2.token, workspaceId: w2.workspaceId);
    await seedBanks(remote2, 'w2', cashboxId: 'main-ws2');
    final s2 = await snap(remote2);
    expect(journalRoleNet(s2, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s2, 'funds_in_transit'), BigInt.zero);
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(60000000));
    expect(journalRoleNet(await snap(remote), 'funds_in_transit'), BigInt.zero);
    await post(
      remote2,
      key: 'w2-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1-w2', 'amountToman': '20000000'},
    );
    final w2Obl = obligationId(await snap(remote2), 'C1-w2');
    await post(
      remote2,
      key: 'w2-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-W2',
        'personId': 'C1-w2',
        'obligationId': w2Obl,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    expect(journalRoleNet(await snap(remote2), 'pos_clearing'), BigInt.from(5000000));
    expect(remainingFor(await snap(remote2), 'C1-w2'), '15000000');
    expect(journalRoleNet(await snap(remote), 'pos_clearing'), BigInt.zero);

    final before = await snap(remote2);
    await expectLater(
      post(
        remote2,
        key: 'cross',
        type: 'bankTransferConfirm',
        payload: {'transferId': 'TA', 'evidenceRef': 'x'},
        workspaceId: w2.workspaceId,
      ),
      throwsA(anything),
    );
    final after = await snap(remote2);
    expect(
      (after['journals'] as List).length,
      (before['journals'] as List).length,
    );
  });

  test('HTTP POS B2 and check C oracles plus concurrent confirm', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'b2');
    await post(
      remote,
      key: 'oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    var s = await snap(remote);
    final obl = obligationId(s, 'C1');
    await post(
      remote,
      key: 'pos-b2',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-B2',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    s = await snap(remote);
    expect(remainingFor(s, 'C1'), '15000000');
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.from(5000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    await post(
      remote,
      key: 'pos-b2-set',
      type: 'posSettlement',
      payload: {
        'captureId': 'POS-B2',
        'bankAccountId': 'A',
        'evidenceRef': 'pos-b2',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(54950000));
    expect(journalRoleNet(s, 'merchant_fee_expense'), BigInt.from(50000));
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(remainingFor(s, 'C1'), '15000000');

    await post(
      remote,
      key: 'oar2',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    s = await snap(remote);
    String? openObl;
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId']}' == 'C1' &&
          '${data['remainingQuantity']}' == '20000000') {
        openObl = '${map['id']}';
      }
    }
    expect(openObl, isNotNull);
    await post(
      remote,
      key: 'chk-c',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-C',
        'personId': 'C1',
        'obligationId': openObl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': '9',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(54950000));
    await post(
      remote,
      key: 'chk-c-present',
      type: 'checkPresent',
      payload: {'checkId': 'CHK-C'},
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(54950000));
    await post(
      remote,
      key: 'chk-c-collect',
      type: 'checkCollect',
      payload: {
        'checkId': 'CHK-C',
        'bankAccountId': 'A',
        'evidenceRef': 'bank-collect-c',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(74950000));
    expect(remainingFor(s, 'C1'), '15000000');

    await post(
      remote,
      key: 'tb-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'CONC',
        'sourceKind': 'bank',
        'sourceId': 'B',
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '1000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
    );
    final concSnap = await snap(remote);
    final results = await Future.wait([
      post(
        remote,
        key: 'conc-1',
        type: 'bankTransferConfirm',
        payload: confirmPayload(concSnap, 'CONC', 'c1'),
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'conc-2',
        type: 'bankTransferConfirm',
        payload: confirmPayload(concSnap, 'CONC', 'c2'),
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
  });

  BigInt creditRoleNet(Map<String, Object?> snapshot, String role) =>
      -journalRoleNet(snapshot, role);

  String physicalAccountId(Map<String, Object?> snapshot, String logicalId) {
    for (final raw in (snapshot['accounts'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['accountId'] ?? ''}' == logicalId) {
        return '${map['id'] ?? ''}';
      }
    }
    fail('logical account $logicalId missing');
  }

  test('HTTP T-A2 T-A3 transfer oracles and insufficient funds', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'ta2');
    await post(
      remote,
      key: 'ta2-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'TA2',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': 'main',
        'amountToman': '8000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
    );
    var s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(100000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(42000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(8000000));
    await post(
      remote,
      key: 'ta2-conf',
      type: 'bankTransferConfirm',
      payload: confirmPayload(s, 'TA2', 'stmt-ta2'),
    );
    s = await snap(remote);
    expect(cashNet(s, 'main'), BigInt.from(108000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(42000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.zero);

    await startLab();
    final remote3 = remoteFor();
    await seedBanks(remote3, 'ta3');
    await post(
      remote3,
      key: 'ta3-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'TA3',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'bank',
        'destinationId': 'B',
        'amountToman': '5000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
    );
    s = await snap(remote3);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(45000000));
    expect(journalRoleNet(s, 'bank:B'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(5000000));
    await post(
      remote3,
      key: 'ta3-conf',
      type: 'bankTransferConfirm',
      payload: confirmPayload(s, 'TA3', 'stmt-ta3'),
    );
    s = await snap(remote3);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(45000000));
    expect(journalRoleNet(s, 'bank:B'), BigInt.from(25000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.zero);
    final before = await snap(remote3);
    await expectLater(
      post(
        remote3,
        key: 'ta3-over',
        type: 'bankTransferInitiate',
        payload: {
          'transferId': 'OVER',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': 'main',
          'amountToman': '60000000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
      ),
      throwsA(anything),
    );
    final after = await snap(remote3);
    expect((after['journals'] as List).length, (before['journals'] as List).length);
    expect(journalRoleNet(after, 'bank:A'), BigInt.from(45000000));
  });

  test('HTTP incompatible occupied 6110 stays HOLD without rewrite', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        '''INSERT INTO zar_accounting_accounts
           (id, workspace, data, revision, created, updated)
           VALUES (?, ?, ?, 1, ?, ?)''',
        [
          'hold6110legacy1',
          pb!.workspaceId,
          jsonEncode({
            'accountId': 'acct-6110',
            'workspaceId': pb!.workspaceId,
            'code': '6110',
            'name': 'occupied fee',
            'accountType': 'asset',
            'normalBalance': 'debit',
            'parentAccountId': 'acct-1000',
            'controlAccount': false,
            'postingAllowed': true,
            'active': true,
          }),
          '2026-12-26 10:00:00.000Z',
          '2026-12-26 10:00:00.000Z',
        ],
      );
    } finally {
      labDb.close();
    }
    final remote = remoteFor();
    await post(
      remote,
      key: 'hold6110-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    final before = await snap(remote);
    await expectLater(
      post(
        remote,
        key: 'hold6110-reg',
        type: 'bankAccountRegister',
        payload: {'bankAccountId': 'A', 'displayName': 'A'},
      ),
      throwsA(anything),
    );
    final after = await snap(remote);
    expect((after['journals'] as List).length, (before['journals'] as List).length);
    var found = false;
    for (final raw in (after['accounts'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['code']}' == '6110') {
        found = true;
        expect('${data['accountType']}', 'asset');
        expect('${data['systemRole'] ?? ''}', isEmpty);
      }
    }
    expect(found, isTrue);
    expect(cashNet(after, 'main'), BigInt.from(100000000));
  });

  test('HTTP concurrent POS settlements apply once', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'posc');
    await post(
      remote,
      key: 'posc-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = obligationId(await snap(remote), 'C1');
    await post(
      remote,
      key: 'posc-cap',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-CONC',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    final results = await Future.wait([
      post(
        remote,
        key: 'posc-1',
        type: 'posSettlement',
        payload: {
          'captureId': 'POS-CONC',
          'bankAccountId': 'A',
          'evidenceRef': 'c1',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'posc-2',
        type: 'posSettlement',
        payload: {
          'captureId': 'POS-CONC',
          'bankAccountId': 'A',
          'evidenceRef': 'c2',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
    final s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(54950000));
    expect(journalRoleNet(s, 'merchant_fee_expense'), BigInt.from(50000));
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(remainingFor(s, 'C1'), '15000000');
  });

  test('HTTP T-B delivered sale POS capture and settlement', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'tb');
    await post(
      remote,
      key: 'tb-inv',
      type: 'openingInventory',
      payload: {
        'assetIdentityKey': 'gold:750',
        'quantity': '1',
        'carryingCostToman': '3200000',
        'cashboxId': 'main',
      },
    );
    await post(
      remote,
      key: 'tb-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'C1',
        'side': 'sell',
        'assetIdentityKey': 'gold:750',
        'quantity': '1',
        'amountToman': '5000000',
        'tradeId': 'tb-sell',
      },
    );
    var s = await snap(remote);
    String? deliverId;
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['assetIdentityKey']}' == 'gold:750' &&
          '${data['direction']}' == 'deliver') {
        deliverId = '${map['id']}';
      }
    }
    expect(deliverId, isNotNull);
    await post(
      remote,
      key: 'tb-dlv',
      type: 'delivery',
      payload: {
        'obligationId': deliverId,
        'quantity': '1',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    expect(creditRoleNet(s, 'revenue_sales'), BigInt.from(5000000));
    expect(journalRoleNet(s, 'cogs'), BigInt.from(3200000));
    expect(remainingFor(s, 'C1'), '5000000');
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    final arId = obligationId(s, 'C1');
    await post(
      remote,
      key: 'tb-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-B',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    s = await snap(remote);
    expect(remainingFor(s, 'C1'), '0');
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.from(5000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    await post(
      remote,
      key: 'tb-set',
      type: 'posSettlement',
      payload: {
        'captureId': 'POS-B',
        'bankAccountId': 'A',
        'evidenceRef': 'pos-settle-b',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(54950000));
    expect(journalRoleNet(s, 'merchant_fee_expense'), BigInt.from(50000));
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(remainingFor(s, 'C1'), '0');
    expect(creditRoleNet(s, 'revenue_sales'), BigInt.from(5000000));
    expect(journalRoleNet(s, 'cogs'), BigInt.from(3200000));
  });

  test('HTTP T-D payable check and same-PB physical account isolation', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'td');
    await post(
      remote,
      key: 'oap',
      type: 'openingPayable',
      payload: {'personId': 'S1', 'amountToman': '15000000'},
    );
    var s = await snap(remote);
    final apId = obligationId(s, 'S1');
    await post(
      remote,
      key: 'chk-d',
      type: 'checkIssue',
      payload: {
        'checkId': 'CHK-D',
        'personId': 'S1',
        'obligationId': apId,
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '9',
        'number': '2001',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_payable'), BigInt.from(-15000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    await post(
      remote,
      key: 'chk-d-pay',
      type: 'checkPay',
      payload: {
        'checkId': 'CHK-D',
        'bankAccountId': 'A',
        'evidenceRef': 'bank-pay-d',
      },
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'notes_payable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(35000000));

    final w1Physical = physicalAccountId(s, 'acct-bank-A');
    final w2 = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['S1-w2'],
    );
    final remote2 = remoteFor(token: w2.token, workspaceId: w2.workspaceId);
    await seedBanks(remote2, 'td-w2', cashboxId: 'main-ws2');
    final s2 = await snap(remote2);
    expect(physicalAccountId(s2, 'acct-bank-A'), isNot(w1Physical));
    expect(journalRoleNet(s2, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(35000000));
    final before = await snap(remote2);
    await expectLater(
      post(
        remote2,
        key: 'cross-check',
        type: 'checkPay',
        payload: {
          'checkId': 'CHK-D',
          'bankAccountId': 'A',
          'evidenceRef': 'x',
        },
        workspaceId: w2.workspaceId,
      ),
      throwsA(anything),
    );
    expect(
      ((await snap(remote2))['journals'] as List).length,
      (before['journals'] as List).length,
    );
  });

  test('HTTP incompatible posting 1200 stays HOLD without rewrite', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        '''INSERT INTO zar_accounting_accounts
           (id, workspace, data, revision, created, updated)
           VALUES (?, ?, ?, 1, ?, ?)''',
        [
          'hold1200legacy1',
          pb!.workspaceId,
          jsonEncode({
            'accountId': 'acct-1200',
            'workspaceId': pb!.workspaceId,
            'code': '1200',
            'name': 'بانک',
            'accountType': 'asset',
            'normalBalance': 'debit',
            'parentAccountId': 'acct-1000',
            'controlAccount': false,
            'postingAllowed': true,
            'active': true,
          }),
          '2026-12-26 10:00:00.000Z',
          '2026-12-26 10:00:00.000Z',
        ],
      );
    } finally {
      labDb.close();
    }
    final remote = remoteFor();
    await post(
      remote,
      key: 'hold-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    final before = await snap(remote);
    await expectLater(
      post(
        remote,
        key: 'hold-reg',
        type: 'bankAccountRegister',
        payload: {'bankAccountId': 'A', 'displayName': 'A'},
      ),
      throwsA(anything),
    );
    final after = await snap(remote);
    expect((after['journals'] as List).length, (before['journals'] as List).length);
    for (final raw in (after['accounts'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['code']}' == '1200') {
        expect(data['postingAllowed'], isNot(false));
        expect('${data['systemRole'] ?? ''}', isEmpty);
      }
    }
    expect(cashNet(after, 'main'), BigInt.from(100000000));
  });

  test('HTTP concurrent withdrawals cannot overspend confirmed bank funds', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'ov');
    final results = await Future.wait([
      post(
        remote,
        key: 'ov-1',
        type: 'bankTransferInitiate',
        payload: {
          'transferId': 'OV1',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'bank',
          'destinationId': 'B',
          'amountToman': '30000000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'ov-2',
        type: 'bankTransferInitiate',
        payload: {
          'transferId': 'OV2',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'bank',
          'destinationId': 'B',
          'amountToman': '30000000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
    final s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'funds_in_transit'), BigInt.from(30000000));
  });

  test('HTTP T-C received check collection and concurrent collect', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'tc');
    await post(
      remote,
      key: 'tc-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = obligationId(await snap(remote), 'C1');
    await post(
      remote,
      key: 'tc-recv',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-TC',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '3',
        'number': '88',
      },
    );
    var s = await snap(remote);
    expect(remainingFor(s, 'C1'), '0');
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.from(20000000));
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    await post(
      remote,
      key: 'tc-present',
      type: 'checkPresent',
      payload: {'checkId': 'CHK-TC'},
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.from(20000000));
    final results = await Future.wait([
      post(
        remote,
        key: 'tc-col-1',
        type: 'checkCollect',
        payload: {
          'checkId': 'CHK-TC',
          'bankAccountId': 'A',
          'evidenceRef': 'c1',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'tc-col-2',
        type: 'checkCollect',
        payload: {
          'checkId': 'CHK-TC',
          'bankAccountId': 'A',
          'evidenceRef': 'c2',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
    s = await snap(remote);
    expect(remainingFor(s, 'C1'), '0');
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(70000000));
  });

  test('HTTP atomic negatives, replay conflict, POS cancel and check return', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'neg');
    Future<void> reject(String key, String type, Map<String, Object?> payload) async {
      final before = await snap(remote);
      await expectLater(
        post(remote, key: key, type: type, payload: payload),
        throwsA(anything),
      );
      final after = await snap(remote);
      expect((after['events'] as List).length, (before['events'] as List).length);
      expect((after['journals'] as List).length, (before['journals'] as List).length);
      expect(
        (after['obligations'] as List).length,
        (before['obligations'] as List).length,
      );
    }

    await reject('neg-same', 'bankTransferInitiate', {
      'transferId': 'SAME',
      'sourceKind': 'bank',
      'sourceId': 'A',
      'destinationKind': 'bank',
      'destinationId': 'A',
      'amountToman': '1000',
      'sourceDebitEvidenceRef': 'src-debit',
      'sourceDebitConfirmed': true,
    });
    await reject('neg-transit', 'bankTransferInitiate', {
      'transferId': 'TRN',
      'sourceKind': 'transit',
      'sourceId': 'x',
      'destinationKind': 'bank',
      'destinationId': 'A',
      'amountToman': '1000',
      'sourceDebitEvidenceRef': 'src-debit',
      'sourceDebitConfirmed': true,
    });
    await post(
      remote,
      key: 'neg-init',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'NEG-TA',
        'sourceKind': 'cashbox',
        'sourceId': 'main',
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
    );
    final negSnap = await snap(remote);
    await post(
      remote,
      key: 'neg-conf',
      type: 'bankTransferConfirm',
      payload: confirmPayload(negSnap, 'NEG-TA', 'stmt-neg'),
    );
    await reject('neg-conf-2', 'bankTransferConfirm', {
      'transferId': 'NEG-TA',
      'evidenceRef': 'stmt-neg-2',
      'originalEventId': initiationEventId(negSnap, 'NEG-TA'),
    });
    await expectLater(
      post(
        remote,
        key: 'neg-conf',
        type: 'bankTransferConfirm',
        payload: confirmPayload(negSnap, 'NEG-TA', 'changed'),
      ),
      throwsA(anything),
    );
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(60000000));

    await post(
      remote,
      key: 'neg-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = obligationId(await snap(remote), 'C1');
    await post(
      remote,
      key: 'neg-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-NEG',
        'personId': 'C1',
        'obligationId': obl,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    var s = await snap(remote);
    final captureEvent = [
      for (final raw in (s['events'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ].firstWhere((e) {
      final data = Map<String, Object?>.from((e['data'] as Map?) ?? e);
      return '${data['idempotencyKey'] ?? e['idempotencyKey'] ?? ''}' == 'neg-pos';
    });
    final captureEventId =
        '${captureEvent['id'] ?? captureEvent['eventId'] ?? ''}';
    await post(
      remote,
      key: 'neg-pos-cancel',
      type: 'posCancel',
      payload: {'captureId': 'POS-NEG', 'originalEventId': captureEventId},
    );
    s = await snap(remote);
    expect(remainingFor(s, 'C1'), '20000000');
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(60000000));

    await post(
      remote,
      key: 'neg-pos2',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-NEG2',
        'personId': 'C1',
        'obligationId': obligationId(s, 'C1'),
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
    );
    await post(
      remote,
      key: 'neg-pos2-set',
      type: 'posSettlement',
      payload: {
        'captureId': 'POS-NEG2',
        'bankAccountId': 'A',
        'evidenceRef': 'set-neg2',
      },
    );
    await reject('neg-pos2-set-2', 'posSettlement', {
      'captureId': 'POS-NEG2',
      'bankAccountId': 'A',
      'evidenceRef': 'set-neg2-dup',
    });
    await reject('neg-cb', 'posSettlement', {
      'captureId': 'POS-NEG2',
      'bankAccountId': 'A',
      'evidenceRef': 'cb',
      'chargeback': true,
    });
    expect(remainingFor(await snap(remote), 'C1'), '15000000');
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(64950000));

    await post(
      remote,
      key: 'neg-oar2',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    s = await snap(remote);
    String? openObl;
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId']}' == 'C1' &&
          '${data['remainingQuantity']}' == '20000000') {
        openObl = '${map['id']}';
      }
    }
    expect(openObl, isNotNull);
    await post(
      remote,
      key: 'neg-chk',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-NEG',
        'personId': 'C1',
        'obligationId': openObl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '4',
        'number': '41',
      },
    );
    s = await snap(remote);
    final origin = [
      for (final raw in (s['events'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ].firstWhere((e) {
      final data = Map<String, Object?>.from((e['data'] as Map?) ?? e);
      return '${data['idempotencyKey'] ?? e['idempotencyKey'] ?? ''}' == 'neg-chk';
    });
    await post(
      remote,
      key: 'neg-chk-ret',
      type: 'checkReturn',
      payload: {
        'checkId': 'CHK-NEG',
        'originalEventId': '${origin['id'] ?? origin['eventId'] ?? ''}',
      },
    );
    s = await snap(remote);
    expect(remainingFor(s, 'C1'), '20000000');
    expect(journalRoleNet(s, 'notes_receivable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(64950000));

    String? reopenObl;
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['personId']}' == 'C1' &&
          '${data['remainingQuantity']}' == '20000000') {
        reopenObl = '${map['id']}';
      }
    }
    expect(reopenObl, isNotNull);
    await post(
      remote,
      key: 'neg-chk2',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-NEG2',
        'personId': 'C1',
        'obligationId': reopenObl,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '4',
        'number': '42',
      },
    );
    await post(
      remote,
      key: 'neg-chk2-col',
      type: 'checkCollect',
      payload: {
        'checkId': 'CHK-NEG2',
        'bankAccountId': 'A',
        'evidenceRef': 'col-neg2',
      },
    );
    s = await snap(remote);
    final origin2 = [
      for (final raw in (s['events'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ].firstWhere((e) {
      final data = Map<String, Object?>.from((e['data'] as Map?) ?? e);
      return '${data['idempotencyKey'] ?? e['idempotencyKey'] ?? ''}' == 'neg-chk2';
    });
    await reject('neg-chk2-ret', 'checkReturn', {
      'checkId': 'CHK-NEG2',
      'originalEventId': '${origin2['id'] ?? origin2['eventId'] ?? ''}',
    });
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(84950000));
    await reject('neg-endorse', 'checkReceive', {
      'checkId': 'CHK-END',
      'personId': 'C1',
      'obligationId': openObl,
      'bankAccountId': 'A',
      'amountToman': '1',
      'issuerId': 'x',
      'drawerBank': 'y',
      'series': 'z',
      'number': '1',
      'endorse': true,
    });
  });

  test('HTTP concurrent payable check payments apply once', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'payc');
    await post(
      remote,
      key: 'payc-oap',
      type: 'openingPayable',
      payload: {'personId': 'S1', 'amountToman': '15000000'},
    );
    await post(
      remote,
      key: 'payc-issue',
      type: 'checkIssue',
      payload: {
        'checkId': 'CHK-PAYC',
        'personId': 'S1',
        'obligationId': obligationId(await snap(remote), 'S1'),
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '9',
        'number': '3001',
      },
    );
    final results = await Future.wait([
      post(
        remote,
        key: 'payc-1',
        type: 'checkPay',
        payload: {
          'checkId': 'CHK-PAYC',
          'bankAccountId': 'A',
          'evidenceRef': 'p1',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
      post(
        remote,
        key: 'payc-2',
        type: 'checkPay',
        payload: {
          'checkId': 'CHK-PAYC',
          'bankAccountId': 'A',
          'evidenceRef': 'p2',
        },
      ).then((v) => 'ok').catchError((_) => 'rej'),
    ]);
    expect(results.where((r) => r == 'ok').length, 1);
    expect(results.where((r) => r == 'rej').length, 1);
    final s = await snap(remote);
    expect(journalRoleNet(s, 'notes_payable'), BigInt.zero);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(35000000));
  });
}

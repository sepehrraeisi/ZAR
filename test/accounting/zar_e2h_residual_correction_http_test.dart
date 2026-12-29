import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Disposable PocketBase witnesses for H-R2a / H-R5a chronology and bank identity.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final d0 = DateTime.utc(2026, 12, 26, 10);
  final d1 = DateTime.utc(2026, 12, 27, 10);
  final d2 = DateTime.utc(2026, 12, 28, 10);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) fail('PocketBase E2-H residual lab was not started');
    markTestSkipped('PocketBase binary absent; E2-H residual HTTP not executed');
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
          'idempotencyKey': 'e2h-res-$id-${pb!.workspaceId}',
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
    expect((after['events'] as List).length, (before['events'] as List).length);
    expect((after['journals'] as List).length, (before['journals'] as List).length);
    expect((after['movements'] as List).length, (before['movements'] as List).length);
    expect((after['obligations'] as List).length, (before['obligations'] as List).length);
    expect(journalRoleNet(after, 'bank:A'), journalRoleNet(before, 'bank:A'));
  }

  test('HTTP H-R2a sequential 40000000 reservations leave 10000000 headroom', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'hr2a');
    await post(
      remote,
      key: 'hr2a-out1',
      type: 'bankTransferInitiate',
      payload: {
        'transferId': 'OUT1',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': 'main',
        'amountToman': '40000000',
        'sourceDebitEvidenceRef': 'src-out1',
        'sourceDebitConfirmed': true,
      },
    );
    var s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(10000000));
    await reject(remote, 'hr2a-out2', 'bankTransferInitiate', {
      'transferId': 'OUT2',
      'sourceKind': 'bank',
      'sourceId': 'A',
      'destinationKind': 'cashbox',
      'destinationId': 'main',
      'amountToman': '40000000',
      'sourceDebitEvidenceRef': 'src-out2',
      'sourceDebitConfirmed': true,
    });
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(10000000));
  });

  test('HTTP H-R2a backdated debit cannot create later negative bank', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'bd');
    await post(
      remote,
      key: 'bd-d2',
      type: 'bankTransferInitiate',
      at: d2,
      payload: {
        'transferId': 'D2',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': 'main',
        'amountToman': '40000000',
        'sourceDebitEvidenceRef': 'src-d2',
        'sourceDebitConfirmed': true,
      },
    );
    var s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(10000000));
    await reject(
      remote,
      'bd-d1',
      'bankTransferInitiate',
      {
        'transferId': 'D1',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': 'main',
        'amountToman': '30000000',
        'sourceDebitEvidenceRef': 'src-d1',
        'sourceDebitConfirmed': true,
      },
      at: d1,
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(10000000));
  });

  test('HTTP H-R2a confirm before initiation is rejected', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'ch');
    await post(
      remote,
      key: 'ch-init',
      type: 'bankTransferInitiate',
      at: d1,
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
    final initId = eventIdByKey(await snap(remote), 'ch-init');
    await reject(
      remote,
      'ch-early',
      'bankTransferConfirm',
      {
        'transferId': 'TA',
        'originalEventId': initId,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'evidenceRef': 'stmt',
      },
      at: d0,
    );
    expect(journalRoleNet(await snap(remote), 'funds_in_transit'), BigInt.from(10000000));
  });

  test('HTTP H-R5a wrong-parent destination cannot confirm', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedBanks(remote, 'map');
    await post(
      remote,
      key: 'map-init',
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
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      final rows = labDb.select(
        'SELECT id, data FROM zar_accounting_accounts WHERE workspace = ?',
        [pb!.workspaceId],
      );
      var updated = 0;
      for (final row in rows) {
        final data = jsonDecode('${row['data']}') as Map<String, Object?>;
        if ('${data['accountId']}' != 'acct-bank-A') continue;
        data['parentAccountId'] = 'acct-1000';
        labDb.execute(
          'UPDATE zar_accounting_accounts SET data = ? WHERE id = ?',
          [jsonEncode(data), row['id']],
        );
        updated++;
      }
      expect(updated, 1);
    } finally {
      labDb.close();
    }
    final initId = eventIdByKey(await snap(remote), 'map-init');
    await reject(remote, 'map-conf', 'bankTransferConfirm', {
      'transferId': 'TA',
      'originalEventId': initId,
      'destinationKind': 'bank',
      'destinationId': 'A',
      'amountToman': '10000000',
      'evidenceRef': 'stmt',
    });
    expect(journalRoleNet(await snap(remote), 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(await snap(remote), 'funds_in_transit'), BigInt.from(10000000));

    await post(
      remote,
      key: 'map-oar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '20000000'},
    );
    final obl = openObligation(await snap(remote), 'C1', '20000000');
    await reject(remote, 'map-pos', 'posCapture', {
      'captureId': 'POS-MAP',
      'personId': 'C1',
      'obligationId': obl,
      'bankAccountId': 'A',
      'grossToman': '5000000',
      'feeToman': '0',
      'netToman': '5000000',
    });
    await post(
      remote,
      key: 'map-cash-ok',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '1000'},
    );
  });
}

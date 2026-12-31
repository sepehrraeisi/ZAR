import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_workspace_membership.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Direct PocketBase HTTP witnesses for E2-TX-16. Independent oracle numbers.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final openAt = DateTime.utc(2026, 12, 29, 8);
  final tAgree = DateTime.utc(2026, 12, 29, 9);
  final tRecv = DateTime.utc(2026, 12, 29, 10);
  final tCollect = DateTime.utc(2026, 12, 29, 11);
  const rateAt = '2026-12-29T09:00:00.000Z';

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-16 lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-16 HTTP not executed');
  }

  Future<void> startLab({bool tx16Dev = true}) async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(tx16Dev: tx16Dev);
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
        'idempotencyKey': 'tx16-seed-c1-${pb!.workspaceId}',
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
      'effectiveAt': (at ?? openAt).toIso8601String(),
      'payload': payload,
    });
  }

  Future<Map<String, Object?>> snap(ZarPocketBaseRepository remote) =>
      remote.fetchAccountingSnapshot();

  Map<String, Object?> dataOf(Object raw) {
    final map = Map<String, Object?>.from(raw as Map);
    return Map<String, Object?>.from((map['data'] as Map?) ?? map);
  }

  String serverIdentity(Map<String, Object?> snapshot) {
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

    return jsonEncode(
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
  }

  BigInt journalRoleNet(Map<String, Object?> snapshot, String role) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final raw in (snapshot['journals'] as List? ?? const [])) {
      final data = dataOf(raw);
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        if ('${line['accountRole'] ?? ''}' != role) continue;
        debit += BigInt.parse('${line['debitToman'] ?? 0}');
        credit += BigInt.parse('${line['creditToman'] ?? 0}');
      }
    }
    return debit - credit;
  }

  String qtyNet(
    Map<String, Object?> snapshot,
    String cashboxId,
    String assetKey,
  ) {
    var scaled = BigInt.zero;
    var scale = 0;
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['cashboxId'] ?? ''}' != cashboxId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != assetKey) continue;
      final text = '${data['quantityDelta'] ?? 0}';
      final negative = text.startsWith('-');
      final body = negative ? text.substring(1) : text;
      final parts = body.split('.');
      final frac = parts.length > 1 ? parts[1] : '';
      if (frac.length > scale) scale = frac.length;
    }
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['cashboxId'] ?? ''}' != cashboxId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != assetKey) continue;
      final text = '${data['quantityDelta'] ?? 0}';
      final negative = text.startsWith('-');
      final body = negative ? text.substring(1) : text;
      final parts = body.split('.');
      final frac = (parts.length > 1 ? parts[1] : '').padRight(scale, '0');
      final unscaled = BigInt.parse('${parts[0]}$frac');
      scaled += negative ? -unscaled : unscaled;
    }
    if (scale == 0) return scaled.toString();
    final sign = scaled.isNegative ? '-' : '';
    final abs = scaled.abs().toString().padLeft(scale + 1, '0');
    return '$sign${abs.substring(0, abs.length - scale)}.${abs.substring(abs.length - scale)}';
  }

  String remainingToman(Map<String, Object?> snapshot, String personId) {
    var total = BigInt.zero;
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['personId'] ?? ''}' != personId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      if ('${data['economicKind'] ?? ''}' != 'recognizedReceivable') continue;
      total += BigInt.parse('${data['remainingQuantity'] ?? 0}');
    }
    return total.toString();
  }

  String remainingNative(
    Map<String, Object?> snapshot, {
    required String personId,
    required String assetKey,
  }) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['personId'] ?? ''}' != personId) continue;
      if ('${data['assetIdentityKey'] ?? ''}' != assetKey) continue;
      return '${data['remainingQuantity'] ?? 0}';
    }
    fail('native obligation $assetKey missing');
  }

  String tomanArId(Map<String, Object?> snapshot, String personId) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['personId'] ?? ''}' == personId &&
          '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN' &&
          '${data['economicKind'] ?? ''}' == 'recognizedReceivable') {
        return '${map['id'] ?? data['obligationId'] ?? ''}';
      }
    }
    fail('Toman AR for $personId missing');
  }

  String carryingUsd(Map<String, Object?> snapshot) {
    for (final raw in (snapshot['costBasis'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['assetIdentityKey'] ?? ''}' == 'currency:USD') {
        return '${data['carryingCostToman'] ?? 0}';
      }
    }
    return '0';
  }

  int journalCount(Map<String, Object?> snapshot) =>
      (snapshot['journals'] as List? ?? const []).length;

  Future<void> seedOpening(ZarPocketBaseRepository remote, String prefix) async {
    await post(
      remote,
      key: '$prefix-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '50000000'},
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
    await post(
      remote,
      key: '$prefix-usd',
      type: 'openingInventory',
      payload: {
        'assetIdentityKey': 'currency:USD',
        'quantity': '400',
        'carryingCostToman': '40000000',
        'cashboxId': 'main',
      },
      at: openAt.add(const Duration(minutes: 1)),
    );
    await post(
      remote,
      key: '$prefix-ar',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '100000000'},
      at: openAt.add(const Duration(minutes: 2)),
    );
  }

  Map<String, Object?> receiptPayload({
    required String obligationId,
    String qty = '200',
    String rate = '300000',
    String? equivalent = '60000000',
    String cashPart = '0',
    String asset = 'currency:USD',
    String personId = 'C1',
  }) => {
    'personId': personId,
    'obligationId': obligationId,
    'cashboxId': 'main',
    'assetIdentityKey': asset,
    'quantity': qty,
    'agreedRateToman': rate,
    'agreedRateAt': rateAt,
    if (equivalent != null) 'equivalentToman': equivalent,
    'tomanCashAmount': cashPart,
    'confirmed': true,
  };

  test('HTTP TX16-A/C/D and T3 collection', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'a');
    var s = await snap(remote);
    final beforeJournals = journalCount(s);
    final ar = tomanArId(s, 'C1');
    final agree = await post(
      remote,
      key: 'a-agree',
      type: 'fxArConversionAgreement',
      payload: {
        ...receiptPayload(obligationId: ar),
        'confirmed': false,
      }..remove('confirmed'),
      at: tAgree,
    );
    expect(agree['eventId'], isNotNull);
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '100000000');
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(carryingUsd(s), '40000000');
    expect(journalCount(s), beforeJournals);

    final recv = await post(
      remote,
      key: 'a-recv',
      type: 'fxArConversionReceipt',
      payload: {
        ...receiptPayload(obligationId: ar),
        'agreementEventId': agree['eventId'],
      },
      at: tRecv,
    );
    expect(recv['replayed'] == true, isFalse);
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '40000000');
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(carryingUsd(s), '100000000');
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '50000000');
    expect(journalRoleNet(s, 'bank:A'), BigInt.from(50000000));
    expect(journalRoleNet(s, 'inventory_fx'), BigInt.from(100000000));
    expect(journalRoleNet(s, 'ar_control'), BigInt.from(40000000));
    expect(journalRoleNet(s, 'revenue_fx'), BigInt.zero);

    await post(
      remote,
      key: 'a-t3',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '40000000',
        'obligationId': ar,
      },
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '0');
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '90000000');
  });

  test('HTTP TX16-B atomic mixed receipt and N9 invalid FX rejects all', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'b');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final before = serverIdentity(s);
    await expectLater(
      post(
        remote,
        key: 'b-n9',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(
          obligationId: ar,
          cashPart: '40000000',
          rate: '',
        ),
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote);
    expect(serverIdentity(s), before);
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '50000000');

    await post(
      remote,
      key: 'b-mixed',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar, cashPart: '40000000'),
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '0');
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '90000000');
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(carryingUsd(s), '100000000');
    expect(journalRoleNet(s, 'cashbox:main'), isNot(BigInt.zero));
  });

  test('HTTP TX16-D reverse and duplicate reject', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'd');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final recv = await post(
      remote,
      key: 'd-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    await post(
      remote,
      key: 'd-rev',
      type: 'fxArConversionReceiptReversal',
      payload: {'originalEventId': recv['eventId']},
      at: tCollect,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(carryingUsd(s), '40000000');
    expect(remainingToman(s, 'C1'), '100000000');
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '50000000');
    await expectLater(
      post(
        remote,
        key: 'd-rev-dup',
        type: 'fxArConversionReceiptReversal',
        payload: {'originalEventId': recv['eventId']},
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(remainingToman(s, 'C1'), '100000000');
  });

  test('HTTP negatives N1-N11 and identity witnesses preserve books', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'n');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');

    await post(
      remote,
      key: 'n1-buy',
      type: 'tradeAgreement',
      payload: {
        'personId': 'C1',
        'side': 'buy',
        'assetIdentityKey': 'currency:USD',
        'quantity': '600',
        'amountToman': '180000000',
        'tradeId': 'usd-n1',
      },
      at: tAgree,
    );
    s = await snap(remote);
    String usdObl = '';
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['assetIdentityKey'] ?? ''}' == 'currency:USD' &&
          '${data['direction'] ?? ''}' == 'receive') {
        usdObl = '${map['id'] ?? data['obligationId'] ?? ''}';
      }
    }
    expect(usdObl, isNotEmpty);
    var before = serverIdentity(s);
    await expectLater(
      post(
        remote,
        key: 'n1-col',
        type: 'collection',
        payload: {
          'personId': 'C1',
          'cashboxId': 'main',
          'amountToman': '1000000',
          'obligationId': usdObl,
        },
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote);
    expect(remainingNative(s, personId: 'C1', assetKey: 'currency:USD'), '600');
    expect(serverIdentity(s), before);

    for (final entry in {
      'n2-rate': receiptPayload(obligationId: ar, rate: ''),
      'n2-market': {
        ...receiptPayload(obligationId: ar),
        'useMarketRate': true,
      },
      'n3-usd': receiptPayload(obligationId: usdObl, asset: 'currency:EUR'),
      'n4-missing': receiptPayload(obligationId: 'missing-ar'),
      'n7-pay': {
        ...receiptPayload(obligationId: ar),
        'direction': 'pay',
      },
      'n8-frac': receiptPayload(
        obligationId: ar,
        qty: '0.01',
        rate: '300050',
        equivalent: null,
      ),
      'neg-person': receiptPayload(obligationId: ar, personId: 'OTHER'),
      'neg-gold': receiptPayload(obligationId: ar, asset: 'gold:750'),
      'neg-zero': receiptPayload(obligationId: ar, qty: '0'),
      'neg-forged': receiptPayload(obligationId: ar, equivalent: '1'),
      'neg-bank': {
        ...receiptPayload(obligationId: ar),
        'bankAccountId': 'A',
      },
    }.entries) {
      await expectLater(
        post(
          remote,
          key: entry.key,
          type: 'fxArConversionReceipt',
          payload: entry.value,
          at: tRecv,
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
    }
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '100000000');
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(carryingUsd(s), '40000000');

    await post(
      remote,
      key: 'n5-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-TX16',
        'personId': 'C1',
        'obligationId': ar,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      at: tRecv,
    );
    s = await snap(remote);
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.from(10000000));
    expect(remainingToman(s, 'C1'), '90000000');

    await startLab();
    final remote2 = remoteFor();
    await seedOpening(remote2, 'n6');
    s = await snap(remote2);
    final ar2 = tomanArId(s, 'C1');
    await post(
      remote2,
      key: 'n6',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar2,
        qty: '199',
        equivalent: '59700000',
      ),
      at: tRecv,
    );
    s = await snap(remote2);
    expect(remainingToman(s, 'C1'), '40300000');
    await expectLater(
      post(
        remote2,
        key: 'n6-over',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: ar2),
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote2);
    expect(remainingToman(s, 'C1'), '40300000');

    await startLab();
    final remote3 = remoteFor();
    await seedOpening(remote3, 'n10');
    s = await snap(remote3);
    final ar3 = tomanArId(s, 'C1');
    final journalsBefore = journalCount(s);
    await post(
      remote3,
      key: 'n10',
      type: 'fxArConversionAgreement',
      payload: {
        ...receiptPayload(obligationId: ar3),
      }..remove('confirmed'),
      at: tAgree,
    );
    s = await snap(remote3);
    expect(remainingToman(s, 'C1'), '100000000');
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(journalCount(s), journalsBefore);

    await startLab();
    final remote4 = remoteFor();
    await seedOpening(remote4, 'n11');
    s = await snap(remote4);
    final ar4 = tomanArId(s, 'C1');
    final recv = await post(
      remote4,
      key: 'n11-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar4),
      at: tRecv,
    );
    await post(
      remote4,
      key: 'n11-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'C1',
        'side': 'sell',
        'assetIdentityKey': 'currency:USD',
        'quantity': '300',
        'amountToman': '90000000',
        'tradeId': 'usd-n11',
      },
      at: tCollect,
    );
    s = await snap(remote4);
    String sellObl = '';
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['assetIdentityKey'] ?? ''}' == 'currency:USD' &&
          '${data['direction'] ?? ''}' == 'deliver' &&
          '${data['linkedTradeId'] ?? data['tradeId'] ?? ''}'.contains('n11')) {
        sellObl = '${map['id'] ?? data['obligationId'] ?? ''}';
      }
    }
    if (sellObl.isEmpty) {
      for (final raw in (s['obligations'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = dataOf(raw);
        if ('${data['assetIdentityKey'] ?? ''}' == 'currency:USD' &&
            '${data['direction'] ?? ''}' == 'deliver') {
          sellObl = '${map['id'] ?? data['obligationId'] ?? ''}';
        }
      }
    }
    await post(
      remote4,
      key: 'n11-dlv',
      type: 'delivery',
      payload: {
        'obligationId': sellObl,
        'quantity': '300',
        'cashboxId': 'main',
        'transferControl': true,
      },
      at: tCollect,
    );
    s = await snap(remote4);
    expect(qtyNet(s, 'main', 'currency:USD'), '300');
    expect(carryingUsd(s), '50000000');
    before = serverIdentity(s);
    await expectLater(
      post(
        remote4,
        key: 'n11-rev',
        type: 'fxArConversionReceiptReversal',
        payload: {'originalEventId': recv['eventId']},
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote4);
    expect(qtyNet(s, 'main', 'currency:USD'), '300');
    expect(carryingUsd(s), '50000000');
    expect(serverIdentity(s), before);
  });

  test('HTTP replay, conflict, unauthenticated, other workspace, flag off', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final first = await post(
      remote,
      key: 'r-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    final after = serverIdentity(s);
    final replay = await post(
      remote,
      key: 'r-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    expect(replay['replayed'], isTrue);
    s = await snap(remote);
    expect(serverIdentity(s), after);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');

    await expectLater(
      post(
        remote,
        key: 'r-recv',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: ar, qty: '10', equivalent: '3000000'),
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );

    final unauth = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false);
    await expectLater(
      unauth.requestJson(
        'POST',
        '/api/zar/accounting/post',
        body: {
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'r-unauth',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tRecv.toIso8601String(),
          'payload': receiptPayload(obligationId: ar),
        },
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );

    final other = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['C1-w2'],
    );
    await expectLater(
      post(
        remoteFor(token: other.token, workspaceId: other.workspaceId),
        key: 'r-cross',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: ar),
        at: tRecv,
        workspaceId: pb!.workspaceId,
      ),
      throwsA(
        anyOf(
          isA<ZarPocketBaseException>(),
          isA<ZarMembershipRevokedException>(),
        ),
      ),
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(first['eventId'], isNotNull);

    await startLab(tx16Dev: false);
    final gated = remoteFor();
    await seedOpening(gated, 'off');
    s = await snap(gated);
    final arOff = tomanArId(s, 'C1');
    {
      final before = serverIdentity(s);
      await expectLater(
        post(
          gated,
          key: 'off-recv',
          type: 'fxArConversionReceipt',
          payload: receiptPayload(obligationId: arOff),
          at: tRecv,
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      s = await snap(gated);
      expect(serverIdentity(s), before);
    }
  });

  test('HTTP TX16-R1 eligibility confirmation and valid receipt identity', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r1');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final before = serverIdentity(s);
    for (final entry in {
      'r1-zzz': receiptPayload(
        obligationId: ar,
        asset: 'currency:ZZZ',
        qty: '200',
        rate: '300000',
        equivalent: '60000000',
      ),
      'r1-scale': receiptPayload(
        obligationId: ar,
        qty: '0.001',
        rate: '300000',
        equivalent: '300',
      ),
      'r1-missing': {
        ...receiptPayload(obligationId: ar),
      }..remove('confirmed'),
      'r1-false': {
        ...receiptPayload(obligationId: ar),
        'confirmed': false,
      },
      'r1-pending': {
        ...receiptPayload(obligationId: ar),
        'receiptState': 'pending',
      },
      'r1-invalid': {
        ...receiptPayload(obligationId: ar),
        'confirmed': 'true',
      },
      'r1-gold': receiptPayload(obligationId: ar, asset: 'gold:750'),
      'r1-n8': receiptPayload(
        obligationId: ar,
        qty: '0.01',
        rate: '300050',
        equivalent: null,
      ),
    }.entries) {
      await expectLater(
        post(
          remote,
          key: entry.key,
          type: 'fxArConversionReceipt',
          payload: entry.value,
          at: tRecv,
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      s = await snap(remote);
      expect(serverIdentity(s), before, reason: entry.key);
    }
    await post(
      remote,
      key: 'r1-valid',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(remainingToman(s, 'C1'), '40000000');
    expect(carryingUsd(s), '100000000');
  });

  test('HTTP TX16-R2 chronology consumption and reverse order', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r2');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final agree = await post(
      remote,
      key: 'r2-agree',
      type: 'fxArConversionAgreement',
      payload: {
        ...receiptPayload(
          obligationId: ar,
          qty: '50',
          equivalent: '15000000',
        ),
      }..remove('confirmed'),
      at: tRecv,
    );
    var before = serverIdentity(await snap(remote));
    await expectLater(
      post(
        remote,
        key: 'r2-early',
        type: 'fxArConversionReceipt',
        payload: {
          ...receiptPayload(
            obligationId: ar,
            qty: '50',
            equivalent: '15000000',
          ),
          'agreementEventId': agree['eventId'],
        },
        at: tAgree,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    expect(serverIdentity(await snap(remote)), before);
    await expectLater(
      post(
        remote,
        key: 'r2-future-rate',
        type: 'fxArConversionReceipt',
        payload: {
          ...receiptPayload(obligationId: ar),
          'agreedRateAt': tCollect.toIso8601String(),
        },
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    expect(serverIdentity(await snap(remote)), before);
    final first = await post(
      remote,
      key: 'r2-first',
      type: 'fxArConversionReceipt',
      payload: {
        ...receiptPayload(
          obligationId: ar,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree['eventId'],
      },
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '85000000');
    before = serverIdentity(s);
    await expectLater(
      post(
        remote,
        key: 'r2-reuse',
        type: 'fxArConversionReceipt',
        payload: {
          ...receiptPayload(
            obligationId: ar,
            qty: '50',
            equivalent: '15000000',
          ),
          'agreementEventId': agree['eventId'],
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote);
    expect(serverIdentity(s), before);
    expect(remainingToman(s, 'C1'), '85000000');
    final replay = await post(
      remote,
      key: 'r2-first',
      type: 'fxArConversionReceipt',
      payload: {
        ...receiptPayload(
          obligationId: ar,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree['eventId'],
      },
      at: tRecv,
    );
    expect(replay['replayed'], isTrue);
    expect(serverIdentity(await snap(remote)), before);
    await expectLater(
      post(
        remote,
        key: 'r2-early-rev',
        type: 'fxArConversionReceiptReversal',
        payload: {'originalEventId': first['eventId']},
        at: tAgree,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await post(
      remote,
      key: 'r2-rev',
      type: 'fxArConversionReceiptReversal',
      payload: {'originalEventId': first['eventId']},
      at: tCollect,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '400');
    expect(carryingUsd(s), '40000000');
    expect(remainingToman(s, 'C1'), '100000000');
  });

  test('HTTP TX16-C market difference stays display-only on books', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'c');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'c-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    final before = serverIdentity(s);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(carryingUsd(s), '100000000');
    expect(remainingToman(s, 'C1'), '40000000');
    expect(carryingUsd(s), isNot('186000000'));
    s = await snap(remote);
    expect(serverIdentity(s), before);
    expect(carryingUsd(s), '100000000');
  });

  test('HTTP TX16-R1a canonical FX identity rejects alias pools', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r1a');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    final before = serverIdentity(s);
    for (final asset in ['currency:usd', 'currency: USD', 'currency:Usd']) {
      await expectLater(
        post(
          remote,
          key: 'r1a-$asset',
          type: 'fxArConversionReceipt',
          payload: receiptPayload(obligationId: ar, asset: asset),
          at: tRecv,
        ),
        throwsA(isA<ZarPocketBaseException>()),
      );
      s = await snap(remote);
      expect(serverIdentity(s), before, reason: asset);
    }
    await post(
      remote,
      key: 'r1a-valid',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(qtyNet(s, 'main', 'currency:usd'), '0');
    expect(carryingUsd(s), '100000000');
    expect(remainingToman(s, 'C1'), '40000000');
    final usdPools = <String>{};
    for (final raw in (s['costBasis'] as List? ?? const [])) {
      final data = dataOf(raw);
      final key = '${data['assetIdentityKey'] ?? ''}';
      if (key.toUpperCase().contains('USD')) usdPools.add(key);
    }
    expect(usdPools, {'currency:USD'});
  });

  test('HTTP TX16-R3a-final-1 equal effectiveAt receipts remain valid', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r3a1');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a1-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '40000000');
    var firstBefore = '';
    var firstAfter = '';
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '60000000') {
        firstBefore = '${data['before'] ?? ''}';
        firstAfter = '${data['after'] ?? ''}';
      }
    }
    expect(firstBefore, '100000000');
    expect(firstAfter, '40000000');
    await post(
      remote,
      key: 'r3a1-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '700');
    expect(carryingUsd(s), '130000000');
    expect(remainingToman(s, 'C1'), '10000000');
    var secondBefore = '';
    var secondAfter = '';
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '30000000') {
        secondBefore = '${data['before'] ?? ''}';
        secondAfter = '${data['after'] ?? ''}';
      }
    }
    expect(secondBefore, '40000000');
    expect(secondAfter, '10000000');
    final replay1 = await post(
      remote,
      key: 'r3a1-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    expect(replay1['replayed'] == true || replay1['eventId'] != null, isTrue);
    final replay2 = await post(
      remote,
      key: 'r3a1-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    expect(replay2['replayed'] == true || replay2['eventId'] != null, isTrue);
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '700');
    expect(remainingToman(s, 'C1'), '10000000');
    await post(
      remote,
      key: 'r3a1-rev-src',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '10',
        equivalent: '3000000',
      ),
      at: tRecv,
    );
    s = await snap(remote);
    String reverseSrc = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${map['idempotencyKey'] ?? dataOf(raw)['idempotencyKey'] ?? ''}' ==
          'r3a1-rev-src') {
        reverseSrc = '${map['id'] ?? dataOf(raw)['eventId'] ?? ''}';
      }
    }
    expect(reverseSrc, isNotEmpty);
    await post(
      remote,
      key: 'r3a1-rev',
      type: 'fxArConversionReceiptReversal',
      payload: {'originalEventId': reverseSrc},
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '10000000');
    await post(
      remote,
      key: 'r3a1-collect',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '10000000',
        'obligationId': ar,
      },
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '0');
  });

  test('HTTP TX16-R3a-final-2 extra journal lines and remaining mutation fail closed', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await seedOpening(remote, 'r3a2');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a2-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '40000000');
    String journalId = '';
    List<Object?> lines = const [];
    String movementId = '';
    String eventId = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['economicType'] ?? ''}' == 'fxArConversionReceipt') {
        eventId = '${map['id'] ?? ''}';
      }
    }
    for (final raw in (s['journals'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == eventId) {
        journalId = '${map['id'] ?? ''}';
        lines = List<Object?>.from(data['lines'] as List? ?? const []);
      }
    }
    for (final raw in (s['movements'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['eventId'] ?? ''}' == eventId) {
        movementId = '${map['id'] ?? ''}';
      }
    }
    expect(journalId, isNotEmpty);
    expect(movementId, isNotEmpty);
    final extraLines = [
      ...lines,
      {
        'accountRole': 'ar_control',
        'debitToman': '10000000',
        'creditToman': '0',
        'personId': 'C1',
      },
      {
        'accountRole': 'inventory_fx',
        'debitToman': '0',
        'creditToman': '10000000',
        'personId': 'C1',
      },
    ];
    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'journalLines',
        'journalId': journalId,
        'lines': extraLines,
      },
    );
    await expectLater(snap(remote), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remote,
        key: 'r3a2-recv',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: ar),
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await startLab();
    final remoteRem = remoteFor();
    final clientRem =
        ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
          ..authToken = pb!.token;
    await seedOpening(remoteRem, 'r3a2-rem');
    s = await snap(remoteRem);
    final arRem = tomanArId(s, 'C1');
    await post(
      remoteRem,
      key: 'r3a2-rem-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arRem),
      at: tRecv,
    );
    s = await snap(remoteRem);
    expect(remainingToman(s, 'C1'), '40000000');
    final beforeRem = serverIdentity(s);
    await clientRem.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'obligation',
        'obligationId': arRem,
        'remainingQuantity': '90000000',
      },
    );
    await expectLater(snap(remoteRem), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteRem,
        key: 'r3a2-new',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: arRem),
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await expectLater(
      post(
        remoteRem,
        key: 'r3a2-rem-recv',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: arRem),
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    expect(beforeRem, isNotEmpty);

    await startLab();
    final remote2 = remoteFor();
    final client2 = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await seedOpening(remote2, 'r3a2b');
    s = await snap(remote2);
    final ar2 = tomanArId(s, 'C1');
    await post(
      remote2,
      key: 'r3a2b-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar2),
      at: tRecv,
    );
    s = await snap(remote2);
    eventId = '';
    movementId = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['economicType'] ?? ''}' == 'fxArConversionReceipt') {
        eventId = '${map['id'] ?? ''}';
      }
    }
    for (final raw in (s['movements'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['eventId'] ?? ''}' == eventId) {
        movementId = '${map['id'] ?? ''}';
      }
    }
    await client2.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'movement',
        'movementId': movementId,
        'effectiveAt': '',
      },
    );
    await expectLater(snap(remote2), throwsA(isA<ZarPocketBaseException>()));
  });

  test('HTTP TX16-R3a-final-c1 equal createdAt remains reconstructable', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await seedOpening(remote, 'r3a1c');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a1c-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    await post(
      remote,
      key: 'r3a1c-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '700');
    expect(carryingUsd(s), '130000000');
    expect(remainingToman(s, 'C1'), '10000000');
    final receiptIds = <String>[];
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['economicType'] ?? ''}' == 'fxArConversionReceipt') {
        receiptIds.add('${map['id'] ?? ''}');
      }
    }
    expect(receiptIds, hasLength(2));
    const tied = '2026-12-29T10:00:00.000Z';
    for (final eventId in receiptIds) {
      await client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'eventCreatedAt',
          'eventId': eventId,
          'createdAt': tied,
        },
      );
    }
    s = await snap(remote);
    expect(qtyNet(s, 'main', 'currency:USD'), '700');
    expect(remainingToman(s, 'C1'), '10000000');
    final replay1 = await post(
      remote,
      key: 'r3a1c-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    expect(replay1['replayed'] == true || replay1['eventId'] != null, isTrue);
    final replay2 = await post(
      remote,
      key: 'r3a1c-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    expect(replay2['replayed'] == true || replay2['eventId'] != null, isTrue);
    await post(
      remote,
      key: 'r3a1c-collect',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '10000000',
        'obligationId': ar,
      },
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '0');
  });

  test('HTTP TX16-R3a-final-c2 fulfilment lineage and mixed cashbox fail closed', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await seedOpening(remote, 'r3a2c');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a2c-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    await post(
      remote,
      key: 'r3a2c-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    await post(
      remote,
      key: 'r3a2c-collect',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '5000000',
        'obligationId': ar,
      },
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '5000000');
    String fulfilmentId = '';
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '5000000') {
        fulfilmentId = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    expect(fulfilmentId, isNotEmpty);
    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilment',
        'fulfilmentId': fulfilmentId,
        'quantity': '1000000',
        'after': '9000000',
      },
    );
    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'obligation',
        'obligationId': ar,
        'remainingQuantity': '9000000',
      },
    );
    await expectLater(snap(remote), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remote,
        key: 'r3a2c-collect',
        type: 'collection',
        payload: {
          'personId': 'C1',
          'cashboxId': 'main',
          'amountToman': '5000000',
          'obligationId': ar,
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await expectLater(
      post(
        remote,
        key: 'r3a2c-overcollect',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(
          obligationId: ar,
          qty: '30',
          equivalent: '9000000',
        ),
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );

    await startLab();
    final remoteMixed = remoteFor();
    final clientMixed =
        ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
          ..authToken = pb!.token;
    await seedOpening(remoteMixed, 'r3a2c-mixed');
    s = await snap(remoteMixed);
    final arMixed = tomanArId(s, 'C1');
    await post(
      remoteMixed,
      key: 'r3a2c-mixed',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arMixed, cashPart: '10000000'),
      at: tRecv,
    );
    s = await snap(remoteMixed);
    String journalId = '';
    List<Object?> lines = const [];
    String eventId = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['economicType'] ?? ''}' == 'fxArConversionReceipt') {
        eventId = '${map['id'] ?? ''}';
      }
    }
    for (final raw in (s['journals'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == eventId) {
        journalId = '${map['id'] ?? ''}';
        lines = List<Object?>.from(data['lines'] as List? ?? const []);
      }
    }
    expect(journalId, isNotEmpty);
    final mutatedLines = [
      for (final raw in lines)
        () {
          final line = Map<String, Object?>.from(raw as Map);
          final role = '${line['accountRole'] ?? ''}';
          if (role.startsWith('cashbox:')) {
            line['cashboxId'] = 'vault';
          }
          return line;
        }(),
    ];
    await clientMixed.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'journalLines',
        'journalId': journalId,
        'lines': mutatedLines,
      },
    );
    await expectLater(snap(remoteMixed), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteMixed,
        key: 'r3a2c-mixed',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(obligationId: arMixed, cashPart: '10000000'),
        at: tRecv,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
  });

  test('HTTP TX16-R3a-final-c2-residual A missing fulfilment and ordinary account', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await seedOpening(remote, 'r3a2r-a');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a2r-a-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    await post(
      remote,
      key: 'r3a2r-a-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    await post(
      remote,
      key: 'r3a2r-a-collect',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '5000000',
        'obligationId': ar,
      },
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '5000000');
    String fulfilmentId = '';
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '5000000') {
        fulfilmentId = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    expect(fulfilmentId, isNotEmpty);
    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilmentDelete',
        'fulfilmentId': fulfilmentId,
      },
    );
    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'obligation',
        'obligationId': ar,
        'remainingQuantity': '10000000',
      },
    );
    await expectLater(snap(remote), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remote,
        key: 'r3a2r-a-collect',
        type: 'collection',
        payload: {
          'personId': 'C1',
          'cashboxId': 'main',
          'amountToman': '5000000',
          'obligationId': ar,
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await expectLater(
      post(
        remote,
        key: 'r3a2r-a-overcollect',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(
          obligationId: ar,
          qty: '30',
          equivalent: '9000000',
        ),
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );

    await startLab();
    final remoteAcct = remoteFor();
    final clientAcct =
        ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
          ..authToken = pb!.token;
    await seedOpening(remoteAcct, 'r3a2r-a2');
    s = await snap(remoteAcct);
    final arAcct = tomanArId(s, 'C1');
    await post(
      remoteAcct,
      key: 'r3a2r-a2-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arAcct),
      at: tRecv,
    );
    await post(
      remoteAcct,
      key: 'r3a2r-a2-collect',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '5000000',
        'obligationId': arAcct,
      },
      at: tCollect,
    );
    s = await snap(remoteAcct);
    String journalId = '';
    List<Object?> lines = const [];
    String eventId = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${dataOf(raw)['economicType'] ?? ''}' == 'collection' &&
          '${dataOf(raw)['idempotencyKey'] ?? map['idempotencyKey'] ?? ''}' ==
              'r3a2r-a2-collect') {
        eventId = '${map['id'] ?? ''}';
      }
    }
    if (eventId.isEmpty) {
      for (final raw in (s['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        if ('${dataOf(raw)['economicType'] ?? ''}' == 'collection') {
          eventId = '${map['id'] ?? ''}';
        }
      }
    }
    for (final raw in (s['journals'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == eventId) {
        journalId = '${map['id'] ?? ''}';
        lines = List<Object?>.from(data['lines'] as List? ?? const []);
      }
    }
    expect(journalId, isNotEmpty);
    final mutatedLines = [
      for (final raw in lines)
        () {
          final line = Map<String, Object?>.from(raw as Map);
          final role = '${line['accountRole'] ?? ''}';
          if (role.startsWith('cashbox:')) {
            line['accountId'] = 'acct-1500';
          }
          return line;
        }(),
    ];
    await clientAcct.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'journalLines',
        'journalId': journalId,
        'lines': mutatedLines,
      },
    );
    await expectLater(snap(remoteAcct), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteAcct,
        key: 'r3a2r-a2-collect',
        type: 'collection',
        payload: {
          'personId': 'C1',
          'cashboxId': 'main',
          'amountToman': '5000000',
          'obligationId': arAcct,
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
  });

  test('HTTP TX16-R3a-final-c2-residual B shared AR POS and whole-check', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'r3a2r-b1');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'r3a2r-b1-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    expect(remainingToman(await snap(remote), 'C1'), '40000000');
    final pos = await post(
      remote,
      key: 'r3a2r-b1-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-TX16-B1',
        'personId': 'C1',
        'obligationId': ar,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      at: tCollect,
    );
    expect(remainingToman(await snap(remote), 'C1'), '30000000');
    expect(journalRoleNet(await snap(remote), 'pos_clearing'), BigInt.from(10000000));
    expect(qtyNet(await snap(remote), 'main', 'currency:USD'), '600');
    expect(qtyNet(await snap(remote), 'main', 'currency:TOMAN'), '50000000');
    expect(carryingUsd(await snap(remote)), '100000000');
    await post(
      remote,
      key: 'r3a2r-b1-pos-cancel',
      type: 'posCancel',
      payload: {
        'captureId': 'POS-TX16-B1',
        'originalEventId': '${pos['eventId'] ?? ''}',
      },
      at: tCollect.add(const Duration(minutes: 1)),
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '40000000');
    expect(journalRoleNet(s, 'pos_clearing'), BigInt.zero);
    expect(qtyNet(s, 'main', 'currency:USD'), '600');
    expect(qtyNet(s, 'main', 'currency:TOMAN'), '50000000');
    expect(carryingUsd(s), '100000000');
    await post(
      remote,
      key: 'r3a2r-b1-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-TX16-B1',
        'personId': 'C1',
        'obligationId': ar,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      at: tCollect,
    );
    expect(remainingToman(await snap(remote), 'C1'), '40000000');
    final beforeB1 = serverIdentity(await snap(remote));
    String posFul = '';
    for (final raw in ((await snap(remote))['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '10000000') {
        posFul = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    expect(posFul, isNotEmpty);
    final clientB1 = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await clientB1.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilment',
        'fulfilmentId': posFul,
        'quantity': '1',
      },
    );
    await expectLater(snap(remote), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remote,
        key: 'r3a2r-b1-pos',
        type: 'posCapture',
        payload: {
          'captureId': 'POS-TX16-B1',
          'personId': 'C1',
          'obligationId': ar,
          'bankAccountId': 'A',
          'grossToman': '10000000',
          'feeToman': '0',
          'netToman': '10000000',
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    expect(beforeB1, isNotEmpty);

    await startLab();
    final remoteB2 = remoteFor();
    await seedOpening(remoteB2, 'r3a2r-b2');
    s = await snap(remoteB2);
    final arB2 = tomanArId(s, 'C1');
    await post(
      remoteB2,
      key: 'r3a2r-b2-pos',
      type: 'posCapture',
      payload: {
        'captureId': 'POS-TX16-B2',
        'personId': 'C1',
        'obligationId': arB2,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      at: tRecv,
    );
    expect(remainingToman(await snap(remoteB2), 'C1'), '90000000');
    await post(
      remoteB2,
      key: 'r3a2r-b2-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arB2),
      at: tCollect,
    );
    expect(remainingToman(await snap(remoteB2), 'C1'), '30000000');

    await startLab();
    final remoteB3 = remoteFor();
    await seedOpening(remoteB3, 'r3a2r-b3');
    s = await snap(remoteB3);
    final arB3 = tomanArId(s, 'C1');
    await post(
      remoteB3,
      key: 'r3a2r-b3-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arB3),
      at: tRecv,
    );
    expect(remainingToman(await snap(remoteB3), 'C1'), '40000000');
    final check = await post(
      remoteB3,
      key: 'r3a2r-b3-check',
      type: 'checkReceive',
      payload: {
        'checkId': 'CHK-TX16-B3',
        'personId': 'C1',
        'obligationId': arB3,
        'bankAccountId': 'A',
        'amountToman': '40000000',
        'issuerId': 'c1-drawer',
        'drawerBank': 'melli',
        'series': '12',
        'number': '1601',
        'dueDate': '2026-12-30',
      },
      at: tCollect,
    );
    expect(remainingToman(await snap(remoteB3), 'C1'), '0');
    await post(
      remoteB3,
      key: 'r3a2r-b3-check-cancel',
      type: 'checkCancel',
      payload: {
        'checkId': 'CHK-TX16-B3',
        'originalEventId': '${check['eventId'] ?? ''}',
      },
      at: tCollect.add(const Duration(minutes: 1)),
    );
    expect(remainingToman(await snap(remoteB3), 'C1'), '40000000');
    String checkFul = '';
    for (final raw in ((await snap(remoteB3))['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['quantity'] ?? ''}' == '40000000') {
        checkFul = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    expect(checkFul, isNotEmpty);
    final clientB3 = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await clientB3.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilment',
        'fulfilmentId': checkFul,
        'quantity': '1',
      },
    );
    await expectLater(snap(remoteB3), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteB3,
        key: 'r3a2r-b3-check',
        type: 'checkReceive',
        payload: {
          'checkId': 'CHK-TX16-B3',
          'personId': 'C1',
          'obligationId': arB3,
          'bankAccountId': 'A',
          'amountToman': '40000000',
          'issuerId': 'c1-drawer',
          'drawerBank': 'melli',
          'series': '12',
          'number': '1601',
          'dueDate': '2026-12-30',
        },
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
  });

  test('HTTP TX16-R3a-final-c2-residual A-implicit ordinary collection lineage', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'aimpl-a');
    var s = await snap(remote);
    final ar = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'aimpl-a-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar),
      at: tRecv,
    );
    await post(
      remote,
      key: 'aimpl-a-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    final collectPayload = {
      'personId': 'C1',
      'cashboxId': 'main',
      'amountToman': '5000000',
    };
    await post(
      remote,
      key: 'aimpl-a-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '5000000');
    String collectEventId = '';
    String collectFingerprint = '';
    Map<String, Object?> storedCollectPayload = const {};
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'collection' &&
          '${data['idempotencyKey'] ?? map['idempotencyKey'] ?? ''}' ==
              'aimpl-a-collect') {
        collectEventId = '${map['id'] ?? data['eventId'] ?? ''}';
        collectFingerprint =
            '${map['payloadFingerprint'] ?? data['payloadFingerprint'] ?? ''}';
        storedCollectPayload = Map<String, Object?>.from(
          (data['payload'] as Map?) ?? const {},
        );
      }
    }
    expect(collectEventId, isNotEmpty);
    expect(storedCollectPayload.containsKey('obligationId'), isFalse);
    expect(collectFingerprint, isNotEmpty);
    var fulfilmentCount = 0;
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == collectEventId) {
        fulfilmentCount += 1;
        expect('${data['obligationId'] ?? ''}', ar);
        expect('${data['quantity'] ?? ''}', '5000000');
      }
    }
    expect(fulfilmentCount, 1);
    final replay = await post(
      remote,
      key: 'aimpl-a-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    expect(replay['replayed'], isTrue);
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '5000000');

    await startLab();
    final remoteB = remoteFor();
    await seedOpening(remoteB, 'aimpl-b');
    s = await snap(remoteB);
    final arB = tomanArId(s, 'C1');
    await post(
      remoteB,
      key: 'aimpl-b-collect',
      type: 'collection',
      payload: collectPayload,
      at: tAgree,
    );
    s = await snap(remoteB);
    expect(remainingToman(s, 'C1'), '95000000');
    await post(
      remoteB,
      key: 'aimpl-b-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arB),
      at: tRecv,
    );
    s = await snap(remoteB);
    expect(remainingToman(s, 'C1'), '35000000');
    for (final raw in (s['events'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'collection') {
        final payload = Map<String, Object?>.from(
          (data['payload'] as Map?) ?? const {},
        );
        expect(payload.containsKey('obligationId'), isFalse);
      }
    }
    final replayB = await post(
      remoteB,
      key: 'aimpl-b-collect',
      type: 'collection',
      payload: collectPayload,
      at: tAgree,
    );
    expect(replayB['replayed'], isTrue);
    s = await snap(remoteB);
    expect(remainingToman(s, 'C1'), '35000000');

    await startLab();
    final remoteC = remoteFor();
    final clientC =
        ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
          ..authToken = pb!.token;
    await seedOpening(remoteC, 'aimpl-c');
    s = await snap(remoteC);
    final arC = tomanArId(s, 'C1');
    await post(
      remoteC,
      key: 'aimpl-c-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arC),
      at: tRecv,
    );
    await post(
      remoteC,
      key: 'aimpl-c-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: arC,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    await post(
      remoteC,
      key: 'aimpl-c-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    s = await snap(remoteC);
    expect(remainingToman(s, 'C1'), '5000000');
    String fulfilmentId = '';
    String cEventId = '';
    String cFingerprint = '';
    Object? cJournal;
    Object? cMovement;
    Map<String, Object?> cPayload = const {};
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'collection') {
        cEventId = '${map['id'] ?? ''}';
        cFingerprint =
            '${map['payloadFingerprint'] ?? data['payloadFingerprint'] ?? ''}';
        cPayload = Map<String, Object?>.from(
          (data['payload'] as Map?) ?? const {},
        );
      }
    }
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == cEventId) {
        fulfilmentId = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    for (final raw in (s['journals'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == cEventId) {
        cJournal = data;
      }
    }
    for (final raw in (s['movements'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == cEventId) {
        cMovement = data;
      }
    }
    expect(fulfilmentId, isNotEmpty);
    expect(cPayload.containsKey('obligationId'), isFalse);
    final beforeCorrupt = serverIdentity(s);
    await clientC.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilmentDelete',
        'fulfilmentId': fulfilmentId,
      },
    );
    await clientC.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'obligation',
        'obligationId': arC,
        'remainingQuantity': '10000000',
      },
    );
    await expectLater(snap(remoteC), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteC,
        key: 'aimpl-c-collect',
        type: 'collection',
        payload: collectPayload,
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await expectLater(
      post(
        remoteC,
        key: 'aimpl-c-overcollect',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(
          obligationId: arC,
          qty: '30',
          equivalent: '9000000',
        ),
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    expect(beforeCorrupt, isNotEmpty);
    expect(cFingerprint, isNotEmpty);
    expect(cJournal, isNotNull);
    expect(cMovement, isNotNull);

    await startLab();
    final remoteD = remoteFor();
    await seedOpening(remoteD, 'aimpl-d');
    await post(
      remoteD,
      key: 'aimpl-d-ar2',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '100000000'},
      at: openAt.add(const Duration(minutes: 3)),
    );
    s = await snap(remoteD);
    final arIds = <String>[];
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['personId'] ?? ''}' == 'C1' &&
          '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN' &&
          '${data['economicKind'] ?? ''}' == 'recognizedReceivable') {
        arIds.add('${map['id'] ?? data['obligationId'] ?? ''}');
      }
    }
    expect(arIds, hasLength(2));
    await post(
      remoteD,
      key: 'aimpl-d-recv',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arIds.first),
      at: tRecv,
    );
    s = await snap(remoteD);
    final beforeD = serverIdentity(s);
    await expectLater(
      post(
        remoteD,
        key: 'aimpl-d-missing',
        type: 'collection',
        payload: collectPayload,
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remoteD);
    expect(serverIdentity(s), beforeD);
    await post(
      remoteD,
      key: 'aimpl-d-explicit',
      type: 'collection',
      payload: {
        ...collectPayload,
        'obligationId': arIds.first,
      },
      at: tCollect,
    );
    s = await snap(remoteD);
    String remainingOf(String id) {
      for (final raw in (s['obligations'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = dataOf(raw);
        if ('${map['id'] ?? data['obligationId'] ?? ''}' == id) {
          return '${data['remainingQuantity'] ?? 0}';
        }
      }
      fail('obligation $id missing');
    }

    expect(remainingOf(arIds.first), '35000000');
    expect(remainingOf(arIds.last), '100000000');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('HTTP TX16 A-implicit-causal-opening later AR same effectiveAt', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    addTearDown(() async => pb?.close());
    final remote = remoteFor();
    await seedOpening(remote, 'aicausal-a');
    var s = await snap(remote);
    final ar1 = tomanArId(s, 'C1');
    await post(
      remote,
      key: 'aicausal-a-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: ar1),
      at: tRecv,
    );
    await post(
      remote,
      key: 'aicausal-a-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: ar1,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    final collectPayload = {
      'personId': 'C1',
      'cashboxId': 'main',
      'amountToman': '5000000',
    };
    await post(
      remote,
      key: 'aicausal-a-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    s = await snap(remote);
    expect(remainingToman(s, 'C1'), '5000000');
    String collectEventId = '';
    String collectFingerprint = '';
    String collectCreatedAt = '';
    Map<String, Object?> storedCollectPayload = const {};
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'collection' &&
          '${data['idempotencyKey'] ?? map['idempotencyKey'] ?? ''}' ==
              'aicausal-a-collect') {
        collectEventId = '${map['id'] ?? data['eventId'] ?? ''}';
        collectFingerprint =
            '${map['payloadFingerprint'] ?? data['payloadFingerprint'] ?? ''}';
        collectCreatedAt = '${data['createdAt'] ?? ''}';
        storedCollectPayload = Map<String, Object?>.from(
          (data['payload'] as Map?) ?? const {},
        );
      }
    }
    expect(collectEventId, isNotEmpty);
    expect(storedCollectPayload.containsKey('obligationId'), isFalse);
    expect(collectFingerprint, isNotEmpty);
    expect(collectCreatedAt, isNotEmpty);
    await post(
      remote,
      key: 'aicausal-a-ar2',
      type: 'openingReceivable',
      payload: {'personId': 'C1', 'amountToman': '100000000'},
      at: tCollect,
    );
    s = await snap(remote);
    String remainingOf(String id) {
      for (final raw in (s['obligations'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = dataOf(raw);
        if ('${map['id'] ?? data['obligationId'] ?? ''}' == id) {
          return '${data['remainingQuantity'] ?? 0}';
        }
      }
      fail('obligation $id missing');
    }

    final arIds = <String>[];
    String ar2 = '';
    String ar2CreatedAt = '';
    for (final raw in (s['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['personId'] ?? ''}' == 'C1' &&
          '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN' &&
          '${data['economicKind'] ?? ''}' == 'recognizedReceivable') {
        final id = '${map['id'] ?? data['obligationId'] ?? ''}';
        arIds.add(id);
        if (id != ar1) {
          ar2 = id;
          expect('${data['openedAt'] ?? ''}', tCollect.toIso8601String());
        }
      }
    }
    expect(arIds, hasLength(2));
    expect(ar2, isNotEmpty);
    expect(remainingOf(ar1), '5000000');
    expect(remainingOf(ar2), '100000000');
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'openingReceivable' &&
          '${data['idempotencyKey'] ?? map['idempotencyKey'] ?? ''}' ==
              'aicausal-a-ar2') {
        ar2CreatedAt = '${data['createdAt'] ?? ''}';
      }
    }
    expect(ar2CreatedAt, isNotEmpty);
    expect(
      DateTime.parse(ar2CreatedAt).toUtc().isAfter(
        DateTime.parse(collectCreatedAt).toUtc(),
      ),
      isTrue,
    );
    var fulfilmentCount = 0;
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == collectEventId) {
        fulfilmentCount += 1;
        expect('${data['obligationId'] ?? ''}', ar1);
        expect('${data['quantity'] ?? ''}', '5000000');
      }
    }
    expect(fulfilmentCount, 1);
    final replay = await post(
      remote,
      key: 'aicausal-a-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    expect(replay['replayed'], isTrue);
    s = await snap(remote);
    expect(remainingOf(ar1), '5000000');
    expect(remainingOf(ar2), '100000000');
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${map['id'] ?? ''}' == collectEventId) {
        expect(
          '${map['payloadFingerprint'] ?? data['payloadFingerprint'] ?? ''}',
          collectFingerprint,
        );
        expect(
          Map<String, Object?>.from((data['payload'] as Map?) ?? const {})
              .containsKey('obligationId'),
          isFalse,
        );
      }
    }

    final beforeB = serverIdentity(s);
    await expectLater(
      post(
        remote,
        key: 'aicausal-b-missing',
        type: 'collection',
        payload: {
          'personId': 'C1',
          'cashboxId': 'main',
          'amountToman': '50000000',
        },
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    s = await snap(remote);
    expect(serverIdentity(s), beforeB);
    await post(
      remote,
      key: 'aicausal-b-explicit',
      type: 'collection',
      payload: {
        'personId': 'C1',
        'cashboxId': 'main',
        'amountToman': '50000000',
        'obligationId': ar2,
      },
      at: tCollect.add(const Duration(minutes: 1)),
    );
    s = await snap(remote);
    expect(remainingOf(ar1), '5000000');
    expect(remainingOf(ar2), '50000000');

    await startLab();
    final remoteC = remoteFor();
    final clientC =
        ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
          ..authToken = pb!.token;
    await seedOpening(remoteC, 'aicausal-c');
    s = await snap(remoteC);
    final arC = tomanArId(s, 'C1');
    await post(
      remoteC,
      key: 'aicausal-c-recv-1',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(obligationId: arC),
      at: tRecv,
    );
    await post(
      remoteC,
      key: 'aicausal-c-recv-2',
      type: 'fxArConversionReceipt',
      payload: receiptPayload(
        obligationId: arC,
        qty: '100',
        equivalent: '30000000',
      ),
      at: tRecv,
    );
    await post(
      remoteC,
      key: 'aicausal-c-collect',
      type: 'collection',
      payload: collectPayload,
      at: tCollect,
    );
    s = await snap(remoteC);
    expect(remainingToman(s, 'C1'), '5000000');
    String fulfilmentId = '';
    String cEventId = '';
    for (final raw in (s['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['economicType'] ?? ''}' == 'collection') {
        cEventId = '${map['id'] ?? ''}';
      }
    }
    for (final raw in (s['fulfilments'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = dataOf(raw);
      if ('${data['eventId'] ?? ''}' == cEventId) {
        fulfilmentId = '${map['id'] ?? data['fulfilmentId'] ?? ''}';
      }
    }
    expect(fulfilmentId, isNotEmpty);
    await clientC.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'fulfilmentDelete',
        'fulfilmentId': fulfilmentId,
      },
    );
    await clientC.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'obligation',
        'obligationId': arC,
        'remainingQuantity': '10000000',
      },
    );
    await expectLater(snap(remoteC), throwsA(isA<ZarPocketBaseException>()));
    await expectLater(
      post(
        remoteC,
        key: 'aicausal-c-collect',
        type: 'collection',
        payload: collectPayload,
        at: tCollect,
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
    await expectLater(
      post(
        remoteC,
        key: 'aicausal-c-overcollect',
        type: 'fxArConversionReceipt',
        payload: receiptPayload(
          obligationId: arC,
          qty: '30',
          equivalent: '9000000',
        ),
        at: tCollect.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<ZarPocketBaseException>()),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// Direct PocketBase HTTP witnesses for E2-TX-14. Independent oracle numbers.
void main() {
  ZarE2c5DisposablePocketBase? pb;
  final day = DateTime.utc(2026, 12, 20, 12);

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-14 lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-14 HTTP not executed');
  }

  Future<void> startLab() async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(
      manufacturedDev: true,
      tx14Dev: true,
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

  Future<void> seedPiece(
    ZarPocketBaseClient client, {
    required String workspaceId,
    required String pieceId,
    required String snapshotId,
    required String consideration,
    required Map<String, Object?> pricing,
    String token = '',
    String cashboxId = 'main',
  }) {
    const net = '4.000';
    const pure = '3.000';
    const gross = '5.000';
    const stone = '1.000';
    final identity = 'mgold:piece:$pieceId';
    final sealedFp = [
      identity,
      net,
      '750',
      pure,
      gross,
      stone,
      '1',
      cashboxId,
      'owned',
      '',
    ].join('|');
    return client.requestJson(
      'POST',
      '/api/zar/accounting/test/manufactured-seed',
      body: {
        'workspaceId': workspaceId,
        'identityKey': identity,
        'pieceCount': 1,
        'grossGrams': gross,
        'nonMetalGrams': stone,
        'netAlloyGrams': net,
        'fineness': '750',
        'pureMetalGrams': pure,
        'ownership': 'owned',
        'cashboxId': cashboxId,
        'snapshotId': snapshotId,
        'sealedAttributeFingerprint': sealedFp,
        'policyVersion': 'pp-tx14',
        'contractualConsiderationToman': consideration,
        'pricing': pricing,
        ...pricing,
      },
    );
  }

  Map<String, Object?> buyPricing({String discount = '0'}) => {
        'materialRefToman': '12000000',
        'nonMetalCommercialToman': '0',
        'labourToman': '0',
        'markupToman': '0',
        'discountToman': discount,
        'preTaxCommercialToman':
            (BigInt.parse('12000000') - BigInt.parse(discount)).toString(),
      };

  Map<String, Object?> sellPricing({
    String labour = '1500000',
    String discount = '1000000',
  }) {
    final goodsNet =
        BigInt.parse('10500000') - BigInt.parse(discount);
    return {
      'materialRefToman': '10000000',
      'nonMetalCommercialToman': '0',
      'labourToman': labour,
      'markupToman': '500000',
      'discountToman': discount,
      'preTaxCommercialToman': (goodsNet + BigInt.parse(labour)).toString(),
    };
  }

  String obligationId(
    Map<String, Object?> snapshot, {
    required String assetKey,
    required String direction,
    required String kind,
    String? tradeId,
  }) {
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['assetIdentityKey'] ?? ''}' != assetKey) continue;
      if ('${data['direction'] ?? ''}' != direction) continue;
      if ('${data['economicKind'] ?? ''}' != kind) continue;
      if (tradeId != null && '${data['linkedTradeId'] ?? ''}' != tradeId) {
        continue;
      }
      if ('${data['remainingQuantity'] ?? '0'}' == '0') continue;
      return '${map['id'] ?? data['obligationId'] ?? ''}';
    }
    fail('obligation $assetKey/$direction/$kind missing');
  }

  BigInt accountNetCredit(Map<String, Object?> snapshot, String accountId) {
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final raw in (snapshot['journals'] as List? ?? const [])) {
      final data = Map<String, Object?>.from(
        ((raw as Map)['data'] as Map?) ?? raw,
      );
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        if ('${line['accountId'] ?? line['account_id'] ?? ''}' != accountId) {
          continue;
        }
        credit += BigInt.parse('${line['creditToman'] ?? 0}');
        debit += BigInt.parse('${line['debitToman'] ?? 0}');
      }
    }
    return credit - debit;
  }

  BigInt remainingObligation(
    Map<String, Object?> snapshot, {
    required String assetKey,
    required String direction,
    required String kind,
    String? tradeId,
  }) {
    var sum = BigInt.zero;
    for (final raw in (snapshot['obligations'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      if ('${data['assetIdentityKey'] ?? ''}' != assetKey) continue;
      if ('${data['direction'] ?? ''}' != direction) continue;
      if ('${data['economicKind'] ?? ''}' != kind) continue;
      if (tradeId != null && '${data['linkedTradeId'] ?? ''}' != tradeId) {
        continue;
      }
      sum += BigInt.parse('${data['remainingQuantity'] ?? '0'}');
    }
    return sum;
  }

  BigInt sidCarrying(Map<String, Object?> snapshot, String pieceId) {
    for (final raw in (snapshot['costBasis'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
      final key = '${map['assetIdentityKey'] ?? data['assetIdentityKey'] ?? ''}';
      if (key != 'mgold:piece:$pieceId') continue;
      return BigInt.parse('${data['carryingCostToman'] ?? '0'}');
    }
    return BigInt.zero;
  }

  Object? canonicalJson(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((k) => '$k').toList()..sort();
      return {for (final k in keys) k: canonicalJson(value[k])};
    }
    if (value is List) {
      final items = [for (final item in value) canonicalJson(item)];
      items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
      return items;
    }
    return value;
  }

  String durableIdentity(
    Map<String, Object?> snapshot, {
    bool includeAccounts = true,
  }) =>
      jsonEncode(
        canonicalJson({
          'events': snapshot['events'],
          'journals': snapshot['journals'],
          'obligations': snapshot['obligations'],
          'movements': snapshot['movements'],
          'costBasis': snapshot['costBasis'],
          if (includeAccounts) 'accounts': snapshot['accounts'],
        }),
      );

  BigInt cashNet(Map<String, Object?> snapshot) {
    var sum = BigInt.zero;
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = Map<String, Object?>.from(
        ((raw as Map)['data'] as Map?) ?? raw,
      );
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      sum += BigInt.parse('${data['quantityDelta'] ?? 0}');
    }
    return sum;
  }

  Map<String, Object?> rowData(Object? raw) {
    final map = Map<String, Object?>.from(raw as Map);
    return Map<String, Object?>.from((map['data'] as Map?) ?? map);
  }

  DateTime rowEffectiveAt(Object? raw) {
    final map = Map<String, Object?>.from(raw as Map);
    final data = rowData(raw);
    return DateTime.parse(
      '${data['effectiveAt'] ?? map['effectiveAt'] ?? data['effective_at'] ?? map['effective_at']}',
    ).toUtc();
  }

  String rowEventId(Object? raw) {
    final map = Map<String, Object?>.from(raw as Map);
    final data = rowData(raw);
    return '${map['eventId'] ?? data['eventId'] ?? map['id'] ?? data['id'] ?? ''}';
  }

  Set<String> eventIdsAsOf(Map<String, Object?> snapshot, DateTime asOf) {
    final ids = <String>{};
    for (final raw in (snapshot['events'] as List? ?? const [])) {
      if (rowEffectiveAt(raw).isAfter(asOf)) continue;
      final map = Map<String, Object?>.from(raw as Map);
      final data = rowData(raw);
      ids.add('${map['id'] ?? data['eventId'] ?? data['id'] ?? ''}');
    }
    return ids;
  }

  BigInt cashNetAsOf(Map<String, Object?> snapshot, DateTime asOf) {
    final ids = eventIdsAsOf(snapshot, asOf);
    var sum = BigInt.zero;
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = rowData(raw);
      if ('${data['assetIdentityKey'] ?? ''}' != 'currency:TOMAN') continue;
      if (!ids.contains(rowEventId(raw))) continue;
      sum += BigInt.parse('${data['quantityDelta'] ?? 0}');
    }
    return sum;
  }

  BigInt accountNetCreditAsOf(
    Map<String, Object?> snapshot,
    String accountId,
    DateTime asOf,
  ) {
    final ids = eventIdsAsOf(snapshot, asOf);
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final raw in (snapshot['journals'] as List? ?? const [])) {
      final data = rowData(raw);
      if (!ids.contains(rowEventId(raw)) &&
          !ids.contains('${data['eventId'] ?? ''}')) {
        continue;
      }
      for (final lineRaw in (data['lines'] as List? ?? const [])) {
        final line = Map<String, Object?>.from(lineRaw as Map);
        if ('${line['accountId'] ?? line['account_id'] ?? ''}' != accountId) {
          continue;
        }
        credit += BigInt.parse('${line['creditToman'] ?? 0}');
        debit += BigInt.parse('${line['debitToman'] ?? 0}');
      }
    }
    return credit - debit;
  }

  BigInt pieceNetQuantity(Map<String, Object?> snapshot, String pieceId) {
    var scaled = BigInt.zero;
    for (final raw in (snapshot['movements'] as List? ?? const [])) {
      final data = rowData(raw);
      if ('${data['assetIdentityKey'] ?? ''}' != 'mgold:piece:$pieceId') {
        continue;
      }
      final parts = '${data['quantityDelta'] ?? '0'}'.split('.');
      final whole = BigInt.parse(parts.first);
      final frac = parts.length == 1 ? '000' : parts[1].padRight(3, '0');
      final sign = whole.isNegative || '${data['quantityDelta']}'.startsWith('-')
          ? BigInt.from(-1)
          : BigInt.one;
      scaled += sign * (whole.abs() * BigInt.from(1000) + BigInt.parse(frac));
    }
    return scaled;
  }

  String eventIdForKey(Map<String, Object?> snapshot, String key) {
    for (final raw in (snapshot['events'] as List? ?? const [])) {
      final map = Map<String, Object?>.from(raw as Map);
      if ('${map['idempotencyKey'] ?? ''}' == key) {
        return '${map['id'] ?? ''}';
      }
    }
    fail('event $key missing');
  }

  Future<void> acquirePaid(
    ZarPocketBaseRepository remote,
    ZarPocketBaseClient client, {
    required String pieceId,
    required String buySnap,
    required String consideration,
    required String prefix,
    String cashboxId = 'main',
    String supplierId = 'sup-f9',
  }) async {
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: pieceId,
      snapshotId: buySnap,
      consideration: consideration,
      pricing: buyPricing(
        discount: consideration == '11000000' ? '1000000' : '0',
      ),
      cashboxId: cashboxId,
    );
    await post(
      remote,
      key: '$prefix-buy',
      type: 'tradeAgreement',
      payload: {
        'personId': supplierId,
        'side': 'buy',
        'assetIdentityKey': 'mgold:piece:$pieceId',
        'quantity': '4.000',
        'amountToman': consideration,
        'tradeId': 'BUY-$pieceId',
        'pricingSnapshotId': buySnap,
      },
    );
    var s = await snap(remote);
    final obl = obligationId(
      s,
      assetKey: 'mgold:piece:$pieceId',
      direction: 'receive',
      kind: 'executoryTrade',
      tradeId: 'BUY-$pieceId',
    );
    await post(
      remote,
      key: '$prefix-dlv-buy',
      type: 'delivery',
      payload: {
        'obligationId': obl,
        'quantity': '4.000',
        'cashboxId': cashboxId,
        'transferControl': true,
      },
    );
    s = await snap(remote);
    final ap = obligationId(
      s,
      assetKey: 'currency:TOMAN',
      direction: 'deliver',
      kind: 'recognizedPayable',
      tradeId: 'BUY-$pieceId',
    );
    await post(
      remote,
      key: '$prefix-pay',
      type: 'payablePayment',
      payload: {
        'personId': supplierId,
        'cashboxId': cashboxId,
        'amountToman': consideration,
        'obligationId': ap,
      },
    );
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedTx14ForIsolatedTests();
  });
  tearDown(() async {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    await pb?.close();
    pb = null;
  });

  test('HTTP TX14-A delivery splits 4100/4500 and collection is not revenue',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-a-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-a',
    );
    var afterBuy = await snap(remote);
    expect(cashNet(afterBuy), BigInt.from(88000000));
    expect(sidCarrying(afterBuy, 'P1'), BigInt.from(12000000));
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    await post(
      remote,
      key: 'tx14-a-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P1',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    var s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);
    final dlv = obligationId(
      s,
      assetKey: 'mgold:piece:P1',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-P1',
    );
    await post(
      remote,
      key: 'tx14-a-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
      at: day,
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    expect(cashNet(s), BigInt.from(88000000));
    expect(sidCarrying(s, 'P1'), BigInt.zero);
    expect(accountNetCredit(s, 'acct-5000'), BigInt.from(-12000000));
    expect(
      accountNetCredit(s, 'acct-4100') +
          accountNetCredit(s, 'acct-4500') +
          accountNetCredit(s, 'acct-5000'),
      BigInt.from(-1000000),
    );
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'receive',
        kind: 'recognizedReceivable',
        tradeId: 'SELL-P1',
      ),
      BigInt.from(11000000),
    );
    final afterDelivery = durableIdentity(s);
    final afterDeliverySnap = s;
    final ar = obligationId(
      s,
      assetKey: 'currency:TOMAN',
      direction: 'receive',
      kind: 'recognizedReceivable',
      tradeId: 'SELL-P1',
    );
    await post(
      remote,
      key: 'tx14-a-col',
      type: 'collection',
      payload: {
        'personId': 'cust-f9',
        'cashboxId': 'main',
        'amountToman': '11000000',
        'obligationId': ar,
      },
      at: day.add(const Duration(hours: 1)),
    );
    expect(durableIdentity(await snap(remote)) == afterDelivery, isFalse);
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(99000000));
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    expect(accountNetCredit(s, 'acct-5000'), BigInt.from(-12000000));
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'receive',
        kind: 'recognizedReceivable',
        tradeId: 'SELL-P1',
      ),
      BigInt.zero,
    );
    final cutoff = day.add(const Duration(minutes: 30));
    expect(cashNetAsOf(afterDeliverySnap, cutoff), BigInt.from(88000000));
    expect(cashNetAsOf(s, cutoff), BigInt.from(88000000));
    expect(cashNetAsOf(s, day.add(const Duration(hours: 1))), BigInt.from(99000000));
    expect(
      accountNetCreditAsOf(s, 'acct-4100', cutoff),
      BigInt.from(9500000),
    );
    expect(
      accountNetCreditAsOf(s, 'acct-4500', cutoff),
      BigInt.from(1500000),
    );
    expect(
      accountNetCreditAsOf(s, 'acct-5000', cutoff),
      BigInt.from(-12000000),
    );
    final replay = await post(
      remote,
      key: 'tx14-a-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    expect(replay['replayed'], isTrue);
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
  });

  test('HTTP TX14-B N1 N5 N6 fail closed without fallback', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-b-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P2',
      snapshotId: 'snap-P2',
      consideration: '11000000',
      pricing: buyPricing(discount: '1000000'),
    );
    await post(
      remote,
      key: 'tx14-b-buy',
      type: 'tradeAgreement',
      payload: {
        'personId': 'sup-f9',
        'side': 'buy',
        'assetIdentityKey': 'mgold:piece:P2',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'BUY-P2',
        'pricingSnapshotId': 'snap-P2',
      },
    );
    var s = await snap(remote);
    final buyObl = obligationId(
      s,
      assetKey: 'mgold:piece:P2',
      direction: 'receive',
      kind: 'executoryTrade',
    );
    await post(
      remote,
      key: 'tx14-b-dlv',
      type: 'delivery',
      payload: {
        'obligationId': buyObl,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(100000000));
    expect(sidCarrying(s, 'P2'), BigInt.from(11000000));
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'deliver',
        kind: 'recognizedPayable',
        tradeId: 'BUY-P2',
      ),
      BigInt.from(11000000),
    );
    expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);
    final apP2 = obligationId(
      s,
      assetKey: 'currency:TOMAN',
      direction: 'deliver',
      kind: 'recognizedPayable',
      tradeId: 'BUY-P2',
    );
    await post(
      remote,
      key: 'tx14-b-pay',
      type: 'payablePayment',
      payload: {
        'personId': 'sup-f9',
        'cashboxId': 'main',
        'amountToman': '11000000',
        'obligationId': apP2,
      },
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(89000000));
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'deliver',
        kind: 'recognizedPayable',
        tradeId: 'BUY-P2',
      ),
      BigInt.zero,
    );
    expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);

    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-buy-P1',
      consideration: '12000000',
      pricing: buyPricing(),
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1b',
      consideration: '12000000',
      prefix: 'tx14-n',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final before = await snap(remote);
    await expectLater(
      post(
        remote,
        key: 'tx14-n1',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '10000000',
          'tradeId': 'SELL-N1',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      ),
      throwsA(anything),
    );
    await expectLater(
      post(
        remote,
        key: 'tx14-n6',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-N6',
          'pricingSnapshotId': 'snap-sell-P1',
          'labourToman': '1000000',
          'materialToman': '10500000',
        },
      ),
      throwsA(anything),
    );
    final afterReject = await snap(remote);
    expect(durableIdentity(afterReject), durableIdentity(before));
    expect(
      (afterReject['journals'] as List).length,
      (before['journals'] as List).length,
    );

    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    final labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        '''INSERT INTO zar_accounting_accounts
           (id, workspace, data, revision, created, updated)
           VALUES (?, ?, ?, 1, ?, ?)''',
        [
          'hold4500bad1',
          pb!.workspaceId,
          jsonEncode({
            'accountId': 'acct-4500',
            'workspaceId': pb!.workspaceId,
            'code': '4500',
            'name': 'حساب ناسازگار',
            'accountType': 'revenue',
            'normalBalance': 'credit',
            'parentAccountId': 'acct-4000',
            'controlAccount': false,
            'postingAllowed': true,
            'active': true,
          }),
          '2026-12-20 12:00:00.000Z',
          '2026-12-20 12:00:00.000Z',
        ],
      );
    } finally {
      labDb.close();
    }
    final afterN5Fixture = durableIdentity(await snap(remote));
    await expectLater(
      post(
        remote,
        key: 'tx14-n5',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-N5',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      ),
      throwsA(anything),
    );
    final afterN5 = await snap(remote);
    expect(accountNetCredit(afterN5, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(afterN5, 'acct-4500'), BigInt.zero);
    expect(durableIdentity(afterN5), afterN5Fixture);
  });

  test('HTTP same-piece concurrent sale, two workspaces, corruption freeze',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-c-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-c1',
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P3',
      buySnap: 'snap-buy-P3',
      consideration: '12000000',
      prefix: 'tx14-c3',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P3',
      snapshotId: 'snap-sell-P3',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final first = post(
      remote,
      key: 'tx14-conc-a',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P1-A',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    final second = post(
      remote,
      key: 'tx14-conc-b',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P1-B',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    final outcomes = await Future.wait([
      first.then((_) => true).catchError((_) => false),
      second.then((_) => true).catchError((_) => false),
    ]);
    expect(outcomes.where((ok) => ok).length, 1);
    await post(
      remote,
      key: 'tx14-ind-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P3',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P3',
        'pricingSnapshotId': 'snap-sell-P3',
      },
    );

    final ws2 = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['sup-ws2', 'cust-ws2'],
    );
    final remote2 = remoteFor(token: ws2.token, workspaceId: ws2.workspaceId);
    final client2 = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = ws2.token;
    await post(
      remote2,
      key: 'tx14-ws2-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main-ws2', 'amountToman': '100000000'},
      workspaceId: ws2.workspaceId,
    );
    await acquirePaid(
      remote2,
      client2,
      pieceId: 'PW2',
      buySnap: 'snap-buy-PW2',
      consideration: '12000000',
      prefix: 'tx14-ws2',
      cashboxId: 'main-ws2',
      supplierId: 'sup-ws2',
    );
    await seedPiece(
      client2,
      workspaceId: ws2.workspaceId,
      pieceId: 'PW2',
      snapshotId: 'snap-sell-PW2',
      consideration: '11000000',
      pricing: sellPricing(),
      cashboxId: 'main-ws2',
    );
    await post(
      remote2,
      key: 'tx14-ws2-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-ws2',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:PW2',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-PW2',
        'pricingSnapshotId': 'snap-sell-PW2',
      },
      workspaceId: ws2.workspaceId,
    );
    var s2 = await snap(remote2);
    final dlv2 = obligationId(
      s2,
      assetKey: 'mgold:piece:PW2',
      direction: 'deliver',
      kind: 'executoryTrade',
    );
    await post(
      remote2,
      key: 'tx14-ws2-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv2,
        'quantity': '4.000',
        'cashboxId': 'main-ws2',
        'transferControl': true,
      },
      workspaceId: ws2.workspaceId,
    );
    s2 = await snap(remote2);
    expect(accountNetCredit(s2, 'acct-4500'), BigInt.from(1500000));

    var s = await snap(remote);
    final winnerTrade = outcomes[0] ? 'SELL-P1-A' : 'SELL-P1-B';
    final dlv = obligationId(
      s,
      assetKey: 'mgold:piece:P1',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: winnerTrade,
    );
    await post(
      remote,
      key: 'tx14-c-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    final valid = await snap(remote);

    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'tx14ComponentSwap',
      },
    );
    final corrupted = await snap(remote);
    expect(accountNetCredit(corrupted, 'acct-4100'), BigInt.from(10000000));
    expect(accountNetCredit(corrupted, 'acct-4500'), BigInt.from(1000000));

    final dir = await Directory.systemTemp.createTemp('e2tx14-pull-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(
      '${dir.path}${Platform.pathSeparator}acct.sqlite',
    );
    addTearDown(db.closeAsync);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: pb!.userId);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: pb!.userId,
      workspaceId: pb!.workspaceId,
    );
    final piece = ZarManufacturedPieceRecord(
      workspaceId: pb!.workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece('P1'),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: '4.000',
      fineness: '750',
      pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
        netAlloyGrams: '4.000',
        fineness: '750',
      ),
      ownership: ZarOwnershipKind.owned,
      cashboxId: 'main',
    );
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: pb!.workspaceId,
        snapshotId: 'snap-sell-P1',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        actorId: pb!.userId,
        capturedAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.applyServerAccountingSnapshot(valid, workspaceId: pb!.workspaceId);
    repo.bindManufacturedAuthSession(owner);
    repo.rehydrateFromSqlite();
    expect(accountNetCredit(valid, 'acct-4100'), BigInt.from(9500000));
    expect(
      () {
        db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        );
        repo.bindManufacturedAuthSession(owner);
        repo.rehydrateFromSqlite();
      },
      throwsFormatException,
    );
  });

  test('HTTP TX14-C and TX14-E returns keep original lineage', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-r-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-r',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    await post(
      remote,
      key: 'tx14-r-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P1',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    var s = await snap(remote);
    final dlvObl = obligationId(
      s,
      assetKey: 'mgold:piece:P1',
      direction: 'deliver',
      kind: 'executoryTrade',
    );
    await post(
      remote,
      key: 'tx14-r-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlvObl,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    final deliveryEvent = eventIdForKey(s, 'tx14-r-dlv');
    await post(
      remote,
      key: 'tx14-r-ret',
      type: 'saleReturn',
      payload: {
        'originalEventId': deliveryEvent,
        'personId': 'cust-f9',
        'quantity': '4.000',
        'cashboxId': 'main',
        'reason': 'full-return',
        'assetIdentityKey': 'mgold:piece:P1',
      },
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(88000000));
    expect(sidCarrying(s, 'P1'), BigInt.from(12000000));
    expect(pieceNetQuantity(s, 'P1'), BigInt.from(4000));
    expect(accountNetCredit(s, 'acct-4190'), BigInt.from(-11000000));
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    expect(accountNetCredit(s, 'acct-5000'), BigInt.zero);
    expect(
      accountNetCredit(s, 'acct-4100') +
          accountNetCredit(s, 'acct-4500') +
          accountNetCredit(s, 'acct-4190'),
      BigInt.zero,
    );
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'receive',
        kind: 'recognizedReceivable',
        tradeId: 'SELL-P1',
      ),
      BigInt.zero,
    );
  });

  test('HTTP TX14-E return after collection creates refund liability', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-e-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P4',
      buySnap: 'snap-buy-P4',
      consideration: '12000000',
      prefix: 'tx14-e',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P4',
      snapshotId: 'snap-sell-P4',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    await post(
      remote,
      key: 'tx14-e-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P4',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P4',
        'pricingSnapshotId': 'snap-sell-P4',
      },
    );
    var s = await snap(remote);
    final eDlv = obligationId(
      s,
      assetKey: 'mgold:piece:P4',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-P4',
    );
    await post(
      remote,
      key: 'tx14-e-dlv',
      type: 'delivery',
      payload: {
        'obligationId': eDlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    final eAr = obligationId(
      s,
      assetKey: 'currency:TOMAN',
      direction: 'receive',
      kind: 'recognizedReceivable',
      tradeId: 'SELL-P4',
    );
    await post(
      remote,
      key: 'tx14-e-col',
      type: 'collection',
      payload: {
        'personId': 'cust-f9',
        'cashboxId': 'main',
        'amountToman': '11000000',
        'obligationId': eAr,
      },
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(99000000));
    final eDeliveryEvent = eventIdForKey(s, 'tx14-e-dlv');
    await post(
      remote,
      key: 'tx14-e-ret',
      type: 'saleReturn',
      payload: {
        'originalEventId': eDeliveryEvent,
        'personId': 'cust-f9',
        'quantity': '4.000',
        'cashboxId': 'main',
        'reason': 'full-return',
        'assetIdentityKey': 'mgold:piece:P4',
      },
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(99000000));
    expect(sidCarrying(s, 'P4'), BigInt.from(12000000));
    expect(pieceNetQuantity(s, 'P4'), BigInt.from(4000));
    expect(accountNetCredit(s, 'acct-5000'), BigInt.zero);
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'deliver',
        kind: 'recognizedPayable',
      ),
      BigInt.from(11000000),
    );
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    expect(accountNetCredit(s, 'acct-4190'), BigInt.from(-11000000));
    expect(
      accountNetCredit(s, 'acct-4100') +
          accountNetCredit(s, 'acct-4500') +
          accountNetCredit(s, 'acct-4190'),
      BigInt.zero,
    );
    final afterReturn = durableIdentity(s);
    final afterReturnSnap = s;
    final refundId = obligationId(
      s,
      assetKey: 'currency:TOMAN',
      direction: 'deliver',
      kind: 'recognizedPayable',
    );
    await post(
      remote,
      key: 'tx14-e-refund',
      type: 'payablePayment',
      payload: {
        'personId': 'cust-f9',
        'cashboxId': 'main',
        'amountToman': '11000000',
        'obligationId': refundId,
      },
      at: day.add(const Duration(hours: 1)),
    );
    expect(durableIdentity(await snap(remote)) == afterReturn, isFalse);
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(88000000));
    expect(
      remainingObligation(
        s,
        assetKey: 'currency:TOMAN',
        direction: 'deliver',
        kind: 'recognizedPayable',
      ),
      BigInt.zero,
    );
    final replayRefund = await post(
      remote,
      key: 'tx14-e-refund',
      type: 'payablePayment',
      payload: {
        'personId': 'cust-f9',
        'cashboxId': 'main',
        'amountToman': '11000000',
        'obligationId': refundId,
      },
      at: day.add(const Duration(hours: 1)),
    );
    expect(replayRefund['replayed'], isTrue);
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(88000000));
    expect(cashNetAsOf(afterReturnSnap, day), BigInt.from(99000000));
    expect(cashNetAsOf(s, day), BigInt.from(99000000));
    expect(
      remainingObligation(
        afterReturnSnap,
        assetKey: 'currency:TOMAN',
        direction: 'deliver',
        kind: 'recognizedPayable',
      ),
      BigInt.from(11000000),
    );
  });

  test('HTTP TX14-R1 missing 4500 and R2 snapshot overwrite fail closed',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-r1-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-r1',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    var labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        "DELETE FROM zar_accounting_accounts WHERE workspace = ? AND json_extract(data, '\$.accountId') = 'acct-4500'",
        [pb!.workspaceId],
      );
    } finally {
      labDb.close();
    }
    final beforeMissing = await snap(remote);
    final beforeId = durableIdentity(beforeMissing);
    await expectLater(
      post(
        remote,
        key: 'tx14-r1-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-MISS',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      ),
      throwsA(anything),
    );
    final afterMissing = await snap(remote);
    expect(durableIdentity(afterMissing), beforeId);
    labDb = sqlite3.open(dbPath);
    try {
      final rows = labDb.select(
        "SELECT id FROM zar_accounting_accounts WHERE workspace = ? AND json_extract(data, '\$.code') = '4500'",
        [pb!.workspaceId],
      );
      expect(rows, isEmpty);
    } finally {
      labDb.close();
    }

    await expectLater(
      seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(labour: '1000000', discount: '500000'),
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeId);
    labDb = sqlite3.open(dbPath);
    try {
      final snapRows = labDb.select(
        'SELECT data FROM zar_manufactured_pricing_snapshots WHERE id = ?',
        ['snap-sell-P1'],
      );
      expect(snapRows, isNotEmpty);
      final data = jsonDecode('${snapRows.first['data']}');
      final map = data is Map ? data : jsonDecode('$data');
      expect('${map['labourToman']}', '1500000');
      expect('${map['discountToman']}', '1000000');
    } finally {
      labDb.close();
    }
  });

  test('HTTP TX14 N2 N3 N4 and nonpositive consideration reject atomically',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-n-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-nb',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final before = await snap(remote);
    final beforeId = durableIdentity(before);
    await expectLater(
      post(
        remote,
        key: 'tx14-n2',
        type: 'expense',
        payload: {
          'cashboxId': 'main',
          'amountToman': '800000',
          'workshopCostToman': '800000',
          'assetIdentityKey': 'mgold:piece:P1',
        },
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeId);

    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'Ptax',
      snapshotId: 'snap-buy-tax',
      consideration: '12000000',
      pricing: buyPricing(),
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'Ptax',
      buySnap: 'snap-buy-tax',
      consideration: '12000000',
      prefix: 'tx14-tax',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'Ptax',
      snapshotId: 'snap-tax',
      consideration: '11000000',
      pricing: {
        ...sellPricing(),
        'taxInclusivePreviewToman': '12100000',
        'hypotheticalTaxToman': '1100000',
      },
    );
    final beforeN3 = durableIdentity(await snap(remote));
    await expectLater(
      post(
        remote,
        key: 'tx14-n3',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:Ptax',
          'quantity': '4.000',
          'amountToman': '12100000',
          'tradeId': 'SELL-N3',
          'pricingSnapshotId': 'snap-tax',
        },
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeN3);

    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'N4a',
      snapshotId: 'snap-buy-n4a',
      consideration: '12000000',
      pricing: buyPricing(),
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'N4a',
      buySnap: 'snap-buy-n4a',
      consideration: '12000000',
      prefix: 'tx14-n4a',
    );
    final beforeN4a = durableIdentity(await snap(remote));
    await expectLater(
      seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'N4a',
        snapshotId: 'snap-n4a',
        consideration: '1000000',
        pricing: sellPricing(discount: '11000000'),
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeN4a);

    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'N4b',
      snapshotId: 'snap-buy-n4b',
      consideration: '12000000',
      pricing: buyPricing(),
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'N4b',
      buySnap: 'snap-buy-n4b',
      consideration: '12000000',
      prefix: 'tx14-n4b',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'N4b',
      snapshotId: 'snap-n4b',
      consideration: '1500000',
      pricing: sellPricing(discount: '10500000'),
    );
    await post(
      remote,
      key: 'tx14-n4b-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:N4b',
        'quantity': '4.000',
        'amountToman': '1500000',
        'tradeId': 'SELL-N4B',
        'pricingSnapshotId': 'snap-n4b',
      },
    );
    var s = await snap(remote);
    final n4bObl = obligationId(
      s,
      assetKey: 'mgold:piece:N4b',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-N4B',
    );
    await post(
      remote,
      key: 'tx14-n4b-dlv',
      type: 'delivery',
      payload: {
        'obligationId': n4bObl,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));

    final beforeN4c = durableIdentity(await snap(remote));
    await expectLater(
      seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'N4c',
        snapshotId: 'snap-n4c',
        consideration: '1499999',
        pricing: sellPricing(discount: '10500001'),
      ),
      throwsA(anything),
    );
    final afterN4c = await snap(remote);
    expect(durableIdentity(afterN4c), beforeN4c);
    expect(accountNetCredit(afterN4c, 'acct-4100'), BigInt.zero);
    expect(accountNetCredit(afterN4c, 'acct-4500'), BigInt.from(1500000));
    final beforeZero = durableIdentity(afterN4c);
    await expectLater(
      post(
        remote,
        key: 'tx14-n4d',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '0',
          'tradeId': 'SELL-N4D',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeZero);
  });

  test('HTTP TX14-R1 two workspaces stay isolated when one 4500 is missing',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-r1w-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-r1w',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    var labDb = sqlite3.open(dbPath);
    try {
      labDb.execute(
        "DELETE FROM zar_accounting_accounts WHERE workspace = ? AND json_extract(data, '\$.accountId') = 'acct-4500'",
        [pb!.workspaceId],
      );
    } finally {
      labDb.close();
    }
    final beforeMissing = durableIdentity(await snap(remote));
    await expectLater(
      post(
        remote,
        key: 'tx14-r1w-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-MISS-WS1',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      ),
      throwsA(anything),
    );
    expect(durableIdentity(await snap(remote)), beforeMissing);

    final ws2 = await pb!.createAdditionalAuthorizedWorkspace(
      cashboxId: 'main-ws2',
      personIds: const ['sup-ws2', 'cust-ws2'],
    );
    final remote2 = remoteFor(token: ws2.token, workspaceId: ws2.workspaceId);
    final client2 = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = ws2.token;
    await post(
      remote2,
      key: 'tx14-r1w2-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main-ws2', 'amountToman': '100000000'},
      workspaceId: ws2.workspaceId,
    );
    await acquirePaid(
      remote2,
      client2,
      pieceId: 'PW2',
      buySnap: 'snap-buy-PW2',
      consideration: '12000000',
      prefix: 'tx14-r1w2',
      cashboxId: 'main-ws2',
      supplierId: 'sup-ws2',
    );
    await seedPiece(
      client2,
      workspaceId: ws2.workspaceId,
      pieceId: 'PW2',
      snapshotId: 'snap-sell-PW2',
      consideration: '11000000',
      pricing: sellPricing(),
      cashboxId: 'main-ws2',
    );
    await post(
      remote2,
      key: 'tx14-r1w2-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-ws2',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:PW2',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-PW2',
        'pricingSnapshotId': 'snap-sell-PW2',
      },
      workspaceId: ws2.workspaceId,
    );
    var s2 = await snap(remote2);
    final dlv2 = obligationId(
      s2,
      assetKey: 'mgold:piece:PW2',
      direction: 'deliver',
      kind: 'executoryTrade',
    );
    await post(
      remote2,
      key: 'tx14-r1w2-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv2,
        'quantity': '4.000',
        'cashboxId': 'main-ws2',
        'transferControl': true,
      },
      workspaceId: ws2.workspaceId,
    );
    s2 = await snap(remote2);
    expect(accountNetCredit(s2, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s2, 'acct-4500'), BigInt.from(1500000));
    expect(durableIdentity(await snap(remote)), beforeMissing);
  });

  test('HTTP TX14-R3 mixed workspace keeps manufactured goods and wage',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-mix-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-mix',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    await post(
      remote,
      key: 'tx14-mix-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-P1',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    var s = await snap(remote);
    final dlv = obligationId(
      s,
      assetKey: 'mgold:piece:P1',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-P1',
    );
    await post(
      remote,
      key: 'tx14-mix-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    await post(
      remote,
      key: 'tx14-mix-gold-open',
      type: 'openingInventory',
      payload: {
        'assetIdentityKey': 'gold:750',
        'quantity': '20.000',
        'carryingCostToman': '40000000',
        'cashboxId': 'main',
      },
      at: day.add(const Duration(minutes: 2)),
    );
    await post(
      remote,
      key: 'tx14-mix-gold-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'gold:750',
        'quantity': '4.000',
        'amountToman': '4000000',
        'tradeId': 'SELL-GOLD',
      },
      at: day.add(const Duration(minutes: 3)),
    );
    s = await snap(remote);
    final goldObl = obligationId(
      s,
      assetKey: 'gold:750',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-GOLD',
    );
    await post(
      remote,
      key: 'tx14-mix-gold-dlv',
      type: 'delivery',
      payload: {
        'obligationId': goldObl,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
      at: day.add(const Duration(minutes: 4)),
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(13500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));

    final dir = await Directory.systemTemp.createTemp('e2tx14-mix-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(
      '${dir.path}${Platform.pathSeparator}acct.sqlite',
    );
    addTearDown(db.closeAsync);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: pb!.userId);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: pb!.userId,
      workspaceId: pb!.workspaceId,
    );
    final mixPiece = ZarManufacturedPieceRecord(
      workspaceId: pb!.workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece('P1'),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: '4.000',
      fineness: '750',
      pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
        netAlloyGrams: '4.000',
        fineness: '750',
      ),
      ownership: ZarOwnershipKind.owned,
      cashboxId: 'main',
    );
    db.insertAuthorizedManufacturedCatalogRow(
      record: mixPiece,
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: pb!.workspaceId,
        snapshotId: 'snap-sell-P1',
        sealedPiece: mixPiece,
        policyInput: ZarManufacturedPricingInput(
          identity: mixPiece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        actorId: pb!.userId,
        capturedAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.applyServerAccountingSnapshot(s, workspaceId: pb!.workspaceId);
    repo.bindManufacturedAuthSession(owner);
    repo.rehydrateFromSqlite();
    final dash = ZarManufacturedReports.dashboard(store: repo.memoryStore);
    expect(dash.recognizedGoodsRevenueToman, BigInt.from(9500000));
    expect(dash.recognizedWageRevenueToman, BigInt.from(1500000));

    final goldDelivery = eventIdForKey(s, 'tx14-mix-gold-dlv');
    await post(
      remote,
      key: 'tx14-mix-gold-ret',
      type: 'saleReturn',
      payload: {
        'originalEventId': goldDelivery,
        'personId': 'cust-f9',
        'quantity': '4.000',
        'cashboxId': 'main',
        'reason': 'gold-return',
        'assetIdentityKey': 'gold:750',
      },
      at: day.add(const Duration(minutes: 5)),
    );
    s = await snap(remote);
    db.applyServerAccountingSnapshot(s, workspaceId: pb!.workspaceId);
    repo.bindManufacturedAuthSession(owner);
    repo.rehydrateFromSqlite();
    final afterGoldReturn =
        ZarManufacturedReports.dashboard(store: repo.memoryStore);
    expect(afterGoldReturn.recognizedGoodsRevenueToman, BigInt.from(9500000));
    expect(afterGoldReturn.recognizedWageRevenueToman, BigInt.from(1500000));
  });

  test('HTTP TX14-R1a duplicate logical acct-4500 rejects both orderings',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    Future<void> witness({required bool occupiedFirst}) async {
      await startLab();
      final remote = remoteFor();
      final client =
          ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
            ..authToken = pb!.token;
      await post(
        remote,
        key: 'tx14-r1a-cash-${occupiedFirst ? 'a' : 'b'}',
        type: 'contribution',
        payload: {'cashboxId': 'main', 'amountToman': '100000000'},
      );
      await acquirePaid(
        remote,
        client,
        pieceId: 'P1',
        buySnap: 'snap-buy-P1',
        consideration: '12000000',
        prefix: 'tx14-r1a-${occupiedFirst ? 'a' : 'b'}',
      );
      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      final dbPath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
      final labDb = sqlite3.open(dbPath);
      late final List<Map<String, Object?>> beforeAccounts;
      try {
        labDb.execute(
          "DELETE FROM zar_accounting_accounts WHERE workspace = ? AND json_extract(data, '\$.accountId') = 'acct-4500'",
          [pb!.workspaceId],
        );
        final occupied = {
          'accountId': 'acct-4500',
          'workspaceId': pb!.workspaceId,
          'code': '4699',
          'name': 'حساب اشغال‌شده',
          'accountType': 'revenue',
          'normalBalance': 'credit',
          'parentAccountId': 'acct-4000',
          'controlAccount': false,
          'postingAllowed': true,
          'active': true,
        };
        final dormant = {
          'accountId': 'acct-4500',
          'workspaceId': pb!.workspaceId,
          'code': '4500',
          'name': 'درآمد اجرت',
          'accountType': 'revenue',
          'normalBalance': 'credit',
          'parentAccountId': 'acct-4000',
          'systemRole': 'revenue_wage',
          'controlAccount': false,
          'postingAllowed': true,
          'active': true,
        };
        final firstId = occupiedFirst ? 'r1a-occ-1' : 'r1a-ok-1';
        final secondId = occupiedFirst ? 'r1a-ok-2' : 'r1a-occ-2';
        final first = occupiedFirst ? occupied : dormant;
        final second = occupiedFirst ? dormant : occupied;
        labDb.execute(
          '''INSERT INTO zar_accounting_accounts
             (id, workspace, data, revision, created, updated)
             VALUES (?, ?, ?, 1, ?, ?)''',
          [
            firstId,
            pb!.workspaceId,
            jsonEncode(first),
            '2026-12-20 12:00:00.000Z',
            '2026-12-20 12:00:00.000Z',
          ],
        );
        labDb.execute(
          '''INSERT INTO zar_accounting_accounts
             (id, workspace, data, revision, created, updated)
             VALUES (?, ?, ?, 1, ?, ?)''',
          [
            secondId,
            pb!.workspaceId,
            jsonEncode(second),
            '2026-12-20 12:00:01.000Z',
            '2026-12-20 12:00:01.000Z',
          ],
        );
        beforeAccounts = [
          for (final row in labDb.select(
            'SELECT id, data, revision FROM zar_accounting_accounts WHERE workspace = ? ORDER BY id',
            [pb!.workspaceId],
          ))
            {
              'id': row['id'],
              'data': row['data'],
              'revision': row['revision'],
            },
        ];
      } finally {
        labDb.close();
      }
      final before = await snap(remote);
      final beforeId = durableIdentity(before);
      await expectLater(
        post(
          remote,
          key: 'tx14-r1a-agr-${occupiedFirst ? 'a' : 'b'}',
          type: 'tradeAgreement',
          payload: {
            'personId': 'cust-f9',
            'side': 'sell',
            'assetIdentityKey': 'mgold:piece:P1',
            'quantity': '4.000',
            'amountToman': '11000000',
            'tradeId': 'SELL-R1A',
            'pricingSnapshotId': 'snap-sell-P1',
          },
        ),
        throwsA(anything),
      );
      final after = await snap(remote);
      expect(durableIdentity(after), beforeId);
      final afterDb = sqlite3.open(dbPath);
      try {
        final afterAccounts = [
          for (final row in afterDb.select(
            'SELECT id, data, revision FROM zar_accounting_accounts WHERE workspace = ? ORDER BY id',
            [pb!.workspaceId],
          ))
            {
              'id': row['id'],
              'data': row['data'],
              'revision': row['revision'],
            },
        ];
        expect(jsonEncode(afterAccounts), jsonEncode(beforeAccounts));
      } finally {
        afterDb.close();
      }
    }

    await witness(occupiedFirst: true);
    await witness(occupiedFirst: false);
  });

  test('HTTP TX14-R2a/b/c residual lineage, snapshot and seed witnesses',
      () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    await startLab();
    final remote = remoteFor();
    final client = ZarPocketBaseClient(baseUrl: pb!.baseUrl, requireHttps: false)
      ..authToken = pb!.token;
    await post(
      remote,
      key: 'tx14-res-cash',
      type: 'contribution',
      payload: {'cashboxId': 'main', 'amountToman': '100000000'},
    );
    await acquirePaid(
      remote,
      client,
      pieceId: 'P1',
      buySnap: 'snap-buy-P1',
      consideration: '12000000',
      prefix: 'tx14-res',
    );
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    final dbPath =
        '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
    String catalogSnapIdentity() {
      final labDb = sqlite3.open(dbPath);
      try {
        final catalog = labDb.select(
          'SELECT id, data, revision FROM zar_manufactured_catalog WHERE workspace = ? ORDER BY id',
          [pb!.workspaceId],
        );
        final snaps = labDb.select(
          'SELECT id, data, revision FROM zar_manufactured_pricing_snapshots WHERE workspace = ? ORDER BY id',
          [pb!.workspaceId],
        );
        return jsonEncode({
          'catalog': [
            for (final row in catalog)
              {
                'id': row['id'],
                'data': row['data'],
                'revision': row['revision'],
              },
          ],
          'snapshots': [
            for (final row in snaps)
              {
                'id': row['id'],
                'data': row['data'],
                'revision': row['revision'],
              },
          ],
        });
      } finally {
        labDb.close();
      }
    }

    final seeded = catalogSnapIdentity();
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1',
      consideration: '11000000',
      pricing: sellPricing(),
    );
    expect(catalogSnapIdentity(), seeded);
    await expectLater(
      seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(labour: '1000000', discount: '0'),
      ),
      throwsA(anything),
    );
    expect(catalogSnapIdentity(), seeded);
    await expectLater(
      client.requestJson(
        'POST',
        '/api/zar/accounting/test/manufactured-seed',
        body: {
          'workspaceId': remote.workspaceId,
          'identityKey': 'mgold:piece:PMISS',
          'pieceCount': 1,
          'grossGrams': '5.000',
          'nonMetalGrams': '1.000',
          'netAlloyGrams': '4.000',
          'fineness': '750',
          'pureMetalGrams': '3.000',
          'ownership': 'owned',
          'cashboxId': 'main',
          'snapshotId': 'snap-sell-PMISS',
          'sealedAttributeFingerprint':
              'mgold:piece:PMISS|4.000|750|3.000|5.000|1.000|1|main|owned|',
          'policyVersion': 'pp-tx14',
          'contractualConsiderationToman': '11000000',
        },
      ),
      throwsA(anything),
    );
    expect(catalogSnapIdentity(), seeded);
    await seedPiece(
      client,
      workspaceId: remote.workspaceId,
      pieceId: 'P1',
      snapshotId: 'snap-sell-P1-b',
      consideration: '11000000',
      pricing: sellPricing(labour: '1000000', discount: '500000'),
    );
    final afterDistinct = catalogSnapIdentity();
    expect(afterDistinct.contains('snap-sell-P1'), isTrue);
    final labDb = sqlite3.open(dbPath);
    try {
      final original = labDb.select(
        'SELECT data FROM zar_manufactured_pricing_snapshots WHERE id = ?',
        ['snap-sell-P1'],
      );
      final data = jsonDecode('${original.first['data']}');
      final map = data is Map ? data : jsonDecode('$data');
      expect('${map['labourToman']}', '1500000');
      expect('${map['discountToman']}', '1000000');
    } finally {
      labDb.close();
    }

    File(
      '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx14_wage_discount_dev.disabled',
    ).writeAsStringSync('1');
    await expectLater(
      seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(labour: '1000000', discount: '0'),
      ),
      throwsA(anything),
    );
    File(
      '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx14_wage_discount_dev.disabled',
    ).deleteSync();
    final reenabled = sqlite3.open(dbPath);
    try {
      final original = reenabled.select(
        'SELECT data FROM zar_manufactured_pricing_snapshots WHERE id = ?',
        ['snap-sell-P1'],
      );
      final data = jsonDecode('${original.first['data']}');
      final map = data is Map ? data : jsonDecode('$data');
      expect('${map['labourToman']}', '1500000');
      expect('${map['goodsNetToman'] ?? map['preTaxCommercialToman']}', isNotEmpty);
    } finally {
      reenabled.close();
    }

    await post(
      remote,
      key: 'tx14-res-sell',
      type: 'tradeAgreement',
      payload: {
        'personId': 'cust-f9',
        'side': 'sell',
        'assetIdentityKey': 'mgold:piece:P1',
        'quantity': '4.000',
        'amountToman': '11000000',
        'tradeId': 'SELL-RES',
        'pricingSnapshotId': 'snap-sell-P1',
      },
    );
    var s = await snap(remote);
    final dlv = obligationId(
      s,
      assetKey: 'mgold:piece:P1',
      direction: 'deliver',
      kind: 'executoryTrade',
      tradeId: 'SELL-RES',
    );
    await post(
      remote,
      key: 'tx14-res-dlv',
      type: 'delivery',
      payload: {
        'obligationId': dlv,
        'quantity': '4.000',
        'cashboxId': 'main',
        'transferControl': true,
      },
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    final delivery = (s['events'] as List).cast<Map>().firstWhere((row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      return '${data['economicType']}' == 'delivery' &&
          '${((data['payload'] as Map?) ?? const {})['obligationId']}' == dlv;
    });
    final deliveryData = Map<String, Object?>.from(
      (delivery['data'] as Map?) ?? delivery,
    );
    final booking = Map<String, Object?>.from(
      ((deliveryData['payload'] as Map?) ?? const {})['tx14Booking'] as Map,
    );
    expect('${booking['goodsNetToman']}', '9500000');
    expect('${booking['labourToman']}', '1500000');
    expect('${booking['agreedConsiderationToman']}', '11000000');

    await client.requestJson(
      'POST',
      '/api/zar/accounting/test/inject-corruption',
      body: {
        'workspaceId': pb!.workspaceId,
        'kind': 'tx14WageDowngradeStripMemo',
      },
    );
    final corrupted = await snap(remote);
    expect(accountNetCredit(corrupted, 'acct-4100'), BigInt.from(11000000));
    expect(accountNetCredit(corrupted, 'acct-4500'), BigInt.zero);

    final dir = await Directory.systemTemp.createTemp('e2tx14-r2a-pull-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final db = await ZarAccountingSqlite.openUnifiedFile(
      '${dir.path}${Platform.pathSeparator}acct.sqlite',
    );
    addTearDown(db.closeAsync);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: pb!.userId);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: pb!.userId,
      workspaceId: pb!.workspaceId,
    );
    final piece = ZarManufacturedPieceRecord(
      workspaceId: pb!.workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece('P1'),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: '4.000',
      fineness: '750',
      pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
        netAlloyGrams: '4.000',
        fineness: '750',
      ),
      ownership: ZarOwnershipKind.owned,
      cashboxId: 'main',
    );
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: pb!.workspaceId,
        snapshotId: 'snap-sell-P1',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        actorId: pb!.userId,
        capturedAt: day,
      ),
      actorId: pb!.userId,
      trustedPermissions: owner,
      boundWorkspaceId: pb!.workspaceId,
    );
    expect(
      () {
        db.applyServerAccountingSnapshot(
          corrupted,
          workspaceId: pb!.workspaceId,
        );
        repo.bindManufacturedAuthSession(owner);
        repo.rehydrateFromSqlite();
      },
      throwsFormatException,
    );
  });

  test(
    'HTTP TX14-R2b-final gate-off snapshot binds on TX14 use and stays immutable',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await pb?.close();
      pb = await ZarE2c5DisposablePocketBase.start(
        manufacturedDev: true,
        tx14Dev: true,
      );
      final remote = remoteFor();
      final client = ZarPocketBaseClient(
        baseUrl: pb!.baseUrl,
        requireHttps: false,
      )..authToken = pb!.token;
      final dataDir =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data';
      final disablePath =
          '$dataDir${Platform.pathSeparator}zar_tx14_wage_discount_dev.disabled';
      File(disablePath).writeAsStringSync('1');
      final dbPath = '$dataDir${Platform.pathSeparator}data.db';
      String catalogSnapIdentity() {
        final labDb = sqlite3.open(dbPath);
        try {
          final catalog = labDb.select(
            'SELECT id, data, revision FROM zar_manufactured_catalog WHERE workspace = ? ORDER BY id',
            [pb!.workspaceId],
          );
          final snaps = labDb.select(
            'SELECT id, data, revision FROM zar_manufactured_pricing_snapshots WHERE workspace = ? ORDER BY id',
            [pb!.workspaceId],
          );
          return jsonEncode({
            'catalog': [
              for (final row in catalog)
                {
                  'id': row['id'],
                  'data': row['data'],
                  'revision': row['revision'],
                },
            ],
            'snapshots': [
              for (final row in snaps)
                {
                  'id': row['id'],
                  'data': row['data'],
                  'revision': row['revision'],
                },
            ],
          });
        } finally {
          labDb.close();
        }
      }

      Map snapshotMap(String snapshotId) {
        final labDb = sqlite3.open(dbPath);
        try {
          final rows = labDb.select(
            'SELECT data, revision FROM zar_manufactured_pricing_snapshots WHERE id = ?',
            [snapshotId],
          );
          final data = jsonDecode('${rows.first['data']}');
          final map = data is Map ? data : jsonDecode('$data');
          return {'data': map, 'revision': rows.first['revision']};
        } finally {
          labDb.close();
        }
      }

      await post(
        remote,
        key: 'tx14-r2bf-cash',
        type: 'contribution',
        payload: {'cashboxId': 'main', 'amountToman': '100000000'},
      );
      await acquirePaid(
        remote,
        client,
        pieceId: 'P1',
        buySnap: 'snap-buy-P1',
        consideration: '12000000',
        prefix: 'tx14-r2bf',
      );
      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      final seeded = snapshotMap('snap-sell-P1');
      expect('${(seeded['data'] as Map)['labourToman']}', '1500000');
      expect('${(seeded['data'] as Map)['discountToman']}', '1000000');
      expect(
        (seeded['data'] as Map)['tx14Bound'] == true ||
            '${(seeded['data'] as Map)['tx14Bound']}' == 'true',
        isFalse,
      );

      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'PB4',
        snapshotId: 'snap-sell-PB4',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      await acquirePaid(
        remote,
        client,
        pieceId: 'PB4',
        buySnap: 'snap-buy-PB4',
        consideration: '12000000',
        prefix: 'tx14-r2bf-b4',
      );
      await post(
        remote,
        key: 'tx14-r2bf-b4-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:PB4',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-PB4',
          'pricingSnapshotId': 'snap-sell-PB4',
        },
      );
      var s = await snap(remote);
      final b4Dlv = obligationId(
        s,
        assetKey: 'mgold:piece:PB4',
        direction: 'deliver',
        kind: 'executoryTrade',
        tradeId: 'SELL-PB4',
      );
      await post(
        remote,
        key: 'tx14-r2bf-b4-dlv',
        type: 'delivery',
        payload: {
          'obligationId': b4Dlv,
          'quantity': '4.000',
          'cashboxId': 'main',
          'transferControl': true,
        },
      );
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(11000000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);
      final b4Snap = snapshotMap('snap-sell-PB4');
      expect(
        (b4Snap['data'] as Map)['tx14Bound'] == true ||
            '${(b4Snap['data'] as Map)['tx14Bound']}' == 'true',
        isFalse,
      );

      File(disablePath).deleteSync();
      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      final replayed = snapshotMap('snap-sell-P1');
      expect(
        (replayed['data'] as Map)['tx14Bound'] == true ||
            '${(replayed['data'] as Map)['tx14Bound']}' == 'true',
        isTrue,
      );
      expect('${(replayed['data'] as Map)['labourToman']}', '1500000');
      expect('${(replayed['data'] as Map)['discountToman']}', '1000000');

      await post(
        remote,
        key: 'tx14-r2bf-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-P1',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      );
      s = await snap(remote);
      final dlv = obligationId(
        s,
        assetKey: 'mgold:piece:P1',
        direction: 'deliver',
        kind: 'executoryTrade',
        tradeId: 'SELL-P1',
      );
      await post(
        remote,
        key: 'tx14-r2bf-dlv',
        type: 'delivery',
        payload: {
          'obligationId': dlv,
          'quantity': '4.000',
          'cashboxId': 'main',
          'transferControl': true,
        },
      );
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(20500000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));

      File(disablePath).writeAsStringSync('1');
      final beforeConflict = catalogSnapIdentity();
      final beforeDurable = durableIdentity(s);
      await expectLater(
        seedPiece(
          client,
          workspaceId: remote.workspaceId,
          pieceId: 'P1',
          snapshotId: 'snap-sell-P1',
          consideration: '11000000',
          pricing: sellPricing(labour: '1000000', discount: '500000'),
        ),
        throwsA(anything),
      );
      expect(catalogSnapIdentity(), beforeConflict);
      expect(durableIdentity(await snap(remote)), beforeDurable);
      final afterReject = snapshotMap('snap-sell-P1');
      expect('${(afterReject['data'] as Map)['labourToman']}', '1500000');
      expect('${(afterReject['data'] as Map)['discountToman']}', '1000000');
      expect(afterReject['revision'], replayed['revision']);

      File(disablePath).deleteSync();
      final restored = snapshotMap('snap-sell-P1');
      expect('${(restored['data'] as Map)['labourToman']}', '1500000');
      expect('${(restored['data'] as Map)['discountToman']}', '1000000');
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(20500000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));

      final deliveryEvent = eventIdForKey(s, 'tx14-r2bf-dlv');
      await post(
        remote,
        key: 'tx14-r2bf-ret',
        type: 'saleReturn',
        payload: {
          'originalEventId': deliveryEvent,
          'personId': 'cust-f9',
          'quantity': '4.000',
          'cashboxId': 'main',
          'reason': 'full-return',
          'assetIdentityKey': 'mgold:piece:P1',
        },
      );
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(20500000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
      expect(accountNetCredit(s, 'acct-4190'), BigInt.from(-11000000));
      expect(sidCarrying(s, 'P1'), BigInt.from(12000000));
      expect(pieceNetQuantity(s, 'P1'), BigInt.from(4000));
      expect(
        BigInt.from(9500000) +
            BigInt.from(1500000) +
            accountNetCredit(s, 'acct-4190'),
        BigInt.zero,
      );
      final b4After = snapshotMap('snap-sell-PB4');
      expect(
        (b4After['data'] as Map)['tx14Bound'] == true ||
            '${(b4After['data'] as Map)['tx14Bound']}' == 'true',
        isFalse,
      );
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(20500000));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP TX14-R2a-final-c marked delivery after disable fails closed then re-enables',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      final remote = remoteFor();
      final client = ZarPocketBaseClient(
        baseUrl: pb!.baseUrl,
        requireHttps: false,
      )..authToken = pb!.token;
      final disablePath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx14_wage_discount_dev.disabled';
      await post(
        remote,
        key: 'tx14-r2afc-a-cash',
        type: 'contribution',
        payload: {'cashboxId': 'main', 'amountToman': '100000000'},
      );
      await acquirePaid(
        remote,
        client,
        pieceId: 'P1',
        buySnap: 'snap-buy-P1',
        consideration: '12000000',
        prefix: 'tx14-r2afc-a',
      );
      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'P1',
        snapshotId: 'snap-sell-P1',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      await post(
        remote,
        key: 'tx14-r2afc-a-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:P1',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-P1',
          'pricingSnapshotId': 'snap-sell-P1',
        },
      );
      var s = await snap(remote);
      final marked = [
        for (final raw in (s['obligations'] as List? ?? const []))
          Map<String, Object?>.from(((raw as Map)['data'] as Map?) ?? raw),
      ].firstWhere(
        (data) =>
            '${data['linkedTradeId']}' == 'SELL-P1' &&
            '${data['direction']}' == 'deliver' &&
            '${data['assetIdentityKey']}' == 'mgold:piece:P1',
      );
      expect('${marked['tx14Version']}', 'tx14-dev-v1');
      File(disablePath).writeAsStringSync('1');
      final before = durableIdentity(s);
      final dlv = obligationId(
        s,
        assetKey: 'mgold:piece:P1',
        direction: 'deliver',
        kind: 'executoryTrade',
        tradeId: 'SELL-P1',
      );
      await expectLater(
        post(
          remote,
          key: 'tx14-r2afc-a-dlv',
          type: 'delivery',
          payload: {
            'obligationId': dlv,
            'quantity': '4.000',
            'cashboxId': 'main',
            'transferControl': true,
          },
        ),
        throwsA(anything),
      );
      s = await snap(remote);
      expect(durableIdentity(s), before);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
      expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);
      expect(sidCarrying(s, 'P1'), BigInt.from(12000000));

      File(disablePath).deleteSync();
      await post(
        remote,
        key: 'tx14-r2afc-a-dlv',
        type: 'delivery',
        payload: {
          'obligationId': dlv,
          'quantity': '4.000',
          'cashboxId': 'main',
          'transferControl': true,
        },
      );
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
      expect(sidCarrying(s, 'P1'), BigInt.zero);
      final afterDelivery = durableIdentity(s);
      await post(
        remote,
        key: 'tx14-r2afc-a-dlv',
        type: 'delivery',
        payload: {
          'obligationId': dlv,
          'quantity': '4.000',
          'cashboxId': 'main',
          'transferControl': true,
        },
      );
      expect(durableIdentity(await snap(remote)), afterDelivery);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'HTTP TX14-R2a-final-c unmarked B4 agreement then enable fails closed',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      await startLab();
      final remote = remoteFor();
      final client = ZarPocketBaseClient(
        baseUrl: pb!.baseUrl,
        requireHttps: false,
      )..authToken = pb!.token;
      final disablePath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx14_wage_discount_dev.disabled';
      File(disablePath).writeAsStringSync('1');
      await post(
        remote,
        key: 'tx14-r2afc-b-cash',
        type: 'contribution',
        payload: {'cashboxId': 'main', 'amountToman': '100000000'},
      );
      await acquirePaid(
        remote,
        client,
        pieceId: 'PB4C',
        buySnap: 'snap-buy-PB4C',
        consideration: '12000000',
        prefix: 'tx14-r2afc-b',
      );
      await seedPiece(
        client,
        workspaceId: remote.workspaceId,
        pieceId: 'PB4C',
        snapshotId: 'snap-sell-PB4C',
        consideration: '11000000',
        pricing: sellPricing(),
      );
      await post(
        remote,
        key: 'tx14-r2afc-b-sell',
        type: 'tradeAgreement',
        payload: {
          'personId': 'cust-f9',
          'side': 'sell',
          'assetIdentityKey': 'mgold:piece:PB4C',
          'quantity': '4.000',
          'amountToman': '11000000',
          'tradeId': 'SELL-PB4C',
          'pricingSnapshotId': 'snap-sell-PB4C',
        },
      );
      var s = await snap(remote);
      final unmarked = [
        for (final raw in (s['obligations'] as List? ?? const []))
          Map<String, Object?>.from(((raw as Map)['data'] as Map?) ?? raw),
      ].firstWhere(
        (data) =>
            '${data['linkedTradeId']}' == 'SELL-PB4C' &&
            '${data['direction']}' == 'deliver' &&
            '${data['assetIdentityKey']}' == 'mgold:piece:PB4C',
      );
      expect('${unmarked['tx14Version'] ?? ''}'.trim(), isEmpty);
      File(disablePath).deleteSync();
      final before = durableIdentity(s);
      final dlv = obligationId(
        s,
        assetKey: 'mgold:piece:PB4C',
        direction: 'deliver',
        kind: 'executoryTrade',
        tradeId: 'SELL-PB4C',
      );
      await expectLater(
        post(
          remote,
          key: 'tx14-r2afc-b-dlv',
          type: 'delivery',
          payload: {
            'obligationId': dlv,
            'quantity': '4.000',
            'cashboxId': 'main',
            'transferControl': true,
          },
        ),
        throwsA(anything),
      );
      s = await snap(remote);
      expect(durableIdentity(s), before);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.zero);
      expect(sidCarrying(s, 'PB4C'), BigInt.from(12000000));

      File(disablePath).writeAsStringSync('1');
      await post(
        remote,
        key: 'tx14-r2afc-b-dlv',
        type: 'delivery',
        payload: {
          'obligationId': dlv,
          'quantity': '4.000',
          'cashboxId': 'main',
          'transferControl': true,
        },
      );
      s = await snap(remote);
      expect(accountNetCredit(s, 'acct-4100'), BigInt.from(11000000));
      expect(accountNetCredit(s, 'acct-4500'), BigInt.zero);
      expect(sidCarrying(s, 'PB4C'), BigInt.zero);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

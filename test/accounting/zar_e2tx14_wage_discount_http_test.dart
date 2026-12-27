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
    );
    s = await snap(remote);
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
    expect(cashNet(s), BigInt.from(88000000));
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
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(99000000));
    expect(accountNetCredit(s, 'acct-4100'), BigInt.from(9500000));
    expect(accountNetCredit(s, 'acct-4500'), BigInt.from(1500000));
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
    expect(accountNetCredit(s, 'acct-4190'), BigInt.from(-11000000));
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
    );
    s = await snap(remote);
    expect(cashNet(s), BigInt.from(88000000));
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-TX-16 recovery: drain, lost ACK, reopen, concurrent AR, corruption pull.
void main() {
  const cash = 'main';
  const person = 'C1';
  final openAt = DateTime.utc(2026, 12, 29, 8);
  final tRecv = DateTime.utc(2026, 12, 29, 10);
  final tLater = DateTime.utc(2026, 12, 29, 11);
  const rateAt = '2026-12-29T09:00:00.000Z';
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-TX-16 recovery lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-TX-16 recovery not executed');
  }

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFxArConversionForIsolatedTests();
    ZarAccountingFeatureFlags.enableBankPosCheckForIsolatedTests();
  });
  tearDown(() async {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    await pb?.close();
    pb = null;
  });

  ZarWorkspaceCapabilities fxCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [ZarAssetIdentity.currency('USD')],
      defaultTradingAssetKey: 'currency:USD',
      displayOrderKeys: const ['currency:USD'],
    ),
  );

  String financialIdentity(ZarAccountingSqlite db, String workspaceId) {
    final backup = db.exportBackup(workspaceId);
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
      if (value is String && value.startsWith('{')) {
        try {
          return canonicalize(jsonDecode(value));
        } on FormatException {
          return value;
        }
      }
      return value;
    }

    return jsonEncode(
      canonicalize({
        'events': backup['events'],
        'journals': backup['journals'],
        'lines': backup['lines'],
        'movements': backup['movements'],
        'obligations': backup['obligations'],
        'fulfilments': backup['fulfilments'],
        'costBasis': backup['costBasis'],
        'accounts': backup['accounts'],
      }),
    );
  }

  Map<String, Object?> payloadForIdempotency(
    ZarPersistentAccountingRepository repo,
    String idempotencyKey,
  ) {
    final event = repo.memoryStore.events.values.singleWhere(
      (e) => e.idempotencyKey == idempotencyKey,
    );
    return repo.memoryStore.eventCommandPayloads[event.eventId] ?? const {};
  }

  Future<
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarFinancialCommands cmds,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
  >
  boot(String label) async {
    await pb?.close();
    pb = await ZarE2c5DisposablePocketBase.start(tx16Dev: true);
    final lab = pb!;
    final client = ZarPocketBaseClient(
      baseUrl: lab.baseUrl,
      requireHttps: false,
    )..authToken = lab.token;
    await client.requestJson(
      'POST',
      '/api/zar/write/upsert',
      body: {
        'collection': 'zar_people',
        'id': person,
        'workspaceId': lab.workspaceId,
        'expectedRevision': 0,
        'idempotencyKey': 'tx16-rec-c1-$label-${lab.workspaceId}',
        'data': {
          'id': person,
          'displayName': person,
          'archived': false,
          'createdAt': openAt.toIso8601String(),
          'updatedAt': openAt.toIso8601String(),
          'createdBy': lab.userId,
        },
      },
    );
    final dir = await Directory.systemTemp.createTemp('e2tx16-rec-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    addTearDown(db.closeAsync);
    db.saveIndustryConfig(lab.workspaceId, fxCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: lab.userId);
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: lab.userId,
      workspaceId: lab.workspaceId,
    );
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
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: lab.userId,
      effectiveAt: openAt,
      idempotencyKey: 'tx16-rec-cash-$label',
    );
    writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      carryingCostToman: BigInt.from(40000000),
      cashboxId: cash,
      actorId: lab.userId,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx16-rec-usd-$label',
    );
    writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: lab.userId,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'tx16-rec-ar-$label',
    );
    return (
      path: path,
      db: db,
      repo: repo,
      writer: writer,
      cmds: cmds,
      remote: ZarPocketBaseRepository(
        client: client,
        workspaceId: lab.workspaceId,
        businessId: lab.workspaceId,
      ),
      client: client,
      owner: owner,
    );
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

  Future<void> drain(
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarFinancialCommands cmds,
      ZarPocketBaseRepository remote,
      ZarPocketBaseClient client,
      ZarUserPermissionSnapshot owner,
    })
    h,
  ) async {
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await cloud.drainOutbox();
    await cloud.loadCompleteSnapshot();
    h.repo.rehydrateFromSqlite();
  }

  String arId(ZarPersistentAccountingRepository repo) => repo
      .memoryStore
      .obligations
      .values
      .singleWhere(
        (o) =>
            o.personId == person &&
            o.isRecognizedReceivable &&
            o.assetIdentity.key == 'currency:TOMAN',
      )
      .obligationId;

  Map<String, Object?> receiptPayload(
    String obligationId, {
    String cashPart = '0',
  }) => {
    'personId': person,
    'obligationId': obligationId,
    'cashboxId': cash,
    'assetIdentityKey': 'currency:USD',
    'quantity': '200',
    'agreedRateToman': '300000',
    'agreedRateAt': rateAt,
    'equivalentToman': '60000000',
    'tomanCashAmount': cashPart,
    'confirmed': true,
  };

  test(
    'exact FX and mixed replay after drain have zero additional effect',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('replay');
      await drain(h);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-fx',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final afterFx = financialIdentity(h.db, pb!.workspaceId);
      final replay = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-fx',
      );
      expect(replay.allowed, isTrue);
      expect(replay.value!.replayed, isTrue);
      await drain(h);
      expect(financialIdentity(h.db, pb!.workspaceId), afterFx);
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '600',
      );

      final mixedBoot = await boot('replay-mixed');
      await drain(mixedBoot);
      final mixed = mixedBoot.cmds.postTx16(
        permissions: mixedBoot.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(mixedBoot.repo), cashPart: '40000000'),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-mixed-replay',
      );
      expect(mixed.allowed, isTrue, reason: mixed.denialFa);
      await drain(mixedBoot);
      final afterMixed = financialIdentity(mixedBoot.db, pb!.workspaceId);
      final mixedReplay = mixedBoot.cmds.postTx16(
        permissions: mixedBoot.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(mixedBoot.repo), cashPart: '40000000'),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-mixed-replay',
      );
      expect(mixedReplay.allowed, isTrue);
      expect(mixedReplay.value!.replayed, isTrue);
      await drain(mixedBoot);
      expect(financialIdentity(mixedBoot.db, pb!.workspaceId), afterMixed);
      expect(mixedBoot.repo.memoryStore.personReceivableToman(person), BigInt.zero);
      expect(
        mixedBoot.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '90000000',
      );
      expect(
        mixedBoot.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '600',
      );
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'lost acknowledgement recovers one mixed receipt without duplicate cash or FX',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      await drain(h);
      final mixed = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo), cashPart: '40000000'),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-mixed',
      );
      expect(mixed.allowed, isTrue, reason: mixed.denialFa);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterAccountingPostRemaining = 1;
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.personReceivableToman(person),
        BigInt.zero,
      );
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
      addTearDown(db2.closeAsync);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo2.rehydrateFromSqlite();
      final cloud2 = cloudFor(db: db2, repo: repo2, remote: h.remote);
      await cloud2.drainOutbox();
      await cloud2.loadCompleteSnapshot();
      repo2.rehydrateFromSqlite();
      expect(repo2.memoryStore.personReceivableToman(person), BigInt.zero);
      expect(
        repo2.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '600',
      );
      expect(
        repo2.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '90000000',
      );
      expect(await ZarSyncOutbox(db2.local!).pendingCount(), 0);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'H2 crash checkpoints reopen the same database without half-applied conversion',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final started = await boot('h2');
      await drain(started);
      var path = started.path;
      var db = started.db;
      var repo = started.repo;
      var writer = started.writer;
      for (final checkpoint in [
        'after_lot_before_accounting',
        'after_accounting_before_lot',
        'before_ops',
        'after_ops',
        'before_commit',
      ]) {
        expect(
          () => writer.runAtomic(
            (postOne) {
              postOne(
                ZarPostAccountingCommand(
                  workspaceId: pb!.workspaceId,
                  idempotencyKey: 'tx16-h2-$checkpoint',
                  actorId: pb!.userId,
                  economicType: ZarSettlementEconomicType.fxArConversionReceipt,
                  effectiveAt: tRecv,
                  payload: receiptPayload(arId(repo)),
                ),
              );
            },
            opsWriter: () {},
            debugFailAt: checkpoint,
          ),
          throwsA(anything),
        );
        db.close();
        db = await ZarAccountingSqlite.openUnifiedFile(path);
        repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo.rehydrateFromSqlite();
        writer = ZarCanonicalLiveWriter(repo);
        expect(
          repo.memoryStore.personReceivableToman(person),
          BigInt.from(100000000),
        );
        expect(
          repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: ZarAssetIdentity.currency('USD'),
          ),
          '400',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'concurrent collection makes stale conversion receipt reject atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('conc');
      await drain(h);
      expect(h.repo.memoryStore.personReceivableToman(person), BigInt.from(100000000));
      await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx16-conc-col',
        'economicType': 'collection',
        'effectiveAt': tRecv.toIso8601String(),
        'payload': {
          'personId': person,
          'cashboxId': cash,
          'amountToman': '50000000',
          'obligationId': arId(h.repo),
        },
      });
      final before = await h.remote.fetchAccountingSnapshot();
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-conc-stale',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.toIso8601String(),
          'payload': receiptPayload(arId(h.repo)),
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final after = await h.remote.fetchAccountingSnapshot();
      String canon(Object? value) {
        Object? walk(Object? node) {
          if (node is Map) {
            final keys = node.keys.map((k) => '$k').toList()..sort();
            return {for (final k in keys) k: walk(node[k])};
          }
          if (node is List) {
            final items = [for (final item in node) walk(item)];
            items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
            return items;
          }
          return node;
        }

        return jsonEncode(walk(value));
      }

      expect(canon(after['events']), canon(before['events']));
      expect(canon(after['journals']), canon(before['journals']));
      expect(canon(after['movements']), canon(before['movements']));
      expect(canon(after['obligations']), canon(before['obligations']));
      expect(canon(after['fulfilments']), canon(before['fulfilments']));
      expect(canon(after['costBasis']), canon(before['costBasis']));
      await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx16-conc-independent',
        'economicType': 'collection',
        'effectiveAt': tLater.toIso8601String(),
        'payload': {
          'personId': person,
          'cashboxId': cash,
          'amountToman': '10000000',
          'obligationId': arId(h.repo),
        },
      });
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'sale after conversion holds original-cost reverse; hydration preserves lineage',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('rev');
      await drain(h);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-rev-src',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final payload = payloadForIdempotency(h.repo, 'tx16-rec-rev-src');
      expect(payload['agreedRateToman'], '300000');
      expect(payload['agreedRateAt'], rateAt);
      final sell = h.cmds.postSaleAgreement(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '300',
        amountToman: BigInt.from(90000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        tradeId: 'usd-rev-sale',
        idempotencyKey: 'tx16-rec-sale',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      h.cmds.postDelivery(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        obligationId: sell.value!.obligationsCreated
            .firstWhere(
              (o) =>
                  o.assetIdentity.key == 'currency:USD' &&
                  o.direction == ZarObligationDirection.deliver,
            )
            .obligationId,
        quantity: '300',
        cashboxId: cash,
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-rec-dlv',
      );
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final rev = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
        payload: {
          'originalEventId': h.repo.memoryStore.events.values
              .singleWhere((e) => e.idempotencyKey == 'tx16-rec-rev-src')
              .eventId,
        },
        effectiveAt: tLater.add(const Duration(minutes: 1)),
        idempotencyKey: 'tx16-rec-rev',
      );
      expect(rev.allowed, isFalse);
      expect(financialIdentity(h.db, pb!.workspaceId), before);
      await drain(h);
      h.repo.rehydrateFromSqlite();
      final restored = payloadForIdempotency(h.repo, 'tx16-rec-rev-src');
      expect(restored['quantity'], '200');
      expect(restored['agreedRateToman'], '300000');
      expect(restored['equivalentToman'], '60000000');
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'production loadCompleteSnapshot rejects mutated conversion payload',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('corr');
      await drain(h);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-rec-corr',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      String serverEventId = '';
      for (final raw in (snap['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['economicType'] ?? ''}' == 'fxArConversionReceipt') {
          serverEventId = '${map['id'] ?? data['eventId'] ?? ''}';
        }
      }
      expect(serverEventId, isNotEmpty);
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'eventPayload',
          'eventId': serverEventId,
          'equivalentToman': '1',
        },
      );
      await expectLater(
        h.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), before);
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-rec-corr',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tRecv.toIso8601String(),
          'payload': receiptPayload(arId(h.repo)),
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'production pull rejects obligation, fulfilment, cash, fingerprint, and gate-off corruption',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3');
      await drain(h);
      h.writer.postOpeningReceivable(
        personId: person,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: openAt.add(const Duration(minutes: 3)),
        idempotencyKey: 'tx16-r3-ar2',
      );
      await drain(h);
      final ars = h.repo.memoryStore.obligations.values
          .where(
            (o) =>
                o.personId == person &&
                o.isRecognizedReceivable &&
                o.assetIdentity.key == 'currency:TOMAN',
          )
          .toList();
      expect(ars.length, 2);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(ars.first.obligationId),
          'tomanCashAmount': '10000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      String serverEventId = '';
      String fulfilmentId = '';
      String cashMoveId = '';
      for (final raw in (snap['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['economicType'] ?? ''}' == 'fxArConversionReceipt') {
          serverEventId = '${map['id'] ?? data['eventId'] ?? ''}';
        }
      }
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['eventId'] ?? ''}' == serverEventId ||
            '${map['id'] ?? ''}'.isNotEmpty &&
                '${data['obligationId'] ?? ''}' == ars.first.obligationId) {
          fulfilmentId = '${map['id'] ?? ''}';
        }
      }
      for (final raw in (snap['movements'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['eventId'] ?? ''}' == serverEventId &&
            '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN') {
          cashMoveId = '${map['id'] ?? ''}';
        }
      }
      expect(serverEventId, isNotEmpty);
      expect(fulfilmentId, isNotEmpty);
      expect(cashMoveId, isNotEmpty);

      Future<void> expectPullReject(Map<String, Object?> body) async {
        await h.client.requestJson(
          'POST',
          '/api/zar/accounting/test/inject-corruption',
          body: {'workspaceId': pb!.workspaceId, ...body},
        );
        await expectLater(
          h.remote.fetchAccountingSnapshot(),
          throwsA(isA<ZarPocketBaseException>()),
        );
        final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await cloud.loadCompleteSnapshot();
        expect(cloud.accountingSyncError.value, isNotNull);
        h.repo.rehydrateFromSqlite();
        expect(financialIdentity(h.db, pb!.workspaceId), before);
      }

      await expectPullReject({
        'kind': 'eventPayload',
        'eventId': serverEventId,
        'obligationId': ars.last.obligationId,
        'recomputeFingerprint': true,
      });
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'production pull rejects remaining TX16-R3 lineage corruptions',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> witness(
        String label,
        Future<Map<String, Object?>> Function(
          dynamic h,
          Map<String, Object?> snap,
          String eventId,
        ) inject, {
        bool mixed = true,
        bool reverse = false,
        bool gateOff = false,
      }) async {
        final h = await boot(label);
        await drain(h);
        h.writer.postOpeningReceivable(
          personId: person,
          amountToman: BigInt.from(100000000),
          actorId: pb!.userId,
          effectiveAt: openAt.add(const Duration(minutes: 3)),
          idempotencyKey: 'tx16-r3x-ar2-$label',
        );
        await drain(h);
        final ars = h.repo.memoryStore.obligations.values
            .where(
              (o) =>
                  o.personId == person &&
                  o.isRecognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .toList();
        final recv = h.cmds.postTx16(
          permissions: h.owner,
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          economicType: ZarSettlementEconomicType.fxArConversionReceipt,
          payload: receiptPayload(
            ars.first.obligationId,
            cashPart: mixed ? '10000000' : '0',
          ),
          effectiveAt: tRecv,
          idempotencyKey: 'tx16-r3x-recv-$label',
        );
        expect(recv.allowed, isTrue, reason: recv.denialFa);
        await drain(h);
        if (reverse) {
          final originalId = h.repo.memoryStore.events.values
              .singleWhere(
                (e) => e.idempotencyKey == 'tx16-r3x-recv-$label',
              )
              .eventId;
          final rev = h.cmds.postTx16(
            permissions: h.owner,
            workspaceId: pb!.workspaceId,
            actorId: pb!.userId,
            economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
            payload: {'originalEventId': originalId},
            effectiveAt: tLater,
            idempotencyKey: 'tx16-r3x-rev-$label',
          );
          expect(rev.allowed, isTrue, reason: rev.denialFa);
          await drain(h);
        }
        final before = financialIdentity(h.db, pb!.workspaceId);
        final snap = await h.remote.fetchAccountingSnapshot();
        String eventId = '';
        for (final raw in (snap['events'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          final type = '${data['economicType'] ?? ''}';
          if (reverse && type == 'fxArConversionReceiptReversal') {
            eventId = '${map['id'] ?? data['eventId'] ?? ''}';
          } else if (!reverse && type == 'fxArConversionReceipt') {
            eventId = '${map['id'] ?? data['eventId'] ?? ''}';
          }
        }
        expect(eventId, isNotEmpty, reason: label);
        if (gateOff) {
          File(
            '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx16_fx_ar_conversion_dev.disabled',
          ).writeAsStringSync('1');
        }
        final body = await inject(h, snap, eventId);
        await h.client.requestJson(
          'POST',
          '/api/zar/accounting/test/inject-corruption',
          body: {'workspaceId': pb!.workspaceId, ...body},
        );
        await expectLater(
          h.remote.fetchAccountingSnapshot(),
          throwsA(isA<ZarPocketBaseException>()),
        );
        final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await cloud.loadCompleteSnapshot();
        expect(cloud.accountingSyncError.value, isNotNull, reason: label);
        h.repo.rehydrateFromSqlite();
        expect(financialIdentity(h.db, pb!.workspaceId), before, reason: label);
      }

      await witness('r3b', (h, snap, eventId) async {
        return {
          'kind': 'eventPayload',
          'eventId': eventId,
          'agreementEventId': 'forged-agreement',
          'recomputeFingerprint': true,
        };
      });
      await witness('r3c-del', (h, snap, eventId) async {
        String fulfilmentId = '';
        for (final raw in (snap['fulfilments'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            fulfilmentId = '${map['id'] ?? ''}';
          }
        }
        expect(fulfilmentId, isNotEmpty);
        return {'kind': 'fulfilmentDelete', 'fulfilmentId': fulfilmentId};
      });
      await witness('r3c-dup', (h, snap, eventId) async {
        String fulfilmentId = '';
        for (final raw in (snap['fulfilments'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            fulfilmentId = '${map['id'] ?? ''}';
          }
        }
        expect(fulfilmentId, isNotEmpty);
        return {'kind': 'fulfilmentDuplicate', 'fulfilmentId': fulfilmentId};
      });
      await witness('r3d', (h, snap, eventId) async {
        return {
          'kind': 'eventPayload',
          'eventId': eventId,
          'personId': 'OTHER',
          'recomputeFingerprint': true,
        };
      });
      await witness('r3e', (h, snap, eventId) async {
        String moveId = '';
        for (final raw in (snap['movements'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId &&
              '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN') {
            moveId = '${map['id'] ?? ''}';
          }
        }
        expect(moveId, isNotEmpty);
        return {
          'kind': 'movement',
          'movementId': moveId,
          'quantityDelta': '999',
        };
      });
      await witness(
        'r3f',
        (h, snap, eventId) async {
          return {
            'kind': 'eventPayload',
            'eventId': eventId,
            'originalEventId': 'missing-original',
            'recomputeFingerprint': true,
          };
        },
        mixed: false,
        reverse: true,
      );
      await witness('r3g', (h, snap, eventId) async {
        String journalId = '';
        List<Object?> lines = const [];
        for (final raw in (snap['journals'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            journalId = '${map['id'] ?? ''}';
            lines = List<Object?>.from(data['lines'] as List? ?? const []);
          }
        }
        expect(journalId, isNotEmpty);
        final swapped = [
          for (final raw in lines)
            () {
              final line = Map<String, Object?>.from(raw as Map);
              if ('${line['accountRole'] ?? ''}' == 'inventory_fx') {
                line['accountRole'] = 'ar_control';
              } else if ('${line['accountRole'] ?? ''}' == 'ar_control') {
                line['accountRole'] = 'inventory_fx';
              }
              return line;
            }(),
        ];
        return {'kind': 'journalLines', 'journalId': journalId, 'lines': swapped};
      });
      await witness('r3h', (h, snap, eventId) async {
        return {
          'kind': 'eventPayload',
          'eventId': eventId,
          'equivalentToman': '1',
        };
      });
      await witness(
        'r3i',
        (h, snap, eventId) async {
          return {
            'kind': 'eventPayload',
            'eventId': eventId,
            'quantity': '1',
          };
        },
        gateOff: true,
      );
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );

  test(
    'agreement and receipt remap remain verifiable after production pull',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('remap');
      await drain(h);
      final agree = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionAgreement,
        payload: {
          ...receiptPayload(arId(h.repo)),
        }..remove('confirmed'),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-remap-agree',
      );
      expect(agree.allowed, isTrue, reason: agree.denialFa);
      await drain(h);
      final remappedAgreeId = h.repo.memoryStore.events.values
          .singleWhere((e) => e.idempotencyKey == 'tx16-remap-agree')
          .eventId;
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(arId(h.repo)),
          'agreementEventId': remappedAgreeId,
        },
        effectiveAt: tLater,
        idempotencyKey: 'tx16-remap-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNull);
      h.repo.rehydrateFromSqlite();
      final payload = payloadForIdempotency(h.repo, 'tx16-remap-recv');
      expect('${payload['agreementEventId'] ?? ''}', isNotEmpty);
      expect(h.repo.memoryStore.personReceivableToman(person), BigInt.from(40000000));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'stale conversion reverse after intervening sale rejects atomically',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('sale-rev');
      await drain(h);
      final recv = await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx16-conc-sale-recv',
        'economicType': 'fxArConversionReceipt',
        'effectiveAt': tRecv.toIso8601String(),
        'payload': receiptPayload(arId(h.repo)),
      });
      expect(recv['eventId'], isNotNull);
      await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx16-conc-sale',
        'economicType': 'tradeAgreement',
        'effectiveAt': tLater.toIso8601String(),
        'payload': {
          'personId': person,
          'side': 'sell',
          'assetIdentityKey': 'currency:USD',
          'quantity': '300',
          'amountToman': '90000000',
          'tradeId': 'usd-conc-sale',
        },
      });
      final snap = await h.remote.fetchAccountingSnapshot();
      String sellObl = '';
      for (final raw in (snap['obligations'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['assetIdentityKey'] ?? ''}' == 'currency:USD' &&
            '${data['direction'] ?? ''}' == 'deliver') {
          sellObl = '${map['id'] ?? data['obligationId'] ?? ''}';
        }
      }
      expect(sellObl, isNotEmpty);
      await h.remote.syncAccountingPost({
        'workspaceId': pb!.workspaceId,
        'idempotencyKey': 'tx16-conc-dlv',
        'economicType': 'delivery',
        'effectiveAt': tLater.toIso8601String(),
        'payload': {
          'obligationId': sellObl,
          'quantity': '300',
          'cashboxId': cash,
          'transferControl': true,
        },
      });
      final before = await h.remote.fetchAccountingSnapshot();
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-conc-stale-rev',
          'economicType': 'fxArConversionReceiptReversal',
          'effectiveAt': tLater.add(const Duration(minutes: 1)).toIso8601String(),
          'payload': {'originalEventId': recv['eventId']},
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final after = await h.remote.fetchAccountingSnapshot();
      String canon(Object? value) {
        Object? walk(Object? node) {
          if (node is Map) {
            final keys = node.keys.map((k) => '$k').toList()..sort();
            return {for (final k in keys) k: walk(node[k])};
          }
          if (node is List) {
            final items = [for (final item in node) walk(item)];
            items.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
            return items;
          }
          return node;
        }

        return jsonEncode(walk(value));
      }

      expect(canon(after['events']), canon(before['events']));
      expect(canon(after['journals']), canon(before['journals']));
      expect(canon(after['movements']), canon(before['movements']));
      expect(canon(after['obligations']), canon(before['obligations']));
      expect(canon(after['fulfilments']), canon(before['fulfilments']));
      expect(canon(after['costBasis']), canon(before['costBasis']));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'production pull rejects TX16-R3a classification and exact-effect corruptions',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;

      Future<void> witness(
        String label,
        Future<Map<String, Object?>> Function(
          dynamic h,
          Map<String, Object?> snap,
          String eventId,
        ) inject, {
        bool mixed = false,
        bool reverse = false,
        bool gateOff = false,
        bool replay = false,
      }) async {
        final h = await boot(label);
        await drain(h);
        final recv = h.cmds.postTx16(
          permissions: h.owner,
          workspaceId: pb!.workspaceId,
          actorId: pb!.userId,
          economicType: ZarSettlementEconomicType.fxArConversionReceipt,
          payload: receiptPayload(
            arId(h.repo),
            cashPart: mixed ? '10000000' : '0',
          ),
          effectiveAt: tRecv,
          idempotencyKey: 'tx16-r3a-recv-$label',
        );
        expect(recv.allowed, isTrue, reason: recv.denialFa);
        await drain(h);
        if (reverse) {
          final originalId = h.repo.memoryStore.events.values
              .singleWhere(
                (e) => e.idempotencyKey == 'tx16-r3a-recv-$label',
              )
              .eventId;
          final rev = h.cmds.postTx16(
            permissions: h.owner,
            workspaceId: pb!.workspaceId,
            actorId: pb!.userId,
            economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
            payload: {'originalEventId': originalId},
            effectiveAt: tLater,
            idempotencyKey: 'tx16-r3a-rev-$label',
          );
          expect(rev.allowed, isTrue, reason: rev.denialFa);
          await drain(h);
        }
        final before = financialIdentity(h.db, pb!.workspaceId);
        final snap = await h.remote.fetchAccountingSnapshot();
        String eventId = '';
        for (final raw in (snap['events'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          final type = '${data['economicType'] ?? ''}';
          if (reverse && type == 'fxArConversionReceiptReversal') {
            eventId = '${map['id'] ?? data['eventId'] ?? ''}';
          } else if (!reverse && type == 'fxArConversionReceipt') {
            eventId = '${map['id'] ?? data['eventId'] ?? ''}';
          }
        }
        expect(eventId, isNotEmpty, reason: label);
        if (gateOff) {
          File(
            '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}zar_tx16_fx_ar_conversion_dev.disabled',
          ).writeAsStringSync('1');
        }
        final body = await inject(h, snap, eventId);
        await h.client.requestJson(
          'POST',
          '/api/zar/accounting/test/inject-corruption',
          body: {'workspaceId': pb!.workspaceId, ...body},
        );
        await expectLater(
          h.remote.fetchAccountingSnapshot(),
          throwsA(isA<ZarPocketBaseException>()),
        );
        if (replay) {
          await expectLater(
            h.remote.syncAccountingPost({
              'workspaceId': pb!.workspaceId,
              'idempotencyKey': 'tx16-r3a-recv-$label',
              'economicType': 'fxArConversionReceipt',
              'effectiveAt': tRecv.toIso8601String(),
              'payload': receiptPayload(arId(h.repo)),
            }),
            throwsA(isA<ZarPocketBaseException>()),
          );
        }
        final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        await cloud.loadCompleteSnapshot();
        expect(cloud.accountingSyncError.value, isNotNull, reason: label);
        h.repo.rehydrateFromSqlite();
        expect(financialIdentity(h.db, pb!.workspaceId), before, reason: label);
      }

      await witness(
        'r3a-type',
        (h, snap, eventId) async => {
          'kind': 'eventPayload',
          'eventId': eventId,
          'economicType': 'collection',
        },
        replay: true,
        gateOff: true,
      );
      await witness('r3a-after', (h, snap, eventId) async {
        String fulfilmentId = '';
        for (final raw in (snap['fulfilments'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            fulfilmentId = '${map['id'] ?? ''}';
          }
        }
        expect(fulfilmentId, isNotEmpty);
        return {
          'kind': 'fulfilment',
          'fulfilmentId': fulfilmentId,
          'after': '90000000',
        };
      });
      await witness('r3a-move-date', (h, snap, eventId) async {
        String moveId = '';
        for (final raw in (snap['movements'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId &&
              '${data['assetIdentityKey'] ?? ''}' == 'currency:USD') {
            moveId = '${map['id'] ?? ''}';
          }
        }
        expect(moveId, isNotEmpty);
        return {
          'kind': 'movement',
          'movementId': moveId,
          'effectiveAt': openAt.toIso8601String(),
        };
      });
      await witness('r3a-journal-date', (h, snap, eventId) async {
        String journalId = '';
        for (final raw in (snap['journals'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            journalId = '${map['id'] ?? ''}';
          }
        }
        expect(journalId, isNotEmpty);
        return {
          'kind': 'journalLines',
          'journalId': journalId,
          'effectiveAt': openAt.toIso8601String(),
        };
      });
      await witness('r3a-person', (h, snap, eventId) async {
        String journalId = '';
        List<Object?> lines = const [];
        for (final raw in (snap['journals'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            journalId = '${map['id'] ?? ''}';
            lines = List<Object?>.from(data['lines'] as List? ?? const []);
          }
        }
        expect(journalId, isNotEmpty);
        final stripped = [
          for (final raw in lines)
            () {
              final line = Map<String, Object?>.from(raw as Map);
              if ('${line['accountRole'] ?? ''}' == 'ar_control') {
                line.remove('personId');
              }
              return line;
            }(),
        ];
        return {'kind': 'journalLines', 'journalId': journalId, 'lines': stripped};
      });
      await witness('r3a-account', (h, snap, eventId) async {
        String journalId = '';
        List<Object?> lines = const [];
        for (final raw in (snap['journals'] as List? ?? const [])) {
          final map = Map<String, Object?>.from(raw as Map);
          final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
          if ('${data['eventId'] ?? ''}' == eventId) {
            journalId = '${map['id'] ?? ''}';
            lines = List<Object?>.from(data['lines'] as List? ?? const []);
          }
        }
        expect(journalId, isNotEmpty);
        final swapped = [
          for (final raw in lines)
            () {
              final line = Map<String, Object?>.from(raw as Map);
              if ('${line['accountRole'] ?? ''}' == 'inventory_fx') {
                line['accountId'] = 'acct-1100';
              }
              return line;
            }(),
        ];
        return {'kind': 'journalLines', 'journalId': journalId, 'lines': swapped};
      });
      await witness(
        'r3a-eur',
        (h, snap, eventId) async => {
          'kind': 'movementAdd',
          'eventId': eventId,
          'cashboxId': cash,
          'assetIdentityKey': 'currency:EUR',
          'quantityDelta': '1',
          'ownership': 'owned',
          'effectiveAt': tRecv.toIso8601String(),
        },
      );
      await witness(
        'r3a-owner',
        (h, snap, eventId) async {
          String moveId = '';
          for (final raw in (snap['movements'] as List? ?? const [])) {
            final map = Map<String, Object?>.from(raw as Map);
            final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
            if ('${data['eventId'] ?? ''}' == eventId &&
                '${data['assetIdentityKey'] ?? ''}' == 'currency:TOMAN') {
              moveId = '${map['id'] ?? ''}';
            }
          }
          expect(moveId, isNotEmpty);
          return {
            'kind': 'movement',
            'movementId': moveId,
            'ownership': 'consignment',
          };
        },
        mixed: true,
      );
      await witness(
        'r3a-rev-del',
        (h, snap, eventId) async {
          String fulfilmentId = '';
          for (final raw in (snap['fulfilments'] as List? ?? const [])) {
            final map = Map<String, Object?>.from(raw as Map);
            final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
            if ('${data['eventId'] ?? ''}' == eventId) {
              fulfilmentId = '${map['id'] ?? ''}';
            }
          }
          expect(fulfilmentId, isNotEmpty);
          return {'kind': 'fulfilmentDelete', 'fulfilmentId': fulfilmentId};
        },
        reverse: true,
      );
      await witness(
        'r3a-rev-dup',
        (h, snap, eventId) async {
          String fulfilmentId = '';
          for (final raw in (snap['fulfilments'] as List? ?? const [])) {
            final map = Map<String, Object?>.from(raw as Map);
            final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
            if ('${data['eventId'] ?? ''}' == eventId) {
              fulfilmentId = '${map['id'] ?? ''}';
            }
          }
          expect(fulfilmentId, isNotEmpty);
          return {'kind': 'fulfilmentDuplicate', 'fulfilmentId': fulfilmentId};
        },
        reverse: true,
      );
    },
    timeout: const Timeout(Duration(minutes: 25)),
  );

  test(
    'equal effectiveAt receipts survive production pull remap and reopen',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3a1');
      await drain(h);
      final ar = arId(h.repo);
      final first = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(ar),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a1-recv-1',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      await drain(h);
      final second = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(ar),
          'quantity': '100',
          'equivalentToman': '30000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a1-recv-2',
      );
      expect(second.allowed, isTrue, reason: second.denialFa);
      await drain(h);
      expect(h.repo.memoryStore.personReceivableToman(person), BigInt.from(10000000));
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '700',
      );
      h.db.close();
      final reopened = await ZarAccountingSqlite.openUnifiedFile(h.path);
      final repo = ZarPersistentAccountingRepository(
        db: reopened,
        workspaceId: pb!.workspaceId,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
      repo.rehydrateFromSqlite();
      expect(repo.memoryStore.personReceivableToman(person), BigInt.from(10000000));
      final cloud = cloudFor(db: reopened, repo: repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNull);
      repo.rehydrateFromSqlite();
      expect(repo.memoryStore.personReceivableToman(person), BigInt.from(10000000));
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('USD'),
        ),
        '700',
      );
      reopened.close();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'production pull rejects extra conversion journal lines and mutated remaining',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3a2');
      await drain(h);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      String eventId = '';
      String journalId = '';
      List<Object?> lines = const [];
      for (final raw in (snap['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['economicType'] ?? ''}' == 'fxArConversionReceipt') {
          eventId = '${map['id'] ?? ''}';
        }
      }
      for (final raw in (snap['journals'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['eventId'] ?? ''}' == eventId) {
          journalId = '${map['id'] ?? ''}';
          lines = List<Object?>.from(data['lines'] as List? ?? const []);
        }
      }
      expect(journalId, isNotEmpty);
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'journalLines',
          'journalId': journalId,
          'lines': [
            ...lines,
            {
              'accountRole': 'ar_control',
              'debitToman': '10000000',
              'creditToman': '0',
              'personId': person,
            },
            {
              'accountRole': 'inventory_fx',
              'debitToman': '0',
              'creditToman': '10000000',
              'personId': person,
            },
          ],
        },
      );
      await expectLater(
        h.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2-recv',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tRecv.toIso8601String(),
          'payload': receiptPayload(arId(h.repo)),
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), before);

      final h2 = await boot('r3a2-rem');
      await drain(h2);
      final recv2 = h2.cmds.postTx16(
        permissions: h2.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h2.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2-rem-recv',
      );
      expect(recv2.allowed, isTrue, reason: recv2.denialFa);
      await drain(h2);
      final before2 = financialIdentity(h2.db, pb!.workspaceId);
      final ar = arId(h2.repo);
      await h2.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'obligation',
          'obligationId': ar,
          'remainingQuantity': '90000000',
        },
      );
      await expectLater(
        h2.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h2.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2-rem-new',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.toIso8601String(),
          'payload': receiptPayload(ar),
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud2 = cloudFor(db: h2.db, repo: h2.repo, remote: h2.remote);
      await cloud2.loadCompleteSnapshot();
      expect(cloud2.accountingSyncError.value, isNotNull);
      h2.repo.rehydrateFromSqlite();
      expect(financialIdentity(h2.db, pb!.workspaceId), before2);
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  test(
    'production pull rejects mutated ordinary fulfilment and mixed cashbox identity',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3a2c');
      await drain(h);
      final ar = arId(h.repo);
      final first = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(ar),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2c-recv-1',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      final second = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(ar),
          'quantity': '100',
          'equivalentToman': '30000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2c-recv-2',
      );
      expect(second.allowed, isTrue, reason: second.denialFa);
      final collect = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        obligationId: ar,
        idempotencyKey: 'tx16-r3a2c-collect',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      String fulfilmentId = '';
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['quantity'] ?? ''}' == '5000000') {
          fulfilmentId = '${map['id'] ?? ''}';
        }
      }
      expect(fulfilmentId, isNotEmpty);
      await h.client.requestJson(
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
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'obligation',
          'obligationId': ar,
          'remainingQuantity': '9000000',
        },
      );
      await expectLater(
        h.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2c-collect',
          'economicType': 'collection',
          'effectiveAt': tLater.toIso8601String(),
          'payload': {
            'personId': person,
            'cashboxId': cash,
            'amountToman': '5000000',
            'obligationId': ar,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2c-overcollect',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.add(const Duration(minutes: 1)).toIso8601String(),
          'payload': {
            ...receiptPayload(ar),
            'quantity': '30',
            'equivalentToman': '9000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), before);

      final h2 = await boot('r3a2c-mixed');
      await drain(h2);
      final mixed = h2.cmds.postTx16(
        permissions: h2.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(h2.repo), cashPart: '10000000'),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2c-mixed',
      );
      expect(mixed.allowed, isTrue, reason: mixed.denialFa);
      await drain(h2);
      final beforeMixed = financialIdentity(h2.db, pb!.workspaceId);
      final mixedSnap = await h2.remote.fetchAccountingSnapshot();
      String eventId = '';
      String journalId = '';
      List<Object?> lines = const [];
      for (final raw in (mixedSnap['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['economicType'] ?? ''}' == 'fxArConversionReceipt') {
          eventId = '${map['id'] ?? ''}';
        }
      }
      for (final raw in (mixedSnap['journals'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['eventId'] ?? ''}' == eventId) {
          journalId = '${map['id'] ?? ''}';
          lines = List<Object?>.from(data['lines'] as List? ?? const []);
        }
      }
      expect(journalId, isNotEmpty);
      await h2.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'journalLines',
          'journalId': journalId,
          'lines': [
            for (final raw in lines)
              () {
                final line = Map<String, Object?>.from(raw as Map);
                if ('${line['accountRole'] ?? ''}'.startsWith('cashbox:')) {
                  line['cashboxId'] = 'vault';
                }
                return line;
              }(),
          ],
        },
      );
      await expectLater(
        h2.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h2.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2c-mixed',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tRecv.toIso8601String(),
          'payload': receiptPayload(arId(h2.repo), cashPart: '10000000'),
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud2 = cloudFor(db: h2.db, repo: h2.repo, remote: h2.remote);
      await cloud2.loadCompleteSnapshot();
      expect(cloud2.accountingSyncError.value, isNotNull);
      h2.repo.rehydrateFromSqlite();
      expect(financialIdentity(h2.db, pb!.workspaceId), beforeMixed);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'production pull freezes missing ordinary fulfilment and mutated cash account',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3a2r-a');
      await drain(h);
      final ar = arId(h.repo);
      final first = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(ar),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2r-a-recv-1',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      final second = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(ar),
          'quantity': '100',
          'equivalentToman': '30000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2r-a-recv-2',
      );
      expect(second.allowed, isTrue, reason: second.denialFa);
      final collect = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        obligationId: ar,
        idempotencyKey: 'tx16-r3a2r-a-collect',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      await drain(h);
      final before = financialIdentity(h.db, pb!.workspaceId);
      final snap = await h.remote.fetchAccountingSnapshot();
      String fulfilmentId = '';
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['quantity'] ?? ''}' == '5000000') {
          fulfilmentId = '${map['id'] ?? ''}';
        }
      }
      expect(fulfilmentId, isNotEmpty);
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'fulfilmentDelete',
          'fulfilmentId': fulfilmentId,
        },
      );
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'obligation',
          'obligationId': ar,
          'remainingQuantity': '10000000',
        },
      );
      await expectLater(
        h.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2r-a-collect',
          'economicType': 'collection',
          'effectiveAt': tLater.toIso8601String(),
          'payload': {
            'personId': person,
            'cashboxId': cash,
            'amountToman': '5000000',
            'obligationId': ar,
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        h.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-r3a2r-a-overcollect',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.add(const Duration(minutes: 1)).toIso8601String(),
          'payload': {
            ...receiptPayload(ar),
            'quantity': '30',
            'equivalentToman': '9000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), before);

      final hAcct = await boot('r3a2r-a2');
      await drain(hAcct);
      final recvAcct = hAcct.cmds.postTx16(
        permissions: hAcct.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(hAcct.repo)),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2r-a2-recv',
      );
      expect(recvAcct.allowed, isTrue, reason: recvAcct.denialFa);
      final collectAcct = hAcct.cmds.postCollection(
        permissions: hAcct.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        obligationId: arId(hAcct.repo),
        idempotencyKey: 'tx16-r3a2r-a2-collect',
      );
      expect(collectAcct.allowed, isTrue, reason: collectAcct.denialFa);
      await drain(hAcct);
      final beforeAcct = financialIdentity(hAcct.db, pb!.workspaceId);
      final snapAcct = await hAcct.remote.fetchAccountingSnapshot();
      String journalId = '';
      String collectEventId = '';
      List<Object?> lines = const [];
      for (final raw in (snapAcct['events'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['economicType'] ?? ''}' == 'collection') {
          collectEventId = '${map['id'] ?? ''}';
        }
      }
      for (final raw in (snapAcct['journals'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['eventId'] ?? ''}' == collectEventId) {
          journalId = '${map['id'] ?? ''}';
          lines = List<Object?>.from(data['lines'] as List? ?? const []);
        }
      }
      expect(journalId, isNotEmpty);
      await hAcct.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'journalLines',
          'journalId': journalId,
          'lines': [
            for (final raw in lines)
              () {
                final line = Map<String, Object?>.from(raw as Map);
                if ('${line['accountRole'] ?? ''}'.startsWith('cashbox:')) {
                  line['accountId'] = 'acct-1500';
                }
                return line;
              }(),
          ],
        },
      );
      await expectLater(
        hAcct.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloudAcct = cloudFor(
        db: hAcct.db,
        repo: hAcct.repo,
        remote: hAcct.remote,
      );
      await cloudAcct.loadCompleteSnapshot();
      expect(cloudAcct.accountingSyncError.value, isNotNull);
      hAcct.repo.rehydrateFromSqlite();
      expect(financialIdentity(hAcct.db, pb!.workspaceId), beforeAcct);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'shared AR POS and whole-check survive drain reopen and remap',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('r3a2r-b');
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankAccountRegister,
        payload: {'bankAccountId': 'A', 'displayName': 'بانک آ'},
        actorId: pb!.userId,
        effectiveAt: openAt,
        idempotencyKey: 'tx16-r3a2r-b-bank',
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankOpening,
        payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
        actorId: pb!.userId,
        effectiveAt: openAt,
        idempotencyKey: 'tx16-r3a2r-b-bank-open',
      );
      await drain(h);
      final ar = arId(h.repo);
      final recv = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(ar),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-r3a2r-b-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final pos = h.cmds.postE2h(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.posCapture,
        payload: {
          'captureId': 'POS-TX16-REC',
          'personId': person,
          'obligationId': ar,
          'bankAccountId': 'A',
          'grossToman': '10000000',
          'feeToman': '0',
          'netToman': '10000000',
        },
        effectiveAt: tLater,
        idempotencyKey: 'tx16-r3a2r-b-pos',
      );
      expect(pos.allowed, isTrue, reason: pos.denialFa);
      await drain(h);
      expect(
        h.repo.memoryStore.obligations[ar]!.remainingQuantity,
        '30000000',
      );
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.obligations[ar]!.remainingQuantity,
        '30000000',
      );
      final remap = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(remap.closeAsync);
      remap.restoreBackup(
        h.db.exportBackup(pb!.workspaceId),
        targetWorkspaceId: pb!.workspaceId,
      );
      expect(
        remap.exportBackup(pb!.workspaceId)['obligations'],
        isNotEmpty,
      );

      final posFul = h.repo.memoryStore.obligationFulfilments.singleWhere(
        (f) => f.quantity == '10000000',
      );
      final snap = await h.remote.fetchAccountingSnapshot();
      String remoteFul = '';
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['quantity'] ?? ''}' == '10000000') {
          remoteFul = '${map['id'] ?? ''}';
        }
      }
      expect(remoteFul, isNotEmpty);
      expect(posFul.quantity, '10000000');
      final before = financialIdentity(h.db, pb!.workspaceId);
      await h.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'fulfilment',
          'fulfilmentId': remoteFul,
          'quantity': '1',
        },
      );
      await expectLater(
        h.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      h.repo.rehydrateFromSqlite();
      expect(financialIdentity(h.db, pb!.workspaceId), before);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'implicit ordinary collection survives production pull and freezes missing lineage',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('aimpl-a');
      await drain(h);
      final ar = arId(h.repo);
      final first = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(ar),
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-aimpl-a-recv-1',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      final second = h.cmds.postTx16(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...receiptPayload(ar),
          'quantity': '100',
          'equivalentToman': '30000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-aimpl-a-recv-2',
      );
      expect(second.allowed, isTrue, reason: second.denialFa);
      final collect = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aimpl-a-collect',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      await drain(h);
      expect(
        payloadForIdempotency(h.repo, 'tx16-aimpl-a-collect')
            .containsKey('obligationId'),
        isFalse,
      );
      expect(
        h.repo.memoryStore.obligations.values
            .singleWhere(
              (o) =>
                  o.personId == person &&
                  o.isRecognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .remainingQuantity,
        '5000000',
      );
      ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
      final cloudValid = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloudValid.loadCompleteSnapshot();
      expect(cloudValid.accountingSyncError.value, isNull);
      h.repo.rehydrateFromSqlite();
      expect(
        payloadForIdempotency(h.repo, 'tx16-aimpl-a-collect')
            .containsKey('obligationId'),
        isFalse,
      );

      final hB = await boot('aimpl-b');
      await drain(hB);
      final collectB = hB.cmds.postCollection(
        permissions: hB.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-aimpl-b-collect',
      );
      expect(collectB.allowed, isTrue, reason: collectB.denialFa);
      await drain(hB);
      expect(
        hB.repo.memoryStore.obligations.values
            .singleWhere(
              (o) =>
                  o.personId == person &&
                  o.isRecognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .remainingQuantity,
        '95000000',
      );
      final recvB = hB.cmds.postTx16(
        permissions: hB.owner,
        workspaceId: pb!.workspaceId,
        actorId: pb!.userId,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: receiptPayload(arId(hB.repo)),
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aimpl-b-recv',
      );
      expect(recvB.allowed, isTrue, reason: recvB.denialFa);
      await drain(hB);
      expect(
        payloadForIdempotency(hB.repo, 'tx16-aimpl-b-collect')
            .containsKey('obligationId'),
        isFalse,
      );
      expect(
        hB.repo.memoryStore.obligations.values
            .singleWhere(
              (o) =>
                  o.personId == person &&
                  o.isRecognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN',
            )
            .remainingQuantity,
        '35000000',
      );
      ZarTx16Conversion.assertSnapshotIntegrity(hB.repo.memoryStore);

      final hC = await boot('aimpl-c');
      await drain(hC);
      final arC = arId(hC.repo);
      expect(
        hC.cmds
            .postTx16(
              permissions: hC.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: receiptPayload(arC),
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aimpl-c-recv-1',
            )
            .allowed,
        isTrue,
      );
      expect(
        hC.cmds
            .postTx16(
              permissions: hC.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: {
                ...receiptPayload(arC),
                'quantity': '100',
                'equivalentToman': '30000000',
              },
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aimpl-c-recv-2',
            )
            .allowed,
        isTrue,
      );
      final collectC = hC.cmds.postCollection(
        permissions: hC.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aimpl-c-collect',
      );
      expect(collectC.allowed, isTrue, reason: collectC.denialFa);
      await drain(hC);
      final before = financialIdentity(hC.db, pb!.workspaceId);
      final snap = await hC.remote.fetchAccountingSnapshot();
      String fulfilmentId = '';
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['quantity'] ?? ''}' == '5000000') {
          fulfilmentId = '${map['id'] ?? ''}';
        }
      }
      expect(fulfilmentId, isNotEmpty);
      await hC.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'fulfilmentDelete',
          'fulfilmentId': fulfilmentId,
        },
      );
      await hC.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'obligation',
          'obligationId': arC,
          'remainingQuantity': '10000000',
        },
      );
      await expectLater(
        hC.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        hC.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-aimpl-c-collect',
          'economicType': 'collection',
          'effectiveAt': tLater.toIso8601String(),
          'payload': {
            'personId': person,
            'cashboxId': cash,
            'amountToman': '5000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        hC.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-aimpl-c-overcollect',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.add(const Duration(minutes: 1)).toIso8601String(),
          'payload': {
            ...receiptPayload(arC),
            'quantity': '30',
            'equivalentToman': '9000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: hC.db, repo: hC.repo, remote: hC.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      hC.repo.rehydrateFromSqlite();
      expect(financialIdentity(hC.db, pb!.workspaceId), before);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );

  test(
    'historical implicit collection survives later AR with same effectiveAt',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('aicausal-a');
      await drain(h);
      final ar1 = arId(h.repo);
      expect(
        h.cmds
            .postTx16(
              permissions: h.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: receiptPayload(ar1),
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aicausal-a-recv-1',
            )
            .allowed,
        isTrue,
      );
      expect(
        h.cmds
            .postTx16(
              permissions: h.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: {
                ...receiptPayload(ar1),
                'quantity': '100',
                'equivalentToman': '30000000',
              },
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aicausal-a-recv-2',
            )
            .allowed,
        isTrue,
      );
      final collect = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aicausal-a-collect',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      await drain(h);
      expect(
        payloadForIdempotency(h.repo, 'tx16-aicausal-a-collect')
            .containsKey('obligationId'),
        isFalse,
      );
      final collectEvent = h.repo.memoryStore.events.values.singleWhere(
        (e) => e.idempotencyKey == 'tx16-aicausal-a-collect',
      );
      final collectFulfilment = h.repo.memoryStore.obligationFulfilments
          .singleWhere((f) => f.eventId == collectEvent.eventId);
      expect(collectFulfilment.obligationId, ar1);
      expect(collectFulfilment.quantity, '5000000');
      final storedFingerprint = collectEvent.payloadFingerprint;
      h.writer.postOpeningReceivable(
        personId: person,
        amountToman: BigInt.from(100000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aicausal-a-ar2',
      );
      await drain(h);
      final ars = h.repo.memoryStore.obligations.values
          .where(
            (o) =>
                o.personId == person &&
                o.isRecognizedReceivable &&
                o.assetIdentity.key == 'currency:TOMAN',
          )
          .toList();
      expect(ars, hasLength(2));
      expect(
        h.repo.memoryStore.obligations[ar1]!.remainingQuantity,
        '5000000',
      );
      expect(
        ars.singleWhere((o) => o.obligationId != ar1).remainingQuantity,
        '100000000',
      );
      expect(
        payloadForIdempotency(h.repo, 'tx16-aicausal-a-collect')
            .containsKey('obligationId'),
        isFalse,
      );
      expect(
        h.repo.memoryStore.events[collectEvent.eventId]!.payloadFingerprint,
        storedFingerprint,
      );
      expect(
        h.repo.memoryStore.obligationFulfilments
            .singleWhere((f) => f.eventId == collectEvent.eventId)
            .obligationId,
        ar1,
      );
      ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
      final cloudValid = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      await cloudValid.loadCompleteSnapshot();
      expect(cloudValid.accountingSyncError.value, isNull);
      h.repo.rehydrateFromSqlite();
      expect(
        h.repo.memoryStore.obligations[ar1]!.remainingQuantity,
        '5000000',
      );
      expect(
        h.repo.memoryStore.obligations.values
            .singleWhere(
              (o) =>
                  o.personId == person &&
                  o.isRecognizedReceivable &&
                  o.assetIdentity.key == 'currency:TOMAN' &&
                  o.obligationId != ar1,
            )
            .remainingQuantity,
        '100000000',
      );
      expect(
        payloadForIdempotency(h.repo, 'tx16-aicausal-a-collect')
            .containsKey('obligationId'),
        isFalse,
      );

      final beforeB = financialIdentity(h.db, pb!.workspaceId);
      final ar2 = h.repo.memoryStore.obligations.values
          .singleWhere((o) => o.obligationId != ar1 && o.personId == person)
          .obligationId;
      final missing = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: pb!.userId,
        effectiveAt: tLater.add(const Duration(minutes: 1)),
        idempotencyKey: 'tx16-aicausal-b-missing',
      );
      expect(missing.allowed, isFalse);
      expect(financialIdentity(h.db, pb!.workspaceId), beforeB);
      final explicit = h.cmds.postCollection(
        permissions: h.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: pb!.userId,
        effectiveAt: tLater.add(const Duration(minutes: 1)),
        obligationId: ar2,
        idempotencyKey: 'tx16-aicausal-b-explicit',
      );
      expect(explicit.allowed, isTrue, reason: explicit.denialFa);
      await drain(h);
      expect(h.repo.memoryStore.obligations[ar1]!.remainingQuantity, '5000000');
      expect(h.repo.memoryStore.obligations[ar2]!.remainingQuantity, '50000000');

      final hC = await boot('aicausal-c');
      await drain(hC);
      final arC = arId(hC.repo);
      expect(
        hC.cmds
            .postTx16(
              permissions: hC.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: receiptPayload(arC),
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aicausal-c-recv-1',
            )
            .allowed,
        isTrue,
      );
      expect(
        hC.cmds
            .postTx16(
              permissions: hC.owner,
              workspaceId: pb!.workspaceId,
              actorId: pb!.userId,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              payload: {
                ...receiptPayload(arC),
                'quantity': '100',
                'equivalentToman': '30000000',
              },
              effectiveAt: tRecv,
              idempotencyKey: 'tx16-aicausal-c-recv-2',
            )
            .allowed,
        isTrue,
      );
      final collectC = hC.cmds.postCollection(
        permissions: hC.owner,
        workspaceId: pb!.workspaceId,
        personId: person,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: pb!.userId,
        effectiveAt: tLater,
        idempotencyKey: 'tx16-aicausal-c-collect',
      );
      expect(collectC.allowed, isTrue, reason: collectC.denialFa);
      await drain(hC);
      final before = financialIdentity(hC.db, pb!.workspaceId);
      final snap = await hC.remote.fetchAccountingSnapshot();
      String fulfilmentId = '';
      for (final raw in (snap['fulfilments'] as List? ?? const [])) {
        final map = Map<String, Object?>.from(raw as Map);
        final data = Map<String, Object?>.from((map['data'] as Map?) ?? map);
        if ('${data['quantity'] ?? ''}' == '5000000') {
          fulfilmentId = '${map['id'] ?? ''}';
        }
      }
      expect(fulfilmentId, isNotEmpty);
      await hC.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'fulfilmentDelete',
          'fulfilmentId': fulfilmentId,
        },
      );
      await hC.client.requestJson(
        'POST',
        '/api/zar/accounting/test/inject-corruption',
        body: {
          'workspaceId': pb!.workspaceId,
          'kind': 'obligation',
          'obligationId': arC,
          'remainingQuantity': '10000000',
        },
      );
      await expectLater(
        hC.remote.fetchAccountingSnapshot(),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        hC.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-aicausal-c-collect',
          'economicType': 'collection',
          'effectiveAt': tLater.toIso8601String(),
          'payload': {
            'personId': person,
            'cashboxId': cash,
            'amountToman': '5000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      await expectLater(
        hC.remote.syncAccountingPost({
          'workspaceId': pb!.workspaceId,
          'idempotencyKey': 'tx16-aicausal-c-overcollect',
          'economicType': 'fxArConversionReceipt',
          'effectiveAt': tLater.add(const Duration(minutes: 1)).toIso8601String(),
          'payload': {
            ...receiptPayload(arC),
            'quantity': '30',
            'equivalentToman': '9000000',
          },
        }),
        throwsA(isA<ZarPocketBaseException>()),
      );
      final cloud = cloudFor(db: hC.db, repo: hC.repo, remote: hC.remote);
      await cloud.loadCompleteSnapshot();
      expect(cloud.accountingSyncError.value, isNotNull);
      hC.repo.rehydrateFromSqlite();
      expect(financialIdentity(hC.db, pb!.workspaceId), before);
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

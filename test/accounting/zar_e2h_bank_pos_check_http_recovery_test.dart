import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'zar_e2c5_disposable_pocketbase.dart';

/// E2-H HTTP recovery, H2 checkpoints, lost ACK, backup and snapshot freeze.
void main() {
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 26, 10);
  ZarE2c5DisposablePocketBase? pb;

  bool requireLive() =>
      Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1' ||
      Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableBankPosCheckForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  Future<void> skipOrFailIfNoPb() async {
    if (ZarE2c5DisposablePocketBase.findBinary() != null) return;
    if (requireLive()) {
      fail('PocketBase E2-H recovery lab was not started');
    }
    markTestSkipped('PocketBase binary absent; E2-H recovery not executed');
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
        'idempotencyKey': 'e2h-rec-c1-${pb!.workspaceId}',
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

  Future<
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
    })
  >
  boot(String label) async {
    await startLab();
    addTearDown(() async {
      await pb?.close();
      pb = null;
    });
    final lab = pb!;
    final dir = await Directory.systemTemp.createTemp('e2h-http-$label-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('C1', 'C1', 0, 1, 1, '${lab.userId}')
''');
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: lab.workspaceId,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: lab.userId);
    final client = ZarPocketBaseClient(baseUrl: lab.baseUrl, requireHttps: false);
    client.authToken = lab.token;
    return (
      path: path,
      db: db,
      repo: repo,
      writer: ZarCanonicalLiveWriter(repo),
      remote: ZarPocketBaseRepository(
        client: client,
        workspaceId: lab.workspaceId,
        businessId: lab.workspaceId,
      ),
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

  Future<int> pendingCount(ZarAccountingSqlite db) =>
      ZarSyncOutbox(db.local!).pendingCount();

  BigInt bankBal(ZarPersistentAccountingRepository repo, String id) {
    final account = repo.memoryStore.findRole(ZarAccountSystemRole.bank(id));
    if (account == null) return BigInt.zero;
    return repo.memoryStore.accountBalanceToman(account.accountId);
  }

  BigInt roleBal(ZarPersistentAccountingRepository repo, String role) {
    final account = repo.memoryStore.findRole(role);
    if (account == null) return BigInt.zero;
    return repo.memoryStore.accountBalanceToman(account.accountId);
  }

  void seedBanks(ZarCanonicalLiveWriter writer, String actor) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 2)),
      idempotencyKey: 'e2h-rec-cash',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-rec-reg-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-rec-open-a',
    );
  }

  Future<void> drainReady(
    ({
      String path,
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarPocketBaseRepository remote,
    })
    h,
  ) async {
    final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
    await cloud.drainOutbox();
    h.repo.rehydrateFromSqlite();
    expect(await pendingCount(h.db), 0);
  }

  void expectPosB2(ZarPersistentAccountingRepository repo) {
    expect(repo.memoryStore.personReceivableToman('C1'), BigInt.from(15000000));
    expect(roleBal(repo, ZarAccountSystemRole.posClearing), BigInt.from(5000000));
    expect(bankBal(repo, 'A'), BigInt.from(50000000));
  }

  test(
    'E2-H H2 pre-snapshot / post-snapshot / post-committed checkpoints',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final stages = <String, Map<String, Object?>>{};

      Future<void> checkpoint({
        required String label,
        required void Function(ZarCloudOfflineRepository cloud) inject,
        required int Function(ZarCloudOfflineRepository cloud) remaining,
      }) async {
        final h = await boot(label);
        seedBanks(h.writer, pb!.userId);
        final ar = h.writer.postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(20000000),
          actorId: pb!.userId,
          effectiveAt: day,
          idempotencyKey: '$label-oar',
        );
        await drainReady(h);
        final obl = h.repo.memoryStore.obligations.values
            .firstWhere(
              (o) =>
                  o.personId == 'C1' && o.isRecognizedReceivable && o.isOpen,
            )
            .obligationId;
        h.writer.postE2h(
          economicType: ZarSettlementEconomicType.posCapture,
          payload: {
            'captureId': 'POS-H2',
            'personId': 'C1',
            'obligationId': obl,
            'bankAccountId': 'A',
            'grossToman': '5000000',
            'feeToman': '50000',
            'netToman': '4950000',
          },
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: '$label-pos',
        );
        expectPosB2(h.repo);
        var cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
        inject(cloud);
        await cloud.drainOutbox();
        h.repo.rehydrateFromSqlite();
        expectPosB2(h.repo);
        expect(remaining(cloud), 0, reason: 'H2 inject did not fire for $label');
        expect(await pendingCount(h.db), greaterThan(0));
        stages[label] = {
          'pending': await pendingCount(h.db),
          'ar': h.repo.memoryStore.personReceivableToman('C1').toString(),
          'pos': roleBal(h.repo, ZarAccountSystemRole.posClearing).toString(),
          'localObl': ar.obligationsCreated.single.obligationId,
        };
        h.db.close();
        final db2 = await ZarAccountingSqlite.openUnifiedFile(h.path);
        final repo2 = ZarPersistentAccountingRepository(
          db: db2,
          workspaceId: pb!.workspaceId,
          enqueueOutbox: true,
        );
        repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
        repo2.rehydrateFromSqlite();
        cloud = cloudFor(db: db2, repo: repo2, remote: h.remote);
        await cloud.drainOutbox();
        repo2.rehydrateFromSqlite();
        expectPosB2(repo2);
        expect(await pendingCount(db2), 0);
        db2.close();
      }

      await checkpoint(
        label: 'pre',
        inject: (cloud) => cloud.debugFailAuthoritativePullRemaining = 1,
        remaining: (cloud) => cloud.debugFailAuthoritativePullRemaining,
      );
      await checkpoint(
        label: 'postsnap',
        inject: (cloud) =>
            cloud.debugFailAfterAuthoritativeSnapshotRemaining = 1,
        remaining: (cloud) =>
            cloud.debugFailAfterAuthoritativeSnapshotRemaining,
      );
      await checkpoint(
        label: 'postcmt',
        inject: (cloud) => cloud.debugFailAfterCommittedRemapRemaining = 1,
        remaining: (cloud) => cloud.debugFailAfterCommittedRemapRemaining,
      );
      expect(stages['pre']!['ar'], '15000000');
      expect(stages['postsnap']!['pos'], '5000000');
      expect(stages['postcmt']!['ar'], '15000000');
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'lost acknowledgement after POS settlement replays without extra effects',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('ack');
      seedBanks(h.writer, pb!.userId);
      h.writer.postOpeningReceivable(
        personId: 'C1',
        amountToman: BigInt.from(20000000),
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'ack-oar',
      );
      await drainReady(h);
      final obl = h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) => o.personId == 'C1' && o.isRecognizedReceivable && o.isOpen,
          )
          .obligationId;
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posCapture,
        payload: {
          'captureId': 'POS-ACK',
          'personId': 'C1',
          'obligationId': obl,
          'bankAccountId': 'A',
          'grossToman': '5000000',
          'feeToman': '50000',
          'netToman': '4950000',
        },
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'ack-pos',
      );
      await drainReady(h);
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posSettlement,
        payload: {
          'captureId': 'POS-ACK',
          'bankAccountId': 'A',
          'evidenceRef': 'ack-set',
        },
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'ack-set',
      );
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      cloud.debugFailAfterAccountingPostIdempotencyKey = 'ack-set';
      await cloud.drainOutbox();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), greaterThan(0));
      await cloud.drainOutbox();
      await cloud.loadCompleteSnapshot();
      h.repo.rehydrateFromSqlite();
      expect(await pendingCount(h.db), 0);
      expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
      expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
      expect(roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense), BigInt.from(50000));
      expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(15000000));
      final snap = await h.remote.fetchAccountingSnapshot();
      final settlements = [
        for (final raw in (snap['events'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ].where((e) {
        final data = Map<String, Object?>.from((e['data'] as Map?) ?? e);
        return '${data['idempotencyKey'] ?? e['idempotencyKey'] ?? ''}' ==
            'ack-set';
      });
      expect(settlements.length, 1);
      h.db.close();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('backup restore recovers outstanding transit and bank identity', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('bak');
    seedBanks(h.writer, pb!.userId);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'BAK',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
      },
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'bak-init',
    );
    await drainReady(h);
    final backup = h.db.exportBackup(pb!.workspaceId);
    h.db.close();
    final db2 = await ZarAccountingSqlite.openUnifiedMemory();
    db2.restoreBackup(backup, targetWorkspaceId: pb!.workspaceId);
    final repo2 = ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: pb!.workspaceId,
      enqueueOutbox: false,
    );
    repo2.bootstrapLab(cashboxIds: const [cash], actorId: pb!.userId);
    expect(roleBal(repo2, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    expect(bankBal(repo2, 'A'), BigInt.from(50000000));
    expect(repo2.memoryStore.e2hCatalog.transfers['BAK']!.isOutstanding, isTrue);
    db2.close();
  });

  test('plausible bank reallocation snapshot is rejected atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('cor');
    seedBanks(h.writer, pb!.userId);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'B', 'displayName': 'B'},
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'cor-reg-b',
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'B', 'amountToman': '20000000'},
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'cor-open-b',
    );
    await drainReady(h);
    final snap = await h.remote.fetchAccountingSnapshot();
    final beforeBankA = bankBal(h.repo, 'A');
    final beforeBankB = bankBal(h.repo, 'B');
    final corrupted = jsonDecode(jsonEncode(snap)) as Map<String, Object?>;
    final journals = [
      for (final raw in (corrupted['journals'] as List? ?? const []))
        Map<String, Object?>.from(raw as Map),
    ];
    var swapped = 0;
    for (final row in journals) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      final lines = [
        for (final raw in (data['lines'] as List? ?? const []))
          Map<String, Object?>.from(raw as Map),
      ];
      for (final line in lines) {
        if ('${line['accountRole']}' == 'bank:A' &&
            '${line['debitToman']}' == '50000000') {
          line['accountRole'] = 'bank:B';
          line['accountId'] = 'acct-bank-B';
          swapped++;
        } else if ('${line['accountRole']}' == 'bank:B' &&
            '${line['debitToman']}' == '20000000') {
          line['accountRole'] = 'bank:A';
          line['accountId'] = 'acct-bank-A';
          swapped++;
        }
      }
      data['lines'] = lines;
      row['data'] = data;
    }
    expect(swapped, 2);
    corrupted['journals'] = journals;
    expect(
      () => h.db.applyServerAccountingSnapshot(
        corrupted,
        workspaceId: pb!.workspaceId,
      ),
      throwsA(anything),
    );
    h.repo.rehydrateFromSqlite();
    expect(bankBal(h.repo, 'A'), beforeBankA);
    expect(bankBal(h.repo, 'B'), beforeBankB);
    h.db.close();
  });
}

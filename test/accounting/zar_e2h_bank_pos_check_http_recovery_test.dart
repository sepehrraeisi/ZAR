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
import 'package:sqlite3/sqlite3.dart';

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

  int remapCorrelationCount(ZarAccountingSqlite db) {
    var n = 0;
    for (final r in db.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries',
    )) {
      if ('${r['payload_json'] ?? ''}'.contains('remapCorrelation')) n += 1;
    }
    return n;
  }

  Map<String, int> durableCounts(ZarAccountingSqlite db) {
    int n(String sql) => (db.rawDatabase.select(sql).first['n'] as int?) ?? 0;
    return {
      'events': n('SELECT COUNT(*) AS n FROM zar_acct_events'),
      'journals': n('SELECT COUNT(*) AS n FROM zar_acct_journals'),
      'lines': n('SELECT COUNT(*) AS n FROM zar_acct_journal_lines'),
      'movements': n('SELECT COUNT(*) AS n FROM zar_acct_movements'),
      'obligations': n('SELECT COUNT(*) AS n FROM zar_acct_obligations'),
      'fulfilments': n(
        'SELECT COUNT(*) AS n FROM zar_acct_obligation_fulfilments',
      ),
      'pending': n(
        "SELECT COUNT(*) AS n FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ),
    };
  }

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
        final posEvent = h.repo.memoryStore.events.values.firstWhere(
          (e) => e.idempotencyKey == '$label-pos',
        );
        final posObl = h.repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.personId == 'C1' &&
              o.isRecognizedReceivable &&
              o.remainingQuantity == '15000000',
        );
        final obligationIds = [
          for (final r in h.db.rawDatabase.select(
            'SELECT obligation_id FROM zar_acct_obligations',
          ))
            '${r['obligation_id'] ?? ''}',
        ];
        final outboxRows = [
          for (final r in h.db.rawDatabase.select(
            'SELECT id, entity_id, payload_json, status FROM zar_sync_outbox_entries',
          ))
            Map<String, Object?>.from(r),
        ];
        String? outboxObl;
        String? outboxEvent;
        String? outboxStatus;
        String? outboxPrior;
        for (final row in outboxRows) {
          final payload = '${row['payload_json'] ?? ''}';
          if (!payload.contains('$label-pos') && !payload.contains('POS-H2')) {
            continue;
          }
          outboxEvent = '${row['id'] ?? row['entity_id'] ?? ''}';
          outboxStatus = '${row['status'] ?? ''}';
          final oblMatch = RegExp(
            r'"obligationId"\s*:\s*"([^"]+)"',
          ).firstMatch(payload);
          outboxObl = oblMatch?.group(1);
          final priorMatch = RegExp(
            r'"localObligationIdPrior"\s*:\s*"([^"]+)"',
          ).firstMatch(payload);
          outboxPrior = priorMatch?.group(1);
        }
        stages[label] = {
          'pending': await pendingCount(h.db),
          'remapCorrelation': remapCorrelationCount(h.db),
          'ar': h.repo.memoryStore.personReceivableToman('C1').toString(),
          'pos': roleBal(h.repo, ZarAccountSystemRole.posClearing).toString(),
          'posEventId': posEvent.eventId,
          'posObligationId': posObl.obligationId,
          'posSync': h.repo.memoryStore.eventSyncStatus[posEvent.eventId],
          'outbox': outboxRows.length,
          'outboxEvent': outboxEvent,
          'outboxObligationId': outboxObl,
          'outboxStatus': outboxStatus,
          'outboxPrior': outboxPrior,
          'localTobObligations': obligationIds
              .where((id) => id.startsWith('tob-'))
              .length,
          'serverMintedObligations': obligationIds
              .where((id) => id.length == 15)
              .length,
          'openingEventId': ar.event.eventId,
        };
        expect(
          stages[label]!['posEventId'],
          isNot(stages[label]!['openingEventId']),
        );
        expect(posObl.remainingQuantity, '15000000');
        expect(posEvent.economicType, ZarSettlementEconomicType.posCapture);
        expect(outboxEvent, isNotNull);
        expect(outboxStatus, 'pending');
        expect(outboxObl, isNot(ar.event.eventId));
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
        final recovered = durableCounts(db2);
        await cloud.drainOutbox();
        repo2.rehydrateFromSqlite();
        expect(durableCounts(db2), recovered);
        expectPosB2(repo2);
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
      expect(stages['pre']!['posEventId'], isNot(stages['pre']!['openingEventId']));
      expect(
        stages['postsnap']!['posEventId'],
        isNot(stages['postsnap']!['openingEventId']),
      );
      expect(
        stages['postcmt']!['posEventId'],
        isNot(stages['postcmt']!['openingEventId']),
      );
      expect(stages['pre']!['pending'], greaterThan(0));
      expect(stages['postsnap']!['pending'], greaterThan(0));
      expect(stages['postcmt']!['pending'], greaterThan(0));
      expect(stages['pre']!['posSync'], 'provisional');
      expect(stages['postsnap']!['posSync'], 'provisional');
      expect(stages['postcmt']!['posSync'], 'provisional');
      expect(stages['pre']!['remapCorrelation'], 0);
      expect(stages['postsnap']!['remapCorrelation'], 0);
      expect(stages['postcmt']!['remapCorrelation'], 0);
      expect(stages['pre']!['localTobObligations'], 1);
      expect(stages['pre']!['serverMintedObligations'], 0);
      expect(stages['postsnap']!['localTobObligations'], 0);
      expect(stages['postsnap']!['serverMintedObligations'], 1);
      expect(stages['postcmt']!['localTobObligations'], 0);
      expect(stages['postcmt']!['serverMintedObligations'], 1);
      expect(
        '${stages['pre']!['posObligationId']}'.startsWith('tob-'),
        isTrue,
      );
      expect(
        stages['pre']!['outboxObligationId'],
        stages['pre']!['posObligationId'],
      );
      expect(stages['pre']!['outboxPrior'], isNull);
      expect('${stages['postsnap']!['posObligationId']}'.length, 15);
      expect(
        '${stages['postsnap']!['outboxObligationId']}'.startsWith('tob-'),
        isTrue,
      );
      expect(
        stages['postsnap']!['outboxObligationId'],
        isNot(stages['postsnap']!['posObligationId']),
      );
      expect(stages['postsnap']!['outboxPrior'], isNull);
      expect('${stages['postcmt']!['posObligationId']}'.length, 15);
      expect(
        stages['postcmt']!['outboxObligationId'],
        stages['postcmt']!['posObligationId'],
      );
      expect(
        '${stages['postcmt']!['outboxPrior']}'.startsWith('tob-'),
        isTrue,
      );
      expect(
        {
          'pre|${stages['pre']!['posObligationId']}|${stages['pre']!['outboxObligationId']}|${stages['pre']!['outboxPrior']}|${stages['pre']!['localTobObligations']}',
          'postsnap|${stages['postsnap']!['posObligationId']}|${stages['postsnap']!['outboxObligationId']}|${stages['postsnap']!['outboxPrior']}|${stages['postsnap']!['localTobObligations']}',
          'postcmt|${stages['postcmt']!['posObligationId']}|${stages['postcmt']!['outboxObligationId']}|${stages['postcmt']!['outboxPrior']}|${stages['postcmt']!['localTobObligations']}',
        }.length,
        3,
      );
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
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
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
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('H-R5b collected-check same-aggregate snapshot is rejected atomically', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('lin');
    seedBanks(h.writer, pb!.userId);
    Future<void> collectAgainstOpening({
      required String checkId,
      required String amount,
      required String number,
      required String suffix,
    }) async {
      h.writer.postOpeningReceivable(
        personId: 'C1',
        amountToman: BigInt.parse(amount),
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'lin-$suffix',
      );
      await drainReady(h);
      final obl = h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.personId == 'C1' &&
                o.isRecognizedReceivable &&
                o.isOpen &&
                o.remainingQuantity == amount,
          )
          .obligationId;
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReceive,
        payload: {
          'checkId': checkId,
          'personId': 'C1',
          'obligationId': obl,
          'bankAccountId': 'A',
          'amountToman': amount,
          'issuerId': 'c1',
          'drawerBank': 'melli',
          'series': '1',
          'number': number,
        },
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'lin-recv-$suffix',
      );
      await drainReady(h);
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': checkId,
          'bankAccountId': 'A',
          'evidenceRef': 'clr-$suffix',
        },
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'lin-col-$suffix',
      );
      await drainReady(h);
    }

    await collectAgainstOpening(
      checkId: 'CA',
      amount: '20000000',
      number: 'a',
      suffix: 'a',
    );
    await collectAgainstOpening(
      checkId: 'CB',
      amount: '15000000',
      number: 'b',
      suffix: 'b',
    );
    final snap = await h.remote.fetchAccountingSnapshot();
    final before = durableCounts(h.db);
    final beforeBank = bankBal(h.repo, 'A');
    expect(beforeBank, BigInt.from(85000000));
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
            '${line['debitToman']}' == '20000000') {
          line['debitToman'] = '19000000';
          swapped++;
        } else if ('${line['accountRole']}' == 'bank:A' &&
            '${line['debitToman']}' == '15000000') {
          line['debitToman'] = '16000000';
          swapped++;
        } else if ('${line['accountRole']}' == 'notes_receivable' &&
            '${line['creditToman']}' == '20000000') {
          line['creditToman'] = '19000000';
          swapped++;
        } else if ('${line['accountRole']}' == 'notes_receivable' &&
            '${line['creditToman']}' == '15000000') {
          line['creditToman'] = '16000000';
          swapped++;
        }
      }
      data['lines'] = lines;
      row['data'] = data;
    }
    expect(swapped, 4);
    corrupted['journals'] = journals;
    expect(
      () => h.db.applyServerAccountingSnapshot(
        corrupted,
        workspaceId: pb!.workspaceId,
      ),
      throwsA(anything),
    );
    h.repo.rehydrateFromSqlite();
    expect(durableCounts(h.db), before);
    expect(bankBal(h.repo, 'A'), beforeBank);
    h.db.close();
  }, timeout: const Timeout(Duration(minutes: 3)));

  String canonicalSqlite(ZarAccountingSqlite db) {
    Object dump(String sql) {
      final rows = [
        for (final r in db.rawDatabase.select(sql))
          jsonDecode(jsonEncode(Map<String, Object?>.from(r))),
      ];
      rows.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
      return rows;
    }

    return jsonEncode({
      'events': dump('SELECT * FROM zar_acct_events'),
      'journals': dump('SELECT * FROM zar_acct_journals'),
      'lines': dump('SELECT * FROM zar_acct_journal_lines'),
      'movements': dump('SELECT * FROM zar_acct_movements'),
      'obligations': dump('SELECT * FROM zar_acct_obligations'),
      'fulfilments': dump('SELECT * FROM zar_acct_obligation_fulfilments'),
    });
  }

  test('H-R5c transfer-return same-aggregate snapshot freeze keeps complete identity', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('tret');
    seedBanks(h.writer, pb!.userId);
    await drainReady(h);
    for (final row in [('XA', '20000000'), ('XB', '15000000')]) {
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': row.$1,
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': row.$2,
          'sourceDebitEvidenceRef': 'src-${row.$1}',
          'sourceDebitConfirmed': true,
        },
        actorId: pb!.userId,
        effectiveAt: day,
        idempotencyKey: 'tret-init-${row.$1}',
      );
      await drainReady(h);
    }
    for (final id in ['XA', 'XB']) {
      final init =
          h.repo.memoryStore.e2hCatalog.transfers[id]!.initiationEventId;
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferReturn,
        payload: {
          'transferId': id,
          'originalEventId': init,
          'evidenceRef': 'ret-$id',
        },
        actorId: pb!.userId,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'tret-ret-$id',
      );
      await drainReady(h);
    }
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    final snap = await h.remote.fetchAccountingSnapshot();
    final before = canonicalSqlite(h.db);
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
      var isReturn = false;
      for (final line in lines) {
        if ('${line['accountRole']}' == 'bank:A' &&
            ('${line['debitToman']}' == '20000000' ||
                '${line['debitToman']}' == '15000000')) {
          isReturn = true;
        }
      }
      if (!isReturn) continue;
      for (final line in lines) {
        if ('${line['debitToman']}' == '20000000') {
          line['debitToman'] = '19000000';
          swapped++;
        } else if ('${line['debitToman']}' == '15000000') {
          line['debitToman'] = '16000000';
          swapped++;
        } else if ('${line['creditToman']}' == '20000000') {
          line['creditToman'] = '19000000';
          swapped++;
        } else if ('${line['creditToman']}' == '15000000') {
          line['creditToman'] = '16000000';
          swapped++;
        }
      }
      data['lines'] = lines;
      row['data'] = data;
    }
    expect(swapped, 4);
    corrupted['journals'] = journals;
    expect(
      () => h.db.applyServerAccountingSnapshot(
        corrupted,
        workspaceId: pb!.workspaceId,
      ),
      throwsA(anything),
    );
    h.repo.rehydrateFromSqlite();
    expect(canonicalSqlite(h.db), before);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    h.db.close();
  });

  test(
    'H-R5c production cloud pull rejects corrupted transfer-return snapshot',
    () async {
      await skipOrFailIfNoPb();
      if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
      final h = await boot('tret-pull');
      seedBanks(h.writer, pb!.userId);
      await drainReady(h);
      for (final row in [('XA', '20000000'), ('XB', '15000000')]) {
        h.writer.postE2h(
          economicType: ZarSettlementEconomicType.bankTransferInitiate,
          payload: {
            'transferId': row.$1,
            'sourceKind': 'bank',
            'sourceId': 'A',
            'destinationKind': 'cashbox',
            'destinationId': cash,
            'amountToman': row.$2,
            'sourceDebitEvidenceRef': 'src-${row.$1}',
            'sourceDebitConfirmed': true,
          },
          actorId: pb!.userId,
          effectiveAt: day,
          idempotencyKey: 'tret-pull-init-${row.$1}',
        );
        await drainReady(h);
      }
      for (final id in ['XA', 'XB']) {
        final init =
            h.repo.memoryStore.e2hCatalog.transfers[id]!.initiationEventId;
        h.writer.postE2h(
          economicType: ZarSettlementEconomicType.bankTransferReturn,
          payload: {
            'transferId': id,
            'originalEventId': init,
            'evidenceRef': 'ret-$id',
          },
          actorId: pb!.userId,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'tret-pull-ret-$id',
        );
        await drainReady(h);
      }
      expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
      expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);

      Object? canon(Object? raw) {
        if (raw is Map) {
          final keys = raw.keys.map((k) => '$k').toList()..sort();
          return {for (final key in keys) key: canon(raw[key])};
        }
        if (raw is List) {
          final list = [for (final item in raw) canon(item)];
          list.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
          return list;
        }
        return raw;
      }

      final honest = await h.remote.fetchAccountingSnapshot();
      final honestEvents = jsonEncode(canon(honest['events']));
      final dbPath =
          '${pb!.tempRoot.path}${Platform.pathSeparator}pb_data${Platform.pathSeparator}data.db';
      final labDb = sqlite3.open(dbPath);
      var swapped = 0;
      try {
        final rows = labDb.select(
          'SELECT id, data FROM zar_accounting_journals WHERE workspace = ?',
          [pb!.workspaceId],
        );
        for (final row in rows) {
          final data = jsonDecode('${row['data']}') as Map<String, Object?>;
          final lines = [
            for (final raw in (data['lines'] as List? ?? const []))
              Map<String, Object?>.from(raw as Map),
          ];
          var isReturn = false;
          for (final line in lines) {
            if ('${line['accountRole']}' == 'bank:A' &&
                ('${line['debitToman']}' == '20000000' ||
                    '${line['debitToman']}' == '15000000')) {
              isReturn = true;
            }
          }
          if (!isReturn) continue;
          for (final line in lines) {
            if ('${line['debitToman']}' == '20000000') {
              line['debitToman'] = '19000000';
              swapped++;
            } else if ('${line['debitToman']}' == '15000000') {
              line['debitToman'] = '16000000';
              swapped++;
            } else if ('${line['creditToman']}' == '20000000') {
              line['creditToman'] = '19000000';
              swapped++;
            } else if ('${line['creditToman']}' == '15000000') {
              line['creditToman'] = '16000000';
              swapped++;
            }
          }
          data['lines'] = lines;
          labDb.execute(
            'UPDATE zar_accounting_journals SET data = ? WHERE id = ?',
            [jsonEncode(data), row['id']],
          );
        }
      } finally {
        labDb.close();
      }
      expect(swapped, 4);

      final corrupted = await h.remote.fetchAccountingSnapshot();
      expect(jsonEncode(canon(corrupted['events'])), honestEvents);
      var saw19 = false;
      var saw16 = false;
      for (final raw in (corrupted['journals'] as List? ?? const [])) {
        final data = Map<String, Object?>.from(((raw as Map)['data'] as Map?) ?? raw);
        for (final lineRaw in (data['lines'] as List? ?? const [])) {
          final line = Map<String, Object?>.from(lineRaw as Map);
          final debit = '${line['debitToman'] ?? ''}';
          final credit = '${line['creditToman'] ?? ''}';
          if (debit == '19000000' || credit == '19000000') saw19 = true;
          if (debit == '16000000' || credit == '16000000') saw16 = true;
        }
      }
      expect(saw19, isTrue);
      expect(saw16, isTrue);

      final before = canonicalSqlite(h.db);
      final cloud = cloudFor(db: h.db, repo: h.repo, remote: h.remote);
      Object? pullError;
      try {
        await cloud.loadCompleteSnapshot();
      } catch (error) {
        pullError = error;
      }
      expect(
        pullError != null ||
            cloud.syncStatus.value == ZarCloudSyncStatus.degraded ||
            cloud.accountingSyncError.value != null,
        isTrue,
      );
      h.repo.rehydrateFromSqlite();
      expect(canonicalSqlite(h.db), before);
      expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
      expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);
      h.db.close();
    },
  );

  test('H-R5c two same-person openings remint without substitution', () async {
    await skipOrFailIfNoPb();
    if (ZarE2c5DisposablePocketBase.findBinary() == null) return;
    final h = await boot('remap');
    seedBanks(h.writer, pb!.userId);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'remap-oar-a',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'remap-oar-b',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: pb!.userId,
      effectiveAt: day,
      idempotencyKey: 'remap-oar-c',
    );
    final target = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.personId == 'C1' &&
          o.isRecognizedReceivable &&
          o.originalQuantity == '20000000' &&
          h.db.obligationOpeningIdempotencyKey(o.obligationId) == 'remap-oar-a',
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'RM',
        'personId': 'C1',
        'obligationId': target.obligationId,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'rm',
      },
      actorId: pb!.userId,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'remap-rcv',
    );
    await drainReady(h);
    final remaining = [
      for (final o in h.repo.memoryStore.obligations.values)
        if (o.personId == 'C1' && o.isRecognizedReceivable)
          (
            idem: h.db.obligationOpeningIdempotencyKey(o.obligationId),
            remaining: o.remainingQuantity,
            original: o.originalQuantity,
          ),
    ];
    expect(
      remaining.where((r) => r.idem == 'remap-oar-a').single.remaining,
      '0',
    );
    expect(
      remaining.where((r) => r.idem == 'remap-oar-b').single.remaining,
      '20000000',
    );
    expect(
      remaining.where((r) => r.idem == 'remap-oar-c').single.remaining,
      '15000000',
    );
    h.db.close();
  });
}

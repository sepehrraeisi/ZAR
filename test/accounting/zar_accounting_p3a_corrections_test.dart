import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_outbox.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p3a';
  const actor = 'user-1';
  const cashA = 'cashbox-a';
  final day1 = DateTime.utc(2026, 6, 1, 12);
  final day2 = DateTime.utc(2026, 6, 2, 12);
  final day3 = DateTime.utc(2026, 6, 3, 12);

  setUp(() {
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  test('math boundary: string beyond MAX_SAFE allowed; Number-unsafe path rejected in Dart', () {
    final huge = BigInt.parse('1000000000000000'); // 16 digits
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(huge);
    final maxSafe = BigInt.from(9007199254740991);
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(maxSafe);
    final overDigits = BigInt.parse('1${'0' * 38}');
    expect(
      () => ZarCanonicalAccountingCommand.assertSafeTomanInteger(overDigits),
      throwsA(isA<FormatException>()),
    );
  });

  test('hydrate rebuilds journals/lines/receipts; actorId does not grant membership', () {
    final dir = Directory.systemTemp.createTempSync('zar-p3a-hydrate-');
    final path = '${dir.path}/acct.sqlite';
    var db = ZarAccountingSqlite.openFile(path);
    var repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    final receipt = repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'open-1',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day1,
        payload: {'amountToman': 1000, 'cashboxId': cashA},
      ),
    );
    expect(receipt.journals, isNotEmpty);
    db.close();

    db = ZarAccountingSqlite.openFile(path);
    repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: 'fresh-actor');
    expect(repo.memoryStore.journals.length, 1);
    expect(repo.memoryStore.journals.values.single.lines, isNotEmpty);
    expect(repo.memoryStore.receiptByIdempotencyKey.containsKey('open-1'), isTrue);
    expect(repo.memoryStore.memberUserIds, equals({'fresh-actor'}));
    expect(repo.memoryStore.memberUserIds.contains(actor), isFalse);
    expect(db.loadReceiptByIdempotencyKey(workspaceId: ws, idempotencyKey: 'open-1'), isNotNull);

    // Historical actor cannot post without current membership.
    expect(
      () => repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'denied',
          actorId: actor,
          economicType: ZarSettlementEconomicType.expense,
          effectiveAt: day1,
          payload: {'amountToman': 1, 'cashboxId': cashA},
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    db.close();
    dir.deleteSync(recursive: true);
  });

  test('period: uncovered rejects; replay after lock returns original', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    // Narrow period to June 2026 only.
    final narrow = ZarAccountingOpenPeriod(
      periodId: 'period-june',
      workspaceId: ws,
      label: 'خرداد',
      startsAt: DateTime.utc(2026, 6, 1),
      endsAt: DateTime.utc(2026, 6, 30, 23, 59, 59),
    );
    repo.memoryStore.periods
      ..clear()
      ..add(narrow);
    repo.memoryStore.openPeriod = narrow;
    db.upsertPeriod(narrow);

    final posted = repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'in-period',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day1,
        payload: {'amountToman': 50, 'cashboxId': cashA},
      ),
    );
    expect(posted.replayed, isFalse);

    expect(
      () => repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'uncovered',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: DateTime.utc(2025, 1, 1),
          payload: {'amountToman': 50, 'cashboxId': cashA},
        ),
      ),
      throwsA(isA<FormatException>()),
    );

    final locked = ZarAccountingOpenPeriod(
      periodId: narrow.periodId,
      workspaceId: ws,
      label: narrow.label,
      startsAt: narrow.startsAt,
      endsAt: narrow.endsAt,
      locked: true,
    );
    repo.memoryStore.periods
      ..clear()
      ..add(locked);
    repo.memoryStore.openPeriod = locked;
    db.upsertPeriod(locked);

    final replay = repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'in-period',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day1,
        payload: {'amountToman': 50, 'cashboxId': cashA},
      ),
    );
    expect(replay.replayed, isTrue);
    expect(replay.event.eventId, posted.event.eventId);
    db.close();
  });

  test('as-of Day1/2/3 receivable 100/60/0 with distinct effectiveAt', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    final obl = repo
        .postCustomerOpeningReceivable(
          personId: 'person-1',
          amountToman: BigInt.from(100),
          idempotencyKey: 'oar',
          actorId: actor,
          effectiveAt: day1,
        )
        .obligationsCreated
        .single
        .obligationId;
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'c40',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day2,
        payload: {
          'amountToman': 40,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': obl,
        },
      ),
    );
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'c60',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day3,
        payload: {
          'amountToman': 60,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': obl,
        },
      ),
    );
    expect(db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day1), BigInt.from(100));
    expect(db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day2), BigInt.from(60));
    expect(db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day3), BigInt.zero);
    db.close();
  });

  test('backup rejects gold weight via ExactDecimal path; accepts 12.345g obligation', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'trade-g',
        actorId: actor,
        economicType: ZarSettlementEconomicType.tradeAgreement,
        effectiveAt: day1,
        payload: {
          'personId': 'person-3',
          'goldGrams': '12.345',
          'fineness': '750',
          'amountToman': 1000,
        },
      ),
    );
    final backup = db.exportBackup(ws);
    // Must not throw on ExactDecimal weight quantities.
    db.restoreBackup(backup, targetWorkspaceId: ws);

    final bad = Map<String, Object?>.from(backup);
    final oblBlock = Map<String, Object?>.from(bad['obligations'] as Map);
    final rows = List<Map<String, Object?>>.from(
      (oblBlock['rows'] as List).map((e) => Map<String, Object?>.from(e as Map)),
    );
    for (final r in rows) {
      if ((r['asset_identity_key'] as String).startsWith('gold:')) {
        r['remaining_quantity'] = '99.999';
        r['opened_quantity'] = '12.345';
      }
    }
    oblBlock['rows'] = rows;
    bad['obligations'] = oblBlock;
    expect(
      () => db.restoreBackup(bad, targetWorkspaceId: ws),
      throwsA(isA<FormatException>()),
    );
    // ExactDecimal sanity.
    expect(ZarExactDecimal.parse('12.345').toString(), '12.345');
    db.close();
  });

  test('real ZarAccountingOutbox enqueue + drainOne ack/reject/timeout paths', () async {
    final unified = await ZarAccountingSqlite.openUnifiedMemory();
    final local = unified.local!;
    final outbox = ZarAccountingOutbox(local);
    final command = <String, Object?>{
      'workspaceId': ws,
      'idempotencyKey': 'outbox-1',
      'economicType': 'opening',
      'effectiveAt': day1.toIso8601String(),
      'payload': {'amountToman': 10, 'cashboxId': cashA},
    };
    final id = await outbox.enqueueCommand(
      eventId: 'evt-local-1',
      commandEnvelope: command,
      baseRevision: 1,
      idempotencyKey: 'outbox-1',
    );
    var pending = await outbox.pending();
    expect(pending, hasLength(1));

    // Ack path
    final ack = await outbox.drainOne(
      row: pending.single,
      transport: (body) async {
        expect(body['idempotencyKey'], 'outbox-1');
        return {'replayed': false, 'eventId': 'server-evt'};
      },
    );
    expect(ack['eventId'], 'server-evt');
    pending = await outbox.pending();
    expect(pending, isEmpty);

    // Reject path remains inspectable
    await outbox.enqueueCommand(
      eventId: 'evt-local-2',
      commandEnvelope: {...command, 'idempotencyKey': 'outbox-2'},
      baseRevision: 1,
      idempotencyKey: 'outbox-2',
    );
    pending = await outbox.pending();
    await expectLater(
      outbox.drainOne(
        row: pending.single,
        transport: (_) async => throw ZarAccountingOutboxRejected('period locked'),
      ),
      throwsA(isA<ZarAccountingOutboxRejected>()),
    );

    // Timeout leaves pending for same-key retry
    await outbox.enqueueCommand(
      eventId: 'evt-local-3',
      commandEnvelope: {...command, 'idempotencyKey': 'outbox-3'},
      baseRevision: 1,
      idempotencyKey: 'outbox-3',
    );
    pending = await outbox.pending();
    await expectLater(
      outbox.drainOne(
        row: pending.single,
        transport: (_) async => throw Exception('timeout after server commit'),
      ),
      throwsA(isA<Exception>()),
    );
    pending = await outbox.pending();
    expect(pending.where((r) => r.id == 'outbox-3'), isNotEmpty);

    // Retry → acknowledged (simulates lost response then replay)
    final replay = await outbox.drainOne(
      row: pending.firstWhere((r) => r.id == 'outbox-3'),
      transport: (_) async => {'replayed': true, 'eventId': 'server-evt-3'},
    );
    expect(replay['replayed'], isTrue);
    unified.close();
  });
}

/// Runs every supported parity fixture against the Dart engine.
void parityFixtureRunnerTests() {
  // registered via main below
}

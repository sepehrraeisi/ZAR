import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p22';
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

  test('SR-01 hydrate after restart continues collection + idempotent replay', () {
    final dir = Directory.systemTemp.createTempSync('zar-p22-sr01-');
    final path = '${dir.path}/acct.sqlite';

    var db = ZarAccountingSqlite.openFile(path);
    var repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

    final oar = repo.postCustomerOpeningReceivable(
      personId: 'person-1',
      amountToman: BigInt.from(100),
      idempotencyKey: 'oar-100',
      actorId: actor,
      effectiveAt: day1,
    );
    expect(oar.replayed, isFalse);
    final oblId = oar.obligationsCreated.single.obligationId;

    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'col-40',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day2,
        payload: {
          'amountToman': 40,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': oblId,
        },
      ),
    );
    expect(db.personReceivableToman(ws, 'person-1'), BigInt.from(60));
    db.close();

    db = ZarAccountingSqlite.openFile(path);
    repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

    // Must not wipe prior accounts/period.
    expect(db.hasAccounts(ws), isTrue);

    final col60 = repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'col-60',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day3,
        payload: {
          'amountToman': 60,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': oblId,
        },
      ),
    );
    expect(col60.replayed, isFalse);
    expect(db.personReceivableToman(ws, 'person-1'), BigInt.zero);
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '100',
    );

    final journalsBefore = db.journalCount(ws);
    final replayOar = repo.postCustomerOpeningReceivable(
      personId: 'person-1',
      amountToman: BigInt.from(100),
      idempotencyKey: 'oar-100',
      actorId: actor,
      effectiveAt: day1,
    );
    expect(replayOar.replayed, isTrue);
    expect(replayOar.event.eventId, oar.event.eventId);
    final replay40 = repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'col-40',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day2,
        payload: {
          'amountToman': 40,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': oblId,
        },
      ),
    );
    expect(replay40.replayed, isTrue);
    expect(db.journalCount(ws), journalsBefore);
    db.close();
    dir.deleteSync(recursive: true);
  });

  test('SR-02/03 explicit O2 collection leaves O1 untouched', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

    final o1 = repo.postCustomerOpeningReceivable(
      personId: 'person-1',
      amountToman: BigInt.from(100),
      idempotencyKey: 'o1',
      actorId: actor,
      effectiveAt: day1,
    ).obligationsCreated.single.obligationId;
    final o2 = repo.postCustomerOpeningReceivable(
      personId: 'person-1',
      amountToman: BigInt.from(200),
      idempotencyKey: 'o2',
      actorId: actor,
      effectiveAt: day1,
    ).obligationsCreated.single.obligationId;

    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'col-o2-50',
        actorId: actor,
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day2,
        payload: {
          'amountToman': 50,
          'cashboxId': cashA,
          'personId': 'person-1',
          'obligationId': o2,
        },
      ),
    );

    expect(repo.memoryStore.obligations[o1]!.remainingQuantity, '100');
    expect(repo.memoryStore.obligations[o2]!.remainingQuantity, '150');
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '50',
    );

    expect(
      () => repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'bad-person',
          actorId: actor,
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: day2,
          payload: {
            'amountToman': 10,
            'cashboxId': cashA,
            'personId': 'person-other',
            'obligationId': o1,
          },
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    db.close();
  });

  test('SR-08 fulfilment history reconstructs day balances', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    final obl = repo.postCustomerOpeningReceivable(
      personId: 'person-1',
      amountToman: BigInt.from(100),
      idempotencyKey: 'oar',
      actorId: actor,
      effectiveAt: day1,
    ).obligationsCreated.single.obligationId;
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
    expect(
      db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day1),
      BigInt.from(100),
    );
    expect(
      db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day2),
      BigInt.from(60),
    );
    expect(
      db.receivableAsOf(workspaceId: ws, personId: 'person-1', asOf: day3),
      BigInt.zero,
    );
    db.close();
  });

  test('unified Drift+accounting connection opens and posts', () async {
    final unified = await ZarAccountingSqlite.openUnifiedMemory();
    expect(unified.local, isNotNull);
    final repo = ZarPersistentAccountingRepository(
      db: unified,
      workspaceId: ws,
    );
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'u-open',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day1,
        payload: {'amountToman': 10, 'cashboxId': cashA},
      ),
    );
    expect(unified.eventCount(ws), 1);

    // Prove ops insert lands, then expected inject failure rolls everything back.
    unified.rawDatabase.execute('BEGIN IMMEDIATE');
    unified.rawDatabase.execute(
      'INSERT INTO zar_people(id, display_name, archived, created_at_micros, updated_at_micros, created_by) '
      'VALUES (?,?,?,?,?,?)',
      ['p-bound', 'Bound', 0, 1, 1, 'sys'],
    );
    final midTxnPeople = unified.rawDatabase.select(
      "SELECT id FROM zar_people WHERE id = 'p-bound'",
    );
    expect(midTxnPeople, isNotEmpty, reason: 'ops insert must succeed before fail');

    var sawExpected = false;
    try {
      unified.commitReceipt(
        receipt: ZarPostingReceipt(
          event: ZarAccountingEvent(
            eventId: 'evt-fail',
            workspaceId: ws,
            idempotencyKey: 'fail-bound',
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: day1,
            createdAt: day1,
            actorId: actor,
            payloadFingerprint: 'a' * 64,
          ),
          journals: const [],
          movements: const [],
          obligationsCreated: const [],
          obligationsUpdated: const [],
          replayed: false,
          postedAt: day1,
        ),
        commandPayload: const {},
        engineVersion: 'test',
        alreadyInTransaction: true,
        debugFailAfterJournal: true,
      );
    } on FormatException catch (e) {
      expect(e.message, contains('شبیه‌سازی شکست'));
      sawExpected = true;
    }
    expect(sawExpected, isTrue, reason: 'only expected inject failure may PASS');
    unified.rawDatabase.execute('ROLLBACK');

    expect(
      unified.rawDatabase.select("SELECT id FROM zar_people WHERE id = 'p-bound'"),
      isEmpty,
    );
    expect(
      unified.rawDatabase.select(
        "SELECT event_id FROM zar_acct_events WHERE event_id = 'evt-fail'",
      ),
      isEmpty,
    );
    unified.close();
  });
}

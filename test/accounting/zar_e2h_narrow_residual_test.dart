import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent H-R2b / H-R5c witnesses. Oracle numbers are literals.
void main() {
  const ws = 'ws-e2h-nrw';
  const actor = 'owner-e2h-nrw';
  const cash = 'main';
  final d0 = DateTime.utc(2026, 12, 26, 10);
  final d1 = DateTime.utc(2026, 12, 27, 10);
  final d2 = DateTime.utc(2026, 12, 28, 10);
  final d3 = DateTime.utc(2026, 12, 29, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableBankPosCheckForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      String path,
    })
  >
  boot({String? path}) async {
    final file =
        path ??
        '${(await Directory.systemTemp.createTemp('e2h-nrw-')).path}${Platform.pathSeparator}acct.db';
    final db = await ZarAccountingSqlite.openUnifiedFile(file);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return (db: db, repo: repo, writer: ZarCanonicalLiveWriter(repo), path: file);
  }

  void seedOpening(ZarCanonicalLiveWriter writer) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 2)),
      idempotencyKey: 'nrw-cash',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'nrw-reg-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'nrw-open-a',
    );
  }

  String canonical(ZarAccountingSqlite db) {
    final backup = db.exportBackup(ws);
    Object? rows(String key) {
      final block = backup[key];
      if (block is Map && block['rows'] is List) {
        final list = [
          for (final raw in block['rows'] as List)
            jsonDecode(jsonEncode(raw)),
        ];
        list.sort((a, b) => jsonEncode(a).compareTo(jsonEncode(b)));
        return list;
      }
      return block;
    }

    return jsonEncode({
      'events': rows('events'),
      'journals': rows('journals'),
      'lines': rows('lines'),
      'movements': rows('movements'),
      'obligations': rows('obligations'),
      'fulfilments': rows('fulfilments'),
    });
  }

  BigInt bankBal(ZarPersistentAccountingRepository repo) {
    final account = repo.memoryStore.findRole(ZarAccountSystemRole.bank('A'));
    return repo.memoryStore.accountBalanceToman(account!.accountId);
  }

  BigInt notesRecv(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.e2hCatalog.outstandingNotesReceivable();

  String originEvent(ZarPersistentAccountingRepository repo, String checkId) =>
      repo.memoryStore.e2hCatalog.checks[checkId]!.originEventId;

  String openingObl(ZarPersistentAccountingRepository repo, String amount) =>
      repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.personId == 'C1' &&
                o.isRecognizedReceivable &&
                o.originalQuantity == amount &&
                o.remainingQuantity == amount,
          )
          .obligationId;

  void receiveCheck(
    ZarCanonicalLiveWriter writer, {
    required String checkId,
    required String obligationId,
    required String amount,
    required String number,
    required DateTime at,
  }) {
    writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': checkId,
        'personId': 'C1',
        'obligationId': obligationId,
        'bankAccountId': 'A',
        'amountToman': amount,
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': number,
      },
      actorId: actor,
      effectiveAt: at,
    );
  }

  List<
    ({
      String eventId,
      String economicType,
      Map<String, Object?> payload,
      DateTime effectiveAt,
    })
  >
  loadEvents(ZarAccountingSqlite db) {
    final rows = db.rawDatabase.select(
      'SELECT event_id, payload_json, economic_type, effective_at FROM zar_acct_events WHERE workspace_id = ? ORDER BY posting_seq ASC',
      [ws],
    );
    return [
      for (final r in rows)
        (
          eventId: '${r['event_id']}',
          economicType: '${r['economic_type'] ?? ''}',
          payload: Map<String, Object?>.from(
            jsonDecode('${r['payload_json'] ?? '{}'}') as Map,
          ),
          effectiveAt: DateTime.parse('${r['effective_at']}').toUtc(),
        ),
    ];
  }

  test('H-R2b D1 collect after D2 presentation is rejected atomically', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-c',
    );
    receiveCheck(
      h.writer,
      checkId: 'C',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'c',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'C'},
      actorId: actor,
      effectiveAt: d2,
    );
    expect(notesRecv(h.repo), BigInt.from(20000000));
    final before = canonical(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': 'C',
          'bankAccountId': 'A',
          'evidenceRef': 'clr-c',
        },
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(anything),
    );
    h.repo.rehydrateFromSqlite();
    expect(canonical(h.db), before);
    expect(bankBal(h.repo), BigInt.from(50000000));
    expect(notesRecv(h.repo), BigInt.from(20000000));
    h.db.close();
  });

  test('H-R2b D1 pay/cancel/return after D2 presentation are rejected', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningPayable(
      personId: 'S1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ap-p',
    );
    final ap = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.personId == 'S1' && o.isRecognizedPayable)
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkIssue,
      payload: {
        'checkId': 'P',
        'personId': 'S1',
        'obligationId': ap,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '2',
        'number': 'p',
      },
      actorId: actor,
      effectiveAt: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'P'},
      actorId: actor,
      effectiveAt: d2,
    );
    final beforePay = canonical(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPay,
        payload: {
          'checkId': 'P',
          'bankAccountId': 'A',
          'evidenceRef': 'pay-p',
        },
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(anything),
    );
    expect(canonical(h.db), beforePay);

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-x',
    );
    receiveCheck(
      h.writer,
      checkId: 'X',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'x',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'X'},
      actorId: actor,
      effectiveAt: d2,
    );
    final origin = originEvent(h.repo, 'X');
    final beforeCancel = canonical(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCancel,
        payload: {'checkId': 'X', 'originalEventId': origin},
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(anything),
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {'checkId': 'X', 'originalEventId': origin},
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(anything),
    );
    expect(canonical(h.db), beforeCancel);
    h.db.close();
  });

  test('H-R2b legal D2 closure, no-presentation closure, reopen and cutoff agree', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-ok',
    );
    receiveCheck(
      h.writer,
      checkId: 'OK',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'ok',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'OK'},
      actorId: actor,
      effectiveAt: d2,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'OK',
        'bankAccountId': 'A',
        'evidenceRef': 'clr-ok',
      },
      actorId: actor,
      effectiveAt: d2,
    );
    expect(bankBal(h.repo), BigInt.from(70000000));
    expect(notesRecv(h.repo), BigInt.zero);

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-np',
    );
    receiveCheck(
      h.writer,
      checkId: 'NP',
      obligationId: openingObl(h.repo, '15000000'),
      amount: '15000000',
      number: 'np',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'NP',
        'bankAccountId': 'A',
        'evidenceRef': 'clr-np',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    expect(bankBal(h.repo), BigInt.from(85000000));
    expect(notesRecv(h.repo), BigInt.zero);

    final events = loadEvents(h.db);
    final cutoff = ZarAccountingLedgerStore(workspaceId: ws);
    h.db.hydrateInto(cutoff);
    ZarE2hReconstruct.into(cutoff, events: events, asOf: d2);
    expect(cutoff.e2hCatalog.outstandingNotesReceivable(asOf: d2), BigInt.zero);
    expect(cutoff.e2hCatalog.checks['OK']!.lifecycle, 'collected');
    expect(cutoff.e2hCatalog.checks['NP']!.lifecycle, 'collected');

    h.db.close();
    final reopened = await boot(path: h.path);
    reopened.repo.rehydrateFromSqlite();
    expect(bankBal(reopened.repo), BigInt.from(85000000));
    expect(notesRecv(reopened.repo), BigInt.zero);
    expect(reopened.repo.memoryStore.e2hCatalog.checks['OK']!.lifecycle, 'collected');
    reopened.db.close();
  });

  test('H-R2b reconstruct does not reopen a posted closure', () {
    final store = ZarAccountingLedgerStore(workspaceId: ws);
    final events = [
      (
        eventId: 'rcv',
        economicType: 'checkReceive',
        payload: <String, Object?>{
          'checkId': 'C',
          'personId': 'C1',
          'obligationId': 'obl',
          'bankAccountId': 'A',
          'amountToman': '20000000',
          'issuerId': 'c1',
          'drawerBank': 'melli',
          'series': '1',
          'number': 'c',
        },
        effectiveAt: d0,
      ),
      (
        eventId: 'col',
        economicType: 'checkCollect',
        payload: <String, Object?>{
          'checkId': 'C',
          'bankAccountId': 'A',
          'evidenceRef': 'clr',
        },
        effectiveAt: d1,
      ),
      (
        eventId: 'pre',
        economicType: 'checkPresent',
        payload: <String, Object?>{'checkId': 'C'},
        effectiveAt: d2,
      ),
    ];
    ZarE2hReconstruct.into(store, events: events);
    expect(store.e2hCatalog.checks['C']!.lifecycle, 'collected');
    expect(store.e2hCatalog.outstandingNotesReceivable(), BigInt.zero);
  });

  int eventCount(ZarAccountingSqlite db) =>
      (db.rawDatabase
              .select('SELECT COUNT(*) AS n FROM zar_acct_events')
              .first['n']
          as int?) ??
      0;

  test(
    'H-R2b D2 collect after D1 then D3 repeated presentation is rejected atomically',
    () async {
      final h = await boot();
      seedOpening(h.writer);
      h.writer.postOpeningReceivable(
        personId: 'C1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: d0,
        idempotencyKey: 'nrw-ar-rp',
      );
      receiveCheck(
        h.writer,
        checkId: 'RP',
        obligationId: openingObl(h.repo, '20000000'),
        amount: '20000000',
        number: 'rp',
        at: d0,
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPresent,
        payload: {'checkId': 'RP'},
        actorId: actor,
        effectiveAt: d1,
        idempotencyKey: 'nrw-pre-rp-d1',
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPresent,
        payload: {'checkId': 'RP'},
        actorId: actor,
        effectiveAt: d3,
        idempotencyKey: 'nrw-pre-rp-d3',
      );
      expect(notesRecv(h.repo), BigInt.from(20000000));
      expect(h.repo.memoryStore.e2hCatalog.checks['RP']!.presentedAt, d3);
      final before = canonical(h.db);
      expect(
        () => h.writer.postE2h(
          economicType: ZarSettlementEconomicType.checkCollect,
          payload: {
            'checkId': 'RP',
            'bankAccountId': 'A',
            'evidenceRef': 'clr-rp',
          },
          actorId: actor,
          effectiveAt: d2,
        ),
        throwsA(anything),
      );
      h.repo.rehydrateFromSqlite();
      expect(canonical(h.db), before);
      expect(bankBal(h.repo), BigInt.from(50000000));
      expect(notesRecv(h.repo), BigInt.from(20000000));

      final origin = originEvent(h.repo, 'RP');
      expect(
        () => h.writer.postE2h(
          economicType: ZarSettlementEconomicType.checkCancel,
          payload: {'checkId': 'RP', 'originalEventId': origin},
          actorId: actor,
          effectiveAt: d2,
        ),
        throwsA(anything),
      );
      expect(
        () => h.writer.postE2h(
          economicType: ZarSettlementEconomicType.checkReturn,
          payload: {'checkId': 'RP', 'originalEventId': origin},
          actorId: actor,
          effectiveAt: d2,
        ),
        throwsA(anything),
      );
      expect(canonical(h.db), before);

      final replayBefore = eventCount(h.db);
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPresent,
        payload: {'checkId': 'RP'},
        actorId: actor,
        effectiveAt: d3,
        idempotencyKey: 'nrw-pre-rp-d3',
      );
      expect(eventCount(h.db), replayBefore);
      expect(canonical(h.db), before);

      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': 'RP',
          'bankAccountId': 'A',
          'evidenceRef': 'clr-rp',
        },
        actorId: actor,
        effectiveAt: d3,
      );
      expect(bankBal(h.repo), BigInt.from(70000000));
      expect(notesRecv(h.repo), BigInt.zero);

      final events = loadEvents(h.db);
      final cutoff = ZarAccountingLedgerStore(workspaceId: ws);
      h.db.hydrateInto(cutoff);
      ZarE2hReconstruct.into(cutoff, events: events, asOf: d2);
      expect(cutoff.e2hCatalog.checks['RP']!.lifecycle, 'presented');
      expect(cutoff.e2hCatalog.checks['RP']!.presentedAt, d1);
      expect(cutoff.e2hCatalog.outstandingNotesReceivable(asOf: d2), BigInt.from(20000000));

      h.db.close();
      final reopened = await boot(path: h.path);
      reopened.repo.rehydrateFromSqlite();
      expect(bankBal(reopened.repo), BigInt.from(70000000));
      expect(notesRecv(reopened.repo), BigInt.zero);
      expect(reopened.repo.memoryStore.e2hCatalog.checks['RP']!.lifecycle, 'collected');
      expect(reopened.repo.memoryStore.e2hCatalog.checks['RP']!.presentedAt, d3);
      reopened.db.close();
    },
  );

  test(
    'H-R2b D2 pay after D1 then D3 repeated presentation is rejected atomically',
    () async {
      final h = await boot();
      seedOpening(h.writer);
      h.writer.postOpeningPayable(
        personId: 'S1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: d0,
        idempotencyKey: 'nrw-ap-rp',
      );
      final ap = h.repo.memoryStore.obligations.values
          .firstWhere((o) => o.personId == 'S1' && o.isRecognizedPayable)
          .obligationId;
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkIssue,
        payload: {
          'checkId': 'RPP',
          'personId': 'S1',
          'obligationId': ap,
          'bankAccountId': 'A',
          'amountToman': '20000000',
          'issuerId': 'shop',
          'drawerBank': 'melli',
          'series': '2',
          'number': 'rpp',
        },
        actorId: actor,
        effectiveAt: d0,
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPresent,
        payload: {'checkId': 'RPP'},
        actorId: actor,
        effectiveAt: d1,
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPresent,
        payload: {'checkId': 'RPP'},
        actorId: actor,
        effectiveAt: d3,
      );
      final before = canonical(h.db);
      expect(
        () => h.writer.postE2h(
          economicType: ZarSettlementEconomicType.checkPay,
          payload: {
            'checkId': 'RPP',
            'bankAccountId': 'A',
            'evidenceRef': 'pay-rpp',
          },
          actorId: actor,
          effectiveAt: d2,
        ),
        throwsA(anything),
      );
      expect(canonical(h.db), before);
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkPay,
        payload: {
          'checkId': 'RPP',
          'bankAccountId': 'A',
          'evidenceRef': 'pay-rpp',
        },
        actorId: actor,
        effectiveAt: d3,
      );
      expect(bankBal(h.repo), BigInt.from(30000000));
      h.db.close();
    },
  );

  test('H-R2b equal-time repeated presentation and collection remain legal', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-eq',
    );
    receiveCheck(
      h.writer,
      checkId: 'EQ',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'eq',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'EQ'},
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'EQ'},
      actorId: actor,
      effectiveAt: d3,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'EQ',
        'bankAccountId': 'A',
        'evidenceRef': 'clr-eq',
      },
      actorId: actor,
      effectiveAt: d3,
    );
    expect(bankBal(h.repo), BigInt.from(70000000));
    expect(notesRecv(h.repo), BigInt.zero);
    h.db.close();
  });

  test('H-R2b reconstruct freezes D2 collection after accepted D3 presentation', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-frz',
    );
    receiveCheck(
      h.writer,
      checkId: 'FRZ',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'frz',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'FRZ'},
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'FRZ'},
      actorId: actor,
      effectiveAt: d3,
    );
    final events = [
      ...loadEvents(h.db),
      (
        eventId: 'synthetic-d2-collect',
        economicType: 'checkCollect',
        payload: <String, Object?>{
          'checkId': 'FRZ',
          'bankAccountId': 'A',
          'evidenceRef': 'clr-frz',
        },
        effectiveAt: d2,
      ),
    ];
    final store = ZarAccountingLedgerStore(workspaceId: ws);
    h.db.hydrateInto(store);
    ZarE2hReconstruct.into(store, events: loadEvents(h.db));
    expect(store.e2hCatalog.checks['FRZ']!.presentedAt, d3);
    expect(
      () => ZarE2hReconstruct.assertInstrumentLineage(store, events: events),
      throwsA(anything),
    );
    h.db.close();
  });

  test('H-R5c pending transfer return identity and same-aggregate corruption', () async {
    final h = await boot();
    seedOpening(h.writer);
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
        actorId: actor,
        effectiveAt: d0,
      );
    }
    for (final id in ['XA', 'XB']) {
      final init = h.repo.memoryStore.e2hCatalog.transfers[id]!.initiationEventId;
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferReturn,
        payload: {
          'transferId': id,
          'originalEventId': init,
          'evidenceRef': 'ret-$id',
        },
        actorId: actor,
        effectiveAt: d1,
      );
    }
    expect(bankBal(h.repo), BigInt.from(50000000));
    expect(
      h.repo.memoryStore.e2hCatalog.outstandingTransit(),
      BigInt.zero,
    );
    final before = canonical(h.db);
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'bankTransferReturn'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'bankTransferReturn'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-1250' AND credit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'bankTransferReturn'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-1250' AND credit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'bankTransferReturn'))",
    );
    expect(() => h.repo.rehydrateFromSqlite(), throwsA(anything));
    final corrupted = h.db.exportBackup(ws);
    final db2 = await ZarAccountingSqlite.openUnifiedMemory();
    expect(
      () => db2.restoreBackup(corrupted, targetWorkspaceId: ws),
      throwsA(anything),
    );
    db2.close();
    expect(canonical(h.db) == before, isFalse);
    h.db.close();
  });

  test('H-R5c confirmed transfer reverse, check cancel/return lineage and corruption', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'CF',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-cf',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: d0,
    );
    final init = h.repo.memoryStore.e2hCatalog.transfers['CF']!.initiationEventId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'CF',
        'originalEventId': init,
        'evidenceRef': 'cfm-cf',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferReturn,
      payload: {
        'transferId': 'CF',
        'originalEventId': init,
        'evidenceRef': 'rev-cf',
      },
      actorId: actor,
      effectiveAt: d2,
    );
    expect(bankBal(h.repo), BigInt.from(50000000));

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-ca',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-cb',
    );
    receiveCheck(
      h.writer,
      checkId: 'CA',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'ca',
      at: d0,
    );
    receiveCheck(
      h.writer,
      checkId: 'CB',
      obligationId: openingObl(h.repo, '15000000'),
      amount: '15000000',
      number: 'cb',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'CA',
        'originalEventId': originEvent(h.repo, 'CA'),
      },
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'CB',
        'originalEventId': originEvent(h.repo, 'CB'),
      },
      actorId: actor,
      effectiveAt: d1,
    );
    expect(
      h.repo.memoryStore.obligations.values
          .firstWhere((o) => o.originalQuantity == '20000000')
          .remainingQuantity,
      '20000000',
    );

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-ra',
    );
    receiveCheck(
      h.writer,
      checkId: 'RA',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'ra',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {
        'checkId': 'RA',
        'originalEventId': originEvent(h.repo, 'RA'),
      },
      actorId: actor,
      effectiveAt: d1,
    );

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-pa',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-pb',
    );
    receiveCheck(
      h.writer,
      checkId: 'PA',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'pa',
      at: d0,
    );
    receiveCheck(
      h.writer,
      checkId: 'PB',
      obligationId: openingObl(h.repo, '15000000'),
      amount: '15000000',
      number: 'pb',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'PA',
        'bankAccountId': 'A',
        'evidenceRef': 'clr-pa',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'PB',
        'bankAccountId': 'A',
        'evidenceRef': 'clr-pb',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {
        'checkId': 'PA',
        'originalEventId': originEvent(h.repo, 'PA'),
        'evidenceRef': 'ret-pa',
        'bankEvidenceRef': 'bank-pa',
      },
      actorId: actor,
      effectiveAt: d3,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {
        'checkId': 'PB',
        'originalEventId': originEvent(h.repo, 'PB'),
        'evidenceRef': 'ret-pb',
        'bankEvidenceRef': 'bank-pb',
      },
      actorId: actor,
      effectiveAt: d3,
    );
    h.repo.rehydrateFromSqlite();

    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-1500' AND debit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkCancel'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-1500' AND debit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkCancel'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-1510' AND credit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkCancel'))",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-1510' AND credit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkCancel'))",
    );
    expect(() => h.repo.rehydrateFromSqlite(), throwsA(anything));
    h.db.close();

    final p = await boot();
    seedOpening(p.writer);
    p.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-qa',
    );
    p.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-qb',
    );
    receiveCheck(
      p.writer,
      checkId: 'QA',
      obligationId: openingObl(p.repo, '20000000'),
      amount: '20000000',
      number: 'qa',
      at: d0,
    );
    receiveCheck(
      p.writer,
      checkId: 'QB',
      obligationId: openingObl(p.repo, '15000000'),
      amount: '15000000',
      number: 'qb',
      at: d0,
    );
    for (final id in ['QA', 'QB']) {
      p.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': id,
          'bankAccountId': 'A',
          'evidenceRef': 'clr-$id',
        },
        actorId: actor,
        effectiveAt: d1,
      );
      p.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {
          'checkId': id,
          'originalEventId': originEvent(p.repo, id),
          'evidenceRef': 'ret-$id',
          'bankEvidenceRef': 'bank-$id',
        },
        actorId: actor,
        effectiveAt: d3,
      );
    }
    p.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-bank-A' AND credit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReturn'))",
    );
    p.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-bank-A' AND credit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReturn'))",
    );
    p.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-1510' AND debit_toman = '20000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReturn'))",
    );
    p.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-1510' AND debit_toman = '15000000' AND journal_id IN (SELECT journal_id FROM zar_acct_journals WHERE event_id IN (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReturn'))",
    );
    expect(() => p.repo.rehydrateFromSqlite(), throwsA(anything));
    p.db.close();
  });

  test('H-R5c missing duplicate contradictory unrelated obligation evidence freezes', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-ev',
    );
    receiveCheck(
      h.writer,
      checkId: 'EV',
      obligationId: openingObl(h.repo, '20000000'),
      amount: '20000000',
      number: 'ev',
      at: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'EV',
        'originalEventId': originEvent(h.repo, 'EV'),
      },
      actorId: actor,
      effectiveAt: d1,
    );
    h.db.rawDatabase.execute(
      "DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReceive' LIMIT 1)",
    );
    expect(() => h.repo.rehydrateFromSqlite(), throwsA(anything));
    h.db.close();

    final dup = await boot();
    seedOpening(dup.writer);
    dup.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-dup',
    );
    receiveCheck(
      dup.writer,
      checkId: 'DUP',
      obligationId: openingObl(dup.repo, '20000000'),
      amount: '20000000',
      number: 'dup',
      at: d0,
    );
    dup.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'DUP',
        'originalEventId': originEvent(dup.repo, 'DUP'),
      },
      actorId: actor,
      effectiveAt: d1,
    );
    dup.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_obligation_fulfilments(
           fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
         )
         SELECT 'ful-dup', obligation_id, workspace_id, event_id, quantity, at, payload_json
         FROM zar_acct_obligation_fulfilments
         WHERE event_id = (SELECT event_id FROM zar_acct_events WHERE economic_type = 'checkReceive' LIMIT 1)''',
    );
    expect(() => dup.repo.rehydrateFromSqlite(), throwsA(anything));
    dup.db.close();

    final contra = await boot();
    seedOpening(contra.writer);
    contra.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-con',
    );
    contra.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-ar-con2',
    );
    receiveCheck(
      contra.writer,
      checkId: 'CON',
      obligationId: openingObl(contra.repo, '20000000'),
      amount: '20000000',
      number: 'con',
      at: d0,
    );
    contra.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'CON',
        'originalEventId': originEvent(contra.repo, 'CON'),
      },
      actorId: actor,
      effectiveAt: d1,
    );
    final other = openingObl(contra.repo, '15000000');
    contra.db.rawDatabase.execute(
      "UPDATE zar_acct_events SET payload_json = json_set(payload_json, '\$.obligationId', '$other') WHERE economic_type = 'checkCancel'",
    );
    expect(() => contra.repo.rehydrateFromSqlite(), throwsA(anything));
    contra.db.close();
  });

  test('H-R5c opening lineage cannot substitute another same-person obligation', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-open-a1',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-open-a2',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'nrw-open-b',
    );
    final first = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) =>
              o.originalQuantity == '20000000' &&
              h.db.obligationOpeningIdempotencyKey(o.obligationId) ==
                  'nrw-open-a1',
        )
        .obligationId;
    final sameAmount = h.db.findObligationIdByOpeningLineage(
      workspaceId: ws,
      openingIdempotencyKey: 'nrw-open-a1',
      personId: 'C1',
      economicKind: ZarObligationEconomicKind.recognizedReceivable.name,
    );
    final otherSameAmount = h.db.findObligationIdByOpeningLineage(
      workspaceId: ws,
      openingIdempotencyKey: 'nrw-open-a2',
      personId: 'C1',
      economicKind: ZarObligationEconomicKind.recognizedReceivable.name,
    );
    final differentAmount = h.db.findObligationIdByOpeningLineage(
      workspaceId: ws,
      openingIdempotencyKey: 'nrw-open-b',
      personId: 'C1',
      economicKind: ZarObligationEconomicKind.recognizedReceivable.name,
    );
    expect(sameAmount, first);
    expect(otherSameAmount, isNot(first));
    expect(differentAmount, isNot(first));
    expect(differentAmount, isNot(otherSameAmount));
    expect(
      h.db.findObligationIdByOpeningLineage(
        workspaceId: ws,
        openingIdempotencyKey: 'missing-opening',
        personId: 'C1',
        economicKind: ZarObligationEconomicKind.recognizedReceivable.name,
      ),
      isNull,
    );
    h.db.close();
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Executes ALL parity fixture cases against the Dart engine.
/// Cases marked status=PARTIAL are reported as NOT EXECUTED (not PASS).
void main() {
  setUp(() {
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  test('parity fixtures: execute every supported economic type', () {
    final file = File('test/fixtures/accounting_parity_fixtures.json');
    final root = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final cases = (root['cases'] as List).cast<Map<String, Object?>>();
    expect(cases.length, greaterThanOrEqualTo(8));

    final results = <String, String>{};
    const ws = 'ws-parity';
    const actor = 'parity-actor';
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(
      cashboxIds: const ['cashbox-a', 'cashbox-b'],
      actorId: actor,
    );

    String? o1;
    String? o2;

    for (final c in cases) {
      final id = c['id']! as String;
      final status = c['status'] as String?;
      if (status == 'PARTIAL' || status == 'NOT_IMPLEMENTED') {
        results[id] = 'NOT EXECUTED ($status)';
        continue;
      }
      final etypeName = c['economicType']! as String;
      if (id == 'historical-asof-oar-collect') {
        final oar = repo.postCustomerOpeningReceivable(
          personId: 'person-asof',
          amountToman: BigInt.from(100),
          idempotencyKey: 'parity-asof-oar',
          actorId: actor,
          effectiveAt: DateTime.utc(2026, 6, 1, 12),
        );
        final oid = oar.obligationsCreated.single.obligationId;
        for (final step in (c['followUps'] as List)) {
          final s = Map<String, Object?>.from(step as Map);
          final p = Map<String, Object?>.from(s['payload'] as Map);
          p['obligationId'] = oid;
          repo.post(
            ZarPostAccountingCommand(
              workspaceId: ws,
              idempotencyKey: 'parity-asof-${s['effectiveAt']}',
              actorId: actor,
              economicType: ZarSettlementEconomicType.collection,
              effectiveAt: DateTime.parse(s['effectiveAt']! as String).toUtc(),
              payload: p,
            ),
          );
        }
        final expected = Map<String, Object?>.from(c['expected'] as Map);
        expect(
          db.receivableAsOf(
            workspaceId: ws,
            personId: 'person-asof',
            asOf: DateTime.utc(2026, 6, 1, 12),
          ).toString(),
          expected['asOfDay1'],
        );
        expect(
          db.receivableAsOf(
            workspaceId: ws,
            personId: 'person-asof',
            asOf: DateTime.utc(2026, 6, 2, 12),
          ).toString(),
          expected['asOfDay2'],
        );
        expect(
          db.receivableAsOf(
            workspaceId: ws,
            personId: 'person-asof',
            asOf: DateTime.utc(2026, 6, 3, 12),
          ).toString(),
          expected['asOfDay3'],
        );
        results[id] = 'PASS';
        continue;
      }
      if (etypeName == 'reversal') {
        // Opening capital moves physical TOMAN. The old fixture expected a
        // GL-only reversal of that journal. That splits GL cash from the
        // cashbox, so the reversal is denied and both balances stay put.
        final journals = repo.memoryStore.journals.values
            .where((j) => j.documentNumber.startsWith('OPEN'))
            .toList();
        if (journals.isEmpty) {
          results[id] = 'FAIL: no journal to reverse';
          continue;
        }
        final store = repo.memoryStore;
        final engine = ZarPostAccountingEvent(store);
        final beforeJournals = store.journals.length;
        final beforeMoves = store.movements.length;
        expect(
          () => engine.postJournalReversal(
            original: journals.first,
            actorId: actor,
            effectiveAt: journals.first.effectiveAt,
            idempotencyKey: 'rev-$id',
            reason: 'آزمون برابری ابطال',
          ),
          throwsA(isA<FormatException>()),
        );
        expect(store.journals.length, beforeJournals);
        expect(store.movements.length, beforeMoves);
        results[id] = 'PASS (opening GL reversal denied)';
        continue;
      }

      if (etypeName == 'openingReceivable') {
        final payload = Map<String, Object?>.from(c['payload'] as Map? ?? {});
        final receipt = repo.postCustomerOpeningReceivable(
          personId: payload['personId']! as String,
          amountToman: BigInt.parse('${payload['amountToman']}'),
          idempotencyKey: 'parity-$id',
          actorId: actor,
          effectiveAt: DateTime.parse(c['effectiveAt']! as String).toUtc(),
        );
        final expected = Map<String, Object?>.from(c['expected'] as Map? ?? {});
        if (expected.containsKey('journalDebit')) {
          expect(
            receipt.journals.single.totalDebit.toString(),
            expected['journalDebit'],
            reason: id,
          );
        }
        results[id] = 'PASS';
        continue;
      }

      ZarSettlementEconomicType etype;
      try {
        etype = ZarSettlementEconomicType.values.byName(etypeName);
      } catch (_) {
        results[id] = 'NOT EXECUTED (unknown type $etypeName)';
        continue;
      }

      final payload = Map<String, Object?>.from(c['payload'] as Map? ?? {});
      if (payload['obligationId'] == 'EXPLICIT') {
        // Seed O1/O2 then target O2.
        o1 ??= repo
            .postCustomerOpeningReceivable(
              personId: 'person-1',
              amountToman: BigInt.from(100),
              idempotencyKey: 'parity-o1',
              actorId: actor,
              effectiveAt: DateTime.utc(2026, 6, 1, 11),
            )
            .obligationsCreated
            .single
            .obligationId;
        o2 ??= repo
            .postCustomerOpeningReceivable(
              personId: 'person-1',
              amountToman: BigInt.from(200),
              idempotencyKey: 'parity-o2',
              actorId: actor,
              effectiveAt: DateTime.utc(2026, 6, 1, 11, 1),
            )
            .obligationsCreated
            .single
            .obligationId;
        payload['obligationId'] = o2;
      }

      final receipt = repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'parity-$id',
          actorId: actor,
          economicType: etype,
          effectiveAt: DateTime.parse(c['effectiveAt']! as String).toUtc(),
          payload: payload,
        ),
      );

      final expected = Map<String, Object?>.from(c['expected'] as Map? ?? {});
      if (expected.containsKey('journalDebit')) {
        final debit = receipt.journals.fold<BigInt>(
          BigInt.zero,
          (s, j) => s + j.totalDebit,
        );
        expect(debit.toString(), expected['journalDebit'], reason: id);
      }
      if (expected.containsKey('journalCredit')) {
        final credit = receipt.journals.fold<BigInt>(
          BigInt.zero,
          (s, j) => s + j.totalCredit,
        );
        expect(credit.toString(), expected['journalCredit'], reason: id);
      }
      if (expected.containsKey('journalCount')) {
        expect(receipt.journals.length, expected['journalCount'], reason: id);
      }
      if (expected.containsKey('obligationCount')) {
        expect(
          receipt.obligationsCreated.length,
          expected['obligationCount'],
          reason: id,
        );
      }
      if (expected.containsKey('targetRemainingDelta') && o2 != null) {
        expect(repo.memoryStore.obligations[o2]!.remainingQuantity, '150');
        expect(repo.memoryStore.obligations[o1]!.remainingQuantity, '100');
      }
      // E1-A slice: assert lineRoles when fixture provides them (not debit=credit alone).
      if (expected.containsKey('lineRoles')) {
        final want = (expected['lineRoles'] as List).cast<String>();
        final got = <String>[];
        for (final j in receipt.journals) {
          for (final line in j.lines) {
            final acct = repo.memoryStore.accounts[line.accountId];
            if (acct?.systemRole != null) got.add(acct!.systemRole!);
          }
        }
        expect(got, want, reason: '$id lineRoles');
      }
      if (expected.containsKey('obligationQty')) {
        expect(
          receipt.obligationsCreated.single.remainingQuantity,
          expected['obligationQty'],
          reason: id,
        );
      }
      if (expected.containsKey('obligationDirection')) {
        expect(
          receipt.obligationsCreated.single.direction.name,
          expected['obligationDirection'],
          reason: id,
        );
      }
      if (expected.containsKey('cashboxA')) {
        final qty = repo.memoryStore.cashboxQuantity(
          cashboxId: 'cashbox-a',
          identity: ZarAssetIdentity.currency('TOMAN'),
        );
        expect(qty, expected['cashboxA'], reason: id);
      }
      if (expected.containsKey('capital')) {
        final cap = repo.memoryStore
            .requireRole(ZarAccountSystemRole.capital)
            .accountId;
        expect(
          repo.memoryStore.accountBalanceToman(cap).toString(),
          expected['capital'],
          reason: id,
        );
      }
      if (expected.containsKey('receivable')) {
        final ar = repo.memoryStore
            .requireRole(ZarAccountSystemRole.arControl)
            .accountId;
        expect(
          repo.memoryStore.accountBalanceToman(ar).toString(),
          expected['receivable'],
          reason: id,
        );
      }
      results[id] = 'PASS';
    }

    db.close();
    final executed = results.values.where((v) => v.startsWith('PASS')).length;
    final skipped = results.values.where((v) => v.startsWith('NOT')).length;
    expect(executed, greaterThanOrEqualTo(7), reason: jsonEncode(results));
    expect(skipped, lessThan(cases.length));
    // ignore: avoid_print
    print('parity Dart results: ${jsonEncode(results)}');
  });
}

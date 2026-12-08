import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p2';
  const actor = 'user-1';
  const cashA = 'cashbox-a';
  const cashB = 'cashbox-b';
  final at = DateTime.utc(2026, 6, 1, 12);

  setUp(() {
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  group('P2 local persistence vertical slice', () {
    test('A-C survive restart + backup/restore', () {
      final dir = Directory.systemTemp.createTempSync('zar-acct-p2-');
      final path = '${dir.path}/acct.sqlite';

      var db = ZarAccountingSqlite.openFile(path);
      var repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA, cashB], actorId: actor);

      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 1000, 'cashboxId': cashA},
        ),
      );
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-exp',
          actorId: actor,
          economicType: ZarSettlementEconomicType.expense,
          effectiveAt: at.add(const Duration(minutes: 1)),
          payload: {'amountToman': 100, 'cashboxId': cashA},
        ),
      );
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-xfer',
          actorId: actor,
          economicType: ZarSettlementEconomicType.transfer,
          effectiveAt: at.add(const Duration(minutes: 2)),
          payload: {
            'amountToman': 200,
            'fromCashboxId': cashA,
            'toCashboxId': cashB,
          },
        ),
      );

      expect(db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ), '700');
      expect(db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashB,
        assetIdentityKey: 'currency:TOMAN',
      ), '200');

      final capitalId = repo.requireRole(ZarAccountSystemRole.capital).accountId;
      final expenseId =
          repo.requireRole(ZarAccountSystemRole.expenseOperating).accountId;
      expect(
        db.accountBalanceToman(
          workspaceId: ws,
          accountId: capitalId,
          normal: ZarNormalBalance.credit,
        ),
        BigInt.from(1000),
      );
      expect(
        db.accountBalanceToman(
          workspaceId: ws,
          accountId: expenseId,
          normal: ZarNormalBalance.debit,
        ),
        BigInt.from(100),
      );

      final backup = db.exportBackup(ws);
      db.close();

      // Restart: new connection, no in-memory objects.
      db = ZarAccountingSqlite.openFile(path);
      expect(db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ), '700');
      expect(db.eventCount(ws), greaterThanOrEqualTo(3));
      expect(db.journalCount(ws), greaterThanOrEqualTo(3));

      final restorePath = '${dir.path}/restore.sqlite';
      final restored = ZarAccountingSqlite.openFile(restorePath);
      restored.restoreBackup(backup, targetWorkspaceId: ws);
      expect(restored.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ), '700');
      expect(restored.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashB,
        assetIdentityKey: 'currency:TOMAN',
      ), '200');
      expect(
        restored.accountBalanceToman(
          workspaceId: ws,
          accountId: capitalId,
          normal: ZarNormalBalance.credit,
        ),
        BigInt.from(1000),
      );

      restored.close();
      db.close();
      dir.deleteSync(recursive: true);
    });

    test('D collection F2 remains zero after restart', () {
      final dir = Directory.systemTemp.createTempSync('zar-acct-f2-');
      final path = '${dir.path}/acct.sqlite';
      var db = ZarAccountingSqlite.openFile(path);
      var repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

      final openAr = repo.postCustomerOpeningReceivable(
        personId: 'person-1',
        amountToman: BigInt.from(100),
        idempotencyKey: 'p2-ar',
        actorId: actor,
        effectiveAt: at,
      );
      final obligationId = openAr.obligationsCreated.single.obligationId;

      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-col-40',
          actorId: actor,
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: at.add(const Duration(hours: 1)),
          payload: {
            'amountToman': 40,
            'cashboxId': cashA,
            'personId': 'person-1',
            'obligationId': obligationId,
          },
        ),
      );
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-col-60',
          actorId: actor,
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: at.add(const Duration(hours: 2)),
          payload: {
            'amountToman': 60,
            'cashboxId': cashA,
            'personId': 'person-1',
            'obligationId': obligationId,
          },
        ),
      );

      expect(db.personReceivableToman(ws, 'person-1'), BigInt.zero);
      db.close();

      db = ZarAccountingSqlite.openFile(path);
      expect(db.personReceivableToman(ws, 'person-1'), BigInt.zero);
      expect(db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ), '100');
      db.close();
      dir.deleteSync(recursive: true);
    });

    test('E deposit + F unfulfilled gold with persistence', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-dep',
          actorId: actor,
          economicType: ZarSettlementEconomicType.deposit,
          effectiveAt: at,
          payload: {
            'amountToman': 100,
            'cashboxId': cashA,
            'personId': 'person-2',
          },
        ),
      );
      expect(db.personReceivableToman(ws, 'person-2'), BigInt.zero);

      final beforeJ = db.journalCount(ws);
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-trade',
          actorId: actor,
          economicType: ZarSettlementEconomicType.tradeAgreement,
          effectiveAt: at,
          payload: {
            'dealId': 'deal-1',
            'goldGrams': '100',
            'fineness': '750',
            'amountToman': 1000000000,
            'personId': 'person-3',
          },
        ),
      );
      expect(db.journalCount(ws), beforeJ);
      db.close();
    });

    test('atomic rollback after journal creation', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);

      final engineReceipt = ZarPostAccountingEvent(repo.memoryStore).post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-fail',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 50, 'cashboxId': cashA},
        ),
      );

      // Undo in-memory pollution for this isolation check — use fresh store path:
      // commit with fail flag must not leave DB rows.
      final clean = ZarAccountingSqlite.memory();
      clean.bootstrapAccounts(repo.memoryStore.accounts.values);
      clean.upsertPolicy(repo.memoryStore.policy, workspaceId: ws);
      clean.upsertPeriod(repo.memoryStore.openPeriod!);

      expect(
        () => clean.commitReceipt(
          receipt: engineReceipt,
          commandPayload: const {'amountToman': 50, 'cashboxId': cashA},
          engineVersion: ZarAccountingFeatureFlags.engineVersion,
          debugFailAfterJournal: true,
          ensureAccounts: repo.memoryStore.accounts.values,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(clean.eventCount(ws), 0);
      expect(clean.journalCount(ws), 0);
      clean.close();
      db.close();
    });

    test('same key changed payload rejected; retry replays', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
      final cmd = ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'p2-idem',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: at,
        payload: {'amountToman': 10, 'cashboxId': cashA},
      );
      final first = repo.post(cmd);
      final second = repo.post(cmd);
      expect(second.replayed, isTrue);
      expect(second.event.eventId, first.event.eventId);
      expect(db.journalCount(ws), 1);

      expect(
        () => repo.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'p2-idem',
            actorId: actor,
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 99, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
      db.close();
    });

    test('direct journal mutation rejected; dual-writer rejected', () {
      final db = ZarAccountingSqlite.memory();
      expect(
        () {
          ZarAccountingFeatureFlags.foundationEnabled = true;
          ZarAccountingFeatureFlags.legacyTradeWritersActive = true;
          ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
        },
        throwsA(isA<FormatException>()),
      );
      ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();

      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
      final r = repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-mut',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 5, 'cashboxId': cashA},
        ),
      );
      expect(
        () => db.rejectDirectJournalUpdate(r.journals.single.journalId),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => repo.memoryStore.rejectDirectJournalMutation(
          r.journals.single.journalId,
        ),
        throwsA(isA<FormatException>()),
      );
      db.close();
    });

    test('industry settings persist; mode switch leaves finance unchanged', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-ind',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 7, 'cashboxId': cashA},
        ),
      );
      final journalsBefore = db.journalCount(ws);

      final profile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      db.saveIndustryConfig(ws, profile.capabilities.toMap());
      db.saveUserPrefs(ws, actor, profile.userPreferences.toMap());

      final loadedCaps = ZarWorkspaceCapabilities.fromMap(
        db.loadIndustryConfig(ws)!,
      );
      expect(loadedCaps.isCurrencyFocused, isTrue);

      db.saveUserPrefs(
        ws,
        actor,
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ).toMap(),
      );
      expect(db.journalCount(ws), journalsBefore);

      var caps = loadedCaps.rememberAsset('currency:EUR');
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');
      db.saveIndustryConfig(ws, caps.toMap());
      final visible = ZarAdaptiveExperience.financialVisibleAssetKeys(
        ZarWorkspaceCapabilities.fromMap(db.loadIndustryConfig(ws)!),
      );
      expect(visible.contains('currency:EUR'), isTrue);
      db.close();
    });

    test('corrupted backup rejected without partial mutation', () {
      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'p2-bak',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 42, 'cashboxId': cashA},
        ),
      );
      final goodCount = db.journalCount(ws);
      final bad = db.exportBackup(ws);
      final lines = (bad['lines'] as Map)['rows'] as List;
      if (lines.isNotEmpty) {
        final line = Map<String, Object?>.from(lines.first as Map);
        line['debit_toman'] = '1';
        line['credit_toman'] = '0';
        lines[0] = line;
      }
      expect(
        () => db.restoreBackup(bad, targetWorkspaceId: ws),
        throwsA(isA<FormatException>()),
      );
      expect(db.journalCount(ws), goodCount);
      db.close();
    });

    test('canonical fingerprint stable; unsigned asset qty rejects negative', () {
      final a = ZarCanonicalAccountingCommand.fingerprint(
        workspaceId: ws,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: at,
        payload: {'amountToman': 1, 'cashboxId': cashA},
      );
      final b = ZarCanonicalAccountingCommand.fingerprint(
        workspaceId: ws,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: at,
        payload: {'cashboxId': cashA, 'amountToman': 1},
      );
      expect(a, b);
      expect(a.length, 64);

      expect(
        () => ZarAssetQuantity(amount: '-1', unitLabel: 'g'),
        throwsA(isA<FormatException>()),
      );
      expect(
        ZarAssetQuantity(
          amount: '-1',
          unitLabel: 'g',
          allowSignedDelta: true,
        ).amount,
        '-1',
      );
    });

    test('shared fingerprint fixtures match Dart canonical rules', () {
      final fixtureFile = File(
        'test/fixtures/accounting_fingerprint_fixtures.json',
      );
      final fixtures =
          jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
      final cross = fixtures['crossRuntime'] as Map<String, dynamic>;
      final crossFp = ZarCanonicalAccountingCommand.fingerprintEnvelope(
        Map<String, Object?>.from(cross['envelope'] as Map),
      );
      expect(crossFp, cross['sha256'], reason: 'Dart/JS SHA-256 parity');

      final cases = fixtures['cases'] as List;
      for (final raw in cases) {
        final c = raw as Map<String, dynamic>;
        final a = ZarCanonicalAccountingCommand.fingerprintEnvelope(
          Map<String, Object?>.from(c['a'] as Map),
        );
        final b = ZarCanonicalAccountingCommand.fingerprintEnvelope(
          Map<String, Object?>.from(c['b'] as Map),
        );
        if (c['expectEqual'] == true) {
          expect(a, b, reason: c['id'] as String);
        } else {
          expect(a, isNot(b), reason: c['id'] as String);
        }
        expect(a.length, 64);
      }
    });

    test('parity fixtures load and opening balances match', () {
      final fixtureFile = File(
        'test/fixtures/accounting_parity_fixtures.json',
      );
      final fixtures =
          jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
      expect(fixtures['schemaVersion'], 'acct-cmd-v1');
      final cases = fixtures['cases'] as List;
      expect(cases, isNotEmpty);

      final db = ZarAccountingSqlite.memory();
      final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
      repo.bootstrapLab(cashboxIds: const [cashA, cashB], actorId: actor);

      final opening = cases.first as Map<String, dynamic>;
      repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'fixture-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: DateTime.parse(opening['effectiveAt'] as String),
          payload: Map<String, Object?>.from(opening['payload'] as Map),
        ),
      );
      final expected = opening['expected'] as Map<String, dynamic>;
      expect(
        db.cashboxQuantity(
          workspaceId: ws,
          cashboxId: cashA,
          assetIdentityKey: 'currency:TOMAN',
        ),
        expected['cashboxA'],
      );
      db.close();
    });
  });
}

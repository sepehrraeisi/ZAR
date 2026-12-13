import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/accounting/zar_accounting_mode_prefs.dart';

void main() {
  const ws = 'ws-test';
  const actor = 'user-1';
  const cashA = 'cashbox-a';
  const cashB = 'cashbox-b';
  final at = DateTime.utc(2026, 6, 1, 12);

  ZarAccountingLedgerStore boot() {
    final store = ZarAccountingLedgerStore(workspaceId: ws);
    store.bootstrap(cashboxIds: [cashA, cashB], actorId: actor);
    store.grantFinancialPosting(actor);
    return store;
  }

  group('invariants', () {
    test('balanced journal accepted via opening capital', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      final receipt = engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'open-1',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 1000, 'cashboxId': cashA},
        ),
      );
      expect(receipt.journals, hasLength(1));
      expect(receipt.journals.single.totalDebit, BigInt.from(1000));
      expect(receipt.journals.single.totalCredit, BigInt.from(1000));
    });

    test('unbalanced journal rejected at construction', () {
      expect(
        () => ZarJournalEntry(
          journalId: 'j1',
          workspaceId: ws,
          eventId: 'e1',
          documentNumber: 'X',
          effectiveAt: at,
          createdAt: at,
          periodId: 'p',
          status: ZarJournalStatus.posted,
          policyVersion: 'v',
          actorId: actor,
          lines: [
            ZarJournalLine(
              lineId: 'l1',
              accountId: 'a',
              debitToman: BigInt.from(10),
              creditToman: BigInt.zero,
            ),
            ZarJournalLine(
              lineId: 'l2',
              accountId: 'b',
              debitToman: BigInt.zero,
              creditToman: BigInt.from(9),
            ),
          ],
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('duplicate idempotency key replays without new journals', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      final cmd = ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'dup-1',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: at,
        payload: {'amountToman': 500, 'cashboxId': cashA},
      );
      final first = engine.post(cmd);
      final second = engine.post(cmd);
      expect(second.replayed, isTrue);
      expect(second.event.eventId, first.event.eventId);
      expect(store.journals.length, 1);
      expect(
        store.cashboxQuantity(
          cashboxId: cashA,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '500',
      );
    });

    test('same idempotency key with changed payload rejected', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'dup-2',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 500, 'cashboxId': cashA},
        ),
      );
      expect(
        () => engine.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'dup-2',
            actorId: actor,
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 999, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('cross-workspace posting rejected', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      expect(
        () => engine.post(
          ZarPostAccountingCommand(
            workspaceId: 'other-ws',
            idempotencyKey: 'x',
            actorId: actor,
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 1, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('unauthorized posting rejected', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      expect(
        () => engine.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'x',
            actorId: 'stranger',
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 1, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('locked period posting rejected', () {
      final store = boot();
      store.openPeriod = ZarAccountingOpenPeriod(
        periodId: 'locked',
        workspaceId: ws,
        label: 'locked',
        startsAt: DateTime.utc(2020),
        endsAt: DateTime.utc(2099),
        locked: true,
      );
      final engine = ZarPostAccountingEvent(store);
      expect(
        () => engine.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'lock',
            actorId: actor,
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 1, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('invalid account rejected', () {
      expect(
        () => ZarAccount(
          accountId: '',
          workspaceId: ws,
          code: '1',
          name: 'x',
          accountType: ZarAccountType.asset,
          normalBalance: ZarNormalBalance.debit,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('vertical slice A-C capital expense transfer', () {
    test('opening 1000, expense 100, transfer 200 A→B', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'v-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 1000, 'cashboxId': cashA},
        ),
      );
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'v-exp',
          actorId: actor,
          economicType: ZarSettlementEconomicType.expense,
          effectiveAt: at.add(const Duration(minutes: 1)),
          payload: {'amountToman': 100, 'cashboxId': cashA},
        ),
      );
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'v-xfer',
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

      final reports = ZarAccountingReports(store);
      final boxes = reports.cashboxTomanBalances(cashboxIds: [cashA, cashB]);
      expect(boxes[cashA], '700');
      expect(boxes[cashB], '200');

      final capital = store.requireRole(ZarAccountSystemRole.capital);
      final expense = store.requireRole(ZarAccountSystemRole.expenseOperating);
      expect(store.accountBalanceToman(capital.accountId), BigInt.from(1000));
      expect(store.accountBalanceToman(expense.accountId), BigInt.from(100));

      final income = reports.basicIncomeStatement();
      expect(income.expenses, BigInt.from(100));
      expect(income.netIncome, BigInt.from(-100));
      expect(income.completeness, ZarReportCompleteness.complete);

      final tb = reports.trialBalance();
      expect(tb.isBalanced, isTrue);
      expect(tb.totalDebit, tb.totalCredit);
    });
  });

  group('vertical slice D collection F2', () {
    test('opening receivable 100 then collect 40+60 → person 0 cash +100', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      final openAr = engine.postCustomerOpeningReceivable(
        personId: 'person-1',
        amountToman: BigInt.from(100),
        idempotencyKey: 'ar-open',
        actorId: actor,
        effectiveAt: at,
      );
      final obligationId = openAr.obligationsCreated.single.obligationId;

      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'col-40',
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
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'col-60',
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

      expect(store.personReceivableToman('person-1'), BigInt.zero);
      expect(store.personPayableToman('person-1'), BigInt.zero);
      expect(
        store.cashboxQuantity(
          cashboxId: cashA,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '100',
      );
      final income = ZarAccountingReports(store).basicIncomeStatement();
      expect(income.revenue, BigInt.zero);
    });
  });

  group('vertical slice E deposit', () {
    test('deposit creates payable not receivable or revenue', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'dep-1',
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
      expect(store.personReceivableToman('person-2'), BigInt.zero);
      expect(store.personPayableToman('person-2'), BigInt.from(100));
      expect(
        store.cashboxQuantity(
          cashboxId: cashA,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '100',
      );
      expect(
        ZarAccountingReports(store).basicIncomeStatement().revenue,
        BigInt.zero,
      );
    });
  });

  group('vertical slice F unfulfilled gold purchase', () {
    test('creates dual obligations without inventory JE or P&L', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      final receipt = engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'gold-buy-uf',
          actorId: actor,
          economicType: ZarSettlementEconomicType.tradeAgreement,
          effectiveAt: at,
          payload: {
            'personId': 'seller-1',
            'goldGrams': '100',
            'fineness': '750',
            'amountToman': 1000000000,
            'dealId': 'deal-uf',
          },
        ),
      );
      expect(receipt.journals, isEmpty);
      expect(receipt.movements, isEmpty);
      expect(receipt.obligationsCreated, hasLength(2));
      final gold = receipt.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.assetType == ZarAssetType.gold,
      );
      final pay = receipt.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'currency:TOMAN',
      );
      expect(gold.direction, ZarObligationDirection.receive);
      expect(gold.remainingQuantity, '100');
      expect(pay.direction, ZarObligationDirection.deliver);
      expect(pay.remainingQuantity, '1000000000');
      expect(
        ZarAccountingReports(store).basicIncomeStatement().netIncome,
        BigInt.zero,
      );
    });
  });

  group('Simple/Professional mode', () {
    test('toggle changes preference only', () {
      final prefs = InMemoryZarAccountingModePrefs();
      expect(prefs.read(actor), ZarAccountingUiMode.simple);
      prefs.write(actor, ZarAccountingUiMode.professional);
      expect(prefs.read(actor), ZarAccountingUiMode.professional);

      final store = boot();
      final before = store.journals.length;
      prefs.write(actor, ZarAccountingUiMode.simple);
      expect(store.journals.length, before);
      expect(ZarAccountingFeatureFlags.legacyTradeWritersActive, isTrue);
      expect(ZarAccountingFeatureFlags.foundationEnabled, isFalse);
    });
  });

  group('ExactDecimal money path', () {
    test('quantity math stays on ExactDecimal strings', () {
      final a = ZarExactDecimal.parse('1000');
      final b = ZarExactDecimal.parse('100');
      expect(
        a.add(ZarExactDecimal.parseSigned('-${b.toString()}')).toString(),
        '900',
      );
    });
  });

  group('atomic rollback + backup + historical reversal', () {
    test('write failure rolls back partial commit', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store)
        ..debugFailAfterPartialWrite = true;
      final beforeEvents = store.events.length;
      final beforeJournals = store.journals.length;
      expect(
        () => engine.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'fail-1',
            actorId: actor,
            economicType: ZarSettlementEconomicType.opening,
            effectiveAt: at,
            payload: {'amountToman': 1000, 'cashboxId': cashA},
          ),
        ),
        throwsA(isA<FormatException>()),
      );
      expect(store.events.length, beforeEvents);
      expect(store.journals.length, beforeJournals);
      expect(store.idempotencyToEventId.containsKey('fail-1'), isFalse);
    });

    test('exportSnapshot restoreSnapshot preserves balances', () {
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'bak-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 1000, 'cashboxId': cashA},
        ),
      );
      final snap = store.exportSnapshot();
      final restored = ZarAccountingLedgerStore(workspaceId: ws);
      restored.restoreSnapshot(snap);
      final capital = restored.requireRole(ZarAccountSystemRole.capital);
      expect(
        restored.accountBalanceToman(capital.accountId),
        BigInt.from(1000),
      );
      expect(restored.journals.length, store.journals.length);
      expect(restored.events.length, store.events.length);
    });

    test('journal-only reversal of opening cash is denied', () {
      // The previous expectation reversed this journal and required capital
      // to read 0 on the reversal date. Opening cash also posts a physical
      // TOMAN movement, so that GL-only reversal left the books split.
      final store = boot();
      final engine = ZarPostAccountingEvent(store);
      final open = engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'rev-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 500, 'cashboxId': cashA},
        ),
      );
      final original = open.journals.single;
      final capital = store.requireRole(ZarAccountSystemRole.capital);
      final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashA));
      final beforeRev = at.add(const Duration(days: 1));
      final revAt = at.add(const Duration(days: 5));

      expect(
        store.accountBalanceToman(capital.accountId, asOf: beforeRev),
        BigInt.from(500),
      );
      expect(
        () => engine.postJournalReversal(
          original: original,
          actorId: actor,
          effectiveAt: revAt,
          idempotencyKey: 'rev-1',
          reason: 'آزمون ابطال تاریخی',
        ),
        throwsA(isA<FormatException>()),
      );

      expect(store.journals.containsKey(original.journalId), isTrue);
      expect(
        store.journals.values.any((j) => j.reversesJournalId == original.journalId),
        isFalse,
      );
      expect(
        store.accountBalanceToman(capital.accountId, asOf: beforeRev),
        BigInt.from(500),
      );
      expect(
        store.accountBalanceToman(capital.accountId, asOf: revAt),
        BigInt.from(500),
      );
      expect(
        store.accountBalanceToman(cash.accountId, asOf: revAt),
        BigInt.from(500),
      );
      expect(
        store.cashboxQuantity(
          cashboxId: cashA,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '500',
      );
    });
  });

  group('local/server rule parity', () {
    test('balanced and unbalanced line rules match JS stub contract', () {
      // Mirrors server/tests/zar_accounting_validate_stub.js assertBalancedLines.
      BigInt sumDebit(List<ZarJournalLine> lines) =>
          lines.fold(BigInt.zero, (s, l) => s + l.debitToman);
      BigInt sumCredit(List<ZarJournalLine> lines) =>
          lines.fold(BigInt.zero, (s, l) => s + l.creditToman);

      final ok = [
        ZarJournalLine(
          lineId: '1',
          accountId: 'a',
          debitToman: BigInt.from(100),
          creditToman: BigInt.zero,
        ),
        ZarJournalLine(
          lineId: '2',
          accountId: 'b',
          debitToman: BigInt.zero,
          creditToman: BigInt.from(100),
        ),
      ];
      expect(sumDebit(ok), sumCredit(ok));

      expect(
        () => ZarJournalEntry(
          journalId: 'j',
          workspaceId: ws,
          eventId: 'e',
          documentNumber: 'N',
          effectiveAt: at,
          createdAt: at,
          periodId: 'p',
          status: ZarJournalStatus.posted,
          policyVersion: 'v',
          actorId: actor,
          lines: [
            ZarJournalLine(
              lineId: '1',
              accountId: 'a',
              debitToman: BigInt.from(100),
              creditToman: BigInt.zero,
            ),
            ZarJournalLine(
              lineId: '2',
              accountId: 'b',
              debitToman: BigInt.zero,
              creditToman: BigInt.from(90),
            ),
          ],
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-p3b';
  const actor = 'user-1';
  const cashA = 'cashbox-a';
  const cashB = 'cashbox-b';
  final day = DateTime.utc(2026, 6, 1, 12);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('vertical slice A–F: OAR, collection, deposit, payable, expense, transfer', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA, cashB], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);

    // A. Opening receivable 100 — not revenue
    final oar = live.postOpeningReceivable(
      personId: 'p1',
      amountToman: BigInt.from(100),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'oar-100',
    );
    expect(oar.journals.single.totalDebit, BigInt.from(100));
    final obl = oar.obligationsCreated.single.obligationId;

    // B. Collect 40 then 60
    live.postCollection(
      personId: 'p1',
      cashboxId: cashA,
      amountToman: BigInt.from(40),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      obligationId: obl,
      idempotencyKey: 'c40',
    );
    live.postCollection(
      personId: 'p1',
      cashboxId: cashA,
      amountToman: BigInt.from(60),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: obl,
      idempotencyKey: 'c60',
    );
    expect(db.personReceivableToman(ws, 'p1'), BigInt.zero);
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '100',
    );

    // C. Deposit 100 (liability, not collection)
    live.postDeposit(
      personId: 'p2',
      cashboxId: cashA,
      amountToman: BigInt.from(100),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      idempotencyKey: 'dep-100',
    );
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '200',
    );

    // D. Opening payable + payment (recognized AP)
    final oap = live.postOpeningPayable(
      personId: 'p3',
      amountToman: BigInt.from(80),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      idempotencyKey: 'oap-80',
    );
    live.postPayablePayment(
      personId: 'p3',
      cashboxId: cashA,
      amountToman: BigInt.from(80),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      obligationId: oap.obligationsCreated.single.obligationId,
      idempotencyKey: 'pay-80',
    );
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '120',
    );

    // E. Expense 100
    live.postExpense(
      cashboxId: cashA,
      amountToman: BigInt.from(100),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 6)),
      idempotencyKey: 'exp-100',
    );
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '20',
    );

    // F. Transfer 10 A→B
    live.postTransfer(
      fromCashboxId: cashA,
      toCashboxId: cashB,
      amountToman: BigInt.from(10),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 7)),
      idempotencyKey: 'xfer-10',
    );
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '10',
    );
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashB,
        assetIdentityKey: 'currency:TOMAN',
      ),
      '10',
    );

    // Dual-write illegal
    ZarAccountingFeatureFlags.legacyTradeWritersActive = true;
    expect(
      () => live.postExpense(
        cashboxId: cashA,
        amountToman: BigInt.one,
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    db.close();
  });

  test('buy trade: obligations only; delivery recognizes inventory+AP', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);

    // Seed cash for later AP payment.
    repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'open-cash',
        actorId: actor,
        economicType: ZarSettlementEconomicType.opening,
        effectiveAt: day,
        payload: {'amountToman': '1000000000', 'cashboxId': cashA},
      ),
    );

    final trade = live.postTradeAgreement(
      personId: 'p-gold',
      side: 'buy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      fineness: '750',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'buy-100g',
    );
    expect(trade.journals, isEmpty);
    expect(trade.obligationsCreated, hasLength(2));
    final goldObl = trade.obligationsCreated
        .firstWhere((o) => o.assetIdentity.key.startsWith('gold:'));
    final moneyObl = trade.obligationsCreated
        .firstWhere((o) => o.assetIdentity.key == 'currency:TOMAN');

    final dlv = live.postDelivery(
      obligationId: goldObl.obligationId,
      quantity: '40',
      cashboxId: cashA,
      actorId: actor,
      effectiveAt: day.add(const Duration(days: 1)),
      idempotencyKey: 'dlv-40',
    );
    expect(repo.memoryStore.obligations[goldObl.obligationId]!.remainingQuantity, '60');
    expect(dlv.journals, isNotEmpty);
    expect(
      db.cashboxQuantity(
        workspaceId: ws,
        cashboxId: cashA,
        assetIdentityKey: 'gold:750',
      ),
      '40',
    );
    // Executory money reduced by recognized portion; AP created for 400M.
    expect(
      repo.memoryStore.obligations[moneyObl.obligationId]!.remainingQuantity,
      '600000000',
    );
    final ap = dlv.obligationsCreated.singleWhere((o) => o.isRecognizedPayable);
    expect(ap.remainingQuantity, '400000000');

    live.postPayablePayment(
      personId: 'p-gold',
      cashboxId: cashA,
      amountToman: BigInt.from(300000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(days: 2)),
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-ap-300m',
    );
    expect(
      repo.memoryStore.obligations[ap.obligationId]!.remainingQuantity,
      '100000000',
    );
    db.close();
  });

  test('membership without financial grant cannot post', () {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrap(
      cashboxIds: const [cashA],
      actorId: actor,
      authorizeActorToPost: false,
    );
    expect(
      () => ZarCanonicalLiveWriter(repo).postExpense(
        cashboxId: cashA,
        amountToman: BigInt.from(1),
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    db.close();
  });

  test('reversal derives lines from original; client lines rejected', () {
    // A cash expense posts a physical TOMAN movement. The old expectation
    // reversed that journal alone and would have restored GL cash without
    // the cashbox. That reversal is now denied. Line derivation stays on an
    // independent manual journal, which has no movement.
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cashA], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
    live.postContribution(
      cashboxId: cashA,
      amountToman: BigInt.from(100),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'open-rev',
    );
    final expense = live.postExpense(
      cashboxId: cashA,
      amountToman: BigInt.from(50),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'exp-rev',
    );
    final engine = ZarPostAccountingEvent(repo.memoryStore);
    final cash = repo.memoryStore.requireRole(
      ZarAccountSystemRole.cashbox(cashA),
    );
    expect(
      () => engine.postJournalReversal(
        original: expense.journals.single,
        actorId: actor,
        effectiveAt: day.add(const Duration(days: 1)),
        idempotencyKey: 'rev-exp',
        reason: 'ابطال دفتری هزینه نقدی',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      repo.memoryStore.accountBalanceToman(cash.accountId),
      BigInt.from(50),
    );
    expect(
      repo.memoryStore.cashboxQuantity(
        cashboxId: cashA,
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '50',
    );

    final manual = live.postControlledManualJournal(
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      reason: 'سند مستقل',
      idempotencyKey: 'man-rev',
      lines: [
        {
          'accountRole': ZarAccountSystemRole.expenseOperating,
          'debitToman': '50',
        },
        {'accountId': 'acct-4900', 'creditToman': '50'},
      ],
    );
    final original = manual.journals.single;
    final rev = engine.postJournalReversal(
      original: original,
      actorId: actor,
      effectiveAt: day.add(const Duration(days: 1)),
      idempotencyKey: 'rev-1',
      reason: 'آزمون استخراج خطوط ابطال',
    );
    expect(rev.journals.single.reversesJournalId, original.journalId);
    expect(rev.movements, isEmpty);
    expect(
      () => engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'rev-bad',
          actorId: actor,
          economicType: ZarSettlementEconomicType.adjustment,
          effectiveAt: day.add(const Duration(days: 2)),
          payload: {
            'kind': 'journal_reversal',
            'reversesJournalId': original.journalId,
            'lines': original.lines.map((l) => l.toMap()).toList(),
          },
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    db.close();
  });
}

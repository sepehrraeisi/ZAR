import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Targeted counterexamples for P5 review findings 1–9.
void main() {
  const ws = 'ws-p5-corr';
  const actor = 'owner-1';
  const cash = 'cash-main';
  final day = DateTime.utc(2026, 8, 1, 12);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot({List<String> boxes = const [cash]}) {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: boxes, actorId: actor);
    return repo;
  }

  void injectJournal(
    ZarAccountingLedgerStore store, {
    required String eventId,
    required ZarSettlementEconomicType type,
    required List<ZarJournalLine> lines,
    required DateTime at,
    String sync = ZarAccountingLedgerStore.syncAcknowledged,
    String? memo,
  }) {
    store.events[eventId] = ZarAccountingEvent(
      eventId: eventId,
      workspaceId: ws,
      idempotencyKey: 'inj-$eventId',
      economicType: type,
      effectiveAt: at,
      createdAt: at,
      actorId: actor,
      payloadFingerprint: 'fp-$eventId',
    );
    store.eventSyncStatus[eventId] = sync;
    store.journals['j-$eventId'] = ZarJournalEntry(
      journalId: 'j-$eventId',
      workspaceId: ws,
      eventId: eventId,
      documentNumber: 'INJ-$eventId',
      effectiveAt: at,
      createdAt: at,
      periodId: store.openPeriod!.periodId,
      status: ZarJournalStatus.posted,
      policyVersion: store.policy.version,
      actorId: actor,
      lines: lines,
      memo: memo,
    );
  }

  group('1. confirmed vs provisional scopes', () {
    test('confirmed reports exclude provisional/rejected; operational includes provisional',
        () {
      final repo = boot();
      final store = repo.memoryStore;
      final cashAcct =
          store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;
      final capital =
          store.requireRole(ZarAccountSystemRole.capital).accountId;

      injectJournal(
        store,
        eventId: 'ack-1',
        type: ZarSettlementEconomicType.contribution,
        at: day,
        lines: [
          ZarJournalLine(
            lineId: 'l1',
            accountId: cashAcct,
            debitToman: BigInt.from(1000000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'l2',
            accountId: capital,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(1000000),
          ),
        ],
      );
      injectJournal(
        store,
        eventId: 'prov-1',
        type: ZarSettlementEconomicType.contribution,
        at: day.add(const Duration(hours: 1)),
        sync: ZarAccountingLedgerStore.syncProvisional,
        lines: [
          ZarJournalLine(
            lineId: 'l3',
            accountId: cashAcct,
            debitToman: BigInt.from(500000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'l4',
            accountId: capital,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(500000),
          ),
        ],
      );
      injectJournal(
        store,
        eventId: 'rej-1',
        type: ZarSettlementEconomicType.contribution,
        at: day.add(const Duration(hours: 2)),
        sync: ZarAccountingLedgerStore.syncRejected,
        lines: [
          ZarJournalLine(
            lineId: 'l5',
            accountId: cashAcct,
            debitToman: BigInt.from(200000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'l6',
            accountId: capital,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(200000),
          ),
        ],
      );
      // Missing sync status must not authorize.
      store.events['miss-1'] = ZarAccountingEvent(
        eventId: 'miss-1',
        workspaceId: ws,
        idempotencyKey: 'inj-miss-1',
        economicType: ZarSettlementEconomicType.contribution,
        effectiveAt: day.add(const Duration(hours: 3)),
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-miss',
      );
      store.journals['j-miss-1'] = ZarJournalEntry(
        journalId: 'j-miss-1',
        workspaceId: ws,
        eventId: 'miss-1',
        documentNumber: 'INJ-miss',
        effectiveAt: day.add(const Duration(hours: 3)),
        createdAt: day,
        periodId: store.openPeriod!.periodId,
        status: ZarJournalStatus.posted,
        policyVersion: store.policy.version,
        actorId: actor,
        lines: [
          ZarJournalLine(
            lineId: 'l7',
            accountId: cashAcct,
            debitToman: BigInt.from(100000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'l8',
            accountId: capital,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(100000),
          ),
        ],
      );

      expect(store.isDefinitiveEvent('prov-1'), isFalse);
      expect(store.isConfirmedEvent('ack-1'), isTrue);
      expect(store.isOperationalEvent('prov-1'), isTrue);
      expect(store.isOperationalEvent('rej-1'), isFalse);
      expect(store.isOperationalEvent('miss-1'), isFalse);

      final confirmed = ZarReportingEngine(store);
      final operational = ZarReportingEngine(
        store,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(
        store.accountBalanceToman(
          capital,
          scope: ZarAccountingEffectScope.confirmed,
        ),
        BigInt.from(1000000),
      );
      expect(
        store.accountBalanceToman(
          capital,
          scope: ZarAccountingEffectScope.operational,
        ),
        BigInt.from(1500000),
      );
      expect(
        confirmed.balanceSheet().completeness,
        ZarReportCompleteness.incomplete,
      );
      expect(
        operational.balanceSheet().completeness,
        ZarReportCompleteness.incomplete,
      );
      expect(confirmed.generalJournal().lines, isNotEmpty);
      expect(
        confirmed.generalJournal().lines.every(
          (l) => store.isConfirmedEvent(l.eventId),
        ),
        isTrue,
      );
    });
  });

  group('2. financial permissions', () {
    test('owner / restricted member / revoked / cross-workspace', () {
      final owner = ZarUserPermissionSnapshot.fromMembership(
        userId: 'u-owner',
        workspaceId: ws,
        expectedWorkspaceId: ws,
        role: 'owner',
        isActiveMember: true,
      );
      expect(owner.canViewSensitiveFinancial, isTrue);
      expect(owner.canViewProfessionalReports, isTrue);
      expect(owner.canManageMembers, isTrue);

      final member = ZarUserPermissionSnapshot.fromMembership(
        userId: 'u-mem',
        workspaceId: ws,
        expectedWorkspaceId: ws,
        role: 'member',
        isActiveMember: true,
      );
      expect(member.canViewSensitiveFinancial, isTrue);
      expect(member.canViewProfessionalReports, isFalse);
      expect(member.canPostManualJournal, isFalse);

      final revoked = ZarUserPermissionSnapshot.fromMembership(
        userId: 'u-rev',
        workspaceId: ws,
        expectedWorkspaceId: ws,
        role: 'member',
        isActiveMember: false,
      );
      expect(revoked.canViewSensitiveFinancial, isFalse);
      expect(revoked.canViewProfessionalReports, isFalse);

      final cross = ZarUserPermissionSnapshot.fromMembership(
        userId: 'u-x',
        workspaceId: 'other-ws',
        expectedWorkspaceId: ws,
        role: 'owner',
        isActiveMember: true,
      );
      expect(cross.canViewSensitiveFinancial, isFalse);
      expect(cross.canViewProfessionalReports, isFalse);
    });
  });

  group('3. balance sheet retained earnings + open P&L', () {
    test('capital 100M + RE 20M + unclosed profit 5M => equity 125M', () {
      final repo = boot();
      final store = repo.memoryStore;
      final cashAcct =
          store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;
      final capital =
          store.requireRole(ZarAccountSystemRole.capital).accountId;
      final re =
          store.requireRole(ZarAccountSystemRole.retainedEarnings).accountId;
      final revenue =
          store.requireRole(ZarAccountSystemRole.revenueSales).accountId;

      injectJournal(
        store,
        eventId: 'cap',
        type: ZarSettlementEconomicType.contribution,
        at: day,
        lines: [
          ZarJournalLine(
            lineId: 'c1',
            accountId: cashAcct,
            debitToman: BigInt.from(100000000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'c2',
            accountId: capital,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(100000000),
          ),
        ],
      );
      injectJournal(
        store,
        eventId: 're',
        type: ZarSettlementEconomicType.adjustment,
        at: day.add(const Duration(minutes: 1)),
        lines: [
          ZarJournalLine(
            lineId: 'r1',
            accountId: cashAcct,
            debitToman: BigInt.from(20000000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'r2',
            accountId: re,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(20000000),
          ),
        ],
      );
      injectJournal(
        store,
        eventId: 'pl',
        type: ZarSettlementEconomicType.delivery,
        at: day.add(const Duration(hours: 1)),
        memo: 'synthetic revenue;cogs:validZero',
        lines: [
          ZarJournalLine(
            lineId: 'p1',
            accountId: cashAcct,
            debitToman: BigInt.from(5000000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'p2',
            accountId: revenue,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(5000000),
          ),
        ],
      );
      store.audits.add(
        ZarAuditEvent(
          auditId: 'aud-pl',
          workspaceId: ws,
          eventId: 'pl',
          actorId: actor,
          action: 'post',
          at: day,
          detail: 'delivery;cogs:validZero',
        ),
      );

      final bs = ZarReportingEngine(store).balanceSheet();
      expect(bs.totalEquity, BigInt.from(125000000));
      expect(bs.totalAssets, BigInt.from(125000000));
      expect(bs.isBalanced, isTrue);
      expect(bs.completeness, ZarReportCompleteness.complete);
      expect(
        bs.equity.any((e) => e.code == 'PL' && e.balanceToman == BigInt.from(5000000)),
        isTrue,
      );
      expect(
        bs.equity.any((e) => e.code == '3300' && e.balanceToman == BigInt.from(20000000)),
        isTrue,
      );
    });
  });

  group('4. COGS completeness', () {
    test('matched / validZero stamp / missing / mismatch', () {
      final repo = boot();
      final store = repo.memoryStore;
      final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
      final rev = store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
      final cogs = store.requireRole(ZarAccountSystemRole.cogs).accountId;
      final inv = store.requireRole(ZarAccountSystemRole.inventoryGold).accountId;

      injectJournal(
        store,
        eventId: 'sale-ok',
        type: ZarSettlementEconomicType.delivery,
        at: day,
        lines: [
          ZarJournalLine(
            lineId: 'a1',
            accountId: cogs,
            debitToman: BigInt.from(3000000),
            creditToman: BigInt.zero,
          ),
          ZarJournalLine(
            lineId: 'a2',
            accountId: inv,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(3000000),
          ),
          ZarJournalLine(
            lineId: 'a3',
            accountId: ar,
            debitToman: BigInt.from(5000000),
            creditToman: BigInt.zero,
            personId: 'p1',
          ),
          ZarJournalLine(
            lineId: 'a4',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(5000000),
          ),
        ],
      );

      injectJournal(
        store,
        eventId: 'sale-zero',
        type: ZarSettlementEconomicType.delivery,
        at: day.add(const Duration(hours: 1)),
        memo: 'تحویل فروش;cogs:validZero',
        lines: [
          ZarJournalLine(
            lineId: 'b1',
            accountId: ar,
            debitToman: BigInt.from(1000000),
            creditToman: BigInt.zero,
            personId: 'p2',
          ),
          ZarJournalLine(
            lineId: 'b2',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(1000000),
          ),
        ],
      );
      store.audits.add(
        ZarAuditEvent(
          auditId: 'aud-z',
          workspaceId: ws,
          eventId: 'sale-zero',
          actorId: actor,
          action: 'post',
          at: day,
          detail: 'delivery;cogs:validZero',
        ),
      );

      injectJournal(
        store,
        eventId: 'sale-miss',
        type: ZarSettlementEconomicType.delivery,
        at: day.add(const Duration(hours: 2)),
        lines: [
          ZarJournalLine(
            lineId: 'c1',
            accountId: ar,
            debitToman: BigInt.from(2000000),
            creditToman: BigInt.zero,
            personId: 'p3',
          ),
          ZarJournalLine(
            lineId: 'c2',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(2000000),
          ),
        ],
      );

      injectJournal(
        store,
        eventId: 'sale-bad',
        type: ZarSettlementEconomicType.delivery,
        at: day.add(const Duration(hours: 3)),
        lines: [
          ZarJournalLine(
            lineId: 'd1',
            accountId: cogs,
            debitToman: BigInt.from(1000000),
            creditToman: BigInt.zero,
          ),
          ZarJournalLine(
            lineId: 'd2',
            accountId: inv,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(900000),
          ),
          ZarJournalLine(
            lineId: 'd3',
            accountId: ar,
            debitToman: BigInt.from(1500000),
            creditToman: BigInt.zero,
            personId: 'p4',
          ),
          ZarJournalLine(
            lineId: 'd4',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(1600000),
          ),
        ],
      );

      final pl = ZarReportingEngine(store).profitAndLoss();
      final byId = {for (final s in pl.cogsSales) s.eventId: s};
      expect(byId['sale-ok']!.status, ZarCogsSaleStatus.matched);
      expect(byId['sale-zero']!.status, ZarCogsSaleStatus.validZero);
      expect(byId['sale-miss']!.status, ZarCogsSaleStatus.missing);
      expect(byId['sale-bad']!.status, ZarCogsSaleStatus.missing);
      expect(pl.completeness, ZarReportCompleteness.incomplete);
      expect(pl.grossMarginPercent, isNull);
      expect(pl.note, contains('بهای تمام‌شده'));
    });

    test('sales return reduces revenue; COGS reversal not stuck at zero', () {
      final repo = boot();
      final store = repo.memoryStore;
      final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
      final rev = store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
      final cogs = store.requireRole(ZarAccountSystemRole.cogs).accountId;
      final inv = store.requireRole(ZarAccountSystemRole.inventoryGold).accountId;

      injectJournal(
        store,
        eventId: 'sale-r',
        type: ZarSettlementEconomicType.delivery,
        at: day,
        lines: [
          ZarJournalLine(
            lineId: 's1',
            accountId: cogs,
            debitToman: BigInt.from(4000000),
            creditToman: BigInt.zero,
          ),
          ZarJournalLine(
            lineId: 's2',
            accountId: inv,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(4000000),
          ),
          ZarJournalLine(
            lineId: 's3',
            accountId: ar,
            debitToman: BigInt.from(7000000),
            creditToman: BigInt.zero,
            personId: 'p1',
          ),
          ZarJournalLine(
            lineId: 's4',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(7000000),
          ),
        ],
      );
      injectJournal(
        store,
        eventId: 'ret-r',
        type: ZarSettlementEconomicType.adjustment,
        at: day.add(const Duration(hours: 2)),
        lines: [
          ZarJournalLine(
            lineId: 't1',
            accountId: rev,
            debitToman: BigInt.from(7000000),
            creditToman: BigInt.zero,
          ),
          ZarJournalLine(
            lineId: 't2',
            accountId: ar,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(7000000),
            personId: 'p1',
          ),
          ZarJournalLine(
            lineId: 't3',
            accountId: inv,
            debitToman: BigInt.from(4000000),
            creditToman: BigInt.zero,
          ),
          ZarJournalLine(
            lineId: 't4',
            accountId: cogs,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(4000000),
          ),
        ],
      );

      final pl = ZarReportingEngine(store).profitAndLoss();
      expect(pl.revenue, BigInt.from(7000000));
      expect(pl.returns, BigInt.from(7000000));
      expect(pl.netSales, BigInt.zero);
      expect(pl.cogs, BigInt.zero);
    });
  });

  group('5. market valuation', () {
    test('missing quote is partial/unavailable — no artificial market total', () {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'mkt-open',
      );
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'mkt-cash',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: day,
          payload: {'amountToman': '50000000', 'cashboxId': cash},
        ),
      );

      final capital = ZarCapitalReporting(repo.memoryStore);
      final none = capital.marketNetWorth(asOf: day, quotes: const []);
      expect(none.status, isNot(ZarMarketValuationStatus.complete));
      expect(none.marketNetWorthToman, BigInt.zero);
      expect(none.missingAssetKeys, contains('gold:750'));
      expect(none.bookValueSubtotalToman, isNotNull);

      final quoted = capital.marketNetWorth(
        asOf: day,
        quotes: [
          ZarMarketRateQuote(
            quoteId: 'q1',
            workspaceId: ws,
            assetIdentity: gold,
            unitPriceToman: BigInt.from(12000000),
            quotedAt: day,
            sourceKind: ZarMarketRateSourceKind.manual,
            unitLabel: 'g',
            fineness: '750',
            sourceLabel: 'test-manual',
          ),
        ],
      );
      expect(quoted.missingAssetKeys, isEmpty);
      expect(quoted.quotedAssets, isNotEmpty);
      expect(quoted.quotedAssets.single.fineness, '750');
      expect(quoted.quotedAssets.single.sourceKind, ZarMarketRateSourceKind.manual);
      expect(quoted.inventoryMarketToman, BigInt.from(120000000));
      // Artificial complete total only when status == complete.
      if (quoted.status == ZarMarketValuationStatus.complete) {
        expect(quoted.marketNetWorthToman, isNot(BigInt.zero));
      } else {
        // Book/inventory incompleteness must not invent a market total.
        expect(quoted.marketNetWorthToman, BigInt.zero);
        expect(quoted.bookValueSubtotalToman, isNotNull);
      }
    });
  });

  group('6. capital conversion', () {
    test('g750 / g999 / USD / IRR exact arithmetic; preserve TOMAN', () {
      const toman = 120000000;
      final eq = ZarGoldEquivalentCapital(
        sourceTomanBook: BigInt.from(toman),
        sourceTomanMarket: BigInt.from(toman),
        sourceTomanRegistered: BigInt.from(toman),
        quotes: ZarCapitalConversionQuotes(
          gold750TomanPerGram: BigInt.from(12000000),
          gold999TomanPerGram: BigInt.from(16000000),
          usdTomanPerUnit: BigInt.from(300000),
        ),
        completeness: ZarReportCompleteness.complete,
      );
      expect(eq.sourceTomanBook, BigInt.from(toman));
      expect(
        eq.display(unit: ZarGoldEquivalentDisplayUnit.g750, toman: eq.sourceTomanBook),
        '10',
      );
      expect(
        eq.display(unit: ZarGoldEquivalentDisplayUnit.g999, toman: eq.sourceTomanBook),
        '7.5',
      );
      expect(
        eq.display(unit: ZarGoldEquivalentDisplayUnit.usd, toman: eq.sourceTomanBook),
        '400',
      );
      expect(
        eq.display(unit: ZarGoldEquivalentDisplayUnit.rial, toman: eq.sourceTomanBook),
        '1200000000',
      );
      expect(
        eq.display(
          unit: ZarGoldEquivalentDisplayUnit.g750,
          toman: BigInt.from(-toman),
        ),
        startsWith('-'),
      );
      expect(
        ZarGoldEquivalentCapital(
          sourceTomanBook: BigInt.from(toman),
          sourceTomanMarket: BigInt.from(toman),
          sourceTomanRegistered: BigInt.from(toman),
          quotes: const ZarCapitalConversionQuotes(),
          completeness: ZarReportCompleteness.incomplete,
        ).display(
          unit: ZarGoldEquivalentDisplayUnit.g750,
          toman: BigInt.from(toman),
        ),
        'unavailable',
      );
    });
  });

  group('7. historical obligations', () {
    test('settlement after cutoff leaves historical receivable open', () {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '20',
        carryingCostToman: BigInt.from(200000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'hist-open',
      );
      final sell = w.postTradeAgreement(
        personId: 'cust-h',
        side: 'sell',
        asset: gold,
        quantity: '5',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't-hist',
        idempotencyKey: 'hist-trade',
      );
      final assetObl = sell.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      final cutoff = day.add(const Duration(hours: 2));
      w.postDelivery(
        obligationId: assetObl.obligationId,
        quantity: '5',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: cutoff,
        idempotencyKey: 'hist-dlv',
      );
      final arObl = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.personId == 'cust-h' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      expect(arObl.remainingQuantity, '80000000');

      w.postCollection(
        personId: 'cust-h',
        obligationId: arObl.obligationId,
        cashboxId: cash,
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: cutoff.add(const Duration(days: 1)),
        idempotencyKey: 'hist-col',
      );
      expect(
        repo.memoryStore.obligations[arObl.obligationId]!.remainingQuantity,
        '0',
      );
      expect(repo.memoryStore.obligationFulfilments, isNotEmpty);

      final sub = ZarReportingEngine(repo.memoryStore).subsidiaryLedger(
        asOf: cutoff,
      );
      final hist = sub.lines.where((l) => l.obligationId == arObl.obligationId);
      expect(hist, isNotEmpty);
      expect(hist.single.quantity, '80000000');
    });
  });

  group('8. owner capital + cash flow', () {
    test('opening cash excluded from financing; identity holds; drawings ok', () {
      final repo = boot(boxes: const [cash, 'cash-b']);
      final w = ZarCanonicalLiveWriter(repo);
      final openAt = day;
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'cf-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: openAt,
          payload: {'amountToman': '100000000', 'cashboxId': cash},
        ),
      );
      w.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: openAt.add(const Duration(hours: 2)),
        idempotencyKey: 'cf-cont',
      );
      w.postWithdrawal(
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: openAt.add(const Duration(hours: 3)),
        idempotencyKey: 'cf-draw',
      );

      final period = ZarReportPeriod(
        fromInclusive: openAt,
        toInclusive: openAt.add(const Duration(days: 1)),
        label: 'cf-corr',
      );
      final cf = ZarReportingEngine(repo.memoryStore).cashFlow(period: period);
      expect(
        cf.lines.any((l) => l.section == ZarCashFlowSection.openingBalance),
        isTrue,
      );
      expect(
        cf.lines
            .where((l) => l.section == ZarCashFlowSection.financing)
            .every((l) => l.economicType != ZarSettlementEconomicType.opening),
        isTrue,
      );
      expect(cf.openingCash + cf.netMovement, cf.closingCash);

      final own = ZarCapitalReporting(repo.memoryStore).ownerCapitalStatement();
      expect(own.contributionsToman, BigInt.from(20000000));
      expect(own.withdrawalsToman, BigInt.from(5000000));
    });
  });

  group('9. report models ready / hub honesty contract', () {
    test('engine exposes journal/GL/TB/inventory models used by P6', () {
      final repo = boot();
      wSeedMinimal(repo);
      final reports = ZarAccountingReports(repo.memoryStore);
      final period = ZarReportPeriod(
        fromInclusive: day.subtract(const Duration(days: 1)),
        toInclusive: day.add(const Duration(days: 1)),
        label: 'models',
      );
      expect(reports.generalJournal(period: period).lines, isNotEmpty);
      expect(reports.generalLedger(period: period).accounts, isNotEmpty);
      expect(reports.trialBalanceSixColumn(period: period).rows, isNotEmpty);
      expect(reports.subsidiaryLedger().completeness, isNotNull);
      expect(reports.inventoryValuation().rows, isNotEmpty);
      expect(reports.cashFlow(period: period).completeness, isNotNull);
    });
  });

  group('A1. confirmed AR ignores provisional fulfilments', () {
    test('confirmed AR 100M with pending collection 40M; operational 60M', () {
      final repo = boot();
      final store = repo.memoryStore;
      final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
      final rev = store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
      final cashAcct =
          store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;

      injectJournal(
        store,
        eventId: 'ar-open',
        type: ZarSettlementEconomicType.delivery,
        at: day,
        memo: 'ar seed;cogs:validZero',
        lines: [
          ZarJournalLine(
            lineId: 'ar1',
            accountId: ar,
            debitToman: BigInt.from(100000000),
            creditToman: BigInt.zero,
            personId: 'cust-ar',
          ),
          ZarJournalLine(
            lineId: 'ar2',
            accountId: rev,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(100000000),
          ),
        ],
      );
      store.audits.add(
        ZarAuditEvent(
          auditId: 'aud-ar',
          workspaceId: ws,
          eventId: 'ar-open',
          actorId: actor,
          action: 'post',
          at: day,
          detail: 'delivery;cogs:validZero',
        ),
      );
      final obl = ZarTradeObligation(
        obligationId: 'tob-ar-100',
        workspaceId: ws,
        eventId: 'ar-open',
        personId: 'cust-ar',
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '100000000',
        remainingQuantity: '60000000',
        openedAt: day,
        economicKind: ZarObligationEconomicKind.recognizedReceivable,
      );
      store.obligations[obl.obligationId] = obl;
      store.obligationFulfilments.add(
        ZarObligationFulfilment(
          fulfilmentId: 'ful-prov-40',
          obligationId: obl.obligationId,
          workspaceId: ws,
          eventId: 'col-prov',
          quantity: '40000000',
          at: day.add(const Duration(hours: 1)),
        ),
      );
      injectJournal(
        store,
        eventId: 'col-prov',
        type: ZarSettlementEconomicType.collection,
        at: day.add(const Duration(hours: 1)),
        sync: ZarAccountingLedgerStore.syncProvisional,
        lines: [
          ZarJournalLine(
            lineId: 'c1',
            accountId: cashAcct,
            debitToman: BigInt.from(40000000),
            creditToman: BigInt.zero,
            cashboxId: cash,
          ),
          ZarJournalLine(
            lineId: 'c2',
            accountId: ar,
            debitToman: BigInt.zero,
            creditToman: BigInt.from(40000000),
            personId: 'cust-ar',
          ),
        ],
      );

      final confirmed = ZarReportingEngine(store);
      final operational = ZarReportingEngine(
        store,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(
        store.accountBalanceToman(
          ar,
          scope: ZarAccountingEffectScope.confirmed,
        ),
        BigInt.from(100000000),
      );
      expect(
        store.accountBalanceToman(
          ar,
          scope: ZarAccountingEffectScope.operational,
        ),
        BigInt.from(60000000),
      );
      final confSub = confirmed.subsidiaryLedger();
      final opsSub = operational.subsidiaryLedger();
      expect(
        confSub.lines.singleWhere((l) => l.obligationId == obl.obligationId).quantity,
        '100000000',
      );
      expect(
        opsSub.lines.singleWhere((l) => l.obligationId == obl.obligationId).quantity,
        '60000000',
      );
    });
  });

  group('A2. off-sheet custody respects effect scope', () {
    test('provisional custody movement excluded from confirmed off-sheet', () {
      final repo = boot();
      final store = repo.memoryStore;
      final gold = ZarAssetIdentity.gold(fineness: '750');
      store.events['mov-ack'] = ZarAccountingEvent(
        eventId: 'mov-ack',
        workspaceId: ws,
        idempotencyKey: 'mov-ack',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-ack',
      );
      store.eventSyncStatus['mov-ack'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      store.events['mov-prov'] = ZarAccountingEvent(
        eventId: 'mov-prov',
        workspaceId: ws,
        idempotencyKey: 'mov-prov',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day.add(const Duration(hours: 1)),
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-prov',
      );
      store.eventSyncStatus['mov-prov'] =
          ZarAccountingLedgerStore.syncProvisional;
      store.movements['m1'] = ZarPhysicalAssetMovement(
        movementId: 'm1',
        workspaceId: ws,
        eventId: 'mov-ack',
        cashboxId: cash,
        assetIdentity: gold,
        quantityDelta: '10',
        ownership: ZarOwnershipKind.consignment,
        effectiveAt: day,
      );
      store.movements['m2'] = ZarPhysicalAssetMovement(
        movementId: 'm2',
        workspaceId: ws,
        eventId: 'mov-prov',
        cashboxId: cash,
        assetIdentity: gold,
        quantityDelta: '5',
        ownership: ZarOwnershipKind.consignment,
        effectiveAt: day.add(const Duration(hours: 1)),
      );

      final conf = ZarReportingEngine(store).balanceSheet();
      final ops = ZarReportingEngine(
        store,
        scope: ZarAccountingEffectScope.operational,
      ).balanceSheet();
      final confCustody = conf.offSheet
          .where((i) => i.kind == 'custodyPhysical' && i.assetKey == gold.key);
      final opsCustody = ops.offSheet
          .where((i) => i.kind == 'custodyPhysical' && i.assetKey == gold.key);
      expect(confCustody.single.quantity, '10');
      expect(opsCustody.single.quantity, '15');
    });
  });

  group('A3. market/gold-eq unavailable not replaced by book', () {
    test('partial market leaves gold-equivalent market unavailable', () {
      final repo = boot();
      final w = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      w.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'a3-open',
      );
      w.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'a3-cash',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: day,
          payload: {'amountToman': '50000000', 'cashboxId': cash},
        ),
      );
      final capital = ZarCapitalReporting(repo.memoryStore);
      final book = capital.bookEquity(asOf: day);
      final market = capital.marketNetWorth(asOf: day, quotes: const []);
      expect(market.status, isNot(ZarMarketValuationStatus.complete));
      expect(market.marketNetWorthToman, BigInt.zero);
      final eq = capital.goldEquivalent(
        book: book,
        market: market,
        registered: capital.ownerCapitalStatement(asOf: day),
        quotes: ZarCapitalConversionQuotes(
          gold750TomanPerGram: BigInt.from(12000000),
        ),
      );
      expect(eq.marketAvailable, isFalse);
      expect(eq.sourceTomanMarket, isNull);
      expect(eq.marketNetWorthGrams, 'unavailable');
      expect(eq.sourceTomanBook, book.bookEquityToman);
      expect(eq.bookEquityGrams, isNot('unavailable'));
    });
  });
}

void wSeedMinimal(ZarPersistentAccountingRepository repo) {
  const ws = 'ws-p5-corr';
  const actor = 'owner-1';
  const cash = 'cash-main';
  final day = DateTime.utc(2026, 8, 1, 12);
  ZarCanonicalLiveWriter(repo).postOpeningInventory(
    asset: ZarAssetIdentity.gold(fineness: '750'),
    quantity: '1',
    carryingCostToman: BigInt.from(1000000),
    cashboxId: cash,
    actorId: actor,
    effectiveAt: day,
    idempotencyKey: 'seed-inv',
  );
  repo.post(
    ZarPostAccountingCommand(
      workspaceId: ws,
      idempotencyKey: 'seed-cash',
      actorId: actor,
      economicType: ZarSettlementEconomicType.opening,
      effectiveAt: day,
      payload: {'amountToman': '1000000', 'cashboxId': cash},
    ),
  );
}

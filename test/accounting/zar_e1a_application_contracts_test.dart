import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/application/customer_operational_balance_projector.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_business_profile.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-A independent acceptance fixtures via application contracts.
/// Expected values are precomputed — not derived from the engine under test.
void main() {
  const ws = 'ws-e1a';
  const actor = 'owner-e1a';
  const cash = 'cash-e1a';
  final day = DateTime.utc(2026, 9, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  group('A. partial purchase via application contracts', () {
    test(
      'buy 100g/1B; receive 40g; pay 300M → inv 40, carry 400M, AP 100M, '
      'exec 600M, remain 700M, no profit',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final queries = const ZarFinancialQueries();
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final perms = ownerPerms();

        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-1',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-buy-100',
          idempotencyKey: 'e1a-a-trade',
        );
        expect(buy.allowed, isTrue);
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '40',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'e1a-a-dlv',
              )
              .allowed,
          isTrue,
        );
        expect(
          cmds
              .postPayment(
                permissions: perms,
                workspaceId: ws,
                personId: 'sup-1',
                cashboxId: cash,
                amountToman: BigInt.from(300000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 2)),
                idempotencyKey: 'e1a-a-pay',
              )
              .allowed,
          isTrue,
        );

        final pos = queries.projectPurchasePosition(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'sup-1',
          tradeId: 't-buy-100',
          asset: gold,
          cashboxId: cash,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
        );
        expect(pos.authority, ZarFinancialAuthorityKind.canonical);
        expect(pos.hasValue, isTrue);
        final p = pos.value!;
        expect(p.inventoryQuantity, '40');
        expect(p.carryingCostToman, BigInt.from(400000000));
        expect(p.recognizedPayableToman, BigInt.from(100000000));
        expect(p.unexecutedContractualToman, BigInt.from(600000000));
        expect(p.totalRemainingPaymentToman, BigInt.from(700000000));
        expect(p.periodProfitToman, BigInt.zero);
        expect(p.carryingCostIsCurrentLayer, isTrue);
      },
    );
  });

  group('B. confirmed vs operational receivable', () {
    test(
      'confirmed AR 100M + provisional collect 40M → conf 100 / ops 60; '
      'rejected does not reduce',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
        final rev =
            store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
        final cashAcct =
            store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;

        void inject({
          required String eventId,
          required String sync,
          required List<ZarJournalLine> lines,
          required ZarSettlementEconomicType type,
        }) {
          store.events[eventId] = ZarAccountingEvent(
            eventId: eventId,
            workspaceId: ws,
            idempotencyKey: eventId,
            economicType: type,
            effectiveAt: day,
            createdAt: day,
            actorId: actor,
            payloadFingerprint: 'fp-$eventId',
          );
          store.eventSyncStatus[eventId] = sync;
          store.journals['j-$eventId'] = ZarJournalEntry(
            journalId: 'j-$eventId',
            workspaceId: ws,
            eventId: eventId,
            documentNumber: 'D-$eventId',
            effectiveAt: day,
            createdAt: day,
            periodId: store.openPeriod!.periodId,
            status: ZarJournalStatus.posted,
            policyVersion: store.policy.version,
            actorId: actor,
            lines: lines,
          );
        }

        inject(
          eventId: 'ar-open',
          sync: ZarAccountingLedgerStore.syncAcknowledged,
          type: ZarSettlementEconomicType.delivery,
          lines: [
            ZarJournalLine(
              lineId: 'ar1',
              accountId: ar,
              debitToman: BigInt.from(100000000),
              creditToman: BigInt.zero,
              personId: 'cust-b',
            ),
            ZarJournalLine(
              lineId: 'ar2',
              accountId: rev,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(100000000),
            ),
          ],
        );
        inject(
          eventId: 'col-prov',
          sync: ZarAccountingLedgerStore.syncProvisional,
          type: ZarSettlementEconomicType.collection,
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
              personId: 'cust-b',
            ),
          ],
        );
        inject(
          eventId: 'col-rej',
          sync: ZarAccountingLedgerStore.syncRejected,
          type: ZarSettlementEconomicType.collection,
          lines: [
            ZarJournalLine(
              lineId: 'r1',
              accountId: cashAcct,
              debitToman: BigInt.from(10000000),
              creditToman: BigInt.zero,
              cashboxId: cash,
            ),
            ZarJournalLine(
              lineId: 'r2',
              accountId: ar,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(10000000),
              personId: 'cust-b',
            ),
          ],
        );

        final scopes = const ZarFinancialQueries().projectReceivableScopes(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'cust-b',
          permissions: ownerPerms(),
          workspaceId: ws,
          actorId: actor,
        );
        expect(scopes.authority, ZarFinancialAuthorityKind.canonical);
        expect(scopes.value!.confirmedToman, BigInt.from(100000000));
        expect(scopes.value!.operationalToman, BigInt.from(60000000));
      },
    );
  });

  group('C. foundation enabled but canonical unavailable', () {
    test('no legacy substitution; explicit unavailable; no fabricated profit',
        () {
      ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
      final queries = const ZarFinancialQueries();

      final cashRead = queries.projectCashbox(
        foundationEnabled: true,
        accountingRepo: null,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: 'main',
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(cashRead.authority, ZarFinancialAuthorityKind.unavailable);
      expect(cashRead.hasValue, isFalse);
      expect(cashRead.value, isNull);

      final summary = queries.getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: null,
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: ws,
        ),
        workspaceId: ws,
        actorId: actor,
        cashboxId: 'main',
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(summary.authority, ZarFinancialAuthorityKind.unavailable);
      expect(summary.value, isNull);
      expect(summary.reasonFa, isNotEmpty);

      final pos = queries.projectPurchasePosition(
        foundationEnabled: true,
        accountingRepo: null,
        personId: 'x',
        tradeId: 't',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
      );
      expect(pos.isUnavailable, isTrue);
      expect(pos.value, isNull);
    });
  });

  group('D. permissions via application commands', () {
    test(
      'unauthorized manual JE denied; cross-workspace denied; '
      'Simple/Pro does not elevate; bit alone ≠ full JE product',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final member = ZarUserPermissionSnapshot.fromMembership(
          userId: 'u-mem',
          workspaceId: ws,
          expectedWorkspaceId: ws,
          role: 'member',
          isActiveMember: true,
        );
        expect(member.canPostManualJournal, isFalse);

        final denied = ZarFinancialCommands.assertManualJournalAllowed(
          permissions: member,
          workspaceId: ws,
          actorId: 'u-mem',
          uiMode: ZarAccountingUiMode.professional,
          profile: ZarBusinessProfile.meltedGoldSimple(workspaceId: ws),
        );
        expect(denied.allowed, isFalse);
        expect(denied.denialCode, 'manual_journal_denied');

        final cross = ZarUserPermissionSnapshot.fromMembership(
          userId: 'u-x',
          workspaceId: 'other',
          expectedWorkspaceId: ws,
          role: 'owner',
          isActiveMember: true,
        );
        final crossGate = ZarFinancialCommands.assertWorkspaceAccess(
          permissions: cross,
          workspaceId: ws,
          actorId: 'u-x',
        );
        expect(crossGate.allowed, isFalse);
        expect(crossGate.denialCode, 'cross_workspace');

        final owner = ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: ws,
        );
        expect(owner.canPostManualJournal, isTrue);
        expect(
          ZarFinancialCommands.assertManualJournalAllowed(
            permissions: owner,
            workspaceId: ws,
            actorId: actor,
            uiMode: ZarAccountingUiMode.simple,
          ).allowed,
          isTrue,
        );

        final journals = repo.memoryStore.journals.values.toList();
        if (journals.isNotEmpty) {
          final result = cmds.postManualJournalReversal(
            permissions: member,
            workspaceId: ws,
            original: journals.first,
            actorId: 'u-mem',
            effectiveAt: day,
            idempotencyKey: 'e1a-d-denied',
            uiMode: ZarAccountingUiMode.professional,
          );
          expect(result.allowed, isFalse);
          expect(result.value, isNull);
        }
      },
    );

    test(
      'denied Quick Add / payment leave journals, movements, obligations, '
      'outbox unchanged',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final beforeJ = repo.memoryStore.journals.length;
        final beforeM = repo.memoryStore.movements.length;
        final beforeO = repo.memoryStore.obligations.length;
        final beforeF = repo.memoryStore.obligationFulfilments.length;

        final revoked = ZarUserPermissionSnapshot.fromMembership(
          userId: 'revoked',
          workspaceId: ws,
          expectedWorkspaceId: ws,
          role: 'member',
          isActiveMember: false,
        );
        final qa = cmds.postQuickAdd(
          permissions: revoked,
          workspaceId: ws,
          opsDocumentId: 'ops-denied',
          operation: 'فروش',
          assetLabel: 'طلا',
          personId: 'p1',
          amount: '1',
          currencyCode: null,
          goldFineness: '750',
          totalToman: BigInt.from(1000),
          cashboxId: cash,
          actorId: 'revoked',
          effectiveAt: day,
        );
        expect(qa.allowed, isFalse);

        final pay = cmds.postPayment(
          permissions: ZarUserPermissionSnapshot.denied('x'),
          workspaceId: ws,
          personId: 'p1',
          cashboxId: cash,
          amountToman: BigInt.from(1),
          actorId: 'x',
          effectiveAt: day,
          idempotencyKey: 'deny-pay',
        );
        expect(pay.allowed, isFalse);

        expect(repo.memoryStore.journals.length, beforeJ);
        expect(repo.memoryStore.movements.length, beforeM);
        expect(repo.memoryStore.obligations.length, beforeO);
        expect(repo.memoryStore.obligationFulfilments.length, beforeF);
      },
    );
  });

  group('E. scoped obligation reconstruction (shared domain)', () {
    void seedArOpen(ZarAccountingLedgerStore store, {required String personId}) {
      store.events['ar-open'] = ZarAccountingEvent(
        eventId: 'ar-open',
        workspaceId: ws,
        idempotencyKey: 'ar-open',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-ar',
      );
      store.eventSyncStatus['ar-open'] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }

    test(
      'AR100M + provisional collect40M via fulfilment history → '
      'confirmed100 / operational60; rejected/conflict/missing ignored',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedArOpen(store, personId: 'cust-e');

        final obl = ZarTradeObligation(
          obligationId: 'tob-ar-100',
          workspaceId: ws,
          eventId: 'ar-open',
          personId: 'cust-e',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '60000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[obl.obligationId] = obl;

        void addFul({
          required String id,
          required String eventId,
          required String sync,
          required String qty,
        }) {
          store.events[eventId] = ZarAccountingEvent(
            eventId: eventId,
            workspaceId: ws,
            idempotencyKey: eventId,
            economicType: ZarSettlementEconomicType.collection,
            effectiveAt: day.add(const Duration(hours: 1)),
            createdAt: day,
            actorId: actor,
            payloadFingerprint: 'fp-$eventId',
          );
          if (sync.isNotEmpty) {
            store.eventSyncStatus[eventId] = sync;
          }
          store.obligationFulfilments.add(
            ZarObligationFulfilment(
              fulfilmentId: id,
              obligationId: obl.obligationId,
              workspaceId: ws,
              eventId: eventId,
              quantity: qty,
              at: day.add(const Duration(hours: 1)),
            ),
          );
        }

        addFul(
          id: 'ful-prov',
          eventId: 'col-prov',
          sync: ZarAccountingLedgerStore.syncProvisional,
          qty: '40000000',
        );
        addFul(
          id: 'ful-rej',
          eventId: 'col-rej',
          sync: ZarAccountingLedgerStore.syncRejected,
          qty: '5000000',
        );
        addFul(
          id: 'ful-conf',
          eventId: 'col-conflict',
          sync: ZarAccountingLedgerStore.syncConflict,
          qty: '3000000',
        );
        addFul(
          id: 'ful-miss',
          eventId: 'col-missing',
          sync: '',
          qty: '2000000',
        );

        final conf = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
        );
        final ops = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(conf.remainingQuantity, '100000000');
        expect(ops.remainingQuantity, '60000000');
        expect(conf.completeness, ZarReportCompleteness.complete);
        expect(ops.completeness, ZarReportCompleteness.complete);

        final balConf = ZarCanonicalCustomerBalance().project(
          store: store,
          personId: 'cust-e',
          scope: ZarAccountingEffectScope.confirmed,
        );
        final balOps = ZarCanonicalCustomerBalance().project(
          store: store,
          personId: 'cust-e',
          scope: ZarAccountingEffectScope.operational,
        );
        BigInt tomanRecv(ZarCustomerOperationalBalance b) {
          var t = BigInt.zero;
          for (final bucket in b.receivableAssetBuckets) {
            if (bucket.currencyCode == 'TOMAN') {
              t += BigInt.parse(bucket.amount);
            }
          }
          return t;
        }

        expect(tomanRecv(balConf), BigInt.from(100000000));
        expect(tomanRecv(balOps), BigInt.from(60000000));
      },
    );

    test(
      'full provisional settlement keeps confirmed obligation open',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedArOpen(store, personId: 'cust-full');
        final obl = ZarTradeObligation(
          obligationId: 'tob-full',
          workspaceId: ws,
          eventId: 'ar-open',
          personId: 'cust-full',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '0',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
          closedAt: day.add(const Duration(hours: 2)),
        );
        store.obligations[obl.obligationId] = obl;
        store.events['col-full'] = ZarAccountingEvent(
          eventId: 'col-full',
          workspaceId: ws,
          idempotencyKey: 'col-full',
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: day.add(const Duration(hours: 2)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-full',
        );
        store.eventSyncStatus['col-full'] =
            ZarAccountingLedgerStore.syncProvisional;
        store.obligationFulfilments.add(
          ZarObligationFulfilment(
            fulfilmentId: 'ful-full',
            obligationId: obl.obligationId,
            workspaceId: ws,
            eventId: 'col-full',
            quantity: '100000000',
            at: day.add(const Duration(hours: 2)),
          ),
        );

        final conf = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
        );
        final ops = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(conf.isOpenForScope, isTrue);
        expect(conf.remainingQuantity, '100000000');
        expect(ops.isOpenForScope, isFalse);
        expect(ops.remainingQuantity, '0');
      },
    );

    test(
      'payable + asset-delivery scopes ignore provisional fulfilments',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        store.events['ap-open'] = ZarAccountingEvent(
          eventId: 'ap-open',
          workspaceId: ws,
          idempotencyKey: 'ap-open',
          economicType: ZarSettlementEconomicType.delivery,
          effectiveAt: day,
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-ap',
        );
        store.eventSyncStatus['ap-open'] =
            ZarAccountingLedgerStore.syncAcknowledged;
        store.events['gold-open'] = ZarAccountingEvent(
          eventId: 'gold-open',
          workspaceId: ws,
          idempotencyKey: 'gold-open',
          economicType: ZarSettlementEconomicType.tradeAgreement,
          effectiveAt: day,
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-gold',
        );
        store.eventSyncStatus['gold-open'] =
            ZarAccountingLedgerStore.syncAcknowledged;

        final pay = ZarTradeObligation(
          obligationId: 'tob-ap',
          workspaceId: ws,
          eventId: 'ap-open',
          personId: 'sup-e',
          direction: ZarObligationDirection.deliver,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '50000000',
          remainingQuantity: '30000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedPayable,
        );
        final gold = ZarTradeObligation(
          obligationId: 'tob-gold',
          workspaceId: ws,
          eventId: 'gold-open',
          personId: 'cust-gold',
          direction: ZarObligationDirection.deliver,
          assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
          originalQuantity: '10',
          remainingQuantity: '7',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.executoryTrade,
        );
        store.obligations[pay.obligationId] = pay;
        store.obligations[gold.obligationId] = gold;

        store.events['pay-prov'] = ZarAccountingEvent(
          eventId: 'pay-prov',
          workspaceId: ws,
          idempotencyKey: 'pay-prov',
          economicType: ZarSettlementEconomicType.payablePayment,
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-pay',
        );
        store.eventSyncStatus['pay-prov'] =
            ZarAccountingLedgerStore.syncProvisional;
        store.obligationFulfilments.add(
          ZarObligationFulfilment(
            fulfilmentId: 'ful-pay',
            obligationId: pay.obligationId,
            workspaceId: ws,
            eventId: 'pay-prov',
            quantity: '20000000',
            at: day.add(const Duration(hours: 1)),
          ),
        );

        store.events['dlv-prov'] = ZarAccountingEvent(
          eventId: 'dlv-prov',
          workspaceId: ws,
          idempotencyKey: 'dlv-prov',
          economicType: ZarSettlementEconomicType.delivery,
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-dlv',
        );
        store.eventSyncStatus['dlv-prov'] =
            ZarAccountingLedgerStore.syncProvisional;
        store.obligationFulfilments.add(
          ZarObligationFulfilment(
            fulfilmentId: 'ful-dlv',
            obligationId: gold.obligationId,
            workspaceId: ws,
            eventId: 'dlv-prov',
            quantity: '3',
            at: day.add(const Duration(hours: 1)),
          ),
        );

        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: pay,
            scope: ZarAccountingEffectScope.confirmed,
          ).remainingQuantity,
          '50000000',
        );
        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: pay,
            scope: ZarAccountingEffectScope.operational,
          ).remainingQuantity,
          '30000000',
        );
        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: gold,
            scope: ZarAccountingEffectScope.confirmed,
          ).remainingQuantity,
          '10',
        );
        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: gold,
            scope: ZarAccountingEffectScope.operational,
          ).remainingQuantity,
          '7',
        );
      },
    );

    test(
      'missing fulfilment history with mutated remaining → incomplete',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedArOpen(store, personId: 'cust-unsafe');
        final obl = ZarTradeObligation(
          obligationId: 'tob-unsafe',
          workspaceId: ws,
          eventId: 'ar-open',
          personId: 'cust-unsafe',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '60000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[obl.obligationId] = obl;

        final scoped = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(scoped.completeness, ZarReportCompleteness.incomplete);
        expect(scoped.isUnsafe, isTrue);
        expect(scoped.noteFa, isNotNull);

        final bal = ZarCanonicalCustomerBalance().project(
          store: store,
          personId: 'cust-unsafe',
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(bal.completeness, ZarReportCompleteness.incomplete);
      },
    );
  });

  group('F. financial summary correctness', () {
    test('missing AR/AP roles → null balances, not silent zero', () {
      final repo = boot();
      final store = repo.memoryStore;
      final toDrop = store.accounts.entries
          .where(
            (e) =>
                e.value.systemRole == ZarAccountSystemRole.arControl ||
                e.value.systemRole == ZarAccountSystemRole.apControl,
          )
          .map((e) => e.key)
          .toList();
      for (final id in toDrop) {
        store.accounts.remove(id);
      }
      expect(store.findRole(ZarAccountSystemRole.arControl), isNull);
      expect(store.findRole(ZarAccountSystemRole.apControl), isNull);

      final summary = const ZarFinancialQueries().getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(summary.authority, ZarFinancialAuthorityKind.canonical);
      expect(summary.value!.receivablesToman, isNull);
      expect(summary.value!.payablesToman, isNull);
      expect(
        summary.value!.completeness,
        ZarReportCompleteness.incomplete,
      );
    });

    test('permission denial on summary → unavailable, not zero summary', () {
      final repo = boot();
      final summary = const ZarFinancialQueries().getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: ZarUserPermissionSnapshot.denied('x'),
        workspaceId: ws,
        actorId: 'x',
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(summary.isUnavailable, isTrue);
      expect(summary.value, isNull);
    });
  });

  group('G. obligation asOf / exact decimal / incomplete history', () {
    test('obligation opened after asOf is excluded', () {
      final repo = boot();
      final store = repo.memoryStore;
      store.events['late'] = ZarAccountingEvent(
        eventId: 'late',
        workspaceId: ws,
        idempotencyKey: 'late',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day.add(const Duration(days: 2)),
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-late',
      );
      store.eventSyncStatus['late'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      final obl = ZarTradeObligation(
        obligationId: 'tob-late',
        workspaceId: ws,
        eventId: 'late',
        personId: 'p-late',
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '10.00',
        remainingQuantity: '10.00',
        openedAt: day.add(const Duration(days: 2)),
        economicKind: ZarObligationEconomicKind.recognizedReceivable,
      );
      store.obligations[obl.obligationId] = obl;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: obl,
        scope: ZarAccountingEffectScope.confirmed,
        asOf: day,
      );
      expect(scoped.remainingQuantity, '0');
      expect(scoped.completeness, ZarReportCompleteness.complete);
    });

    test('exact decimal 10 vs 10.0 is not treated as mutated', () {
      final repo = boot();
      final store = repo.memoryStore;
      store.events['eq'] = ZarAccountingEvent(
        eventId: 'eq',
        workspaceId: ws,
        idempotencyKey: 'eq',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-eq',
      );
      store.eventSyncStatus['eq'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      final obl = ZarTradeObligation(
        obligationId: 'tob-eq',
        workspaceId: ws,
        eventId: 'eq',
        personId: 'p-eq',
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '10',
        remainingQuantity: '10.0',
        openedAt: day,
        economicKind: ZarObligationEconomicKind.recognizedReceivable,
      );
      store.obligations[obl.obligationId] = obl;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: obl,
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(scoped.completeness, ZarReportCompleteness.complete);
      expect(ZarObligationScope.quantitiesEqual('10', '10.0'), isTrue);
    });

    test('workspace mismatch on obligation → incomplete', () {
      final repo = boot();
      final store = repo.memoryStore;
      store.events['xws'] = ZarAccountingEvent(
        eventId: 'xws',
        workspaceId: ws,
        idempotencyKey: 'xws',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-xws',
      );
      store.eventSyncStatus['xws'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      final obl = ZarTradeObligation(
        obligationId: 'tob-xws',
        workspaceId: 'other-ws',
        eventId: 'xws',
        personId: 'p',
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '1',
        remainingQuantity: '1',
        openedAt: day,
        economicKind: ZarObligationEconomicKind.recognizedReceivable,
      );
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: obl,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(scoped.isUnsafe, isTrue);
    });
  });

  group('J. fulfilment history integrity gate', () {
    void seedOpen(
      ZarAccountingLedgerStore store, {
      required String eventId,
    }) {
      store.events[eventId] = ZarAccountingEvent(
        eventId: eventId,
        workspaceId: ws,
        idempotencyKey: eventId,
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-$eventId',
      );
      store.eventSyncStatus[eventId] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }

    test(
      'partial fulfilment history (100→40 persisted, only 20 recorded) '
      '→ reconstructed 80 INCOMPLETE; asOf cutoff does not COMPLETE',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedOpen(store, eventId: 'ar-partial');
        final obl = ZarTradeObligation(
          obligationId: 'tob-partial',
          workspaceId: ws,
          eventId: 'ar-partial',
          personId: 'cust-partial',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '40000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[obl.obligationId] = obl;
        store.events['col-20'] = ZarAccountingEvent(
          eventId: 'col-20',
          workspaceId: ws,
          idempotencyKey: 'col-20',
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-20',
        );
        store.eventSyncStatus['col-20'] =
            ZarAccountingLedgerStore.syncAcknowledged;
        store.obligationFulfilments.add(
          ZarObligationFulfilment(
            fulfilmentId: 'ful-20',
            obligationId: obl.obligationId,
            workspaceId: ws,
            eventId: 'col-20',
            quantity: '20000000',
            at: day.add(const Duration(hours: 1)),
          ),
        );

        expect(
          ZarObligationScope.durableHistoryExplainsPersistedRemaining(
            store: store,
            obligation: obl,
          ),
          isFalse,
        );

        final scoped = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(scoped.remainingQuantity, '80000000');
        expect(scoped.completeness, ZarReportCompleteness.incomplete);
        expect(scoped.isUnsafe, isTrue);

        // Historical cutoff must not wash away persisted-state incompleteness.
        final asOfAfterPartial = day.add(const Duration(hours: 2));
        final historical = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
          asOf: asOfAfterPartial,
        );
        expect(historical.remainingQuantity, '80000000');
        expect(historical.completeness, ZarReportCompleteness.incomplete);

        final asOfBeforeFul = day;
        final beforeFul = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
          asOf: asOfBeforeFul,
        );
        // Scoped quantity may be original, but integrity stays incomplete.
        expect(beforeFul.remainingQuantity, '100000000');
        expect(beforeFul.completeness, ZarReportCompleteness.incomplete);

        final bal = ZarCanonicalCustomerBalance().project(
          store: store,
          personId: 'cust-partial',
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(bal.completeness, ZarReportCompleteness.incomplete);
      },
    );

    test(
      'closed obligation without fulfilment history → not historically '
      'confirmed zero',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedOpen(store, eventId: 'ar-closed');
        final closedAt = day.add(const Duration(hours: 3));
        final obl = ZarTradeObligation(
          obligationId: 'tob-closed',
          workspaceId: ws,
          eventId: 'ar-closed',
          personId: 'cust-closed',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '0',
          openedAt: day,
          closedAt: closedAt,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[obl.obligationId] = obl;

        final current = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(current.completeness, ZarReportCompleteness.incomplete);

        final historical = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
          asOf: closedAt.add(const Duration(minutes: 1)),
        );
        expect(historical.completeness, ZarReportCompleteness.incomplete);
        expect(historical.isUnsafe, isTrue);
        // Must not claim complete confirmed zero.
        expect(
          historical.completeness == ZarReportCompleteness.complete &&
              historical.remainingQuantity == '0',
          isFalse,
        );
      },
    );

    test(
      'multiple obligations for same person: one incomplete does not '
      'silently complete the person balance',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedOpen(store, eventId: 'ar-a');
        seedOpen(store, eventId: 'ar-b');
        final good = ZarTradeObligation(
          obligationId: 'tob-a',
          workspaceId: ws,
          eventId: 'ar-a',
          personId: 'cust-multi',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '50000000',
          remainingQuantity: '50000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        final bad = ZarTradeObligation(
          obligationId: 'tob-b',
          workspaceId: ws,
          eventId: 'ar-b',
          personId: 'cust-multi',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '40000000',
          openedAt: day,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[good.obligationId] = good;
        store.obligations[bad.obligationId] = bad;
        store.events['col-b20'] = ZarAccountingEvent(
          eventId: 'col-b20',
          workspaceId: ws,
          idempotencyKey: 'col-b20',
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-b20',
        );
        store.eventSyncStatus['col-b20'] =
            ZarAccountingLedgerStore.syncAcknowledged;
        store.obligationFulfilments.add(
          ZarObligationFulfilment(
            fulfilmentId: 'ful-b20',
            obligationId: bad.obligationId,
            workspaceId: ws,
            eventId: 'col-b20',
            quantity: '20000000',
            at: day.add(const Duration(hours: 1)),
          ),
        );

        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: good,
            scope: ZarAccountingEffectScope.confirmed,
          ).completeness,
          ZarReportCompleteness.complete,
        );
        expect(
          ZarObligationScope.remaining(
            store: store,
            obligation: bad,
            scope: ZarAccountingEffectScope.confirmed,
          ).completeness,
          ZarReportCompleteness.incomplete,
        );

        final bal = ZarCanonicalCustomerBalance().project(
          store: store,
          personId: 'cust-multi',
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(bal.completeness, ZarReportCompleteness.incomplete);
      },
    );

    test(
      'historical control reconstruction without obligation-specific '
      'evidence stays INCOMPLETE',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        seedOpen(store, eventId: 'ar-ctrl');
        final asOf = day.add(const Duration(hours: 2));
        final obl = ZarTradeObligation(
          obligationId: 'tob-ctrl',
          workspaceId: ws,
          eventId: 'ar-ctrl',
          personId: 'cust-ctrl',
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: '100000000',
          remainingQuantity: '0',
          openedAt: day,
          closedAt: asOf,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        );
        store.obligations[obl.obligationId] = obl;

        // Person AR control journals differ from unsafe fallback but are not
        // obligation-specific fulfilment evidence — must stay INCOMPLETE.
        final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
        final rev =
            store.requireRole(ZarAccountSystemRole.revenueSales).accountId;
        final cashAcct =
            store.requireRole(ZarAccountSystemRole.cashbox(cash)).accountId;
        store.journals['j-ar-ctrl'] = ZarJournalEntry(
          journalId: 'j-ar-ctrl',
          workspaceId: ws,
          eventId: 'ar-ctrl',
          documentNumber: 'D-ar-ctrl',
          effectiveAt: day,
          createdAt: day,
          periodId: store.openPeriod!.periodId,
          status: ZarJournalStatus.posted,
          policyVersion: store.policy.version,
          actorId: actor,
          lines: [
            ZarJournalLine(
              lineId: 'ar-open-d',
              accountId: ar,
              debitToman: BigInt.from(100000000),
              creditToman: BigInt.zero,
              personId: 'cust-ctrl',
            ),
            ZarJournalLine(
              lineId: 'ar-open-c',
              accountId: rev,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(100000000),
            ),
          ],
        );
        store.events['col-ctrl'] = ZarAccountingEvent(
          eventId: 'col-ctrl',
          workspaceId: ws,
          idempotencyKey: 'col-ctrl',
          economicType: ZarSettlementEconomicType.collection,
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          actorId: actor,
          payloadFingerprint: 'fp-col-ctrl',
        );
        store.eventSyncStatus['col-ctrl'] =
            ZarAccountingLedgerStore.syncAcknowledged;
        store.journals['j-col-ctrl'] = ZarJournalEntry(
          journalId: 'j-col-ctrl',
          workspaceId: ws,
          eventId: 'col-ctrl',
          documentNumber: 'D-col-ctrl',
          effectiveAt: day.add(const Duration(hours: 1)),
          createdAt: day,
          periodId: store.openPeriod!.periodId,
          status: ZarJournalStatus.posted,
          policyVersion: store.policy.version,
          actorId: actor,
          lines: [
            ZarJournalLine(
              lineId: 'col-d',
              accountId: cashAcct,
              debitToman: BigInt.from(40000000),
              creditToman: BigInt.zero,
              cashboxId: cash,
            ),
            ZarJournalLine(
              lineId: 'col-c',
              accountId: ar,
              debitToman: BigInt.zero,
              creditToman: BigInt.from(40000000),
              personId: 'cust-ctrl',
            ),
          ],
        );

        final scoped = ZarObligationScope.remaining(
          store: store,
          obligation: obl,
          scope: ZarAccountingEffectScope.confirmed,
          asOf: asOf,
        );
        // No fulfilment rows → confirmed historical remains incomplete at
        // original (not auto-confirmed zero).
        expect(scoped.completeness, ZarReportCompleteness.incomplete);
        expect(scoped.remainingQuantity, '100000000');

        final engine = ZarReportingEngine(
          store,
          scope: ZarAccountingEffectScope.confirmed,
        );
        final sub = engine.subsidiaryLedger(asOf: asOf);
        final line = sub.lines
            .where((l) => l.obligationId == obl.obligationId)
            .toList();
        expect(line, isNotEmpty);
        // Control recovers 60M (100−40) but must NOT claim COMPLETE.
        expect(line.single.quantity, '60000000');
        expect(sub.completeness, ZarReportCompleteness.incomplete);
      },
    );
  });

  group('H. permission binding closure', () {
    test('invalid role / missing actor / repo workspace mismatch denied', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final beforeJ = repo.memoryStore.journals.length;

      final badRole = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'admin',
        canPostManualJournal: true,
        canManageMembers: true,
        canViewSensitiveFinancial: true,
        canViewProfessionalReports: true,
      );
      expect(
        ZarFinancialPermissionGate.requireAccess(
          permissions: badRole,
          workspaceId: ws,
          actorId: actor,
        ).denialCode,
        'invalid_role',
      );

      expect(
        ZarFinancialPermissionGate.requireAccess(
          permissions: ownerPerms(),
          workspaceId: ws,
          actorId: '',
        ).denialCode,
        'missing_actor',
      );

      expect(
        ZarFinancialPermissionGate.requireAccess(
          permissions: ownerPerms(),
          workspaceId: ws,
          actorId: actor,
          repositoryWorkspaceId: 'other-ws',
        ).denialCode,
        'repo_workspace_mismatch',
      );

      final deniedPay = cmds.postPayment(
        permissions: badRole,
        workspaceId: ws,
        personId: 'p',
        cashboxId: cash,
        amountToman: BigInt.one,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'bad-role-pay',
      );
      expect(deniedPay.allowed, isFalse);
      expect(repo.memoryStore.journals.length, beforeJ);

      final deniedRead = const ZarFinancialQueries().projectCashbox(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: badRole,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(deniedRead.isUnavailable, isTrue);
      expect(deniedRead.value, isNull);
    });
  });

  group('I. gold quote selection', () {
    test('mithqal and future-dated quotes rejected; gram accepted', () {
      final asOf = day;
      final mithqal = ZarMarketRateQuote(
        quoteId: 'q-m',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
        unitPriceToman: BigInt.from(1000),
        quotedAt: asOf.subtract(const Duration(hours: 1)),
        sourceKind: ZarMarketRateSourceKind.manual,
        fineness: '750',
        unitLabel: 'mithqal',
      );
      final future = ZarMarketRateQuote(
        quoteId: 'q-f',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
        unitPriceToman: BigInt.from(2000),
        quotedAt: asOf.add(const Duration(days: 1)),
        sourceKind: ZarMarketRateSourceKind.manual,
        fineness: '750',
        unitLabel: 'g',
      );
      final good = ZarMarketRateQuote(
        quoteId: 'q-g',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.gold(fineness: '750'),
        unitPriceToman: BigInt.from(3000),
        quotedAt: asOf.subtract(const Duration(minutes: 5)),
        sourceKind: ZarMarketRateSourceKind.manual,
        fineness: '750',
        unitLabel: 'gram',
      );
      expect(
        ZarMarketQuoteSelection.selectGold750PerGram(
          quotes: [mithqal],
          asOf: asOf,
          workspaceId: ws,
        ).status,
        ZarMarketQuoteStatus.incompatibleUnit,
      );
      expect(
        ZarMarketQuoteSelection.selectGold750PerGram(
          quotes: [future],
          asOf: asOf,
          workspaceId: ws,
        ).status,
        ZarMarketQuoteStatus.futureDated,
      );
      final ok = ZarMarketQuoteSelection.selectGold750PerGram(
        quotes: [mithqal, future, good],
        asOf: asOf,
        workspaceId: ws,
      );
      expect(ok.isSelected, isTrue);
      expect(ok.unitPriceToman, BigInt.from(3000));
    });
  });

  group('K. balance-dependent command boundary', () {
    void seedIncompletePerson(
      ZarAccountingLedgerStore store, {
      required String personId,
    }) {
      store.events['ar-k'] = ZarAccountingEvent(
        eventId: 'ar-k',
        workspaceId: ws,
        idempotencyKey: 'ar-k',
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: day,
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-ar-k',
      );
      store.eventSyncStatus['ar-k'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      final obl = ZarTradeObligation(
        obligationId: 'tob-k',
        workspaceId: ws,
        eventId: 'ar-k',
        personId: personId,
        direction: ZarObligationDirection.receive,
        assetIdentity: ZarAssetIdentity.currency('TOMAN'),
        originalQuantity: '100000000',
        remainingQuantity: '40000000',
        openedAt: day,
        economicKind: ZarObligationEconomicKind.recognizedReceivable,
      );
      store.obligations[obl.obligationId] = obl;
      store.events['col-k20'] = ZarAccountingEvent(
        eventId: 'col-k20',
        workspaceId: ws,
        idempotencyKey: 'col-k20',
        economicType: ZarSettlementEconomicType.collection,
        effectiveAt: day.add(const Duration(hours: 1)),
        createdAt: day,
        actorId: actor,
        payloadFingerprint: 'fp-k20',
      );
      store.eventSyncStatus['col-k20'] =
          ZarAccountingLedgerStore.syncAcknowledged;
      store.obligationFulfilments.add(
        ZarObligationFulfilment(
          fulfilmentId: 'ful-k20',
          obligationId: obl.obligationId,
          workspaceId: ws,
          eventId: 'col-k20',
          quantity: '20000000',
          at: day.add(const Duration(hours: 1)),
        ),
      );
    }

    test(
      'incomplete person: collection / Quick Add settlement denied with '
      'zero mutations; independent buy without settlement still allowed',
      () {
        final repo = boot();
        final store = repo.memoryStore;
        const personId = 'cust-k';
        seedIncompletePerson(store, personId: personId);
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final perms = ownerPerms();

        final beforeJ = store.journals.length;
        final beforeM = store.movements.length;
        final beforeO = store.obligations.length;
        final beforeF = store.obligationFulfilments.length;
        final beforeEvents = store.events.length;

        final collect = cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: personId,
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          idempotencyKey: 'k-col-deny',
        );
        expect(collect.allowed, isFalse);
        expect(collect.denialCode, 'person_balance_incomplete');

        final qaSettle = cmds.postQuickAdd(
          permissions: perms,
          workspaceId: ws,
          opsDocumentId: 'qa-recv-deny',
          operation: 'دریافت',
          assetLabel: 'وجه نقد',
          personId: personId,
          amount: '1000000',
          currencyCode: 'TOMAN',
          goldFineness: null,
          totalToman: null,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          settledToman: BigInt.from(1000000),
          opsWriter: () => fail('opsWriter must not run on denial'),
        );
        expect(qaSettle.allowed, isFalse);
        expect(qaSettle.denialCode, 'person_balance_incomplete');

        final qaSaleSettled = cmds.postQuickAdd(
          permissions: perms,
          workspaceId: ws,
          opsDocumentId: 'qa-sale-settle-deny',
          operation: 'فروش',
          assetLabel: 'طلا',
          personId: personId,
          amount: '1',
          currencyCode: null,
          goldFineness: '750',
          totalToman: BigInt.from(10000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          deliveredQuantity: '1',
          settledToman: BigInt.from(10000000),
          opsWriter: () => fail('opsWriter must not run on denial'),
        );
        expect(qaSaleSettled.allowed, isFalse);
        expect(qaSaleSettled.denialCode, 'person_balance_incomplete');

        expect(store.journals.length, beforeJ);
        expect(store.movements.length, beforeM);
        expect(store.obligations.length, beforeO);
        expect(store.obligationFulfilments.length, beforeF);
        expect(store.events.length, beforeEvents);

        // Independent buy (no settlement amount) must not be blocked.
        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: personId,
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '2',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 4)),
          tradeId: 't-k-buy',
          idempotencyKey: 'k-buy-ok',
        );
        expect(buy.allowed, isTrue);
        expect(buy.value, isNotNull);
        expect(store.obligations.length, greaterThan(beforeO));
        expect(
          store.obligations.values.any(
            (o) =>
                o.personId == personId &&
                (o.linkedTradeId == 't-k-buy' ||
                    o.obligationId.contains('t-k-buy')),
          ),
          isTrue,
        );
      },
    );
  });

  group('authority matrix', () {
    test('production defaults resolve to legacy', () {
      ZarAccountingFeatureFlags.resetToSafeDefaults();
      expect(ZarAccountingFeatureFlags.foundationEnabled, isFalse);
      expect(
        ZarFinancialAuthority.fromFlags(canonicalReady: false),
        ZarFinancialAuthorityKind.legacy,
      );
      expect(
        ZarFinancialAuthority.fromFlags(canonicalReady: true),
        ZarFinancialAuthorityKind.legacy,
      );
    });
  });
}

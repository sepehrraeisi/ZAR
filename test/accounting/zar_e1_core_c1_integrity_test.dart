import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-C1 integrity fixtures via application contracts + persistent SQLite.
/// Expected amounts are independent (ACC-01/02/06/07/08/22/23/24 slice).
void main() {
  const ws = 'ws-c1';
  const actor = 'owner-c1';
  const cash = 'cash-c1';
  final day = DateTime.utc(2026, 10, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  Future<({ZarPersistentAccountingRepository repo, ZarAccountingSqlite db})>
      bootOutbox() async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return (repo: repo, db: db);
  }

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  int outboxPending(ZarAccountingSqlite db) => db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ).first['c'] as int;

  void seedCash(ZarFinancialCommands cmds, BigInt amount) {
    cmds.writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 1)),
      idempotencyKey: 'c1-cash-${amount.toString()}',
    );
  }

  ({
    int journals,
    int movements,
    int obligations,
    int fulfilments,
    int events,
    int outbox,
  }) snapshot(ZarPersistentAccountingRepository repo, ZarAccountingSqlite db) {
    final s = repo.memoryStore;
    return (
      journals: s.journals.length,
      movements: s.movements.length,
      obligations: s.obligations.length,
      fulfilments: s.obligationFulfilments.length,
      events: s.events.length,
      outbox: outboxPending(db),
    );
  }

  group('A. partial purchase (ACC-06/07)', () {
    test(
      'buy 100g/1B; receive 40g; pay 300M → inv40, carry400M, AP100M, '
      'exec600M, remain700M, profit0',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final queries = const ZarFinancialQueries();
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final perms = ownerPerms();
        seedCash(cmds, BigInt.from(2000000000));

        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-a',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c1-a',
          idempotencyKey: 'c1-a-trade',
        );
        expect(buy.allowed, isTrue);
        // ACC-01: every journal traces to an accounting event.
        for (final j in repo.memoryStore.journals.values) {
          expect(repo.memoryStore.events.containsKey(j.eventId), isTrue);
          final debit = j.lines.fold<BigInt>(
            BigInt.zero,
            (s, l) => s + l.debitToman,
          );
          final credit = j.lines.fold<BigInt>(
            BigInt.zero,
            (s, l) => s + l.creditToman,
          );
          expect(debit, credit); // ACC-02
        }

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
                idempotencyKey: 'c1-a-dlv',
              )
              .allowed,
          isTrue,
        );
        expect(
          cmds
              .postPayment(
                permissions: perms,
                workspaceId: ws,
                personId: 'sup-a',
                cashboxId: cash,
                amountToman: BigInt.from(300000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 2)),
                idempotencyKey: 'c1-a-pay',
              )
              .allowed,
          isTrue,
        );

        final pos = queries.projectPurchasePosition(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'sup-a',
          tradeId: 't-c1-a',
          asset: gold,
          cashboxId: cash,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
        );
        expect(pos.value!.inventoryQuantity, '40');
        expect(pos.value!.carryingCostToman, BigInt.from(400000000));
        expect(pos.value!.recognizedPayableToman, BigInt.from(100000000));
        expect(pos.value!.unexecutedContractualToman, BigInt.from(600000000));
        expect(pos.value!.totalRemainingPaymentToman, BigInt.from(700000000));
        expect(pos.value!.periodProfitToman, BigInt.zero);
      },
    );
  });

  group('B. prepay before delivery (ACC-07)', () {
    test(
      'prepay 300M → inv0, advance300M, no AP, remaining contractual 700M',
      () {
        final repo = boot();
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final queries = const ZarFinancialQueries();
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final perms = ownerPerms();
        seedCash(cmds, BigInt.from(2000000000));

        expect(
          cmds
              .postPurchaseAgreement(
                permissions: perms,
                workspaceId: ws,
                personId: 'sup-b',
                asset: gold,
                quantity: '100',
                amountToman: BigInt.from(1000000000),
                actorId: actor,
                effectiveAt: day,
                tradeId: 't-c1-b',
                idempotencyKey: 'c1-b-trade',
              )
              .allowed,
          isTrue,
        );
        expect(
          cmds
              .postSupplierPrepayment(
                permissions: perms,
                workspaceId: ws,
                personId: 'sup-b',
                cashboxId: cash,
                amountToman: BigInt.from(300000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 1)),
                tradeId: 't-c1-b',
                idempotencyKey: 'c1-b-prepay',
              )
              .allowed,
          isTrue,
        );

        expect(
          repo.memoryStore.obligations.values.where(
            (o) =>
                o.linkedTradeId == 't-c1-b' &&
                o.isRecognizedPayable &&
                o.isOpen,
          ),
          isEmpty,
        );
        final advance = repo.memoryStore.obligations.values.where(
          (o) =>
              o.linkedTradeId == 't-c1-b' &&
              o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
              o.isOpen,
        );
        expect(advance.single.remainingQuantity, '300000000');
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.supplierAdvances).accountId,
          ),
          BigInt.from(300000000),
        );

        final pos = queries.projectPurchasePosition(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'sup-b',
          tradeId: 't-c1-b',
          asset: gold,
          cashboxId: cash,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
        );
        expect(pos.value!.inventoryQuantity, '0');
        expect(pos.value!.recognizedPayableToman, BigInt.zero);
        expect(pos.value!.totalRemainingPaymentToman, BigInt.from(700000000));
      },
    );
  });

  group('C. confirmed vs operational receivable (ACC-23)', () {
    test(
      'AR100M + provisional collect40M → conf100 / ops60; rejected ignored',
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
        }) {
          store.events[eventId] = ZarAccountingEvent(
            eventId: eventId,
            workspaceId: ws,
            idempotencyKey: eventId,
            economicType: ZarSettlementEconomicType.collection,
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
        store.journals['j-ar-open'] = ZarJournalEntry(
          journalId: 'j-ar-open',
          workspaceId: ws,
          eventId: 'ar-open',
          documentNumber: 'D-ar',
          effectiveAt: day,
          createdAt: day,
          periodId: store.openPeriod!.periodId,
          status: ZarJournalStatus.posted,
          policyVersion: store.policy.version,
          actorId: actor,
          lines: [
            ZarJournalLine(
              lineId: 'ar1',
              accountId: ar,
              debitToman: BigInt.from(100000000),
              creditToman: BigInt.zero,
              personId: 'cust-c',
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
              personId: 'cust-c',
            ),
          ],
        );
        inject(
          eventId: 'col-rej',
          sync: ZarAccountingLedgerStore.syncRejected,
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
              personId: 'cust-c',
            ),
          ],
        );

        final scopes = const ZarFinancialQueries().projectReceivableScopes(
          foundationEnabled: true,
          accountingRepo: repo,
          personId: 'cust-c',
          permissions: ownerPerms(),
          workspaceId: ws,
          actorId: actor,
        );
        expect(scopes.value!.confirmedToman, BigInt.from(100000000));
        expect(scopes.value!.operationalToman, BigInt.from(60000000));
      },
    );
  });

  group('D. multi-obligation allocation (ACC-08)', () {
    test(
      'explicit obligationId only; over-alloc / foreign person / missing id rejected',
      () async {
        final bootPair = await bootOutbox();
        addTearDown(bootPair.db.close);
        final repo = bootPair.repo;
        final db = bootPair.db;
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final perms = ownerPerms();
        seedCash(cmds, BigInt.from(500000000));

        final live = cmds.writer;
        live.postOpeningInventory(
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '10',
          carryingCostToman: BigInt.from(100000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c1-d-oinv',
        );
        final s1 = live.postTradeAgreement(
          personId: 'cust-d',
          side: 'sell',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '2',
          amountToman: BigInt.from(40000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-c1-d1',
          idempotencyKey: 'c1-d-t1',
        );
        final s2 = live.postTradeAgreement(
          personId: 'cust-d',
          side: 'sell',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '2',
          amountToman: BigInt.from(60000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-c1-d2',
          idempotencyKey: 'c1-d-t2',
        );
        final g1 = s1.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        final g2 = s2.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        live.postDelivery(
          obligationId: g1.obligationId,
          quantity: '2',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          idempotencyKey: 'c1-d-dlv1',
        );
        live.postDelivery(
          obligationId: g2.obligationId,
          quantity: '2',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 4)),
          idempotencyKey: 'c1-d-dlv2',
        );
        final ars = repo.memoryStore.obligations.values
            .where(
              (o) =>
                  o.personId == 'cust-d' &&
                  o.isRecognizedReceivable &&
                  o.isOpen,
            )
            .toList();
        expect(ars.length, 2);
        final ar40 = ars.firstWhere((o) => o.remainingQuantity == '40000000');
        final ar60 = ars.firstWhere((o) => o.remainingQuantity == '60000000');

        final ambiguous = cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-d',
          cashboxId: cash,
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          idempotencyKey: 'c1-d-amb',
        );
        expect(ambiguous.allowed, isFalse);
        expect(ambiguous.denialCode, 'domain_rejected');

        expect(
          cmds
              .postCollection(
                permissions: perms,
                workspaceId: ws,
                personId: 'cust-d',
                cashboxId: cash,
                amountToman: BigInt.from(10000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 1)),
                obligationId: ar40.obligationId,
                idempotencyKey: 'c1-d-ok',
              )
              .allowed,
          isTrue,
        );
        expect(
          repo.memoryStore.obligations[ar40.obligationId]!.remainingQuantity,
          '30000000',
        );
        expect(
          repo.memoryStore.obligations[ar60.obligationId]!.remainingQuantity,
          '60000000',
        );

        final before = snapshot(repo, db);
        final over = cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-d',
          cashboxId: cash,
          amountToman: BigInt.from(999000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          obligationId: ar40.obligationId,
          idempotencyKey: 'c1-d-over',
        );
        expect(over.allowed, isFalse);
        final foreign = cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'other-person',
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          obligationId: ar60.obligationId,
          idempotencyKey: 'c1-d-foreign',
        );
        expect(foreign.allowed, isFalse);
        final after = snapshot(repo, db);
        expect(after, before);
      },
    );
  });

  group('E. physical ownership vs custody (ACC-06/22)', () {
    test('100g owned + 50g custody = 150 physical; owned remains 100', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final perms = ownerPerms();
      cmds.writer.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c1-e-oinv',
      );
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-e',
        asset: gold,
        quantity: '50',
        amountToman: BigInt.from(500000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't-c1-e',
        idempotencyKey: 'c1-e-trade',
      );
      final goldObl = buy.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      expect(
        cmds
            .postDelivery(
              permissions: perms,
              workspaceId: ws,
              obligationId: goldObl.obligationId,
              quantity: '50',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(hours: 2)),
              transferControl: false,
              idempotencyKey: 'c1-e-custody',
            )
            .allowed,
        isTrue,
      );

      final owned = repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: gold,
        ownershipFilter: ZarOwnershipKind.owned,
      );
      final physical = repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: gold,
      );
      expect(owned, '100');
      expect(physical, '150');

      final ownedRead = const ZarFinancialQueries().projectCashbox(
        foundationEnabled: true,
        accountingRepo: repo,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
        ownershipFilter: ZarOwnershipKind.owned,
      );
      final goldOwned = ownedRead.value!.balances
          .where((b) => b.key == 'gold:750')
          .single;
      expect(goldOwned.quantity, '100');
    });
  });

  group('F. denied writes leave SQLite + outbox unchanged (ACC-01/08)', () {
    test(
      'denied delivery / collection / payment: durable state + outbox frozen',
      () async {
        final pair = await bootOutbox();
        addTearDown(pair.db.close);
        final repo = pair.repo;
        final db = pair.db;
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final perms = ownerPerms();
        seedCash(cmds, BigInt.from(1000000000));
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-f',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c1-f',
          idempotencyKey: 'c1-f-trade',
        );
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        final before = snapshot(repo, db);

        final denyPerms = ZarUserPermissionSnapshot.denied('x');
        expect(
          cmds
              .postDelivery(
                permissions: denyPerms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '1',
                cashboxId: cash,
                actorId: 'x',
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'c1-f-dlv-deny',
              )
              .allowed,
          isFalse,
        );
        expect(
          cmds
              .postCollection(
                permissions: denyPerms,
                workspaceId: ws,
                personId: 'sup-f',
                cashboxId: cash,
                amountToman: BigInt.from(1),
                actorId: 'x',
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'c1-f-col-deny',
              )
              .allowed,
          isFalse,
        );
        expect(
          cmds
              .postPayment(
                permissions: denyPerms,
                workspaceId: ws,
                personId: 'sup-f',
                cashboxId: cash,
                amountToman: BigInt.from(1),
                actorId: 'x',
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'c1-f-pay-deny',
              )
              .allowed,
          isFalse,
        );

        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '999',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 2)),
                idempotencyKey: 'c1-f-over-dlv',
              )
              .allowed,
          isFalse,
        );

        final after = snapshot(repo, db);
        expect(after, before);

        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '4',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 3)),
                idempotencyKey: 'c1-f-ok-dlv',
              )
              .allowed,
          isTrue,
        );
        final repo2 = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repo2.bootstrap(
          cashboxIds: const [cash],
          actorId: actor,
          authorizeActorToPost: true,
        );
        expect(
          repo2.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: gold,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          '4',
        );
      },
    );
  });
}

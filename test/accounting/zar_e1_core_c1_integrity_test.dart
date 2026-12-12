import 'dart:convert';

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

  void seedCash(ZarFinancialCommands cmds, BigInt amount) {
    cmds.writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 1)),
      idempotencyKey: 'c1-cash-${amount.toString()}',
    );
  }

  /// Durable financial contents — not mere record counts.
  String durableFinancialJson(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    Object? outbox;
    if (ops is Map) {
      outbox = ops['syncOutbox'];
    }
    final slice = <String, Object?>{
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'fulfilments': full['fulfilments'],
      'costBasis': full['costBasis'],
      'receipts': full['receipts'],
      'syncOutbox': outbox,
    };
    return jsonEncode(slice);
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
          expect(debit, credit);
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

  group('B. prepay then partial delivery lifecycle (ACC-07)', () {
    test(
      'prepay 300M then receive 40g → inv40, carry400M, advance0, AP100M, '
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
          personId: 'sup-b',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c1-b',
          idempotencyKey: 'c1-b-trade',
        );
        expect(buy.allowed, isTrue);
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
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
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.supplierAdvances).accountId,
          ),
          BigInt.from(300000000),
        );

        final mid = queries.projectPurchasePosition(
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
        expect(mid.value!.inventoryQuantity, '0');
        expect(mid.value!.recognizedPayableToman, BigInt.zero);
        expect(mid.value!.totalRemainingPaymentToman, BigInt.from(700000000));

        final journalsBeforeDlv = repo.memoryStore.journals.length;
        final fulfilBefore = repo.memoryStore.obligationFulfilments.length;
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '40',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 2)),
                idempotencyKey: 'c1-b-dlv40',
              )
              .allowed,
          isTrue,
        );
        expect(repo.memoryStore.journals.length, greaterThan(journalsBeforeDlv));
        expect(
          repo.memoryStore.obligationFulfilments.length,
          greaterThan(fulfilBefore),
        );

        // Advance fully applied against recognized portion (400M); leftover AP 100M.
        final openAdvance = repo.memoryStore.obligations.values.where(
          (o) =>
              o.linkedTradeId == 't-c1-b' &&
              o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
              o.isOpen,
        );
        expect(openAdvance, isEmpty);
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.supplierAdvances).accountId,
          ),
          BigInt.zero,
        );
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.apControl).accountId,
          ),
          BigInt.from(100000000),
        );
        expect(
          repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: gold,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          '40',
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
        expect(pos.value!.inventoryQuantity, '40');
        expect(pos.value!.carryingCostToman, BigInt.from(400000000));
        expect(pos.value!.recognizedPayableToman, BigInt.from(100000000));
        expect(pos.value!.unexecutedContractualToman, BigInt.from(600000000));
        expect(pos.value!.totalRemainingPaymentToman, BigInt.from(700000000));
        expect(pos.value!.periodProfitToman, BigInt.zero);

        for (final j in repo.memoryStore.journals.values) {
          final debit = j.lines.fold<BigInt>(
            BigInt.zero,
            (s, l) => s + l.debitToman,
          );
          final credit = j.lines.fold<BigInt>(
            BigInt.zero,
            (s, l) => s + l.creditToman,
          );
          expect(debit, credit);
          expect(repo.memoryStore.events.containsKey(j.eventId), isTrue);
        }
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

  group('D. multi-obligation allocation + durable deny (ACC-08)', () {
    test(
      'explicit obligationId only; over/foreign/ambiguous leave SQLite contents equal',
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
                idempotencyKey: 'c1-d-amb',
              )
              .allowed,
          isFalse,
        );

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

        final before = durableFinancialJson(db);
        expect(
          cmds
              .postCollection(
                permissions: perms,
                workspaceId: ws,
                personId: 'cust-d',
                cashboxId: cash,
                amountToman: BigInt.from(999000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 2)),
                obligationId: ar40.obligationId,
                idempotencyKey: 'c1-d-over',
              )
              .allowed,
          isFalse,
        );
        expect(
          cmds
              .postCollection(
                permissions: perms,
                workspaceId: ws,
                personId: 'other-person',
                cashboxId: cash,
                amountToman: BigInt.from(1000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 2)),
                obligationId: ar60.obligationId,
                idempotencyKey: 'c1-d-foreign',
              )
              .allowed,
          isFalse,
        );
        // Conflicting replay of successful key with different amount.
        expect(
          cmds
              .postCollection(
                permissions: perms,
                workspaceId: ws,
                personId: 'cust-d',
                cashboxId: cash,
                amountToman: BigInt.from(20000000),
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 1)),
                obligationId: ar40.obligationId,
                idempotencyKey: 'c1-d-ok',
              )
              .allowed,
          isFalse,
        );
        expect(durableFinancialJson(db), before);

        // Identical idempotent replay: no additional durable effects.
        final replay = cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-d',
          cashboxId: cash,
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          obligationId: ar40.obligationId,
          idempotencyKey: 'c1-d-ok',
        );
        expect(replay.allowed, isTrue);
        expect(replay.value!.replayed, isTrue);
        expect(durableFinancialJson(db), before);
        expect(
          repo.memoryStore.obligations[ar40.obligationId]!.remainingQuantity,
          '30000000',
        );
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

      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: gold,
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '100',
      );
      expect(
        repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: gold),
        '150',
      );
    });
  });

  group('F. denied writes leave durable SQLite + outbox unchanged', () {
    test(
      'denied delivery/collection/payment/over; rehydrate; identical replay ok',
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
        final before = durableFinancialJson(db);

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
        expect(durableFinancialJson(db), before);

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
        final afterOk = durableFinancialJson(db);
        expect(afterOk, isNot(before));

        final identical = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '4',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          idempotencyKey: 'c1-f-ok-dlv',
        );
        expect(identical.allowed, isTrue);
        expect(identical.value!.replayed, isTrue);
        expect(durableFinancialJson(db), afterOk);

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
        expect(durableFinancialJson(db), afterOk);
      },
    );
  });

  group('G. direct delivery obligation integrity (ACC-01/08/24)', () {
    test('positive: delivery without settle still allowed on safe target', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final perms = ownerPerms();
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-g',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-c1-g',
        idempotencyKey: 'c1-g-trade',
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
              quantity: '3',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 'c1-g-dlv',
            )
            .allowed,
        isTrue,
      );
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: gold,
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '3',
      );
    });

    test(
      'negative: incomplete history / rejected opening deny delivery without settle',
      () async {
        final pair = await bootOutbox();
        addTearDown(pair.db.close);
        final repo = pair.repo;
        final db = pair.db;
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final perms = ownerPerms();
        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-g2',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c1-g2',
          idempotencyKey: 'c1-g2-trade',
        );
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );

        // Mutate remaining without fulfilment history → unsafe (gate reads memory).
        repo.memoryStore.obligations[goldObl.obligationId] =
            goldObl.copyWithRemaining('7');

        final beforeUnsafe = durableFinancialJson(db);
        final deniedUnsafe = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'c1-g2-unsafe',
        );
        expect(deniedUnsafe.allowed, isFalse);
        expect(deniedUnsafe.denialCode, 'obligation_history_incomplete');
        expect(durableFinancialJson(db), beforeUnsafe);

        // Restore open remaining, mark opening event rejected in memory.
        repo.memoryStore.obligations[goldObl.obligationId] =
            goldObl.copyWithRemaining(goldObl.originalQuantity);
        repo.memoryStore.eventSyncStatus[goldObl.eventId] =
            ZarAccountingLedgerStore.syncRejected;

        final beforeRej = durableFinancialJson(db);
        final deniedRej = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          idempotencyKey: 'c1-g2-rej',
        );
        expect(deniedRej.allowed, isFalse);
        expect(deniedRej.denialCode, 'obligation_event_ineligible');
        expect(durableFinancialJson(db), beforeRej);
      },
    );
  });
}

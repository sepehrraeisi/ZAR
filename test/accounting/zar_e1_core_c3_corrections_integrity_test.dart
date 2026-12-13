import 'dart:convert';

import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-C3 reversals, returns, corrections, period integrity.
/// ACC-09, ACC-10, ACC-11, ACC-18, ACC-19, TX-13.
/// Expected amounts are independent of the return implementation.
void main() {
  const ws = 'ws-c3';
  const actor = 'owner-c3';
  const cash = 'cash-c3';
  final day = DateTime.utc(2026, 6, 1, 20, 30);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot() {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return repo;
  }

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

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  String durableJson(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'fulfilments': full['fulfilments'],
      'costBasis': full['costBasis'],
      'receipts': full['receipts'],
      'audits': full['audits'],
      'syncOutbox': ops is Map ? ops['syncOutbox'] : null,
    });
  }

  String deliveryId({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot perms,
    required String obligationId,
    required String qty,
    required String key,
    required DateTime at,
  }) {
    final posted = cmds.postDelivery(
      permissions: perms,
      workspaceId: ws,
      obligationId: obligationId,
      quantity: qty,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at,
      idempotencyKey: key,
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    return posted.value!.event.eventId;
  }

  group('A–G corrections integrity', () {
    test('A sale return restores original 160M cost and 195M sales return', () async {
      final pair = await bootOutbox();
      final repo = pair.repo;
      final db = pair.db;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');

      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-a',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c3-a1',
          idempotencyKey: 'c3-a-b1',
        ).allowed,
        isTrue,
      );
      final buy1 = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-c3-a1' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy1.obligationId,
        qty: '100',
        key: 'c3-a-b1-dlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-a',
          asset: gold,
          quantity: '50',
          amountToman: BigInt.from(600000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 't-c3-a2',
          idempotencyKey: 'c3-a-b2',
        ).allowed,
        isTrue,
      );
      final buy2 = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-c3-a2' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy2.obligationId,
        qty: '50',
        key: 'c3-a-b2-dlv',
        at: day.add(const Duration(hours: 1, minutes: 1)),
      );
      final sell = cmds.postSaleAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'cust-a',
        asset: gold,
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 't-c3-a-s',
        idempotencyKey: 'c3-a-s',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sellObl = sell.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == gold.key,
      );
      final saleEvent = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sellObl.obligationId,
        qty: '30',
        key: 'c3-a-s-dlv',
        at: day.add(const Duration(hours: 2, minutes: 1)),
      );
      final beforeLayer = repo.memoryStore.costLayerForAsset(gold.key)!;
      final beforeQty = beforeLayer.remainingQuantity;
      final beforeCost = beforeLayer.carryingCostToman;

      final ret = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '15',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        reason: 'برگشت نصف فروش',
        idempotencyKey: 'c3-a-ret1',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      final journal = ret.value!.journals.single;
      final salesRet = repo.memoryStore.requireRole(
        ZarAccountSystemRole.salesReturns,
      );
      final cogs = repo.memoryStore.requireRole(ZarAccountSystemRole.cogs);
      final inv = repo.memoryStore.requireRole(ZarAccountSystemRole.inventoryGold);
      BigInt debit(String id) => journal.lines
          .where((l) => l.accountId == id)
          .fold(BigInt.zero, (s, l) => s + l.debitToman);
      BigInt credit(String id) => journal.lines
          .where((l) => l.accountId == id)
          .fold(BigInt.zero, (s, l) => s + l.creditToman);
      expect(debit(salesRet.accountId), BigInt.from(195000000));
      expect(credit(cogs.accountId), BigInt.from(160000000));
      expect(debit(inv.accountId), BigInt.from(160000000));
      expect(ret.value!.movements.single.quantityDelta, '15');
      expect(ret.value!.movements.single.assetIdentity.key, gold.key);
      final layer = repo.memoryStore.costLayerForAsset(gold.key)!;
      expect(
        ZarExactDecimal.parse(layer.remainingQuantity)
            .add(ZarExactDecimal.parseSigned('-$beforeQty'))
            .toString(),
        '15',
      );
      expect(layer.carryingCostToman - beforeCost, BigInt.from(160000000));
      final netGp = BigInt.from(390000000) -
          BigInt.from(195000000) -
          (BigInt.from(320000000) - BigInt.from(160000000));
      expect(netGp, BigInt.from(35000000));
      expect(journal.memo, contains('reason=برگشت نصف فروش'));
      expect(ret.value!.event.actorId, actor);
      expect(ret.value!.event.effectiveAt, day.add(const Duration(hours: 3)));
      expect(ret.value!.event.createdAt, isNot(ret.value!.event.effectiveAt));

      final beforeDeny = durableJson(db);
      final tooMuch = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '16',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 4)),
        reason: 'بیش از مانده',
        idempotencyKey: 'c3-a-over',
      );
      expect(tooMuch.allowed, isFalse);
      expect(durableJson(db), beforeDeny);

      final wrongPerson = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'other-person',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 4)),
        reason: 'شخص دیگر',
        idempotencyKey: 'c3-a-person',
      );
      expect(wrongPerson.allowed, isFalse);
      expect(durableJson(db), beforeDeny);

      final wrongAsset = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 4)),
        reason: 'دارایی دیگر',
        assetIdentityKey: 'gold:740',
        idempotencyKey: 'c3-a-asset',
      );
      expect(wrongAsset.allowed, isFalse);
      expect(durableJson(db), beforeDeny);

      final otherWs = cmds.postSaleReturn(
        permissions: ownerPerms(),
        workspaceId: 'ws-other',
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 4)),
        reason: 'فضای دیگر',
        idempotencyKey: 'c3-a-ws',
      );
      expect(otherWs.allowed, isFalse);
      expect(durableJson(db), beforeDeny);

      final early = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        reason: 'تاریخ گذشته',
        idempotencyKey: 'c3-a-back',
      );
      expect(early.allowed, isFalse);
      expect(durableJson(db), beforeDeny);

      final rest = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: saleEvent,
        personId: 'cust-a',
        quantity: '15',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 5)),
        reason: 'باقی فروش',
        idempotencyKey: 'c3-a-ret2',
      );
      expect(rest.allowed, isTrue, reason: rest.denialFa);
      expect(
        rest.value!.journals.single.lines
            .where((l) => l.accountId == salesRet.accountId)
            .single
            .debitToman,
        BigInt.from(195000000),
      );
      expect(
        rest.value!.journals.single.lines
            .where((l) => l.accountId == cogs.accountId)
            .single
            .creditToman,
        BigInt.from(160000000),
      );

      final backup = db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      restored.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      expect(
        restored.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        beforeCost + BigInt.from(320000000),
      );
    });

    test('B purchase return 20g restores 80g and 800M without revenue', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-b',
        asset: gold,
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-c3-b',
        idempotencyKey: 'c3-b',
      );
      expect(buy.allowed, isTrue);
      final obl = buy.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == gold.key,
      );
      final eventId = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: obl.obligationId,
        qty: '100',
        key: 'c3-b-dlv',
        at: day.add(const Duration(minutes: 1)),
      );
      final ret = cmds.postPurchaseReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: eventId,
        personId: 'sup-b',
        quantity: '20',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        reason: 'برگشت خرید',
        idempotencyKey: 'c3-b-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      final layer = repo.memoryStore.costLayerForAsset(gold.key)!;
      expect(layer.remainingQuantity, '80');
      expect(layer.carryingCostToman, BigInt.from(800000000));
      final ap = repo.memoryStore.requireRole(ZarAccountSystemRole.apControl);
      final revenue = repo.memoryStore.requireRole(ZarAccountSystemRole.revenueSales);
      final journal = ret.value!.journals.single;
      expect(
        journal.lines
            .where((l) => l.accountId == ap.accountId)
            .single
            .debitToman,
        BigInt.from(200000000),
      );
      expect(journal.lines.any((l) => l.accountId == revenue.accountId), isFalse);
      expect(ret.value!.movements.single.quantityDelta, '-20');
      final openAp = repo.memoryStore.obligations.values.where(
        (o) =>
            o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
            o.linkedTradeId == 't-c3-b' &&
            o.isOpen,
      );
      expect(
        openAp.single.remainingQuantity,
        '800000000',
      );
    });

    test('C cancel unfulfilled agreement keeps history and posts no P&L', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-c',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-c3-c',
        idempotencyKey: 'c3-c',
      );
      expect(buy.allowed, isTrue);
      final agreementId = buy.value!.event.eventId;
      final beforeMoves = repo.memoryStore.movements.length;
      final cancelled = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-c3-c',
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        reason: 'انصراف پیش از تحویل',
        idempotencyKey: 'c3-c-x',
      );
      expect(cancelled.allowed, isTrue, reason: cancelled.denialFa);
      expect(cancelled.value!.journals, isEmpty);
      expect(cancelled.value!.movements, isEmpty);
      expect(repo.memoryStore.movements.length, beforeMoves);
      expect(repo.memoryStore.events.containsKey(agreementId), isTrue);
      expect(
        repo.memoryStore.obligations.values
            .where((o) => o.linkedTradeId == 't-c3-c')
            .every((o) => !o.isOpen),
        isTrue,
      );
      final again = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-c3-c',
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'تکرار ابطال',
        idempotencyKey: 'c3-c-x2',
      );
      expect(again.allowed, isFalse);
    });

    test('D reversal keeps the original and nets to the corrected journal', () {
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final cmds = ZarFinancialCommands(writer: live);
      final perms = ownerPerms();
      final wrong = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'مبلغ نادرست',
        idempotencyKey: 'c3-d-wrong',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '50000000',
          },
          {'accountId': 'acct-4900', 'creditToman': '50000000'},
        ],
      );
      expect(wrong.allowed, isTrue, reason: wrong.denialFa);
      final original = wrong.value!.journals.single;
      final originalMap = original.toMap();
      final reversal = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: original,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'c3-d-rev',
        reason: 'اصلاح مبلغ',
      );
      expect(reversal.allowed, isTrue, reason: reversal.denialFa);
      expect(reversal.value!.journals.single.reversesJournalId, original.journalId);
      expect(repo.memoryStore.journals[original.journalId]!.toMap(), originalMap);
      expect(reversal.value!.movements, isEmpty);
      final replay = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: original,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'c3-d-rev',
        reason: 'اصلاح مبلغ',
      );
      expect(replay.allowed, isTrue);
      expect(replay.value!.replayed, isTrue);
      final duplicate = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: original,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'c3-d-rev2',
        reason: 'ابطال دوباره',
      );
      expect(duplicate.allowed, isFalse);
      final fixed = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        reason: 'مبلغ درست',
        idempotencyKey: 'c3-d-fix',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '80000000',
          },
          {'accountId': 'acct-4900', 'creditToman': '80000000'},
        ],
      );
      expect(fixed.allowed, isTrue, reason: fixed.denialFa);
      final expense = repo.memoryStore.requireRole(
        ZarAccountSystemRole.expenseOperating,
      );
      var net = BigInt.zero;
      for (final journal in repo.memoryStore.journals.values) {
        for (final line in journal.lines) {
          if (line.accountId != expense.accountId) continue;
          net += line.debitToman - line.creditToman;
        }
      }
      expect(net, BigInt.from(80000000));
    });

    test('E open period posts, locked and overlap deny, replay stays idempotent', () {
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final cmds = ZarFinancialCommands(writer: live);
      final perms = ownerPerms();
      final open = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'دوره باز',
        idempotencyKey: 'c3-e-open',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(open.allowed, isTrue, reason: open.denialFa);
      final store = repo.memoryStore;
      final current = store.openPeriod!;
      store.openPeriod = ZarAccountingOpenPeriod(
        periodId: current.periodId,
        workspaceId: current.workspaceId,
        label: current.label,
        startsAt: current.startsAt,
        endsAt: current.endsAt,
        locked: true,
      );
      final locked = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day.add(const Duration(days: 1)),
        reason: 'دوره قفل',
        idempotencyKey: 'c3-e-locked',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(locked.allowed, isFalse);
      final replay = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'دوره باز',
        idempotencyKey: 'c3-e-open',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(replay.allowed, isTrue);
      expect(replay.value!.replayed, isTrue);
      final conflict = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'متن دیگر',
        idempotencyKey: 'c3-e-open',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '2000',
          },
          {'accountId': 'acct-4900', 'creditToman': '2000'},
        ],
      );
      expect(conflict.allowed, isFalse);

      store.periods
        ..clear()
        ..add(
          ZarAccountingOpenPeriod(
            periodId: 'p-locked',
            workspaceId: ws,
            label: 'قفل‌شده',
            startsAt: DateTime.utc(2026, 1, 1),
            endsAt: DateTime.utc(2026, 6, 30),
            locked: true,
          ),
        )
        ..add(
          ZarAccountingOpenPeriod(
            periodId: 'p-next',
            workspaceId: ws,
            label: 'باز بعدی',
            startsAt: DateTime.utc(2026, 7, 1),
            endsAt: DateTime.utc(2026, 12, 31),
          ),
        );
      expect(
        cmds.postManualJournalReversal(
          permissions: perms,
          workspaceId: ws,
          original: open.value!.journals.single,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c3-e-rev-locked',
          reason: 'داخل دوره قفل',
        ).allowed,
        isFalse,
      );
      final laterRev = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: open.value!.journals.single,
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 8, 1),
        idempotencyKey: 'c3-e-rev-open',
        reason: 'در دوره باز بعدی',
      );
      expect(laterRev.allowed, isTrue, reason: laterRev.denialFa);
      expect(
        repo.memoryStore.journals[open.value!.journals.single.journalId]!.status,
        ZarJournalStatus.posted,
      );

      store.periods
        ..clear()
        ..add(
          ZarAccountingOpenPeriod(
            periodId: 'p-a',
            workspaceId: ws,
            label: 'نیمه اول',
            startsAt: DateTime.utc(2026, 1, 1),
            endsAt: DateTime.utc(2026, 8, 1),
            locked: false,
          ),
        )
        ..add(
          ZarAccountingOpenPeriod(
            periodId: 'p-b',
            workspaceId: ws,
            label: 'همپوشان',
            startsAt: DateTime.utc(2026, 6, 1),
            endsAt: DateTime.utc(2026, 12, 31),
          ),
        );
      final overlap = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 7, 1),
        reason: 'همپوشانی',
        idempotencyKey: 'c3-e-over',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(overlap.allowed, isFalse);

      store.periods
        ..clear()
        ..add(
          ZarAccountingOpenPeriod(
            periodId: 'p-only',
            workspaceId: ws,
            label: 'محدود',
            startsAt: DateTime.utc(2026, 7, 1),
            endsAt: DateTime.utc(2026, 7, 31),
          ),
        );
      final uncovered = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: DateTime.utc(2026, 8, 2),
        reason: 'خارج از دوره',
        idempotencyKey: 'c3-e-out',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(uncovered.allowed, isFalse);
    });

    test('F manual journal is balanced and cannot touch subledgers or roles', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final ok = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'انتقال هزینه',
        idempotencyKey: 'c3-f-ok',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '2500',
          },
          {'accountId': 'acct-4900', 'creditToman': '2500'},
        ],
      );
      expect(ok.allowed, isTrue, reason: ok.denialFa);
      final member = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canViewSensitiveFinancial: false,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewProfessionalReports: false,
      );
      expect(
        cmds.postControlledManualJournal(
          permissions: member,
          workspaceId: ws,
          actorId: actor,
          effectiveAt: day,
          reason: 'بدون مجوز',
          idempotencyKey: 'c3-f-deny',
          lines: [
            {
              'accountRole': ZarAccountSystemRole.expenseOperating,
              'debitToman': '2500',
            },
            {'accountId': 'acct-4900', 'creditToman': '2500'},
          ],
        ).allowed,
        isFalse,
      );
      expect(
        cmds.postControlledManualJournal(
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          effectiveAt: day,
          reason: 'نامتوازن',
          idempotencyKey: 'c3-f-bad',
          lines: [
            {
              'accountRole': ZarAccountSystemRole.expenseOperating,
              'debitToman': '2500',
            },
            {'accountId': 'acct-4900', 'creditToman': '2400'},
          ],
        ).allowed,
        isFalse,
      );
      expect(
        cmds.postControlledManualJournal(
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          effectiveAt: day,
          reason: 'دور زدن موجودی',
          idempotencyKey: 'c3-f-inv',
          lines: [
            {
              'accountRole': ZarAccountSystemRole.inventoryGold,
              'debitToman': '2500',
            },
            {'accountId': 'acct-4900', 'creditToman': '2500'},
          ],
        ).allowed,
        isFalse,
      );
      final expense = repo.memoryStore.requireRole(
        ZarAccountSystemRole.expenseOperating,
      );
      final renamed = ZarAccount(
        accountId: expense.accountId,
        workspaceId: expense.workspaceId,
        code: expense.code,
        name: 'هزینه با نام تازه',
        accountType: expense.accountType,
        normalBalance: expense.normalBalance,
        parentAccountId: expense.parentAccountId,
        controlAccount: expense.controlAccount,
        systemRole: expense.systemRole,
        postingAllowed: expense.postingAllowed,
        active: expense.active,
      );
      repo.memoryStore.accounts[expense.accountId] = renamed;
      final afterRename = cmds.postControlledManualJournal(
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        reason: 'بعد از تغییر نام',
        idempotencyKey: 'c3-f-rename',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '3000',
          },
          {'accountId': 'acct-4900', 'creditToman': '3000'},
        ],
      );
      expect(afterRename.allowed, isTrue, reason: afterRename.denialFa);
      expect(
        afterRename.value!.journals.single.lines.any(
          (l) => l.accountId == expense.accountId,
        ),
        isTrue,
      );
      expect(repo.memoryStore.journals[ok.value!.journals.single.journalId], isNotNull);
      repo.memoryStore.accounts[expense.accountId] = ZarAccount(
        accountId: renamed.accountId,
        workspaceId: renamed.workspaceId,
        code: renamed.code,
        name: renamed.name,
        accountType: renamed.accountType,
        normalBalance: renamed.normalBalance,
        parentAccountId: renamed.parentAccountId,
        controlAccount: renamed.controlAccount,
        systemRole: renamed.systemRole,
        postingAllowed: renamed.postingAllowed,
        active: false,
      );
      expect(
        cmds.postControlledManualJournal(
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          reason: 'حساب غیرفعال',
          idempotencyKey: 'c3-f-off',
          lines: [
            {
              'accountRole': ZarAccountSystemRole.expenseOperating,
              'debitToman': '3000',
            },
            {'accountId': 'acct-4900', 'creditToman': '3000'},
          ],
        ).allowed,
        isFalse,
      );
      expect(
        repo.memoryStore.journals.containsKey(ok.value!.journals.single.journalId),
        isTrue,
      );
    });

    test('G effectiveAt stays the Tehran UTC instant and is not createdAt', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final posted = cmds.postControlledManualJournal(
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'ساعت تهران',
        idempotencyKey: 'c3-g',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '1000',
          },
          {'accountId': 'acct-4900', 'creditToman': '1000'},
        ],
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final event = posted.value!.event;
      expect(event.effectiveAt, DateTime.utc(2026, 6, 1, 20, 30));
      expect(event.createdAt.isAfter(event.effectiveAt), isTrue);
      expect(event.workspaceId, ws);
      expect(event.actorId, actor);
    });
  });

  group('C3 bounded integrity gate', () {
    test('mixed WAC purchase return cannot leave zero qty and residual carrying', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final db = pair.db;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');

      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-mix',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-mix-1',
          idempotencyKey: 'c3g-b1',
        ).allowed,
        isTrue,
      );
      final buy1 = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-mix-1' && o.assetIdentity.key == gold.key,
      );
      final firstDelivery = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy1.obligationId,
        qty: '100',
        key: 'c3g-b1-dlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-mix',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(2000000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-mix-2',
          idempotencyKey: 'c3g-b2',
        ).allowed,
        isTrue,
      );
      final buy2 = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-mix-2' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy2.obligationId,
        qty: '100',
        key: 'c3g-b2-dlv',
        at: day.add(const Duration(minutes: 3)),
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-mix',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(2000000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 4)),
          tradeId: 't-mix-s',
          idempotencyKey: 'c3g-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-mix-s' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '100',
        key: 'c3g-s-dlv',
        at: day.add(const Duration(minutes: 5)),
      );
      final layer = repo.memoryStore.costLayerForAsset(gold.key)!;
      expect(layer.remainingQuantity, '100');
      expect(layer.carryingCostToman, BigInt.from(1500000000));

      final before = durableJson(db);
      final returned = cmds.postPurchaseReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: firstDelivery,
        personId: 'sup-mix',
        quantity: '100',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'برگشت خرید اول از استخر مخلوط',
        idempotencyKey: 'c3g-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(db), before);
      expect(
        repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        BigInt.from(1500000000),
      );
      expect(repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity, '100');

      final backup = db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      restored.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      expect(
        restored.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        BigInt.from(1500000000),
      );
      expect(
        restored.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity,
        '100',
      );
    });

    test('GL-only reversal of a delivered sale or its return is denied', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final writer = ZarCanonicalLiveWriter(repo);
      writer.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3g-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-gl',
          asset: gold,
          quantity: '4',
          amountToman: BigInt.from(80000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-gl',
          idempotencyKey: 'c3g-gl-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-gl' && o.assetIdentity.key == gold.key,
      );
      final delivered = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: sold.obligationId,
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3g-gl-dlv',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      final before = durableJson(pair.db);
      final reversed = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: delivered.value!.journals.single,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'c3g-gl-rev',
        reason: 'ابطال دفتری فروش تحویل‌شده',
      );
      expect(reversed.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(repo.memoryStore.movements, isNotEmpty);

      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered.value!.event.eventId,
        personId: 'cust-gl',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت کامل',
        idempotencyKey: 'c3g-gl-ret',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);
      final afterReturn = durableJson(pair.db);
      final reverseReturn = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: returned.value!.journals.single,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'c3g-gl-ret-rev',
        reason: 'ابطال دفتری برگشت',
      );
      expect(reverseReturn.allowed, isFalse);
      expect(durableJson(pair.db), afterReturn);
    });

    test('rejected conflict or missing delivery cannot be returned', () async {
      Future<void> deny(String? status) async {
        final pair = await bootOutbox();
        addTearDown(pair.db.close);
        final repo = pair.repo;
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final perms = ownerPerms();
        final gold = ZarAssetIdentity.gold(fineness: '750');
        expect(
          cmds.postPurchaseAgreement(
            permissions: perms,
            workspaceId: ws,
            personId: 'sup-st',
            asset: gold,
            quantity: '10',
            amountToman: BigInt.from(100000000),
            actorId: actor,
            effectiveAt: day,
            tradeId: 't-st-$status',
            idempotencyKey: 'c3g-st-$status',
          ).allowed,
          isTrue,
        );
        final buy = repo.memoryStore.obligations.values.firstWhere(
          (o) => o.linkedTradeId == 't-st-$status' && o.assetIdentity.key == gold.key,
        );
        final delivered = deliveryId(
          cmds: cmds,
          perms: perms,
          obligationId: buy.obligationId,
          qty: '10',
          key: 'c3g-st-$status-dlv',
          at: day.add(const Duration(minutes: 1)),
        );
        if (status == null) {
          repo.memoryStore.eventSyncStatus.remove(delivered);
        } else {
          repo.memoryStore.eventSyncStatus[delivered] = status;
        }
        final before = durableJson(pair.db);
        final returned = cmds.postPurchaseReturn(
          permissions: perms,
          workspaceId: ws,
          originalEventId: delivered,
          personId: 'sup-st',
          quantity: '2',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          reason: 'برگشت وضعیت نامعتبر',
          idempotencyKey: 'c3g-st-$status-ret',
        );
        expect(returned.allowed, isFalse);
        expect(durableJson(pair.db), before);
      }

      await deny(ZarAccountingLedgerStore.syncRejected);
      await deny(ZarAccountingLedgerStore.syncConflict);
      await deny(null);
    });

    test('a prior rejected return blocks the next return of the same delivery', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-prior',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-prior',
          idempotencyKey: 'c3g-prior',
        ).allowed,
        isTrue,
      );
      final buy = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-prior' && o.assetIdentity.key == gold.key,
      );
      final delivered = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy.obligationId,
        qty: '10',
        key: 'c3g-prior-dlv',
        at: day.add(const Duration(minutes: 1)),
      );
      final first = cmds.postPurchaseReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered,
        personId: 'sup-prior',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        reason: 'برگشت اول',
        idempotencyKey: 'c3g-prior-r1',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      repo.memoryStore.eventSyncStatus[first.value!.event.eventId] =
          ZarAccountingLedgerStore.syncRejected;
      final before = durableJson(pair.db);
      final second = cmds.postPurchaseReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered,
        personId: 'sup-prior',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'برگشت بعد از رد سابقه',
        idempotencyKey: 'c3g-prior-r2',
      );
      expect(second.allowed, isFalse);
      expect(durableJson(pair.db), before);
    });

    test('contaminated cost evidence rejects the purchase return', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-bad',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-bad',
          idempotencyKey: 'c3g-bad',
        ).allowed,
        isTrue,
      );
      final buy = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-bad' && o.assetIdentity.key == gold.key,
      );
      final delivered = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy.obligationId,
        qty: '100',
        key: 'c3g-bad-dlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-bad',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(200000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-bad-s',
          idempotencyKey: 'c3g-bad-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-bad-s' && o.assetIdentity.key == gold.key,
      );
      final sale = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: sold.obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'c3g-bad-sd',
      );
      expect(sale.allowed, isTrue, reason: sale.denialFa);
      repo.memoryStore.eventSyncStatus[sale.value!.event.eventId] =
          ZarAccountingLedgerStore.syncRejected;
      final before = durableJson(pair.db);
      final returned = cmds.postPurchaseReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered,
        personId: 'sup-bad',
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت روی لایه آلوده',
        idempotencyKey: 'c3g-bad-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        BigInt.from(900000000),
      );
    });

    test('a return does not consume another trade receivable', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final writer = ZarCanonicalLiveWriter(repo);
      writer.postOpeningInventory(
        asset: gold,
        quantity: '20',
        carryingCostToman: BigInt.from(200000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3g-ar-open',
      );
      String? firstSaleEvent;
      for (final trade in ['t-ar-1', 't-ar-2']) {
        expect(
          cmds.postSaleAgreement(
            permissions: perms,
            workspaceId: ws,
            personId: 'cust-ar',
            asset: gold,
            quantity: '4',
            amountToman: BigInt.from(80000000),
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            tradeId: trade,
            idempotencyKey: 'c3g-$trade',
          ).allowed,
          isTrue,
        );
        final leg = repo.memoryStore.obligations.values.firstWhere(
          (o) => o.linkedTradeId == trade && o.assetIdentity.key == gold.key,
        );
        final delivered = deliveryId(
          cmds: cmds,
          perms: perms,
          obligationId: leg.obligationId,
          qty: '4',
          key: 'c3g-$trade-dlv',
          at: day.add(const Duration(minutes: 2)),
        );
        firstSaleEvent ??= delivered;
      }
      final other = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-ar-2' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      final otherBefore = jsonEncode(other.toMap());
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: firstSaleEvent!,
        personId: 'cust-ar',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'برگشت معامله اول',
        idempotencyKey: 'c3g-ar-ret',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);
      final otherAfter = repo.memoryStore.obligations[other.obligationId]!;
      expect(jsonEncode(otherAfter.toMap()), otherBefore);
    });

    test('manual journal cannot post a role-less operational sales account', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final before = repo.memoryStore.journals.length;
      final posted = cmds.postControlledManualJournal(
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        effectiveAt: day,
        reason: 'عبور از حساب فروش نقره',
        idempotencyKey: 'c3g-4200',
        lines: [
          {
            'accountRole': ZarAccountSystemRole.expenseOperating,
            'debitToman': '5000',
          },
          {'accountId': 'acct-4200', 'creditToman': '5000'},
        ],
      );
      expect(posted.allowed, isFalse);
      expect(repo.memoryStore.journals.length, before);
      expect(repo.memoryStore.accounts['acct-4200']!.systemRole, isNull);
    });

    test('cancellation with a supplier advance does not strand or erase it', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final writer = ZarCanonicalLiveWriter(repo);
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3g-cash',
      );
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-adv',
          asset: gold,
          quantity: '5',
          amountToman: BigInt.from(50000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-adv',
          idempotencyKey: 'c3g-adv',
        ).allowed,
        isTrue,
      );
      writer.postSupplierPrepayment(
        personId: 'sup-adv',
        cashboxId: cash,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 't-adv',
        idempotencyKey: 'c3g-spp',
      );
      final before = repo.memoryStore.obligations.values
          .where((o) => o.linkedTradeId == 't-adv')
          .map((o) => '${o.obligationId}:${o.economicKind.name}:${o.isOpen}')
          .toList()
        ..sort();
      final cancelled = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-adv',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'ابطال با پیش‌پرداخت',
        idempotencyKey: 'c3g-adv-x',
      );
      expect(cancelled.allowed, isFalse);
      final after = repo.memoryStore.obligations.values
          .where((o) => o.linkedTradeId == 't-adv')
          .map((o) => '${o.obligationId}:${o.economicKind.name}:${o.isOpen}')
          .toList()
        ..sort();
      expect(after, before);
      expect(
        repo.memoryStore.obligations.values.any(
          (o) =>
              o.linkedTradeId == 't-adv' &&
              o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
              o.isOpen,
        ),
        isTrue,
      );
      final early = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-adv',
        actorId: actor,
        effectiveAt: day,
        reason: 'قبل از توافق',
        idempotencyKey: 'c3g-adv-early',
      );
      expect(early.allowed, isFalse);
      expect(
        repo.memoryStore.obligations.values
            .where((o) => o.linkedTradeId == 't-adv')
            .every((o) => o.isOpen),
        isTrue,
      );

      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-adv',
          asset: gold,
          quantity: '2',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 4)),
          tradeId: 't-cadv',
          idempotencyKey: 'c3g-cadv-ag',
        ).allowed,
        isTrue,
      );
      writer.postCustomerAdvance(
        personId: 'cust-adv',
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        tradeId: 't-cadv',
        idempotencyKey: 'c3g-cadv',
      );
      final cancelAdvance = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-cadv',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'ابطال با پیش‌دریافت',
        idempotencyKey: 'c3g-cadv-x',
      );
      expect(cancelAdvance.allowed, isFalse);
      expect(
        repo.memoryStore.obligations.values.any(
          (o) =>
              o.linkedTradeId == 't-cadv' &&
              o.economicKind == ZarObligationEconomicKind.customerAdvance &&
              o.isOpen,
        ),
        isTrue,
      );
      expect(
        repo.memoryStore.obligations.values.any(
          (o) =>
              o.linkedTradeId == 't-cadv' &&
              o.economicKind == ZarObligationEconomicKind.executoryTrade &&
              o.isOpen,
        ),
        isTrue,
      );
    });

    test('a return whose asset obligation has no trade id fails closed', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final writer = ZarCanonicalLiveWriter(repo);
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      writer.postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3g-null-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-null',
          asset: gold,
          quantity: '2',
          amountToman: BigInt.from(40000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-null',
          idempotencyKey: 'c3g-null-s',
        ).allowed,
        isTrue,
      );
      final leg = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-null' && o.assetIdentity.key == gold.key,
      );
      final delivered = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: leg.obligationId,
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3g-null-dlv',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      final assetObl = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.obligationId == leg.obligationId,
      );
      repo.memoryStore.obligations[assetObl.obligationId] = ZarTradeObligation(
        obligationId: assetObl.obligationId,
        workspaceId: assetObl.workspaceId,
        eventId: assetObl.eventId,
        personId: assetObl.personId,
        direction: assetObl.direction,
        assetIdentity: assetObl.assetIdentity,
        originalQuantity: assetObl.originalQuantity,
        remainingQuantity: assetObl.remainingQuantity,
        unitLabel: assetObl.unitLabel,
        openedAt: assetObl.openedAt,
        sourceDealId: assetObl.sourceDealId,
        closedAt: assetObl.closedAt,
        economicKind: assetObl.economicKind,
        counterpartObligationId: assetObl.counterpartObligationId,
        totalConsiderationToman: assetObl.totalConsiderationToman,
        totalAssetQuantity: assetObl.totalAssetQuantity,
        allocatedConsiderationToman: assetObl.allocatedConsiderationToman,
      );
      final beforeQty = repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity;
      final beforeCost = repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman;
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered.value!.event.eventId,
        personId: 'cust-null',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'برگشت بدون معامله',
        idempotencyKey: 'c3g-null-ret',
      );
      expect(returned.allowed, isFalse);
      expect(repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity, beforeQty);
      expect(repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman, beforeCost);
    });

    test('zero COGS sale return is unsupported and leaves the layer', () {
      final repo = boot();
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final writer = ZarCanonicalLiveWriter(repo);
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      writer.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.one,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3g-zero-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-zero',
          asset: gold,
          quantity: '1',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-zero',
          idempotencyKey: 'c3g-zero-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-zero' && o.assetIdentity.key == gold.key,
      );
      final delivered = cmds.postDelivery(
        permissions: perms,
        workspaceId: ws,
        obligationId: sold.obligationId,
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3g-zero-dlv',
      );
      expect(delivered.allowed, isTrue, reason: delivered.denialFa);
      final beforeQty = repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity;
      final beforeCost = repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman;
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: delivered.value!.event.eventId,
        personId: 'cust-zero',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'برگشت بهای صفر',
        idempotencyKey: 'c3g-zero-ret',
      );
      expect(returned.allowed, isFalse);
      expect(repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity, beforeQty);
      expect(repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman, beforeCost);
    });
  });

  group('C3 residual integrity', () {
    test('journal-only reversal of a cash expense cannot split GL from cashbox', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final opened = repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'c3r-open',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: day,
          payload: {'amountToman': '1000000000', 'cashboxId': cash},
        ),
      );
      expect(opened.journals, isNotEmpty);
      final expense = ZarCanonicalLiveWriter(repo).postExpense(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'c3r-exp',
      );
      final cashAccount = repo.memoryStore.requireRole(
        ZarAccountSystemRole.cashbox(cash),
      );
      expect(
        repo.memoryStore.accountBalanceToman(cashAccount.accountId),
        BigInt.from(900000000),
      );
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '900000000',
      );
      final before = durableJson(pair.db);
      final reversed = cmds.postManualJournalReversal(
        permissions: perms,
        workspaceId: ws,
        original: expense.journals.single,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'c3r-exp-rev',
        reason: 'ابطال دفتری هزینه نقدی',
      );
      expect(reversed.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.accountBalanceToman(cashAccount.accountId),
        BigInt.from(900000000),
      );
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '900000000',
      );

      final backup = pair.db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      restored.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      final restoredCash = restored.memoryStore.requireRole(
        ZarAccountSystemRole.cashbox(cash),
      );
      expect(
        restored.memoryStore.accountBalanceToman(restoredCash.accountId),
        BigInt.from(900000000),
      );
      expect(
        restored.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '900000000',
      );
    });

    test('clean depleted inventory can be returned at the original sale cost', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-dep',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-dep-b',
          idempotencyKey: 'c3r-dep-b',
        ).allowed,
        isTrue,
      );
      final buy = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-dep-b' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy.obligationId,
        qty: '10',
        key: 'c3r-dep-bdlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-dep',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(150000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-dep-s',
          idempotencyKey: 'c3r-dep-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-dep-s' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '10',
        key: 'c3r-dep-sdlv',
        at: day.add(const Duration(minutes: 3)),
      );
      final depleted = repo.memoryStore.costLayers.values.singleWhere(
        (l) => l.assetIdentityKey == gold.key,
      );
      expect(depleted.remainingQuantity, '0');
      expect(depleted.carryingCostToman, BigInt.zero);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-dep',
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت فروش تهی‌شده',
        idempotencyKey: 'c3r-dep-ret',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);
      expect(
        repo.memoryStore.costLayers.values.singleWhere(
          (l) => l.assetIdentityKey == gold.key,
        ).remainingQuantity,
        '10',
      );
      expect(
        repo.memoryStore.costLayers.values.singleWhere(
          (l) => l.assetIdentityKey == gold.key,
        ).carryingCostToman,
        BigInt.from(100000000),
      );

      final backup = pair.db.exportBackup(ws);
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      dst.restoreBackup(backup, targetWorkspaceId: ws);
      final restored = ZarPersistentAccountingRepository(
        db: dst,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      restored.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      expect(
        restored.memoryStore.costLayers.values.singleWhere(
          (l) => l.assetIdentityKey == gold.key,
        ).carryingCostToman,
        BigInt.from(100000000),
      );
    });

    test('positive inventory with a missing cost layer cannot be returned', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-miss',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-miss-b',
          idempotencyKey: 'c3r-miss-b',
        ).allowed,
        isTrue,
      );
      final buy = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-miss-b' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy.obligationId,
        qty: '10',
        key: 'c3r-miss-bdlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-miss',
          asset: gold,
          quantity: '4',
          amountToman: BigInt.from(80000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-miss-s',
          idempotencyKey: 'c3r-miss-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-miss-s' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '4',
        key: 'c3r-miss-sdlv',
        at: day.add(const Duration(minutes: 3)),
      );
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: gold,
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '6',
      );
      repo.memoryStore.costLayers.removeWhere(
        (_, layer) => layer.assetIdentityKey == gold.key,
      );
      final before = durableJson(pair.db);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-miss',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت بدون لایه',
        idempotencyKey: 'c3r-miss-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.costLayers.values.any(
          (l) => l.assetIdentityKey == gold.key,
        ),
        isFalse,
      );
    });

    test('zero quantity with leftover carrying cannot be returned', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      expect(
        cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-left',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-left-b',
          idempotencyKey: 'c3r-left-b',
        ).allowed,
        isTrue,
      );
      final buy = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-left-b' && o.assetIdentity.key == gold.key,
      );
      deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: buy.obligationId,
        qty: '10',
        key: 'c3r-left-bdlv',
        at: day.add(const Duration(minutes: 1)),
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-left',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(150000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tradeId: 't-left-s',
          idempotencyKey: 'c3r-left-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-left-s' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '10',
        key: 'c3r-left-sdlv',
        at: day.add(const Duration(minutes: 3)),
      );
      final layer = repo.memoryStore.costLayers.values.singleWhere(
        (l) => l.assetIdentityKey == gold.key,
      );
      expect(layer.remainingQuantity, '0');
      layer.carryingCostToman = BigInt.from(500);
      final before = durableJson(pair.db);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-left',
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت با بهای باقی',
        idempotencyKey: 'c3r-left-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(layer.carryingCostToman, BigInt.from(500));
      expect(layer.remainingQuantity, '0');
    });

    test('depleted layer with unusable history cannot be returned', () async {
      Future<void> deny(String? status) async {
        final pair = await bootOutbox();
        addTearDown(pair.db.close);
        final repo = pair.repo;
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final perms = ownerPerms();
        final gold = ZarAssetIdentity.gold(fineness: '750');
        expect(
          cmds.postPurchaseAgreement(
            permissions: perms,
            workspaceId: ws,
            personId: 'sup-hist',
            asset: gold,
            quantity: '10',
            amountToman: BigInt.from(100000000),
            actorId: actor,
            effectiveAt: day,
            tradeId: 't-hist-$status',
            idempotencyKey: 'c3r-hist-$status',
          ).allowed,
          isTrue,
        );
        final buy = repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.linkedTradeId == 't-hist-$status' &&
              o.assetIdentity.key == gold.key,
        );
        final bought = deliveryId(
          cmds: cmds,
          perms: perms,
          obligationId: buy.obligationId,
          qty: '10',
          key: 'c3r-hist-$status-b',
          at: day.add(const Duration(minutes: 1)),
        );
        expect(
          cmds.postSaleAgreement(
            permissions: perms,
            workspaceId: ws,
            personId: 'cust-hist',
            asset: gold,
            quantity: '10',
            amountToman: BigInt.from(150000000),
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 2)),
            tradeId: 't-hist-s-$status',
            idempotencyKey: 'c3r-hist-s-$status',
          ).allowed,
          isTrue,
        );
        final sold = repo.memoryStore.obligations.values.firstWhere(
          (o) =>
              o.linkedTradeId == 't-hist-s-$status' &&
              o.assetIdentity.key == gold.key,
        );
        final sale = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: sold.obligationId,
          quantity: '10',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          idempotencyKey: 'c3r-hist-$status-s',
        );
        expect(sale.allowed, isTrue, reason: sale.denialFa);
        if (status == null) {
          repo.memoryStore.eventSyncStatus.remove(bought);
        } else {
          repo.memoryStore.eventSyncStatus[bought] = status;
        }
        final before = durableJson(pair.db);
        final returned = cmds.postSaleReturn(
          permissions: perms,
          workspaceId: ws,
          originalEventId: sale.value!.event.eventId,
          personId: 'cust-hist',
          quantity: '10',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 4)),
          reason: 'برگشت سابقه نامعتبر',
          idempotencyKey: 'c3r-hist-$status-ret',
        );
        expect(returned.allowed, isFalse);
        expect(durableJson(pair.db), before);
      }

      await deny(ZarAccountingLedgerStore.syncRejected);
      await deny(ZarAccountingLedgerStore.syncConflict);
      await deny(null);
    });

    test('a return refuses an AR whose persisted remaining is unexplained', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c3r-ar-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-arx',
          asset: gold,
          quantity: '4',
          amountToman: BigInt.from(80000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tradeId: 't-arx',
          idempotencyKey: 'c3r-arx',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-arx' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '4',
        key: 'c3r-arx-dlv',
        at: day.add(const Duration(minutes: 2)),
      );
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-arx' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      repo.memoryStore.obligations[ar.obligationId] = ar.copyWithRemaining('1');
      final before = durableJson(pair.db);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-arx',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        reason: 'برگشت با مانده ناسازگار',
        idempotencyKey: 'c3r-arx-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.obligations[ar.obligationId]!.remainingQuantity,
        '1',
      );
    });

    test('cancellation refuses rejected or unexplained agreement history', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final agreed = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-can',
        asset: gold,
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-can',
        idempotencyKey: 'c3r-can',
      );
      expect(agreed.allowed, isTrue, reason: agreed.denialFa);
      repo.memoryStore.eventSyncStatus[agreed.value!.event.eventId] =
          ZarAccountingLedgerStore.syncRejected;
      final before = durableJson(pair.db);
      final cancelled = cmds.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-can',
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        reason: 'ابطال وضعیت ردشده',
        idempotencyKey: 'c3r-can-x',
      );
      expect(cancelled.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.obligations.values
            .where((o) => o.linkedTradeId == 't-can')
            .every((o) => o.isOpen),
        isTrue,
      );

      final pair2 = await bootOutbox();
      addTearDown(pair2.db.close);
      final repo2 = pair2.repo;
      final cmds2 = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo2));
      final agreed2 = cmds2.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-can2',
        asset: gold,
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-can2',
        idempotencyKey: 'c3r-can2',
      );
      expect(agreed2.allowed, isTrue, reason: agreed2.denialFa);
      final leg = repo2.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-can2' && o.assetIdentity.key == gold.key,
      );
      repo2.memoryStore.obligations[leg.obligationId] =
          leg.copyWithRemaining('1');
      final before2 = durableJson(pair2.db);
      final unexplained = cmds2.postAgreementCancellation(
        permissions: perms,
        workspaceId: ws,
        tradeId: 't-can2',
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        reason: 'ابطال مانده ناسازگار',
        idempotencyKey: 'c3r-can2-x',
      );
      expect(unexplained.allowed, isFalse);
      expect(durableJson(pair2.db), before2);
      expect(
        repo2.memoryStore.obligations[leg.obligationId]!.remainingQuantity,
        '1',
      );
      expect(repo2.memoryStore.obligations[leg.obligationId]!.isOpen, isTrue);
    });
  });

  group('C3 obligation cutoff', () {
    final soldOn = DateTime.utc(2026, 6, 1, 12);
    final backdated = DateTime.utc(2026, 6, 5, 12);
    final collectedOn = DateTime.utc(2026, 6, 10, 12);
    final laterReturn = DateTime.utc(2026, 6, 15, 12);

    test('backdated return after a later collection is denied', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(50000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: soldOn.subtract(const Duration(hours: 1)),
        idempotencyKey: 'c3cut-open',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-cut',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: soldOn,
          tradeId: 't-cut',
          idempotencyKey: 'c3cut-s',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-cut' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '10',
        key: 'c3cut-dlv',
        at: soldOn.add(const Duration(hours: 1)),
      );
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-cut' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      expect(ar.remainingQuantity, '100000000');
      expect(
        cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-cut',
          cashboxId: cash,
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: collectedOn,
          obligationId: ar.obligationId,
          idempotencyKey: 'c3cut-col',
        ).allowed,
        isTrue,
      );
      final before = durableJson(pair.db);
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-cut',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: backdated,
        reason: 'برگشت قبل از وصول',
        idempotencyKey: 'c3cut-ret',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      final layer = repo.memoryStore.costLayers.values.singleWhere(
        (l) => l.assetIdentityKey == gold.key,
      );
      expect(layer.remainingQuantity, '0');
      expect(layer.carryingCostToman, BigInt.zero);
      expect(
        repo.memoryStore.obligations[ar.obligationId]!.remainingQuantity,
        '0',
      );
    });

    test('a return after collection creates a separate refund obligation', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(50000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: soldOn.subtract(const Duration(hours: 1)),
        idempotencyKey: 'c3cut-open2',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-refund',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: soldOn,
          tradeId: 't-refund',
          idempotencyKey: 'c3cut-s2',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-refund' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '10',
        key: 'c3cut-dlv2',
        at: soldOn.add(const Duration(hours: 1)),
      );
      final ar = repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 't-refund' &&
            o.economicKind == ZarObligationEconomicKind.recognizedReceivable,
      );
      expect(
        cmds.postCollection(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-refund',
          cashboxId: cash,
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: collectedOn,
          obligationId: ar.obligationId,
          idempotencyKey: 'c3cut-col2',
        ).allowed,
        isTrue,
      );
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-refund',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: laterReturn,
        reason: 'برگشت بعد از وصول',
        idempotencyKey: 'c3cut-ret2',
      );
      expect(returned.allowed, isTrue, reason: returned.denialFa);
      expect(
        repo.memoryStore.obligations[ar.obligationId]!.remainingQuantity,
        '0',
      );
      final refund = repo.memoryStore.obligations.values.singleWhere(
        (o) =>
            o.linkedTradeId == 't-refund' &&
            o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
            o.eventId == returned.value!.event.eventId,
      );
      expect(refund.remainingQuantity, '40000000');
      expect(
        repo.memoryStore.costLayers.values.singleWhere(
          (l) => l.assetIdentityKey == gold.key,
        ).carryingCostToman,
        BigInt.from(20000000),
      );
    });

    test('inconsistent original asset fulfilment cannot be returned', () async {
      final pair = await bootOutbox();
      addTearDown(pair.db.close);
      final repo = pair.repo;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');
      ZarCanonicalLiveWriter(repo).postOpeningInventory(
        asset: gold,
        quantity: '10',
        carryingCostToman: BigInt.from(50000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: soldOn.subtract(const Duration(hours: 1)),
        idempotencyKey: 'c3cut-open3',
      );
      expect(
        cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-asset',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: soldOn,
          tradeId: 't-asset',
          idempotencyKey: 'c3cut-s3',
        ).allowed,
        isTrue,
      );
      final sold = repo.memoryStore.obligations.values.firstWhere(
        (o) => o.linkedTradeId == 't-asset' && o.assetIdentity.key == gold.key,
      );
      final sale = deliveryId(
        cmds: cmds,
        perms: perms,
        obligationId: sold.obligationId,
        qty: '4',
        key: 'c3cut-dlv3',
        at: soldOn.add(const Duration(hours: 1)),
      );
      final assetObl = repo.memoryStore.obligations[sold.obligationId]!;
      final index = repo.memoryStore.obligationFulfilments.indexWhere(
        (f) => f.obligationId == assetObl.obligationId && f.eventId == sale,
      );
      final fulfilment = repo.memoryStore.obligationFulfilments[index];
      repo.memoryStore.obligationFulfilments[index] = ZarObligationFulfilment(
        fulfilmentId: fulfilment.fulfilmentId,
        obligationId: fulfilment.obligationId,
        workspaceId: fulfilment.workspaceId,
        eventId: fulfilment.eventId,
        quantity: '3',
        at: fulfilment.at,
      );
      repo.memoryStore.obligations[assetObl.obligationId] =
          assetObl.copyWithRemaining('1');
      final before = durableJson(pair.db);
      final layerBefore = repo.memoryStore.costLayerForAsset(gold.key)!;
      final qtyBefore = layerBefore.remainingQuantity;
      final costBefore = layerBefore.carryingCostToman;
      final returned = cmds.postSaleReturn(
        permissions: perms,
        workspaceId: ws,
        originalEventId: sale,
        personId: 'cust-asset',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: backdated,
        reason: 'برگشت با ایفای ناسازگار',
        idempotencyKey: 'c3cut-ret3',
      );
      expect(returned.allowed, isFalse);
      expect(durableJson(pair.db), before);
      expect(
        repo.memoryStore.costLayerForAsset(gold.key)!.remainingQuantity,
        qtyBefore,
      );
      expect(
        repo.memoryStore.costLayerForAsset(gold.key)!.carryingCostToman,
        costBefore,
      );
    });
  });
}

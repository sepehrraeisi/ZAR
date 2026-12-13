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
}

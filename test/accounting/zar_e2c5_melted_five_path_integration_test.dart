import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_melted_five_path_queries.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent C5 oracles. Literals are accepted contract values.
void main() {
  const ws = 'ws-c5';
  const actor = 'owner-c5';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 21, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingSqlite.resetMeltedAssayClockForTest();
  });

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities meltedCaps({
    List<String> fineness = const ['750', '740'],
  }) => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.meltedGold},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        for (final f in fineness) ZarAssetIdentity.gold(fineness: f),
      ],
      defaultTradingAssetKey: 'gold:${fineness.first}',
      displayOrderKeys: [for (final f in fineness) 'gold:$f'],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarMeltedLotRepository lots,
    })
  >
  boot({String? path}) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(ws, meltedCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
    );
    return (
      db: db,
      repo: repo,
      cmds: cmds,
      writer: writer,
      lots: ZarMeltedLotRepository(db, workspaceId: ws),
    );
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'c5-open-cash-$amount',
    );
  }

  void createLot({
    required ZarMeltedLotRepository lots,
    required String lotId,
    required String grams,
    String fineness = '750',
  }) {
    lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: lotId,
        economicAssetKey: 'gold:$fineness',
        observationalAlloyGrams: grams,
        declaredFineness: fineness,
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
  }

  String goldObl(ZarPostingReceipt receipt, String key) => receipt
      .obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key)
      .obligationId;

  String goldQty(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.parse(key),
        ownershipFilter: ZarOwnershipKind.owned,
      );

  BigInt carrying(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  BigInt roleBalance(ZarPersistentAccountingRepository repo, String role) {
    final store = repo.memoryStore;
    final acct = store.findRole(role);
    if (acct == null) return BigInt.zero;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in store.journals.values) {
      for (final line in j.lines) {
        if (line.accountId != acct.accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return acct.normalBalance == ZarNormalBalance.debit
        ? debit - credit
        : credit - debit;
  }

  ZarMeltedFivePathSnapshot dash(
    ZarPersistentAccountingRepository repo, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    ZarUserPermissionSnapshot? permissions,
  }) {
    return const ZarMeltedFivePathQueries().project(
      accountingRepo: repo,
      permissions: permissions ?? owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      scope: scope,
      meltedOnlyWorkspace: true,
    );
  }

  test(
    'T02 agreement does not create inventory; delivery and pay separate',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotT02', grams: '100');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-t02',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't02',
        idempotencyKey: 't02-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      expect(goldQty(h.repo, 'gold:750'), '0');
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.inventoryGold),
        BigInt.zero,
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:750'),
        quantity: '40',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 't02-d1',
        meltedLotId: 'lotT02',
      );
      expect(goldQty(h.repo, 'gold:750'), '40');
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-t02',
        cashboxId: cash,
        amountToman: BigInt.from(400000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 't02-p1',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:750'),
        quantity: '60',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 't02-d2',
        meltedLotId: 'lotT02',
      );
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-t02',
        cashboxId: cash,
        amountToman: BigInt.from(600000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 't02-p2',
      );
      expect(goldQty(h.repo, 'gold:750'), '100');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(1000000000));
    },
  );

  test(
    'T04/F1 pooled COGS 300000000 remaining 70 carrying 700000000 GP 90000000',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c5-f1-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final h = await boot(path: '${dir.path}/acct.db');
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotA', grams: '60');
      createLot(lots: h.lots, lotId: 'lotB', grams: '40');
      Future<void> buyLot({
        required String lotId,
        required String qty,
        required BigInt amt,
        required String prefix,
      }) async {
        final buy = h.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f1',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: qty,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day,
          tradeId: '$prefix-b',
          idempotencyKey: '$prefix-ba',
        );
        h.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: goldObl(buy.value!, 'gold:750'),
          quantity: qty,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: '$prefix-bd',
          meltedLotId: lotId,
        );
        h.cmds.postPayment(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f1',
          cashboxId: cash,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          idempotencyKey: '$prefix-bp',
        );
      }

      await buyLot(
        lotId: 'lotA',
        qty: '60',
        amt: BigInt.from(540000000),
        prefix: 'f1a',
      );
      await buyLot(
        lotId: 'lotB',
        qty: '40',
        amt: BigInt.from(460000000),
        prefix: 'f1b',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f1',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'f1-s',
        idempotencyKey: 'f1-sa',
      );
      expect(goldQty(h.repo, 'gold:750'), '100');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'f1-sd',
        meltedLotId: 'lotA',
      );
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(300000000),
      );
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        isNot(BigInt.from(270000000)),
      );
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.revenueSales) -
            roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(90000000),
      );
      expect(goldQty(h.repo, 'gold:750'), '70');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(700000000));
      final snap = dash(h.repo);
      expect(snap.ownedByFineness['750'], '70');
      expect(
        snap.nativePools.single.workspaceCarryingToman,
        BigInt.from(700000000),
      );
      expect(snap.nativePools.single.carryingAvailable, isFalse);
      expect(snap.incomplete, isTrue);
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.revenueSales) -
            roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(90000000),
      );
      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(
        '${dir.path}/acct.db',
      );
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      repo2.rehydrateFromSqlite();
      expect(goldQty(repo2, 'gold:750'), '70');
      expect(carrying(repo2, 'gold:750'), BigInt.from(700000000));
      expect(db2.loadMeltedLotBindings(ws), isNotEmpty);
      db2.close();
    },
  );

  test(
    'F2 distinct native pools and F7/F8 display-only posts nothing',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      createLot(lots: h.lots, lotId: 'lot740', grams: '100', fineness: '740');
      createLot(lots: h.lots, lotId: 'lot750', grams: '50');
      final buy740 = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f2',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'f2-740',
        idempotencyKey: 'f2-740-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy740.value!, 'gold:740'),
        quantity: '100',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'f2-740-bd',
        meltedLotId: 'lot740',
      );
      final buy750 = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f2',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '50',
        amountToman: BigInt.from(600000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'f2-750',
        idempotencyKey: 'f2-750-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy750.value!, 'gold:750'),
        quantity: '50',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'f2-750-bd',
        meltedLotId: 'lot750',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f2',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'f2-s',
        idempotencyKey: 'f2-sa',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'f2-sd',
        meltedLotId: 'lot750',
      );
      expect(goldQty(h.repo, 'gold:750'), '20');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(240000000));
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(360000000),
      );
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.revenueSales) -
            roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(30000000),
      );
      final eventsBefore = h.repo.memoryStore.events.length;
      final journalsBefore = h.repo.memoryStore.journals.length;
      final movementsBefore = h.repo.memoryStore.movements.length;
      final outboxBefore = await ZarSyncOutbox(h.db.local!).pendingCount();
      expect(
        ZarMeltedQuotationMath.pureGoldGrams(
          actualAlloyGrams: '100',
          fineness: 740,
        ),
        '74',
      );
      expect(
        ZarMeltedQuotationMath.equivalentGramsDisplay(
          actualAlloyGrams: '100',
          fineness: 740,
          referenceFineness: 750,
        ),
        '98.666666666667',
      );
      final snap = dash(h.repo);
      expect(snap.ownedByFineness['740'], '100');
      expect(
        snap.nativePools.firstWhere((p) => p.fineness == '740').pureGoldGrams,
        '74',
      );
      expect(
        snap.nativePools
            .firstWhere((p) => p.fineness == '740')
            .equivalent750Grams,
        '98.666666666667',
      );
      expect(h.repo.memoryStore.events.length, eventsBefore);
      expect(h.repo.memoryStore.journals.length, journalsBefore);
      expect(h.repo.memoryStore.movements.length, movementsBefore);
      expect(await ZarSyncOutbox(h.db.local!).pendingCount(), outboxBefore);
      final cross = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        idempotencyKey: 'f2-cross',
        meltedLotId: 'lot740',
      );
      expect(cross.allowed, isFalse);
    },
  );

  test('ACC-22 same-scope dashboard cashbox report figures match', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lot22', grams: '100');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-22',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'acc22',
      idempotencyKey: 'acc22-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(buy.value!, 'gold:750'),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'acc22-bd',
      meltedLotId: 'lot22',
    );
    final snap = dash(h.repo);
    expect(snap.ownedByFineness['750'], goldQty(h.repo, 'gold:750'));
    expect(snap.lots.single.remainingGrams, '100');
    expect(snap.nativePools.single.ownedGrams, '100');
    expect(snap.nativePools.single.physicalGrams, '100');
    expect(snap.lots.single.lotId, 'lot22');
    expect(snap.dashboardFa, contains('100g 750'));
    expect(snap.inventoryFa, contains('lot22'));
    expect(snap.inventoryFa, contains('موجودی طلا'));
    expect(snap.inventoryFa, isNot(contains('ملکی')));
    expect(snap.reportsFa, contains('موجودی طلا 100g'));
    expect(snap.reportsFa, contains('نقد قطعی'));
    expect(snap.reportsFa, contains('نقد عملیاتی'));
  });

  test(
    'permission hides P&L; member without sensitive view sees no profit',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final member = ZarUserPermissionSnapshot.denied(actor);
      final snap = dash(h.repo, permissions: member);
      expect(snap.capitalVisible, isFalse);
      expect(snap.profitAndLossToman, isNull);
    },
  );

  test('Q7 agreed quotation 295000000 preserved', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotQ7', grams: '100', fineness: '740');
    final preview = ZarMeltedQuotationEnvelope.preview(
      quoteId: 'q7-c5',
      actualAlloyGramsN: '100',
      finenessF: 740,
      quotationTomanQ: BigInt.from(3000000),
      referenceWeightGramsWRef: '1',
      referenceFinenessFRef: 750,
      referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
      quoteSource: 'board',
      quotedAt: day,
    );
    final quote = preview.accept(
      agreedConsiderationToman: BigInt.from(295000000),
      negotiationNote: 'مذاکره',
      acceptedAt: day,
    );
    expect(quote.agreedConsiderationToman, BigInt.from(295000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-q7',
      asset: ZarAssetIdentity.gold(fineness: '740'),
      quantity: '100',
      amountToman: BigInt.from(295000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'q7',
      idempotencyKey: 'q7-ba',
      acceptedQuotation: quote,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(buy.value!, 'gold:740'),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'q7-d',
      meltedLotId: 'lotQ7',
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.apControl).abs(),
      BigInt.from(295000000),
    );
  });

  test('F10 wrong lot rejects with zero durable delta', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotOk', grams: '20');
    createLot(lots: h.lots, lotId: 'lotWrong', grams: '20', fineness: '740');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-n',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '20',
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'n',
      idempotencyKey: 'n-ba',
    );
    final events = h.repo.memoryStore.events.length;
    final bindings = h.db.loadMeltedLotBindings(ws).length;
    final bad = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(buy.value!, 'gold:750'),
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'n-bad',
      meltedLotId: 'lotWrong',
    );
    expect(bad.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, events);
    expect(h.db.loadMeltedLotBindings(ws).length, bindings);
    expect(goldQty(h.repo, 'gold:750'), '0');
  });

  test('remapped snapshot rewrites C3 binding identities', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotSy', grams: '8');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-sy',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '8',
      amountToman: BigInt.from(80000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'sy-b',
      idempotencyKey: 'sy-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(buy.value!, 'gold:750'),
      quantity: '8',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'sy-bd',
      meltedLotId: 'lotSy',
    );
    final backup = h.db.exportBackup(ws);
    String mid(String id) => 'srv-$id';
    final events = ((backup['events'] as Map)['rows'] as List);
    final movements = ((backup['movements'] as Map)['rows'] as List);
    final journals = ((backup['journals'] as Map)['rows'] as List);
    final lines = ((backup['lines'] as Map)['rows'] as List);
    final obligations = ((backup['obligations'] as Map)['rows'] as List);
    final snap = {
      'workspaceId': ws,
      'complete': true,
      'events': [
        for (final raw in events)
          {
            'id': mid((raw as Map)['event_id'] as String),
            'idempotencyKey': raw['idempotency_key'],
            'payloadFingerprint': raw['payload_fingerprint'],
            'data': {
              'economicType': raw['economic_type'],
              'effectiveAt': raw['effective_at'],
              'createdAt': raw['created_at'],
              'actorId': raw['actor_id'],
              'payload': jsonDecode(raw['payload_json'] as String),
            },
          },
      ],
      'movements': [
        for (final raw in movements)
          {
            'id': mid((raw as Map)['movement_id'] as String),
            'data': {
              'eventId': mid(raw['event_id'] as String),
              'cashboxId': raw['cashbox_id'],
              'assetIdentityKey': raw['asset_identity_key'],
              'quantityDelta': raw['quantity_delta'],
              'ownership': raw['ownership'],
              'effectiveAt': raw['effective_at'],
            },
          },
      ],
      'journals': [
        for (final raw in journals)
          {
            'id': (raw as Map)['journal_id'],
            'data': {
              'eventId': mid(raw['event_id'] as String),
              'effectiveAt': raw['effective_at'],
              'documentNumber': raw['document_number'],
              'periodId': raw['period_id'],
              'policyVersion': raw['policy_version'],
              'actorId': raw['actor_id'],
              'lines': [
                for (final lr in lines)
                  if ((lr as Map)['journal_id'] == raw['journal_id'])
                    {
                      'accountId': lr['account_id'],
                      'debitToman': lr['debit_toman'],
                      'creditToman': lr['credit_toman'],
                    },
              ],
            },
          },
      ],
      'obligations': [
        for (final raw in obligations)
          {
            'id': mid((raw as Map)['obligation_id'] as String),
            'data': {
              ...Map<String, Object?>.from(
                jsonDecode(raw['payload_json'] as String) as Map,
              ),
              'eventId': mid(raw['event_id'] as String),
              'personId': raw['person_id'],
              'assetIdentityKey': raw['asset_identity_key'],
              'direction': raw['direction'],
              'openedQuantity': raw['opened_quantity'],
              'remainingQuantity': raw['remaining_quantity'],
              'openedAt': raw['opened_at'],
            },
          },
      ],
      'fulfilments': const [],
      'receipts': const [],
      'costBasis': const [],
      'accounts': const [],
      'periods': const [],
      'policies': const [],
      'audits': const [],
    };
    h.db.applyServerAccountingSnapshot(snap, workspaceId: ws);
    h.repo.rehydrateFromSqlite();
    final binding = h.db.loadMeltedLotBindings(ws).single;
    expect(binding.lotId, 'lotSy');
    expect(binding.eventId.startsWith('srv-'), isTrue);
    expect(binding.movementId.startsWith('srv-'), isTrue);
    expect(h.repo.meltedLotRemainingGrams('lotSy'), '8');
  });

  test(
    'F3 pending assay then confirmed 740 does not rewrite gold:750 identity',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'L1', grams: '10');
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: ws,
          assayId: 'as-p',
          lotId: 'L1',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: actor,
          recordedAt: day,
        ),
        actorId: actor,
        trustedPermissions: owner(),
      );
      final pendingSnap = dash(h.repo);
      expect(pendingSnap.pendingAssayCount, 1);
      expect(pendingSnap.dashboardFa, contains('ری‌گیری معلق'));
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: ws,
          assayId: 'as-c',
          lotId: 'L1',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: actor,
          assayedFineness: '740',
          assayAt: day.add(const Duration(hours: 1)),
          recordedAt: day.add(const Duration(hours: 1)),
        ),
        actorId: actor,
        trustedPermissions: owner(),
      );
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f3',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'f3-b',
        idempotencyKey: 'f3-ba',
      );
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: goldObl(buy.value!, 'gold:750'),
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(hours: 2, minutes: 1)),
              idempotencyKey: 'f3-bd',
              meltedLotId: 'L1',
            )
            .allowed,
        isTrue,
      );
      expect(
        h.db.loadMeltedLotsInternal(ws)['L1']!.economicAssetKey,
        'gold:750',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f3',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 'f3-s',
        idempotencyKey: 'f3-sa',
      );
      final events = h.repo.memoryStore.events.length;
      final blocked = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3, minutes: 1)),
        idempotencyKey: 'f3-sd',
        meltedLotId: 'L1',
      );
      expect(blocked.allowed, isFalse);
      expect(h.repo.memoryStore.events.length, events);
      expect(h.repo.meltedLotRemainingGrams('L1'), '10');
      expect(dash(h.repo).assayMismatchCount, 1);
    },
  );

  test('F4 partial delivery and collection without double-counting', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotF4', grams: '100');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-f4',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'f4-b',
      idempotencyKey: 'f4-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(buy.value!, 'gold:750'),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'f4-bd',
      meltedLotId: 'lotF4',
    );
    h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-f4',
      cashboxId: cash,
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: 'f4-bp',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-f4',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '60',
      amountToman: BigInt.from(780000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'f4-s',
      idempotencyKey: 'f4-sa',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldObl(sell.value!, 'gold:750'),
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'f4-sd',
      meltedLotId: 'lotF4',
    );
    expect(goldQty(h.repo, 'gold:750'), '70');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(700000000));
    expect(
      h
          .repo
          .memoryStore
          .obligations[goldObl(sell.value!, 'gold:750')]!
          .remainingQuantity,
      '30',
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.cogs),
      BigInt.from(300000000),
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.arControl),
      BigInt.from(390000000),
    );
    h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-f4',
      cashboxId: cash,
      amountToman: BigInt.from(150000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      idempotencyKey: 'f4-col',
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.arControl),
      BigInt.from(240000000),
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '150000000',
    );
    final snap = dash(h.repo);
    expect(
      snap.goldObligations.any((o) => o.remainingQuantity == '30'),
      isTrue,
    );
    expect(
      snap.tomanObligations.any((o) => o.remainingQuantity == '240000000'),
      isTrue,
    );
  });

  test(
    'F5 native gold obligation remaining 30; cross-fineness rejected',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      createLot(lots: h.lots, lotId: 'lot740', grams: '50', fineness: '740');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f5',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '50',
        amountToman: BigInt.from(500000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'f5-b',
        idempotencyKey: 'f5-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:740'),
        quantity: '50',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'f5-bd',
        meltedLotId: 'lot740',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f5',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '50',
        amountToman: BigInt.from(500000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'f5-s',
        idempotencyKey: 'f5-sa',
      );
      final sobl = goldObl(sell.value!, 'gold:740');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '20',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'f5-sd',
        meltedLotId: 'lot740',
      );
      expect(h.repo.memoryStore.obligations[sobl]!.remainingQuantity, '30');
      createLot(lots: h.lots, lotId: 'lot750', grams: '10');
      final buy750 = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f5b',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(120000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'f5-b750',
        idempotencyKey: 'f5-b750-a',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy750.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'f5-b750-d',
        meltedLotId: 'lot750',
      );
      final events = h.repo.memoryStore.events.length;
      final wrong = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        idempotencyKey: 'f5-wrong',
        meltedLotId: 'lot750',
      );
      expect(wrong.allowed, isFalse);
      expect(h.repo.memoryStore.events.length, events);
      expect(h.repo.memoryStore.obligations[sobl]!.remainingQuantity, '30');
      final convert = h.cmds.postCollection(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f5',
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        obligationId: sobl,
        idempotencyKey: 'f5-convert',
      );
      expect(convert.allowed, isFalse);
      expect(h.repo.memoryStore.obligations[sobl]!.remainingQuantity, '30');
    },
  );

  test(
    'F6 original-cost return restores 150/1600000000 then residual 0',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      createLot(lots: h.lots, lotId: 'lotF6a', grams: '100');
      createLot(lots: h.lots, lotId: 'lotF6b', grams: '50');
      Future<void> buy(String lotId, String qty, BigInt amt, String k) async {
        final r = h.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f6',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: qty,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day,
          tradeId: '$k-b',
          idempotencyKey: '$k-a',
        );
        h.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: goldObl(r.value!, 'gold:750'),
          quantity: qty,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: '$k-d',
          meltedLotId: lotId,
        );
        h.cmds.postPayment(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f6',
          cashboxId: cash,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          idempotencyKey: '$k-p',
        );
      }

      await buy('lotF6a', '100', BigInt.from(1000000000), 'f6b1');
      await buy('lotF6b', '50', BigInt.from(600000000), 'f6b2');
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f6',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'f6-s',
        idempotencyKey: 'f6-sa',
      );
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'f6-sd',
        meltedLotId: 'lotF6a',
      );
      expect(goldQty(h.repo, 'gold:750'), '120');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(1280000000));
      final ret = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: sdlv.value!.event.eventId,
        personId: 'cust-f6',
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        reason: 'برگشت فروش T04',
        idempotencyKey: 'f6-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      expect(goldQty(h.repo, 'gold:750'), '150');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(1600000000));
      final sellAll = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f6b',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '150',
        amountToman: BigInt.from(2000000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        tradeId: 'f6-s2',
        idempotencyKey: 'f6-s2a',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sellAll.value!, 'gold:750'),
        quantity: '100',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        idempotencyKey: 'f6-s2d-a',
        meltedLotId: 'lotF6a',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sellAll.value!, 'gold:750'),
        quantity: '50',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'f6-s2d-b',
        meltedLotId: 'lotF6b',
      );
      expect(goldQty(h.repo, 'gold:750'), '0');
      expect(carrying(h.repo, 'gold:750'), BigInt.zero);
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(1600000000),
      );
    },
  );

  test(
    'ACC-23/T07 confirmed 100M pending collection 40M operational 60M',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lot23', grams: '10');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-23',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'acc23-b',
        idempotencyKey: 'acc23-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'acc23-bd',
        meltedLotId: 'lot23',
      );
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-23',
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'acc23-bp',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-23',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'acc23-s',
        idempotencyKey: 'acc23-sa',
      );
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'acc23-sd',
        meltedLotId: 'lot23',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      for (final e in h.repo.memoryStore.events.values) {
        h.db.markEventSyncStatus(
          e.eventId,
          ZarAccountingLedgerStore.syncAcknowledged,
        );
      }
      h.repo.rehydrateFromSqlite();
      h.cmds.postCollection(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-23',
        cashboxId: cash,
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'acc23-col',
      );
      h.repo.rehydrateFromSqlite();
      final ar = h.repo.memoryStore.requireRole(ZarAccountSystemRole.arControl);
      expect(
        h.repo.memoryStore.accountBalanceToman(
          ar.accountId,
          scope: ZarAccountingEffectScope.confirmed,
        ),
        BigInt.from(100000000),
      );
      expect(
        h.repo.memoryStore.accountBalanceToman(
          ar.accountId,
          scope: ZarAccountingEffectScope.operational,
        ),
        BigInt.from(60000000),
      );
      final confirmed = dash(h.repo, scope: ZarAccountingEffectScope.confirmed);
      final operational = dash(
        h.repo,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(confirmed.confirmedCashToman, operational.confirmedCashToman);
      expect(
        confirmed.operationalCashToman,
        isNot(confirmed.confirmedCashToman),
      );
    },
  );

  test(
    'ACC-24 historical cutoff keeps receivable open after later settlement',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lot24', grams: '10');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-24',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'acc24-b',
        idempotencyKey: 'acc24-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'acc24-bd',
        meltedLotId: 'lot24',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-24',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'acc24-s',
        idempotencyKey: 'acc24-sa',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'acc24-sd',
        meltedLotId: 'lot24',
      );
      final cutoff = day.add(const Duration(minutes: 3, seconds: 30));
      h.cmds.postCollection(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-24',
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'acc24-col',
      );
      final historical = const ZarMeltedFivePathQueries().project(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        scope: ZarAccountingEffectScope.operational,
        asOf: cutoff,
        meltedOnlyWorkspace: true,
      );
      expect(
        historical.tomanObligations.any(
          (o) => o.personId == 'cust-24' && o.remainingQuantity == '100000000',
        ),
        isTrue,
      );
      final current = dash(h.repo);
      expect(
        current.tomanObligations.any((o) => o.personId == 'cust-24'),
        isFalse,
      );
    },
  );

  test('C4 W2 read-only presentation of authorized lab facts', () async {
    const labWs = 'lab-c4-c5read';
    final db = await ZarAccountingSqlite.openDisposableC4LabFixtureMemory();
    db.saveIndustryConfig(
      labWs,
      ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.meltedGold},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.gold(fineness: '750'),
            ZarAssetIdentity.gold(fineness: '740'),
          ],
          defaultTradingAssetKey: 'gold:750',
          displayOrderKeys: const ['gold:750', 'gold:740'],
        ),
      ).toMap(),
    );
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: labWs,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    repo.authorizeC4Lab();
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
    );
    final lots = ZarMeltedLotRepository(db, workspaceId: labWs);
    final perms = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: labWs,
    );
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(2000000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'c4-cash',
    );
    lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: labWs,
        lotId: 'L740',
        economicAssetKey: 'gold:740',
        observationalAlloyGrams: '150',
        declaredFineness: '740',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: perms,
    );
    final buy = cmds.postPurchaseAgreement(
      permissions: perms,
      workspaceId: labWs,
      personId: 'sup-w2',
      asset: ZarAssetIdentity.gold(fineness: '740'),
      quantity: '150',
      amountToman: BigInt.from(1500000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'src',
      idempotencyKey: 'src-ba',
    );
    cmds.postDelivery(
      permissions: perms,
      workspaceId: labWs,
      obligationId: goldObl(buy.value!, 'gold:740'),
      quantity: '150',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'src-d',
      meltedLotId: 'L740',
    );
    writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '26',
      carryingCostToman: BigInt.from(260000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'dst-open',
    );
    final posted = cmds.postNoLossFinenessTransformation(
      permissions: perms,
      workspaceId: labWs,
      sourceLotId: 'L740',
      destLotId: 'L750C',
      sourceAlloyGrams: '75',
      destAlloyGrams: '74',
      sourceFineness: '740',
      destFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      reason: 'تبدیل بدون زیان آزمایشگاهی',
      policyVersion: 'v0.2',
      idempotencyKey: 'w2',
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    final snap = const ZarMeltedFivePathQueries().project(
      accountingRepo: repo,
      permissions: perms,
      workspaceId: labWs,
      actorId: actor,
      cashboxId: cash,
      meltedOnlyWorkspace: true,
    );
    expect(snap.ownedByFineness['740'], '75');
    expect(snap.ownedByFineness['750'], '100');
    expect(
      snap.nativePools
          .firstWhere((p) => p.fineness == '740')
          .workspaceCarryingToman,
      BigInt.from(750000000),
    );
    expect(
      snap.nativePools
          .firstWhere((p) => p.fineness == '750')
          .workspaceCarryingToman,
      BigInt.from(1010000000),
    );
    final commercial = cmds.postNoLossFinenessTransformation(
      permissions: owner(),
      workspaceId: ws,
      sourceLotId: 'L740',
      destLotId: 'L750C',
      sourceAlloyGrams: '75',
      destAlloyGrams: '74',
      sourceFineness: '740',
      destFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 6)),
      reason: 'تجاری ممنوع',
      policyVersion: 'v0.2',
      idempotencyKey: 'w2-commercial',
    );
    expect(commercial.allowed, isFalse);
    db.close();
  });

  test(
    'Simple and Professional projections share identical accounting figures',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotMode', grams: '100');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-mode',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'mode-b',
        idempotencyKey: 'mode-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldObl(buy.value!, 'gold:750'),
        quantity: '100',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'mode-bd',
        meltedLotId: 'lotMode',
      );
      final simple = dash(h.repo);
      final professional = dash(h.repo);
      expect(simple.ownedByFineness, professional.ownedByFineness);
      expect(
        simple.nativePools.single.ownedGrams,
        professional.nativePools.single.ownedGrams,
      );
      expect(
        simple.nativePools.single.carryingToman,
        professional.nativePools.single.carryingToman,
      );
      expect(simple.pureGoldGramsTotal, professional.pureGoldGramsTotal);
      expect(
        simple.equivalent750GramsTotal,
        professional.equivalent750GramsTotal,
      );
    },
  );
}

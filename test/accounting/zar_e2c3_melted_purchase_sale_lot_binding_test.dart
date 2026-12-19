import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-C3 independent oracles. Expected values are precomputed — not derived
/// from the engine under test.
void main() {
  const ws = 'ws-c3';
  const actor = 'owner-c3';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 19, 10);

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
    List<String> fineness = const ['750'],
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
  boot({
    List<String> fineness = const ['750', '740', '075', '1000'],
    bool withIndustryAuthority = false,
    String? path,
  }) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(ws, meltedCaps(fineness: fineness).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: withIndustryAuthority
          ? ZarLocalIndustryTradingAuthority(
              loadCapabilities: (id) {
                final raw = db.loadIndustryConfig(id);
                if (raw == null) return null;
                return ZarWorkspaceCapabilities.fromMap(raw);
              },
            )
          : null,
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
      idempotencyKey: 'c3-open-cash-$amount',
    );
  }

  void createLot({
    required ZarMeltedLotRepository lots,
    required String lotId,
    required String grams,
    String fineness = '750',
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
    String cashboxId = cash,
  }) {
    lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: lotId,
        economicAssetKey: 'gold:$fineness',
        observationalAlloyGrams: grams,
        declaredFineness: fineness,
        ownership: ownership,
        cashboxId: cashboxId,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
  }

  String cashQty(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      );

  String goldQty(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.parse(key),
        ownershipFilter: ZarOwnershipKind.owned,
      );

  BigInt carrying(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  BigInt recognizedAp(ZarPersistentAccountingRepository repo, String personId) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != personId) continue;
      if (o.economicKind != ZarObligationEconomicKind.recognizedPayable) {
        continue;
      }
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  BigInt recognizedAr(ZarPersistentAccountingRepository repo, String personId) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != personId) continue;
      if (o.economicKind != ZarObligationEconomicKind.recognizedReceivable) {
        continue;
      }
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  BigInt executoryToman(
    ZarPersistentAccountingRepository repo, {
    required String personId,
    required ZarObligationDirection direction,
  }) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != personId) continue;
      if (o.economicKind != ZarObligationEconomicKind.executoryTrade) continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (o.direction != direction) continue;
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  String goldOblRemain(
    ZarPersistentAccountingRepository repo,
    String obligationId,
  ) => repo.memoryStore.obligations[obligationId]!.remainingQuantity;

  BigInt roleBalance(ZarPersistentAccountingRepository repo, String role) {
    final acct = repo.memoryStore.requireRole(role);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in repo.memoryStore.journals.values) {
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

  int pendingOutbox(ZarAccountingSqlite db) {
    final backup = db.exportBackup(ws);
    final rows = ((backup['ops'] as Map)['syncOutbox'] as List);
    return rows.length;
  }

  Map<String, Object?> freeze(
    ZarAccountingSqlite db,
    ZarPersistentAccountingRepository repo,
  ) {
    final backup = db.exportBackup(ws);
    return {
      'events': repo.memoryStore.events.length,
      'journals': repo.memoryStore.journals.length,
      'movements': repo.memoryStore.movements.length,
      'outbox': pendingOutbox(db),
      'bindings': db.loadMeltedLotBindings(ws).length,
      'lots': db.loadMeltedLotsInternal(ws).length,
      'backupEvents': backup['events'],
    };
  }

  String goldReceiveObl(ZarPostingReceipt receipt, String key) => receipt
      .obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key)
      .obligationId;

  test(
    'T02 purchase 100g/1B partial then complete — unchanged oracle',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-1',
        asset: gold,
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't02',
        idempotencyKey: 't02-agree',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: obl,
              quantity: '40',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 't02-d1',
            )
            .allowed,
        isTrue,
      );
      expect(
        h.cmds
            .postPayment(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup-1',
              cashboxId: cash,
              amountToman: BigInt.from(300000000),
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 2)),
              idempotencyKey: 't02-p1',
            )
            .allowed,
        isTrue,
      );
      expect(goldQty(h.repo, 'gold:750'), '40');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(400000000));
      expect(recognizedAp(h.repo, 'sup-1'), BigInt.from(100000000));
      expect(
        executoryToman(
          h.repo,
          personId: 'sup-1',
          direction: ZarObligationDirection.deliver,
        ),
        BigInt.from(600000000),
      );
      expect(goldOblRemain(h.repo, obl), '60');
      expect(cashQty(h.repo), '700000000');

      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: obl,
              quantity: '60',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 3)),
              idempotencyKey: 't02-d2',
            )
            .allowed,
        isTrue,
      );
      // Each delivery slice creates a recognized AP; remaining 700M spans two
      // open payables, so settlement uses explicit obligation ids.
      final openAp = h.repo.memoryStore.obligations.values
          .where(
            (o) =>
                o.personId == 'sup-1' &&
                o.isRecognizedPayable &&
                o.isOpen &&
                o.assetIdentity.key == 'currency:TOMAN',
          )
          .toList();
      expect(openAp.length, 2);
      var paid = 0;
      for (final ap in openAp) {
        final pay = h.cmds.postPayment(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-1',
          cashboxId: cash,
          amountToman: BigInt.parse(ap.remainingQuantity),
          actorId: actor,
          effectiveAt: day.add(Duration(minutes: 4, seconds: paid)),
          obligationId: ap.obligationId,
          idempotencyKey: 't02-p2-$paid',
        );
        expect(pay.allowed, isTrue, reason: pay.denialFa);
        paid++;
      }
      expect(goldQty(h.repo, 'gold:750'), '100');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(1000000000));
      expect(recognizedAp(h.repo, 'sup-1'), BigInt.zero);
      expect(
        executoryToman(
          h.repo,
          personId: 'sup-1',
          direction: ZarObligationDirection.deliver,
        ),
        BigInt.zero,
      );
      expect(cashQty(h.repo), '0');
      h.db.close();
    },
  );

  test('T04 WAC COGS 320M / GP 70M / remaining 120g 1280M', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final gold = ZarAssetIdentity.gold(fineness: '750');
    Future<void> buy(String qty, BigInt amt, String trade, String k) async {
      final r = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-1',
        asset: gold,
        quantity: qty,
        amountToman: amt,
        actorId: actor,
        effectiveAt: day,
        tradeId: trade,
        idempotencyKey: '$k-a',
      );
      expect(r.allowed, isTrue, reason: r.denialFa);
      final obl = goldReceiveObl(r.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: obl,
              quantity: qty,
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: '$k-d',
            )
            .allowed,
        isTrue,
      );
      expect(
        h.cmds
            .postPayment(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup-1',
              cashboxId: cash,
              amountToman: amt,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 2)),
              idempotencyKey: '$k-p',
            )
            .allowed,
        isTrue,
      );
    }

    await buy('100', BigInt.from(1000000000), 't04-b1', 't04b1');
    await buy('50', BigInt.from(600000000), 't04-b2', 't04b2');
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-1',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 't04-s',
      idempotencyKey: 't04-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '30',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 4)),
            idempotencyKey: 't04-sd',
          )
          .allowed,
      isTrue,
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.cogs),
      BigInt.from(320000000),
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.revenueSales),
      BigInt.from(390000000),
    );
    expect(goldQty(h.repo, 'gold:750'), '120');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(1280000000));
    h.db.close();
  });

  test('F1 pooled WAC not lot costing; 8 events / 8 pending outbox', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final eventsBefore = h.repo.memoryStore.events.length;
    final outboxBefore = pendingOutbox(h.db);
    final gold = ZarAssetIdentity.gold(fineness: '750');

    Future<String> buyLot({
      required String lotId,
      required String qty,
      required BigInt amt,
      required String trade,
      required String prefix,
    }) async {
      createLot(lots: h.lots, lotId: lotId, grams: qty);
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f1',
        asset: gold,
        quantity: qty,
        amountToman: amt,
        actorId: actor,
        effectiveAt: day,
        tradeId: trade,
        idempotencyKey: '$prefix-a',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      final dlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: obl,
        quantity: qty,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: '$prefix-d',
        meltedLotId: lotId,
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      expect(
        h.cmds
            .postPayment(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup-f1',
              cashboxId: cash,
              amountToman: amt,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 2)),
              idempotencyKey: '$prefix-p',
            )
            .allowed,
        isTrue,
      );
      return obl;
    }

    await buyLot(
      lotId: 'lotA',
      qty: '60',
      amt: BigInt.from(540000000),
      trade: 'f1-a',
      prefix: 'f1a',
    );
    expect(h.repo.meltedLotRemainingGrams('lotA'), '60');
    await buyLot(
      lotId: 'lotB',
      qty: '40',
      amt: BigInt.from(460000000),
      trade: 'f1-b',
      prefix: 'f1b',
    );
    expect(h.repo.meltedLotRemainingGrams('lotB'), '40');
    expect(goldQty(h.repo, 'gold:750'), '100');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(1000000000));
    expect(cashQty(h.repo), '0');

    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-f1',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'f1-s',
      idempotencyKey: 'f1-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: sobl,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'f1-sd',
      meltedLotId: 'lotA',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);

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
    expect(h.repo.meltedLotRemainingGrams('lotA'), '30');
    expect(h.repo.meltedLotRemainingGrams('lotB'), '40');
    expect(goldQty(h.repo, 'gold:750'), '70');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(700000000));
    expect(recognizedAr(h.repo, 'cust-f1'), BigInt.from(390000000));
    expect(h.repo.memoryStore.events.length - eventsBefore, 8);
    expect(pendingOutbox(h.db) - outboxBefore, 8);

    // C1 observational grams are excluded from remaining.
    expect(
      h.lots
          .readLot(lotId: 'lotA', actorId: actor, trustedPermissions: owner())!
          .observationalAlloyGrams,
      '60',
    );
    final attributed = ZarMeltedLotC3Math.ownedAttributedGrams(
      bindings: h.db.loadMeltedLotBindings(ws),
      lots: h.db.loadMeltedLotsInternal(ws),
      economicAssetKey: 'gold:750',
    );
    expect(attributed, '70');
    expect(
      ZarMeltedLotC3Math.disclosedLegacyUnattributed(
        ownedInventoryGrams: goldQty(h.repo, 'gold:750'),
        ownedAttributedGrams: attributed,
      ),
      '0',
    );
    h.db.close();
  });

  test(
    'F2 distinct 740 vs 750 pools; reject cross-fineness settlement',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      Future<void> buy(String f, String qty, BigInt amt, String k) async {
        final r = h.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f2',
          asset: ZarAssetIdentity.gold(fineness: f),
          quantity: qty,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day,
          tradeId: 'f2-$k',
          idempotencyKey: 'f2-$k-a',
        );
        expect(r.allowed, isTrue, reason: r.denialFa);
        final obl = goldReceiveObl(r.value!, 'gold:$f');
        expect(
          h.cmds
              .postDelivery(
                permissions: owner(),
                workspaceId: ws,
                obligationId: obl,
                quantity: qty,
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'f2-$k-d',
              )
              .allowed,
          isTrue,
        );
      }

      await buy('740', '100', BigInt.from(1000000000), '740');
      await buy('750', '50', BigInt.from(600000000), '750');
      expect(goldQty(h.repo, 'gold:740'), '100');
      expect(carrying(h.repo, 'gold:740'), BigInt.from(1000000000));
      expect(goldQty(h.repo, 'gold:750'), '50');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(600000000));

      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f2',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'f2-s',
        idempotencyKey: 'f2-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sobl = goldReceiveObl(sell.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: sobl,
              quantity: '30',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 3)),
              idempotencyKey: 'f2-sd',
            )
            .allowed,
        isTrue,
      );
      expect(goldQty(h.repo, 'gold:750'), '20');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(240000000));
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(360000000),
      );

      final sell740 = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f2b',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'f2-s740',
        idempotencyKey: 'f2-s740-a',
      );
      expect(sell740.allowed, isTrue, reason: sell740.denialFa);
      final obl740 = goldReceiveObl(sell740.value!, 'gold:740');
      final before = freeze(h.db, h.repo);
      // Wrong-fineness lot cannot fulfil a 740 obligation.
      createLot(lots: h.lots, lotId: 'lot750x', grams: '20', fineness: '750');
      final cross = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: obl740,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'f2-cross',
        meltedLotId: 'lot750x',
      );
      expect(cross.allowed, isFalse);
      expect(freeze(h.db, h.repo)['events'], before['events']);
      expect(goldQty(h.repo, 'gold:740'), '100');
      expect(goldQty(h.repo, 'gold:750'), '20');
      h.db.close();
    },
  );

  test(
    'F3 assay append has no financial effect; mismatch blocks fresh COGS',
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
      expect(h.repo.memoryStore.events.length, 1); // opening cash only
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
      expect(h.repo.memoryStore.journals.length, 1); // cash contribution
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
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: obl,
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
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sobl = goldReceiveObl(sell.value!, 'gold:750');
      final before = freeze(h.db, h.repo);
      final blocked = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3, minutes: 1)),
        idempotencyKey: 'f3-sd',
        meltedLotId: 'L1',
      );
      expect(blocked.allowed, isFalse);
      expect(freeze(h.db, h.repo), before);
      expect(h.repo.meltedLotRemainingGrams('L1'), '10');
      h.db.close();
    },
  );

  test('F4 partial sale delivery + partial collection', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-f4',
      asset: gold,
      quantity: '100',
      amountToman: BigInt.from(1000000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'f4-b',
      idempotencyKey: 'f4-ba',
    );
    final bobl = goldReceiveObl(buy.value!, 'gold:750');
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: bobl,
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'f4-bd',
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
    expect(goldQty(h.repo, 'gold:750'), '100');
    expect(cashQty(h.repo), '0');

    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-f4',
      asset: gold,
      quantity: '60',
      amountToman: BigInt.from(780000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'f4-s',
      idempotencyKey: 'f4-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '30',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 4)),
            idempotencyKey: 'f4-sd',
          )
          .allowed,
      isTrue,
    );
    expect(goldQty(h.repo, 'gold:750'), '70');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(700000000));
    expect(goldOblRemain(h.repo, sobl), '30');
    expect(
      executoryToman(
        h.repo,
        personId: 'cust-f4',
        direction: ZarObligationDirection.receive,
      ),
      BigInt.from(390000000),
    );
    expect(recognizedAr(h.repo, 'cust-f4'), BigInt.from(390000000));
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.revenueSales),
      BigInt.from(390000000),
    );
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.cogs),
      BigInt.from(300000000),
    );

    expect(
      h.cmds
          .postCollection(
            permissions: owner(),
            workspaceId: ws,
            personId: 'cust-f4',
            cashboxId: cash,
            amountToman: BigInt.from(150000000),
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 5)),
            idempotencyKey: 'f4-c',
          )
          .allowed,
      isTrue,
    );
    expect(recognizedAr(h.repo, 'cust-f4'), BigInt.from(240000000));
    expect(cashQty(h.repo), '150000000');
    expect(
      executoryToman(
        h.repo,
        personId: 'cust-f4',
        direction: ZarObligationDirection.receive,
      ),
      BigInt.from(390000000),
    );
    h.db.close();
  });

  test(
    'F5 native gold obligation; reject wrong-fineness / implicit convert',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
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
      final bobl = goldReceiveObl(buy.value!, 'gold:740');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: bobl,
        quantity: '50',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'f5-bd',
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
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sobl = goldReceiveObl(sell.value!, 'gold:740');
      expect(goldOblRemain(h.repo, sobl), '50');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: sobl,
              quantity: '20',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 3)),
              idempotencyKey: 'f5-sd',
            )
            .allowed,
        isTrue,
      );
      expect(goldOblRemain(h.repo, sobl), '30');
      expect(recognizedAr(h.repo, 'cust-f5'), BigInt.from(200000000));
      expect(goldQty(h.repo, 'gold:740'), '30');

      // Purchase 750 then try to deliver 740 obligation from 750 lot.
      createLot(lots: h.lots, lotId: 'lot750', grams: '10', fineness: '750');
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
      final o750 = goldReceiveObl(buy750.value!, 'gold:750');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: o750,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'f5-b750-d',
        meltedLotId: 'lot750',
      );
      final before = freeze(h.db, h.repo);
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
      expect(freeze(h.db, h.repo)['events'], before['events']);
      expect(goldOblRemain(h.repo, sobl), '30');

      // Implicit conversion of gold obligation into Toman collection must fail.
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
      expect(goldOblRemain(h.repo, sobl), '30');
      h.db.close();
    },
  );

  test(
    'F6 original-cost sale return then full WAC depletion to zero',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      final gold = ZarAssetIdentity.gold(fineness: '750');
      Future<void> buy(String qty, BigInt amt, String k) async {
        final r = h.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f6',
          asset: gold,
          quantity: qty,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day,
          tradeId: 'f6-$k',
          idempotencyKey: 'f6-$k-a',
        );
        final obl = goldReceiveObl(r.value!, 'gold:750');
        h.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: obl,
          quantity: qty,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'f6-$k-d',
        );
        h.cmds.postPayment(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-f6',
          cashboxId: cash,
          amountToman: amt,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          idempotencyKey: 'f6-$k-p',
        );
      }

      await buy('100', BigInt.from(1000000000), 'b1');
      await buy('50', BigInt.from(600000000), 'b2');
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f6',
        asset: gold,
        quantity: '30',
        amountToman: BigInt.from(390000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'f6-s',
        idempotencyKey: 'f6-sa',
      );
      final sobl = goldReceiveObl(sell.value!, 'gold:750');
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '30',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'f6-sd',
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
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.zero,
        reason: 'original COGS 320M restored on T04 sale return',
      );

      final sellAll = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-f6b',
        asset: gold,
        quantity: '150',
        amountToman: BigInt.from(2000000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        tradeId: 'f6-s2',
        idempotencyKey: 'f6-s2a',
      );
      final o2 = goldReceiveObl(sellAll.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: o2,
              quantity: '150',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 7)),
              idempotencyKey: 'f6-s2d',
            )
            .allowed,
        isTrue,
      );
      expect(goldQty(h.repo, 'gold:750'), '0');
      expect(
        h.repo.memoryStore.costLayerForAsset('gold:750')?.remainingQuantity ??
            '0',
        '0',
      );
      expect(
        h.repo.memoryStore.costLayerForAsset('gold:750')?.carryingCostToman ??
            BigInt.zero,
        BigInt.zero,
      );
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(1600000000),
      );
      h.db.close();
    },
  );

  test('F6 lot-bound sale return restores original lot remaining', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotR', grams: '60');
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r',
      asset: gold,
      quantity: '60',
      amountToman: BigInt.from(540000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'ret-b',
      idempotencyKey: 'ret-ba',
    );
    final bobl = goldReceiveObl(buy.value!, 'gold:750');
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: bobl,
      quantity: '60',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'ret-bd',
      meltedLotId: 'lotR',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-r',
      asset: gold,
      quantity: '30',
      amountToman: BigInt.from(390000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'ret-s',
      idempotencyKey: 'ret-sa',
    );
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: sobl,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      idempotencyKey: 'ret-sd',
      meltedLotId: 'lotR',
    );
    expect(h.repo.meltedLotRemainingGrams('lotR'), '30');
    final ret = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sdlv.value!.event.eventId,
      personId: 'cust-r',
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      reason: 'برگشت به محموله اصلی',
      idempotencyKey: 'ret-r',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(h.repo.meltedLotRemainingGrams('lotR'), '60');
    h.db.close();
  });

  test('F7 display-only calculation posts nothing', () async {
    final h = await boot();
    final before = freeze(h.db, h.repo);
    expect(
      ZarMeltedQuotationMath.equivalentGramsDisplay(
        actualAlloyGrams: '100',
        fineness: 740,
        referenceFineness: 750,
      ),
      '98.666666666667',
    );
    expect(freeze(h.db, h.repo), before);
    expect(h.db.loadMeltedLotBindings(ws), isEmpty);
    h.db.close();
  });

  test('Q7 agreed 295M posts; preview 296M is not authoritative', () async {
    final h = await boot(fineness: const ['740']);
    final preview = ZarMeltedQuotationEnvelope.preview(
      quoteId: 'q7-c3',
      actualAlloyGramsN: '100',
      finenessF: 740,
      quotationTomanQ: BigInt.from(3000000),
      referenceWeightGramsWRef: '1',
      referenceFinenessFRef: 750,
      referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
      quoteSource: 'board',
      quotedAt: day,
    );
    expect(preview.previewConsiderationToman, BigInt.from(296000000));
    final accepted = preview.accept(
      agreedConsiderationToman: BigInt.from(295000000),
      negotiationNote: 'مذاکره',
      acceptedAt: day.add(const Duration(minutes: 1)),
    );
    final posted = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-q7',
      asset: ZarAssetIdentity.gold(fineness: '740'),
      quantity: '100',
      amountToman: BigInt.from(295000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'q7-t',
      idempotencyKey: 'q7-a',
      acceptedQuotation: accepted,
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    final toman = posted.value!.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == 'currency:TOMAN',
    );
    expect(toman.originalQuantity, '295000000');

    final previewAmount = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-q7b',
      asset: ZarAssetIdentity.gold(fineness: '740'),
      quantity: '100',
      amountToman: BigInt.from(296000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'q7-bad',
      idempotencyKey: 'q7-bad',
      acceptedQuotation: accepted,
    );
    expect(previewAmount.allowed, isFalse);

    final replay = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-q7',
      asset: ZarAssetIdentity.gold(fineness: '740'),
      quantity: '100',
      amountToman: BigInt.from(295000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'q7-t',
      idempotencyKey: 'q7-a',
      acceptedQuotation: accepted,
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(replay.value!.replayed, isTrue);
    h.db.close();
  });

  test('negatives preserve durable financial/lot/outbox state', () async {
    final h = await boot(withIndustryAuthority: true, fineness: const ['750']);
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotN', grams: '40');
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-n',
      asset: gold,
      quantity: '40',
      amountToman: BigInt.from(400000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'n-b',
      idempotencyKey: 'n-ba',
    );
    final obl = goldReceiveObl(buy.value!, 'gold:750');
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'n-bd',
      meltedLotId: 'lotN',
    );
    final before = freeze(h.db, h.repo);

    expect(
      h.cmds
          .postPurchaseAgreement(
            permissions: ZarUserPermissionSnapshot.localOwner(
              userId: actor,
              workspaceId: 'other-ws',
            ),
            workspaceId: ws,
            personId: 'sup-n',
            asset: gold,
            quantity: '1',
            amountToman: BigInt.from(1000),
            actorId: actor,
            effectiveAt: day,
            tradeId: 'n-ws',
            idempotencyKey: 'n-ws',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postPurchaseAgreement(
            permissions: owner(),
            workspaceId: ws,
            personId: 'sup-n',
            asset: ZarAssetIdentity.gold(fineness: '740'),
            quantity: '1',
            amountToman: BigInt.from(1000),
            actorId: actor,
            effectiveAt: day,
            tradeId: 'n-asset',
            idempotencyKey: 'n-asset',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: obl,
            quantity: '1',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 2)),
            idempotencyKey: 'n-over',
            meltedLotId: 'lotN',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: obl,
            quantity: '1',
            cashboxId: 'other-cash',
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 2)),
            idempotencyKey: 'n-cash',
            meltedLotId: 'lotN',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postPayment(
            permissions: owner(),
            workspaceId: ws,
            personId: 'sup-n',
            cashboxId: cash,
            amountToman: BigInt.from(400000001),
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 3)),
            idempotencyKey: 'n-overpay',
          )
          .allowed,
      isFalse,
    );

    createLot(
      lots: h.lots,
      lotId: 'lotCust',
      grams: '5',
      ownership: ZarOwnershipKind.consignment,
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-n',
      asset: gold,
      quantity: '5',
      amountToman: BigInt.from(60000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      tradeId: 'n-s',
      idempotencyKey: 'n-sa',
    );
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 5)),
            idempotencyKey: 'n-cust',
            meltedLotId: 'lotCust',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 5)),
            idempotencyKey: 'n-wronglot',
            meltedLotId: 'missing-lot',
          )
          .allowed,
      isFalse,
    );
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '50',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 5)),
            idempotencyKey: 'n-overdlv',
            meltedLotId: 'lotN',
          )
          .allowed,
      isFalse,
    );

    final changed = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-n',
      asset: gold,
      quantity: '40',
      amountToman: BigInt.from(400000001),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'n-b',
      idempotencyKey: 'n-ba',
    );
    expect(changed.allowed, isFalse);

    h.repo.memoryStore.openPeriod = ZarAccountingOpenPeriod(
      periodId: 'period-open',
      workspaceId: ws,
      label: 'locked',
      startsAt: DateTime.utc(2020, 1, 1),
      endsAt: DateTime.utc(2099, 12, 31),
      locked: true,
    );
    expect(
      h.cmds
          .postSaleAgreement(
            permissions: owner(),
            workspaceId: ws,
            personId: 'cust-n',
            asset: gold,
            quantity: '1',
            amountToman: BigInt.from(1000),
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 6)),
            tradeId: 'n-lock',
            idempotencyKey: 'n-lock',
          )
          .allowed,
      isFalse,
    );

    // Sale agreement is a successful fresh event; rejected ops after it
    // must not add more.
    final afterSaleAgree = freeze(h.db, h.repo);
    expect(afterSaleAgree['events'], (before['events'] as int) + 1);
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 7)),
            idempotencyKey: 'n-cust-2',
            meltedLotId: 'lotCust',
          )
          .allowed,
      isFalse,
    );
    expect(freeze(h.db, h.repo)['events'], afterSaleAgree['events']);
    expect(h.repo.meltedLotRemainingGrams('lotN'), '40');
    h.db.close();
  });

  test(
    'injected failure between accounting and lot writes rolls back',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotF', grams: '10');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-f',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'fail-b',
        idempotencyKey: 'fail-ba',
      );
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      final before = freeze(h.db, h.repo);
      expect(
        () => h.repo.runAtomic((postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: ws,
              idempotencyKey: 'fail-d',
              actorId: actor,
              economicType: ZarSettlementEconomicType.delivery,
              effectiveAt: day.add(const Duration(minutes: 1)),
              payload: {
                'obligationId': obl,
                'quantity': '10',
                'cashboxId': cash,
                'transferControl': true,
                'meltedLotId': 'lotF',
              },
            ),
          );
        }, debugFailAt: 'after_accounting_before_lot'),
        throwsFormatException,
      );
      expect(freeze(h.db, h.repo)['events'], before['events']);
      expect(h.repo.meltedLotRemainingGrams('lotF'), '0');
      expect(goldQty(h.repo, 'gold:750'), '0');
      h.db.close();
    },
  );

  test(
    'SQLite reopen + backup/restore preserve C3 remaining; malformed reject',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c3-dur-');
      final path = '${dir.path}/acct.db';
      late Map<String, Object?> backup;
      {
        final h = await boot(path: path);
        seedCash(h.writer, BigInt.from(1000000000));
        createLot(lots: h.lots, lotId: 'lotD', grams: '20');
        final buy = h.cmds.postPurchaseAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'sup-d',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '20',
          amountToman: BigInt.from(200000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'dur-b',
          idempotencyKey: 'dur-ba',
        );
        final obl = goldReceiveObl(buy.value!, 'gold:750');
        h.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: obl,
          quantity: '20',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dur-bd',
          meltedLotId: 'lotD',
        );
        expect(h.repo.meltedLotRemainingGrams('lotD'), '20');
        backup = h.db.exportBackup(ws);
        expect(backup['schemaVersion'], 8);
        expect(backup.containsKey('meltedLotBindings'), isTrue);
        h.db.close();
      }
      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
        expect(repo.meltedLotRemainingGrams('lotD'), '20');
        db.close();
      }
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(backup, targetWorkspaceId: ws);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
        expect(repo.meltedLotRemainingGrams('lotD'), '20');

        final bad = Map<String, Object?>.from(backup);
        final block = Map<String, Object?>.from(
          bad['meltedLotBindings'] as Map,
        );
        final rows = [
          for (final r in (block['rows'] as List))
            Map<String, Object?>.from(r as Map),
        ];
        rows.first['lot_id'] = 'no-such-lot';
        bad['meltedLotBindings'] = {'rows': rows};
        expect(
          () => db.restoreBackup(bad, targetWorkspaceId: ws),
          throwsFormatException,
        );
        expect(repo.meltedLotRemainingGrams('lotD'), '20');
        db.close();
      }
    },
  );

  test('purchase return decreases bound lot remaining', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotP', grams: '20');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-p',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '20',
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'pr-b',
      idempotencyKey: 'pr-ba',
    );
    final obl = goldReceiveObl(buy.value!, 'gold:750');
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'pr-bd',
      meltedLotId: 'lotP',
    );
    expect(h.repo.meltedLotRemainingGrams('lotP'), '20');
    final ret = h.cmds.postPurchaseReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: dlv.value!.event.eventId,
      personId: 'sup-p',
      quantity: '5',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      reason: 'برگشت خرید جزئی',
      idempotencyKey: 'pr-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(h.repo.meltedLotRemainingGrams('lotP'), '15');
    expect(goldQty(h.repo, 'gold:750'), '15');
    h.db.close();
  });

  test(
    'canonical gold:075 / gold:1000 posts; alias gold:0740 rejected',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(100000000));
      final a = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-id',
        asset: ZarAssetIdentity.parse('gold:075'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'id-075',
        idempotencyKey: 'id-075',
      );
      expect(a.allowed, isTrue, reason: a.denialFa);
      final b = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-id',
        asset: ZarAssetIdentity.parse('gold:1000'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'id-1000',
        idempotencyKey: 'id-1000',
      );
      expect(b.allowed, isTrue, reason: b.denialFa);
      final alias = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-id',
        asset: ZarAssetIdentity.gold(fineness: '0740'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'id-alias',
        idempotencyKey: 'id-alias',
      );
      expect(alias.allowed, isFalse);
      h.db.close();
    },
  );

  test(
    'advance then delivery recognition; payment does not imply delivery',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-adv',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'adv-b',
        idempotencyKey: 'adv-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      expect(goldQty(h.repo, 'gold:750'), '0');
      final adv = h.cmds.postSupplierPrepayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-adv',
        cashboxId: cash,
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'adv-b',
        idempotencyKey: 'adv-p',
      );
      expect(adv.allowed, isTrue, reason: adv.denialFa);
      expect(goldQty(h.repo, 'gold:750'), '0');
      expect(recognizedAp(h.repo, 'sup-adv'), BigInt.zero);
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: obl,
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 2)),
              idempotencyKey: 'adv-d',
            )
            .allowed,
        isTrue,
      );
      expect(goldQty(h.repo, 'gold:750'), '10');
      h.db.close();
    },
  );

  test('authorization and quotation negatives freeze durable state', () async {
    final h = await boot(withIndustryAuthority: true, fineness: const ['750']);
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotZ', grams: '20');
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-z',
      asset: gold,
      quantity: '20',
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'z-b',
      idempotencyKey: 'z-ba',
    );
    final obl = goldReceiveObl(buy.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: obl,
            quantity: '20',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'z-bd',
            meltedLotId: 'lotZ',
          )
          .allowed,
      isTrue,
    );

    void rejectUnchanged(ZarFinancialCommandResult<dynamic> result) {
      expect(result.allowed, isFalse, reason: result.denialFa);
    }

    var before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postPurchaseAgreement(
        permissions: ZarUserPermissionSnapshot.denied(actor),
        workspaceId: ws,
        personId: 'sup-z',
        asset: gold,
        quantity: '1',
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'z-perm',
        idempotencyKey: 'z-perm',
      ),
    );
    expect(freeze(h.db, h.repo), before);

    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-z',
        asset: gold,
        quantity: '1',
        amountToman: BigInt.from(1000),
        actorId: 'other-actor',
        effectiveAt: day,
        tradeId: 'z-actor',
        idempotencyKey: 'z-actor',
      ),
    );
    expect(freeze(h.db, h.repo), before);

    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'other-person',
        cashboxId: cash,
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'z-person',
      ),
    );
    expect(freeze(h.db, h.repo), before);

    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-z',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(130000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'z-s',
      idempotencyKey: 'z-sa',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '10',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 4)),
            idempotencyKey: 'z-sd',
            meltedLotId: 'lotZ',
          )
          .allowed,
      isTrue,
    );
    expect(h.repo.meltedLotRemainingGrams('lotZ'), '10');

    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'z-dup',
        meltedLotId: 'lotZ',
      ),
    );
    expect(freeze(h.db, h.repo), before);
    expect(h.repo.meltedLotRemainingGrams('lotZ'), '10');

    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postCollection(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-z',
        cashboxId: cash,
        amountToman: BigInt.from(130000001),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        idempotencyKey: 'z-overcol',
      ),
    );
    expect(freeze(h.db, h.repo), before);

    final preview = ZarMeltedQuotationEnvelope.preview(
      quoteId: 'q-z',
      actualAlloyGramsN: '10',
      finenessF: 750,
      quotationTomanQ: BigInt.from(3000000),
      referenceWeightGramsWRef: '1',
      referenceFinenessFRef: 750,
      referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
      quoteSource: 'board',
      quotedAt: day,
    );
    final accepted = preview.accept(
      agreedConsiderationToman: BigInt.from(40000000),
      negotiationNote: 'مذاکره',
      acceptedAt: day,
    );
    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-z2',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '10',
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'z-qfin',
        idempotencyKey: 'z-qfin',
        acceptedQuotation: accepted,
      ),
    );
    expect(freeze(h.db, h.repo), before);

    final postedQuote = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-zq',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(40000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 8)),
      tradeId: 'z-q',
      idempotencyKey: 'z-qa',
      acceptedQuotation: accepted,
    );
    expect(postedQuote.allowed, isTrue, reason: postedQuote.denialFa);
    final otherQuote =
        ZarMeltedQuotationEnvelope.preview(
          quoteId: 'q-z-other',
          actualAlloyGramsN: '10',
          finenessF: 750,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
          quoteSource: 'board',
          quotedAt: day,
        ).accept(
          agreedConsiderationToman: BigInt.from(40000000),
          negotiationNote: 'مذاکره',
          acceptedAt: day,
        );
    before = freeze(h.db, h.repo);
    rejectUnchanged(
      h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-zq',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        tradeId: 'z-q',
        idempotencyKey: 'z-qa',
        acceptedQuotation: otherQuote,
      ),
    );
    expect(freeze(h.db, h.repo), before);
    h.db.close();
  });

  test('pending assay and missing cost basis block fresh COGS', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotPend', grams: '10');
    h.lots.appendAssay(
      record: ZarMeltedAssayRecord(
        workspaceId: ws,
        assayId: 'as-pend',
        lotId: 'lotPend',
        declaredFinenessContext: '750',
        status: ZarMeltedAssayStatus.pending,
        actorId: actor,
        recordedAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-pend',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'pend-b',
      idempotencyKey: 'pend-ba',
    );
    final obl = goldReceiveObl(buy.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: obl,
            quantity: '10',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'pend-bd',
            meltedLotId: 'lotPend',
          )
          .allowed,
      isTrue,
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-pend',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(130000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'pend-s',
      idempotencyKey: 'pend-sa',
    );
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    final before = freeze(h.db, h.repo);
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: sobl,
            quantity: '10',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 3)),
            idempotencyKey: 'pend-sd',
            meltedLotId: 'lotPend',
          )
          .allowed,
      isFalse,
    );
    expect(freeze(h.db, h.repo), before);
    expect(h.repo.meltedLotRemainingGrams('lotPend'), '10');

    final empty = await boot();
    seedCash(empty.writer, BigInt.from(100000000));
    final noCostSell = empty.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-nocost',
      asset: gold,
      quantity: '5',
      amountToman: BigInt.from(60000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'nocost-s',
      idempotencyKey: 'nocost-sa',
    );
    expect(noCostSell.allowed, isTrue, reason: noCostSell.denialFa);
    final noCostObl = goldReceiveObl(noCostSell.value!, 'gold:750');
    final emptyBefore = freeze(empty.db, empty.repo);
    expect(
      empty.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: noCostObl,
            quantity: '5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'nocost-sd',
          )
          .allowed,
      isFalse,
    );
    expect(freeze(empty.db, empty.repo), emptyBefore);
    h.db.close();
    empty.db.close();
  });

  test(
    'schema-7 backup restore and schema-8 missing bindings fail-closed',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotS', grams: '12');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-s',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '12',
        amountToman: BigInt.from(120000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'sch-b',
        idempotencyKey: 'sch-ba',
      );
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: obl,
        quantity: '12',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'sch-bd',
        meltedLotId: 'lotS',
      );
      final backup8 = h.db.exportBackup(ws);
      expect(backup8['schemaVersion'], 8);
      h.db.close();

      final schema7 = Map<String, Object?>.from(backup8)
        ..['schemaVersion'] = 7
        ..remove('meltedLotBindings');
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(schema7, targetWorkspaceId: ws);
        expect(db.loadMeltedLotsInternal(ws).containsKey('lotS'), isTrue);
        expect(db.loadMeltedLotBindings(ws), isEmpty);
        db.close();
      }
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(backup8, targetWorkspaceId: ws);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
        expect(repo.meltedLotRemainingGrams('lotS'), '12');
        final missing = Map<String, Object?>.from(backup8)
          ..remove('meltedLotBindings');
        expect(
          () => db.restoreBackup(missing, targetWorkspaceId: ws),
          throwsFormatException,
        );
        expect(repo.meltedLotRemainingGrams('lotS'), '12');
        db.close();
      }
    },
  );

  test(
    'disabled melted industry or missing gold asset rejects new trade',
    () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      db.saveIndustryConfig(
        ws,
        ZarWorkspaceCapabilities(
          enabledActivities: {ZarBusinessActivity.currencyFx},
          tradingAssets: ZarEnabledTradingAssets(
            identities: [ZarAssetIdentity.currency('USD')],
            defaultTradingAssetKey: 'currency:USD',
            displayOrderKeys: const ['currency:USD'],
          ),
        ).toMap(),
      );
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: (id) {
            final raw = db.loadIndustryConfig(id);
            if (raw == null) return null;
            return ZarWorkspaceCapabilities.fromMap(raw);
          },
        ),
      );
      seedCash(ZarCanonicalLiveWriter(repo), BigInt.from(100000000));
      final before = freeze(db, repo);
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup-ind',
              asset: ZarAssetIdentity.gold(fineness: '750'),
              quantity: '1',
              amountToman: BigInt.from(1000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'ind-b',
              idempotencyKey: 'ind-b',
            )
            .allowed,
        isFalse,
      );
      expect(freeze(db, repo), before);
      db.close();
    },
  );
}

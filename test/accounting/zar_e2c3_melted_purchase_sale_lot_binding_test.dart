import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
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
    bool withIndustryAuthority = true,
    String? path,
    List<String> cashboxIds = const [cash],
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
    repo.bootstrapLab(cashboxIds: cashboxIds, actorId: actor);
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
    var lineCount = 0;
    for (final j in repo.memoryStore.journals.values) {
      lineCount += j.lines.length;
    }
    return {
      'events': repo.memoryStore.events.length,
      'journals': repo.memoryStore.journals.length,
      'lines': lineCount,
      'movements': repo.memoryStore.movements.length,
      'obligations': repo.memoryStore.obligations.length,
      'costLayers': repo.memoryStore.costLayers.length,
      'outbox': pendingOutbox(db),
      'bindings': db.loadMeltedLotBindings(ws).length,
      'lots': db.loadMeltedLotsInternal(ws).length,
      'assays':
          (((backup['meltedAssays'] as Map?)?['rows'] as List?) ?? const [])
              .length,
      'durable': backup,
    };
  }

  void expectDurableFrozen(
    Map<String, Object?> after,
    Map<String, Object?> before,
  ) {
    expect(after['durable'], before['durable']);
    expect(after['events'], before['events']);
    expect(after['bindings'], before['bindings']);
    expect(after['lots'], before['lots']);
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
    final afterSale = freeze(h.db, h.repo);
    final replaySame = h.cmds.postDelivery(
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
    expect(replaySame.allowed, isTrue, reason: replaySame.denialFa);
    expect(replaySame.value!.replayed, isTrue);
    expectDurableFrozen(freeze(h.db, h.repo), afterSale);
    final replayChanged = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: sobl,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'f1-sd',
      meltedLotId: 'lotB',
    );
    expect(replayChanged.allowed, isFalse);
    expectDurableFrozen(freeze(h.db, h.repo), afterSale);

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
      // Wrong-fineness lot cannot fulfil a 740 obligation.
      createLot(lots: h.lots, lotId: 'lot750x', grams: '20', fineness: '750');
      final before = freeze(h.db, h.repo);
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
      expectDurableFrozen(freeze(h.db, h.repo), before);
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
      expectDurableFrozen(freeze(h.db, h.repo), before);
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
    final dir = await Directory.systemTemp.createTemp('e2c3-q7-');
    final path = '${dir.path}/acct.db';
    final h = await boot(fineness: const ['740'], path: path);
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

    seedCash(h.writer, BigInt.from(500000000));
    createLot(lots: h.lots, lotId: 'lotQ7', grams: '100', fineness: '740');
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldReceiveObl(posted.value!, 'gold:740'),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'q7-d',
      meltedLotId: 'lotQ7',
    );
    expect(dlv.allowed, isTrue, reason: dlv.denialFa);
    expect(
      roleBalance(h.repo, ZarAccountSystemRole.apControl),
      BigInt.from(295000000),
    );
    expect(goldQty(h.repo, 'gold:740'), '100');
    expect(h.repo.meltedLotRemainingGrams('lotQ7'), '100');
    final q7Backup = h.db.exportBackup(ws);
    final q7Events = ((q7Backup['events'] as Map)['rows'] as List)
        .cast<Map>()
        .map((r) => jsonDecode(r['payload_json'] as String) as Map)
        .where((p) => p['agreedConsiderationToman'] != null)
        .toList();
    expect(q7Events, isNotEmpty);
    expect(q7Events.first['agreedConsiderationToman'], '295000000');
    expect(
      q7Events.any((p) => p['agreedConsiderationToman'] == '296000000'),
      isFalse,
    );
    h.db.close();
    final db = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    expect(goldQty(repo, 'gold:740'), '100');
    expect(repo.meltedLotRemainingGrams('lotQ7'), '100');
    expect(
      roleBalance(repo, ZarAccountSystemRole.apControl),
      BigInt.from(295000000),
    );
    db.close();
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
    expectDurableFrozen(freeze(h.db, h.repo), afterSaleAgree);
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
      expectDurableFrozen(freeze(h.db, h.repo), before);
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
        expect(backup['schemaVersion'], ZarAccountingSqlite.schemaVersion);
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
      expect(backup8['schemaVersion'], ZarAccountingSqlite.schemaVersion);
      h.db.close();

      final schema7 = Map<String, Object?>.from(backup8)
        ..['schemaVersion'] = 7
        ..remove('meltedLotBindings');
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        expect(
          () => db.restoreBackup(schema7, targetWorkspaceId: ws),
          throwsFormatException,
        );
        expect(db.loadMeltedLotBindings(ws), isEmpty);
        db.close();
      }
      {
        final h7 = await boot();
        createLot(lots: h7.lots, lotId: 'lotC1', grams: '8');
        final genuine = Map<String, Object?>.from(h7.db.exportBackup(ws))
          ..['schemaVersion'] = 7
          ..remove('meltedLotBindings');
        h7.db.close();
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(genuine, targetWorkspaceId: ws);
        expect(db.loadMeltedLotsInternal(ws).containsKey('lotC1'), isTrue);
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

  test(
    'C3-R1 fractional observational cap rejects over-cap lot receive',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotFrac', grams: '1.5');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-frac',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'frac-b',
        idempotencyKey: 'frac-ba',
      );
      final obl = goldReceiveObl(buy.value!, 'gold:750');
      final before = freeze(h.db, h.repo);
      final dlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: obl,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'frac-bd',
        meltedLotId: 'lotFrac',
      );
      expect(dlv.allowed, isFalse);
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(h.repo.meltedLotRemainingGrams('lotFrac'), '0');
      h.db.close();
    },
  );

  test(
    'C3-R2 transferControl false with lotId rejects owned delivery',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotTc', grams: '10');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-tc',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'tc-b',
        idempotencyKey: 'tc-ba',
      );
      final bobl = goldReceiveObl(buy.value!, 'gold:750');
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: bobl,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'tc-bd',
        meltedLotId: 'lotTc',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-tc',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'tc-s',
        idempotencyKey: 'tc-sa',
      );
      final sobl = goldReceiveObl(sell.value!, 'gold:750');
      final before = freeze(h.db, h.repo);
      final bad = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sobl,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'tc-sd-bad',
        meltedLotId: 'lotTc',
        transferControl: false,
      );
      expect(bad.allowed, isFalse);
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(h.repo.meltedLotRemainingGrams('lotTc'), '10');
      h.db.close();
    },
  );

  test(
    'C3-R5 explicit quote path rejects without industry authority',
    () async {
      final h = await boot(withIndustryAuthority: false);
      seedCash(h.writer, BigInt.from(100000000));
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r5-q',
        actualAlloyGramsN: '1',
        finenessF: 750,
        quotationTomanQ: BigInt.from(1000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: day,
      );
      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.from(1000000),
        acceptedAt: day,
      );
      final before = freeze(h.db, h.repo);
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r5',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r5',
        idempotencyKey: 'r5-a',
        acceptedQuotation: accepted,
      );
      expect(buy.allowed, isFalse);
      expect(buy.denialCode, 'industry_config_unavailable');
      expectDurableFrozen(freeze(h.db, h.repo), before);
      h.db.close();
    },
  );

  test('C3-R1 fractional 1.5g receive/sale/return and excess reject', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotF15', grams: '10');
    final gold = ZarAssetIdentity.gold(fineness: '750');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-f15',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'f15-b',
      idempotencyKey: 'f15-ba',
    );
    final obl = goldReceiveObl(buy.value!, 'gold:750');
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: obl,
            quantity: '1.5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'f15-bd',
            meltedLotId: 'lotF15',
          )
          .allowed,
      isTrue,
    );
    expect(h.repo.meltedLotRemainingGrams('lotF15'), '1.5');
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-f15',
      asset: gold,
      quantity: '1.5',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'f15-s',
      idempotencyKey: 'f15-sa',
    );
    final sobl = goldReceiveObl(sell.value!, 'gold:750');
    final beforeExcess = freeze(h.db, h.repo);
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
            idempotencyKey: 'f15-sd-bad',
            meltedLotId: 'lotF15',
          )
          .allowed,
      isFalse,
    );
    expectDurableFrozen(freeze(h.db, h.repo), beforeExcess);
    final sdlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: sobl,
      quantity: '1.5',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      idempotencyKey: 'f15-sd',
      meltedLotId: 'lotF15',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
    expect(h.repo.meltedLotRemainingGrams('lotF15'), '0');
    expect(
      h.cmds
          .postSaleReturn(
            permissions: owner(),
            workspaceId: ws,
            originalEventId: sdlv.value!.event.eventId,
            personId: 'cust-f15',
            quantity: '1.5',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 4)),
            reason: 'برگشت کسری',
            idempotencyKey: 'f15-r',
          )
          .allowed,
      isTrue,
    );
    expect(h.repo.meltedLotRemainingGrams('lotF15'), '1.5');
    h.db.close();
  });

  test(
    'C3-R2 two cashboxes: no-lot sale cannot use other-box legacy',
    () async {
      const boxB = 'boxB';
      final h = await boot(cashboxIds: const [cash, boxB]);
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotA', grams: '10');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buyA = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-a',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'cb-a',
        idempotencyKey: 'cb-aa',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buyA.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'cb-ad',
        meltedLotId: 'lotA',
      );
      final buyB = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-b',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'cb-b',
        idempotencyKey: 'cb-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buyB.value!, 'gold:750'),
        quantity: '10',
        cashboxId: boxB,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'cb-bd',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-cb',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'cb-s',
        idempotencyKey: 'cb-sa',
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
              effectiveAt: day.add(const Duration(minutes: 5)),
              idempotencyKey: 'cb-sd-nolot',
            )
            .allowed,
        isFalse,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: sobl,
              quantity: '10',
              cashboxId: boxB,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 5)),
              idempotencyKey: 'cb-sd-legacy',
            )
            .allowed,
        isTrue,
      );
      expect(h.repo.meltedLotRemainingGrams('lotA'), '10');
      expect(
        () => h.writer.postTransfer(
          fromCashboxId: cash,
          toCashboxId: boxB,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 6)),
          asset: gold,
          quantity: '10',
          idempotencyKey: 'cb-xfer-bound',
        ),
        throwsFormatException,
      );
      h.db.close();
    },
  );

  test('C3-R3 restore substitutions and raw insert fail closed', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotR3', grams: '12');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r3',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '12',
      amountToman: BigInt.from(120000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r3-b',
      idempotencyKey: 'r3-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldReceiveObl(buy.value!, 'gold:750'),
      quantity: '12',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'r3-bd',
      meltedLotId: 'lotR3',
    );
    final backup = h.db.exportBackup(ws);
    final before = freeze(h.db, h.repo);
    Map<String, Object?> mutate(void Function(Map<String, Object?> row) edit) {
      final bad = Map<String, Object?>.from(backup);
      final block = Map<String, Object?>.from(bad['meltedLotBindings'] as Map);
      final rows = [
        for (final r in (block['rows'] as List))
          Map<String, Object?>.from(r as Map),
      ];
      edit(rows.first);
      bad['meltedLotBindings'] = {'rows': rows};
      return bad;
    }

    for (final bad in [
      mutate((r) => r['event_id'] = 'missing-event'),
      mutate((r) => r['movement_id'] = 'missing-move'),
      mutate((r) => r['quantity_grams'] = '11'),
      mutate((r) => r['kind'] = 'deliver'),
      mutate((r) => r['actor_id'] = 'other-actor'),
      mutate((r) => r['cashbox_id'] = 'other-box'),
    ]) {
      expect(
        () => h.db.restoreBackup(bad, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
    }
    final empty = Map<String, Object?>.from(backup)
      ..['meltedLotBindings'] = {'rows': <Map<String, Object?>>[]};
    expect(
      () => h.db.restoreBackup(empty, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expectDurableFrozen(freeze(h.db, h.repo), before);
    expect(
      () => h.db.insertMeltedLotBinding(
        h.db.loadMeltedLotBindings(ws).single,
        alreadyInTransaction: false,
      ),
      throwsFormatException,
    );
    h.db.close();
  });

  test(
    'C3-R4 remapped snapshot blocks; same-id snapshot preserves bindings',
    () async {
      Map<String, Object?> snapOf(
        Map<String, Object?> backup, {
        required bool remap,
      }) {
        String mid(String id) => remap ? 'srv-$id' : id;
        final events = ((backup['events'] as Map)['rows'] as List);
        final movements = ((backup['movements'] as Map)['rows'] as List);
        final journals = ((backup['journals'] as Map)['rows'] as List);
        final lines = ((backup['lines'] as Map)['rows'] as List);
        return {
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
          'obligations': const [],
          'fulfilments': const [],
          'receipts': const [],
          'costBasis': const [],
          'accounts': const [],
          'periods': const [],
          'policies': const [],
          'audits': const [],
        };
      }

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
        obligationId: goldReceiveObl(buy.value!, 'gold:750'),
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'sy-bd',
        meltedLotId: 'lotSy',
      );
      final backup = h.db.exportBackup(ws);
      final before = freeze(h.db, h.repo);
      expect(
        () => h.db.applyServerAccountingSnapshot(
          snapOf(backup, remap: true),
          workspaceId: ws,
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(h.db.loadMeltedLotBindings(ws), isNotEmpty);

      h.db.applyServerAccountingSnapshot(
        snapOf(backup, remap: false),
        workspaceId: ws,
      );
      expect(h.db.loadMeltedLotBindings(ws).single.lotId, 'lotSy');
      h.db.close();

      final control = await boot();
      seedCash(control.writer, BigInt.from(100000000));
      final cBackup = control.db.exportBackup(ws);
      control.db.applyServerAccountingSnapshot(
        snapOf(cBackup, remap: false),
        workspaceId: ws,
      );
      expect(control.db.loadMeltedLotBindings(ws), isEmpty);
      control.db.close();
    },
  );

  test(
    'C3-R5 legacy unconfigured melted trade still posts without quote',
    () async {
      final h = await boot(withIndustryAuthority: false);
      seedCash(h.writer, BigInt.from(100000000));
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-leg',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'leg',
        idempotencyKey: 'leg-a',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      h.db.close();
    },
  );

  test(
    'C3-R2 cross-cashbox and wrong-lot returns reject on open obligation',
    () async {
      const boxB = 'boxB';
      final h = await boot(cashboxIds: const [cash, boxB]);
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotA', grams: '10');
      createLot(lots: h.lots, lotId: 'lotB', grams: '10', cashboxId: boxB);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-rx',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'rx-b',
        idempotencyKey: 'rx-ba',
      );
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buy.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'rx-bd',
        meltedLotId: 'lotA',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-rx',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'rx-s',
        idempotencyKey: 'rx-sa',
      );
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'rx-sd',
        meltedLotId: 'lotA',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final before = freeze(h.db, h.repo);
      expect(
        h.cmds
            .postSaleReturn(
              permissions: owner(),
              workspaceId: ws,
              originalEventId: sdlv.value!.event.eventId,
              personId: 'cust-rx',
              quantity: '10',
              cashboxId: boxB,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 4)),
              reason: 'برگشت به صندوق دیگر',
              idempotencyKey: 'rx-cross',
            )
            .allowed,
        isFalse,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(
        h.cmds
            .postSaleReturn(
              permissions: owner(),
              workspaceId: ws,
              originalEventId: sdlv.value!.event.eventId,
              personId: 'cust-rx',
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 5)),
              reason: 'برگشت به محموله دیگر',
              idempotencyKey: 'rx-wrong-lot',
              meltedLotId: 'lotB',
            )
            .allowed,
        isFalse,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(h.repo.meltedLotRemainingGrams('lotA'), '0');
      h.db.close();
    },
  );

  test('C3-R2 owned lot receive with transferControl false rejects', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    createLot(lots: h.lots, lotId: 'lotOwn', grams: '10');
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-own',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'own-b',
      idempotencyKey: 'own-ba',
    );
    final before = freeze(h.db, h.repo);
    expect(
      h.cmds
          .postDelivery(
            permissions: owner(),
            workspaceId: ws,
            obligationId: goldReceiveObl(buy.value!, 'gold:750'),
            quantity: '10',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'own-bd',
            meltedLotId: 'lotOwn',
            transferControl: false,
          )
          .allowed,
      isFalse,
    );
    expectDurableFrozen(freeze(h.db, h.repo), before);
    expect(h.repo.meltedLotRemainingGrams('lotOwn'), '0');
    h.db.close();
  });

  test(
    'C3-R3 duplicate/lot/timestamp/whitespace restore substitutions reject',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotR3', grams: '12');
      createLot(lots: h.lots, lotId: 'lotR3b', grams: '12');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r3b',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '12',
        amountToman: BigInt.from(120000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r3b-b',
        idempotencyKey: 'r3b-ba',
      );
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buy.value!, 'gold:750'),
        quantity: '12',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r3b-bd',
        meltedLotId: 'lotR3',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final ret = h.cmds.postPurchaseReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: recv.value!.event.eventId,
        personId: 'sup-r3b',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        reason: 'برگشت ضمنی',
        idempotencyKey: 'r3b-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      final backup = h.db.exportBackup(ws);
      final before = freeze(h.db, h.repo);
      Map<String, Object?> cloneBackup() {
        final bad = Map<String, Object?>.from(backup);
        final block = Map<String, Object?>.from(
          bad['meltedLotBindings'] as Map,
        );
        bad['meltedLotBindings'] = {
          'rows': [
            for (final r in (block['rows'] as List))
              Map<String, Object?>.from(r as Map),
          ],
        };
        return bad;
      }

      final dup = cloneBackup();
      final dupRows = ((dup['meltedLotBindings'] as Map)['rows'] as List);
      dupRows.add(
        Map<String, Object?>.from(dupRows.first as Map)
          ..['binding_id'] = 'mlb-dup'
          ..['lot_id'] = 'lotR3b',
      );
      expect(
        () => h.db.restoreBackup(dup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      final lotSwap = cloneBackup();
      (((lotSwap['meltedLotBindings'] as Map)['rows'] as List).first
              as Map)['lot_id'] =
          'lotR3b';
      expect(
        () => h.db.restoreBackup(lotSwap, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      final space = cloneBackup();
      final spaceRow =
          ((space['meltedLotBindings'] as Map)['rows'] as List).first as Map;
      spaceRow['event_id'] = ' ${spaceRow['event_id']}';
      expect(
        () => h.db.restoreBackup(space, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      final ts = cloneBackup();
      (((ts['meltedLotBindings'] as Map)['rows'] as List).first
              as Map)['bound_at'] =
          '1999-01-01T00:00:00.000Z';
      expect(
        () => h.db.restoreBackup(ts, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      final missingReturn = cloneBackup();
      final kept = [
        for (final r
            in ((missingReturn['meltedLotBindings'] as Map)['rows'] as List))
          if ((r as Map)['kind'] != 'purchaseReturn') r,
      ];
      missingReturn['meltedLotBindings'] = {'rows': kept};
      expect(
        () => h.db.restoreBackup(missingReturn, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(h.repo.meltedLotRemainingGrams('lotR3'), '10');
      h.db.close();
    },
  );

  test(
    'C3-R4 rejected/conflict bindings leave operational remaining and legacy',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotRj', grams: '8');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final legacyBuy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-leg2',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'rj-leg',
        idempotencyKey: 'rj-leg-a',
      );
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: goldReceiveObl(legacyBuy.value!, 'gold:750'),
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 'rj-leg-d',
            )
            .allowed,
        isTrue,
      );
      final boundBuy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-rj',
        asset: gold,
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'rj-b',
        idempotencyKey: 'rj-ba',
      );
      final boundRecv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(boundBuy.value!, 'gold:750'),
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'rj-bd',
        meltedLotId: 'lotRj',
      );
      expect(boundRecv.allowed, isTrue, reason: boundRecv.denialFa);
      expect(h.repo.meltedLotRemainingGrams('lotRj'), '8');
      expect(goldQty(h.repo, 'gold:750'), '18');
      final eventId = boundRecv.value!.event.eventId;
      h.db.markEventSyncStatus(eventId, ZarAccountingLedgerStore.syncRejected);
      h.repo.rehydrateFromSqlite();
      expect(h.repo.meltedLotRemainingGrams('lotRj'), '0');
      expect(
        ZarMeltedLotC3Math.ownedInventoryGrams(
          store: h.repo.memoryStore,
          asset: gold,
        ),
        '10',
      );
      expect(
        ZarMeltedLotC3Math.disclosedLegacyUnattributedForCashbox(
          store: h.repo.memoryStore,
          asset: gold,
          cashboxId: cash,
          bindings: h.db.loadMeltedLotBindings(ws),
          lots: h.db.loadMeltedLotsInternal(ws),
        ),
        '10',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-rj',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        tradeId: 'rj-s',
        idempotencyKey: 'rj-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final beforeDelivery = freeze(h.db, h.repo);
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'rj-sd',
      );
      // Rejected bound grams must not consume the live 10g legacy pool.
      expect(sdlv.denialFa ?? '', isNot(contains('نیازمند lotId صریح')));
      if (!sdlv.allowed) {
        expectDurableFrozen(freeze(h.db, h.repo), beforeDelivery);
      }
      expect(h.repo.meltedLotRemainingGrams('lotRj'), '0');
      expect(h.db.loadMeltedLotBindings(ws), isNotEmpty);
      h.db.close();
    },
  );

  test(
    'C3-R5 disabled asset, malformed authority, equal-preview changed basis',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(100000000));
      h.db.saveIndustryConfig(ws, meltedCaps(fineness: const ['740']).toMap());
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q-dis',
        actualAlloyGramsN: '1',
        finenessF: 750,
        quotationTomanQ: BigInt.from(1000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: day,
      );
      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.from(1000000),
        acceptedAt: day,
      );
      var before = freeze(h.db, h.repo);
      final disabled = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-dis',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'dis',
        idempotencyKey: 'dis-a',
        acceptedQuotation: accepted,
      );
      expect(disabled.allowed, isFalse);
      expect(disabled.denialCode, 'industry_asset_unavailable');
      expectDurableFrozen(freeze(h.db, h.repo), before);

      final malformed = ZarFinancialCommands(
        writer: h.writer,
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: (_) =>
              throw const FormatException('malformed caps'),
        ),
      );
      before = freeze(h.db, h.repo);
      final mal = malformed.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-mal',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'mal',
        idempotencyKey: 'mal-a',
        acceptedQuotation: accepted,
      );
      expect(mal.allowed, isFalse);
      expect(mal.denialCode, 'industry_config_unavailable');
      expectDurableFrozen(freeze(h.db, h.repo), before);
      h.db.close();

      final q = await boot();
      seedCash(q.writer, BigInt.from(100000000));
      final previewA = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q-basis-a',
        actualAlloyGramsN: '4.6083',
        finenessF: 750,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '4.6083',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
        quoteSource: 'board',
        quotedAt: day,
      );
      final previewB = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q-basis-b',
        actualAlloyGramsN: '4.6083',
        finenessF: 750,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '4.6083',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: day,
      );
      expect(
        previewA.previewConsiderationToman,
        previewB.previewConsiderationToman,
      );
      expect(previewA.contentFingerprint, isNot(previewB.contentFingerprint));
      final accA = previewA.accept(
        agreedConsiderationToman: previewA.previewConsiderationToman,
        acceptedAt: day,
      );
      final accB = previewB.accept(
        agreedConsiderationToman: previewB.previewConsiderationToman,
        acceptedAt: day,
      );
      final posted = q.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-basis',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '4.6083',
        amountToman: accA.agreedConsiderationToman!,
        actorId: actor,
        effectiveAt: day,
        tradeId: 'basis',
        idempotencyKey: 'basis-a',
        acceptedQuotation: accA,
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      before = freeze(q.db, q.repo);
      final replayChanged = q.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-basis',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '4.6083',
        amountToman: accB.agreedConsiderationToman!,
        actorId: actor,
        effectiveAt: day,
        tradeId: 'basis',
        idempotencyKey: 'basis-a',
        acceptedQuotation: accB,
      );
      expect(replayChanged.allowed, isFalse);
      expectDurableFrozen(freeze(q.db, q.repo), before);
      q.db.close();
    },
  );

  test(
    'C3-R5 historical alias coexistence is reported; writer cannot mint alias',
    () async {
      final h = await boot(fineness: const ['750', '740']);
      seedCash(h.writer, BigInt.from(1000000000));
      final gold740 = ZarAssetIdentity.gold(fineness: '740');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-al',
        asset: gold740,
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'al-b',
        idempotencyKey: 'al-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: goldReceiveObl(buy.value!, 'gold:740'),
              quantity: '5',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 'al-bd',
            )
            .allowed,
        isTrue,
      );
      h.db.rawDatabase.execute(
        "UPDATE zar_acct_movements SET asset_identity_key = 'gold:0740' WHERE asset_identity_key = 'gold:740'",
      );
      h.db.hydrateInto(h.repo.memoryStore);
      final before = freeze(h.db, h.repo);
      final blocked = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-al2',
        asset: gold740,
        quantity: '1',
        amountToman: BigInt.from(10000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'al-new',
        idempotencyKey: 'al-new',
      );
      expect(blocked.allowed, isFalse);
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(
        () => h.writer.postTradeAgreement(
          personId: 'sup-al3',
          side: 'buy',
          asset: ZarAssetIdentity.parse('gold:0740'),
          quantity: '1',
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 3)),
          tradeId: 'al-mint',
          idempotencyKey: 'al-mint',
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      h.db.close();
    },
  );

  test(
    'C3-R5 writer rejects partial quote and ignores protected-field override',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(100000000));
      final before = freeze(h.db, h.repo);
      expect(
        () => h.writer.postTradeAgreement(
          personId: 'sup-pq',
          side: 'buy',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '1',
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'partial',
          idempotencyKey: 'partial',
          meltedQuotationBind: {'meltedQuoteId': 'only-id'},
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q-ov',
        actualAlloyGramsN: '1',
        finenessF: 750,
        quotationTomanQ: BigInt.from(1000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: day,
      );
      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.from(1000000),
        acceptedAt: day,
      );
      final bind = ZarMeltedC3CommandGate.bindAcceptedQuotation(
        quotation: accepted,
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
      );
      bind['amountToman'] = '999';
      bind['quantity'] = '99';
      bind['assetIdentityKey'] = 'gold:740';
      h.writer.postTradeAgreement(
        personId: 'sup-ov',
        side: 'buy',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'ov',
        idempotencyKey: 'ov',
        meltedQuotationBind: bind,
      );
      final payload =
          jsonDecode(
                (((h.db.exportBackup(ws)['events'] as Map)['rows'] as List)
                        .cast<Map>()
                        .firstWhere(
                          (r) => r['idempotency_key'] == 'ov',
                        )['payload_json']
                    as String),
              )
              as Map;
      expect(payload['amountToman'], '1000000');
      expect(payload['quantity'], '1');
      expect(payload['assetIdentityKey'], 'gold:750');
      expect(payload['agreedConsiderationToman'], '1000000');
      h.db.close();
    },
  );

  test(
    'C3-R6 customer advance recognizes AR after lot-bound sale delivery',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotAdv', grams: '10');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-adv2',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'adv2-b',
        idempotencyKey: 'adv2-ba',
      );
      expect(
        h.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: goldReceiveObl(buy.value!, 'gold:750'),
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 'adv2-bd',
              meltedLotId: 'lotAdv',
            )
            .allowed,
        isTrue,
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-adv2',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(130000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'adv2-s',
        idempotencyKey: 'adv2-sa',
      );
      expect(
        h.cmds
            .postCustomerAdvance(
              permissions: owner(),
              workspaceId: ws,
              personId: 'cust-adv2',
              cashboxId: cash,
              amountToman: BigInt.from(40000000),
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 3)),
              tradeId: 'adv2-s',
              idempotencyKey: 'adv2-adv',
            )
            .allowed,
        isTrue,
      );
      expect(recognizedAr(h.repo, 'cust-adv2'), BigInt.zero);
      expect(h.repo.meltedLotRemainingGrams('lotAdv'), '10');
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'adv2-sd',
        meltedLotId: 'lotAdv',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      expect(recognizedAr(h.repo, 'cust-adv2'), BigInt.from(90000000));
      expect(h.repo.meltedLotRemainingGrams('lotAdv'), '0');
      expect(
        roleBalance(h.repo, ZarAccountSystemRole.cogs),
        BigInt.from(100000000),
      );
      h.db.close();
    },
  );

  test(
    'C3-R3a schema6 strip, kind/intent forgery, insert true, genuine legacy',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotR3a', grams: '12');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r3a',
        asset: gold,
        quantity: '12',
        amountToman: BigInt.from(120000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r3a-b',
        idempotencyKey: 'r3a-ba',
      );
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buy.value!, 'gold:750'),
        quantity: '12',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r3a-bd',
        meltedLotId: 'lotR3a',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final backup = h.db.exportBackup(ws);
      final before = freeze(h.db, h.repo);

      final stripped = Map<String, Object?>.from(backup)
        ..['schemaVersion'] = 6
        ..remove('meltedLots')
        ..remove('meltedAssays')
        ..remove('meltedLotBindings');
      expect(
        () => h.db.restoreBackup(stripped, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      Map<String, Object?> mutate(
        void Function(Map<String, Object?> row) edit,
      ) {
        final bad = Map<String, Object?>.from(backup);
        final block = Map<String, Object?>.from(
          bad['meltedLotBindings'] as Map,
        );
        final rows = [
          for (final r in (block['rows'] as List))
            Map<String, Object?>.from(r as Map),
        ];
        edit(rows.first);
        bad['meltedLotBindings'] = {'rows': rows};
        return bad;
      }

      expect(
        () => h.db.restoreBackup(
          mutate((r) => r['kind'] = 'saleReturn'),
          targetWorkspaceId: ws,
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      h.db.rawDatabase.execute('BEGIN IMMEDIATE');
      expect(
        () => h.db.insertMeltedLotBinding(
          h.db.loadMeltedLotBindings(ws).single,
          alreadyInTransaction: true,
        ),
        throwsA(anything),
      );
      h.db.rawDatabase.execute('ROLLBACK');
      expectDurableFrozen(freeze(h.db, h.repo), before);
      expect(
        () => h.db.insertMeltedLotBinding(
          h.db.loadMeltedLotBindings(ws).single,
          alreadyInTransaction: true,
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), before);

      h.db.restoreBackup(backup, targetWorkspaceId: ws);
      h.repo.rehydrateFromSqlite();
      expect(h.repo.meltedLotRemainingGrams('lotR3a'), '12');
      h.db.close();

      final legacy = await boot();
      seedCash(legacy.writer, BigInt.from(100000000));
      final lbuy = legacy.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-leg6',
        asset: gold,
        quantity: '3',
        amountToman: BigInt.from(30000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'leg6',
        idempotencyKey: 'leg6-a',
      );
      expect(
        legacy.cmds
            .postDelivery(
              permissions: owner(),
              workspaceId: ws,
              obligationId: goldReceiveObl(lbuy.value!, 'gold:750'),
              quantity: '3',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(minutes: 1)),
              idempotencyKey: 'leg6-d',
            )
            .allowed,
        isTrue,
      );
      final genuine = Map<String, Object?>.from(legacy.db.exportBackup(ws))
        ..['schemaVersion'] = 6
        ..remove('meltedLots')
        ..remove('meltedAssays')
        ..remove('meltedLotBindings');
      legacy.db.restoreBackup(genuine, targetWorkspaceId: ws);
      legacy.repo.rehydrateFromSqlite();
      expect(goldQty(legacy.repo, 'gold:750'), '3');
      legacy.db.close();

      final forged = await boot();
      seedCash(forged.writer, BigInt.from(1000000000));
      createLot(lots: forged.lots, lotId: 'lotForge', grams: '20');
      final fbuy = forged.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-fg',
        asset: gold,
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'fg-b',
        idempotencyKey: 'fg-ba',
      );
      forged.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(fbuy.value!, 'gold:750'),
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'fg-bd',
        meltedLotId: 'lotForge',
      );
      final lgbuy = forged.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-lg',
        asset: gold,
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'fg-leg',
        idempotencyKey: 'fg-lega',
      );
      forged.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(lgbuy.value!, 'gold:750'),
        quantity: '5',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'fg-legd',
      );
      final forgedBackup = Map<String, Object?>.from(
        forged.db.exportBackup(ws),
      );
      final events = ((forgedBackup['events'] as Map)['rows'] as List);
      final movements = ((forgedBackup['movements'] as Map)['rows'] as List);
      final legacyEvent = events.cast<Map>().firstWhere(
        (r) => r['idempotency_key'] == 'fg-legd',
      );
      final legacyMove = movements.cast<Map>().firstWhere(
        (r) => r['event_id'] == legacyEvent['event_id'],
      );
      final existing = Map<String, Object?>.from(
        ((forgedBackup['meltedLotBindings'] as Map)['rows'] as List).first
            as Map,
      );
      final extra = Map<String, Object?>.from(existing)
        ..['binding_id'] = 'forge-legacy'
        ..['event_id'] = legacyEvent['event_id']
        ..['movement_id'] = legacyMove['movement_id']
        ..['quantity_grams'] = '5'
        ..['bound_at'] = legacyEvent['created_at']
        ..['kind'] = 'receive';
      forgedBackup['meltedLotBindings'] = {
        'rows': [existing, extra],
      };
      final forgedBefore = freeze(forged.db, forged.repo);
      expect(
        () => forged.db.restoreBackup(forgedBackup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(forged.db, forged.repo), forgedBefore);
      forged.db.close();
    },
  );

  test(
    'C3-R4b drain blocks C3 POST pre-transport; unrelated traffic acks',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c3-r4b-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      var h = await boot(path: path);
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotR4b', grams: '8');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r4b',
        asset: gold,
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r4b-b',
        idempotencyKey: 'r4b-ba',
      );
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(buy.value!, 'gold:750'),
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r4b-bd',
        meltedLotId: 'lotR4b',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-r4b',
        asset: gold,
        quantity: '4',
        amountToman: BigInt.from(52000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'r4b-s',
        idempotencyKey: 'r4b-sa',
      );
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'r4b-sd',
        meltedLotId: 'lotR4b',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final implicitRet = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: sdlv.value!.event.eventId,
        personId: 'cust-r4b',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'برگشت ضمنی محموله',
        idempotencyKey: 'r4b-ret',
      );
      expect(implicitRet.allowed, isTrue, reason: implicitRet.denialFa);
      expect(h.db.loadMeltedLotBindings(ws), isNotEmpty);
      expect(h.repo.meltedLotRemainingGrams('lotR4b'), '8');

      Map<String, Object?> commandOf(dynamic row) {
        final envelope = Map<String, Object?>.from(
          jsonDecode(row.payloadJson as String) as Map,
        );
        return Map<String, Object?>.from(envelope['command'] as Map);
      }

      bool rowIsC3(dynamic row) {
        if (row.entityType != 'accounting_event') return false;
        final command = commandOf(row);
        final payload = Map<String, Object?>.from(
          (command['payload'] as Map?) ?? const {},
        );
        if ('${payload['meltedLotId'] ?? ''}'.trim().isNotEmpty) return true;
        final bindings = h.db.loadMeltedLotBindings(ws);
        if (bindings.any((b) => b.eventId == '${row.entityId}')) return true;
        final type = '${command['economicType'] ?? ''}';
        if (type == 'saleReturn' || type == 'purchaseReturn') {
          final original = '${payload['originalEventId'] ?? ''}'.trim();
          return original.isNotEmpty &&
              bindings.any((b) => b.eventId == original);
        }
        return false;
      }

      String eventSync(ZarAccountingSqlite db, String eventId) {
        final rows = db.rawDatabase.select(
          'SELECT sync_status FROM zar_acct_events WHERE event_id = ?',
          [eventId],
        );
        return '${rows.single['sync_status'] ?? ''}';
      }

      Future<Map<String, String>> c3QueuedCommands(
        ZarAccountingSqlite db,
      ) async {
        final rows = await ZarSyncOutbox(db.local!).pending(limit: 200);
        return {
          for (final row in rows)
            if (rowIsC3(row)) row.entityId: jsonEncode(commandOf(row)),
        };
      }

      final recvEventId = recv.value!.event.eventId;
      final saleEventId = sdlv.value!.event.eventId;
      final retEventId = implicitRet.value!.event.eventId;
      final c3Ids = {recvEventId, saleEventId, retEventId};
      final queuedBefore = await c3QueuedCommands(h.db);
      expect(queuedBefore.keys.toSet(), containsAll(c3Ids));
      expect(queuedBefore, isNotEmpty);
      final bindingsBefore = [
        for (final b in h.db.loadMeltedLotBindings(ws))
          '${b.eventId}|${b.lotId}|${b.kind}|${b.quantityGrams}',
      ]..sort();
      for (final id in c3Ids) {
        expect(eventSync(h.db, id), ZarAccountingLedgerStore.syncProvisional);
      }

      final posts = <Map<String, Object?>>[];
      var rejectUnrelatedKey = '';
      late ZarAccountingSqlite snapDb;
      snapDb = h.db;
      Map<String, Object?> sameIdSnap() {
        final backup = snapDb.exportBackup(ws);
        final boundEvents = {
          for (final b in snapDb.loadMeltedLotBindings(ws)) b.eventId,
        };
        final events = [
          for (final raw in ((backup['events'] as Map)['rows'] as List))
            if (!boundEvents.contains(raw['event_id'])) raw,
        ];
        final keepIds = {for (final raw in events) raw['event_id']};
        final movements = [
          for (final raw in ((backup['movements'] as Map)['rows'] as List))
            if (keepIds.contains(raw['event_id'])) raw,
        ];
        final journals = [
          for (final raw in ((backup['journals'] as Map)['rows'] as List))
            if (keepIds.contains(raw['event_id'])) raw,
        ];
        final lines = ((backup['lines'] as Map)['rows'] as List);
        final obligations = [
          for (final raw in ((backup['obligations'] as Map)['rows'] as List))
            if (keepIds.contains(raw['event_id'])) raw,
        ];
        return {
          'workspaceId': ws,
          'complete': true,
          'events': [
            for (final raw in events)
              {
                'id': raw['event_id'],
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
                'id': raw['movement_id'],
                'data': {
                  'eventId': raw['event_id'],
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
                'id': raw['journal_id'],
                'data': {
                  'eventId': raw['event_id'],
                  'effectiveAt': raw['effective_at'],
                  'documentNumber': raw['document_number'],
                  'periodId': raw['period_id'],
                  'policyVersion': raw['policy_version'],
                  'actorId': raw['actor_id'],
                  'lines': [
                    for (final lr in lines)
                      if (lr['journal_id'] == raw['journal_id'])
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
                'id': raw['obligation_id'],
                'data': {
                  ...Map<String, Object?>.from(
                    jsonDecode(raw['payload_json'] as String) as Map,
                  ),
                  'eventId': raw['event_id'],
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
      }

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        final raw = await utf8.decoder.bind(req).join();
        if (req.method == 'GET' &&
            req.uri.path.contains('/accounting/snapshot')) {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(sameIdSnap()));
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && req.uri.path.contains('/accounting/post')) {
          final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
          posts.add(body);
          final key = '${body['idempotencyKey'] ?? ''}';
          if (rejectUnrelatedKey.isNotEmpty && key == rejectUnrelatedKey) {
            req.response.statusCode = 400;
            req.response.headers.contentType = ContentType.json;
            req.response.write(jsonEncode({'message': 'unrelated rejected'}));
            await req.response.close();
            return;
          }
          final localId = '${body['localEventId'] ?? ''}';
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'eventId': localId,
              'payloadFingerprint': snapDb.eventPayloadFingerprint(localId),
              'idempotencyKey': body['idempotencyKey'],
              'workspaceId': ws,
            }),
          );
          await req.response.close();
          return;
        }
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write('{}');
        await req.response.close();
      });

      ZarCloudOfflineRepository cloudFor(
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
      ) {
        return ZarCloudOfflineRepository(
          remote: ZarPocketBaseRepository(
            client: ZarPocketBaseClient(
              baseUrl: 'http://${server.address.host}:${server.port}',
              requireHttps: false,
            ),
            workspaceId: ws,
            businessId: ws,
          ),
          local: ZarLocalRepository(db.local!),
          outbox: ZarSyncOutbox(db.local!),
          accounting: db,
          onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
        );
      }

      bool postIsC3(Map<String, Object?> body) {
        final localId = '${body['localEventId'] ?? ''}';
        if (c3Ids.contains(localId)) return true;
        final payload = Map<String, Object?>.from(
          (body['payload'] as Map?) ?? const {},
        );
        if ('${payload['meltedLotId'] ?? ''}'.trim().isNotEmpty) return true;
        final type = '${body['economicType'] ?? ''}';
        if (type == 'saleReturn' || type == 'purchaseReturn') {
          final original = '${payload['originalEventId'] ?? ''}'.trim();
          return original.isNotEmpty && c3Ids.contains(original);
        }
        return false;
      }

      Future<void> expectC3Held({
        required ZarAccountingSqlite db,
        required ZarPersistentAccountingRepository repo,
      }) async {
        expect(posts.any(postIsC3), isFalse);
        final queued = await c3QueuedCommands(db);
        expect(queued, queuedBefore);
        expect(
          [
            for (final b in db.loadMeltedLotBindings(ws))
              '${b.eventId}|${b.lotId}|${b.kind}|${b.quantityGrams}',
          ]..sort(),
          bindingsBefore,
        );
        final pending = await ZarSyncOutbox(db.local!).pending(limit: 200);
        for (final id in c3Ids) {
          final row = pending.firstWhere((e) => e.entityId == id);
          expect(row.lastError, contains('blocked until C5'));
          expect(eventSync(db, id), ZarAccountingLedgerStore.syncProvisional);
          expect(
            eventSync(db, id),
            isNot(ZarAccountingLedgerStore.syncAcknowledged),
          );
          expect(
            eventSync(db, id),
            isNot(ZarAccountingLedgerStore.syncRejected),
          );
        }
        expect(repo.meltedLotRemainingGrams('lotR4b'), '8');
      }

      var cloud = cloudFor(h.db, h.repo);
      await cloud.drainOutbox();
      expect(posts, isNotEmpty);
      expect(
        posts.any(
          (p) => '${p['idempotencyKey'] ?? ''}'.startsWith('c3-open-cash-'),
        ),
        isTrue,
      );
      await expectC3Held(db: h.db, repo: h.repo);
      final openCashPending =
          (await ZarSyncOutbox(h.db.local!).pending(limit: 200)).where((row) {
            if (row.entityType != 'accounting_event') return false;
            return '${commandOf(row)['idempotencyKey'] ?? ''}'.startsWith(
              'c3-open-cash-',
            );
          });
      expect(openCashPending, isEmpty);
      final postCountAfterFirst = posts.length;

      await cloud.drainOutbox();
      expect(posts, hasLength(postCountAfterFirst));
      await expectC3Held(db: h.db, repo: h.repo);

      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'r4b-unrelated-reject',
      );
      rejectUnrelatedKey = 'r4b-unrelated-reject';
      await cloud.drainOutbox();
      expect(
        posts.any((p) => '${p['idempotencyKey'] ?? ''}' == rejectUnrelatedKey),
        isTrue,
      );
      await expectC3Held(db: h.db, repo: h.repo);
      final rejectedRows = h.db.rawDatabase.select(
        'SELECT sync_status FROM zar_acct_events WHERE idempotency_key = ?',
        [rejectUnrelatedKey],
      );
      expect(
        '${rejectedRows.single['sync_status']}',
        ZarAccountingLedgerStore.syncRejected,
      );

      h.db.close();
      final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo2.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      repo2.rehydrateFromSqlite();
      snapDb = db2;
      h = (
        db: db2,
        repo: repo2,
        cmds: h.cmds,
        writer: h.writer,
        lots: ZarMeltedLotRepository(db2, workspaceId: ws),
      );
      cloud = cloudFor(db2, repo2);
      final postsBeforeReopenDrain = posts.length;
      await cloud.drainOutbox();
      expect(posts.any(postIsC3), isFalse);
      expect(posts.length, postsBeforeReopenDrain);
      await expectC3Held(db: db2, repo: repo2);

      final backup = db2.exportBackup(ws);
      final remapped = {
        'workspaceId': ws,
        'complete': true,
        'events': [
          for (final raw in ((backup['events'] as Map)['rows'] as List))
            {
              'id': 'srv-${(raw as Map)['event_id']}',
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
      };
      final beforePull = freeze(db2, repo2);
      expect(
        () => db2.applyServerAccountingSnapshot(remapped, workspaceId: ws),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(db2, repo2), beforePull);
      db2.close();
    },
  );

  test('C3-R4c drain blocks dependent AP/AR settlements pre-transport', () async {
    final dir = await Directory.systemTemp.createTemp('e2c3-r4c-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}/acct.db';
    var h = await boot(path: path);
    seedCash(h.writer, BigInt.from(2000000000));
    createLot(lots: h.lots, lotId: 'lotR4c', grams: '20');
    final gold = ZarAssetIdentity.gold(fineness: '750');

    String? openRecognized({
      required String personId,
      required ZarObligationEconomicKind kind,
    }) {
      for (final o in h.repo.memoryStore.obligations.values) {
        if (o.personId != personId) continue;
        if (o.economicKind != kind) continue;
        if (o.assetIdentity.key != 'currency:TOMAN' || !o.isOpen) continue;
        return o.obligationId;
      }
      return null;
    }

    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r4c',
      asset: gold,
      quantity: '8',
      amountToman: BigInt.from(80000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r4c-b',
      idempotencyKey: 'r4c-ba',
    );
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldReceiveObl(buy.value!, 'gold:750'),
      quantity: '8',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'r4c-bd',
      meltedLotId: 'lotR4c',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(recognizedAp(h.repo, 'sup-r4c'), BigInt.from(80000000));
    final payImplicit = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r4c',
      cashboxId: cash,
      amountToman: BigInt.from(30000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: 'r4c-pay-i',
    );
    expect(payImplicit.allowed, isTrue, reason: payImplicit.denialFa);
    final apObl = openRecognized(
      personId: 'sup-r4c',
      kind: ZarObligationEconomicKind.recognizedPayable,
    );
    expect(apObl, isNotNull);
    final payExplicit = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r4c',
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2, seconds: 30)),
      idempotencyKey: 'r4c-pay-e',
      obligationId: apObl,
    );
    expect(payExplicit.allowed, isTrue, reason: payExplicit.denialFa);
    expect(recognizedAp(h.repo, 'sup-r4c'), BigInt.zero);

    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-r4c',
      asset: gold,
      quantity: '4',
      amountToman: BigInt.from(52000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 'r4c-s',
      idempotencyKey: 'r4c-sa',
    );
    final saleDlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldReceiveObl(sell.value!, 'gold:750'),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'r4c-sd',
      meltedLotId: 'lotR4c',
    );
    expect(saleDlv.allowed, isTrue, reason: saleDlv.denialFa);
    expect(recognizedAr(h.repo, 'cust-r4c'), BigInt.from(52000000));
    final colImplicit = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-r4c',
      cashboxId: cash,
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      idempotencyKey: 'r4c-col-i',
    );
    expect(colImplicit.allowed, isTrue, reason: colImplicit.denialFa);
    final arObl = openRecognized(
      personId: 'cust-r4c',
      kind: ZarObligationEconomicKind.recognizedReceivable,
    );
    expect(arObl, isNotNull);
    final colExplicit = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-r4c',
      cashboxId: cash,
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 6)),
      idempotencyKey: 'r4c-col-e',
      obligationId: arObl,
    );
    expect(colExplicit.allowed, isTrue, reason: colExplicit.denialFa);

    // Same supplier, independent non-lot AP: durable lineage proves independence.
    final sameBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r4c',
      asset: gold,
      quantity: '1',
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 7)),
      tradeId: 'r4c-same-b',
      idempotencyKey: 'r4c-same-ba',
    );
    final sameDlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldReceiveObl(sameBuy.value!, 'gold:750'),
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 8)),
      idempotencyKey: 'r4c-same-bd',
    );
    expect(sameDlv.allowed, isTrue, reason: sameDlv.denialFa);
    final sameAp = openRecognized(
      personId: 'sup-r4c',
      kind: ZarObligationEconomicKind.recognizedPayable,
    );
    expect(sameAp, isNotNull);
      final samePay = h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r4c',
        cashboxId: cash,
        amountToman: BigInt.from(4000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        idempotencyKey: 'r4c-same-pay',
        obligationId: sameAp,
      );
    expect(samePay.allowed, isTrue, reason: samePay.denialFa);

    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(2500),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 10)),
      idempotencyKey: 'r4c-unrelated-contrib',
    );

    final recvEventId = recv.value!.event.eventId;
    final payImplicitId = payImplicit.value!.event.eventId;
    final payExplicitId = payExplicit.value!.event.eventId;
    final saleEventId = saleDlv.value!.event.eventId;
    final colImplicitId = colImplicit.value!.event.eventId;
    final colExplicitId = colExplicit.value!.event.eventId;
    final samePayEventId = samePay.value!.event.eventId;
    final blockedLocalEventIds = {
      recvEventId,
      payImplicitId,
      payExplicitId,
      saleEventId,
      colImplicitId,
      colExplicitId,
    };

    Map<String, Object?> commandOf(dynamic row) {
      final envelope = Map<String, Object?>.from(
        jsonDecode(row.payloadJson as String) as Map,
      );
      return Map<String, Object?>.from(envelope['command'] as Map);
    }

    Future<Map<String, String>> queuedPayloadsFor(
      Set<String> eventIds,
      ZarAccountingSqlite db,
    ) async {
      final rows = await ZarSyncOutbox(db.local!).pending(limit: 300);
      return {
        for (final row in rows)
          if (eventIds.contains(row.entityId))
            row.entityId: jsonEncode(commandOf(row)),
      };
    }

    String eventSync(ZarAccountingSqlite db, String eventId) {
      final rows = db.rawDatabase.select(
        'SELECT sync_status FROM zar_acct_events WHERE event_id = ?',
        [eventId],
      );
      return '${rows.single['sync_status'] ?? ''}';
    }

    final queuedBefore = await queuedPayloadsFor(blockedLocalEventIds, h.db);
    expect(queuedBefore.keys.toSet(), blockedLocalEventIds);
    final implicitPayCmd = jsonDecode(queuedBefore[payImplicitId]!) as Map;
    expect(
      (implicitPayCmd['payload'] as Map).containsKey('obligationId'),
      isFalse,
    );
    final bindingsBefore = [
      for (final b in h.db.loadMeltedLotBindings(ws))
        '${b.eventId}|${b.lotId}|${b.kind}|${b.quantityGrams}',
    ]..sort();
    for (final id in blockedLocalEventIds) {
      expect(eventSync(h.db, id), ZarAccountingLedgerStore.syncProvisional);
    }

    final posts = <Map<String, Object?>>[];
    late ZarAccountingSqlite snapDb;
    snapDb = h.db;
    Map<String, Object?> sameIdSnap() {
      final backup = snapDb.exportBackup(ws);
      final boundEvents = {
        for (final b in snapDb.loadMeltedLotBindings(ws)) b.eventId,
        ...blockedLocalEventIds,
      };
      final events = [
        for (final raw in ((backup['events'] as Map)['rows'] as List))
          if (!boundEvents.contains(raw['event_id'])) raw,
      ];
      final keepIds = {for (final raw in events) raw['event_id']};
      final movements = [
        for (final raw in ((backup['movements'] as Map)['rows'] as List))
          if (keepIds.contains(raw['event_id'])) raw,
      ];
      final journals = [
        for (final raw in ((backup['journals'] as Map)['rows'] as List))
          if (keepIds.contains(raw['event_id'])) raw,
      ];
      final lines = ((backup['lines'] as Map)['rows'] as List);
      final obligations = [
        for (final raw in ((backup['obligations'] as Map)['rows'] as List))
          if (keepIds.contains(raw['event_id'])) raw,
      ];
      return {
        'workspaceId': ws,
        'complete': true,
        'events': [
          for (final raw in events)
            {
              'id': raw['event_id'],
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
              'id': raw['movement_id'],
              'data': {
                'eventId': raw['event_id'],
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
              'id': raw['journal_id'],
              'data': {
                'eventId': raw['event_id'],
                'effectiveAt': raw['effective_at'],
                'documentNumber': raw['document_number'],
                'periodId': raw['period_id'],
                'policyVersion': raw['policy_version'],
                'actorId': raw['actor_id'],
                'lines': [
                  for (final lr in lines)
                    if (lr['journal_id'] == raw['journal_id'])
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
              'id': raw['obligation_id'],
              'data': {
                ...Map<String, Object?>.from(
                  jsonDecode(raw['payload_json'] as String) as Map,
                ),
                'eventId': raw['event_id'],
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
    }

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async => server.close(force: true));
    server.listen((req) async {
      final raw = await utf8.decoder.bind(req).join();
      if (req.method == 'GET' &&
          req.uri.path.contains('/accounting/snapshot')) {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(sameIdSnap()));
        await req.response.close();
        return;
      }
      if (req.method == 'POST' && req.uri.path.contains('/accounting/post')) {
        final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
        posts.add(body);
        final localId = '${body['localEventId'] ?? ''}';
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'eventId': localId,
            'payloadFingerprint': snapDb.eventPayloadFingerprint(localId),
            'idempotencyKey': body['idempotencyKey'],
            'workspaceId': ws,
          }),
        );
        await req.response.close();
        return;
      }
      req.response.statusCode = 200;
      req.response.headers.contentType = ContentType.json;
      req.response.write('{}');
      await req.response.close();
    });

    ZarCloudOfflineRepository cloudFor(
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
    ) {
      return ZarCloudOfflineRepository(
        remote: ZarPocketBaseRepository(
          client: ZarPocketBaseClient(
            baseUrl: 'http://${server.address.host}:${server.port}',
            requireHttps: false,
          ),
          workspaceId: ws,
          businessId: ws,
        ),
        local: ZarLocalRepository(db.local!),
        outbox: ZarSyncOutbox(db.local!),
        accounting: db,
        onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
      );
    }

    Future<void> expectHeld({required ZarAccountingSqlite db}) async {
      final postedIds = {for (final p in posts) '${p['localEventId'] ?? ''}'};
      for (final id in blockedLocalEventIds) {
        expect(postedIds.contains(id), isFalse);
      }
      final queued = await queuedPayloadsFor(blockedLocalEventIds, db);
      expect(queued, queuedBefore);
      expect(
        [
          for (final b in db.loadMeltedLotBindings(ws))
            '${b.eventId}|${b.lotId}|${b.kind}|${b.quantityGrams}',
        ]..sort(),
        bindingsBefore,
      );
      final pending = await ZarSyncOutbox(db.local!).pending(limit: 300);
      for (final id in blockedLocalEventIds) {
        final row = pending.firstWhere((e) => e.entityId == id);
        expect(row.lastError, contains('blocked until C5'));
        expect(eventSync(db, id), ZarAccountingLedgerStore.syncProvisional);
        expect(
          eventSync(db, id),
          isNot(ZarAccountingLedgerStore.syncAcknowledged),
        );
        expect(eventSync(db, id), isNot(ZarAccountingLedgerStore.syncRejected));
      }
    }

    var cloud = cloudFor(h.db, h.repo);
    await cloud.drainOutbox();
    expect(
      posts.map((p) => '${p['localEventId'] ?? ''}'),
      contains(samePayEventId),
    );
    expect(
      posts.any(
        (p) => '${p['idempotencyKey'] ?? ''}' == 'r4c-unrelated-contrib',
      ),
      isTrue,
    );
    await expectHeld(db: h.db);
    final postCountAfterFirst = posts.length;
    await cloud.drainOutbox();
    expect(posts, hasLength(postCountAfterFirst));
    await expectHeld(db: h.db);

    h.db.close();
    final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo2 = ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo2.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    repo2.rehydrateFromSqlite();
    snapDb = db2;
    cloud = cloudFor(db2, repo2);
    final postsBeforeReopen = posts.length;
    await cloud.drainOutbox();
    expect(posts.length, postsBeforeReopen);
    await expectHeld(db: db2);
    db2.close();
  });

  test(
    'C3-R5a writer/repo reject complete quote and fresh lot without config',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      createLot(lots: h.lots, lotId: 'lotR5a', grams: '4');
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q-r5a',
        actualAlloyGramsN: '4',
        finenessF: 750,
        quotationTomanQ: BigInt.from(40000000),
        referenceWeightGramsWRef: '4',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: day,
      );
      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.from(40000000),
        acceptedAt: day,
      );
      final bind = ZarMeltedC3CommandGate.bindAcceptedQuotation(
        quotation: accepted,
        asset: gold,
        quantity: '4',
        amountToman: BigInt.from(40000000),
      );

      Future<void> expectQuoteDenied() async {
        final before = freeze(h.db, h.repo);
        expect(
          () => h.writer.postTradeAgreement(
            personId: 'sup-r5a',
            side: 'buy',
            asset: gold,
            quantity: '4',
            amountToman: BigInt.from(40000000),
            actorId: actor,
            effectiveAt: day,
            tradeId: 'r5a-q',
            idempotencyKey: 'r5a-q-${before['events']}',
            meltedQuotationBind: bind,
          ),
          throwsFormatException,
        );
        expectDurableFrozen(freeze(h.db, h.repo), before);
      }

      h.db.rawDatabase.execute(
        'DELETE FROM zar_acct_industry_config WHERE workspace_id = ?',
        [ws],
      );
      await expectQuoteDenied();

      h.db.saveIndustryConfig(ws, {'broken': true});
      await expectQuoteDenied();

      h.db.saveIndustryConfig(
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
      await expectQuoteDenied();

      h.db.saveIndustryConfig(ws, meltedCaps(fineness: const ['740']).toMap());
      await expectQuoteDenied();

      h.db.saveIndustryConfig(ws, meltedCaps().toMap());
      final posted = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r5a2',
        asset: gold,
        quantity: '4',
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r5a-ok',
        idempotencyKey: 'r5a-ok',
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      h.db.rawDatabase.execute(
        'DELETE FROM zar_acct_industry_config WHERE workspace_id = ?',
        [ws],
      );
      final beforeLot = freeze(h.db, h.repo);
      expect(
        () => h.writer.postDelivery(
          obligationId: goldReceiveObl(posted.value!, 'gold:750'),
          quantity: '4',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'r5a-d',
          meltedLotId: 'lotR5a',
        ),
        throwsFormatException,
      );
      expectDurableFrozen(freeze(h.db, h.repo), beforeLot);

      h.db.saveIndustryConfig(ws, meltedCaps().toMap());
      final recv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(posted.value!, 'gold:750'),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r5a-d',
        meltedLotId: 'lotR5a',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      h.db.saveIndustryConfig(ws, meltedCaps(fineness: const ['740']).toMap());
      final replay = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(posted.value!, 'gold:750'),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r5a-d',
        meltedLotId: 'lotR5a',
      );
      expect(replay.allowed, isTrue, reason: replay.denialFa);
      expect(replay.value!.event.eventId, recv.value!.event.eventId);

      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-r5a',
        asset: gold,
        quantity: '4',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'r5a-s',
        idempotencyKey: 'r5a-sa',
      );
      expect(sell.allowed, isFalse);

      h.db.saveIndustryConfig(ws, meltedCaps().toMap());
      final sellOk = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-r5a',
        asset: gold,
        quantity: '4',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        tradeId: 'r5a-s2',
        idempotencyKey: 'r5a-sa2',
      );
      expect(sellOk.allowed, isTrue, reason: sellOk.denialFa);
      final sdlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: goldReceiveObl(sellOk.value!, 'gold:750'),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'r5a-sd',
        meltedLotId: 'lotR5a',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      h.db.saveIndustryConfig(ws, meltedCaps(fineness: const ['740']).toMap());
      final ret = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: sdlv.value!.event.eventId,
        personId: 'cust-r5a',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        reason: 'r5a-ret',
        idempotencyKey: 'r5a-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);

      h.db.rawDatabase.execute(
        'DELETE FROM zar_acct_industry_config WHERE workspace_id = ?',
        [ws],
      );
      final legacy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-leg-r5a',
        asset: gold,
        quantity: '1',
        amountToman: BigInt.from(10000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        tradeId: 'r5a-leg',
        idempotencyKey: 'r5a-leg',
      );
      expect(legacy.allowed, isTrue, reason: legacy.denialFa);
      h.db.close();
    },
  );
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_silver_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_silver_production_consumers.dart';
import 'package:flutter_app/application/accounting/zar_silver_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/experience/zar_experience_mode_toggle.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent E2-F oracles. Literals are approved contract values.
void main() {
  const ws = 'ws-e2f';
  const actor = 'owner-e2f';
  const cash = 'main';
  const cashB = 'vault';
  final day = DateTime.utc(2026, 12, 24, 10);
  final s925 = ZarAssetIdentity.silver(fineness: '925');
  final s999 = ZarAssetIdentity.silver(fineness: '999');
  final gold750 = ZarAssetIdentity.gold(fineness: '750');

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities silverCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.silver},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [s925, s999],
      defaultTradingAssetKey: s925.key,
      displayOrderKeys: [s925.key, s999.key],
    ),
  );

  ZarWorkspaceCapabilities mixedCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.silver,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.currencyFx,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        s925,
        s999,
        gold750,
        ZarAssetIdentity.currency('USD'),
      ],
      defaultTradingAssetKey: s925.key,
      displayOrderKeys: [
        s925.key,
        s999.key,
        gold750.key,
        'currency:USD',
      ],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
    })
  >
  boot({
    List<String> cashboxes = const [cash, cashB],
    ZarWorkspaceCapabilities? caps,
    String? path,
  }) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(ws, (caps ?? silverCaps()).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actor);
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
    return (db: db, repo: repo, cmds: cmds, writer: writer);
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2f-open-cash-$amount',
    );
  }

  String silverObl(
    ZarPostingReceipt receipt,
    String key,
    ZarObligationDirection dir,
  ) => receipt.obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key && o.direction == dir)
      .obligationId;

  String owned(
    ZarPersistentAccountingRepository repo,
    String key, {
    String box = cash,
  }) => repo.memoryStore.cashboxQuantity(
    cashboxId: box,
    identity: ZarAssetIdentity.parse(key),
    ownershipFilter: ZarOwnershipKind.owned,
  );

  BigInt carrying(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  BigInt roleBal(ZarPersistentAccountingRepository repo, String role) => repo
      .memoryStore
      .accountBalanceToman(repo.memoryStore.requireRole(role).accountId);

  BigInt cashBal(ZarPersistentAccountingRepository repo) => BigInt.parse(
    repo.memoryStore.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  );

  void ackAll(ZarPersistentAccountingRepository repo) {
    for (final id in repo.memoryStore.events.keys) {
      repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
  }

  BigInt recognizedAp(ZarPersistentAccountingRepository repo) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.economicKind != ZarObligationEconomicKind.recognizedPayable) {
        continue;
      }
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  BigInt recognizedAr(ZarPersistentAccountingRepository repo) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.economicKind != ZarObligationEconomicKind.recognizedReceivable) {
        continue;
      }
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  BigInt executoryToman(ZarPersistentAccountingRepository repo) {
    var sum = BigInt.zero;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (o.economicKind != ZarObligationEconomicKind.executoryTrade) continue;
      if (!o.isOpen) continue;
      sum += BigInt.parse(o.remainingQuantity);
    }
    return sum;
  }

  String nativeRem(
    ZarPersistentAccountingRepository repo,
    String key,
    ZarObligationDirection dir,
  ) {
    var sum = ZarExactDecimal.parse('0');
    for (final o in repo.memoryStore.obligations.values) {
      if (o.assetIdentity.key != key || o.direction != dir || !o.isOpen) {
        continue;
      }
      sum = sum.add(ZarExactDecimal.parseSigned(o.remainingQuantity));
    }
    return sum.toString();
  }

  ZarSilverFivePathSnapshot snap(
    ZarPersistentAccountingRepository repo, {
    String? cashboxId,
    String? personId,
    List<ZarMarketRateQuote> quotes = const [],
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
  }) => const ZarSilverFivePathQueries().project(
    accountingRepo: repo,
    permissions: owner(),
    workspaceId: ws,
    actorId: actor,
    cashboxId: cashboxId,
    personId: personId,
    quotes: quotes,
    silverOnlyWorkspace: true,
    scope: scope,
    asOf: asOf,
  );

  Future<ZarPostingReceipt> buyReceivePay({
    required ZarFinancialCommands cmds,
    required String personId,
    required String qty,
    required BigInt amount,
    required String prefix,
    ZarAssetIdentity? asset,
    DateTime? at,
  }) async {
    final when = at ?? day;
    final identity = asset ?? s925;
    final buy = cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: personId,
      asset: identity,
      quantity: qty,
      amountToman: amount,
      actorId: actor,
      effectiveAt: when,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
      silverFinenessConfirmed: true,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy.value!,
        identity.key,
        ZarObligationDirection.receive,
      ),
      quantity: qty,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: when,
      idempotencyKey: '$prefix-dlv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final ap = cmds.writer.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.isRecognizedPayable &&
          o.isOpen &&
          o.remainingQuantity == amount.toString(),
    );
    final pay = cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: personId,
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: when,
      obligationId: ap.obligationId,
      idempotencyKey: '$prefix-pay',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    return recv.value!;
  }

  test('E2F-T01 identity isolation and mithqal conversion', () async {
    expect(ZarExactMoneyAndMetal.weightMithqalToGrams('2'), '9.2166');
    final h = await boot(caps: mixedCaps());
    seedCash(h.writer, BigInt.from(1000000000));
    h.writer.postOpeningInventory(
      asset: s925,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-925',
    );
    h.writer.postOpeningInventory(
      asset: s999,
      quantity: '5',
      carryingCostToman: BigInt.from(6000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-999',
    );
    h.writer.postOpeningInventory(
      asset: gold750,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-gold',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-usd',
    );
    expect(owned(h.repo, 'silver:925'), '10');
    expect(owned(h.repo, 'silver:999'), '5');
    expect(owned(h.repo, 'gold:750'), '10');
    expect(owned(h.repo, 'currency:USD'), '100');
    expect(owned(h.repo, 'silver:925'), isNot(owned(h.repo, 'silver:999')));
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventorySilver),
      BigInt.from(16000000),
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryGold),
      BigInt.from(10000000),
    );
    final mith = await boot();
    seedCash(mith.writer, BigInt.from(1000000000));
    mith.writer.postOpeningInventory(
      asset: s925,
      quantity: '2',
      unit: 'mithqal',
      carryingCostToman: BigInt.from(460830),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-mith',
    );
    expect(owned(mith.repo, 'silver:925'), '9.2166');
    h.db.close();
    mith.db.close();
  });

  test('E2F-T02 agreement, unpaid partial, payment, and full', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '100',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't02',
      idempotencyKey: 't02',
      silverFinenessConfirmed: true,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    expect(owned(h.repo, s925.key), '0');
    expect(cashBal(h.repo), BigInt.from(1000000000));
    expect(carrying(h.repo, s925.key), BigInt.zero);
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(executoryToman(h.repo), BigInt.from(5000000));
    expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '100');
    expect(snap(h.repo).silverRevenueToman ?? BigInt.zero, BigInt.zero);
    expect(snap(h.repo).silverAllocatedCogsToman ?? BigInt.zero, BigInt.zero);

    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't02-dlv40',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(owned(h.repo, s925.key), '40');
    expect(cashBal(h.repo), BigInt.from(1000000000));
    expect(carrying(h.repo, s925.key), BigInt.from(2000000));
    expect(recognizedAp(h.repo), BigInt.from(2000000));
    expect(executoryToman(h.repo), BigInt.from(3000000));
    expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '60');
    expect(executoryToman(h.repo) + recognizedAp(h.repo), BigInt.from(5000000));

    final ap = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(2000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 't02-pay20',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(executoryToman(h.repo), BigInt.from(3000000));
    expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '60');
    expect(carrying(h.repo, s925.key), BigInt.from(2000000));
    expect(cashBal(h.repo), BigInt.from(998000000));
    h.db.close();

    final paid = await boot();
    seedCash(paid.writer, BigInt.from(1000000000));
    final buy2 = paid.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '100',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't02b',
      idempotencyKey: 't02b',
      silverFinenessConfirmed: true,
    );
    paid.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy2.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't02b-dlv',
    );
    final ap2 = paid.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    paid.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(2000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap2.obligationId,
      idempotencyKey: 't02b-pay',
    );
    expect(owned(paid.repo, s925.key), '40');
    expect(cashBal(paid.repo), BigInt.from(998000000));
    expect(carrying(paid.repo, s925.key), BigInt.from(2000000));
    expect(recognizedAp(paid.repo), BigInt.zero);
    expect(executoryToman(paid.repo), BigInt.from(3000000));
    expect(nativeRem(paid.repo, s925.key, ZarObligationDirection.receive), '60');

    paid.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy2.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '60',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't02b-dlv60',
    );
    final ap3 = paid.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    paid.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(3000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap3.obligationId,
      idempotencyKey: 't02b-pay2',
    );
    expect(owned(paid.repo, s925.key), '100');
    expect(cashBal(paid.repo), BigInt.from(995000000));
    expect(carrying(paid.repo, s925.key), BigInt.from(5000000));
    expect(recognizedAp(paid.repo), BigInt.zero);
    expect(executoryToman(paid.repo), BigInt.zero);
    expect(
      roleBal(paid.repo, ZarAccountSystemRole.inventorySilver),
      BigInt.from(5000000),
    );
    expect(roleBal(paid.repo, ZarAccountSystemRole.inventoryGold), BigInt.zero);
    paid.db.close();
  });

  test('E2F-T03 sale and partial collection', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't03',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(2400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't03-sell',
      idempotencyKey: 't03-sell',
      silverFinenessConfirmed: true,
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 't03-sd',
    );
    expect(dlv.allowed, isTrue, reason: dlv.denialFa);
    expect(owned(h.repo, s925.key), '60');
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));
    expect(snap(h.repo).silverRevenueToman, BigInt.from(2400000));
    expect(snap(h.repo).silverAllocatedCogsToman, BigInt.from(2000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(400000));
    expect(recognizedAr(h.repo), BigInt.from(2400000));
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere((o) => o.isRecognizedReceivable && o.isOpen)
          .obligationId,
      idempotencyKey: 't03-col',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(recognizedAr(h.repo), BigInt.from(1400000));
    expect(snap(h.repo).silverRevenueToman, BigInt.from(2400000));
    expect(snap(h.repo).silverAllocatedCogsToman, BigInt.from(2000000));
    expect(owned(h.repo, s925.key), '60');
    h.db.close();
  });

  test('E2F-T04 moving WAC; first-lot 2000000 fails', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't04a',
    );
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(7000000),
      prefix: 't04b',
      at: day.add(const Duration(hours: 1)),
    );
    expect(owned(h.repo, s925.key), '200');
    expect(carrying(h.repo, s925.key), BigInt.from(12000000));
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(3000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 't04-sell',
      idempotencyKey: 't04-sell',
      silverFinenessConfirmed: true,
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(3000000),
      idempotencyKey: 't04-sd',
    );
    expect(snap(h.repo).silverAllocatedCogsToman, BigInt.from(2400000));
    expect(snap(h.repo).silverAllocatedCogsToman, isNot(BigInt.from(2000000)));
    expect(owned(h.repo, s925.key), '160');
    expect(carrying(h.repo, s925.key), BigInt.from(9600000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(600000));
    h.db.close();
  });

  test('E2F-T05 checkpoint, 999 isolation, book vs market, reopen', () async {
    final dir = await Directory.systemTemp.createTemp('e2f-t05-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    final h = await boot(path: path);
    seedCash(h.writer, BigInt.from(100000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't05',
    );
    h.writer.postOpeningInventory(
      asset: s999,
      quantity: '10',
      carryingCostToman: BigInt.from(900000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't05-999-open',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(2400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't05-sell',
      idempotencyKey: 't05-sell',
      silverFinenessConfirmed: true,
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(2400000),
      idempotencyKey: 't05-sd',
    );
    expect(owned(h.repo, s925.key), '60');
    expect(cashBal(h.repo), BigInt.from(97400000));
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));
    expect(snap(h.repo).silverAllocatedCogsToman, BigInt.from(2000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(400000));
    expect(owned(h.repo, s999.key), '10');
    expect(carrying(h.repo, s999.key), BigInt.from(900000));

    final missing = snap(h.repo);
    expect(missing.pool(s925.key)!.workspaceCarryingToman, BigInt.from(3000000));
    expect(missing.pool(s925.key)!.marketValueToman, isNull);
    final journalsBefore = h.repo.memoryStore.journals.length;
    final quoted = snap(
      h.repo,
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'q-silver',
          workspaceId: ws,
          assetIdentity: s925,
          unitPriceToman: BigInt.from(60000),
          quotedAt: day,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'gram',
          direction: 'sell',
        ),
      ],
    );
    expect(quoted.pool(s925.key)!.marketValueToman, BigInt.from(3600000));
    expect(quoted.pool(s925.key)!.workspaceCarryingToman, BigInt.from(3000000));
    expect(quoted.managerialMarginToman, BigInt.from(400000));
    expect(h.repo.memoryStore.journals.length, journalsBefore);
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));

    h.db.close();
    final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo2 = ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo2.bootstrapLab(cashboxIds: const [cash, cashB], actorId: actor);
    repo2.rehydrateFromSqlite();
    expect(owned(repo2, s925.key), '60');
    expect(cashBal(repo2), BigInt.from(97400000));
    expect(carrying(repo2, s925.key), BigInt.from(3000000));
    db2.close();
  });

  test('E2F-T06 T07 original-cost returns after intervening purchase', () async {
    Future<({String sellEventId, dynamic h})> afterT04() async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '100',
        amount: BigInt.from(5000000),
        prefix: 't06a',
      );
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '100',
        amount: BigInt.from(7000000),
        prefix: 't06b',
        at: day.add(const Duration(hours: 1)),
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: s925,
        quantity: '40',
        amountToman: BigInt.from(3000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 't06-sell',
        idempotencyKey: 't06-sell',
        silverFinenessConfirmed: true,
      );
      final dlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: silverObl(
          sell.value!,
          s925.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '40',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        settleAmountToman: BigInt.from(3000000),
        idempotencyKey: 't06-sd',
      );
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '40',
        amount: BigInt.from(3200000),
        prefix: 't06c',
        at: day.add(const Duration(hours: 3)),
      );
      expect(owned(h.repo, s925.key), '200');
      expect(carrying(h.repo, s925.key), BigInt.from(12800000));
      return (sellEventId: dlv.value!.event.eventId, h: h);
    }

    final partial = await afterT04();
    final ret = partial.h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: partial.sellEventId,
      personId: 'cust',
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت جزئی نقره',
      assetIdentityKey: s925.key,
      idempotencyKey: 't06-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(owned(partial.h.repo, s925.key), '220');
    expect(carrying(partial.h.repo, s925.key), BigInt.from(14000000));
    expect(carrying(partial.h.repo, s925.key), isNot(BigInt.from(14080000)));
    expect(snap(partial.h.repo).silverRevenueToman, BigInt.from(1500000));
    expect(snap(partial.h.repo).silverAllocatedCogsToman, BigInt.from(1200000));
    expect(snap(partial.h.repo).silverAllocatedCogsToman, isNot(BigInt.from(1280000)));
    expect(snap(partial.h.repo).managerialMarginToman, BigInt.from(300000));
    partial.h.db.close();

    final full = await afterT04();
    final fret = full.h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: full.sellEventId,
      personId: 'cust',
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت کامل نقره',
      assetIdentityKey: s925.key,
      idempotencyKey: 't07-ret',
    );
    expect(fret.allowed, isTrue, reason: fret.denialFa);
    expect(owned(full.h.repo, s925.key), '240');
    expect(carrying(full.h.repo, s925.key), BigInt.from(15200000));
    expect(snap(full.h.repo).silverRevenueToman ?? BigInt.zero, BigInt.zero);
    expect(snap(full.h.repo).silverAllocatedCogsToman ?? BigInt.zero, BigInt.zero);
    expect(snap(full.h.repo).managerialMarginToman ?? BigInt.zero, BigInt.zero);
    full.h.db.close();
  });

  test('E2F-T08 T09 residual depletion', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't08',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '100',
      amountToman: BigInt.from(6000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't08-sell',
      idempotencyKey: 't08-sell',
      silverFinenessConfirmed: true,
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(6000000),
      idempotencyKey: 't08-sd',
    );
    expect(owned(h.repo, s925.key), '0');
    expect(carrying(h.repo, s925.key), BigInt.zero);
    expect(snap(h.repo).silverAllocatedCogsToman, BigInt.from(5000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(1000000));
    h.db.close();

    final h2 = await boot();
    seedCash(h2.writer, BigInt.from(1000000000));
    await buyReceivePay(
      cmds: h2.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't09a',
    );
    await buyReceivePay(
      cmds: h2.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(7000000),
      prefix: 't09b',
      at: day.add(const Duration(hours: 1)),
    );
    final sell40 = h2.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(3000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 't09-sell40',
      idempotencyKey: 't09-sell40',
      silverFinenessConfirmed: true,
    );
    h2.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell40.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(3000000),
      idempotencyKey: 't09-sd40',
    );
    final sell160 = h2.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '160',
      amountToman: BigInt.from(12000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      tradeId: 't09-sell160',
      idempotencyKey: 't09-sell160',
      silverFinenessConfirmed: true,
    );
    final dlv160 = h2.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell160.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '160',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      settleAmountToman: BigInt.from(12000000),
      idempotencyKey: 't09-sd160',
    );
    expect(owned(h2.repo, s925.key), '0');
    expect(carrying(h2.repo, s925.key), BigInt.zero);
    final residualCogs = h2.repo.memoryStore.journals.values
        .firstWhere((j) => j.eventId == dlv160.value!.event.eventId)
        .lines
        .where(
          (l) =>
              l.accountId ==
              h2.repo.memoryStore
                  .requireRole(ZarAccountSystemRole.cogs)
                  .accountId,
        )
        .fold(BigInt.zero, (s, l) => s + l.debitToman);
    expect(residualCogs, BigInt.from(9600000));
    h2.db.close();
  });

  test('E2F-T10 purchase return has no sales margin', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final recv = await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't10',
    );
    final pret = h.cmds.postPurchaseReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: recv.event.eventId,
      personId: 'sup',
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      reason: 'برگشت خرید نقره',
      assetIdentityKey: s925.key,
      idempotencyKey: 't10-pret',
    );
    expect(pret.allowed, isTrue, reason: pret.denialFa);
    expect(owned(h.repo, s925.key), '60');
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));
    expect(snap(h.repo).silverRevenueToman ?? BigInt.zero, BigInt.zero);
    expect(snap(h.repo).silverAllocatedCogsToman ?? BigInt.zero, BigInt.zero);
    expect(snap(h.repo).managerialMarginToman ?? BigInt.zero, BigInt.zero);
    h.db.close();
  });

  test('E2F-T11 documented zero vs missing; zero-cost return held', () async {
    final zero = await boot();
    seedCash(zero.writer, BigInt.from(1000000000));
    zero.writer.postOpeningInventory(
      asset: s925,
      quantity: '1000000',
      carryingCostToman: BigInt.one,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't11-zero-open',
    );
    final zSell = zero.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(2400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't11-zero-sell',
      idempotencyKey: 't11-zero-sell',
      silverFinenessConfirmed: true,
    );
    final zDlv = zero.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        zSell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 't11-zero-sd',
    );
    expect(zDlv.allowed, isTrue, reason: zDlv.denialFa);
    expect(
      zDlv.value!.journals.any((j) => (j.memo ?? '').contains('cogs:validZero')),
      isTrue,
    );
    expect(snap(zero.repo).silverRevenueToman, BigInt.from(2400000));
    expect(snap(zero.repo).silverAllocatedCogsToman, BigInt.zero);
    expect(snap(zero.repo).managerialMarginToman, BigInt.from(2400000));
    final zRet = zero.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: zDlv.value!.event.eventId,
      personId: 'cust',
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      reason: 'برگشت بهای صفر',
      assetIdentityKey: s925.key,
      idempotencyKey: 't11-zero-ret',
    );
    expect(zRet.allowed, isFalse);
    zero.db.close();

    final missing = await boot();
    seedCash(missing.writer, BigInt.from(1000000000));
    await buyReceivePay(
      cmds: missing.cmds,
      personId: 'sup',
      qty: '100',
      amount: BigInt.from(5000000),
      prefix: 't11m',
    );
    final mSell = missing.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '40',
      amountToman: BigInt.from(2400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't11m-sell',
      idempotencyKey: 't11m-sell',
      silverFinenessConfirmed: true,
    );
    final mDlv = missing.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        mSell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 't11m-sd',
    );
    expect(mDlv.allowed, isTrue, reason: mDlv.denialFa);
    final saleJournal = missing.repo.memoryStore.journals.values.firstWhere(
      (j) => j.eventId == mDlv.value!.event.eventId,
    );
    missing.repo.memoryStore.journals[saleJournal.journalId] = ZarJournalEntry(
      journalId: saleJournal.journalId,
      workspaceId: saleJournal.workspaceId,
      eventId: saleJournal.eventId,
      documentNumber: saleJournal.documentNumber,
      effectiveAt: saleJournal.effectiveAt,
      createdAt: saleJournal.createdAt,
      periodId: saleJournal.periodId,
      status: saleJournal.status,
      policyVersion: saleJournal.policyVersion,
      actorId: saleJournal.actorId,
      lines: [
        for (final line in saleJournal.lines)
          if (line.accountId !=
                  missing.repo.memoryStore
                      .requireRole(ZarAccountSystemRole.inventorySilver)
                      .accountId &&
              line.accountId !=
                  missing.repo.memoryStore
                      .requireRole(ZarAccountSystemRole.cogs)
                      .accountId)
            line,
      ],
      memo: 'تحویل فروش بدون بهای مستند',
      reversesJournalId: saleJournal.reversesJournalId,
    );
    expect(snap(missing.repo).managerialFiguresAvailable, isFalse);
    expect(snap(missing.repo).managerialMarginToman, isNull);
    missing.db.close();
  });

  test('fresh 1400/1410 split, historical hold, unrelated gold continues', () async {
    final fresh = await boot(caps: mixedCaps());
    seedCash(fresh.writer, BigInt.from(1000000000));
    fresh.writer.postOpeningInventory(
      asset: gold750,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'split-gold',
    );
    fresh.writer.postOpeningInventory(
      asset: s925,
      quantity: '10',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'split-silver',
    );
    expect(
      roleBal(fresh.repo, ZarAccountSystemRole.inventoryGold),
      BigInt.from(10000000),
    );
    expect(
      roleBal(fresh.repo, ZarAccountSystemRole.inventorySilver),
      BigInt.from(20000000),
    );
    expect(carrying(fresh.repo, gold750.key), BigInt.from(10000000));
    expect(carrying(fresh.repo, s925.key), BigInt.from(20000000));
    fresh.db.close();

    final hist = await boot(caps: mixedCaps());
    seedCash(hist.writer, BigInt.from(1000000000));
    hist.writer.postOpeningInventory(
      asset: gold750,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'hist-gold',
    );
    hist.writer.postOpeningInventory(
      asset: s925,
      quantity: '10',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'hist-silver',
    );
    final goldId = hist.repo.memoryStore
        .requireRole(ZarAccountSystemRole.inventoryGold)
        .accountId;
    final silverId = hist.repo.memoryStore
        .requireRole(ZarAccountSystemRole.inventorySilver)
        .accountId;
    hist.db.rawDatabase.execute(
      'UPDATE zar_acct_journal_lines SET account_id = ? WHERE account_id = ?',
      [goldId, silverId],
    );
    hist.repo.rehydrateFromSqlite();
    ackAll(hist.repo);
    expect(hist.repo.memoryStore.historicalSilverCarryingOnGoldUnproven(), isTrue);
    final reports = ZarAccountingReports(hist.repo.memoryStore);
    final pairs = reports
        .controlReconciliation()
        .pairs
        .where((p) => p.name.startsWith('inventory:'))
        .toList();
    expect(pairs, hasLength(1));
    expect(pairs.single.generalLedgerToman, BigInt.from(30000000));
    expect(snap(hist.repo).incomplete, isTrue);
    final blocked = hist.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '1',
      amountToman: BigInt.from(50000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'hist-new',
      idempotencyKey: 'hist-new',
      silverFinenessConfirmed: true,
    );
    expect(blocked.allowed, isTrue, reason: blocked.denialFa);
    final blockedRecv = hist.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        blocked.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'hist-new-dlv',
    );
    expect(blockedRecv.allowed, isFalse);
    expect(
      () => hist.writer.postOpeningInventory(
        asset: s925,
        quantity: '1',
        carryingCostToman: BigInt.from(50000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'hist-open',
      ),
      throwsFormatException,
    );
    final goldBuy = hist.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-g',
      asset: gold750,
      quantity: '1',
      amountToman: BigInt.from(400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'hist-gold-buy',
      idempotencyKey: 'hist-gold-buy',
    );
    expect(goldBuy.allowed, isTrue, reason: goldBuy.denialFa);
    hist.db.close();
  });

  testWidgets('five-path Person permissions Simple/Professional and Quick Add', (
    tester,
  ) async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    for (final pid in const ['sup', 'cust']) {
      h.db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$pid', '$pid', 0, 1, 1, '$actor')
''');
    }
    final bought = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-silver-buy',
      operation: 'خرید',
      personId: 'sup',
      quantityGrams: '100',
      fineness: '925',
      silverFinenessConfirmed: true,
      totalToman: BigInt.from(5000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '100',
      settledToman: BigInt.from(5000000),
    );
    expect(bought.allowed, isTrue, reason: bought.denialFa);
    expect(owned(h.repo, s925.key), '100');
    final sold = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-silver-sell',
      operation: 'فروش',
      personId: 'cust',
      quantityGrams: '40',
      fineness: '925',
      silverFinenessConfirmed: true,
      totalToman: BigInt.from(2400000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '40',
      settledToman: BigInt.from(2400000),
    );
    expect(sold.allowed, isTrue, reason: sold.denialFa);
    expect(owned(h.repo, s925.key), '60');
    expect(carrying(h.repo, s925.key), BigInt.from(3000000));

    final home = ZarSilverProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      silverOnlyWorkspace: true,
    );
    final box = ZarSilverProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final person = ZarSilverProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'sup',
    );
    final pendingReports = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(pendingReports.pool(s925.key), isNull);
    ackAll(h.repo);
    final reports = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(home.pool(s925.key)!.workspaceOwnedQuantity, '60');
    expect(box.pool(s925.key)!.locationOwnedQuantity, '60');
    expect(
      reports.pool(s925.key)!.workspaceCarryingToman,
      BigInt.from(3000000),
    );
    expect(person.personFa, isNot(equals('ناموجود')));
    expect(
      home.pool(s925.key)!.workspaceOwnedQuantity,
      reports.pool(s925.key)!.workspaceOwnedQuantity,
    );
    expect(
      home.pool(s925.key)!.workspaceCarryingToman,
      reports.pool(s925.key)!.workspaceCarryingToman,
    );

    var mode = ZarAccountingUiMode.simple;
    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  ZarExperienceModeToggle(
                    mode: mode,
                    onChanged: (next) => setState(() => mode = next),
                  ),
                  Expanded(
                    child: FinancialReportsHubScreen(
                      store: h.repo.memoryStore,
                      uiMode: mode,
                      permissions: owner(),
                      silverReportsFa: reports.reportsFa,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: ساده'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('silver-report-canonical')),
      300,
    );
    expect(find.byKey(const ValueKey('silver-report-canonical')), findsOneWidget);
    final simpleOwned = reports.pool(s925.key)!.workspaceOwnedQuantity;
    final simpleCarry = reports.pool(s925.key)!.workspaceCarryingToman;
    await tester.tap(find.text('نمای حرفه‌ای'));
    await tester.pumpAndSettle();
    expect(mode, ZarAccountingUiMode.professional);
    final after = ZarSilverProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(after.pool(s925.key)!.workspaceOwnedQuantity, simpleOwned);
    expect(after.pool(s925.key)!.workspaceCarryingToman, simpleCarry);
    expect(after.reportsFa, reports.reportsFa);

    final hidden = const ZarSilverFivePathQueries().project(
      accountingRepo: h.repo,
      permissions: ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      ),
      workspaceId: ws,
      actorId: actor,
    );
    expect(hidden.capitalVisible, isFalse);
    expect(hidden.managerialMarginToman, isNull);
    expect(hidden.silverCarryingToman, isNull);
    expect(hidden.reportsFa.contains('3000000'), isFalse);

    final foreign = const ZarSilverFivePathQueries().project(
      accountingRepo: h.repo,
      permissions: ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: 'other-ws',
      ),
      workspaceId: 'other-ws',
      actorId: actor,
    );
    expect(foreign.available, isFalse);

    final unconfirmed = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '1',
      amountToman: BigInt.from(50000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'neg-unconf',
      idempotencyKey: 'neg-unconf',
    );
    expect(unconfirmed.allowed, isFalse);

    final missingFin = const ZarSilverQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-missing-fin',
      operation: 'خرید',
      personId: 'sup',
      quantityGrams: '1',
      fineness: '',
      silverFinenessConfirmed: true,
      totalToman: BigInt.from(50000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      deliveredQuantity: '1',
      settledToman: BigInt.from(50000),
    );
    expect(missingFin.allowed, isFalse);

    expect(
      () => ZarAssetIdentity.parse('sbullion:1'),
      throwsFormatException,
    );
    h.db.close();
  });

  test('native settlement, transfer, disable, cross-fineness, negatives', () async {
    final h = await boot(caps: mixedCaps());
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '100',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'nat',
      idempotencyKey: 'nat',
      silverFinenessConfirmed: true,
    );
    final toman = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: silverObl(
        buy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      idempotencyKey: 'nat-toman',
    );
    expect(toman.allowed, isFalse);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'nat-r1',
    );
    expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '60');
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        buy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '60',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'nat-r2',
    );
    expect(nativeRem(h.repo, s925.key, ZarObligationDirection.receive), '0');
    final ap = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 'nat-pay',
    );
    final beforeCarry = carrying(h.repo, s925.key);
    final xfer = h.cmds.postTransfer(
      permissions: owner(),
      workspaceId: ws,
      fromCashboxId: cash,
      toCashboxId: cashB,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      asset: s925,
      quantity: '30',
      idempotencyKey: 'nat-x',
    );
    expect(xfer.allowed, isTrue, reason: xfer.denialFa);
    expect(owned(h.repo, s925.key), '70');
    expect(owned(h.repo, s925.key, box: cashB), '30');
    expect(carrying(h.repo, s925.key), beforeCarry);

    h.writer.postOpeningInventory(
      asset: s999,
      quantity: '10',
      carryingCostToman: BigInt.from(900000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'nat-999',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: s925,
      quantity: '10',
      amountToman: BigInt.from(600000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'nat-sell',
      idempotencyKey: 'nat-sell',
      silverFinenessConfirmed: true,
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final before925 = owned(h.repo, s925.key);
    final before999 = owned(h.repo, s999.key);
    final beforeCarry925 = carrying(h.repo, s925.key);
    final beforeCarry999 = carrying(h.repo, s999.key);
    final crossWrongPool = const ZarSilverQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'nat-cross-999',
      operation: 'تحویل',
      personId: 'cust',
      quantityGrams: '10',
      fineness: '999',
      silverFinenessConfirmed: true,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
    );
    expect(crossWrongPool.allowed, isFalse);
    expect(owned(h.repo, s925.key), before925);
    expect(owned(h.repo, s999.key), before999);
    expect(carrying(h.repo, s925.key), beforeCarry925);
    expect(carrying(h.repo, s999.key), beforeCarry999);
    final goldQtyBefore = owned(h.repo, gold750.key);
    final goldBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-sup',
      asset: gold750,
      quantity: '1',
      amountToman: BigInt.from(400000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'nat-gold-buy',
      idempotencyKey: 'nat-gold-buy',
    );
    expect(goldBuy.allowed, isTrue, reason: goldBuy.denialFa);
    final crossGold = const ZarSilverQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'nat-cross-gold',
      operation: 'دریافت',
      personId: 'gold-sup',
      quantityGrams: '1',
      fineness: '925',
      silverFinenessConfirmed: true,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
    );
    expect(crossGold.allowed, isFalse);
    expect(owned(h.repo, s925.key), before925);
    expect(owned(h.repo, gold750.key), goldQtyBefore);
    final fulfillCorrect = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        sell.value!,
        s925.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'nat-correct-dlv',
    );
    expect(fulfillCorrect.allowed, isTrue, reason: fulfillCorrect.denialFa);
    expect(owned(h.repo, s925.key), '60');
    expect(owned(h.repo, s999.key), '10');

    final openBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup2',
      asset: s925,
      quantity: '2',
      amountToman: BigInt.from(100000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      tradeId: 'nat-open',
      idempotencyKey: 'nat-open',
      silverFinenessConfirmed: true,
    );
    expect(openBuy.allowed, isTrue, reason: openBuy.denialFa);
    h.db.saveIndustryConfig(
      ws,
      ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('USD')],
          defaultTradingAssetKey: 'currency:USD',
          displayOrderKeys: ['currency:USD'],
        ),
      ).toMap(),
    );
    final denied = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup3',
      asset: s925,
      quantity: '1',
      amountToman: BigInt.from(50000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      tradeId: 'nat-new',
      idempotencyKey: 'nat-new',
      silverFinenessConfirmed: true,
    );
    expect(denied.allowed, isFalse);
    final complete = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: silverObl(
        openBuy.value!,
        s925.key,
        ZarObligationDirection.receive,
      ),
      quantity: '2',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      idempotencyKey: 'nat-complete',
    );
    expect(complete.allowed, isTrue, reason: complete.denialFa);

    final zeroQty = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: s925,
      quantity: '0',
      amountToman: BigInt.from(1),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      tradeId: 'neg-zero',
      idempotencyKey: 'neg-zero',
      silverFinenessConfirmed: true,
    );
    expect(zeroQty.allowed, isFalse);

    final backup = h.db.exportBackup(ws);
    h.db.close();
    final restored = await ZarAccountingSqlite.openUnifiedMemory();
    restored.saveIndustryConfig(ws, mixedCaps().toMap());
    restored.restoreBackup(backup, targetWorkspaceId: ws);
    final repo2 = ZarPersistentAccountingRepository(
      db: restored,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo2.bootstrapLab(cashboxIds: const [cash, cashB], actorId: actor);
    repo2.rehydrateFromSqlite();
    expect(owned(repo2, s999.key), '10');
    restored.close();
  });
}

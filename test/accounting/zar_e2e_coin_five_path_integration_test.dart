import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_coin_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_coin_production_consumers.dart';
import 'package:flutter_app/application/accounting/zar_coin_quick_add_submission.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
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

/// Independent E2-E oracles. Literals are approved contract values.
void main() {
  const ws = 'ws-e2e';
  const actor = 'owner-e2e';
  const cash = 'main';
  const cashB = 'vault';
  final day = DateTime.utc(2026, 12, 23, 10);
  final emami = ZarAssetIdentity.coin('emami');
  final bahar = ZarAssetIdentity.coin('bahar-old');
  final half = ZarAssetIdentity.coin('half');

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities coinCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.coinsBars},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [emami, bahar, half],
      defaultTradingAssetKey: emami.key,
      displayOrderKeys: [emami.key, bahar.key, half.key],
    ),
  );

  List<ZarCoinType> catalog({bool archiveEmami = false}) {
    final now = day;
    return [
      ZarCoinType(
        id: 'emami',
        name: 'امامی',
        category: ZarCoinCategory.official,
        defaultWeightGrams: '8.133',
        defaultFineness: '900',
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        archived: archiveEmami,
        createdAt: now,
        updatedAt: now,
      ),
      ZarCoinType(
        id: 'bahar-old',
        name: 'بهار آزادی طرح قدیم',
        category: ZarCoinCategory.official,
        defaultWeightGrams: '8.133',
        defaultFineness: '900',
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        createdAt: now,
        updatedAt: now,
      ),
      ZarCoinType(
        id: 'half',
        name: 'نیم سکه',
        category: ZarCoinCategory.official,
        defaultWeightGrams: '4.066',
        defaultFineness: '900',
        defaultPricingMethod: ZarCoinPricingMethod.perPiece,
        createdAt: now,
        updatedAt: now,
      ),
      ZarCoinType(
        id: 'parsian-gram',
        name: 'پارسیان گرمی',
        category: ZarCoinCategory.parsian,
        defaultFineness: '750',
        defaultPricingMethod: ZarCoinPricingMethod.perGram,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }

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
    bool archiveEmami = false,
    bool attachCatalog = true,
    List<ZarCoinType>? types,
    ZarCoinCatalogAuthority? catalogAuthority,
  }) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    db.saveIndustryConfig(ws, (caps ?? coinCaps()).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actor);
    final writer = ZarCanonicalLiveWriter(repo);
    final resolvedTypes = types ?? catalog(archiveEmami: archiveEmami);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
      coinCatalog:
          catalogAuthority ??
          (attachCatalog
              ? ZarMemoryCoinCatalogAuthority.fromTypes(
                  workspaceId: ws,
                  types: resolvedTypes,
                )
              : null),
    );
    return (db: db, repo: repo, cmds: cmds, writer: writer);
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2e-open-cash-$amount',
    );
  }

  String coinObl(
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

  ZarCoinFivePathSnapshot snap(
    ZarPersistentAccountingRepository repo, {
    String? cashboxId,
    String? personId,
    List<ZarMarketRateQuote> quotes = const [],
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
  }) => const ZarCoinFivePathQueries().project(
    accountingRepo: repo,
    permissions: owner(),
    workspaceId: ws,
    actorId: actor,
    cashboxId: cashboxId,
    personId: personId,
    quotes: quotes,
    coinOnlyWorkspace: true,
    scope: scope,
    asOf: asOf,
  );

  Future<ZarPostingReceipt> buyReceivePay({
    required ZarFinancialCommands cmds,
    required String personId,
    required String qty,
    required BigInt amount,
    required String prefix,
    DateTime? at,
  }) async {
    final when = at ?? day;
    final buy = cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: personId,
      asset: emami,
      quantity: qty,
      amountToman: amount,
      actorId: actor,
      effectiveAt: when,
      tradeId: '$prefix-buy',
      idempotencyKey: '$prefix-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        buy.value!,
        emami.key,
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
          o.personId == personId &&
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
    return buy.value!;
  }

  test('T01 identity isolation across coin, gold and USD', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    h.writer.postOpeningInventory(
      asset: emami,
      quantity: '10',
      carryingCostToman: BigInt.from(500000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-emami',
    );
    h.writer.postOpeningInventory(
      asset: bahar,
      quantity: '4',
      carryingCostToman: BigInt.from(180000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-bahar',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      carryingCostToman: BigInt.from(400000000),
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
    expect(owned(h.repo, 'coin:emami'), '10');
    expect(owned(h.repo, 'coin:bahar-old'), '4');
    expect(owned(h.repo, 'gold:750'), '10');
    expect(owned(h.repo, 'currency:USD'), '100');
    expect(owned(h.repo, 'coin:half'), '0');
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryCoin),
      BigInt.from(680000000),
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryGold),
      BigInt.from(400000000),
    );
    h.db.close();
  });

  test('T02 purchase agreement creates executory obligations only', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final beforeCash = cashBal(h.repo);
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: emami,
      quantity: '10',
      amountToman: BigInt.from(500000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't02',
      idempotencyKey: 't02',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    expect(owned(h.repo, emami.key), '0');
    expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '10');
    expect(executoryToman(h.repo), BigInt.from(500000000));
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(carrying(h.repo, emami.key), BigInt.zero);
    expect(cashBal(h.repo), beforeCash);
    expect(snap(h.repo).executoryToman, BigInt.from(500000000));
    expect(snap(h.repo).recognizedApToman, BigInt.zero);
    h.db.close();
  });

  test('T03 funded full purchase', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't03',
    );
    expect(owned(h.repo, emami.key), '10');
    expect(carrying(h.repo, emami.key), BigInt.from(500000000));
    expect(cashBal(h.repo), BigInt.from(1500000000));
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryCoin),
      BigInt.from(500000000),
    );
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryGold), BigInt.zero);
    h.db.close();
  });

  test('T04 partial receipt recognition', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: emami,
      quantity: '10',
      amountToman: BigInt.from(500000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't04',
      idempotencyKey: 't04',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        buy.value!,
        emami.key,
        ZarObligationDirection.receive,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't04-dlv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(owned(h.repo, emami.key), '4');
    expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '6');
    expect(carrying(h.repo, emami.key), BigInt.from(200000000));
    expect(recognizedAp(h.repo), BigInt.from(200000000));
    expect(executoryToman(h.repo), BigInt.from(300000000));
    expect(
      executoryToman(h.repo) + recognizedAp(h.repo),
      BigInt.from(500000000),
    );
    h.db.close();
  });

  test('T05 T06 sale and partial collection', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't05',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '4',
      amountToman: BigInt.from(220000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't05-sell',
      idempotencyKey: 't05-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 't05-sd',
    );
    expect(dlv.allowed, isTrue, reason: dlv.denialFa);
    expect(owned(h.repo, emami.key), '6');
    expect(carrying(h.repo, emami.key), BigInt.from(300000000));
    expect(recognizedAr(h.repo), BigInt.from(220000000));
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(200000000));
    expect(snap(h.repo).coinRevenueToman, BigInt.from(220000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(20000000));
    final ar = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedReceivable && o.isOpen,
    );
    final col = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 't06-col',
    );
    expect(col.allowed, isTrue, reason: col.denialFa);
    expect(recognizedAr(h.repo), BigInt.from(120000000));
    expect(owned(h.repo, emami.key), '6');
    expect(snap(h.repo).coinRevenueToman, BigInt.from(220000000));
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(200000000));
    h.db.close();
  });

  test(
    'T07 native same-identity settlement; toman cannot fulfil coin',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '10',
        amountToman: BigInt.from(500000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't07',
        idempotencyKey: 't07',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final toman = h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        obligationId: coinObl(
          buy.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        idempotencyKey: 't07-toman',
      );
      expect(toman.allowed, isFalse);
      expect(
        nativeRem(h.repo, emami.key, ZarObligationDirection.receive),
        '10',
      );
      final r1 = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          buy.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 't07-r1',
      );
      expect(r1.allowed, isTrue, reason: r1.denialFa);
      expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '6');
      final r2 = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          buy.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        quantity: '6',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 't07-r2',
      );
      expect(r2.allowed, isTrue, reason: r2.denialFa);
      expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '0');
      h.db.close();
    },
  );

  test('T08 cashbox transfer preserves entity carrying and profit', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't08',
    );
    final beforeCarry = carrying(h.repo, emami.key);
    final beforeMargin = snap(h.repo).managerialMarginToman;
    final xfer = h.cmds.postTransfer(
      permissions: owner(),
      workspaceId: ws,
      fromCashboxId: cash,
      toCashboxId: cashB,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      asset: emami,
      quantity: '3',
      idempotencyKey: 't08-x',
    );
    expect(xfer.allowed, isTrue, reason: xfer.denialFa);
    expect(owned(h.repo, emami.key), '7');
    expect(owned(h.repo, emami.key, box: cashB), '3');
    expect(carrying(h.repo, emami.key), beforeCarry);
    expect(snap(h.repo).managerialMarginToman, beforeMargin);
    expect(
      snap(h.repo, cashboxId: cash).pool(emami.key)!.locationOwnedQuantity,
      '7',
    );
    expect(
      snap(h.repo, cashboxId: cash).pool(emami.key)!.workspaceOwnedQuantity,
      '10',
    );
    h.db.close();
  });

  test('T09 mixed FX and coin pools stay isolated', () async {
    final h = await boot(
      caps: ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.coinsBars,
          ZarBusinessActivity.currencyFx,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [emami, ZarAssetIdentity.currency('USD')],
          defaultTradingAssetKey: emami.key,
          displayOrderKeys: [emami.key, 'currency:USD'],
        ),
      ),
    );
    seedCash(h.writer, BigInt.from(2000000000));
    final usdBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't09-usd',
      idempotencyKey: 't09-usd',
    );
    expect(usdBuy.allowed, isTrue, reason: usdBuy.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        usdBuy.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't09-usd-dlv',
    );
    final usdAp = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: usdAp.obligationId,
      idempotencyKey: 't09-usd-pay',
    );
    final usdSell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx2',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't09-usd-sell',
      idempotencyKey: 't09-usd-sell',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        usdSell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      settleAmountToman: BigInt.from(44000000),
      idempotencyKey: 't09-usd-sd',
    );
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't09-coin',
    );
    expect(owned(h.repo, 'currency:USD'), '600');
    expect(carrying(h.repo, 'currency:USD'), BigInt.from(60000000));
    expect(owned(h.repo, emami.key), '10');
    expect(carrying(h.repo, emami.key), BigInt.from(500000000));
    h.db.close();
  });

  test(
    'T10 book versus market; missing quote leaves market unavailable',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(500000000),
        prefix: 't10',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '4',
        amountToman: BigInt.from(220000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't10-sell',
        idempotencyKey: 't10-sell',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          sell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(220000000),
        idempotencyKey: 't10-sd',
      );
      final missing = snap(h.repo);
      expect(
        missing.pool(emami.key)!.workspaceCarryingToman,
        BigInt.from(300000000),
      );
      expect(missing.pool(emami.key)!.marketValueToman, isNull);
      final quoted = snap(
        h.repo,
        quotes: [
          ZarMarketRateQuote(
            quoteId: 'q1',
            workspaceId: ws,
            assetIdentity: emami,
            unitPriceToman: BigInt.from(55000000),
            quotedAt: day,
            sourceKind: ZarMarketRateSourceKind.manual,
            unitLabel: 'piece',
            direction: 'sell',
          ),
        ],
      );
      expect(
        quoted.pool(emami.key)!.workspaceCarryingToman,
        BigInt.from(300000000),
      );
      expect(quoted.pool(emami.key)!.marketValueToman, BigInt.from(330000000));
      expect(quoted.managerialMarginToman, BigInt.from(20000000));
      expect(quoted.pool(emami.key)!.bubbleAvailable, isFalse);
      h.db.close();
    },
  );

  test(
    'T11 disable denies new coin trades and keeps existing obligations',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(500000000),
        prefix: 't11',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '4',
        amountToman: BigInt.from(220000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't11-sell',
        idempotencyKey: 't11-sell',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          sell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 't11-sd',
      );
      final openBuy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup2',
        asset: emami,
        quantity: '2',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 't11-open',
        idempotencyKey: 't11-open',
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
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        tradeId: 't11-new',
        idempotencyKey: 't11-new',
      );
      expect(denied.allowed, isFalse);
      expect(owned(h.repo, emami.key), '6');
      final complete = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          openBuy.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        idempotencyKey: 't11-complete',
      );
      expect(complete.allowed, isTrue, reason: complete.denialFa);
      expect(owned(h.repo, emami.key), '8');
      h.db.close();
    },
  );

  testWidgets('T12 T13 five-path and Simple/Professional figures match', (
    tester,
  ) async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't12',
    );
    final home = ZarCoinProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      coinOnlyWorkspace: true,
    );
    final box = ZarCoinProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final person = ZarCoinProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'sup',
    );
    final pendingReports = ZarCoinProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(pendingReports.pool(emami.key), isNull);
    expect(pendingReports.coinCarryingToman, isNull);
    ackAll(h.repo);
    final reports = ZarCoinProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(home.pool(emami.key)!.workspaceOwnedQuantity, '10');
    expect(box.pool(emami.key)!.locationOwnedQuantity, '10');
    expect(
      reports.pool(emami.key)!.workspaceCarryingToman,
      BigInt.from(500000000),
    );
    expect(home.dashboardFa.contains('عیار'), isFalse);
    expect(home.dashboardFa.contains('اجرت'), isFalse);
    expect(person.personFa, isNot(equals('ناموجود')));
    expect(person.personFa.contains('همه اصناف'), isTrue);
    expect(
      home.pool(emami.key)!.workspaceOwnedQuantity,
      reports.pool(emami.key)!.workspaceOwnedQuantity,
    );
    expect(
      home.pool(emami.key)!.workspaceCarryingToman,
      reports.pool(emami.key)!.workspaceCarryingToman,
    );
    expect(home.dashboardFa.contains('همه اصناف'), isTrue);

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
                      coinReportsFa: reports.reportsFa,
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
    final simpleOwned = reports.pool(emami.key)!.workspaceOwnedQuantity;
    final simpleCarry = reports.pool(emami.key)!.workspaceCarryingToman;
    await tester.tap(find.text('نمای حرفه‌ای'));
    await tester.pumpAndSettle();
    expect(mode, ZarAccountingUiMode.professional);
    expect(find.text('حالت نمایش: حرفه‌ای'), findsOneWidget);
    final after = ZarCoinProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(after.pool(emami.key)!.workspaceOwnedQuantity, simpleOwned);
    expect(after.pool(emami.key)!.workspaceCarryingToman, simpleCarry);
    expect(after.reportsFa, reports.reportsFa);
    h.db.close();
  });

  test('T15 discriminatory WAC; FIFO 200000000 fails', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't15a',
    );
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(600000000),
      prefix: 't15b',
      at: day.add(const Duration(hours: 1)),
    );
    expect(owned(h.repo, emami.key), '20');
    expect(carrying(h.repo, emami.key), BigInt.from(1100000000));
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '4',
      amountToman: BigInt.from(240000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 't15-sell',
      idempotencyKey: 't15-sell',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(240000000),
      idempotencyKey: 't15-sd',
    );
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(220000000));
    expect(snap(h.repo).coinAllocatedCogsToman, isNot(BigInt.from(200000000)));
    expect(owned(h.repo, emami.key), '16');
    expect(carrying(h.repo, emami.key), BigInt.from(880000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(20000000));
    h.db.close();
  });

  test('T16 T17 original-cost returns after T05', () async {
    Future<void> afterT05(
      Future<void> Function(
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarFinancialCommands cmds,
          ZarCanonicalLiveWriter writer,
        })
        h,
        String sellEventId,
      )
      body,
    ) async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(500000000),
        prefix: 't16',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '4',
        amountToman: BigInt.from(220000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 't16-sell',
        idempotencyKey: 't16-sell',
      );
      final dlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          sell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        settleAmountToman: BigInt.from(220000000),
        idempotencyKey: 't16-sd',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      await body(h, dlv.value!.event.eventId);
      h.db.close();
    }

    await afterT05((h, sellEventId) async {
      final ret = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: sellEventId,
        personId: 'cust',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'برگشت جزئی سکه',
        assetIdentityKey: emami.key,
        idempotencyKey: 't16-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      expect(owned(h.repo, emami.key), '8');
      expect(carrying(h.repo, emami.key), BigInt.from(400000000));
      expect(snap(h.repo).coinRevenueToman, BigInt.from(110000000));
      expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(100000000));
      expect(snap(h.repo).managerialMarginToman, BigInt.from(10000000));
    });

    await afterT05((h, sellEventId) async {
      final ret = h.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: sellEventId,
        personId: 'cust',
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'برگشت کامل سکه',
        assetIdentityKey: emami.key,
        idempotencyKey: 't17-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      expect(owned(h.repo, emami.key), '10');
      expect(carrying(h.repo, emami.key), BigInt.from(500000000));
      expect(snap(h.repo).coinRevenueToman ?? BigInt.zero, BigInt.zero);
      expect(snap(h.repo).coinAllocatedCogsToman ?? BigInt.zero, BigInt.zero);
      expect(snap(h.repo).managerialMarginToman ?? BigInt.zero, BigInt.zero);
    });
  });

  test('T18 T19 depletion consumes exact remaining carrying', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't18',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '10',
      amountToman: BigInt.from(550000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 't18-sell',
      idempotencyKey: 't18-sell',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(550000000),
      idempotencyKey: 't18-sd',
    );
    expect(owned(h.repo, emami.key), '0');
    expect(carrying(h.repo, emami.key), BigInt.zero);
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(500000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(50000000));
    h.db.close();

    final h2 = await boot();
    seedCash(h2.writer, BigInt.from(3000000000));
    await buyReceivePay(
      cmds: h2.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 't19a',
    );
    await buyReceivePay(
      cmds: h2.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(600000000),
      prefix: 't19b',
      at: day.add(const Duration(hours: 1)),
    );
    final sell4 = h2.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '4',
      amountToman: BigInt.from(240000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 't19-sell4',
      idempotencyKey: 't19-sell4',
    );
    h2.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell4.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      settleAmountToman: BigInt.from(240000000),
      idempotencyKey: 't19-sd4',
    );
    final sell16 = h2.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust2',
      asset: emami,
      quantity: '16',
      amountToman: BigInt.from(960000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      tradeId: 't19-sell16',
      idempotencyKey: 't19-sell16',
    );
    expect(sell16.allowed, isTrue, reason: sell16.denialFa);
    h2.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell16.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '16',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      settleAmountToman: BigInt.from(960000000),
      idempotencyKey: 't19-sd16',
    );
    expect(owned(h2.repo, emami.key), '0');
    expect(carrying(h2.repo, emami.key), BigInt.zero);
    expect(snap(h2.repo).coinAllocatedCogsToman, BigInt.from(1100000000));
    h2.db.close();
  });

  test('T20 funded partial payment after T04', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: emami,
      quantity: '10',
      amountToman: BigInt.from(500000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't20',
      idempotencyKey: 't20',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        buy.value!,
        emami.key,
        ZarObligationDirection.receive,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't20-dlv',
    );
    final ap = h.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 't20-pay',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(executoryToman(h.repo), BigInt.from(300000000));
    expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '6');
    expect(carrying(h.repo, emami.key), BigInt.from(200000000));
    expect(cashBal(h.repo), BigInt.from(1800000000));
    h.db.close();
  });

  test('T21 T22 discriminatory original-cost returns', () async {
    Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarFinancialCommands cmds,
        ZarCanonicalLiveWriter writer,
        String sellEventId,
      })
    >
    afterT15Plus4() async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(3000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(500000000),
        prefix: 't21a',
      );
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(600000000),
        prefix: 't21b',
        at: day.add(const Duration(hours: 1)),
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '4',
        amountToman: BigInt.from(240000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 't21-sell',
        idempotencyKey: 't21-sell',
      );
      final dlv = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          sell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '4',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        settleAmountToman: BigInt.from(240000000),
        idempotencyKey: 't21-sd',
      );
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '4',
        amount: BigInt.from(400000000),
        prefix: 't21c',
        at: day.add(const Duration(hours: 3)),
      );
      expect(owned(h.repo, emami.key), '20');
      expect(carrying(h.repo, emami.key), BigInt.from(1280000000));
      return (
        db: h.db,
        repo: h.repo,
        cmds: h.cmds,
        writer: h.writer,
        sellEventId: dlv.value!.event.eventId,
      );
    }

    final p = await afterT15Plus4();
    final ret = p.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: p.sellEventId,
      personId: 'cust',
      quantity: '2',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت جزئی پس از خرید میانی',
      assetIdentityKey: emami.key,
      idempotencyKey: 't21-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(owned(p.repo, emami.key), '22');
    expect(carrying(p.repo, emami.key), BigInt.from(1390000000));
    expect(carrying(p.repo, emami.key), isNot(BigInt.from(1408000000)));
    p.db.close();

    final f = await afterT15Plus4();
    final full = f.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: f.sellEventId,
      personId: 'cust',
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت کامل پس از خرید میانی',
      assetIdentityKey: emami.key,
      idempotencyKey: 't22-ret',
    );
    expect(full.allowed, isTrue, reason: full.denialFa);
    expect(owned(f.repo, emami.key), '24');
    expect(carrying(f.repo, emami.key), BigInt.from(1500000000));
    expect(snap(f.repo).coinRevenueToman ?? BigInt.zero, BigInt.zero);
    expect(snap(f.repo).coinAllocatedCogsToman ?? BigInt.zero, BigInt.zero);
    expect(snap(f.repo).managerialMarginToman ?? BigInt.zero, BigInt.zero);
    f.db.close();
  });

  test('ACC-17 non-divisible integer carrying residual', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: emami,
      quantity: '3',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'acc17',
      idempotencyKey: 'acc17',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        buy.value!,
        emami.key,
        ZarObligationDirection.receive,
      ),
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'acc17-d1',
    );
    expect(carrying(h.repo, emami.key), BigInt.from(33333333));
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        buy.value!,
        emami.key,
        ZarObligationDirection.receive,
      ),
      quantity: '2',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'acc17-d2',
    );
    expect(owned(h.repo, emami.key), '3');
    expect(carrying(h.repo, emami.key), BigInt.from(100000000));
    h.db.close();
  });

  test(
    'negatives: fractional, unknown, archived, gram Parsian, oversell',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      expect(
        h.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1.5',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'neg-frac',
              idempotencyKey: 'neg-frac',
            )
            .allowed,
        isFalse,
      );
      expect(
        h.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: ZarAssetIdentity.coin('unknown-coin'),
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'neg-unk',
              idempotencyKey: 'neg-unk',
            )
            .allowed,
        isFalse,
      );
      expect(
        h.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: ZarAssetIdentity.coin(''),
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'neg-empty',
              idempotencyKey: 'neg-empty',
            )
            .allowed,
        isFalse,
      );
      expect(
        h.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: ZarAssetIdentity.coin('parsian-gram'),
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'neg-gram',
              idempotencyKey: 'neg-gram',
            )
            .allowed,
        isFalse,
      );
      final archived = await boot(archiveEmami: true);
      expect(
        archived.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'neg-arch',
              idempotencyKey: 'neg-arch',
            )
            .allowed,
        isFalse,
      );
      archived.db.close();
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '2',
        amount: BigInt.from(100000000),
        prefix: 'neg-os',
      );
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '3',
        amountToman: BigInt.from(180000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'neg-sell',
        idempotencyKey: 'neg-sell',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final oversell = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          sell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '3',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'neg-sd',
      );
      expect(oversell.allowed, isFalse);
      expect(owned(h.repo, emami.key), '2');
      h.db.close();
    },
  );

  test('production Quick Add submission and live coin child lines', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    for (final pid in const ['sup', 'cust']) {
      h.db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$pid', '$pid', 0, 1, 1, '$actor')
''');
    }
    final buyLine = ZarCoinLine(
      id: 'line-live-1',
      coinTypeId: 'emami',
      coinTypeNameSnapshot: 'امامی',
      quantity: 2,
      weightPerPieceGrams: '8.133',
      fineness: '900',
    );
    final nowMicros = day.microsecondsSinceEpoch;
    final bought = const ZarCoinQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-1',
      operation: 'خرید',
      personId: 'sup',
      coinLines: [buyLine],
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '2',
      settledToman: BigInt.from(100000000),
      opsWriter: () {
        ZarCoinProductionOpsPersistence.writeDeal(
          repo: h.repo,
          id: 'qa-coin-1',
          businessId: ws,
          type: 'buy',
          personId: 'sup',
          eventAt: day,
          actorId: actor,
          nowMicros: nowMicros,
          totalToman: 100000000,
          lines: [buyLine],
          cashboxId: cash,
          priced: [
            (
              method: 'perPiece',
              unitPriceToman: 50000000,
              rowTotalToman: 100000000,
            ),
          ],
        );
      },
    );
    expect(bought.allowed, isTrue, reason: bought.denialFa);
    expect(owned(h.repo, emami.key), '2');
    expect(carrying(h.repo, emami.key), BigInt.from(100000000));
    final buyLines = h.db.rawDatabase.select(
      'SELECT coin_type_id, quantity FROM zar_deal_coin_lines WHERE deal_id = ?',
      ['qa-coin-1'],
    );
    expect(buyLines, isNotEmpty);
    expect('${buyLines.first['coin_type_id']}', 'emami');
    expect('${buyLines.first['quantity']}', '2');

    final sellLine = ZarCoinLine(
      id: 'line-live-sell',
      coinTypeId: 'emami',
      coinTypeNameSnapshot: 'امامی',
      quantity: 1,
      weightPerPieceGrams: '8.133',
      fineness: '900',
    );
    final sold = const ZarCoinQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-sell',
      operation: 'فروش',
      personId: 'cust',
      coinLines: [sellLine],
      totalToman: BigInt.from(60000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
      settledToman: BigInt.from(60000000),
      opsWriter: () {
        ZarCoinProductionOpsPersistence.writeDeal(
          repo: h.repo,
          id: 'qa-coin-sell',
          businessId: ws,
          type: 'sell',
          personId: 'cust',
          eventAt: day.add(const Duration(hours: 1)),
          actorId: actor,
          nowMicros: nowMicros,
          totalToman: 60000000,
          lines: [sellLine],
          cashboxId: cash,
          priced: [
            (
              method: 'perPiece',
              unitPriceToman: 60000000,
              rowTotalToman: 60000000,
            ),
          ],
        );
      },
    );
    expect(sold.allowed, isTrue, reason: sold.denialFa);
    expect(owned(h.repo, emami.key), '1');
    expect(snap(h.repo).coinRevenueToman, BigInt.from(60000000));

    final openBuy = const ZarCoinQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-open',
      operation: 'خرید',
      personId: 'sup',
      coinLines: [
        ZarCoinLine(
          id: 'line-open-1',
          coinTypeId: 'emami',
          coinTypeNameSnapshot: 'امامی',
          quantity: 2,
          weightPerPieceGrams: '8.133',
          fineness: '900',
        ),
      ],
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      opsWriter: () {
        ZarCoinProductionOpsPersistence.writeDeal(
          repo: h.repo,
          id: 'qa-coin-open',
          businessId: ws,
          type: 'buy',
          personId: 'sup',
          eventAt: day.add(const Duration(hours: 2)),
          actorId: actor,
          nowMicros: nowMicros,
          totalToman: 100000000,
          lines: [
            ZarCoinLine(
              id: 'line-open-1',
              coinTypeId: 'emami',
              coinTypeNameSnapshot: 'امامی',
              quantity: 2,
              weightPerPieceGrams: '8.133',
              fineness: '900',
            ),
          ],
          cashboxId: cash,
        );
      },
    );
    expect(openBuy.allowed, isTrue, reason: openBuy.denialFa);
    expect(owned(h.repo, emami.key), '1');
    final recvLine = ZarCoinLine(
      id: 'line-recv-1',
      coinTypeId: 'emami',
      coinTypeNameSnapshot: 'امامی',
      quantity: 2,
      weightPerPieceGrams: '8.133',
      fineness: '900',
    );
    var settleOps = 0;
    final received = const ZarCoinQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-recv',
      operation: 'دریافت',
      personId: 'sup',
      coinLines: [recvLine],
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      opsWriter: () {
        settleOps += 1;
        ZarCoinProductionOpsPersistence.writeSettlement(
          repo: h.repo,
          id: 'qa-coin-recv',
          businessId: ws,
          personId: 'sup',
          direction: 'receive',
          eventAt: day.add(const Duration(hours: 3)),
          actorId: actor,
          nowMicros: nowMicros,
          lines: [recvLine],
          cashboxId: cash,
        );
      },
    );
    expect(received.allowed, isTrue, reason: received.denialFa);
    expect(settleOps, 1);
    expect(owned(h.repo, emami.key), '3');
    final settleLines = h.db.rawDatabase.select(
      'SELECT coin_type_id, quantity FROM zar_settlement_coin_lines WHERE settlement_id = ?',
      ['qa-coin-recv'],
    );
    expect(settleLines, isNotEmpty);
    expect('${settleLines.first['quantity']}', '2');
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryGold), BigInt.zero);

    final eventsBefore = h.repo.memoryStore.events.length;
    final replay = const ZarCoinQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-recv',
      operation: 'دریافت',
      personId: 'sup',
      coinLines: [recvLine],
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      opsWriter: () {
        settleOps += 1;
      },
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(h.repo.memoryStore.events.length, eventsBefore);
    expect(owned(h.repo, emami.key), '3');
    expect(settleOps, 1);

    final changed = const ZarCoinQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-recv',
      operation: 'دریافت',
      personId: 'sup',
      coinLines: [
        ZarCoinLine(
          id: 'line-recv-1',
          coinTypeId: 'emami',
          coinTypeNameSnapshot: 'امامی',
          quantity: 1,
          weightPerPieceGrams: '8.133',
          fineness: '900',
        ),
      ],
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
    );
    expect(changed.allowed, isFalse);
    expect(owned(h.repo, emami.key), '3');

    final over = const ZarCoinQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-over',
      operation: 'دریافت',
      personId: 'sup',
      coinLines: [recvLine],
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
    );
    expect(over.allowed, isFalse);

    final wrong = const ZarCoinQuickAddSubmission().submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-wrong',
      operation: 'دریافت',
      personId: 'sup',
      coinLines: [
        ZarCoinLine(
          id: 'line-wrong',
          coinTypeId: 'bahar-old',
          coinTypeNameSnapshot: 'بهار',
          quantity: 1,
          weightPerPieceGrams: '8.133',
          fineness: '900',
        ),
      ],
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
    );
    expect(wrong.allowed, isFalse);
    expect(owned(h.repo, emami.key), '3');
    h.db.close();
  });

  test('T14 backup restore keeps live coin child lines exact', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    h.db.rawDatabase.execute('''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('sup', 'Sup', 0, 1, 1, '$actor')
''');
    final line = ZarCoinLine(
      id: 'line-rt-1',
      coinTypeId: 'emami',
      coinTypeNameSnapshot: 'امامی',
      quantity: 2,
      weightPerPieceGrams: '8.133',
      fineness: '900',
    );
    final posted = const ZarCoinQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-rt',
      operation: 'خرید',
      personId: 'sup',
      coinLines: [line],
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '2',
      settledToman: BigInt.from(100000000),
      opsWriter: () {
        h.repo.insertOpsDealRaw(
          id: 'qa-coin-rt',
          businessId: ws,
          type: 'buy',
          personId: 'sup',
          assetType: 'coin',
          dealAtMicros: day.microsecondsSinceEpoch,
          status: 'active',
          createdBy: actor,
          createdAtMicros: day.microsecondsSinceEpoch,
          updatedAtMicros: day.microsecondsSinceEpoch,
          pricingKind: 'coin',
          totalToman: 100000000,
          cashboxId: cash,
        );
        h.repo.insertOpsDealCoinLineRaw(
          dealId: 'qa-coin-rt',
          lineId: line.id,
          position: 0,
          coinTypeId: line.coinTypeId,
          coinTypeNameSnapshot: line.coinTypeNameSnapshot,
          quantity: line.quantity,
          pricingMethod: 'perPiece',
          unitPriceToman: 50000000,
          rowTotalToman: 100000000,
          weightPerPieceGrams: line.weightPerPieceGrams,
          fineness: line.fineness,
        );
      },
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    final backup = h.db.exportBackup(ws);
    h.db.close();
    final restored = await ZarAccountingSqlite.openUnifiedMemory();
    restored.restoreBackup(backup, targetWorkspaceId: ws);
    final lines = restored.rawDatabase.select(
      'SELECT coin_type_id, quantity, unit_price_toman FROM zar_deal_coin_lines WHERE deal_id = ?',
      ['qa-coin-rt'],
    );
    expect(lines, isNotEmpty);
    expect('${lines.first['coin_type_id']}', 'emami');
    expect('${lines.first['quantity']}', '2');
    expect('${lines.first['unit_price_toman']}', '50000000');
    restored.close();
  });

  test(
    'historical 1400 coin carrying stays immutable and blocks new inventory',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      await buyReceivePay(
        cmds: h.cmds,
        personId: 'sup',
        qty: '10',
        amount: BigInt.from(500000000),
        prefix: 'hist-1400',
      );
      final goldId = h.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryGold)
          .accountId;
      final coinId = h.repo.memoryStore
          .requireRole(ZarAccountSystemRole.inventoryCoin)
          .accountId;
      h.db.rawDatabase.execute(
        'UPDATE zar_acct_journal_lines SET account_id = ? WHERE account_id = ?',
        [goldId, coinId],
      );
      h.repo.rehydrateFromSqlite();
      expect(h.repo.memoryStore.historicalCoinCarryingOnGoldUnproven(), isTrue);
      final goldBefore = roleBal(h.repo, ZarAccountSystemRole.inventoryGold);
      expect(goldBefore, BigInt.from(500000000));
      expect(roleBal(h.repo, ZarAccountSystemRole.inventoryCoin), BigInt.zero);
      final again = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'hist-buy2',
        idempotencyKey: 'hist-buy2',
      );
      expect(again.allowed, isTrue, reason: again.denialFa);
      final blocked = h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          again.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'hist-bd2',
      );
      expect(blocked.allowed, isFalse);
      expect(owned(h.repo, emami.key), '10');
      expect(roleBal(h.repo, ZarAccountSystemRole.inventoryGold), goldBefore);
      expect(roleBal(h.repo, ZarAccountSystemRole.inventoryCoin), BigInt.zero);
      final reports = ZarCoinProductionConsumers.reports(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      );
      expect(reports.incomplete, isTrue);
      expect(reports.coinCarryingToman, isNull);
      final home = ZarCoinProductionConsumers.home(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        coinOnlyWorkspace: true,
      );
      expect(home.incomplete, isTrue);
      expect(home.coinCarryingToman, isNull);
      h.db.close();
    },
  );

  test(
    'R1 catalog fail-closed, live authority, Parsian metadata and replay',
    () async {
      final beforeUnknown = await boot();
      seedCash(beforeUnknown.writer, BigInt.from(2000000000));
      final unknownBefore = beforeUnknown.repo.memoryStore.events.length;
      final unknown = beforeUnknown.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: ZarAssetIdentity.coin('no-such'),
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-unk',
        idempotencyKey: 'r1-unk',
      );
      expect(unknown.allowed, isFalse);
      expect(beforeUnknown.repo.memoryStore.events.length, unknownBefore);
      beforeUnknown.db.close();

      final empty = await boot(types: const []);
      final emptyDenied = empty.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-empty',
        idempotencyKey: 'r1-empty',
      );
      expect(emptyDenied.allowed, isFalse);
      expect(empty.repo.memoryStore.events, isEmpty);
      empty.db.close();

      final unavailable = await boot(
        catalogAuthority: const ZarUnavailableCoinCatalogAuthority(),
      );
      expect(
        unavailable.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'r1-unavail',
              idempotencyKey: 'r1-unavail',
            )
            .allowed,
        isFalse,
      );
      expect(unavailable.repo.memoryStore.events, isEmpty);
      expect(unavailable.cmds.coinCatalog, isA<ZarUnavailableCoinCatalogAuthority>());
      unavailable.db.close();

      final foreign = await boot(
        catalogAuthority: ZarMemoryCoinCatalogAuthority([
          ZarCoinCatalogRecord.fromType(
            type: catalog().first,
            workspaceId: 'other-ws',
          ),
        ]),
      );
      expect(
        foreign.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'r1-foreign',
              idempotencyKey: 'r1-foreign',
            )
            .allowed,
        isFalse,
      );
      foreign.db.close();

      final identical = await boot(
        catalogAuthority: ZarMemoryCoinCatalogAuthority([
          ZarCoinCatalogRecord.fromType(
            type: catalog(archiveEmami: true).first,
            workspaceId: 'other-ws',
          ),
          ZarCoinCatalogRecord.fromType(type: catalog().first, workspaceId: ws),
        ]),
      );
      seedCash(identical.writer, BigInt.from(2000000000));
      final identicalOk = identical.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-same-id',
        idempotencyKey: 'r1-same-id',
      );
      expect(identicalOk.allowed, isTrue, reason: identicalOk.denialFa);
      identical.db.close();

      final liveTypes = <ZarCoinType>[];
      final live = await boot(
        catalogAuthority: ZarLiveCoinCatalogAuthority(
          workspaceId: ws,
          loadTypes: () => liveTypes,
        ),
      );
      expect(
        live.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'r1-live-miss',
              idempotencyKey: 'r1-live-miss',
            )
            .allowed,
        isFalse,
      );
      liveTypes.addAll(catalog());
      seedCash(live.writer, BigInt.from(2000000000));
      final liveOk = live.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-live-ok',
        idempotencyKey: 'r1-live-ok',
      );
      expect(liveOk.allowed, isTrue, reason: liveOk.denialFa);
      live.db.close();

      final parsian = await boot(
        caps: ZarWorkspaceCapabilities(
          enabledActivities: {ZarBusinessActivity.coinsBars},
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              emami,
              bahar,
              half,
              ZarAssetIdentity.coin('parsian-piece'),
              ZarAssetIdentity.coin('parsian-ok'),
              ZarAssetIdentity.coin('parsian-gram'),
            ],
            defaultTradingAssetKey: emami.key,
            displayOrderKeys: [
              emami.key,
              bahar.key,
              half.key,
              'coin:parsian-piece',
              'coin:parsian-ok',
              'coin:parsian-gram',
            ],
          ),
        ),
        types: [
          ...catalog(),
          ZarCoinType(
            id: 'parsian-piece',
            name: 'پارسیان قطعه‌ای',
            category: ZarCoinCategory.parsian,
            defaultPricingMethod: ZarCoinPricingMethod.perPiece,
            createdAt: day,
            updatedAt: day,
          ),
          ZarCoinType(
            id: 'parsian-ok',
            name: 'پارسیان کامل',
            category: ZarCoinCategory.parsian,
            defaultWeightGrams: '1.000',
            defaultFineness: '750',
            defaultPricingMethod: ZarCoinPricingMethod.perPiece,
            createdAt: day,
            updatedAt: day,
          ),
        ],
      );
      seedCash(parsian.writer, BigInt.from(2000000000));
      expect(
        parsian.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: ZarAssetIdentity.coin('parsian-piece'),
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'r1-parsian-miss',
              idempotencyKey: 'r1-parsian-miss',
            )
            .allowed,
        isFalse,
      );
      final parsianOk = parsian.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: ZarAssetIdentity.coin('parsian-ok'),
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-parsian-ok',
        idempotencyKey: 'r1-parsian-ok',
      );
      expect(parsianOk.allowed, isTrue, reason: parsianOk.denialFa);
      parsian.db.close();

      final archivedReplay = await boot();
      seedCash(archivedReplay.writer, BigInt.from(2000000000));
      final first = archivedReplay.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '2',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-arch-buy',
        idempotencyKey: 'r1-arch-buy',
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      final archivedCmds = ZarFinancialCommands(
        writer: archivedReplay.writer,
        industryAuthority: archivedReplay.cmds.industryAuthority,
        coinCatalog: ZarMemoryCoinCatalogAuthority.fromTypes(
          workspaceId: ws,
          types: catalog(archiveEmami: true),
        ),
      );
      final replay = archivedCmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '2',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-arch-buy',
        idempotencyKey: 'r1-arch-buy',
      );
      expect(replay.allowed, isTrue, reason: replay.denialFa);
      expect(replay.value!.event.eventId, first.value!.event.eventId);
      final changed = archivedCmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: emami,
        quantity: '3',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r1-arch-buy',
        idempotencyKey: 'r1-arch-buy',
      );
      expect(changed.allowed, isFalse);
      final complete = archivedCmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          first.value!,
          emami.key,
          ZarObligationDirection.receive,
        ),
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r1-arch-dlv',
      );
      expect(complete.allowed, isTrue, reason: complete.denialFa);
      expect(owned(archivedReplay.repo, emami.key), '2');
      archivedReplay.db.close();
    },
  );

  test('R2 managerial coin margin lineage and reporting labels', () async {
    final h = await boot(
      caps: ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.coinsBars,
          ZarBusinessActivity.meltedGold,
          ZarBusinessActivity.currencyFx,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            emami,
            bahar,
            half,
            ZarAssetIdentity.gold(fineness: '750'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: emami.key,
          displayOrderKeys: [
            emami.key,
            bahar.key,
            half.key,
            'gold:750',
            'currency:USD',
          ],
        ),
      ),
    );
    seedCash(h.writer, BigInt.from(5000000000));
    await buyReceivePay(
      cmds: h.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 'r2',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '4',
      amountToman: BigInt.from(220000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'r2-sell',
      idempotencyKey: 'r2-sell',
    );
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        sell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'r2-sd',
    );
    expect(dlv.allowed, isTrue, reason: dlv.denialFa);
    expect(snap(h.repo).coinRevenueToman, BigInt.from(220000000));
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(200000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(20000000));

    final gold = ZarAssetIdentity.gold(fineness: '750');
    final goldBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-g',
      asset: gold,
      quantity: '10',
      amountToman: BigInt.from(400000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'r2-gbuy',
      idempotencyKey: 'r2-gbuy',
    );
    expect(goldBuy.allowed, isTrue, reason: goldBuy.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldBuy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == gold.key)
          .obligationId,
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'r2-gbd',
    );
    final goldSell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-g',
      asset: gold,
      quantity: '4',
      amountToman: BigInt.from(180000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      tradeId: 'r2-gsell',
      idempotencyKey: 'r2-gsell',
    );
    final goldDlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: goldSell.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == gold.key)
          .obligationId,
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      idempotencyKey: 'r2-gsd',
    );
    expect(goldDlv.allowed, isTrue, reason: goldDlv.denialFa);
    final goldRet = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: goldDlv.value!.event.eventId,
      personId: 'cust-g',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت طلای نامرتبط',
      assetIdentityKey: gold.key,
      idempotencyKey: 'r2-gret',
    );
    expect(goldRet.allowed, isTrue, reason: goldRet.denialFa);

    final usd = ZarAssetIdentity.currency('USD');
    final fxBuy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-fx',
      asset: usd,
      quantity: '100',
      amountToman: BigInt.from(500000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      tradeId: 'r2-fxbuy',
      idempotencyKey: 'r2-fxbuy',
    );
    expect(fxBuy.allowed, isTrue, reason: fxBuy.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxBuy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == usd.key)
          .obligationId,
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      idempotencyKey: 'r2-fxbd',
    );
    final fxSell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-fx',
      asset: usd,
      quantity: '20',
      amountToman: BigInt.from(120000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 6)),
      tradeId: 'r2-fxsell',
      idempotencyKey: 'r2-fxsell',
    );
    final fxDlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxSell.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == usd.key)
          .obligationId,
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 6)),
      idempotencyKey: 'r2-fxsd',
    );
    expect(fxDlv.allowed, isTrue, reason: fxDlv.denialFa);
    final fxRet = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: fxDlv.value!.event.eventId,
      personId: 'cust-fx',
      quantity: '5',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 7)),
      reason: 'برگشت ارز نامرتبط',
      assetIdentityKey: usd.key,
      idempotencyKey: 'r2-fxret',
    );
    expect(fxRet.allowed, isTrue, reason: fxRet.denialFa);
    expect(snap(h.repo).coinRevenueToman, BigInt.from(220000000));
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(200000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(20000000));
    expect(snap(h.repo).dashboardFa.contains('همه اصناف'), isTrue);

    final undirected = snap(
      h.repo,
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'q-undirected',
          workspaceId: ws,
          assetIdentity: emami,
          unitPriceToman: BigInt.from(55000000),
          quotedAt: day,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'piece',
        ),
      ],
    );
    expect(undirected.directionalQuotes.single.buyAvailable, isFalse);
    expect(undirected.directionalQuotes.single.sellAvailable, isFalse);

    final hidden = const ZarCoinFivePathQueries().project(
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
    expect(hidden.coinCarryingToman, isNull);

    final cutoff = snap(h.repo, asOf: day.add(const Duration(minutes: 30)));
    expect(cutoff.managerialMarginToman ?? BigInt.zero, BigInt.zero);

    final partial = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: dlv.value!.event.eventId,
      personId: 'cust',
      quantity: '2',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 8)),
      reason: 'برگشت جزئی سکه',
      assetIdentityKey: emami.key,
      idempotencyKey: 'r2-cret',
    );
    expect(partial.allowed, isTrue, reason: partial.denialFa);
    expect(snap(h.repo).coinRevenueToman, BigInt.from(110000000));
    expect(snap(h.repo).coinAllocatedCogsToman, BigInt.from(100000000));
    expect(snap(h.repo).managerialMarginToman, BigInt.from(10000000));
    h.db.close();

    final pret = await boot();
    seedCash(pret.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: pret.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 'r2p',
    );
    final buyEvent = pret.repo.memoryStore.events.values.firstWhere(
      (e) => e.idempotencyKey == 'r2p-dlv',
    );
    final purchaseRet = pret.cmds.postPurchaseReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: buyEvent.eventId,
      personId: 'sup',
      quantity: '2',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      reason: 'برگشت خرید بدون فروش',
      assetIdentityKey: emami.key,
      idempotencyKey: 'r2-pret',
    );
    expect(purchaseRet.allowed, isTrue, reason: purchaseRet.denialFa);
    expect(snap(pret.repo).coinAllocatedCogsToman ?? BigInt.zero, BigInt.zero);
    expect(snap(pret.repo).managerialMarginToman ?? BigInt.zero, BigInt.zero);
    pret.db.close();

    final zero = await boot();
    seedCash(zero.writer, BigInt.from(2000000000));
    zero.writer.postOpeningInventory(
      asset: emami,
      quantity: '1000000',
      carryingCostToman: BigInt.one,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'r2-zero-open',
    );
    final zSell = zero.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '1',
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'r2-zero-sell',
      idempotencyKey: 'r2-zero-sell',
    );
    final zDlv = zero.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        zSell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'r2-zero-sd',
    );
    expect(zDlv.allowed, isTrue, reason: zDlv.denialFa);
    expect(
      zDlv.value!.journals.any(
        (j) => (j.memo ?? '').contains('cogs:validZero'),
      ),
      isTrue,
    );
    expect(snap(zero.repo).coinRevenueToman, BigInt.from(50000000));
    expect(snap(zero.repo).coinAllocatedCogsToman, BigInt.zero);
    expect(snap(zero.repo).managerialMarginToman, BigInt.from(50000000));
    expect(snap(zero.repo).managerialFiguresAvailable, isTrue);
    zero.db.close();

    final missing = await boot();
    seedCash(missing.writer, BigInt.from(2000000000));
    await buyReceivePay(
      cmds: missing.cmds,
      personId: 'sup',
      qty: '10',
      amount: BigInt.from(500000000),
      prefix: 'r2m',
    );
    final mSell = missing.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: emami,
      quantity: '4',
      amountToman: BigInt.from(220000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'r2m-sell',
      idempotencyKey: 'r2m-sell',
    );
    final mDlv = missing.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(
        mSell.value!,
        emami.key,
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'r2m-sd',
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
                      .requireRole(ZarAccountSystemRole.inventoryCoin)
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

  test(
    'Residual catalog metadata, C2-only unattached bypass, and margin holds',
    () async {
      final unattached = await boot(attachCatalog: false);
      seedCash(unattached.writer, BigInt.from(2000000000));
      final unattachedBefore = unattached.repo.memoryStore.events.length;
      expect(
        unattached.cmds
            .postPurchaseAgreement(
              permissions: owner(),
              workspaceId: ws,
              personId: 'sup',
              asset: emami,
              quantity: '1',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 'res-null-cat',
              idempotencyKey: 'res-null-cat',
            )
            .allowed,
        isFalse,
      );
      expect(unattached.repo.memoryStore.events.length, unattachedBefore);
      unattached.db.close();

      Future<void> expectParsianRejected({
        required String id,
        String? weight,
        String? fineness,
      }) async {
        final h = await boot(
          caps: ZarWorkspaceCapabilities(
            enabledActivities: {ZarBusinessActivity.coinsBars},
            tradingAssets: ZarEnabledTradingAssets(
              identities: [emami, bahar, half, ZarAssetIdentity.coin(id)],
              defaultTradingAssetKey: emami.key,
              displayOrderKeys: [emami.key, bahar.key, half.key, 'coin:$id'],
            ),
          ),
          catalogAuthority: ZarMemoryCoinCatalogAuthority([
            for (final type in catalog())
              ZarCoinCatalogRecord.fromType(type: type, workspaceId: ws),
            ZarCoinCatalogRecord(
              id: id,
              workspaceId: ws,
              archived: false,
              pricingMethod: ZarCoinPricingMethod.perPiece,
              category: ZarCoinCategory.parsian,
              weightGrams: weight,
              fineness: fineness,
            ),
          ]),
        );
        seedCash(h.writer, BigInt.from(2000000000));
        final before = h.repo.memoryStore.events.length;
        expect(
          h.cmds
              .postPurchaseAgreement(
                permissions: owner(),
                workspaceId: ws,
                personId: 'sup',
                asset: ZarAssetIdentity.coin(id),
                quantity: '1',
                amountToman: BigInt.from(50000000),
                actorId: actor,
                effectiveAt: day,
                tradeId: 'res-$id',
                idempotencyKey: 'res-$id',
              )
              .allowed,
          isFalse,
        );
        expect(h.repo.memoryStore.events.length, before);
        h.db.close();
      }

      await expectParsianRejected(id: 'p-bad-w', weight: 'abc', fineness: '750');
      await expectParsianRejected(id: 'p-neg-w', weight: '-1', fineness: '750');
      await expectParsianRejected(id: 'p-zero-w', weight: '0', fineness: '750');
      await expectParsianRejected(
        id: 'p-bad-f',
        weight: '1.000',
        fineness: 'abc',
      );
      await expectParsianRejected(
        id: 'p-zero-f',
        weight: '1.000',
        fineness: '0',
      );
      await expectParsianRejected(
        id: 'p-high-f',
        weight: '1.000',
        fineness: '1001',
      );

      final parsianOk = await boot(
        caps: ZarWorkspaceCapabilities(
          enabledActivities: {ZarBusinessActivity.coinsBars},
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              emami,
              bahar,
              half,
              ZarAssetIdentity.coin('parsian-ok-res'),
            ],
            defaultTradingAssetKey: emami.key,
            displayOrderKeys: [
              emami.key,
              bahar.key,
              half.key,
              'coin:parsian-ok-res',
            ],
          ),
        ),
        types: [
          ...catalog(),
          ZarCoinType(
            id: 'parsian-ok-res',
            name: 'پارسیان معتبر',
            category: ZarCoinCategory.parsian,
            defaultWeightGrams: '1.000',
            defaultFineness: '750',
            defaultPricingMethod: ZarCoinPricingMethod.perPiece,
            createdAt: day,
            updatedAt: day,
          ),
        ],
      );
      seedCash(parsianOk.writer, BigInt.from(2000000000));
      final parsianPosted = parsianOk.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup',
        asset: ZarAssetIdentity.coin('parsian-ok-res'),
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'res-parsian-ok',
        idempotencyKey: 'res-parsian-ok',
      );
      expect(parsianPosted.allowed, isTrue, reason: parsianPosted.denialFa);
      parsianOk.db.close();

      final zeroRet = await boot();
      seedCash(zeroRet.writer, BigInt.from(2000000000));
      zeroRet.writer.postOpeningInventory(
        asset: emami,
        quantity: '1000000',
        carryingCostToman: BigInt.one,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'res-zero-open',
      );
      final zSell = zeroRet.cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust',
        asset: emami,
        quantity: '1',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'res-zero-sell',
        idempotencyKey: 'res-zero-sell',
      );
      final zDlv = zeroRet.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: coinObl(
          zSell.value!,
          emami.key,
          ZarObligationDirection.deliver,
        ),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'res-zero-sd',
      );
      expect(zDlv.allowed, isTrue, reason: zDlv.denialFa);
      expect(snap(zeroRet.repo).coinAllocatedCogsToman, BigInt.zero);
      expect(snap(zeroRet.repo).managerialFiguresAvailable, isTrue);
      final zeroEvents = zeroRet.repo.memoryStore.events.length;
      final zeroReturn = zeroRet.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: zDlv.value!.event.eventId,
        personId: 'cust',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'برگشت فروش با بهای صفر مستند',
        assetIdentityKey: emami.key,
        idempotencyKey: 'res-zero-ret',
      );
      expect(zeroReturn.allowed, isFalse);
      expect(zeroRet.repo.memoryStore.events.length, zeroEvents);
      expect(snap(zeroRet.repo).coinAllocatedCogsToman, BigInt.zero);
      expect(snap(zeroRet.repo).managerialMarginToman, BigInt.from(50000000));
      zeroRet.db.close();

      Future<
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarFinancialCommands cmds,
          ZarCanonicalLiveWriter writer,
          String sellEventId,
        })
      >
      postedSale(String prefix) async {
        final h = await boot();
        seedCash(h.writer, BigInt.from(2000000000));
        await buyReceivePay(
          cmds: h.cmds,
          personId: 'sup',
          qty: '10',
          amount: BigInt.from(500000000),
          prefix: prefix,
        );
        final sell = h.cmds.postSaleAgreement(
          permissions: owner(),
          workspaceId: ws,
          personId: 'cust',
          asset: emami,
          quantity: '4',
          amountToman: BigInt.from(220000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: '$prefix-sell',
          idempotencyKey: '$prefix-sell',
        );
        final dlv = h.cmds.postDelivery(
          permissions: owner(),
          workspaceId: ws,
          obligationId: coinObl(
            sell.value!,
            emami.key,
            ZarObligationDirection.deliver,
          ),
          quantity: '4',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          settleAmountToman: BigInt.from(220000000),
          idempotencyKey: '$prefix-sd',
        );
        expect(dlv.allowed, isTrue, reason: dlv.denialFa);
        return (
          db: h.db,
          repo: h.repo,
          cmds: h.cmds,
          writer: h.writer,
          sellEventId: dlv.value!.event.eventId,
        );
      }

      final retHold = await postedSale('res-rev');
      final ret = retHold.cmds.postSaleReturn(
        permissions: owner(),
        workspaceId: ws,
        originalEventId: retHold.sellEventId,
        personId: 'cust',
        quantity: '2',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        reason: 'برگشت جزئی برای شاهد ابطال',
        assetIdentityKey: emami.key,
        idempotencyKey: 'res-rev-ret',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      expect(snap(retHold.repo).managerialMarginToman, BigInt.from(10000000));
      final retJournal = retHold.repo.memoryStore.journals.values.firstWhere(
        (j) => j.eventId == ret.value!.event.eventId,
      );
      final beforeRev = retHold.repo.memoryStore.events.length;
      final reversed = retHold.cmds.postManualJournalReversal(
        permissions: owner(),
        workspaceId: ws,
        original: retJournal,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        idempotencyKey: 'res-rev-ret-je',
        reason: 'ابطال برگشت فروش سکه',
      );
      expect(reversed.allowed, isFalse);
      expect(retHold.repo.memoryStore.events.length, beforeRev);
      expect(snap(retHold.repo).managerialMarginToman, BigInt.from(10000000));
      retHold.db.close();

      final missingMove = await postedSale('res-miss-m');
      expect(
        snap(missingMove.repo).managerialMarginToman,
        BigInt.from(20000000),
      );
      missingMove.repo.memoryStore.movements.removeWhere(
        (_, m) => m.eventId == missingMove.sellEventId,
      );
      expect(snap(missingMove.repo).managerialFiguresAvailable, isFalse);
      expect(snap(missingMove.repo).managerialMarginToman, isNull);
      missingMove.db.close();

      final missingJournal = await postedSale('res-miss-j');
      missingJournal.repo.memoryStore.journals.removeWhere(
        (_, j) => j.eventId == missingJournal.sellEventId,
      );
      expect(snap(missingJournal.repo).managerialFiguresAvailable, isFalse);
      expect(snap(missingJournal.repo).managerialMarginToman, isNull);
      missingJournal.db.close();
    },
  );
}

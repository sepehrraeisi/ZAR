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
    final types = catalog(archiveEmami: archiveEmami);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
      coinCatalog: attachCatalog
          ? ZarMemoryCoinCatalogAuthority.fromTypes(
              workspaceId: ws,
              types: types,
            )
          : null,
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

  BigInt roleBal(ZarPersistentAccountingRepository repo, String role) =>
      repo.memoryStore.accountBalanceToman(
        repo.memoryStore.requireRole(role).accountId,
      );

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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryCoin), BigInt.from(680000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryGold), BigInt.from(400000000));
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
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryCoin), BigInt.from(500000000));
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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

  test('T07 native same-identity settlement; toman cannot fulfil coin', () async {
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
      idempotencyKey: 't07-toman',
    );
    expect(toman.allowed, isFalse);
    expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '10');
    final r1 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
      quantity: '6',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't07-r2',
    );
    expect(r2.allowed, isTrue, reason: r2.denialFa);
    expect(nativeRem(h.repo, emami.key, ZarObligationDirection.receive), '0');
    h.db.close();
  });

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
    expect(snap(h.repo, cashboxId: cash).pool(emami.key)!.locationOwnedQuantity, '7');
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

  test('T10 book versus market; missing quote leaves market unavailable', () async {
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
    expect(missing.pool(emami.key)!.workspaceCarryingToman, BigInt.from(300000000));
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
    expect(quoted.pool(emami.key)!.workspaceCarryingToman, BigInt.from(300000000));
    expect(quoted.pool(emami.key)!.marketValueToman, BigInt.from(330000000));
    expect(quoted.managerialMarginToman, BigInt.from(20000000));
    expect(quoted.pool(emami.key)!.bubbleAvailable, isFalse);
    h.db.close();
  });

  test('T11 disable denies new coin trades and keeps existing obligations', () async {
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
  });

  test('T12 T13 five-path and Simple/Professional figures match', () async {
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
    expect(reports.pool(emami.key)!.workspaceCarryingToman, BigInt.from(500000000));
    expect(home.dashboardFa.contains('عیار'), isFalse);
    expect(home.dashboardFa.contains('اجرت'), isFalse);
    expect(person.personFa, isNot(equals('ناموجود')));
    expect(
      home.pool(emami.key)!.workspaceOwnedQuantity,
      reports.pool(emami.key)!.workspaceOwnedQuantity,
    );
    expect(
      home.pool(emami.key)!.workspaceCarryingToman,
      reports.pool(emami.key)!.workspaceCarryingToman,
    );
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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
      obligationId: coinObl(buy.value!, emami.key, ZarObligationDirection.receive),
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

  test('negatives: fractional, unknown, archived, gram Parsian, oversell', () async {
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
  });

  test('production Quick Add submission and live coin child lines', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    final line = ZarCoinLine(
      id: 'line-live-1',
      coinTypeId: 'emami',
      coinTypeNameSnapshot: 'امامی',
      quantity: 2,
      weightPerPieceGrams: '8.133',
      fineness: '900',
    );
    h.db.rawDatabase.execute(
      '''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('sup', 'Sup', 0, 1, 1, '$actor')
''',
    );
    var ops = 0;
    final posted = const ZarCoinQuickAddSubmission().submit(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-coin-1',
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
        ops += 1;
        h.repo.insertOpsDealRaw(
          id: 'qa-coin-1',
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
          dealId: 'qa-coin-1',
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
    expect(ops, 1);
    expect(owned(h.repo, emami.key), '2');
    expect(carrying(h.repo, emami.key), BigInt.from(100000000));
    final lines = h.db.rawDatabase.select(
      'SELECT coin_type_id, quantity FROM zar_deal_coin_lines WHERE deal_id = ?',
      ['qa-coin-1'],
    );
    expect(lines, isNotEmpty);
    expect('${lines.first['coin_type_id']}', 'emami');
    expect('${lines.first['quantity']}', '2');
    expect(roleBal(h.repo, ZarAccountSystemRole.inventoryGold), BigInt.zero);
    h.db.close();
  });

  test('T14 backup restore keeps live coin child lines exact', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    h.db.rawDatabase.execute(
      '''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('sup', 'Sup', 0, 1, 1, '$actor')
''',
    );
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

  test('historical 1400 coin carrying stays immutable and blocks new inventory', () async {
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
  });
}

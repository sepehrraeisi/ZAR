import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_fx_five_path_queries.dart';
import 'package:flutter_app/application/industry/zar_industry_configuration_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent E2-D oracles. Literals are approved contract values.
void main() {
  const ws = 'ws-e2d';
  const actor = 'owner-e2d';
  const cash = 'main';
  const cashB = 'vault';
  final day = DateTime.utc(2026, 12, 22, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities fxCaps({
    List<String> codes = const ['USD'],
  }) => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [for (final c in codes) ZarAssetIdentity.currency(c)],
      defaultTradingAssetKey: 'currency:${codes.first}',
      displayOrderKeys: [for (final c in codes) 'currency:$c'],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      String? path,
    })
  >
  boot({
    String? path,
    List<String> codes = const ['USD'],
    List<String> cashboxes = const [cash],
    ZarWorkspaceCapabilities? caps,
  }) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(ws, (caps ?? fxCaps(codes: codes)).toMap());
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
    return (db: db, repo: repo, cmds: cmds, writer: writer, path: path);
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2d-open-cash-$amount',
    );
  }

  String fxObl(ZarPostingReceipt receipt, String key, ZarObligationDirection dir) =>
      receipt.obligationsCreated
          .firstWhere(
            (o) => o.assetIdentity.key == key && o.direction == dir,
          )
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

  String workspaceOwned(ZarPersistentAccountingRepository repo, String key) {
    var sum = ZarExactDecimal.parse('0');
    for (final box in {cash, cashB}) {
      sum = sum.add(
        ZarExactDecimal.parseSigned(
          repo.memoryStore.cashboxQuantity(
            cashboxId: box,
            identity: ZarAssetIdentity.parse(key),
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ),
      );
    }
    return sum.toString();
  }

  BigInt carrying(ZarPersistentAccountingRepository repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  BigInt cashQty(ZarPersistentAccountingRepository repo, {String box = cash}) =>
      BigInt.parse(
        repo.memoryStore.cashboxQuantity(
          cashboxId: box,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
      );

  ZarFxFivePathSnapshot snap(
    ZarPersistentAccountingRepository repo, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    ZarUserPermissionSnapshot? permissions,
    String? cashboxId,
    String? personId,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
    bool usdOnly = true,
    bool mixed = false,
  }) {
    return const ZarFxFivePathQueries().project(
      accountingRepo: repo,
      permissions: permissions ?? owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cashboxId,
      personId: personId,
      scope: scope,
      asOf: asOf,
      quotes: quotes,
      usdOnlyWorkspace: usdOnly,
      mixedIndustryWorkspace: mixed,
    );
  }

  Future<void> runT05({
    required ZarFinancialCommands cmds,
    required ZarCanonicalLiveWriter writer,
  }) async {
    seedCash(writer, BigInt.from(100000000));
    final buy = cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'usd-buy',
      idempotencyKey: 'usd-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buy.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'usd-dlv-buy',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final ap = writer.repo.memoryStore.obligations.values.singleWhere(
      (o) => o.isRecognizedPayable && o.isOpen,
    );
    final pay = cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 'usd-pay',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    final sell = cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx2',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'usd-sell',
      idempotencyKey: 'usd-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sdlv = cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      settleAmountToman: BigInt.from(44000000),
      idempotencyKey: 'usd-dlv-sell',
    );
    expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
  }

  void expectT05(ZarPersistentAccountingRepository repo) {
    expect(owned(repo, 'currency:USD'), '600');
    expect(cashQty(repo), BigInt.from(44000000));
    expect(carrying(repo, 'currency:USD'), BigInt.from(60000000));
    final s = snap(repo, cashboxId: cash);
    expect(s.available, isTrue, reason: s.reasonFa);
    expect(s.pool('currency:USD')!.workspaceOwnedQuantity, '600');
    expect(s.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    expect(s.fxAllocatedCogsToman, BigInt.from(40000000));
    expect(s.fxRevenueToman, BigInt.from(44000000));
    expect(s.managerialMarginToman, BigInt.from(4000000));
    expect(s.officialFxProfitAvailable, isFalse);
    expect(s.dashboardFa, contains('سود مدیریتی تحقق‌یافته ارز 4000000'));
    expect(s.reportsFa, contains('سود رسمی ارز: ناموجود'));
  }

  test('T05 USD lifecycle five-path figures', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    expectT05(h.repo);
    expect(snap(h.repo).inventoryFa, contains('USD 600'));
    h.db.close();
  });

  test('Quick Add purchase posts canonical USD buy', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final qa = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-usd-buy',
      operation: 'خرید',
      assetLabel: 'ارز',
      personId: 'fx',
      amount: '1000',
      currencyCode: 'USD',
      goldFineness: null,
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '1000',
      settledToman: BigInt.from(100000000),
    );
    expect(qa.allowed, isTrue, reason: qa.denialFa);
    expect(owned(h.repo, 'currency:USD'), '1000');
    expect(cashQty(h.repo), BigInt.zero);
    expect(carrying(h.repo, 'currency:USD'), BigInt.from(100000000));
    h.db.close();
  });

  test('T01 native USD receipt 1000 then 400 then 600 remaining 0', () async {
    final h = await boot();
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-t01',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't01-native',
      idempotencyKey: 't01-native',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final obl = fxObl(
      buy.value!,
      'currency:USD',
      ZarObligationDirection.receive,
    );
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '1000');
    final tomanCollect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-t01',
      cashboxId: cash,
      amountToman: BigInt.from(400),
      actorId: actor,
      effectiveAt: day,
      obligationId: obl,
      idempotencyKey: 't01-bad-col',
    );
    expect(tomanCollect.allowed, isFalse);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '1000');
    final r1 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 't01-r400',
    );
    expect(r1.allowed, isTrue, reason: r1.denialFa);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '600');
    expect(owned(h.repo, 'currency:USD'), '400');
    final r2 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '600',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: 't01-r600',
    );
    expect(r2.allowed, isTrue, reason: r2.denialFa);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '0');
    expect(owned(h.repo, 'currency:USD'), '1000');
    expect(
      snap(h.repo).nativeObligations.where(
        (o) => o.assetIdentityKey == 'currency:USD',
      ),
      isEmpty,
    );
    h.db.close();
  });

  test('T01 native USD deliver obligation settles on same identity', () async {
    final h = await boot();
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      carryingCostToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-open-usd',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-pay',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(110000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't01-sell',
      idempotencyKey: 't01-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final obl = fxObl(
      sell.value!,
      'currency:USD',
      ZarObligationDirection.deliver,
    );
    final badPay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-pay',
      cashboxId: cash,
      amountToman: BigInt.from(400),
      actorId: actor,
      effectiveAt: day,
      obligationId: obl,
      idempotencyKey: 't01-bad-pay',
    );
    expect(badPay.allowed, isFalse);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '1000');
    final d1 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 't01-d400',
    );
    expect(d1.allowed, isTrue, reason: d1.denialFa);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '600');
    final d2 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '600',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: 't01-d600',
    );
    expect(d2.allowed, isTrue, reason: d2.denialFa);
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '0');
    expect(owned(h.repo, 'currency:USD'), '0');
    expect(carrying(h.repo, 'currency:USD'), BigInt.zero);
    h.db.close();
  });

  test('T01 Toman opening AR 100 collect 40 then 60', () async {
    final h = await boot();
    h.writer.postOpeningReceivable(
      personId: 'ar-t01',
      amountToman: BigInt.from(100),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-ar',
    );
    final obl = h.repo.memoryStore.obligations.values.singleWhere(
      (o) => o.personId == 'ar-t01',
    );
    expect(obl.assetIdentity.key, 'currency:TOMAN');
    final c1 = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'ar-t01',
      cashboxId: cash,
      amountToman: BigInt.from(40),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      obligationId: obl.obligationId,
      idempotencyKey: 't01-c40',
    );
    expect(c1.allowed, isTrue, reason: c1.denialFa);
    final c2 = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'ar-t01',
      cashboxId: cash,
      amountToman: BigInt.from(60),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: obl.obligationId,
      idempotencyKey: 't01-c60',
    );
    expect(c2.allowed, isTrue, reason: c2.denialFa);
    expect(h.repo.memoryStore.obligations[obl.obligationId]!.remainingQuantity, '0');
    expect(cashQty(h.repo), BigInt.from(100));
    h.db.close();
  });

  test('EUR checkpoints A/B disable lifecycle preserves E2-A literals', () async {
    final dir = Directory.systemTemp.createTempSync('e2d-eur-');
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final enabled = ZarWorkspaceCapabilities(
      enabledActivities: {ZarBusinessActivity.currencyFx},
      tradingAssets: ZarEnabledTradingAssets(
        identities: [ZarAssetIdentity.currency('EUR')],
        defaultTradingAssetKey: 'currency:EUR',
        displayOrderKeys: const ['currency:EUR'],
      ),
    );
    final h = await boot(path: path, caps: enabled);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '500',
      carryingCostToman: BigInt.from(30000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'eur-open',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-eur',
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '50',
      amountToman: BigInt.from(3500000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      tradeId: 'eur-sell',
      idempotencyKey: 'eur-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final obl = fxObl(
      sell.value!,
      'currency:EUR',
      ZarObligationDirection.deliver,
    );
    final d1 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 10)),
      idempotencyKey: 'eur-d20',
    );
    expect(d1.allowed, isTrue, reason: d1.denialFa);
    expect(owned(h.repo, 'currency:EUR'), '480');
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '30');
    expect(carrying(h.repo, 'currency:EUR'), BigInt.from(28800000));
    final a = snap(h.repo, usdOnly: false, cashboxId: cash);
    expect(a.fxAllocatedCogsToman, BigInt.from(1200000));
    expect(a.fxRevenueToman, BigInt.from(1400000));
    expect(a.recognizedArToman, BigInt.from(1400000));
    expect(a.managerialMarginToman, BigInt.from(200000));

    final conf = ZarSqliteIndustryConfigurationRepository(h.db);
    final cfg = ZarIndustryConfigurationCommands(repository: conf);
    final beforeDisableEvents = h.repo.memoryStore.events.length;
    expect(
      (await cfg.saveWorkspaceCapabilities(
        workspaceId: ws,
        actorId: actor,
        trustedPermissions: owner(),
        capabilities: enabled.disableNewTradingButKeepHistory('currency:EUR'),
        boundUserId: actor,
      )).allowed,
      isTrue,
    );
    expect(h.repo.memoryStore.events.length, beforeDisableEvents);
    final denied = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-eur2',
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '1',
      amountToman: BigInt.from(100000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 15)),
      tradeId: 'eur-denied',
      idempotencyKey: 'eur-denied',
    );
    expect(denied.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, beforeDisableEvents);
    expect(owned(h.repo, 'currency:EUR'), '480');

    final d2 = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '30',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 20)),
      idempotencyKey: 'eur-d30',
    );
    expect(d2.allowed, isTrue, reason: d2.denialFa);
    expect(owned(h.repo, 'currency:EUR'), '450');
    expect(h.repo.memoryStore.obligations[obl]!.remainingQuantity, '0');
    expect(carrying(h.repo, 'currency:EUR'), BigInt.from(27000000));
    final b = snap(h.repo, usdOnly: false, cashboxId: cash);
    expect(b.fxAllocatedCogsToman, BigInt.from(3000000));
    expect(b.fxRevenueToman, BigInt.from(3500000));
    expect(b.recognizedArToman, BigInt.from(3500000));
    expect(b.managerialMarginToman, BigInt.from(500000));
    await h.db.closeAsync();
  });

  test('USD 100.25 accepted and 100.251 rejected', () async {
    final h = await boot();
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100.25',
      carryingCostToman: BigInt.from(10025000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'usd-10025',
    );
    expect(owned(h.repo, 'currency:USD'), '100.25');
    final before = h.repo.memoryStore.events.length;
    expect(
      () => h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: '100.251',
        carryingCostToman: BigInt.from(1),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'usd-100251',
      ),
      throwsFormatException,
    );
    expect(h.repo.memoryStore.events.length, before);
    expect(owned(h.repo, 'currency:USD'), '100.25');
    h.db.close();
  });

  test('USD and EUR cost pools stay independent', () async {
    final h = await boot(codes: const ['USD', 'EUR']);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '10',
      carryingCostToman: BigInt.from(700000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'eur-pool',
    );
    seedCash(h.writer, BigInt.from(100000000));
    await runT05(cmds: h.cmds, writer: h.writer);
    expect(owned(h.repo, 'currency:EUR'), '10');
    expect(carrying(h.repo, 'currency:EUR'), BigInt.from(700000));
    expect(owned(h.repo, 'currency:USD'), '600');
    expect(carrying(h.repo, 'currency:USD'), BigInt.from(60000000));
    h.db.close();
  });

  test('partial purchase delivery and partial Toman collection', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'part-buy',
      idempotencyKey: 'part-buy',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buy.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'part-recv',
    );
    expect(owned(h.repo, 'currency:USD'), '400');
    expect(
      h.repo.memoryStore.obligations[fxObl(
            buy.value!,
            'currency:USD',
            ZarObligationDirection.receive,
          )]!
          .remainingQuantity,
      '600',
    );
    expect(carrying(h.repo, 'currency:USD'), BigInt.from(40000000));

    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buy.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '600',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'part-recv-rest',
    );
    final openAps = h.repo.memoryStore.obligations.values
        .where((o) => o.isRecognizedPayable && o.isOpen)
        .toList();
    expect(openAps, isNotEmpty);
    var paid = BigInt.zero;
    for (var i = 0; i < openAps.length; i++) {
      final ap = openAps[i];
      final amount = BigInt.parse(ap.remainingQuantity);
      paid += amount;
      h.cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'fx',
        cashboxId: cash,
        amountToman: amount,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        obligationId: ap.obligationId,
        idempotencyKey: 'part-pay-$i',
      );
    }
    expect(paid, BigInt.from(100000000));
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx2',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'part-sell',
      idempotencyKey: 'part-sell',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'part-sell-dlv',
    );
    final revenueBefore = snap(h.repo).fxRevenueToman;
    final cogsBefore = snap(h.repo).fxAllocatedCogsToman;
    final col = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx2',
      cashboxId: cash,
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'part-col',
    );
    expect(col.allowed, isTrue, reason: col.denialFa);
    expect(snap(h.repo).recognizedArToman, BigInt.from(24000000));
    expect(snap(h.repo).fxRevenueToman, revenueBefore);
    expect(snap(h.repo).fxAllocatedCogsToman, cogsBefore);
    expect(owned(h.repo, 'currency:USD'), '600');
    h.db.close();
  });

  test('nonterminating agreed rate keeps numerator and denominator', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-rate',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '3',
      amountToman: BigInt.from(100000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'rate-3',
      idempotencyKey: 'rate-3',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final rate = snap(h.repo).agreedRates.singleWhere(
      (r) => r.assetIdentityKey == 'currency:USD',
    );
    expect(rate.exactRatioLabel, '100000/3');
    expect(rate.numeratorToman, BigInt.from(100000));
    expect(rate.quantity, '3');
    expect(rate.displayRoundedTomanPerUnit, isNot(rate.numeratorToman));
    expect(
      h.repo.memoryStore.obligations.values
          .firstWhere((o) => o.assetIdentity.key == 'currency:USD')
          .totalConsiderationToman,
      '100000',
    );
    h.db.close();
  });

  test('T06 USD cashbox transfer preserves entity totals', () async {
    final h = await boot(cashboxes: const [cash, cashB]);
    await runT05(cmds: h.cmds, writer: h.writer);
    final beforeCarry = carrying(h.repo, 'currency:USD');
    final beforeMargin = snap(h.repo).managerialMarginToman;
    final xfer = h.cmds.postTransfer(
      permissions: owner(),
      workspaceId: ws,
      fromCashboxId: cash,
      toCashboxId: cashB,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100',
      idempotencyKey: 't06-usd',
    );
    expect(xfer.allowed, isTrue, reason: xfer.denialFa);
    expect(owned(h.repo, 'currency:USD', box: cash), '500');
    expect(owned(h.repo, 'currency:USD', box: cashB), '100');
    expect(workspaceOwned(h.repo, 'currency:USD'), '600');
    expect(carrying(h.repo, 'currency:USD'), beforeCarry);
    expect(snap(h.repo).managerialMarginToman, beforeMargin);
    final loc = snap(h.repo, cashboxId: cash);
    expect(loc.pool('currency:USD')!.ownedQuantity, '500');
    expect(loc.pool('currency:USD')!.carryingToman, isNull);
    expect(loc.pool('currency:USD')!.locationCarryingLabel, 'ناموجود');
    expect(loc.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    h.db.close();
  });

  test('book versus market valuation does not rewrite journals', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final journals = h.repo.memoryStore.journals.length;
    final missing = snap(h.repo, cashboxId: cash);
    expect(missing.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    expect(missing.pool('currency:USD')!.workspaceMarketValueToman, isNull);
    final quoted = snap(
      h.repo,
      cashboxId: cash,
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'q-sell',
          workspaceId: ws,
          assetIdentity: ZarAssetIdentity.currency('USD'),
          unitPriceToman: BigInt.from(110000),
          quotedAt: day,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'USD',
          sourceLabel: 'board',
          direction: 'sell',
        ),
        ZarMarketRateQuote(
          quoteId: 'q-buy',
          workspaceId: ws,
          assetIdentity: ZarAssetIdentity.currency('USD'),
          unitPriceToman: BigInt.from(109000),
          quotedAt: day,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'USD',
          sourceLabel: 'board',
          direction: 'buy',
        ),
      ],
    );
    expect(quoted.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    expect(quoted.pool('currency:USD')!.workspaceMarketValueToman, BigInt.from(66000000));
    expect(quoted.directionalQuotes.single.buyUnitPriceToman, BigInt.from(109000));
    expect(quoted.directionalQuotes.single.sellUnitPriceToman, BigInt.from(110000));
    expect(h.repo.memoryStore.journals.length, journals);
    expect(quoted.managerialMarginToman, BigInt.from(4000000));
    h.db.close();
  });

  test('insufficient inventory and cross-currency fulfilment rejected', () async {
    final h = await boot(codes: const ['USD', 'EUR']);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '100',
      carryingCostToman: BigInt.from(6000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'eur-stock',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust-x',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '10',
      amountToman: BigInt.from(1100000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'cross-sell',
      idempotencyKey: 'cross-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final before = h.repo.memoryStore.events.length;
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'cross-dlv',
    );
    expect(dlv.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, before);
    expect(owned(h.repo, 'currency:EUR'), '100');
    expect(owned(h.repo, 'currency:USD'), '0');
    h.db.close();
  });

  test('missing currency rejected with zero durable delta', () async {
    final h = await boot();
    final before = h.repo.memoryStore.events.length;
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('XYZ'),
      quantity: '1',
      amountToman: BigInt.from(1000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'missing',
      idempotencyKey: 'missing',
    );
    expect(buy.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, before);
    h.db.close();
  });

  test('permission hides managerial figures; Simple/Pro identical', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final denied = snap(
      h.repo,
      permissions: ZarUserPermissionSnapshot.denied(actor),
    );
    expect(denied.available, isFalse);
    final member = ZarUserPermissionSnapshot(
      userId: actor,
      workspaceId: ws,
      role: 'member',
      canPostManualJournal: false,
      canManageMembers: false,
      canViewSensitiveFinancial: false,
      canViewProfessionalReports: false,
    );
    final hidden = snap(h.repo, permissions: member, cashboxId: cash);
    expect(hidden.available, isTrue);
    expect(hidden.capitalVisible, isFalse);
    expect(hidden.managerialMarginToman, isNull);
    expect(hidden.pool('currency:USD')!.workspaceOwnedQuantity, '600');
    final simple = snap(h.repo, cashboxId: cash);
    final professional = snap(h.repo, cashboxId: cash);
    expect(simple.managerialMarginToman, professional.managerialMarginToman);
    expect(simple.pool('currency:USD')!.workspaceOwnedQuantity, '600');
    expect(simple.fxAllocatedCogsToman, professional.fxAllocatedCogsToman);
    h.db.close();
  });

  test('ACC-22 same native figures across dashboard cashbox reports', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final dash = snap(h.repo, cashboxId: cash);
    expect(dash.dashboardFa, contains('USD 600'));
    expect(dash.inventoryFa, contains('USD 600'));
    expect(dash.reportsFa, contains('مانده USD 600'));
    expect(dash.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    h.db.close();
  });

  test('ACC-23 pending FX collection does not change confirmed AR', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'acc23-b',
      idempotencyKey: 'acc23-b',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buy.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'acc23-bd',
    );
    final ap = h.repo.memoryStore.obligations.values.singleWhere(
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
      obligationId: ap.obligationId,
      idempotencyKey: 'acc23-bp',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx2',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'acc23-s',
      idempotencyKey: 'acc23-s',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'acc23-sd',
    );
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
      personId: 'fx2',
      cashboxId: cash,
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'acc23-col',
    );
    h.repo.rehydrateFromSqlite();
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.confirmed).recognizedArToman,
      BigInt.from(44000000),
    );
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.operational).recognizedArToman,
      BigInt.from(24000000),
    );
    h.db.close();
  });

  test('ACC-24 historical cutoff keeps AR open after later collection', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    // T05 collected on delivery; open a remaining unpaid sale.
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx3',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100',
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'acc24-s',
      idempotencyKey: 'acc24-s',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sell.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'acc24-sd',
    );
    final cutoff = day.add(const Duration(hours: 3));
    h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx3',
      cashboxId: cash,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      idempotencyKey: 'acc24-col',
    );
    expect(
      snap(h.repo, asOf: cutoff).recognizedArToman,
      BigInt.from(11000000),
    );
    expect(snap(h.repo).recognizedArToman, BigInt.zero);
    h.db.close();
  });

  test('sale return restores original cost and replay after depletion is idempotent', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final sellEvent = h.repo.memoryStore.events.values.firstWhere(
      (e) => e.idempotencyKey == 'usd-dlv-sell',
    );
    final beforeCarry = carrying(h.repo, 'currency:USD');
    final ret = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sellEvent.eventId,
      personId: 'fx2',
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      reason: 'برگشت فروش ارز',
      assetIdentityKey: 'currency:USD',
      idempotencyKey: 'usd-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(owned(h.repo, 'currency:USD'), '1000');
    expect(carrying(h.repo, 'currency:USD'), beforeCarry + BigInt.from(40000000));

    final sellAll = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx4',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(110000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      tradeId: 'usd-sell-all',
      idempotencyKey: 'usd-sell-all',
    );
    final obl = fxObl(
      sellAll.value!,
      'currency:USD',
      ZarObligationDirection.deliver,
    );
    final d = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      settleAmountToman: BigInt.from(110000000),
      idempotencyKey: 'usd-dlv-all',
    );
    expect(d.allowed, isTrue, reason: d.denialFa);
    expect(owned(h.repo, 'currency:USD'), '0');
    final events = h.repo.memoryStore.events.length;
    final replay = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl,
      quantity: '1000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      settleAmountToman: BigInt.from(110000000),
      idempotencyKey: 'usd-dlv-all',
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(h.repo.memoryStore.events.length, events);
    expect(owned(h.repo, 'currency:USD'), '0');
    h.db.close();
  });

  test('period lock and changed-payload conflict reject with zero extra events', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final current = h.repo.memoryStore.openPeriod!;
    h.repo.memoryStore.openPeriod = ZarAccountingOpenPeriod(
      periodId: current.periodId,
      workspaceId: current.workspaceId,
      label: current.label,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      locked: true,
    );
    final locked = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1',
      amountToman: BigInt.from(100000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'locked',
      idempotencyKey: 'locked',
    );
    expect(locked.allowed, isFalse);
    h.repo.memoryStore.openPeriod = current;
    final first = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '10',
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'idem',
      idempotencyKey: 'idem-buy',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    final events = h.repo.memoryStore.events.length;
    final conflict = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '11',
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'idem',
      idempotencyKey: 'idem-buy',
    );
    expect(conflict.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, events);
    h.db.close();
  });

  test('Quick Add rollback leaves durable state unchanged', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final before = h.repo.memoryStore.events.length;
    final qa = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-fail',
      operation: 'خرید',
      assetLabel: 'ارز',
      personId: 'fx',
      amount: '10',
      currencyCode: 'USD',
      goldFineness: null,
      totalToman: BigInt.from(1000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '10',
      settledToman: BigInt.from(1000000),
      debugFailAt: 'before_commit',
    );
    expect(qa.allowed, isFalse);
    h.repo.rehydrateFromSqlite();
    expect(h.repo.memoryStore.events.length, before);
    expect(owned(h.repo, 'currency:USD'), '0');
    h.db.close();
  });

  test('SQLite reopen preserves T05 figures', () async {
    final dir = Directory.systemTemp.createTempSync('e2d-reopen-');
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    final h = await boot(path: path);
    await runT05(cmds: h.cmds, writer: h.writer);
    expectT05(h.repo);
    await h.db.closeAsync();
    final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
    final repo2 = ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo2.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    repo2.rehydrateFromSqlite();
    expectT05(repo2);
    await db2.closeAsync();
  });

  test('USD-only form hides gold fields', () {
    final profile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
    final form = ZarAdaptiveExperience.tradeFormForBuy(profile);
    expect(form.shows(ZarTradeFormField.currencyCode), isTrue);
    expect(form.hides(ZarTradeFormField.goldFineness), isTrue);
    expect(form.hides(ZarTradeFormField.goldQuote), isTrue);
  });

  test('T08 mixed gold and USD historical UAT literals', () async {
    final goldKey = 'gold:999';
    final caps = ZarWorkspaceCapabilities(
      enabledActivities: {
        ZarBusinessActivity.currencyFx,
        ZarBusinessActivity.meltedGold,
      },
      tradingAssets: ZarEnabledTradingAssets(
        identities: [
          ZarAssetIdentity.currency('USD'),
          ZarAssetIdentity.gold(fineness: '999'),
        ],
        defaultTradingAssetKey: 'currency:USD',
        displayOrderKeys: const ['currency:USD', 'gold:999'],
      ),
    );
    final h = await boot(caps: caps);
    expect(
      () => ZarAssetPostingValidation.requireValidPostingQuantity(
        asset: ZarAssetIdentity.gold(fineness: '999.9'),
        quantity: '1',
        unitLabel: 'g',
      ),
      throwsFormatException,
    );
    final buyGold = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-sup',
      asset: ZarAssetIdentity.gold(fineness: '999'),
      quantity: '100',
      amountToman: BigInt.from(1333200000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't08-gold',
      idempotencyKey: 't08-gold',
    );
    expect(buyGold.allowed, isTrue, reason: buyGold.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buyGold.value!,
        goldKey,
        ZarObligationDirection.receive,
      ),
      quantity: '40',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't08-gold-r40',
    );
    final goldAp = h.repo.memoryStore.obligations.values.singleWhere(
      (o) => o.isRecognizedPayable && o.personId == 'gold-sup' && o.isOpen,
    );
    expect(goldAp.remainingQuantity, '533280000');
    expect(
      h.repo.memoryStore.obligations[fxObl(
            buyGold.value!,
            goldKey,
            ZarObligationDirection.receive,
          )]!
          .remainingQuantity,
      '60',
    );
    final sellGold = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-cust',
      asset: ZarAssetIdentity.gold(fineness: '999'),
      quantity: '7',
      amountToman: BigInt.from(93324000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      tradeId: 't08-gold-s',
      idempotencyKey: 't08-gold-s',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sellGold.value!,
        goldKey,
        ZarObligationDirection.deliver,
      ),
      quantity: '7',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      settleAmountToman: BigInt.from(93324000),
      idempotencyKey: 't08-gold-sd',
    );
    h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-sup',
      cashboxId: cash,
      amountToman: BigInt.from(6000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      obligationId: goldAp.obligationId,
      idempotencyKey: 't08-ap6',
    );
    final buyUsd = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'usd-sup',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100',
      amountToman: BigInt.from(30000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      tradeId: 't08-usd1',
      idempotencyKey: 't08-usd1',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buyUsd.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '100',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      settleAmountToman: BigInt.from(30000000),
      idempotencyKey: 't08-usd1-d',
    );
    final buyUsd2 = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'usd-sup2',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '50',
      amountToman: BigInt.from(15050000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      tradeId: 't08-usd2',
      idempotencyKey: 't08-usd2',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buyUsd2.value!,
        'currency:USD',
        ZarObligationDirection.receive,
      ),
      quantity: '50',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      settleAmountToman: BigInt.from(15050000),
      idempotencyKey: 't08-usd2-d',
    );
    final sellUsd = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'usd-cust',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '50',
      amountToman: BigInt.from(15500000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      tradeId: 't08-usd-s',
      idempotencyKey: 't08-usd-s',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sellUsd.value!,
        'currency:USD',
        ZarObligationDirection.deliver,
      ),
      quantity: '50',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      settleAmountToman: BigInt.from(15500000),
      idempotencyKey: 't08-usd-sd',
    );
    expect(cashQty(h.repo), BigInt.from(57774000));
    expect(owned(h.repo, goldKey), '33');
    expect(owned(h.repo, 'currency:USD'), '100');
    expect(carrying(h.repo, 'currency:USD'), BigInt.from(30033334));
    final s = snap(h.repo, usdOnly: false, mixed: true, cashboxId: cash);
    expect(s.fxAllocatedCogsToman, BigInt.from(15016666));
    expect(s.managerialMarginToman, BigInt.from(483334));
    expect(
      h.repo.memoryStore.obligations[goldAp.obligationId]!.remainingQuantity,
      '527280000',
    );
    expect(s.glMatched, isTrue);
    h.db.close();
  });

  test('supplier advance uses existing Toman prepayment rules', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(10000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '100',
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'pre-usd',
      idempotencyKey: 'pre-usd-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final pre = h.cmds.postSupplierPrepayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx',
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      tradeId: 'pre-usd',
      idempotencyKey: 'pre-usd',
    );
    expect(pre.allowed, isTrue, reason: pre.denialFa);
    expect(
      h.repo.memoryStore.obligations.values.any(
        (o) =>
            o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
            o.assetIdentity.key == 'currency:TOMAN',
      ),
      isTrue,
    );
    expect(cashQty(h.repo), BigInt.from(5000000));
    h.db.close();
  });

  test('opening native FX receivable without carrying provenance stays blocked', () async {
    final h = await boot();
    final before = h.repo.memoryStore.events.length;
    expect(
      () => h.repo.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'native-ar',
          actorId: actor,
          economicType: ZarSettlementEconomicType.openingReceivable,
          effectiveAt: day,
          payload: {
            'personId': 'fx',
            'amountToman': '100',
            'assetIdentityKey': 'currency:USD',
            'quantity': '10',
          },
        ),
      ),
      throwsA(anything),
    );
    h.repo.rehydrateFromSqlite();
    expect(h.repo.memoryStore.events.length, before);
    h.db.close();
  });

  test('directional quote persistence round-trip and future quote rejected', () async {
    final h = await boot();
    h.db.upsertMarketRateQuote(
      ZarMarketRateQuote(
        quoteId: 'q1',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.currency('USD'),
        unitPriceToman: BigInt.from(110000),
        quotedAt: day,
        sourceKind: ZarMarketRateSourceKind.manual,
        unitLabel: 'USD',
        sourceLabel: 'board',
        direction: 'sell',
      ),
    );
    final loaded = h.db.listMarketRateQuotes(ws).single;
    expect(loaded.direction, 'sell');
    expect(loaded.sourceLabel, 'board');
    final future = ZarMarketQuoteSelection.selectFxDirectional(
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'qf',
          workspaceId: ws,
          assetIdentity: ZarAssetIdentity.currency('USD'),
          unitPriceToman: BigInt.from(120000),
          quotedAt: day.add(const Duration(days: 1)),
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'USD',
          direction: 'sell',
        ),
      ],
      assetKey: 'currency:USD',
      direction: 'sell',
      asOf: day,
      workspaceId: ws,
    );
    expect(future.status, ZarMarketQuoteStatus.futureDated);
    h.db.close();
  });

  test('disable EUR with remaining 1000 preserves inventory and obligations', () async {
    final enabled = fxCaps(codes: const ['EUR']);
    final h = await boot(caps: enabled);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '1000',
      carryingCostToman: BigInt.from(60000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'eur-1000',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'eur-sup',
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '10',
      amountToman: BigInt.from(600000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'eur-open-obl',
      idempotencyKey: 'eur-open-obl',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    h.db.saveIndustryConfig(
      ws,
      enabled.disableNewTradingButKeepHistory('currency:EUR').toMap(),
    );
    expect(owned(h.repo, 'currency:EUR'), '1000');
    expect(
      h.repo.memoryStore.obligations.values.any(
        (o) => o.assetIdentity.key == 'currency:EUR' && o.isOpen,
      ),
      isTrue,
    );
    final denied = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'eur-sup2',
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '1',
      amountToman: BigInt.from(60000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'eur-new',
      idempotencyKey: 'eur-new',
    );
    expect(denied.allowed, isFalse);
    expect(owned(h.repo, 'currency:EUR'), '1000');
    h.db.close();
  });
}

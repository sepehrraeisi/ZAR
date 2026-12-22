import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_fx_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_fx_production_consumers.dart';
import 'package:flutter_app/application/accounting/zar_fx_quick_add_consideration.dart';
import 'package:flutter_app/application/accounting/zar_fx_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/home/zar_home_widget_dashboard.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-D independent-review correction witnesses. Independent oracles stay
/// contract literals. This file does not claim package acceptance.
void main() {
  const ws = 'ws-e2d-r';
  const actor = 'owner-e2d-r';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 22, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarUserPermissionSnapshot restricted() => ZarUserPermissionSnapshot(
    userId: actor,
    workspaceId: ws,
    role: 'member',
    canPostManualJournal: false,
    canManageMembers: false,
    canViewSensitiveFinancial: false,
    canViewProfessionalReports: false,
  );

  ZarWorkspaceCapabilities fxCaps({
    List<String> codes = const ['USD'],
    bool mixedGold = false,
  }) => ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.currencyFx,
      if (mixedGold) ZarBusinessActivity.meltedGold,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        for (final c in codes) ZarAssetIdentity.currency(c),
        if (mixedGold) ZarAssetIdentity.gold(fineness: '750'),
      ],
      defaultTradingAssetKey: 'currency:${codes.first}',
      displayOrderKeys: [
        for (final c in codes) 'currency:$c',
        if (mixedGold) 'gold:750',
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
    List<String> codes = const ['USD'],
    bool mixedGold = false,
  }) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    db.saveIndustryConfig(
      ws,
      fxCaps(codes: codes, mixedGold: mixedGold).toMap(),
    );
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
    return (db: db, repo: repo, cmds: cmds, writer: writer);
  }

  void seedCash(ZarCanonicalLiveWriter writer, BigInt amount) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: amount,
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2dr-open-cash-$amount',
    );
  }

  String fxObl(
    ZarPostingReceipt receipt,
    String key,
    ZarObligationDirection dir,
  ) => receipt.obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key && o.direction == dir)
      .obligationId;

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

  test('R1 USD 1000 and EUR 500 stay separate native balances', () async {
    final h = await boot(codes: const ['USD', 'EUR']);
    final usd = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'p-usd',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r1-usd',
      idempotencyKey: 'r1-usd',
    );
    expect(usd.allowed, isTrue, reason: usd.denialFa);
    final eur = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'p-eur',
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '500',
      amountToman: BigInt.from(30000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r1-eur',
      idempotencyKey: 'r1-eur',
    );
    expect(eur.allowed, isTrue, reason: eur.denialFa);
    final s = snap(h.repo, usdOnly: false);
    expect(s.receiveNativeOpenQuantity, 'ناموجود');
    expect(s.deliverNativeOpenQuantity, 'ناموجود');
    expect(
      s.nativeObligationGroups
          .singleWhere((g) => g.assetIdentityKey == 'currency:USD')
          .remainingQuantity,
      '1000',
    );
    expect(
      s.nativeObligationGroups
          .singleWhere((g) => g.assetIdentityKey == 'currency:EUR')
          .remainingQuantity,
      '500',
    );
    expect(s.dashboardFa, isNot(contains('1500')));
    expect(s.reportsFa, isNot(contains('1500')));
    h.db.close();
  });

  test('R1 opposite USD receive and deliver stay grouped separately', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      carryingCostToman: BigInt.from(40000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'r1-open-usd',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1000',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r1-opp-b',
      idempotencyKey: 'r1-opp-b',
    );
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      amountToman: BigInt.from(44000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      tradeId: 'r1-opp-s',
      idempotencyKey: 'r1-opp-s',
    );
    expect(buy.allowed && sell.allowed, isTrue);
    final s = snap(h.repo);
    expect(
      s.nativeObligationGroups
          .singleWhere(
            (g) =>
                g.assetIdentityKey == 'currency:USD' &&
                g.direction == ZarObligationDirection.receive,
          )
          .remainingQuantity,
      '1000',
    );
    expect(
      s.nativeObligationGroups
          .singleWhere(
            (g) =>
                g.assetIdentityKey == 'currency:USD' &&
                g.direction == ZarObligationDirection.deliver,
          )
          .remainingQuantity,
      '400',
    );
    h.db.close();
  });

  test('R1 restricted member cannot read structured financial outputs', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final hidden = snap(h.repo, permissions: restricted(), cashboxId: cash);
    expect(hidden.available, isTrue);
    expect(hidden.capitalVisible, isFalse);
    expect(hidden.agreedRates, isEmpty);
    expect(hidden.tomanObligations, isEmpty);
    expect(hidden.managerialSpreads, isEmpty);
    expect(hidden.recognizedArToman, isNull);
    expect(hidden.recognizedApToman, isNull);
    expect(hidden.fxRevenueToman, isNull);
    expect(hidden.fxAllocatedCogsToman, isNull);
    expect(hidden.managerialMarginToman, isNull);
    expect(hidden.confirmedCashToman, isNull);
    expect(hidden.inventoryFxGlToman, isNull);
    expect(hidden.pool('currency:USD')!.workspaceOwnedQuantity, '600');
    expect(hidden.pool('currency:USD')!.workspaceCarryingToman, isNull);
    expect(hidden.dashboardFa, isNot(contains('44000000')));
    expect(hidden.reportsFa, isNot(contains('نرخ توافقی')));
    expect(hidden.personFa, isNot(contains('تعهد تومانی')));
    h.db.close();
  });

  test('R1 future and pending trades stay out of historical/confirmed scope', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    final current = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'now',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '10',
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r1-now',
      idempotencyKey: 'r1-now',
    );
    expect(current.allowed, isTrue, reason: current.denialFa);
    for (final e in h.repo.memoryStore.events.values) {
      h.db.markEventSyncStatus(
        e.eventId,
        ZarAccountingLedgerStore.syncAcknowledged,
      );
    }
    h.repo.rehydrateFromSqlite();
    final future = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'later',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '7',
      amountToman: BigInt.from(700000),
      actorId: actor,
      effectiveAt: day.add(const Duration(days: 2)),
      tradeId: 'r1-future',
      idempotencyKey: 'r1-future',
    );
    expect(future.allowed, isTrue, reason: future.denialFa);
    final pending = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'pend',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '3',
      amountToman: BigInt.from(300000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'r1-pend',
      idempotencyKey: 'r1-pend',
    );
    expect(pending.allowed, isTrue, reason: pending.denialFa);
    h.repo.rehydrateFromSqlite();
    final historical = snap(
      h.repo,
      asOf: day.add(const Duration(hours: 12)),
    );
    expect(
      historical.agreedRates.any((r) => r.quantity == '7'),
      isFalse,
    );
    expect(
      historical.nativeObligations.any((o) => o.personId == 'later'),
      isFalse,
    );
    final confirmed = snap(
      h.repo,
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(
      confirmed.agreedRates.any((r) => r.quantity == '3'),
      isFalse,
    );
    expect(
      confirmed.nativeObligations.any((o) => o.personId == 'pend'),
      isFalse,
    );
    final operational = snap(h.repo);
    expect(operational.agreedRates.any((r) => r.quantity == '3'), isTrue);
    h.db.close();
  });

  test('R1 missing carrying and GL mismatch mark the report incomplete', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final complete = snap(h.repo, cashboxId: cash);
    expect(complete.glMatched, isTrue);
    expect(complete.pool('currency:USD')!.carryingAvailable, isTrue);

    final layer = h.repo.memoryStore.costLayerForAsset('currency:USD')!;
    h.repo.memoryStore.costLayers.remove(layer.layerId);
    final missing = snap(h.repo);
    expect(missing.pool('currency:USD')!.carryingAvailable, isFalse);
    expect(missing.pool('currency:USD')!.workspaceCarryingToman, isNull);
    expect(missing.fxCarryingToman, isNull);
    expect(missing.incomplete, isTrue);
    expect(missing.reportsFa, contains('گزارش ناقص است'));
    expect(missing.inventoryFa, isNot(contains('بهای تاریخی 0')));
    h.repo.rehydrateFromSqlite();

    final restored = h.repo.memoryStore.costLayerForAsset('currency:USD')!;
    restored.carryingCostToman = restored.carryingCostToman + BigInt.from(1);
    final mismatch = snap(h.repo);
    expect(mismatch.glMatched, isFalse);
    expect(mismatch.incomplete, isTrue);
    expect(mismatch.reportsFa, contains('مغایرت'));
    h.db.close();
  });

  test('R1 location quantity stays distinct from workspace carrying and market', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final loc = snap(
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
      ],
    );
    expect(loc.pool('currency:USD')!.locationOwnedQuantity, '600');
    expect(loc.pool('currency:USD')!.carryingToman, isNull);
    expect(loc.pool('currency:USD')!.locationCarryingLabel, 'ناموجود');
    expect(loc.pool('currency:USD')!.workspaceCarryingToman, BigInt.from(60000000));
    expect(loc.dashboardFa, contains('بهای محل ناموجود'));
    expect(loc.dashboardFa, contains('ارزش بازار محل ناموجود'));
    expect(loc.cashScopeLabelFa, 'نقد محل');
    h.db.close();
  });

  test('R1 mixed workspace labels Toman obligations and cash as workspace-wide', () async {
    final h = await boot(mixedGold: true);
    seedCash(h.writer, BigInt.from(100000000));
    final gold = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-sup',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r1-gold',
      idempotencyKey: 'r1-gold',
    );
    expect(gold.allowed, isTrue, reason: gold.denialFa);
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        gold.value!,
        'gold:750',
        ZarObligationDirection.receive,
      ),
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'r1-gold-d',
    );
    final s = snap(h.repo, usdOnly: false, mixed: true);
    expect(s.tomanObligationScopeLabelFa, contains('همه اصناف'));
    expect(s.cashScopeLabelFa, contains('همه اصناف'));
    expect(s.dashboardFa, contains('تعهد تومانی فضای کاری همه اصناف'));
    expect(s.recognizedApToman, BigInt.from(100000000));
    h.db.close();
  });

  test('R2 T05 margin before, half, and full sale return', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final before = snap(h.repo);
    expect(before.fxRevenueToman, BigInt.from(44000000));
    expect(before.fxAllocatedCogsToman, BigInt.from(40000000));
    expect(before.managerialMarginToman, BigInt.from(4000000));

    final sellEvent = h.repo.memoryStore.events.values.firstWhere(
      (e) => e.idempotencyKey == 'usd-dlv-sell',
    );
    final half = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sellEvent.eventId,
      personId: 'fx2',
      quantity: '200',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      reason: 'برگشت نیمه فروش ارز',
      assetIdentityKey: 'currency:USD',
      idempotencyKey: 'usd-ret-half',
    );
    expect(half.allowed, isTrue, reason: half.denialFa);
    final mid = snap(h.repo);
    expect(mid.fxRevenueToman, BigInt.from(22000000));
    expect(mid.fxAllocatedCogsToman, BigInt.from(20000000));
    expect(mid.managerialMarginToman, BigInt.from(2000000));
    expect(
      snap(h.repo, asOf: day.add(const Duration(hours: 2))).managerialMarginToman,
      BigInt.from(4000000),
    );

    final rest = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sellEvent.eventId,
      personId: 'fx2',
      quantity: '200',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت مانده فروش ارز',
      assetIdentityKey: 'currency:USD',
      idempotencyKey: 'usd-ret-rest',
    );
    expect(rest.allowed, isTrue, reason: rest.denialFa);
    final full = snap(h.repo);
    expect(full.fxRevenueToman, BigInt.zero);
    expect(full.fxAllocatedCogsToman, BigInt.zero);
    expect(full.managerialMarginToman, BigInt.zero);
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
      ),
      '1000',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset('currency:USD')!.carryingCostToman,
      BigInt.from(100000000),
    );
    h.db.close();
  });

  test('R2 purchase return without sales creates no fictitious margin', () async {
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
      tradeId: 'r2-buy',
      idempotencyKey: 'r2-buy',
    );
    final recv = h.cmds.postDelivery(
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
      idempotencyKey: 'r2-bd',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final pret = h.cmds.postPurchaseReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: recv.value!.event.eventId,
      personId: 'fx',
      quantity: '400',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      reason: 'برگشت خرید ارز',
      assetIdentityKey: 'currency:USD',
      idempotencyKey: 'r2-pr',
    );
    expect(pret.allowed, isTrue, reason: pret.denialFa);
    final s = snap(h.repo);
    expect(s.fxRevenueToman, BigInt.zero);
    expect(s.fxAllocatedCogsToman, BigInt.zero);
    expect(s.managerialMarginToman, BigInt.zero);
    expect(s.managerialFiguresAvailable, isTrue);
    h.db.close();
  });

  test('R2 gold return in mixed workspace does not change FX margin', () async {
    final h = await boot(mixedGold: true);
    await runT05(cmds: h.cmds, writer: h.writer);
    final buyGold = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-sup',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      tradeId: 'r2-gold-b',
      idempotencyKey: 'r2-gold-b',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        buyGold.value!,
        'gold:750',
        ZarObligationDirection.receive,
      ),
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      idempotencyKey: 'r2-gold-bd',
    );
    final sellGold = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'gold-cust',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '4',
      amountToman: BigInt.from(24000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      tradeId: 'r2-gold-s',
      idempotencyKey: 'r2-gold-s',
    );
    final goldDlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: fxObl(
        sellGold.value!,
        'gold:750',
        ZarObligationDirection.deliver,
      ),
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      settleAmountToman: BigInt.from(24000000),
      idempotencyKey: 'r2-gold-sd',
    );
    expect(goldDlv.allowed, isTrue, reason: goldDlv.denialFa);
    final goldRet = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: goldDlv.value!.event.eventId,
      personId: 'gold-cust',
      quantity: '4',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت فروش طلا',
      assetIdentityKey: 'gold:750',
      idempotencyKey: 'r2-gold-ret',
    );
    expect(goldRet.allowed, isTrue, reason: goldRet.denialFa);
    final s = snap(h.repo, usdOnly: false, mixed: true);
    expect(s.fxRevenueToman, BigInt.from(44000000));
    expect(s.fxAllocatedCogsToman, BigInt.from(40000000));
    expect(s.managerialMarginToman, BigInt.from(4000000));
    h.db.close();
  });

  test('R2 journal-only reversal of FX sale is rejected; sale return remains supported', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final sellEvent = h.repo.memoryStore.events.values.firstWhere(
      (e) => e.idempotencyKey == 'usd-dlv-sell',
    );
    final journal = h.repo.memoryStore.journals.values.firstWhere(
      (j) => j.eventId == sellEvent.eventId,
    );
    final before = h.repo.memoryStore.events.length;
    final rev = h.cmds.postManualJournalReversal(
      permissions: owner(),
      workspaceId: ws,
      original: journal,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      idempotencyKey: 'r2-rev',
    );
    expect(rev.allowed, isFalse);
    expect(h.repo.memoryStore.events.length, before);
    expect(snap(h.repo).managerialMarginToman, BigInt.from(4000000));
    h.db.close();
  });

  test('R2 missing sale lineage is unavailable rather than zero', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final sellEvent = h.repo.memoryStore.events.values.firstWhere(
      (e) => e.idempotencyKey == 'usd-dlv-sell',
    );
    final journal = h.repo.memoryStore.journals.values.firstWhere(
      (j) => j.eventId == sellEvent.eventId,
    );
    h.repo.memoryStore.journals[journal.journalId] = ZarJournalEntry(
      journalId: journal.journalId,
      workspaceId: journal.workspaceId,
      eventId: journal.eventId,
      documentNumber: journal.documentNumber,
      effectiveAt: journal.effectiveAt,
      createdAt: journal.createdAt,
      periodId: journal.periodId,
      status: journal.status,
      policyVersion: journal.policyVersion,
      actorId: journal.actorId,
      memo: journal.memo,
      lines: [
        for (final line in journal.lines)
          if (line.accountId == 'acct-4400')
            ZarJournalLine(
              lineId: line.lineId,
              accountId: 'acct-missing-fx-revenue',
              debitToman: line.debitToman,
              creditToman: line.creditToman,
              personId: line.personId,
            )
          else
            line,
      ],
    );
    final s = snap(h.repo);
    expect(s.managerialFiguresAvailable, isFalse);
    expect(s.fxRevenueToman, isNull);
    expect(s.fxAllocatedCogsToman, isNull);
    expect(s.managerialMarginToman, isNull);
    expect(s.incomplete, isTrue);
    h.db.close();
  });

  test('R3 helper preserves exact 100000/3 and trusted currency scale', () {
    expect(ZarFxQuickAddConsideration.trustedMinorUnitScale('USD'), 2);
    expect(ZarFxQuickAddConsideration.trustedMinorUnitScale('EUR'), 2);
    expect(
      () => ZarFxQuickAddConsideration.trustedMinorUnitScale('XYZ'),
      throwsFormatException,
    );
    expect(
      ZarFxQuickAddConsideration.resolveAgreedToman(
        amount: '3',
        tomanRate: '33333',
        totalToman: '100000',
      ),
      BigInt.from(100000),
    );
    expect(
      () => ZarFxQuickAddConsideration.resolveAgreedToman(
        amount: '3',
        tomanRate: '33333.333',
      ),
      throwsFormatException,
    );
  });

  test('R3 directional quote persistence keeps explicit direction and source', () async {
    final h = await boot();
    h.db.upsertMarketRateQuote(
      ZarMarketRateQuote(
        quoteId: 'q-override',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.currency('USD'),
        unitPriceToman: BigInt.from(110000),
        quotedAt: day,
        sourceKind: ZarMarketRateSourceKind.manual,
        unitLabel: 'USD',
        sourceLabel: 'fxdir:buy|board',
        direction: 'sell',
      ),
    );
    final loaded = h.db.listMarketRateQuotes(ws).single;
    expect(loaded.direction, 'sell');
    expect(loaded.sourceLabel, 'board');
    expect(
      ZarMarketQuoteSelection.isFxNativeUnit('g', 'currency:USD'),
      isFalse,
    );
    expect(
      ZarMarketQuoteSelection.selectFxDirectional(
        quotes: [
          ZarMarketRateQuote(
            quoteId: 'q-g',
            workspaceId: ws,
            assetIdentity: ZarAssetIdentity.currency('USD'),
            unitPriceToman: BigInt.from(110000),
            quotedAt: day,
            sourceKind: ZarMarketRateSourceKind.manual,
            unitLabel: 'g',
            direction: 'sell',
          ),
        ],
        assetKey: 'currency:USD',
        direction: 'sell',
        asOf: day,
        workspaceId: ws,
      ).isSelected,
      isFalse,
    );
    h.db.close();
  });

  test('R3 managerial spread uses identified agreed buy and sell ratios', () async {
    final h = await boot();
    await runT05(cmds: h.cmds, writer: h.writer);
    final s = snap(h.repo);
    expect(s.agreedRates.any((r) => r.direction == 'buy'), isTrue);
    expect(s.agreedRates.any((r) => r.direction == 'sell'), isTrue);
    expect(s.agreedRates.every((r) => r.source.startsWith('trade:')), isTrue);
    final spread = s.managerialSpreads.single;
    expect(spread.buyRatio.exactRatioLabel, '100000/1');
    expect(spread.sellRatio.exactRatioLabel, '110000/1');
    expect(spread.spreadLabel, '10000/1');
    expect(s.reportsFa, contains('اسپرد مدیریتی'));
    expect(s.officialFxProfitAvailable, isFalse);
    h.db.close();
  });

  testWidgets('R3 actual Quick Add buy/sell keeps 100000/3 and same-scope consumers', (
    tester,
  ) async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(100000000));
    QuickAddDraft? savedDraft;
    String? saveError;

    Future<void> submitDraft(QuickAddDraft draft) async {
      savedDraft = draft;
      try {
        final posted = const ZarFxQuickAddSubmission().submit(
          cmds: h.cmds,
          permissions: owner(),
          workspaceId: ws,
          opsDocumentId: draft.operationIdentity!,
          operation: draft.operation,
          assetLabel: 'ارز',
          personId: draft.personId,
          amount: draft.amount,
          currencyCode: draft.currencyCode ?? 'USD',
          tomanRate: draft.tomanRate ?? '',
          agreedTotalToman: draft.totalToman,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          deliveredQuantity: draft.deliveredQuantity ?? draft.amount,
          settledToman: BigInt.parse(
            (draft.settledToman ?? '0').trim().isEmpty
                ? '0'
                : draft.settledToman!.split('.').first,
          ),
        );
        if (!posted.allowed) {
          throw FormatException(posted.denialFa ?? 'ثبت رد شد');
        }
        saveError = null;
      } catch (e) {
        saveError = '$e';
        rethrow;
      }
    }

    final boxes = [
      ZarCashbox(
        id: cash,
        name: 'صندوق اصلی',
        createdAt: day,
        updatedAt: day,
      ),
    ];
    final usd = ZarCurrencyType(
      id: 'cur-usd',
      name: 'دلار',
      code: 'USD',
      createdAt: day,
      updatedAt: day,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-fx-buy'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConfirmedQuickAddSheet(
                      people: [AppPerson(id: 'p1', name: 'مهیار')],
                      preferenceStore: InMemoryQuickEntryPreferenceStore(),
                      cashboxes: boxes,
                      preferredCashboxId: cash,
                      currencies: [usd],
                      initialOperation: 'خرید',
                      initialAsset: 'ارز',
                      initialCurrencyCode: 'USD',
                      initialPersonId: 'p1',
                      enabledTradingAssetLabels: const ['ارز'],
                      onSave: submitDraft,
                    ),
                  ),
                );
              },
              child: const Text('open-buy'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-fx-buy')));
    await tester.pumpAndSettle();
    expect(find.text('عیار'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'مقدار'), '3');
    await tester.enterText(
      find.widgetWithText(TextField, 'نرخ هر واحد ارز (تومان)'),
      '33333',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '100000',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت خرید ارز'));
    await tester.tap(find.text('ثبت خرید ارز'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saveError, isNull, reason: saveError);
    expect(savedDraft, isNotNull);
    expect(savedDraft!.totalToman, '100000');
    expect(
      h.repo.memoryStore.obligations.values.any(
        (o) =>
            o.assetIdentity.key == 'currency:USD' &&
            o.totalConsiderationToman == '100000',
      ),
      isTrue,
    );
    expect(
      h.repo.memoryStore.obligations.values.any(
        (o) => o.totalConsiderationToman == '99999',
      ),
      isFalse,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-fx-sell'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConfirmedQuickAddSheet(
                      people: [AppPerson(id: 'p1', name: 'مهیار')],
                      preferenceStore: InMemoryQuickEntryPreferenceStore(),
                      cashboxes: boxes,
                      preferredCashboxId: cash,
                      currencies: [usd],
                      initialOperation: 'فروش',
                      initialAsset: 'ارز',
                      initialCurrencyCode: 'USD',
                      initialPersonId: 'p1',
                      enabledTradingAssetLabels: const ['ارز'],
                      onSave: submitDraft,
                    ),
                  ),
                );
              },
              child: const Text('open-sell'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-fx-sell')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'مقدار'), '3');
    await tester.enterText(
      find.widgetWithText(TextField, 'نرخ هر واحد ارز (تومان)'),
      '33333',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '100000',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت فروش ارز'));
    await tester.tap(find.text('ثبت فروش ارز'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saveError, isNull, reason: saveError);
    expect(
      h.repo.memoryStore.obligations.values
          .where((o) => o.assetIdentity.key == 'currency:USD')
          .every((o) => o.totalConsiderationToman == '100000'),
      isTrue,
    );

    final quotes = [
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
    ];
    final home = ZarFxProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      quotes: quotes,
      usdOnlyWorkspace: true,
    );
    final cashboxView = ZarFxProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final reports = ZarFxProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      quotes: quotes,
    );
    expect(home.dashboardFa, contains('USD'));
    expect(home.dashboardFa, contains('منبع board'));
    expect(home.dashboardFa, contains(day.toIso8601String()));
    expect(reports.reportsFa, contains('دامنه قطعی'));
    final openPerson = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'p1',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '1',
      amountToman: BigInt.from(100000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      tradeId: 'r3-person-open',
      idempotencyKey: 'r3-person-open',
    );
    expect(openPerson.allowed, isTrue, reason: openPerson.denialFa);
    final personScoped = ZarFxProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'p1',
    );
    expect(personScoped.personFa, isNot(equals('ناموجود')));
    expect(personScoped.personFa, contains('currency:USD'));
    expect(home.scope, ZarAccountingEffectScope.operational);
    expect(cashboxView.scope, ZarAccountingEffectScope.operational);
    expect(personScoped.scope, ZarAccountingEffectScope.operational);
    expect(reports.scope, ZarAccountingEffectScope.confirmed);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ZarHomeWidgetDashboard(
              layout: ZarHomeWidgetRegistry.defaultLayoutFor(
                activities: {ZarBusinessActivity.currencyFx},
                permissions: owner(),
              ),
              values: ZarHomeWidgetValues(fxInventoryFa: home.dashboardFa),
              permissions: owner(),
              activities: {ZarBusinessActivity.currencyFx},
              formatToman: (v) => v.toString(),
              onSaveLayout: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-widget-fx')), findsOneWidget);
    expect(find.textContaining('USD'), findsWidgets);

    final domainRepo = InMemoryZarDomainRepository();
    final store = ZarPhaseA2Store(
      repository: domainRepo,
      bridge: ZarLegacyPresentationBridge(businessId: ws, userId: actor),
    );
    await store.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: CashboxScreen(
          store: store,
          businessId: ws,
          onOpenRecord: (_) {},
          onChanged: () {},
          fxInventoryFa: (_) => cashboxView.inventoryFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cashbox-fx-inventory')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: PersonDetailScreen(
          person: AppPerson(id: 'p1', name: 'مهیار'),
          records: const [],
          personName: (id) => 'مهیار',
          onTapRecord: (_) {},
          onEditPerson: (_) {},
          onArchivePerson: (_) {},
          fxPersonFa: personScoped.personFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-fx-canonical')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-simple'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          fxReportsFa: reports.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: ساده'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('fx-report-canonical')),
      300,
    );
    expect(find.textContaining('فروش خالص ارز'), findsOneWidget);
    final simpleReports = reports.reportsFa;

    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-professional'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.professional,
          permissions: owner(),
          fxReportsFa: reports.reportsFa,
        ),
      ),
    );
    expect(reports.reportsFa, simpleReports);
    expect(reports.managerialMarginToman, home.managerialMarginToman);
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: حرفه‌ای'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('fx-report-canonical')),
      300,
    );
    expect(find.textContaining('فروش خالص ارز'), findsOneWidget);
    h.db.close();
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_jewelry_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_jewelry_production_consumers.dart';
import 'package:flutter_app/application/accounting/zar_jewelry_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/experience/zar_experience_mode_toggle.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent E2-G oracles. Literals are approved contract values.
void main() {
  const ws = 'ws-e2g';
  const actor = 'owner-e2g';
  const cash = 'main';
  const cashB = 'vault';
  final day = DateTime.utc(2026, 12, 26, 10);
  const submission = ZarJewelryQuickAddSubmission();
  final pieceIds = const [
    'P-A',
    'P-B',
    'P-C',
    'P-D',
    'P-E',
    'P-F',
    'P-G',
    'P-H',
    'P-Z',
  ];
  final pieces = [for (final id in pieceIds) ZarAssetIdentity.jewelryPiece(id)];
  final gold750 = ZarAssetIdentity.gold(fineness: '750');
  final silver925 = ZarAssetIdentity.silver(fineness: '925');
  final usd = ZarAssetIdentity.currency('USD');
  final coin = ZarAssetIdentity.coin('emami');

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableJewelryForIsolatedTests();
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

  ZarWorkspaceCapabilities jewelryCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.jewelry},
    tradingAssets: ZarEnabledTradingAssets(
      identities: pieces,
      defaultTradingAssetKey: pieces.first.key,
      displayOrderKeys: [for (final p in pieces) p.key],
    ),
  );

  ZarWorkspaceCapabilities mixedCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.jewelry,
      ZarBusinessActivity.meltedGold,
      ZarBusinessActivity.silver,
      ZarBusinessActivity.currencyFx,
      ZarBusinessActivity.coinsBars,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [...pieces, gold750, silver925, usd, coin],
      defaultTradingAssetKey: pieces.first.key,
      displayOrderKeys: [
        for (final p in pieces) p.key,
        gold750.key,
        silver925.key,
        usd.key,
        coin.key,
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
  boot({ZarWorkspaceCapabilities? caps}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    db.saveIndustryConfig(ws, (caps ?? jewelryCaps()).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash, cashB], actorId: actor);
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
      idempotencyKey: 'e2g-open-cash-$amount',
    );
  }

  Map<String, Object?> pieceAttrs({
    String metal = '1',
    String stone = '0',
    String fineness = '750',
    String box = cash,
    String? serial,
    String? certificate,
  }) => {
    'metalNetGrams': metal,
    'stoneCarats': stone,
    'metalFineness': fineness,
    'cashboxId': box,
    if (serial != null) 'serial': serial,
    if (certificate != null) 'certificate': certificate,
  };

  String owned(
    ZarPersistentAccountingRepository repo,
    String pieceId, {
    String box = cash,
  }) => repo.memoryStore.cashboxQuantity(
    cashboxId: box,
    identity: ZarAssetIdentity.jewelryPiece(pieceId),
    ownershipFilter: ZarOwnershipKind.owned,
  );

  String physical(ZarPersistentAccountingRepository repo, String pieceId) {
    var qty = ZarExactDecimal.parse('0');
    for (final box in const [cash, cashB]) {
      qty = qty.add(
        ZarExactDecimal.parse(
          repo.memoryStore.cashboxQuantity(
            cashboxId: box,
            identity: ZarAssetIdentity.jewelryPiece(pieceId),
          ),
        ),
      );
    }
    return qty.toString();
  }

  BigInt carrying(ZarPersistentAccountingRepository repo, String pieceId) =>
      repo.memoryStore
          .costLayerForAsset('jewelry:piece:$pieceId')
          ?.carryingCostToman ??
      BigInt.zero;

  BigInt totalCarry(ZarPersistentAccountingRepository repo) {
    var sum = BigInt.zero;
    for (final id in pieceIds) {
      final layer = repo.memoryStore.costLayerForAsset('jewelry:piece:$id');
      if (layer == null) continue;
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled ==
          BigInt.zero) {
        continue;
      }
      sum += layer.carryingCostToman;
    }
    return sum;
  }

  BigInt roleBal(ZarPersistentAccountingRepository repo, String role) => repo
      .memoryStore
      .accountBalanceToman(repo.memoryStore.requireRole(role).accountId);

  BigInt cashBal(ZarPersistentAccountingRepository repo) => BigInt.parse(
    repo.memoryStore.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  );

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
    String pieceId,
    ZarObligationDirection dir,
  ) {
    var sum = ZarExactDecimal.parse('0');
    for (final o in repo.memoryStore.obligations.values) {
      if (o.assetIdentity.key != 'jewelry:piece:$pieceId') continue;
      if (o.direction != dir || !o.isOpen) continue;
      if (o.economicKind == ZarObligationEconomicKind.custody) continue;
      sum = sum.add(ZarExactDecimal.parseSigned(o.remainingQuantity));
    }
    return sum.toString();
  }

  int custodyOpen(ZarPersistentAccountingRepository repo) {
    var n = 0;
    for (final o in repo.memoryStore.obligations.values) {
      if (o.economicKind != ZarObligationEconomicKind.custody) continue;
      if (!o.isOpen) continue;
      n += 1;
    }
    return n;
  }

  int eventCount(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.events.length;

  void ackAll(ZarPersistentAccountingRepository repo) {
    for (final id in repo.memoryStore.events.keys) {
      repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
  }

  ZarJewelryFivePathSnapshot snap(
    ZarPersistentAccountingRepository repo, {
    ZarUserPermissionSnapshot? permissions,
    String? cashboxId,
    String? personId,
    List<ZarMarketRateQuote> quotes = const [],
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
  }) => const ZarJewelryFivePathQueries().project(
    accountingRepo: repo,
    permissions: permissions ?? owner(),
    workspaceId: ws,
    actorId: actor,
    cashboxId: cashboxId,
    personId: personId,
    quotes: quotes,
    scope: scope,
    asOf: asOf,
  );

  Future<void> buyPaid({
    required ZarFinancialCommands cmds,
    required String pieceId,
    required BigInt amount,
    required String prefix,
    String personId = 'sup',
    String metal = '1',
    String stone = '0',
    String? serial,
    String? certificate,
    DateTime? at,
  }) async {
    final posted = submission.submitPostedTrade(
      cmds: cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: prefix,
      operation: 'خرید',
      personId: personId,
      pieceId: pieceId,
      metalNetGrams: metal,
      stoneCarats: stone,
      metalFineness: '750',
      agreedTotalToman: amount.toString(),
      previewFallback: amount - BigInt.one,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at ?? day,
      serial: serial,
      certificate: certificate,
      deliveredQuantity: '1',
      settledToman: amount,
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
  }

  Future<void> afterT02(dynamic h) async {
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't02-a',
    );
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: 't02-b',
    );
  }

  Future<({String sellEventId, dynamic h})> afterT03({
    bool collect = false,
  }) async {
    final h = await boot();
    await afterT02(h);
    final sell = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't03-sell',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-B',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '14000000',
      previewFallback: BigInt.from(13999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
      settledToman: collect ? BigInt.from(14000000) : BigInt.zero,
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final sellEventId = h.repo.memoryStore.events.values
        .firstWhere((e) => e.idempotencyKey.contains('t03-sell:delivery'))
        .eventId;
    return (sellEventId: sellEventId, h: h);
  }

  test('E2G-T01 jewelry-only and mixed identity isolation', () async {
    expect(
      () => ZarAssetIdentity.parse('jewelry:sku:lot'),
      throwsFormatException,
    );
    expect(
      () => ZarAssetIdentity.parse('jewelry:P-A'),
      throwsFormatException,
    );
    final jewelryOnly = await boot();
    seedCash(jewelryOnly.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: jewelryOnly.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't01-a',
    );
    await buyPaid(
      cmds: jewelryOnly.cmds,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: 't01-b',
    );
    final only = snap(jewelryOnly.repo);
    expect(only.ownedCount, 2);
    expect(only.dashboardFa.contains('گرم طلا'), isFalse);
    expect(only.pieces.map((p) => p.identityKey), contains('jewelry:piece:P-A'));
    expect(only.pieces.map((p) => p.identityKey), contains('jewelry:piece:P-B'));
    expect(
      jewelryOnly.repo.memoryStore.costLayerForAsset('gold:750'),
      isNull,
    );
    jewelryOnly.db.close();

    final mixed = await boot(caps: mixedCaps());
    seedCash(mixed.writer, BigInt.from(1000000000));
    mixed.writer.postOpeningInventory(
      asset: gold750,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-gold',
    );
    mixed.writer.postOpeningInventory(
      asset: silver925,
      quantity: '10',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-silver',
    );
    mixed.writer.postOpeningInventory(
      asset: usd,
      quantity: '100',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-usd',
    );
    mixed.writer.postOpeningInventory(
      asset: coin,
      quantity: '3',
      carryingCostToman: BigInt.from(9000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't01-coin',
    );
    await buyPaid(
      cmds: mixed.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't01-mix-a',
    );
    expect(
      mixed.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: gold750,
      ),
      '10',
    );
    expect(
      mixed.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: silver925,
      ),
      '10',
    );
    expect(
      mixed.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: usd),
      '100',
    );
    expect(
      mixed.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: coin),
      '3',
    );
    expect(owned(mixed.repo, 'P-A'), '1');
    mixed.db.close();
  });

  test('E2G-T02 paid acquisitions; average 9500000 fails', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't02-a',
    );
    expect(owned(h.repo, 'P-A'), '1');
    expect(carrying(h.repo, 'P-A'), BigInt.from(8000000));
    expect(cashBal(h.repo), BigInt.from(992000000));
    expect(recognizedAp(h.repo), BigInt.zero);
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: 't02-b',
    );
    expect(owned(h.repo, 'P-A'), '1');
    expect(owned(h.repo, 'P-B'), '1');
    expect(carrying(h.repo, 'P-A'), BigInt.from(8000000));
    expect(carrying(h.repo, 'P-B'), BigInt.from(11000000));
    expect(totalCarry(h.repo), BigInt.from(19000000));
    expect(carrying(h.repo, 'P-A'), isNot(BigInt.from(9500000)));
    expect(carrying(h.repo, 'P-B'), isNot(BigInt.from(9500000)));
    expect(cashBal(h.repo), BigInt.from(981000000));
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(recognizedAr(h.repo), BigInt.zero);
    h.db.close();
  });

  test('E2G-T03 SID sale of second piece; 8000000 and 9500000 COGS fail', () async {
    final sold = await afterT03();
    final h = sold.h;
    expect(owned(h.repo, 'P-A'), '1');
    expect(owned(h.repo, 'P-B'), '0');
    expect(carrying(h.repo, 'P-A'), BigInt.from(8000000));
    expect(snap(h.repo).revenueToman, BigInt.from(14000000));
    expect(snap(h.repo).cogsToman, BigInt.from(11000000));
    expect(snap(h.repo).cogsToman, isNot(BigInt.from(8000000)));
    expect(snap(h.repo).cogsToman, isNot(BigInt.from(9500000)));
    expect(snap(h.repo).marginToman, BigInt.from(3000000));
    expect(recognizedAr(h.repo), BigInt.from(14000000));
    expect(cashBal(h.repo), BigInt.from(981000000));
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(14000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.economicKind ==
                    ZarObligationEconomicKind.recognizedReceivable &&
                o.isOpen,
          )
          .obligationId,
      idempotencyKey: 't03-col',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(cashBal(h.repo), BigInt.from(995000000));
    expect(recognizedAr(h.repo), BigInt.zero);
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(carrying(h.repo, 'P-A'), BigInt.from(8000000));
    h.db.close();
  });

  test('E2G-T04 credit agreement isolated', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't04-c',
      operation: 'خرید',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '5000000',
      previewFallback: BigInt.from(4999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    expect(cashBal(h.repo), BigInt.from(1000000000));
    expect(owned(h.repo, 'P-C'), '0');
    expect(totalCarry(h.repo), BigInt.zero);
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(executoryToman(h.repo), BigInt.from(5000000));
    expect(nativeRem(h.repo, 'P-C', ZarObligationDirection.receive), '1');
    expect(
      roleBal(h.repo, ZarAccountSystemRole.supplierAdvances),
      BigInt.zero,
    );
    h.db.close();
  });

  test('E2G-T05 unpaid receipt after T04', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't05-c',
      operation: 'خرید',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '5000000',
      previewFallback: BigInt.from(4999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't05-c-recv',
      operation: 'دریافت',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(owned(h.repo, 'P-C'), '1');
    expect(carrying(h.repo, 'P-C'), BigInt.from(5000000));
    expect(cashBal(h.repo), BigInt.from(1000000000));
    expect(recognizedAp(h.repo), BigInt.from(5000000));
    expect(executoryToman(h.repo), BigInt.zero);
    h.db.close();
  });

  test('E2G-T06 partial payment after T05', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't06-c',
      operation: 'خرید',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '5000000',
      previewFallback: BigInt.from(4999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't06-c-recv',
      operation: 'دریافت',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    final ap = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
          o.isOpen,
    );
    final pay = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-c',
      cashboxId: cash,
      amountToman: BigInt.from(2000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      obligationId: ap.obligationId,
      idempotencyKey: 't06-pay',
    );
    expect(pay.allowed, isTrue, reason: pay.denialFa);
    expect(recognizedAp(h.repo), BigInt.from(3000000));
    expect(carrying(h.repo, 'P-C'), BigInt.from(5000000));
    expect(cashBal(h.repo), BigInt.from(998000000));
    h.db.close();
  });

  test('E2G-T07 fractional piece rejected atomically', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-c',
      asset: ZarAssetIdentity.jewelryPiece('P-C'),
      quantity: '1',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't07-c',
      idempotencyKey: 't07-c',
      catalogPiece: pieceAttrs(),
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final obl = h.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.assetIdentity.key == 'jewelry:piece:P-C' &&
          o.direction == ZarObligationDirection.receive &&
          o.isOpen,
    );
    final before = eventCount(h.repo);
    final cashBefore = cashBal(h.repo);
    final frac = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl.obligationId,
      quantity: '0.5',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      jewelryAttributes: pieceAttrs(),
      idempotencyKey: 't07-frac',
    );
    expect(frac.allowed, isFalse);
    expect(eventCount(h.repo), before);
    expect(owned(h.repo, 'P-C'), '0');
    expect(physical(h.repo, 'P-C'), '0');
    expect(cashBal(h.repo), cashBefore);
    h.db.close();

    final isolated = await boot();
    seedCash(isolated.writer, BigInt.from(1000000000));
    isolated.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-c',
      asset: ZarAssetIdentity.jewelryPiece('P-C'),
      quantity: '1',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 't07-buy',
      idempotencyKey: 't07-buy',
      catalogPiece: pieceAttrs(),
    );
    final obl2 = isolated.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.assetIdentity.key == 'jewelry:piece:P-C' &&
          o.direction == ZarObligationDirection.receive &&
          o.isOpen,
    );
    final before2 = eventCount(isolated.repo);
    final denied = isolated.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: obl2.obligationId,
      quantity: '0.5',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't07-half',
    );
    expect(denied.allowed, isFalse);
    expect(eventCount(isolated.repo), before2);
    expect(owned(isolated.repo, 'P-C'), '0');
    isolated.db.close();
  });

  test('E2G-T08 original-cost full sale return', () async {
    final sold = await afterT03(collect: true);
    final h = sold.h;
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-D',
      amount: BigInt.from(9000000),
      prefix: 't08-d',
      at: day.add(const Duration(hours: 3)),
    );
    expect(cashBal(h.repo), BigInt.from(986000000));
    expect(totalCarry(h.repo), BigInt.from(17000000));
    final ret = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'cust',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت کامل فروش جواهر',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't08-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    expect(owned(h.repo, 'P-B'), '1');
    expect(carrying(h.repo, 'P-B'), BigInt.from(11000000));
    expect(carrying(h.repo, 'P-B'), isNot(BigInt.from(9000000)));
    expect(owned(h.repo, 'P-A'), '1');
    expect(owned(h.repo, 'P-D'), '1');
    expect(totalCarry(h.repo), BigInt.from(28000000));
    expect(snap(h.repo).revenueToman, BigInt.zero);
    expect(snap(h.repo).cogsToman, BigInt.zero);
    expect(snap(h.repo).marginToman, BigInt.zero);
    expect(recognizedAp(h.repo), BigInt.from(14000000));
    expect(cashBal(h.repo), BigInt.from(986000000));
    final refund = h.cmds.postPayment(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(14000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
                o.isOpen,
          )
          .obligationId,
      idempotencyKey: 't08-refund',
    );
    expect(refund.allowed, isTrue, reason: refund.denialFa);
    expect(cashBal(h.repo), BigInt.from(972000000));
    expect(recognizedAp(h.repo), BigInt.zero);
    h.db.close();
  });

  test('E2G-T09 isolated paid purchase return', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't09-a',
    );
    expect(cashBal(h.repo), BigInt.from(992000000));
    final recvId = h.repo.memoryStore.events.values
        .firstWhere((e) => e.idempotencyKey.contains('t09-a:delivery'))
        .eventId;
    final pret = h.cmds.postPurchaseReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: recvId,
      personId: 'sup',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      reason: 'برگشت کامل خرید جواهر',
      assetIdentityKey: 'jewelry:piece:P-A',
      idempotencyKey: 't09-pret',
    );
    expect(pret.allowed, isTrue, reason: pret.denialFa);
    expect(owned(h.repo, 'P-A'), '0');
    expect(totalCarry(h.repo), BigInt.zero);
    expect(recognizedAr(h.repo), BigInt.from(8000000));
    expect(cashBal(h.repo), BigInt.from(992000000));
    expect(snap(h.repo).revenueToman, BigInt.zero);
    expect(snap(h.repo).cogsToman, BigInt.zero);
    expect(snap(h.repo).marginToman, BigInt.zero);
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup',
      cashboxId: cash,
      amountToman: BigInt.from(8000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.economicKind ==
                    ZarObligationEconomicKind.recognizedReceivable &&
                o.isOpen,
          )
          .obligationId,
      idempotencyKey: 't09-col',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(cashBal(h.repo), BigInt.from(1000000000));
    expect(recognizedAr(h.repo), BigInt.zero);
    h.db.close();
  });

  test('E2G-T10 duplicate identity vs exact replay', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't10-a',
    );
    final before = eventCount(h.repo);
    final dup = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't10-dup',
      operation: 'خرید',
      personId: 'sup2',
      pieceId: 'P-A',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '8000000',
      previewFallback: BigInt.from(7999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
      settledToman: BigInt.from(8000000),
    );
    expect(dup.allowed, isFalse);
    expect(eventCount(h.repo), before);
    final replay = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't10-a',
      operation: 'خرید',
      personId: 'sup',
      pieceId: 'P-A',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '8000000',
      previewFallback: BigInt.from(7999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '1',
      settledToman: BigInt.from(8000000),
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(eventCount(h.repo), before);
    h.db.close();
  });

  test('E2G-T11 normalized certificate and serial uniqueness', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-E',
      amount: BigInt.from(7000000),
      prefix: 't11-e',
      certificate: 'CERT-1',
      serial: 'SER 1',
    );
    final before = eventCount(h.repo);
    final collide = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't11-f',
      operation: 'خرید',
      personId: 'sup-f',
      pieceId: 'P-F',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '7000000',
      previewFallback: BigInt.from(6999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      certificate: ' cert-1 ',
      deliveredQuantity: '1',
      settledToman: BigInt.from(7000000),
    );
    expect(collide.allowed, isFalse);
    expect(eventCount(h.repo), before);
    final serialClash = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't11-f2',
      operation: 'خرید',
      personId: 'sup-f',
      pieceId: 'P-F',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '7000000',
      previewFallback: BigInt.from(6999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      serial: 'ser  1',
      deliveredQuantity: '1',
      settledToman: BigInt.from(7000000),
    );
    expect(serialClash.allowed, isFalse);
    expect(eventCount(h.repo), before);
    expect(
      h.repo.memoryStore.jewelryCatalog.lookup('P-E')!.normalizedCertificate,
      'cert-1',
    );
    h.db.close();
  });

  test('E2G-T12 distinct stone and metal; 5.75 forbidden', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-G',
      amount: BigInt.from(6000000),
      prefix: 't12-g',
      metal: '4.5',
      stone: '1.25',
    );
    final row = h.repo.memoryStore.jewelryCatalog.require('P-G');
    expect(row.metalNetGrams, '4.5');
    expect(row.stoneCarats, '1.25');
    expect(snap(h.repo).inventoryFa.contains('4.5'), isTrue);
    expect(snap(h.repo).inventoryFa.contains('1.25'), isTrue);
    expect(snap(h.repo).inventoryFa.contains('5.75'), isFalse);
    h.repo.rehydrateFromSqlite();
    final hydrated = h.repo.memoryStore.jewelryCatalog.require('P-G');
    expect(hydrated.metalNetGrams, '4.5');
    expect(hydrated.stoneCarats, '1.25');
    h.db.close();
  });

  test('E2G-T13 owned versus consigned custody', () async {
    final h = await boot();
    await afterT02(h);
    expect(snap(h.repo).ownedCount, 2);
    expect(totalCarry(h.repo), BigInt.from(19000000));
    final cashBefore = cashBal(h.repo);
    final apBefore = recognizedAp(h.repo);
    final arBefore = recognizedAr(h.repo);
    final revBefore = snap(h.repo).revenueToman;
    final cogsBefore = snap(h.repo).cogsToman;
    final marginBefore = snap(h.repo).marginToman;
    final buyH = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't13-h',
      operation: 'خرید',
      personId: 'person-h',
      pieceId: 'P-H',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '1000000',
      previewFallback: BigInt.from(999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      custody: true,
    );
    expect(buyH.allowed, isTrue, reason: buyH.denialFa);
    final recvH = submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't13-h-recv',
      operation: 'دریافت',
      personId: 'person-h',
      pieceId: 'P-H',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      custody: true,
    );
    expect(recvH.allowed, isTrue, reason: recvH.denialFa);
    expect(snap(h.repo).physicalCount, 3);
    expect(snap(h.repo).ownedCount, 2);
    expect(snap(h.repo).consignedCount, 1);
    expect(physical(h.repo, 'P-A'), '1');
    expect(physical(h.repo, 'P-B'), '1');
    expect(physical(h.repo, 'P-H'), '1');
    expect(custodyOpen(h.repo), 1);
    expect(totalCarry(h.repo), BigInt.from(19000000));
    expect(cashBal(h.repo), cashBefore);
    expect(recognizedAp(h.repo), apBefore);
    expect(recognizedAr(h.repo), arBefore);
    expect(snap(h.repo).revenueToman, revBefore);
    expect(snap(h.repo).cogsToman, cogsBefore);
    expect(snap(h.repo).marginToman, marginBefore);

    final sellH = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't13-sell-h',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-H',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '2000000',
      previewFallback: BigInt.from(1999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      deliveredQuantity: '1',
    );
    expect(sellH.allowed, isFalse);
    final second = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.assetIdentity.key == 'jewelry:piece:P-H' &&
                o.economicKind == ZarObligationEconomicKind.custody,
          )
          .obligationId,
      quantity: '1',
      cashboxId: cashB,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      transferControl: false,
      idempotencyKey: 't13-second',
    );
    expect(second.allowed, isFalse);

    final retH = submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't13-h-ret',
      operation: 'تحویل',
      personId: 'person-h',
      pieceId: 'P-H',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      custody: true,
    );
    expect(retH.allowed, isTrue, reason: retH.denialFa);
    expect(snap(h.repo).physicalCount, 2);
    expect(snap(h.repo).ownedCount, 2);
    expect(snap(h.repo).consignedCount, 0);
    expect(custodyOpen(h.repo), 0);
    expect(totalCarry(h.repo), BigInt.from(19000000));
    expect(cashBal(h.repo), cashBefore);
    h.db.close();
  });

  test('E2G-T14 missing/null/zero cost fail closed; positive proven cost succeeds', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final missing = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-z',
      asset: ZarAssetIdentity.jewelryPiece('P-Z'),
      quantity: '1',
      amountToman: BigInt.zero,
      actorId: actor,
      effectiveAt: day,
      tradeId: 't14-zero',
      idempotencyKey: 't14-zero',
      catalogPiece: pieceAttrs(),
    );
    expect(missing.allowed, isFalse);
    expect(eventCount(h.repo), 1);
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't14-a',
    );
    expect(carrying(h.repo, 'P-A'), BigInt.from(8000000));
    h.db.close();
  });

  test('E2G-T15 restricted readers hide carrying/COGS/margin', () async {
    final sold = await afterT03();
    final open = snap(sold.h.repo);
    expect(open.sensitiveVisible, isTrue);
    expect(open.carryingToman, BigInt.from(8000000));
    expect(open.cogsToman, BigInt.from(11000000));
    final hidden = snap(sold.h.repo, permissions: restricted());
    expect(hidden.sensitiveVisible, isFalse);
    expect(hidden.carryingToman, isNull);
    expect(hidden.cogsToman, isNull);
    expect(hidden.marginToman, isNull);
    expect(hidden.reportsFa.contains('8000000'), isFalse);
    expect(hidden.reportsFa.contains('11000000'), isFalse);
    expect(hidden.reportsFa.contains('3000000'), isFalse);
    sold.h.db.close();
  });

  test('E2G-T16 mixed isolation after jewelry T02/T03', () async {
    final h = await boot(caps: mixedCaps());
    seedCash(h.writer, BigInt.from(1000000000));
    h.writer.postOpeningInventory(
      asset: gold750,
      quantity: '10',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't16-gold',
    );
    h.writer.postOpeningInventory(
      asset: silver925,
      quantity: '10',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't16-silver',
    );
    h.writer.postOpeningInventory(
      asset: usd,
      quantity: '100',
      carryingCostToman: BigInt.from(10000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't16-usd',
    );
    h.writer.postOpeningInventory(
      asset: coin,
      quantity: '3',
      carryingCostToman: BigInt.from(9000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 't16-coin',
    );
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't16-a',
    );
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: 't16-b',
    );
    final sell = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't16-sell',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-B',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '14000000',
      previewFallback: BigInt.from(13999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    expect(
      h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: gold750),
      '10',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
      BigInt.from(10000000),
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: silver925),
      '10',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset('silver:925')!.carryingCostToman,
      BigInt.from(20000000),
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: usd),
      '100',
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: coin),
      '3',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset(coin.key)!.carryingCostToman,
      BigInt.from(9000000),
    );
    h.db.close();
  });

  test('E2G-T17 book versus market; missing quote unavailable', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-A',
      amount: BigInt.from(8000000),
      prefix: 't17-a',
    );
    final journalsBefore = h.repo.memoryStore.journals.length;
    final quoted = snap(
      h.repo,
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'q-pa',
          workspaceId: ws,
          assetIdentity: ZarAssetIdentity.jewelryPiece('P-A'),
          unitPriceToman: BigInt.from(10000000),
          quotedAt: day,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'piece',
          direction: 'sell',
        ),
      ],
    );
    expect(quoted.carryingToman, BigInt.from(8000000));
    expect(quoted.reportsFa.contains('10000000'), isTrue);
    expect(h.repo.memoryStore.journals.length, journalsBefore);
    final missing = snap(h.repo);
    expect(missing.reportsFa.contains('بازار ناموجود'), isTrue);
    expect(missing.carryingToman, BigInt.from(8000000));
    h.db.close();
  });

  test('E2G-T21 advance before control', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final buy = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't21-c',
      operation: 'خرید',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '5000000',
      previewFallback: BigInt.from(4999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      settledToman: BigInt.from(5000000),
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    expect(cashBal(h.repo), BigInt.from(995000000));
    expect(
      roleBal(h.repo, ZarAccountSystemRole.supplierAdvances),
      BigInt.from(5000000),
    );
    expect(totalCarry(h.repo), BigInt.zero);
    expect(owned(h.repo, 'P-C'), '0');
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(nativeRem(h.repo, 'P-C', ZarObligationDirection.receive), '1');
    final recv = submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't21-c-recv',
      operation: 'دریافت',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(carrying(h.repo, 'P-C'), BigInt.from(5000000));
    expect(owned(h.repo, 'P-C'), '1');
    expect(
      roleBal(h.repo, ZarAccountSystemRole.supplierAdvances),
      BigInt.zero,
    );
    expect(recognizedAp(h.repo), BigInt.zero);
    expect(cashBal(h.repo), BigInt.from(995000000));
    h.db.close();
  });

  test('E2G-T22 native settlement and historical cutoff', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't22-c',
      operation: 'خرید',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '5000000',
      previewFallback: BigInt.from(4999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    final recv = submission.submitNativeSettlement(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't22-c-recv',
      operation: 'دریافت',
      personId: 'sup-c',
      pieceId: 'P-C',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(nativeRem(h.repo, 'P-C', ZarObligationDirection.receive), '0');
    expect(
      recv.value!.persianLines.join('\n').contains('0 تومان'),
      isFalse,
    );
    h.db.close();

    final sold = await afterT03();
    ackAll(sold.h.repo);
    final cutoff = day.add(const Duration(hours: 1, minutes: 30));
    final hist = snap(
      sold.h.repo,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: cutoff,
    );
    expect(hist.recognizedAr, BigInt.from(14000000));
    expect(hist.cashToman, BigInt.from(981000000));
    sold.h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(14000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      obligationId: sold.h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.economicKind ==
                    ZarObligationEconomicKind.recognizedReceivable &&
                o.isOpen,
          )
          .obligationId,
      idempotencyKey: 't22-col',
    );
    ackAll(sold.h.repo);
    final stillHist = snap(
      sold.h.repo,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: cutoff,
    );
    expect(stillHist.recognizedAr, BigInt.from(14000000));
    expect(
      snap(sold.h.repo, scope: ZarAccountingEffectScope.confirmed).recognizedAr,
      BigInt.zero,
    );
    sold.h.db.close();
  });

  test('E2G-T23 exact agreed integer consideration; fractional Toman fails', () async {
    expect(
      ZarJewelryQuickAddSubmission.postedTradeToman(
        agreedTotalToman: '14000000',
        previewFallback: BigInt.from(13999999),
      ),
      BigInt.from(14000000),
    );
    expect(
      () => ZarJewelryQuickAddSubmission.postedTradeToman(
        agreedTotalToman: '14000000.5',
        previewFallback: BigInt.from(14000000),
      ),
      throwsFormatException,
    );
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-B',
      amount: BigInt.from(11000000),
      prefix: 't23-b',
    );
    final before = eventCount(h.repo);
    final frac = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't23-frac',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-B',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '14000000.5',
      previewFallback: BigInt.from(14000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
    );
    expect(frac.allowed, isFalse);
    expect(eventCount(h.repo), before);
    final sell = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't23-sell',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-B',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '14000000',
      previewFallback: BigInt.from(13999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    expect(recognizedAr(h.repo), BigInt.from(14000000));
    h.db.close();
  });

  test('E2G-T24 repeated and wrong original linked returns rejected', () async {
    final sold = await afterT03(collect: true);
    final h = sold.h;
    await buyPaid(
      cmds: h.cmds,
      pieceId: 'P-D',
      amount: BigInt.from(9000000),
      prefix: 't24-d',
      at: day.add(const Duration(hours: 3)),
    );
    final ret = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'cust',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 4)),
      reason: 'برگشت کامل',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't24-ret',
    );
    expect(ret.allowed, isTrue, reason: ret.denialFa);
    final before = eventCount(h.repo);
    final repeated = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'cust',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      reason: 'برگشت تکراری',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't24-rep',
    );
    expect(repeated.allowed, isFalse);
    final wrongPiece = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'cust',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      reason: 'قطعه اشتباه',
      assetIdentityKey: 'jewelry:piece:P-A',
      idempotencyKey: 't24-wrong-piece',
    );
    expect(wrongPiece.allowed, isFalse);
    final wrongPerson = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'other',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      reason: 'طرف اشتباه',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't24-wrong-person',
    );
    expect(wrongPerson.allowed, isFalse);
    final wrongBox = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: sold.sellEventId,
      personId: 'cust',
      quantity: '1',
      cashboxId: cashB,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      reason: 'صندوق اشتباه',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't24-wrong-box',
    );
    expect(wrongBox.allowed, isFalse);
    final missing = h.cmds.postSaleReturn(
      permissions: owner(),
      workspaceId: ws,
      originalEventId: 'missing-event',
      personId: 'cust',
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 5)),
      reason: 'بدون اصل',
      assetIdentityKey: 'jewelry:piece:P-B',
      idempotencyKey: 't24-missing',
    );
    expect(missing.allowed, isFalse);
    expect(eventCount(h.repo), before);
    h.db.close();
  });

  test('E2G-T25 GL control 1430/4600/5000/4190; no leakage', () async {
    final h = await boot();
    await afterT02(h);
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryJewelry),
      BigInt.from(19000000),
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryGold),
      BigInt.zero,
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventorySilver),
      BigInt.zero,
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryCoin),
      BigInt.zero,
    );
    expect(cashBal(h.repo), BigInt.from(981000000));
    final sell = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't25-sell',
      operation: 'فروش',
      personId: 'cust',
      pieceId: 'P-B',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '14000000',
      previewFallback: BigInt.from(13999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      deliveredQuantity: '1',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    expect(
      roleBal(h.repo, ZarAccountSystemRole.arControl),
      BigInt.from(14000000),
    );
    expect(
      roleBal(h.repo, ZarAccountSystemRole.revenueJewelry),
      BigInt.from(14000000),
    );
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(11000000));
    expect(
      roleBal(h.repo, ZarAccountSystemRole.inventoryJewelry),
      BigInt.from(8000000),
    );
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.zero);
    h.repo.memoryStore.accounts['acct-4600'] = ZarAccount(
      accountId: 'acct-4600',
      workspaceId: ws,
      code: '4600',
      name: 'فروش طلای جعلی',
      accountType: ZarAccountType.revenue,
      normalBalance: ZarNormalBalance.credit,
      parentAccountId: 'acct-4000',
      controlAccount: false,
      systemRole: ZarAccountSystemRole.revenueJewelry,
      postingAllowed: true,
      active: true,
    );
    final conflict = submission.submitPostedTrade(
      cmds: h.cmds,
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 't25-conflict',
      operation: 'فروش',
      personId: 'cust2',
      pieceId: 'P-A',
      metalNetGrams: '1',
      stoneCarats: '0',
      metalFineness: '750',
      agreedTotalToman: '9000000',
      previewFallback: BigInt.from(8999999),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 2)),
      deliveredQuantity: '1',
    );
    expect(conflict.allowed, isFalse);
    h.db.close();
  });

  test('ACC-22/23/24 consumers, pending collection, cutoff completeness', () async {
    final sold = await afterT03();
    final h = sold.h;
    ackAll(h.repo);
    final home = ZarJewelryProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    final box = ZarJewelryProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final person = ZarJewelryProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'cust',
    );
    final reports = ZarJewelryProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(home.ownedCount, reports.ownedCount);
    expect(home.carryingToman, reports.carryingToman);
    expect(home.revenueToman, reports.revenueToman);
    expect(home.cogsToman, reports.cogsToman);
    expect(home.marginToman, reports.marginToman);
    expect(box.ownedCount, 1);
    expect(person.recognizedAr, BigInt.from(14000000));
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.confirmed).cashToman,
      BigInt.from(981000000),
    );
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.confirmed).recognizedAr,
      BigInt.from(14000000),
    );
    h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: 'cust',
      cashboxId: cash,
      amountToman: BigInt.from(14000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 3)),
      obligationId: h.repo.memoryStore.obligations.values
          .firstWhere(
            (o) =>
                o.economicKind ==
                    ZarObligationEconomicKind.recognizedReceivable &&
                o.isOpen,
          )
          .obligationId,
      idempotencyKey: 'acc23-pending',
    );
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.confirmed).cashToman,
      BigInt.from(981000000),
    );
    expect(
      snap(h.repo, scope: ZarAccountingEffectScope.confirmed).recognizedAr,
      BigInt.from(14000000),
    );
    expect(snap(h.repo).incomplete, isTrue);
    h.db.close();
  });

  test('production shell wires canonical jewelry submission', () {
    final src = File('lib/repository_phase_a2_app_v2.dart').readAsStringSync();
    expect(src.contains('ZarJewelryQuickAddSubmission'), isTrue);
    expect(src.contains('.submitPostedTrade('), isTrue);
    expect(src.contains('.submitNativeSettlement('), isTrue);
    expect(src.contains("draft.asset == 'جواهر'"), isTrue);
    final submissionSrc = File(
      'lib/application/accounting/zar_jewelry_quick_add_submission.dart',
    ).readAsStringSync();
    expect(
      submissionSrc.contains('مبلغ توافق‌شده جواهر باید تومان صحیح باشد.'),
      isTrue,
    );
  });

  testWidgets('jewelry confirmation shows piece identity, qty 1, agreed Toman', (
    tester,
  ) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'علی')],
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            initialOperation: 'خرید',
            initialAsset: 'جواهر',
            initialPersonId: 'p1',
            enabledTradingAssetLabels: const ['جواهر'],
            onSave: (draft) async => saved = draft,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-piece-id')),
      'P-B',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-metal')),
      '4.5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-stone')),
      '1.25',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '14000000',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ثبت خرید جواهر'));
    await tester.tap(find.text('ثبت خرید جواهر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('P-B'), findsWidgets);
    expect(find.textContaining('۱'), findsWidgets);
    expect(find.textContaining('قطعه'), findsWidgets);
    expect(find.textContaining('۱۴٬۰۰۰٬۰۰۰'), findsWidgets);
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.jewelryPieceId, 'P-B');
    expect(saved!.totalToman, '14000000');
  });

  testWidgets('native jewelry settlement confirmation does not fabricate Toman 0', (
    tester,
  ) async {
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'علی')],
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            initialOperation: 'دریافت',
            initialAsset: 'جواهر',
            initialPersonId: 'p1',
            enabledTradingAssetLabels: const ['جواهر'],
            onSave: (draft) async => saved = draft,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-piece-id')),
      'P-C',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-metal')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-jewelry-stone')),
      '0',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ثبت دریافت جواهر'));
    await tester.tap(find.text('ثبت دریافت جواهر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('P-C'), findsWidgets);
    expect(find.textContaining('قطعه'), findsWidgets);
    expect(find.textContaining('۰ تومان'), findsNothing);
    expect(find.textContaining('0 تومان'), findsNothing);
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.jewelryPieceId, 'P-C');
  });

  testWidgets('ACC-22 Simple/Professional jewelry reports stay identical', (
    tester,
  ) async {
    final sold = await afterT03();
    ackAll(sold.h.repo);
    var mode = ZarAccountingUiMode.simple;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              final reports = ZarJewelryProductionConsumers.reports(
                accountingRepo: sold.h.repo,
                permissions: owner(),
                workspaceId: ws,
                actorId: actor,
              );
              return Column(
                children: [
                  ZarExperienceModeToggle(
                    mode: mode,
                    onChanged: (next) => setState(() => mode = next),
                  ),
                  Expanded(
                    child: FinancialReportsHubScreen(
                      store: sold.h.repo.memoryStore,
                      uiMode: mode,
                      permissions: owner(),
                      jewelryReportsFa: reports.reportsFa,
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
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('jewelry-report-canonical')),
      300,
    );
    expect(
      find.byKey(const ValueKey('jewelry-report-canonical')),
      findsOneWidget,
    );
    final simple = ZarJewelryProductionConsumers.reports(
      accountingRepo: sold.h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    await tester.tap(find.text('نمای حرفه‌ای'));
    await tester.pumpAndSettle();
    final after = ZarJewelryProductionConsumers.reports(
      accountingRepo: sold.h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(after.ownedCount, simple.ownedCount);
    expect(after.carryingToman, simple.carryingToman);
    expect(after.revenueToman, simple.revenueToman);
    expect(after.cogsToman, simple.cogsToman);
    expect(after.marginToman, simple.marginToman);
    expect(after.reportsFa, simple.reportsFa);
    final hidden = ZarJewelryProductionConsumers.reports(
      accountingRepo: sold.h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(hidden.reportsFa.contains('8000000'), isFalse);
    expect(hidden.reportsFa.contains('11000000'), isFalse);
    sold.h.db.close();
  });
}

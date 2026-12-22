import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_melted_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_melted_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// C5-R1..R4 review correction witnesses on the application submission and
/// five-path consumer boundary. Independent oracles stay contract literals.
void main() {
  const ws = 'ws-c5-r';
  const actor = 'owner-c5-r';
  const cash = 'main';
  const cashB = 'till-b';
  final day = DateTime.utc(2026, 12, 22, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities meltedCaps({bool mixed = false}) =>
      ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.meltedGold,
          if (mixed) ZarBusinessActivity.manufacturedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.gold(fineness: '750'),
            if (mixed) ZarAssetIdentity.manufacturedPiece('piece-1'),
          ],
          defaultTradingAssetKey: 'gold:750',
          displayOrderKeys: [
            'gold:750',
            if (mixed) 'mgold:piece:piece-1',
          ],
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
  boot({bool mixed = false, List<String> boxes = const [cash]}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    db.saveIndustryConfig(ws, meltedCaps(mixed: mixed).toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: boxes, actorId: actor);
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
      idempotencyKey: 'c5r-open-$amount',
    );
  }

  ZarMeltedFivePathSnapshot dash(
    ZarPersistentAccountingRepository repo, {
    String? cashboxId = cash,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    ZarUserPermissionSnapshot? permissions,
    bool meltedOnly = true,
  }) {
    return const ZarMeltedFivePathQueries().project(
      accountingRepo: repo,
      permissions: permissions ?? owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cashboxId,
      scope: scope,
      asOf: asOf,
      meltedOnlyWorkspace: meltedOnly,
    );
  }

  test('R1 manufactured and silver never enter the melted resolver', () async {
    final h = await boot(mixed: true);
    seedCash(h.writer, BigInt.from(1000000000));
    final mfg = const ZarMeltedQuickAddSubmission().plan(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      opsDocumentId: 'mfg-1',
      operation: 'خرید',
      assetLabel: 'طلای ساخته‌شده',
      currencyCode: null,
      goldFineness: 'piece-1',
      quantityGrams: '1',
      deliveredQuantityGrams: '1',
      totalToman: BigInt.from(1000),
      cashboxId: cash,
      effectiveAt: day,
      tomanRate: '1000',
      goldPriceReferenceFineness: '750',
      goldPriceUnit: 'gram',
    );
    expect(mfg.isMelted, isFalse);
    final silver = const ZarMeltedQuickAddSubmission().plan(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      opsDocumentId: 'ag-1',
      operation: 'خرید',
      assetLabel: 'نقره',
      currencyCode: null,
      goldFineness: '999',
      quantityGrams: '1',
      deliveredQuantityGrams: '1',
      totalToman: BigInt.from(1000),
      cashboxId: cash,
      effectiveAt: day,
      tomanRate: '1000',
      goldPriceReferenceFineness: '999',
      goldPriceUnit: 'gram',
    );
    expect(silver.isMelted, isFalse);
    expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
    h.db.close();
  });

  test(
    'R1 purchase lot is rolled back when compound fails after proposed create',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final plan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'buy-fail',
        operation: 'خرید',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '10',
        deliveredQuantityGrams: '10',
        totalToman: BigInt.from(100000000),
        cashboxId: cash,
        effectiveAt: day,
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
      );
      expect(plan.isMelted, isTrue);
      expect(plan.lotToCreate, isNotNull);
      final posted = h.cmds.postQuickAdd(
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'buy-fail',
        operation: 'خرید',
        assetLabel: 'طلا',
        personId: 'sup-r1',
        amount: '10',
        currencyCode: null,
        goldFineness: '750',
        totalToman: BigInt.from(100000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '10',
        settledToman: BigInt.zero,
        meltedLotId: plan.meltedLotId,
        acceptedQuotation: plan.acceptedQuotation,
        beforePost: () => plan.createLotIfNeeded(h.repo),
        debugFailAt: 'after_lot_before_accounting',
      );
      expect(posted.allowed, isFalse);
      expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
      expect(
        h.repo.memoryStore.events.values.every(
          (e) => e.idempotencyKey.startsWith('c5r-open-'),
        ),
        isTrue,
      );
      h.db.close();
    },
  );

  test('R1 sale requires explicit verified lot; first eligible is not chosen',
      () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-a',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '20',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-b',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '20',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final buyA = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-sale-a',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '20',
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'sale-a',
      idempotencyKey: 'sale-a-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buyA.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'sale-a-bd',
      meltedLotId: 'lot-a',
    );
    final buyB = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-sale-b',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '20',
      amountToman: BigInt.from(200000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      tradeId: 'sale-b',
      idempotencyKey: 'sale-b-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buyB.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '20',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      idempotencyKey: 'sale-b-bd',
      meltedLotId: 'lot-b',
    );
    expect(
      () => const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'sell-silent',
        operation: 'فروش',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '5',
        deliveredQuantityGrams: '5',
        totalToman: BigInt.from(50000000),
        cashboxId: cash,
        effectiveAt: day,
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
      ),
      throwsFormatException,
    );
    final chosen = const ZarMeltedQuickAddSubmission().plan(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      opsDocumentId: 'sell-explicit',
      operation: 'فروش',
      assetLabel: 'طلا',
      currencyCode: null,
      goldFineness: '750',
      quantityGrams: '5',
      deliveredQuantityGrams: '5',
      totalToman: BigInt.from(50000000),
      cashboxId: cash,
      effectiveAt: day,
      tomanRate: '10000000',
      goldPriceReferenceFineness: '750',
      goldPriceUnit: 'gram',
      explicitSaleLotId: 'lot-b',
    );
    expect(chosen.meltedLotId, 'lot-b');
    h.db.close();
  });

  test('R1 successful purchase submission commits lot with the compound',
      () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    final plan = const ZarMeltedQuickAddSubmission().plan(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      opsDocumentId: 'buy-ok',
      operation: 'خرید',
      assetLabel: 'طلا',
      currencyCode: null,
      goldFineness: '750',
      quantityGrams: '10',
      deliveredQuantityGrams: '10',
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      effectiveAt: day,
      tomanRate: '10000000',
      goldPriceReferenceFineness: '750',
      goldPriceUnit: 'gram',
    );
    final posted = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'buy-ok',
      operation: 'خرید',
      assetLabel: 'طلا',
      personId: 'sup-ok',
      amount: '10',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '10',
      settledToman: BigInt.from(100000000),
      meltedLotId: plan.meltedLotId,
      acceptedQuotation: plan.acceptedQuotation,
      beforePost: () => plan.createLotIfNeeded(h.repo),
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    expect(h.db.loadMeltedLotInternal(workspaceId: ws, lotId: 'lot-buy-ok'),
        isNotNull);
    expect(h.repo.meltedLotRemainingGrams('lot-buy-ok'), '10');
    h.db.close();
  });

  test('R2 two cashboxes, cutoff, pending vs confirmed, lots not truncated',
      () async {
    final h = await boot(boxes: const [cash, cashB]);
    seedCash(h.writer, BigInt.from(2000000000));
    h.writer.postContribution(
      cashboxId: cashB,
      amountToman: BigInt.from(1000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'c5r-open-b',
    );
    for (var i = 0; i < 5; i++) {
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-$i',
          economicAssetKey: 'gold:750',
          observationalAlloyGrams: '10',
          declaredFineness: '750',
          ownership: ZarOwnershipKind.owned,
          cashboxId: i == 4 ? cashB : cash,
          actorId: actor,
          createdAt: day,
        ),
        actorId: actor,
        trustedPermissions: owner(),
      );
    }
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-r2',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'r2-b',
      idempotencyKey: 'r2-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      idempotencyKey: 'r2-bd',
      meltedLotId: 'lot-0',
    );
    final before = dash(
      h.repo,
      asOf: day.add(const Duration(minutes: 1)),
      cashboxId: cash,
    );
    expect(
      before.lots.where((l) => l.lotId == 'lot-0').single.remainingGrams,
      '0',
    );
    final after = dash(h.repo, cashboxId: cash);
    expect(after.lots.length, 4);
    expect(
      after.lots.where((l) => l.lotId == 'lot-0').single.remainingGrams,
      '10',
    );
    expect(after.inventoryFa, contains('lot-0'));
    expect(after.inventoryFa, contains('lot-3'));
    expect(after.inventoryFa, isNot(contains('lot-4')));
    final workspaceWide = dash(h.repo, cashboxId: null);
    expect(workspaceWide.lots.length, 5);
    expect(workspaceWide.inventoryFa, contains('lot-4'));
    expect(
      workspaceWide.lots.map((l) => l.lotId).toSet(),
      {'lot-0', 'lot-1', 'lot-2', 'lot-3', 'lot-4'},
    );
    final boxB = dash(h.repo, cashboxId: cashB);
    expect(boxB.lots.single.lotId, 'lot-4');
    expect(after.nativePools.single.locationCarryingLabel, 'ناموجود');
    expect(after.nativePools.single.carryingToman, isNull);
    expect(after.nativePools.single.workspaceCarryingToman, isNotNull);
    expect(after.dashboardFa, isNot(contains('تعهد طلا:')));
    final confirmed = dash(
      h.repo,
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(confirmed.incomplete, isTrue);
    expect(confirmed.reportsFa, contains('گزارش ناقص'));
    expect(confirmed.reportsFa, isNot(contains('گزارش کامل')));
    h.db.close();
  });

  test('R2 restricted member hides sensitive carrying; mixed keeps melted only',
      () async {
    final h = await boot(mixed: true);
    seedCash(h.writer, BigInt.from(1000000000));
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-mix',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '8',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final member = ZarUserPermissionSnapshot.fromMembership(
      userId: actor,
      workspaceId: ws,
      expectedWorkspaceId: ws,
      role: 'member',
      isActiveMember: true,
    );
    expect(member.canViewProfessionalReports, isFalse);
    expect(member.canViewSensitiveFinancial, isTrue);
    final mixed = dash(h.repo, meltedOnly: false, permissions: member);
    expect(mixed.lots.single.lotId, 'lot-mix');
    expect(
      mixed.nativePools.every((p) => p.assetIdentityKey.startsWith('gold:')),
      isTrue,
    );
    expect(mixed.capitalVisible, isTrue);
    final restricted = ZarUserPermissionSnapshot(
      userId: actor,
      workspaceId: ws,
      role: 'member',
      canPostManualJournal: false,
      canManageMembers: false,
      canViewSensitiveFinancial: false,
      canViewProfessionalReports: false,
    );
    final hidden = dash(h.repo, permissions: restricted);
    expect(hidden.available, isTrue);
    expect(hidden.capitalVisible, isFalse);
    expect(hidden.profitAndLossToman, isNull);
    expect(hidden.lots.single.lotId, 'lot-mix');
    expect(hidden.reportsFa, isNot(contains('سود تحقق‌یافته')));
    expect(
      hidden.nativePools.every(
        (p) => p.carryingToman == null && p.workspaceCarryingToman == null,
      ),
      isTrue,
    );
    final denied = dash(
      h.repo,
      permissions: ZarUserPermissionSnapshot.denied(actor),
    );
    expect(denied.available, isFalse);
    h.db.close();
  });

  testWidgets('R4 Simple/Professional hub and ACC-22 identical-scope consumers',
      (tester) async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-mode',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '12',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-mode',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '12',
      amountToman: BigInt.from(120000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'mode-b',
      idempotencyKey: 'mode-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '12',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'mode-bd',
      meltedLotId: 'lot-mode',
    );
    const scope = ZarAccountingEffectScope.operational;
    final snap = dash(h.repo, scope: scope);
    expect(snap.ownedByFineness['750'], '12');
    expect(snap.inventoryFa, contains('lot-mode'));
    expect(snap.reportsFa, contains('موجودی طلا 12g'));
    expect(snap.dashboardFa, contains('12g 750'));

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-simple'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          meltedReportsFa: snap.reportsFa,
        ),
      ),
    );
    expect(find.text('حالت نمایش: ساده'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('melted-report-canonical')),
      300,
    );
    expect(find.textContaining('موجودی طلا 12g'), findsOneWidget);

    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-professional'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.professional,
          permissions: owner(),
          meltedReportsFa: snap.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: حرفه‌ای'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('melted-report-canonical')),
      300,
    );
    expect(find.textContaining('موجودی طلا 12g'), findsOneWidget);
    h.db.close();
  });

  test('R1 quotation mismatch and unauthorized purchase freeze lots', () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    expect(
      () => const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'buy-mismatch',
        operation: 'خرید',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '10',
        deliveredQuantityGrams: '10',
        totalToman: BigInt.from(1),
        cashboxId: cash,
        effectiveAt: day,
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
      ),
      throwsFormatException,
    );
    expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
    final denied = h.cmds.postQuickAdd(
      permissions: ZarUserPermissionSnapshot.denied(actor),
      workspaceId: ws,
      opsDocumentId: 'buy-denied',
      operation: 'خرید',
      assetLabel: 'طلا',
      personId: 'sup-denied',
      amount: '10',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.from(100000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '10',
      settledToman: BigInt.zero,
    );
    expect(denied.allowed, isFalse);
    expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
    expect(
      h.repo.memoryStore.events.values.every(
        (e) => e.idempotencyKey.startsWith('c5r-open-'),
      ),
      isTrue,
    );
    h.db.close();
  });

  test('R2 pending vs confirmed remaining and degraded evidence stay incomplete',
      () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-pend',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '10',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-pend',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10',
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'pend-b',
      idempotencyKey: 'pend-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '10',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'pend-bd',
      meltedLotId: 'lot-pend',
    );
    final operational = dash(h.repo, scope: ZarAccountingEffectScope.operational);
    final confirmed = dash(h.repo, scope: ZarAccountingEffectScope.confirmed);
    expect(operational.lots.single.remainingGrams, '10');
    expect(confirmed.lots.single.remainingGrams, '0');
    expect(operational.incomplete, isTrue);
    expect(confirmed.incomplete, isTrue);
    expect(confirmed.reportsFa, isNot(contains('گزارش کامل')));
    for (final e in h.repo.memoryStore.events.values) {
      h.db.markEventSyncStatus(
        e.eventId,
        ZarAccountingLedgerStore.syncConflict,
      );
    }
    h.repo.rehydrateFromSqlite();
    final degraded = dash(h.repo);
    expect(degraded.incomplete, isTrue);
    expect(degraded.reportsFa, contains('گزارش ناقص'));
    expect(degraded.reportsFa, isNot(contains('گزارش کامل')));
    h.db.close();
  });

  test('R2 ACC-22 identical-scope consumers share dashboard/inventory/reports',
      () async {
    final h = await boot();
    seedCash(h.writer, BigInt.from(1000000000));
    h.lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: 'lot-acc22',
        economicAssetKey: 'gold:750',
        observationalAlloyGrams: '12',
        declaredFineness: '750',
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(),
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'sup-acc22',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '12',
      amountToman: BigInt.from(120000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'acc22r',
      idempotencyKey: 'acc22r-ba',
    );
    h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: buy.value!.obligationsCreated
          .firstWhere((o) => o.assetIdentity.key == 'gold:750')
          .obligationId,
      quantity: '12',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'acc22r-bd',
      meltedLotId: 'lot-acc22',
    );
    const scope = ZarAccountingEffectScope.operational;
    final first = dash(h.repo, scope: scope);
    final second = const ZarMeltedFivePathQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      scope: scope,
      meltedOnlyWorkspace: true,
    );
    expect(first.ownedByFineness, second.ownedByFineness);
    expect(first.dashboardFa, second.dashboardFa);
    expect(first.inventoryFa, second.inventoryFa);
    expect(first.reportsFa, second.reportsFa);
    expect(first.goldObligations.length, second.goldObligations.length);
    h.db.close();
  });

  test('R3 signed decimal movement identity uses exact signed comparison', () {
    expect(ZarObligationScope.quantitiesEqual('-10', '-10.0'), isTrue);
    expect(ZarObligationScope.quantitiesEqual('-10', '10'), isFalse);
    expect(ZarObligationScope.quantitiesEqual('10', '-10'), isFalse);
    expect(ZarObligationScope.quantitiesEqual('0', '-0'), isTrue);
  });

  test('R1 shell submission boundary no longer pre-commits lots', () {
    final src = File('lib/repository_phase_a2_app_v2.dart').readAsStringSync();
    expect(src.contains('_resolveQuickAddMeltedLotId'), isFalse);
    expect(src.contains('ZarMeltedQuickAddSubmission'), isTrue);
    expect(src.contains('beforePost:'), isTrue);
    expect(src.contains('acceptedQuotation:'), isTrue);
    expect(src.contains('ZarMeltedFivePathQueries'), isTrue);
    expect(src.contains('meltedReportsFa:'), isTrue);
    expect(src.contains('meltedInventoryFa:'), isTrue);
  });

  testWidgets('R1/R4 sale harness requires explicit lot id field', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmedQuickAddSheet(
            people: [AppPerson(id: 'p1', name: 'مهیار')],
            preferenceStore: InMemoryQuickEntryPreferenceStore(),
            initialOperation: 'فروش',
            initialAsset: 'طلا',
            initialGoldFineness: '750',
            onSave: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quick-add-melted-lot-id')), findsOneWidget);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_melted_five_path_queries.dart';
import 'package:flutter_app/application/accounting/zar_melted_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_cashbox.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/home/zar_home_widget_dashboard.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';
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
            ZarAssetIdentity.gold(fineness: '740'),
            if (mixed) ZarAssetIdentity.manufacturedPiece('piece-1'),
          ],
          defaultTradingAssetKey: 'gold:750',
          displayOrderKeys: [
            'gold:750',
            'gold:740',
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

  ZarCloudOfflineRepository classifyCloud({
    required ZarAccountingSqlite db,
    required ZarPersistentAccountingRepository repo,
    required String workspaceId,
  }) {
    final client = ZarPocketBaseClient(
      baseUrl: 'http://127.0.0.1:9',
      requireHttps: false,
    );
    return ZarCloudOfflineRepository(
      remote: ZarPocketBaseRepository(
        client: client,
        workspaceId: workspaceId,
        businessId: workspaceId,
      ),
      local: ZarLocalRepository(db.local!),
      outbox: ZarSyncOutbox(db.local!),
      accounting: db,
      onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
    );
  }

  void expectHoldAgree({
    required ZarAccountingSqlite db,
    required ZarCloudOfflineRepository cloud,
    required String workspaceId,
    required String eventId,
    required String economicType,
    required bool held,
  }) {
    expect(db.eventIsC4Held(workspaceId: workspaceId, eventId: eventId), held);
    expect(
      cloud.debugIsC4HeldAccountingCommand(
        command: {'economicType': economicType},
        eventId: eventId,
      ),
      held,
    );
  }

  Map eventRow(Map backup, String idempotencyKey) =>
      ((backup['events'] as Map)['rows'] as List).cast<Map>().firstWhere(
        (r) => r['idempotency_key'] == idempotencyKey,
      );

  String tomanRemain(ZarPersistentAccountingRepository repo, String personId) {
    for (final o in repo.memoryStore.obligations.values) {
      if (o.personId != personId) continue;
      if (o.assetIdentity.key != 'currency:TOMAN') continue;
      if (!o.isOpen) continue;
      return o.remainingQuantity;
    }
    return '0';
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

  test(
    'R1 sale requires explicit verified lot; first eligible is not chosen',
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
    },
  );

  test(
    'R1 successful purchase submission commits lot with the compound',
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
      expect(
        h.db.loadMeltedLotInternal(workspaceId: ws, lotId: 'lot-buy-ok'),
        isNotNull,
      );
      expect(h.repo.meltedLotRemainingGrams('lot-buy-ok'), '10');
      h.db.close();
    },
  );

  test(
    'R2 two cashboxes, cutoff, pending vs confirmed, lots not truncated',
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
      expect(workspaceWide.lots.map((l) => l.lotId).toSet(), {
        'lot-0',
        'lot-1',
        'lot-2',
        'lot-3',
        'lot-4',
      });
      final boxB = dash(h.repo, cashboxId: cashB);
      expect(boxB.lots.single.lotId, 'lot-4');
      expect(after.nativePools.single.locationCarryingLabel, 'ناموجود');
      expect(after.nativePools.single.carryingToman, isNull);
      expect(after.nativePools.single.workspaceCarryingToman, isNotNull);
      expect(after.dashboardFa, isNot(contains('تعهد طلا:')));
      final confirmed = dash(h.repo, scope: ZarAccountingEffectScope.confirmed);
      expect(confirmed.incomplete, isTrue);
      expect(confirmed.reportsFa, contains('گزارش ناقص'));
      expect(confirmed.reportsFa, isNot(contains('گزارش کامل')));
      h.db.close();
    },
  );

  test(
    'R2 restricted member hides sensitive carrying; mixed keeps melted only',
    () async {
      final h = await boot(mixed: true);
      seedCash(h.writer, BigInt.from(2000000000));
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-mix',
          economicAssetKey: 'gold:750',
          observationalAlloyGrams: '100',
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
        personId: 'sup-mix',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'mix-b',
        idempotencyKey: 'mix-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '100',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'mix-bd',
        meltedLotId: 'lot-mix',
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
      expect(mixed.ownedByFineness['750'], '100');
      expect(
        mixed.nativePools.single.workspaceCarryingToman,
        BigInt.from(1000000000),
      );
      expect(
        mixed.nativePools.every((p) => p.assetIdentityKey.startsWith('gold:')),
        isTrue,
      );
      expect(mixed.capitalVisible, isTrue);
      expect(mixed.dashboardFa, contains('سود فضای کاری'));
      expect(mixed.reportsFa, contains('سود تحقق‌یافته فضای کاری'));
      expect(mixed.dashboardFa, contains('deliver'));
      expect(mixed.tomanObligations, isNotEmpty);
      expect(
        mixed.tomanObligations.every((o) => o.direction.name.isNotEmpty),
        isTrue,
      );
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
      expect(hidden.inventoryGoldGlToman, isNull);
      expect(hidden.meltedCarryingToman, isNull);
      expect(hidden.glAvailable, isFalse);
      expect(hidden.lots.single.lotId, 'lot-mix');
      expect(hidden.ownedByFineness['750'], '100');
      expect(hidden.reportsFa, isNot(contains('سود تحقق‌یافته')));
      expect(hidden.reportsFa, isNot(contains('بهای فضای کاری')));
      expect(hidden.reportsFa, isNot(contains('بهای محل')));
      expect(hidden.reportsFa, isNot(contains('دفترکل فضای کاری')));
      expect(hidden.dashboardFa, isNot(contains('سود')));
      expect(
        hidden.nativePools.every(
          (p) =>
              p.carryingToman == null &&
              p.workspaceCarryingToman == null &&
              p.wacToman == null &&
              p.marketValueToman == null,
        ),
        isTrue,
      );
      final historical = dash(h.repo, asOf: day);
      expect(historical.ownedByFineness['750'], isNull);
      expect(historical.inventoryGoldGlToman, isNot(BigInt.from(1000000000)));
      expect(
        historical.reportsFa.contains('تطبیق دفترکل: ناموجود') ||
            historical.inventoryGoldGlToman == BigInt.zero,
        isTrue,
      );
      final current = dash(h.repo);
      expect(current.inventoryGoldGlToman, BigInt.from(1000000000));
      expect(current.reportsFa, contains('دفترکل فضای کاری 1000000000'));
      final denied = dash(
        h.repo,
        permissions: ZarUserPermissionSnapshot.denied(actor),
      );
      expect(denied.available, isFalse);
      h.db.close();
    },
  );

  testWidgets(
    'R4 Simple/Professional hub and ACC-22 identical-scope consumers',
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
    },
  );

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

  test(
    'R2 pending vs confirmed remaining and degraded evidence stay incomplete',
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
      final operational = dash(
        h.repo,
        scope: ZarAccountingEffectScope.operational,
      );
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
    },
  );

  test('R3 signed decimal movement identity uses exact signed comparison', () {
    expect(ZarObligationScope.quantitiesEqual('-10', '-10.0'), isTrue);
    expect(ZarObligationScope.quantitiesEqual('-10', '10'), isFalse);
    expect(ZarObligationScope.quantitiesEqual('10', '-10'), isFalse);
    expect(ZarObligationScope.quantitiesEqual('0', '-0'), isTrue);
  });

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submitPlan({
    required dynamic h,
    required ZarMeltedQuickAddPlan plan,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String amount,
    required String goldFineness,
    required BigInt totalToman,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
  }) {
    return h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'طلا',
      personId: personId,
      amount: amount,
      currencyCode: null,
      goldFineness: goldFineness,
      totalToman: totalToman,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman ?? BigInt.zero,
      meltedLotId: plan.meltedLotId,
      acceptedQuotation: plan.acceptedQuotation,
      beforePost: () => plan.createLotIfNeeded(h.repo),
    );
  }

  test(
    'R1 Q7 negotiated consideration posts 295000000 with explanation',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'qa-quote-q7-sub',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'quick-add-preview',
        quotedAt: day,
      );
      expect(preview.previewConsiderationToman, BigInt.from(296000000));
      expect(
        () => const ZarMeltedQuickAddSubmission().plan(
          accountingRepo: h.repo,
          permissions: owner(),
          workspaceId: ws,
          actorId: actor,
          opsDocumentId: 'q7-miss',
          operation: 'خرید',
          assetLabel: 'طلا',
          currencyCode: null,
          goldFineness: '740',
          quantityGrams: '100',
          deliveredQuantityGrams: '100',
          totalToman: BigInt.from(295000000),
          cashboxId: cash,
          effectiveAt: day,
          tomanRate: '3000000',
          goldPriceReferenceFineness: '750',
          goldPriceUnit: 'gram',
        ),
        throwsFormatException,
      );
      expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
      expect(
        h.repo.memoryStore.events.values.every(
          (e) => e.idempotencyKey.startsWith('c5r-open-'),
        ),
        isTrue,
      );
      final plan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'q7-sub',
        operation: 'خرید',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '740',
        quantityGrams: '100',
        deliveredQuantityGrams: '100',
        totalToman: BigInt.from(295000000),
        cashboxId: cash,
        effectiveAt: day,
        tomanRate: '3000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
        negotiationNote: 'مذاکره حضوری',
      );
      expect(
        plan.acceptedQuotation!.previewConsiderationToman,
        BigInt.from(296000000),
      );
      expect(
        plan.acceptedQuotation!.agreedConsiderationToman,
        BigInt.from(295000000),
      );
      final posted = submitPlan(
        h: h,
        plan: plan,
        opsDocumentId: 'q7-sub',
        operation: 'خرید',
        personId: 'sup-q7',
        amount: '100',
        goldFineness: '740',
        totalToman: BigInt.from(295000000),
        effectiveAt: day,
        deliveredQuantity: '100',
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      expect(
        h.repo.memoryStore.obligations.values.any(
          (o) =>
              o.assetIdentity.key == 'currency:TOMAN' &&
              o.originalQuantity == '295000000',
        ),
        isTrue,
      );
      expect(
        h.repo.memoryStore.obligations.values.any(
          (o) => o.originalQuantity == '296000000',
        ),
        isFalse,
      );
      h.db.close();
    },
  );

  test(
    'R1 full-depletion sale exact replay succeeds; changed payload conflicts',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(2000000000));
      final buyPlan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'buy-full',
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
      final bought = submitPlan(
        h: h,
        plan: buyPlan,
        opsDocumentId: 'buy-full',
        operation: 'خرید',
        personId: 'sup-full',
        amount: '10',
        goldFineness: '750',
        totalToman: BigInt.from(100000000),
        effectiveAt: day,
        deliveredQuantity: '10',
      );
      expect(bought.allowed, isTrue, reason: bought.denialFa);
      expect(h.repo.meltedLotRemainingGrams('lot-buy-full'), '10');
      final salePlan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '10',
        deliveredQuantityGrams: '10',
        totalToman: BigInt.from(100000000),
        cashboxId: cash,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
        explicitSaleLotId: 'lot-buy-full',
      );
      final sold = submitPlan(
        h: h,
        plan: salePlan,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        personId: 'cust-full',
        amount: '10',
        goldFineness: '750',
        totalToman: BigInt.from(100000000),
        effectiveAt: day.add(const Duration(minutes: 1)),
        deliveredQuantity: '10',
      );
      expect(sold.allowed, isTrue, reason: sold.denialFa);
      expect(h.repo.meltedLotRemainingGrams('lot-buy-full'), '0');
      final events = h.repo.memoryStore.events.length;
      final replayPlan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '10',
        deliveredQuantityGrams: '10',
        totalToman: BigInt.from(100000000),
        cashboxId: cash,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
        explicitSaleLotId: 'lot-buy-full',
      );
      final replay = submitPlan(
        h: h,
        plan: replayPlan,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        personId: 'cust-full',
        amount: '10',
        goldFineness: '750',
        totalToman: BigInt.from(100000000),
        effectiveAt: day.add(const Duration(minutes: 1)),
        deliveredQuantity: '10',
      );
      expect(replay.allowed, isTrue, reason: replay.denialFa);
      expect(h.repo.memoryStore.events.length, events);
      expect(h.repo.meltedLotRemainingGrams('lot-buy-full'), '0');
      expect(
        () => const ZarMeltedQuickAddSubmission().plan(
          accountingRepo: h.repo,
          permissions: owner(),
          workspaceId: ws,
          actorId: actor,
          opsDocumentId: 'sale-full',
          operation: 'فروش',
          assetLabel: 'طلا',
          currencyCode: null,
          goldFineness: '750',
          quantityGrams: '10',
          deliveredQuantityGrams: '10',
          totalToman: BigInt.from(99000000),
          cashboxId: cash,
          effectiveAt: day.add(const Duration(minutes: 1)),
          tomanRate: '10000000',
          goldPriceReferenceFineness: '750',
          goldPriceUnit: 'gram',
          explicitSaleLotId: 'lot-buy-full',
          negotiationNote: 'تغییر مبلغ',
        ),
        returnsNormally,
      );
      final conflictPlan = const ZarMeltedQuickAddSubmission().plan(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        assetLabel: 'طلا',
        currencyCode: null,
        goldFineness: '750',
        quantityGrams: '10',
        deliveredQuantityGrams: '10',
        totalToman: BigInt.from(99000000),
        cashboxId: cash,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tomanRate: '10000000',
        goldPriceReferenceFineness: '750',
        goldPriceUnit: 'gram',
        explicitSaleLotId: 'lot-buy-full',
        negotiationNote: 'تغییر مبلغ',
      );
      final conflict = submitPlan(
        h: h,
        plan: conflictPlan,
        opsDocumentId: 'sale-full',
        operation: 'فروش',
        personId: 'cust-full',
        amount: '10',
        goldFineness: '750',
        totalToman: BigInt.from(99000000),
        effectiveAt: day.add(const Duration(minutes: 1)),
        deliveredQuantity: '10',
      );
      expect(conflict.allowed, isFalse);
      expect(h.repo.memoryStore.events.length, events);
      expect(
        () => const ZarMeltedQuickAddSubmission().plan(
          accountingRepo: h.repo,
          permissions: owner(),
          workspaceId: ws,
          actorId: actor,
          opsDocumentId: 'sale-short',
          operation: 'فروش',
          assetLabel: 'طلا',
          currencyCode: null,
          goldFineness: '750',
          quantityGrams: '10',
          deliveredQuantityGrams: '10',
          totalToman: BigInt.from(100000000),
          cashboxId: cash,
          effectiveAt: day.add(const Duration(minutes: 2)),
          tomanRate: '10000000',
          goldPriceReferenceFineness: '750',
          goldPriceUnit: 'gram',
          explicitSaleLotId: 'lot-buy-full',
        ),
        throwsFormatException,
      );
      expect(h.repo.memoryStore.events.length, events);
      h.db.close();
    },
  );

  Map<String, Object?> snapshotOf(
    Map<String, Object?> backup, {
    bool remap = false,
    bool remintObligationPayloads = false,
  }) {
    String mid(String id) => remap ? 'srv-$id' : id;
    final events = ((backup['events'] as Map)['rows'] as List);
    final movements = ((backup['movements'] as Map)['rows'] as List);
    final journals = ((backup['journals'] as Map)['rows'] as List);
    final lines = ((backup['lines'] as Map)['rows'] as List);
    final obligations = ((backup['obligations'] as Map)['rows'] as List);
    final fulfilments = ((backup['fulfilments'] as Map)['rows'] as List);
    return {
      'workspaceId': ws,
      'complete': true,
      'events': [
        for (final raw in events)
          {
            'id': mid((raw as Map)['event_id'] as String),
            'idempotencyKey': raw['idempotency_key'],
            'payloadFingerprint': () {
              final payload = Map<String, Object?>.from(
                jsonDecode(raw['payload_json'] as String) as Map,
              );
              if (remintObligationPayloads) {
                final obl = '${payload['obligationId'] ?? ''}'.trim();
                if (obl.isNotEmpty) payload['obligationId'] = mid(obl);
                final original = '${payload['originalEventId'] ?? ''}'.trim();
                if (original.isNotEmpty) {
                  payload['originalEventId'] = mid(original);
                }
                return ZarCanonicalAccountingCommand.fingerprint(
                  workspaceId: ws,
                  economicType: ZarSettlementEconomicType.values.byName(
                    raw['economic_type'] as String,
                  ),
                  effectiveAt: DateTime.parse('${raw['effective_at']}').toUtc(),
                  payload: payload,
                );
              }
              return raw['payload_fingerprint'];
            }(),
            'data': {
              'economicType': raw['economic_type'],
              'effectiveAt': raw['effective_at'],
              'createdAt': raw['created_at'],
              'actorId': raw['actor_id'],
              'payload': () {
                final payload = Map<String, Object?>.from(
                  jsonDecode(raw['payload_json'] as String) as Map,
                );
                if (remintObligationPayloads) {
                  final obl = '${payload['obligationId'] ?? ''}'.trim();
                  if (obl.isNotEmpty) payload['obligationId'] = mid(obl);
                  final original = '${payload['originalEventId'] ?? ''}'.trim();
                  if (original.isNotEmpty) {
                    payload['originalEventId'] = mid(original);
                  }
                }
                return payload;
              }(),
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
              'obligationId': mid(raw['obligation_id'] as String),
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
      'fulfilments': [
        for (final raw in fulfilments)
          {
            'id': mid((raw as Map)['fulfilment_id'] as String),
            'data': {
              ...Map<String, Object?>.from(
                jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
              ),
              'obligationId': mid(raw['obligation_id'] as String),
              'eventId': mid(raw['event_id'] as String),
              'quantity': raw['quantity'],
              'at': raw['at'],
            },
          },
      ],
      'receipts': const [],
      'costBasis': const [],
      'accounts': const [],
      'periods': const [],
      'policies': const [],
      'audits': const [],
    };
  }

  test(
    'R3 altered effectiveAt with original fingerprint is rejected and frozen',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-id',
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
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-id',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'id-b',
        idempotencyKey: 'id-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'id-bd',
        meltedLotId: 'lot-id',
      );
      final before = h.db.exportBackup(ws);
      final snap = snapshotOf(before);
      final events = snap['events'] as List;
      for (var i = 0; i < events.length; i++) {
        final row = Map<String, Object?>.from(events[i] as Map);
        if (row['idempotencyKey'] != 'id-bd') continue;
        final data = Map<String, Object?>.from(row['data'] as Map);
        data['effectiveAt'] = day
            .add(const Duration(minutes: 9))
            .toUtc()
            .toIso8601String();
        row['data'] = data;
        events[i] = row;
      }
      expect(
        () => h.db.applyServerAccountingSnapshot(snap, workspaceId: ws),
        throwsFormatException,
      );
      expect(h.db.exportBackup(ws), before);
      expect(h.repo.meltedLotRemainingGrams('lot-id'), '8');

      final forged = snapshotOf(before);
      final forgedEvents = forged['events'] as List;
      for (var i = 0; i < forgedEvents.length; i++) {
        final row = Map<String, Object?>.from(forgedEvents[i] as Map);
        if (row['idempotencyKey'] != 'id-bd') continue;
        row['payloadFingerprint'] = '0' * 64;
        forgedEvents[i] = row;
      }
      expect(
        () => h.db.applyServerAccountingSnapshot(forged, workspaceId: ws),
        throwsFormatException,
      );
      expect(h.db.exportBackup(ws), before);
      h.db.close();
    },
  );

  test(
    'R3 obligation-ID remap rejects changed non-reference payload facts',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-rm',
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
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-rm',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'rm-b',
        idempotencyKey: 'rm-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'rm-bd',
        meltedLotId: 'lot-rm',
      );
      final before = h.db.exportBackup(ws);
      final snap = snapshotOf(
        before,
        remap: true,
        remintObligationPayloads: true,
      );
      final events = snap['events'] as List;
      for (var i = 0; i < events.length; i++) {
        final row = Map<String, Object?>.from(events[i] as Map);
        if (row['idempotencyKey'] != 'rm-bd') continue;
        final data = Map<String, Object?>.from(row['data'] as Map);
        final payload = Map<String, Object?>.from(data['payload'] as Map);
        payload['quantity'] = '7';
        data['payload'] = payload;
        data['effectiveAt'] = data['effectiveAt'];
        row['data'] = data;
        row['payloadFingerprint'] = ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.delivery,
          effectiveAt: DateTime.parse('${data['effectiveAt']}').toUtc(),
          payload: payload,
        );
        events[i] = row;
      }
      expect(
        () => h.db.applyServerAccountingSnapshot(snap, workspaceId: ws),
        throwsFormatException,
      );
      expect(h.db.exportBackup(ws), before);
      h.db.close();
    },
  );

  test(
    'R3a reminted bound delivery rejects unknown payload obligationId',
    () async {
      final h = await boot();
      seedCash(h.writer, BigInt.from(1000000000));
      h.lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-r3a',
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
      final buy = h.cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-r3a',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'r3a-b',
        idempotencyKey: 'r3a-ba',
      );
      h.cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'r3a-bd',
        meltedLotId: 'lot-r3a',
      );
      final before = h.db.exportBackup(ws);
      expect(((before['fulfilments'] as Map)['rows'] as List), isNotEmpty);
      final valid = snapshotOf(
        before,
        remap: true,
        remintObligationPayloads: true,
      );
      final poisoned = snapshotOf(
        before,
        remap: true,
        remintObligationPayloads: true,
      );
      final events = poisoned['events'] as List;
      for (var i = 0; i < events.length; i++) {
        final row = Map<String, Object?>.from(events[i] as Map);
        if (row['idempotencyKey'] != 'r3a-bd') continue;
        final data = Map<String, Object?>.from(row['data'] as Map);
        final payload = Map<String, Object?>.from(data['payload'] as Map);
        payload['obligationId'] = 'missing-obligation-r3a';
        data['payload'] = payload;
        row['data'] = data;
        row['payloadFingerprint'] = ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.delivery,
          effectiveAt: DateTime.parse('${data['effectiveAt']}').toUtc(),
          payload: payload,
        );
        events[i] = row;
      }
      expect(
        () => h.db.applyServerAccountingSnapshot(poisoned, workspaceId: ws),
        throwsFormatException,
      );
      expect(h.db.exportBackup(ws), before);
      expect(h.repo.meltedLotRemainingGrams('lot-r3a'), '8');
      h.db.applyServerAccountingSnapshot(valid, workspaceId: ws);
      h.repo.rehydrateFromSqlite();
      expect(h.repo.meltedLotRemainingGrams('lot-r3a'), '8');
      expect(
        h.db.loadMeltedLotBindings(ws).single.eventId.startsWith('srv-'),
        isTrue,
      );
      h.db.close();
    },
  );

  test(
    'R3b clean non-C4 linked-trade settlements remap and stay acknowledged',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c5-r3b-clean-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}${Platform.pathSeparator}acct.db';
      var db = await ZarAccountingSqlite.openUnifiedFile(path);
      db.saveIndustryConfig(ws, meltedCaps().toMap());
      var repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      var writer = ZarCanonicalLiveWriter(repo);
      var cmds = ZarFinancialCommands(
        writer: writer,
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: (id) {
            final raw = db.loadIndustryConfig(id);
            if (raw == null) return null;
            return ZarWorkspaceCapabilities.fromMap(raw);
          },
        ),
      );
      var lots = ZarMeltedLotRepository(db, workspaceId: ws);
      seedCash(writer, BigInt.from(1000000000));
      lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: ws,
          lotId: 'lot-clean',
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
      final buy = cmds.postPurchaseAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-clean',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '8',
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'clean-b',
        idempotencyKey: 'clean-ba',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final recv = cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '8',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'clean-bd',
        meltedLotId: 'lot-clean',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final pay = cmds.postPayment(
        permissions: owner(),
        workspaceId: ws,
        personId: 'sup-clean',
        cashboxId: cash,
        amountToman: BigInt.from(80000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'clean-bp',
      );
      expect(pay.allowed, isTrue, reason: pay.denialFa);
      final sell = cmds.postSaleAgreement(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-clean',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '5',
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'clean-s',
        idempotencyKey: 'clean-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sdlv = cmds.postDelivery(
        permissions: owner(),
        workspaceId: ws,
        obligationId: sell.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '5',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'clean-sd',
        meltedLotId: 'lot-clean',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final collect = cmds.postCollection(
        permissions: owner(),
        workspaceId: ws,
        personId: 'cust-clean',
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        idempotencyKey: 'clean-sc',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);
      final cloud = classifyCloud(db: db, repo: repo, workspaceId: ws);
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: ws,
        eventId: pay.value!.event.eventId,
        economicType: 'payablePayment',
        held: false,
      );
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: ws,
        eventId: collect.value!.event.eventId,
        economicType: 'collection',
        held: false,
      );
      final before = db.exportBackup(ws);
      db.applyServerAccountingSnapshot(
        snapshotOf(before, remap: true, remintObligationPayloads: true),
        workspaceId: ws,
      );
      repo.rehydrateFromSqlite();
      final after = db.exportBackup(ws);
      for (final key in ['clean-bp', 'clean-sc', 'clean-bd', 'clean-sd']) {
        final row = eventRow(after, key);
        expect('${row['event_id']}'.startsWith('srv-'), isTrue, reason: key);
        expect(row['sync_status'], ZarAccountingLedgerStore.syncAcknowledged);
      }
      final payId = '${eventRow(after, 'clean-bp')['event_id']}';
      final collectId = '${eventRow(after, 'clean-sc')['event_id']}';
      final fulfilments = ((after['fulfilments'] as Map)['rows'] as List)
          .cast<Map>();
      expect(fulfilments.any((f) => f['event_id'] == payId), isTrue);
      expect(fulfilments.any((f) => f['event_id'] == collectId), isTrue);
      expect(tomanRemain(repo, 'sup-clean'), '0');
      expect(tomanRemain(repo, 'cust-clean'), '0');
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '970000000',
      );
      expect(repo.meltedLotRemainingGrams('lot-clean'), '3');
      db.applyServerAccountingSnapshot(
        snapshotOf(after, remap: false, remintObligationPayloads: false),
        workspaceId: ws,
      );
      repo.rehydrateFromSqlite();
      final repeated = db.exportBackup(ws);
      expect(
        eventRow(repeated, 'clean-bp')['event_id'],
        eventRow(after, 'clean-bp')['event_id'],
      );
      expect(
        eventRow(repeated, 'clean-sc')['event_id'],
        eventRow(after, 'clean-sc')['event_id'],
      );
      db.close();
      db = await ZarAccountingSqlite.openUnifiedFile(path);
      repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      repo.rehydrateFromSqlite();
      expect(tomanRemain(repo, 'sup-clean'), '0');
      expect(tomanRemain(repo, 'cust-clean'), '0');
      expect(repo.meltedLotRemainingGrams('lot-clean'), '3');
      expect(
        eventRow(db.exportBackup(ws), 'clean-bp')['sync_status'],
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      db.close();
    },
  );

  test(
    'R3 C4 held descendant payloads stay frozen during unrelated remap',
    () async {
      const labWs = 'lab-c4-noloss';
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
        trustedPermissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
      );
      final buy = cmds.postPurchaseAgreement(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        personId: 'sup-c4',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '150',
        amountToman: BigInt.from(1500000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'src',
        idempotencyKey: 'src-a',
      );
      cmds.postDelivery(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        obligationId: buy.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:740')
            .obligationId,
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
      final transformed = cmds.postNoLossFinenessTransformation(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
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
      expect(transformed.allowed, isTrue, reason: transformed.denialFa);
      final sell = cmds.postSaleAgreement(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        personId: 'cust-c4',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        tradeId: 'desc-s',
        idempotencyKey: 'desc-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sdlv = cmds.postDelivery(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        obligationId: sell.value!.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'gold:750')
            .obligationId,
        quantity: '10',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        idempotencyKey: 'desc-sd',
        meltedLotId: 'L750C',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final collected = cmds.postCollection(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        personId: 'cust-c4',
        cashboxId: cash,
        amountToman: BigInt.from(40000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'desc-sc',
      );
      expect(collected.allowed, isTrue, reason: collected.denialFa);
      final srcPay = cmds.postPayment(
        permissions: ZarUserPermissionSnapshot.localOwner(
          userId: actor,
          workspaceId: labWs,
        ),
        workspaceId: labWs,
        personId: 'sup-c4',
        cashboxId: cash,
        amountToman: BigInt.from(1500000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        idempotencyKey: 'src-p',
      );
      expect(srcPay.allowed, isTrue, reason: srcPay.denialFa);
      final descendantId = sdlv.value!.event.eventId;
      final collectionId = collected.value!.event.eventId;
      final independentPayId = srcPay.value!.event.eventId;
      final cloud = classifyCloud(db: db, repo: repo, workspaceId: labWs);
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: labWs,
        eventId: independentPayId,
        economicType: 'payablePayment',
        held: false,
      );
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: labWs,
        eventId: descendantId,
        economicType: 'delivery',
        held: true,
      );
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: labWs,
        eventId: collectionId,
        economicType: 'collection',
        held: true,
      );
      final before = db.exportBackup(labWs);
      final descendantEvent = ((before['events'] as Map)['rows'] as List)
          .cast<Map>()
          .firstWhere((r) => r['event_id'] == descendantId);
      final collectionEvent = ((before['events'] as Map)['rows'] as List)
          .cast<Map>()
          .firstWhere((r) => r['event_id'] == collectionId);
      final descendantBinding = db
          .loadMeltedLotBindings(labWs)
          .firstWhere((b) => b.eventId == descendantId);
      final descendantFulfilments = [
        for (final raw in ((before['fulfilments'] as Map)['rows'] as List))
          if (raw is Map &&
              (raw['event_id'] == descendantId ||
                  raw['event_id'] == collectionId))
            raw,
      ];
      expect(descendantFulfilments, isNotEmpty);
      final descendantOutbox = [
        for (final raw in ((before['ops'] as Map)['syncOutbox'] as List))
          if (raw is Map &&
              (raw['entity_id'] == descendantId ||
                  raw['entity_id'] == collectionId))
            raw,
      ];
      expect(descendantOutbox, isNotEmpty);
      final cashBefore = repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
        ownershipFilter: ZarOwnershipKind.owned,
      );
      final goldBefore = repo.meltedLotRemainingGrams('L750C');
      final cashEvent = ((before['events'] as Map)['rows'] as List)
          .cast<Map>()
          .firstWhere((r) => r['idempotency_key'] == 'c4-cash');
      final cashEventId = '${cashEvent['event_id']}';
      db.applyServerAccountingSnapshot({
        'workspaceId': labWs,
        'complete': true,
        'events': [
          {
            'id': 'srv-$cashEventId',
            'idempotencyKey': cashEvent['idempotency_key'],
            'payloadFingerprint': cashEvent['payload_fingerprint'],
            'data': {
              'economicType': cashEvent['economic_type'],
              'effectiveAt': cashEvent['effective_at'],
              'createdAt': cashEvent['created_at'],
              'actorId': cashEvent['actor_id'],
              'payload': jsonDecode(cashEvent['payload_json'] as String),
            },
          },
        ],
        'movements': [
          for (final raw in ((before['movements'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == cashEventId)
              {
                'id': 'srv-${raw['movement_id']}',
                'data': {
                  'eventId': 'srv-$cashEventId',
                  'cashboxId': raw['cashbox_id'],
                  'assetIdentityKey': raw['asset_identity_key'],
                  'quantityDelta': raw['quantity_delta'],
                  'ownership': raw['ownership'],
                  'effectiveAt': raw['effective_at'],
                },
              },
        ],
        'journals': [
          for (final raw in ((before['journals'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == cashEventId)
              {
                'id': raw['journal_id'],
                'data': {
                  'eventId': 'srv-$cashEventId',
                  'effectiveAt': raw['effective_at'],
                  'documentNumber': raw['document_number'],
                  'periodId': raw['period_id'],
                  'policyVersion': raw['policy_version'],
                  'actorId': raw['actor_id'],
                  'lines': [
                    for (final lr in ((before['lines'] as Map)['rows'] as List))
                      if (lr is Map && lr['journal_id'] == raw['journal_id'])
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
      }, workspaceId: labWs);
      repo.rehydrateFromSqlite();
      final afterUnrelated = db.exportBackup(labWs);
      Map collectionAfter(Map backup) =>
          ((backup['events'] as Map)['rows'] as List).cast<Map>().firstWhere(
            (r) => r['event_id'] == collectionId,
          );
      Map deliveryAfter(Map backup) =>
          ((backup['events'] as Map)['rows'] as List).cast<Map>().firstWhere(
            (r) => r['event_id'] == descendantId,
          );
      expect(
        deliveryAfter(afterUnrelated)['payload_json'],
        descendantEvent['payload_json'],
      );
      expect(
        deliveryAfter(afterUnrelated)['payload_fingerprint'],
        descendantEvent['payload_fingerprint'],
      );
      expect(
        collectionAfter(afterUnrelated)['payload_json'],
        collectionEvent['payload_json'],
      );
      expect(
        collectionAfter(afterUnrelated)['payload_fingerprint'],
        collectionEvent['payload_fingerprint'],
      );
      final afterBinding = db
          .loadMeltedLotBindings(labWs)
          .firstWhere((b) => b.eventId == descendantId);
      expect(afterBinding.bindingId, descendantBinding.bindingId);
      expect(afterBinding.movementId, descendantBinding.movementId);
      expect(afterBinding.quantityGrams, descendantBinding.quantityGrams);
      expect([
        for (final raw
            in ((afterUnrelated['fulfilments'] as Map)['rows'] as List))
          if (raw is Map &&
              (raw['event_id'] == descendantId ||
                  raw['event_id'] == collectionId))
            raw,
      ], descendantFulfilments);
      expect([
        for (final raw
            in ((afterUnrelated['ops'] as Map)['syncOutbox'] as List))
          if (raw is Map &&
              (raw['entity_id'] == descendantId ||
                  raw['entity_id'] == collectionId))
            raw,
      ], descendantOutbox);
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        cashBefore,
      );
      expect(repo.meltedLotRemainingGrams('L750C'), goldBefore);

      final independentEvent =
          ((afterUnrelated['events'] as Map)['rows'] as List)
              .cast<Map>()
              .firstWhere((r) => r['event_id'] == independentPayId);
      db.applyServerAccountingSnapshot({
        'workspaceId': labWs,
        'complete': true,
        'events': [
          {
            'id': 'srv-$independentPayId',
            'idempotencyKey': independentEvent['idempotency_key'],
            'payloadFingerprint': independentEvent['payload_fingerprint'],
            'data': {
              'economicType': independentEvent['economic_type'],
              'effectiveAt': independentEvent['effective_at'],
              'createdAt': independentEvent['created_at'],
              'actorId': independentEvent['actor_id'],
              'payload': jsonDecode(independentEvent['payload_json'] as String),
            },
          },
        ],
        'movements': [
          for (final raw
              in ((afterUnrelated['movements'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == independentPayId)
              {
                'id': 'srv-${raw['movement_id']}',
                'data': {
                  'eventId': 'srv-$independentPayId',
                  'cashboxId': raw['cashbox_id'],
                  'assetIdentityKey': raw['asset_identity_key'],
                  'quantityDelta': raw['quantity_delta'],
                  'ownership': raw['ownership'],
                  'effectiveAt': raw['effective_at'],
                },
              },
        ],
        'journals': [
          for (final raw
              in ((afterUnrelated['journals'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == independentPayId)
              {
                'id': raw['journal_id'],
                'data': {
                  'eventId': 'srv-$independentPayId',
                  'effectiveAt': raw['effective_at'],
                  'documentNumber': raw['document_number'],
                  'periodId': raw['period_id'],
                  'policyVersion': raw['policy_version'],
                  'actorId': raw['actor_id'],
                  'lines': [
                    for (final lr
                        in ((afterUnrelated['lines'] as Map)['rows'] as List))
                      if (lr is Map && lr['journal_id'] == raw['journal_id'])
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
      }, workspaceId: labWs);
      repo.rehydrateFromSqlite();
      final afterIndependent = db.exportBackup(labWs);
      final remappedIndependent =
          ((afterIndependent['events'] as Map)['rows'] as List)
              .cast<Map>()
              .firstWhere((r) => r['idempotency_key'] == 'src-p');
      expect('${remappedIndependent['event_id']}', 'srv-$independentPayId');
      expect(
        remappedIndependent['sync_status'],
        ZarAccountingLedgerStore.syncAcknowledged,
      );
      expect(
        collectionAfter(afterIndependent)['payload_json'],
        collectionEvent['payload_json'],
      );
      expect(
        deliveryAfter(afterIndependent)['payload_json'],
        descendantEvent['payload_json'],
      );
      expectHoldAgree(
        db: db,
        cloud: cloud,
        workspaceId: labWs,
        eventId: collectionId,
        economicType: 'collection',
        held: true,
      );

      final collectionPayload = Map<String, Object?>.from(
        jsonDecode(collectionEvent['payload_json'] as String) as Map,
      );
      final echo = {
        'workspaceId': labWs,
        'complete': true,
        'events': [
          {
            'id': 'srv-${collectionEvent['event_id']}',
            'idempotencyKey': collectionEvent['idempotency_key'],
            'payloadFingerprint': collectionEvent['payload_fingerprint'],
            'data': {
              'economicType': collectionEvent['economic_type'],
              'effectiveAt': collectionEvent['effective_at'],
              'createdAt': collectionEvent['created_at'],
              'actorId': collectionEvent['actor_id'],
              'payload': collectionPayload,
            },
          },
        ],
        'movements': [
          for (final raw
              in ((afterUnrelated['movements'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == collectionId)
              {
                'id': 'srv-${raw['movement_id']}',
                'data': {
                  'eventId': 'srv-${collectionEvent['event_id']}',
                  'cashboxId': raw['cashbox_id'],
                  'assetIdentityKey': raw['asset_identity_key'],
                  'quantityDelta': raw['quantity_delta'],
                  'ownership': raw['ownership'],
                  'effectiveAt': raw['effective_at'],
                },
              },
        ],
        'journals': [
          for (final raw
              in ((afterUnrelated['journals'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == collectionId)
              {
                'id': raw['journal_id'],
                'data': {
                  'eventId': 'srv-${collectionEvent['event_id']}',
                  'effectiveAt': raw['effective_at'],
                  'documentNumber': raw['document_number'],
                  'periodId': raw['period_id'],
                  'policyVersion': raw['policy_version'],
                  'actorId': raw['actor_id'],
                  'lines': [
                    for (final lr
                        in ((afterUnrelated['lines'] as Map)['rows'] as List))
                      if (lr is Map && lr['journal_id'] == raw['journal_id'])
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
        'fulfilments': [
          for (final raw
              in ((afterUnrelated['fulfilments'] as Map)['rows'] as List))
            if (raw is Map && raw['event_id'] == collectionId)
              {
                'id': 'srv-${raw['fulfilment_id']}',
                'data': {
                  'obligationId': raw['obligation_id'],
                  'eventId': 'srv-${collectionEvent['event_id']}',
                  'quantity': raw['quantity'],
                  'at': raw['at'],
                },
              },
        ],
        'receipts': const [],
        'costBasis': const [],
        'accounts': const [],
        'periods': const [],
        'policies': const [],
        'audits': const [],
      };
      try {
        db.applyServerAccountingSnapshot(echo, workspaceId: labWs);
      } on FormatException {
        // Conflicting echo may reject; held local state must remain authoritative.
      }
      repo.rehydrateFromSqlite();
      final afterEcho = db.exportBackup(labWs);
      expect(
        collectionAfter(afterEcho)['payload_json'],
        collectionEvent['payload_json'],
      );
      expect(
        collectionAfter(afterEcho)['payload_fingerprint'],
        collectionEvent['payload_fingerprint'],
      );
      expect(
        deliveryAfter(afterEcho)['payload_json'],
        descendantEvent['payload_json'],
      );
      expect([
        for (final raw in ((afterEcho['events'] as Map)['rows'] as List))
          if (raw is Map && raw['event_id'] == 'srv-$collectionId') raw,
      ], isEmpty);
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        cashBefore,
      );
      expect(repo.meltedLotRemainingGrams('L750C'), goldBefore);
      db.close();
    },
  );

  testWidgets('R4 actual Quick Add submission and ACC-22 consumers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = await boot();
    seedCash(h.writer, BigInt.from(2000000000));
    QuickAddDraft? savedDraft;
    String? saveError;
    final boxes = [
      ZarCashbox(id: cash, name: 'صندوق اصلی', createdAt: day, updatedAt: day),
    ];
    Future<void> submitDraft(QuickAddDraft draft) async {
      savedDraft = draft;
      saveError = null;
      try {
        final total = BigInt.parse(draft.totalToman!);
        final box = (draft.cashboxId ?? '').trim().isEmpty
            ? cash
            : draft.cashboxId!.trim();
        final plan = const ZarMeltedQuickAddSubmission().plan(
          accountingRepo: h.repo,
          permissions: owner(),
          workspaceId: ws,
          actorId: actor,
          opsDocumentId: draft.operationIdentity!,
          operation: draft.operation,
          assetLabel: draft.asset,
          currencyCode: draft.currencyCode,
          goldFineness: draft.goldFineness,
          quantityGrams: draft.amount,
          deliveredQuantityGrams: draft.deliveredQuantity ?? draft.amount,
          totalToman: total,
          cashboxId: box,
          effectiveAt: day,
          tomanRate: draft.tomanRate,
          goldPriceReferenceFineness: draft.goldPriceReferenceFineness,
          goldPriceUnit: draft.goldPriceUnit,
          explicitSaleLotId: draft.meltedLotId,
          negotiationNote: draft.note,
        );
        final settledRaw = (draft.settledToman ?? '0').trim();
        final posted = h.cmds.postQuickAdd(
          permissions: owner(),
          workspaceId: ws,
          opsDocumentId: draft.operationIdentity!,
          operation: draft.operation,
          assetLabel: 'طلا',
          personId: draft.personId,
          amount: draft.amount,
          currencyCode: null,
          goldFineness: draft.goldFineness!,
          totalToman: total,
          cashboxId: box,
          actorId: actor,
          effectiveAt: day,
          deliveredQuantity: draft.deliveredQuantity ?? draft.amount,
          settledToman: BigInt.parse(
            settledRaw.isEmpty ? '0' : settledRaw.split('.').first,
          ),
          meltedLotId: plan.meltedLotId,
          acceptedQuotation: plan.acceptedQuotation,
          beforePost: () => plan.createLotIfNeeded(h.repo),
        );
        if (!posted.allowed) {
          throw FormatException(posted.denialFa ?? 'ثبت رد شد');
        }
      } catch (e) {
        saveError = '$e';
        rethrow;
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-quick-add'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConfirmedQuickAddSheet(
                      people: [AppPerson(id: 'p1', name: 'مهیار')],
                      preferenceStore: InMemoryQuickEntryPreferenceStore(),
                      cashboxes: boxes,
                      preferredCashboxId: cash,
                      initialOperation: 'خرید',
                      initialAsset: 'طلا',
                      initialGoldFineness: '740',
                      initialPersonId: 'p1',
                      onSave: submitDraft,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-quick-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'وزن'), '100');
    await tester.enterText(
      find.widgetWithText(TextField, 'قیمت هر گرم (تومان)'),
      '3000000',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-agreed-consideration')),
      '295000000',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت خرید طلا'));
    await tester.tap(find.text('ثبت خرید طلا'));
    await tester.pumpAndSettle();
    expect(
      find.text('لطفاً مقدار، عیار و قیمت را کامل و درست وارد کنید.'),
      findsNothing,
    );
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saveError, isNotNull);
    expect(h.db.loadMeltedLotsInternal(ws), isEmpty);
    expect(
      h.repo.memoryStore.events.values.every(
        (e) => e.idempotencyKey.startsWith('c5r-open-'),
      ),
      isTrue,
    );

    await tester.ensureVisible(find.text('افزودن توضیحات').first);
    await tester.tap(find.text('افزودن توضیحات').first);
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'توضیحات (اختیاری)'),
      'مذاکره حضوری',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت خرید طلا'));
    await tester.tap(find.text('ثبت خرید طلا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saveError, isNull, reason: saveError);
    expect(savedDraft, isNotNull);
    expect(savedDraft!.totalToman, '295000000');
    expect(savedDraft!.note, 'مذاکره حضوری');
    expect(savedDraft!.goldFineness, '740');
    expect(savedDraft!.cashboxId, cash);
    expect(
      h.repo.memoryStore.obligations.values
          .map((o) => '${o.assetIdentity.key}:${o.originalQuantity}')
          .toList(),
      contains('currency:TOMAN:295000000'),
    );
    expect(
      h.repo.memoryStore.obligations.values.any(
        (o) => o.originalQuantity == '296000000',
      ),
      isFalse,
    );
    final snap = dash(h.repo, cashboxId: null);
    expect(snap.ownedByFineness['740'], '100');
    expect(snap.dashboardFa, contains('100g 740'));
    final purchasedLotId = 'lot-${savedDraft!.operationIdentity}';
    expect(h.repo.meltedLotRemainingGrams(purchasedLotId), '100');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ZarHomeWidgetDashboard(
              layout: ZarHomeWidgetRegistry.defaultLayoutFor(
                activities: {ZarBusinessActivity.meltedGold},
                permissions: owner(),
              ),
              values: ZarHomeWidgetValues(
                meltedGoldInventoryFa: snap.dashboardFa,
              ),
              permissions: owner(),
              activities: {ZarBusinessActivity.meltedGold},
              formatToman: (v) => v.toString(),
              onSaveLayout: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-widget-melted-gold')),
      findsOneWidget,
    );
    expect(find.textContaining('100g 740'), findsWidgets);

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
          meltedInventoryFa: (_) => snap.inventoryFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cashbox-melted-inventory')),
      findsOneWidget,
    );
    expect(find.textContaining('موجودی طلا 100g'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          meltedReportsFa: snap.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('melted-report-canonical')),
      300,
    );
    expect(find.textContaining('موجودی طلا 100g'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-quick-add-sale'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConfirmedQuickAddSheet(
                      people: [AppPerson(id: 'p1', name: 'مهیار')],
                      preferenceStore: InMemoryQuickEntryPreferenceStore(),
                      cashboxes: boxes,
                      preferredCashboxId: cash,
                      initialOperation: 'فروش',
                      initialAsset: 'طلا',
                      initialGoldFineness: '740',
                      initialPersonId: 'p1',
                      onSave: submitDraft,
                    ),
                  ),
                );
              },
              child: const Text('open-sale'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-quick-add-sale')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'وزن'), '100');
    await tester.enterText(
      find.widgetWithText(TextField, 'قیمت هر گرم (تومان)'),
      '3000000',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const ValueKey('quick-add-melted-lot-id')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-add-melted-lot-id')),
      purchasedLotId,
    );
    await tester.pump();
    await tester.ensureVisible(find.text('ثبت فروش طلا'));
    await tester.tap(find.text('ثبت فروش طلا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saveError, isNull, reason: saveError);
    expect(h.repo.meltedLotRemainingGrams(purchasedLotId), '0');
    h.db.close();
  });
}

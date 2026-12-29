import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_financial_queries.dart';
import 'package:flutter_app/application/accounting/zar_manufactured_quick_add_submission.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-tx14-qa';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 20, 12);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedTx14ForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece(String pieceId) {
    return ZarManufacturedPieceRecord(
      workspaceId: ws,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: '4.000',
      fineness: '750',
      pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
        netAlloyGrams: '4.000',
        fineness: '750',
      ),
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
        ZarFinancialCommands cmds,
      })> boot() async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
    live.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-cash',
    );
    for (final person in [supplier, customer]) {
      db.rawDatabase.execute(
        '''INSERT OR IGNORE INTO zar_people
           (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
           VALUES (?, ?, 0, 1, 1, ?)''',
        [person, person, actor],
      );
    }
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    final conf = ZarSqliteIndustryConfigurationRepository(db);
    await conf.saveWorkspaceCapabilities(
      ws,
      ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.manufacturedGold,
          ZarBusinessActivity.meltedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.gold(fineness: '750'),
            ZarAssetIdentity.manufacturedPiece('QA1'),
          ],
          defaultTradingAssetKey: 'mgold:piece:QA1',
          displayOrderKeys: ['mgold:piece:QA1', 'gold:750'],
        ),
      ),
    );
    final cmds = ZarFinancialCommands(
      writer: live,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
      ),
    );
    return (db: db, repo: repo, live: live, owner: owner, cmds: cmds);
  }

  void sealAndSnap({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required ZarManufacturedPricingInput input,
    bool insertCatalog = true,
  }) {
    if (insertCatalog) {
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: actor,
        trustedPermissions: owner,
        boundWorkspaceId: ws,
      );
    }
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: snapshotId,
        sealedPiece: piece,
        policyInput: input,
        actorId: actor,
        capturedAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
  }

  BigInt accountNetCredit(ZarAccountingLedgerStore store, String code) {
    final ids = store.accounts.values
        .where((a) => a.code == code)
        .map((a) => a.accountId)
        .toSet();
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final j in store.journals.values) {
      for (final l in j.lines) {
        if (!ids.contains(l.accountId)) continue;
        credit += l.creditToman;
        debit += l.debitToman;
      }
    }
    return credit - debit;
  }

  testWidgets(
    'ConfirmedQuickAddSheet binds confirmed snapshot through production submit',
    (tester) async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece('QA1');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-QA1',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.none,
          discountToman: BigInt.zero,
          pricingPolicyVersion: 'pp-tx14',
        ),
      );
      Future<void> openManufacturedSheet({
        required String operation,
        required String personId,
        required Future<void> Function(QuickAddDraft draft) onSave,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('open-manufactured-quick-add'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ConfirmedQuickAddSheet(
                          people: [
                            AppPerson(id: supplier, name: 'تأمین'),
                            AppPerson(id: customer, name: 'مشتری'),
                          ],
                          preferenceStore: InMemoryQuickEntryPreferenceStore(),
                          initialOperation: operation,
                          initialAsset: 'طلای ساخته‌شده',
                          initialPersonId: personId,
                          enabledTradingAssetLabels: const ['طلای ساخته‌شده'],
                          manufacturedCommercialConfirmation: (pieceId) =>
                              ZarManufacturedQuickAddSubmission
                                  .resolveLatestConfirmation(
                            db: b.db,
                            workspaceId: ws,
                            pieceId: pieceId,
                            actorId: actor,
                            permissions: b.owner,
                          ),
                          onSave: onSave,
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
        await tester.tap(find.byKey(const ValueKey('open-manufactured-quick-add')));
        await tester.pumpAndSettle();
      }

      QuickAddDraft? buyDraft;
      await openManufacturedSheet(
        operation: 'خرید',
        personId: supplier,
        onSave: (draft) async => buyDraft = draft,
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-manufactured-piece-id')),
        'QA1',
      );
      await tester.enterText(find.widgetWithText(TextField, 'مقدار'), '4.000');
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-agreed-consideration')),
        '12000000',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ثبت خرید طلای ساخته‌شده'));
      await tester.tap(find.text('ثبت خرید طلای ساخته‌شده'));
      await tester.pumpAndSettle();
      expect(find.textContaining('snap-buy-QA1'), findsWidgets);
      await tester.tap(find.text('تأیید و ثبت'));
      await tester.pumpAndSettle();
      expect(buyDraft, isNotNull);
      expect(buyDraft!.manufacturedPricingSnapshotId, 'snap-buy-QA1');
      expect(buyDraft!.manufacturedIdentityKey, piece.identity.key);
      final buyPosted = const ZarManufacturedQuickAddSubmission().submit(
        cmds: b.cmds,
        db: b.db,
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'doc-buy-QA1',
        operation: buyDraft!.operation,
        assetLabel: buyDraft!.asset,
        personId: buyDraft!.personId,
        amount: buyDraft!.amount,
        goldFineness: buyDraft!.goldFineness,
        totalToman: buyDraft!.totalToman,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.subtract(const Duration(hours: 2)),
        deliveredQuantity: buyDraft!.deliveredQuantity ?? buyDraft!.amount,
        settledToman: BigInt.zero,
        confirmedSnapshotId: buyDraft!.manufacturedPricingSnapshotId,
        confirmedWorkspaceId: buyDraft!.manufacturedWorkspaceId,
        confirmedIdentityKey: buyDraft!.manufacturedIdentityKey,
        confirmedFingerprint: buyDraft!.manufacturedSnapshotFingerprint,
        confirmedAgreedToman: buyDraft!.manufacturedAgreedConsiderationToman,
      );
      expect(buyPosted.allowed, isTrue, reason: buyPosted.denialFa);
      b.repo.rehydrateFromSqlite();
      expect(
        b.repo.memoryStore.costLayerForAsset(piece.identity.key)!.carryingCostToman,
        BigInt.from(12000000),
      );

      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-QA1',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );

      QuickAddDraft? staleDraft;
      await openManufacturedSheet(
        operation: 'فروش',
        personId: customer,
        onSave: (draft) async => staleDraft = draft,
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-manufactured-piece-id')),
        'QA1',
      );
      await tester.enterText(find.widgetWithText(TextField, 'مقدار'), '4.000');
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-agreed-consideration')),
        '11000000',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ثبت فروش طلای ساخته‌شده'));
      await tester.tap(find.text('ثبت فروش طلای ساخته‌شده'));
      await tester.pumpAndSettle();
      expect(find.textContaining('اجرت: 1500000 تومان'), findsWidgets);
      await tester.tap(find.text('تأیید و ثبت'));
      await tester.pumpAndSettle();
      expect(staleDraft!.manufacturedPricingSnapshotId, 'snap-sell-QA1');

      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-QA1-later',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1000000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(500000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );
      expect(
        b.db.latestAuthorizedManufacturedPricingSnapshotId(
          boundWorkspaceId: ws,
          identityKey: piece.identity.key,
          actorId: actor,
          trustedPermissions: b.owner,
        ),
        'snap-sell-QA1-later',
      );
      final sellPosted = const ZarManufacturedQuickAddSubmission().submit(
        cmds: b.cmds,
        db: b.db,
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'doc-sell-QA1',
        operation: staleDraft!.operation,
        assetLabel: staleDraft!.asset,
        personId: staleDraft!.personId,
        amount: staleDraft!.amount,
        goldFineness: staleDraft!.goldFineness,
        totalToman: staleDraft!.totalToman,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: staleDraft!.deliveredQuantity ?? staleDraft!.amount,
        settledToman: BigInt.zero,
        confirmedSnapshotId: staleDraft!.manufacturedPricingSnapshotId,
        confirmedWorkspaceId: staleDraft!.manufacturedWorkspaceId,
        confirmedIdentityKey: staleDraft!.manufacturedIdentityKey,
        confirmedFingerprint: staleDraft!.manufacturedSnapshotFingerprint,
        confirmedAgreedToman: staleDraft!.manufacturedAgreedConsiderationToman,
      );
      expect(sellPosted.allowed, isTrue, reason: sellPosted.denialFa);
      b.repo.rehydrateFromSqlite();
      expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.from(9500000));
      expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.from(1500000));
      final sellObl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.isManufacturedPiece &&
            o.personId == customer,
      );
      expect(sellObl.pricingSnapshotId, 'snap-sell-QA1');

      final queries = ZarFinancialQueries();
      final ownerDash = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(ownerDash.value!.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(ownerDash.value!.recognizedWageRevenueToman, BigInt.from(1500000));
      final denied = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: ZarUserPermissionSnapshot.denied('restricted'),
        workspaceId: ws,
        actorId: 'restricted',
      );
      expect(denied.isUnavailable, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: FinancialReportsHubScreen(
            store: b.repo.memoryStore,
            uiMode: ZarAccountingUiMode.simple,
            permissions: b.owner,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FinancialReportsHubScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('درآمد کالای مصنوعات'),
        240,
      );
      expect(find.text('درآمد کالای مصنوعات'), findsOneWidget);
      expect(find.text(toPersianNumberText('9500000')), findsWidgets);
      await tester.scrollUntilVisible(find.text('درآمد اجرت'), 240);
      expect(find.text('درآمد اجرت'), findsOneWidget);
      expect(find.text(toPersianNumberText('1500000')), findsWidgets);

      await tester.pumpWidget(
        MaterialApp(
          home: FinancialReportsHubScreen(
            store: b.repo.memoryStore,
            uiMode: ZarAccountingUiMode.simple,
            permissions: ZarUserPermissionSnapshot.denied('restricted'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('درآمد کالای مصنوعات'), findsNothing);
      expect(find.text('درآمد اجرت'), findsNothing);

      final mismatch = const ZarManufacturedQuickAddSubmission().submit(
        cmds: b.cmds,
        db: b.db,
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'doc-bad',
        operation: 'فروش',
        assetLabel: 'طلای ساخته‌شده',
        personId: customer,
        amount: '4.000',
        goldFineness: 'QA1',
        totalToman: '11000000.5',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        confirmedSnapshotId: staleDraft!.manufacturedPricingSnapshotId,
        confirmedWorkspaceId: staleDraft!.manufacturedWorkspaceId,
        confirmedIdentityKey: staleDraft!.manufacturedIdentityKey,
        confirmedFingerprint: staleDraft!.manufacturedSnapshotFingerprint,
        confirmedAgreedToman: staleDraft!.manufacturedAgreedConsiderationToman,
      );
      expect(mismatch.allowed, isFalse);
    },
  );
}

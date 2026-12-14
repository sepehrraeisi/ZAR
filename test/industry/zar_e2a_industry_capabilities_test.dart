import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// E2-A residual fixtures — expected values independent of implementation.
/// Primary IDs: PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01.
/// E2-A remains NOT ACCEPTED pending independent review.
void main() {
  const eurQty = '1000';
  final eurCarrying = BigInt.from(60000000);
  const usdQty = '200';
  final usdCarrying = BigInt.from(12000000);
  const goldQty = '10';
  final goldCarrying = BigInt.from(50000000);
  final expectedBook = BigInt.from(122000000);

  const bOpenEurQty = '500';
  final bOpenEurCarrying = BigInt.from(30000000);
  const bSellQty = '50';
  final bSellAmount = BigInt.from(3500000);
  const bPartialDelivery = '20';
  const bRemainingAfterPartial = '30';
  const bOwnedAfterSale = '450';
  final bCarryingAfterSale = BigInt.from(27000000);
  final bCogs = BigInt.from(3000000);
  final bGrossProfit = BigInt.from(500000);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository bootLedger({
    required ZarAccountingSqlite db,
    required String workspaceId,
    required String actorId,
    List<String> cashboxes = const ['cash-a'],
  }) {
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actorId);
    return repo;
  }

  Map<String, Object?> durableFingerprint(ZarAccountingLedgerStore store) {
    final snap = store.exportSnapshot();
    return {
      'journals': snap['journals'],
      'events': snap['events'],
      'obligations': snap['obligations'],
      'fulfilments': snap['fulfilments'],
      'costLayers': snap['costLayers'],
      'receipts': snap['receipts'],
      'movements': snap['movements'],
    };
  }

  ZarInventoryValuationRow? invRow(
    ZarAccountingReports reports,
    String assetKey,
  ) {
    for (final r in reports.inventoryValuation().rows) {
      if (r.asset.key == assetKey) return r;
    }
    return null;
  }

  group('unit — mock SharedPreferences (not durable-disk evidence)', () {
    test('mock repository roundtrip is labeled unit-only', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ZarMockSharedPreferencesIndustryConfigurationRepository(
        prefs: await SharedPreferences.getInstance(),
      );
      final caps = ZarWorkspaceCapabilities.currencyUsdOnly();
      expect(await repo.saveWorkspaceCapabilities('ws-mock', caps), isTrue);
      final loaded = await repo.loadWorkspaceCapabilities('ws-mock');
      expect(loaded!.isCurrencyFocused, isTrue);
    });
  });

  group('Fixture D — readiness + 63 combinations + form consistency', () {
    test('63 combinations; forms never prefill outside eligible candidates', () {
      var count = 0;
      for (final combo in ZarBusinessActivityCore.nonemptyCombinations()) {
        count++;
        final caps = ZarWorkspaceCapabilities(
          enabledActivities: combo,
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              ZarAssetIdentity.currency('USD'),
              ZarAssetIdentity.gold(fineness: '750'),
            ],
            defaultTradingAssetKey: 'currency:USD',
            displayOrderKeys: const ['currency:USD', 'gold:750'],
          ),
        );
        final profile = ZarBusinessProfile(
          workspaceId: 'ws-d',
          capabilities: caps,
          userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        );
        final snap = ZarOperationalCapabilityQuery.resolve(profile);
        final eligible = snap.newTradingAssetCandidates.map((a) => a.key).toSet();
        if (snap.tradeFormBuy.prefilledAsset != null) {
          expect(eligible.contains(snap.tradeFormBuy.prefilledAsset!.key), isTrue);
        }
        if (snap.tradeFormSell.prefilledAsset != null) {
          expect(eligible.contains(snap.tradeFormSell.prefilledAsset!.key), isTrue);
        }
        for (final a in combo) {
          if (!ZarFeatureRegistry.isActivityReady(a)) {
            expect(snap.isActivityFullyOperational(a), isFalse);
          }
        }
        if (!combo.any(ZarFeatureRegistry.isActivityReady)) {
          expect(snap.availableNewTradingOperations, isEmpty);
          expect(snap.tradeFormBuy.terminologyTag, 'unavailable');
        }
      }
      expect(count, 63);
    });

    test('strict deserialization rejects unknown activity and bad order keys', () {
      expect(
        () => ZarWorkspaceCapabilities.fromMap({
          'enabledActivities': ['notARealActivity'],
          'tradingAssets': {
            'identities': ['currency:USD'],
            'defaultTradingAssetKey': 'currency:USD',
            'displayOrderKeys': ['currency:USD'],
          },
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => ZarWorkspaceCapabilities.fromMap({
          'enabledActivities': ['currencyFx'],
          'tradingAssets': {
            'identities': ['currency:USD'],
            'defaultTradingAssetKey': 'currency:USD',
            'displayOrderKeys': ['currency:EUR'],
          },
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('authorization boundaries', () {
    test('owner ok; member/foreign/revoked/wrong-user denied; state unchanged', () {
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-auth',
      );
      final member = ZarUserPermissionSnapshot.fromMembership(
        userId: 'member-1',
        workspaceId: 'ws-auth',
        expectedWorkspaceId: 'ws-auth',
        role: 'member',
        isActiveMember: true,
      );
      final caps = ZarWorkspaceCapabilities.currencyUsdOnly();
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: 'ws-auth',
        boundUserId: 'owner-1',
        capabilities: caps,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final before = jsonEncode(auth.capabilities.toMap());

      auth.setConfiguredActivities(
        {ZarBusinessActivity.currencyFx, ZarBusinessActivity.meltedGold},
        actorId: 'owner-1',
        trustedPermissions: owner,
      );
      expect(auth.capabilities.isMixedComposition, isTrue);

      expect(
        () => auth.setConfiguredActivities(
          {ZarBusinessActivity.currencyFx},
          actorId: 'member-1',
          trustedPermissions: member,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => auth.setConfiguredActivities(
          {ZarBusinessActivity.currencyFx},
          actorId: 'owner-1',
          trustedPermissions: ZarUserPermissionSnapshot.localOwner(
            userId: 'owner-1',
            workspaceId: 'ws-other',
          ),
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => auth.disableAssetForNewTrading(
          ZarAssetIdentity.currency('USD'),
          actorId: 'owner-1',
          trustedPermissions: ZarUserPermissionSnapshot.denied('owner-1'),
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => auth.setUserExperience(
          ZarUserExperiencePreferences(
            experienceMode: ZarAccountingUiMode.professional,
          ),
          actorUserId: 'intruder',
          trustedPermissions: owner,
        ),
        throwsA(isA<FormatException>()),
      );

      // After denials following a successful owner change, mixed stays.
      expect(auth.capabilities.isMixedComposition, isTrue);
      expect(before != jsonEncode(auth.capabilities.toMap()), isTrue);
    });
  });

  group('real disk-backed configuration persistence', () {
    test('close DB file, reopen new instance, config+ledger roundtrip', () async {
      final dir = Directory.systemTemp.createTempSync('e2a-ind-disk');
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      const ws = 'ws-disk';
      const actor = 'owner-disk';
      final at = DateTime.utc(2026, 12, 14, 12);

      final db1 = ZarAccountingSqlite.openFile(path);
      final repo1 = bootLedger(db: db1, workspaceId: ws, actorId: actor);
      final w = ZarCanonicalLiveWriter(repo1);
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '10',
        carryingCostToman: BigInt.from(1000),
        cashboxId: 'cash-a',
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'disk-eur',
      );
      final conf1 = ZarSqliteIndustryConfigurationRepository(db1);
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
        },
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('EUR'),
            ZarAssetIdentity.currency('USD'),
          ],
          defaultTradingAssetKey: 'currency:EUR',
          displayOrderKeys: const ['currency:EUR', 'currency:USD'],
        ),
      );
      caps = caps.withAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(
          repo1.memoryStore,
        ),
      );
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');
      final ux = ZarUserExperiencePreferences(
        experienceMode: ZarAccountingUiMode.professional,
        defaultBuyAssetKey: 'currency:USD',
      );
      expect(await conf1.saveWorkspaceCapabilities(ws, caps), isTrue);
      expect(
        await conf1.saveUserPreferences(
          workspaceId: ws,
          userId: actor,
          preferences: ux,
        ),
        isTrue,
      );
      final fp = jsonEncode(durableFingerprint(repo1.memoryStore));
      db1.close();

      final db2 = ZarAccountingSqlite.openFile(path);
      final conf2 = ZarSqliteIndustryConfigurationRepository(db2);
      final loadedCaps = await conf2.loadWorkspaceCapabilities(ws);
      final loadedUx = await conf2.loadUserPreferences(
        workspaceId: ws,
        userId: actor,
      );
      expect(loadedCaps!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')), isFalse);
      expect(loadedCaps.historicallySeenAssetKeys.contains('currency:EUR'), isTrue);
      expect(loadedUx.experienceMode, ZarAccountingUiMode.professional);

      final repo2 = ZarPersistentAccountingRepository(db: db2, workspaceId: ws);
      // Reopen hydrates from SQLite SoT when accounts already exist.
      repo2.bootstrapLab(cashboxIds: const ['cash-a'], actorId: actor);
      expect(jsonEncode(durableFingerprint(repo2.memoryStore)), fp);
      db2.close();
      dir.deleteSync(recursive: true);
    });

    test('failed config write is not reported as success', () async {
      final db = ZarAccountingSqlite.memory();
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      expect(
        () => conf.saveWorkspaceCapabilities(
          '',
          ZarWorkspaceCapabilities.currencyUsdOnly(),
        ),
        throwsA(isA<FormatException>()),
      );
      db.close();
    });
  });

  group('Fixture A — zero financial effects with durable SQLite', () {
    test('config churn leaves complete durable accounting unchanged', () async {
      const ws = 'ws-e2a-a';
      const actor = 'owner-a';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 1, 10);
      final db = ZarAccountingSqlite.memory();
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: eurQty,
        carryingCostToman: eurCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'a-eur',
      );
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('USD'),
        quantity: usdQty,
        carryingCostToman: usdCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 1)),
        idempotencyKey: 'a-usd',
      );
      w.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: goldQty,
        carryingCostToman: goldCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 2)),
        unit: 'g',
        idempotencyKey: 'a-gold',
      );

      final store = repo.memoryStore;
      final reports = ZarAccountingReports(store);
      expect(reports.balanceSheet().totalAssets, expectedBook);
      expect(reports.balanceSheet().totalLiabilities, BigInt.zero);
      expect(reports.balanceSheet().totalEquity, expectedBook);
      expect(reports.profitAndLoss().revenue, BigInt.zero);
      expect(reports.profitAndLoss().cogs, BigInt.zero);
      expect(reports.profitAndLoss().netProfit, BigInt.zero);
      expect(invRow(reports, 'currency:EUR')!.ownedQuantity, eurQty);
      expect(invRow(reports, 'currency:EUR')!.carryingCostToman, eurCarrying);

      final beforeFp = jsonEncode(durableFingerprint(store));
      final conf = ZarSqliteIndustryConfigurationRepository(db);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        boundUserId: actor,
        capabilities: ZarWorkspaceCapabilities(
          enabledActivities: {
            ZarBusinessActivity.currencyFx,
            ZarBusinessActivity.meltedGold,
          },
          tradingAssets: ZarEnabledTradingAssets(
            identities: [
              ZarAssetIdentity.currency('EUR'),
              ZarAssetIdentity.currency('USD'),
              ZarAssetIdentity.gold(fineness: '750'),
            ],
            defaultTradingAssetKey: 'currency:EUR',
            displayOrderKeys: const [
              'currency:EUR',
              'currency:USD',
              'gold:750',
            ],
          ),
        ),
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      auth.mergeAccountingHistory(
        ZarIndustryTradingEligibility.accountingObservedAssetKeys(store),
      );

      void assertUnchanged() {
        expect(jsonEncode(durableFingerprint(store)), beforeFp);
        final r = ZarAccountingReports(store);
        expect(r.balanceSheet().totalAssets, expectedBook);
        expect(invRow(r, 'currency:EUR')!.ownedQuantity, eurQty);
        expect(invRow(r, 'currency:EUR')!.carryingCostToman, eurCarrying);
      }

      auth.disableAssetForNewTrading(
        ZarAssetIdentity.currency('EUR'),
        actorId: actor,
        trustedPermissions: owner,
      );
      expect(await conf.saveWorkspaceCapabilities(ws, auth.capabilities), isTrue);
      assertUnchanged();
      final snap = ZarOperationalCapabilityQuery.resolve(
        auth.profile,
        ledger: store,
      );
      expect(snap.allowsNewTradingFor(ZarAssetIdentity.currency('EUR')), isFalse);
      expect(snap.inventoryVisibleAssetKeys.contains('currency:EUR'), isTrue);
      expect(invRow(ZarAccountingReports(store), 'currency:EUR')!.carryingCostToman, eurCarrying);

      auth.setConfiguredActivities(
        {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
          ZarBusinessActivity.silver,
        },
        actorId: actor,
        trustedPermissions: owner,
      );
      auth.setDisplayOrder(
        const ['gold:750', 'currency:USD'],
        actorId: actor,
        trustedPermissions: owner,
      );
      auth.setUserExperience(
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
        actorUserId: actor,
        trustedPermissions: owner,
      );
      expect(await conf.saveWorkspaceCapabilities(ws, auth.capabilities), isTrue);
      expect(
        await conf.saveUserPreferences(
          workspaceId: ws,
          userId: actor,
          preferences: auth.userPreferences,
        ),
        isTrue,
      );
      assertUnchanged();

      // Dispose/recreate repository against same DB (memory handle kept).
      final conf2 = ZarSqliteIndustryConfigurationRepository(db);
      final reloaded = await conf2.loadWorkspaceCapabilities(ws);
      expect(reloaded!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')), isFalse);
      assertUnchanged();

      final auth2 = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        boundUserId: actor,
        capabilities: reloaded,
        userPreferences: await conf2.loadUserPreferences(
          workspaceId: ws,
          userId: actor,
        ),
      );
      auth2.enableAsset(
        ZarAssetIdentity.currency('EUR'),
        actorId: actor,
        trustedPermissions: owner,
      );
      expect(await conf2.saveWorkspaceCapabilities(ws, auth2.capabilities), isTrue);
      assertUnchanged();
      db.close();
    });
  });

  group('Fixture B — application command boundary enforcement', () {
    test('new EUR trades denied after disable; settlement completes with exact P&L', () async {
      const ws = 'ws-e2a-b';
      const actor = 'owner-b';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 2, 9);
      final db = ZarAccountingSqlite.memory();
      final repo = bootLedger(db: db, workspaceId: ws, actorId: actor);
      final writer = ZarCanonicalLiveWriter(repo);
      final cmds = ZarFinancialCommands(writer: writer);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );

      writer.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bOpenEurQty,
        carryingCostToman: bOpenEurCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'b-open-eur',
      );

      var profile = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: ZarWorkspaceCapabilities(
          enabledActivities: {ZarBusinessActivity.currencyFx},
          tradingAssets: ZarEnabledTradingAssets(
            identities: [ZarAssetIdentity.currency('EUR')],
            defaultTradingAssetKey: 'currency:EUR',
          ),
        ),
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      profile = profile.copyWith(
        capabilities: profile.capabilities.withAccountingHistory(
          ZarIndustryTradingEligibility.accountingObservedAssetKeys(
            repo.memoryStore,
          ),
        ),
      );

      final sell = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-b',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bSellQty,
        amountToman: bSellAmount,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 5)),
        tradeId: 't-eur-sell',
        idempotencyKey: 'b-sell',
        industryProfile: profile,
      );
      expect(sell.allowed, isTrue);
      final deliverObl = sell.value!.obligationsCreated.firstWhere(
        (o) =>
            o.assetIdentity.key == 'currency:EUR' &&
            o.direction == ZarObligationDirection.deliver,
      );
      expect(deliverObl.remainingQuantity, bSellQty);

      final dlv1 = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: deliverObl.obligationId,
        quantity: bPartialDelivery,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 10)),
        transferControl: true,
        idempotencyKey: 'b-dlv-partial',
      );
      expect(dlv1.allowed, isTrue);
      expect(
        repo.memoryStore.obligations[deliverObl.obligationId]!.remainingQuantity,
        bRemainingAfterPartial,
      );

      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        boundUserId: actor,
        capabilities: profile.capabilities,
        userPreferences: profile.userPreferences,
      );
      final beforeDisableFp = jsonEncode(durableFingerprint(repo.memoryStore));
      auth.disableAssetForNewTrading(
        ZarAssetIdentity.currency('EUR'),
        actorId: actor,
        trustedPermissions: owner,
      );
      profile = auth.profile;
      expect(jsonEncode(durableFingerprint(repo.memoryStore)), beforeDisableFp);
      expect(
        repo.memoryStore.obligations[deliverObl.obligationId]!.remainingQuantity,
        bRemainingAfterPartial,
      );

      final deniedBuy = cmds.postPurchaseAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'sup-b',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 15)),
        tradeId: 't-eur-buy-denied',
        idempotencyKey: 'b-buy-denied',
        industryProfile: profile,
      );
      final deniedSell = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-b2',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: '1',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 16)),
        tradeId: 't-eur-sell-denied',
        idempotencyKey: 'b-sell-denied',
        industryProfile: profile,
      );
      expect(deniedBuy.allowed, isFalse);
      expect(deniedBuy.denialCode, 'industry_asset_unavailable');
      expect(deniedSell.allowed, isFalse);
      expect(jsonEncode(durableFingerprint(repo.memoryStore)), beforeDisableFp);

      // Explicit delivery of remaining 30 without cash collection → AR path.
      final dlv2 = cmds.postDelivery(
        permissions: owner,
        workspaceId: ws,
        obligationId: deliverObl.obligationId,
        quantity: bRemainingAfterPartial,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 20)),
        transferControl: true,
        idempotencyKey: 'b-dlv-rest',
      );
      expect(dlv2.allowed, isTrue);
      expect(
        repo.memoryStore.obligations[deliverObl.obligationId]!.remainingQuantity,
        '0',
      );

      final r = ZarAccountingReports(repo.memoryStore);
      expect(invRow(r, 'currency:EUR')!.ownedQuantity, bOwnedAfterSale);
      expect(invRow(r, 'currency:EUR')!.carryingCostToman, bCarryingAfterSale);
      expect(r.profitAndLoss().revenue, bSellAmount);
      expect(r.profitAndLoss().cogs, bCogs);
      expect(r.profitAndLoss().grossProfit, bGrossProfit);
      // No settleAmount → cash not collected; delivery is not payment.
      expect(r.profitAndLoss().netProfit, bGrossProfit);

      final other = bootLedger(
        db: ZarAccountingSqlite.memory(),
        workspaceId: 'ws-other',
        actorId: 'other',
      );
      expect(other.memoryStore.obligations, isEmpty);
      db.close();
    });
  });
}

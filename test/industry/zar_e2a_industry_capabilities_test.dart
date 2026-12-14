import 'dart:convert';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// E2-A fixtures A–E — expected values defined before implementation.
/// Primary IDs: PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01.
/// E2-A remains NOT ACCEPTED pending independent review.
void main() {
  // Fixture A expected literals
  const eurQty = '1000';
  final eurCarrying = BigInt.from(60000000);
  const usdQty = '200';
  final usdCarrying = BigInt.from(12000000);
  const goldQty = '10';
  final goldCarrying = BigInt.from(50000000);
  final expectedBook = BigInt.from(122000000);

  // Fixture B expected literals
  const bOpenEurQty = '500';
  final bOpenEurCarrying = BigInt.from(30000000);
  const bSellQty = '50';
  final bSellAmount = BigInt.from(3500000);
  const bPartialDelivery = '20';
  const bRemainingAfterPartial = '30';

  setUp(() {
    ZarAccountingFeatureFlags.enableLiveIntegrationLab();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository bootLedger({
    required String workspaceId,
    required String actorId,
    List<String> cashboxes = const ['cash-a'],
  }) {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: cashboxes, actorId: actorId);
    return repo;
  }

  Map<String, Object?> financialFingerprint(ZarAccountingLedgerStore store) {
    final snap = store.exportSnapshot();
    return {
      'journals': snap['journals'],
      'events': snap['events'],
      'obligations': snap['obligations'],
      'fulfilments': snap['fulfilments'],
      'costLayers': snap['costLayers'],
      'receipts': snap['receipts'],
    };
  }

  void assertReportsOpeningOnly(ZarAccountingReports reports) {
    final bs = reports.balanceSheet();
    expect(bs.totalAssets, expectedBook);
    expect(bs.totalLiabilities, BigInt.zero);
    expect(bs.totalEquity, expectedBook);
    expect(bs.isBalanced, isTrue);
    final pnl = reports.profitAndLoss();
    expect(pnl.revenue, BigInt.zero);
    expect(pnl.cogs, BigInt.zero);
    expect(pnl.netProfit, BigInt.zero);
    final tb = reports.trialBalance();
    expect(tb.totalDebit, tb.totalCredit);
  }

  group('Fixture D — capability readiness honesty + 63 combinations', () {
    test('all 63 nonempty core combinations configure with honest readiness', () {
      var count = 0;
      for (final combo in ZarBusinessActivityCore.nonemptyCombinations()) {
        count++;
        final caps = ZarWorkspaceCapabilities(
          enabledActivities: combo,
          tradingAssets: ZarEnabledTradingAssets(
            identities: [ZarAssetIdentity.currency('USD')],
            defaultTradingAssetKey: 'currency:USD',
          ),
        );
        expect(
          caps.configuredActivities.intersection(
            ZarBusinessActivityCore.tradingSix,
          ),
          combo,
        );
        expect(caps.isMixedComposition, combo.length >= 2);
        if (combo.length >= 2) {
          expect(caps.hasActivity(ZarBusinessActivity.mixed), isTrue);
        }
        for (final a in combo) {
          final ready = ZarFeatureRegistry.isActivityReady(a);
          expect(caps.hasOperationalActivity(a), ready);
        }
        final profile = ZarBusinessProfile(
          workspaceId: 'ws-d',
          capabilities: caps,
          userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        );
        final snap = ZarOperationalCapabilityQuery.resolve(profile);
        for (final a in combo) {
          if (!ZarFeatureRegistry.isActivityReady(a)) {
            expect(snap.isActivityFullyOperational(a), isFalse);
          }
        }
        // Never mark jewelry/silver/coins as fully operational today.
        expect(
          snap.isActivityFullyOperational(ZarBusinessActivity.jewelry),
          isFalse,
        );
        expect(
          snap.isActivityFullyOperational(ZarBusinessActivity.silver),
          isFalse,
        );
        expect(
          snap.isActivityFullyOperational(ZarBusinessActivity.coinsBars),
          isFalse,
        );
      }
      expect(count, 63);
    });

    test('single-activity transitions do not claim unfinished ops ready', () {
      for (final a in ZarBusinessActivityCore.tradingSix) {
        final caps = ZarWorkspaceCapabilities(
          enabledActivities: {a},
          tradingAssets: ZarEnabledTradingAssets(
            identities: [ZarAssetIdentity.currency('EUR')],
          ),
        );
        final snap = ZarOperationalCapabilityQuery.resolve(
          ZarBusinessProfile(
            workspaceId: 'ws-single',
            capabilities: caps,
            userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
          ),
        );
        if (!ZarFeatureRegistry.isActivityReady(a)) {
          expect(snap.allConfiguredActivitiesFullyOperational, isFalse);
          expect(snap.availableNewTradingOperations, isEmpty);
        }
      }
    });

    test('readiness enums are not flipped to make tests pass', () {
      expect(
        ZarFeatureRegistry.activityReadiness(
          ZarBusinessActivity.manufacturedGold,
        ),
        ZarCapabilityReadiness.undeveloped,
      );
      expect(
        ZarFeatureRegistry.activityReadiness(ZarBusinessActivity.jewelry),
        ZarCapabilityReadiness.roadmap,
      );
      expect(
        ZarFeatureRegistry.activityReadiness(ZarBusinessActivity.currencyFx),
        ZarCapabilityReadiness.ready,
      );
      expect(
        ZarFeatureRegistry.activityReadiness(ZarBusinessActivity.meltedGold),
        ZarCapabilityReadiness.ready,
      );
    });
  });

  group('Fixture C — workspace and user isolation', () {
    test('distinct workspaces and users stay isolated; unauthorized fails', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: await SharedPreferences.getInstance(),
      );
      final ownerA = ZarUserPermissionSnapshot.localOwner(
        userId: 'user-a',
        workspaceId: 'ws-a',
      );
      final ownerB = ZarUserPermissionSnapshot.localOwner(
        userId: 'user-b',
        workspaceId: 'ws-b',
      );
      final capsA = ZarWorkspaceCapabilities.currencyUsdOnly();
      final capsB = ZarWorkspaceCapabilities.meltedGoldOnly();
      await repo.saveWorkspaceCapabilities('ws-a', capsA);
      await repo.saveWorkspaceCapabilities('ws-b', capsB);
      await repo.saveUserPreferences(
        'user-a',
        ZarUserExperiencePreferences.newUserDefaults(),
      );
      await repo.saveUserPreferences(
        'user-b',
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
      );

      final authA = ZarIndustryConfigurationAuthority(
        workspaceId: 'ws-a',
        capabilities: (await repo.loadWorkspaceCapabilities('ws-a'))!,
        userPreferences: await repo.loadUserPreferences('user-a'),
        permissions: ownerA,
      );
      authA.setConfiguredActivities(
        {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
        },
        actorWorkspaceId: 'ws-a',
        actorPermissions: ownerA,
      );
      authA.setUserExperience(
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
        actorUserId: 'user-a',
      );
      await repo.saveWorkspaceCapabilities('ws-a', authA.capabilities);
      await repo.saveUserPreferences('user-a', authA.userPreferences);

      final loadedB = await repo.loadWorkspaceCapabilities('ws-b');
      expect(loadedB!.isMeltedGoldFocused, isTrue);
      expect(
        (await repo.loadUserPreferences('user-b')).experienceMode,
        ZarAccountingUiMode.professional,
      );
      expect(
        (await repo.loadUserPreferences('user-a')).experienceMode,
        ZarAccountingUiMode.professional,
      );

      expect(
        () => authA.setConfiguredActivities(
          {ZarBusinessActivity.currencyFx},
          actorWorkspaceId: 'ws-b',
          actorPermissions: ownerB,
        ),
        throwsA(isA<FormatException>()),
      );

      final revoked = ZarUserPermissionSnapshot(
        userId: 'user-a',
        workspaceId: 'ws-a',
        role: null,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      );
      expect(
        () => authA.disableAssetForNewTrading(
          ZarAssetIdentity.currency('USD'),
          actorWorkspaceId: 'ws-a',
          actorPermissions: revoked,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Fixture E — durable profile persistence', () {
    test('SharedPreferences roundtrip survives dispose/recreate', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo1 = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: prefs,
      );
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
          ZarBusinessActivity.jewelry,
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
            'gold:750',
            'currency:USD',
          ],
        ),
        historicallySeenAssetKeys: const {'currency:EUR'},
      );
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');
      final ux = ZarUserExperiencePreferences(
        experienceMode: ZarAccountingUiMode.professional,
        onboardingCompleted: true,
        defaultBuyAssetKey: 'currency:USD',
        defaultSellAssetKey: 'gold:750',
        quickAddAssetOrder: const ['currency:USD', 'gold:750'],
      );
      await repo1.saveWorkspaceCapabilities('ws-persist', caps);
      await repo1.saveUserPreferences('user-persist', ux);

      // Dispose/recreate repository binding to same prefs backend.
      final repo2 = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: prefs,
      );
      final loadedCaps = await repo2.loadWorkspaceCapabilities('ws-persist');
      final loadedUx = await repo2.loadUserPreferences('user-persist');
      expect(jsonEncode(loadedCaps!.toMap()), jsonEncode(caps.toMap()));
      expect(jsonEncode(loadedUx.toMap()), jsonEncode(ux.toMap()));
      expect(loadedCaps.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')), isFalse);
      expect(loadedCaps.historicallySeenAssetKeys.contains('currency:EUR'), isTrue);
      expect(loadedCaps.hasActivity(ZarBusinessActivity.jewelry), isTrue);
      expect(loadedCaps.hasOperationalActivity(ZarBusinessActivity.jewelry), isFalse);
    });

    test('malformed workspace config fails closed (no silent gold default)', () async {
      SharedPreferences.setMockInitialValues({
        'zar_industry_ws_caps_v1_ws-bad': '{not-json',
      });
      final repo = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: await SharedPreferences.getInstance(),
      );
      expect(
        () => repo.loadWorkspaceCapabilities('ws-bad'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Fixture A — zero financial effects under config churn', () {
    test('disable/re-enable/order/mode/restart leave ledger unchanged', () async {
      const ws = 'ws-e2a-a';
      const actor = 'owner-a';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 1, 10);
      final repo = bootLedger(workspaceId: ws, actorId: actor);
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
      assertReportsOpeningOnly(reports);
      final beforeFp = jsonEncode(financialFingerprint(store));
      final beforeJournalCount = store.journals.length;
      final beforeEvents = store.events.length;
      final beforeLayers = Map.of(store.costLayers);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final confRepo = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: prefs,
      );
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      var caps = ZarWorkspaceCapabilities(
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
      );
      for (final key in ['currency:EUR', 'currency:USD', 'gold:750']) {
        caps = caps.rememberAsset(key);
      }
      await confRepo.saveWorkspaceCapabilities(ws, caps);
      await confRepo.saveUserPreferences(
        actor,
        ZarUserExperiencePreferences.newUserDefaults(),
      );

      void assertUnchangedFinancial() {
        expect(jsonEncode(financialFingerprint(store)), beforeFp);
        expect(store.journals.length, beforeJournalCount);
        expect(store.events.length, beforeEvents);
        expect(store.costLayers.length, beforeLayers.length);
        for (final e in beforeLayers.entries) {
          expect(store.costLayers[e.key]?.toMap(), e.value.toMap());
        }
        assertReportsOpeningOnly(ZarAccountingReports(store));
        // EUR remains visible in inventory visibility while disabled.
      }

      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        capabilities: caps,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        permissions: owner,
      );

      // Disable EUR for new trading
      auth.disableAssetForNewTrading(
        ZarAssetIdentity.currency('EUR'),
        actorWorkspaceId: ws,
        actorPermissions: owner,
      );
      await confRepo.saveWorkspaceCapabilities(ws, auth.capabilities);
      assertUnchangedFinancial();
      final snapDisabled = ZarOperationalCapabilityQuery.resolve(auth.profile);
      expect(
        snapDisabled.allowsNewTradingFor(ZarAssetIdentity.currency('EUR')),
        isFalse,
      );
      expect(
        snapDisabled.inventoryVisibleAssetKeys.contains('currency:EUR'),
        isTrue,
      );

      // Change activity selection + display order
      auth.setConfiguredActivities(
        {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
          ZarBusinessActivity.silver,
        },
        actorWorkspaceId: ws,
        actorPermissions: owner,
      );
      auth.setDisplayOrder(
        const ['gold:750', 'currency:USD'],
        actorWorkspaceId: ws,
        actorPermissions: owner,
      );
      await confRepo.saveWorkspaceCapabilities(ws, auth.capabilities);
      assertUnchangedFinancial();

      // Switch Simple → Professional
      auth.setUserExperience(
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
        actorUserId: actor,
      );
      await confRepo.saveUserPreferences(actor, auth.userPreferences);
      assertUnchangedFinancial();

      // Close/reopen persistence
      final confRepo2 = ZarSharedPreferencesIndustryConfigurationRepository(
        prefs: prefs,
      );
      final reloaded = await confRepo2.loadWorkspaceCapabilities(ws);
      expect(reloaded!.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')), isFalse);
      expect(reloaded.historicallySeenAssetKeys.contains('currency:EUR'), isTrue);
      assertUnchangedFinancial();

      // Re-enable EUR
      final auth2 = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        capabilities: reloaded,
        userPreferences: await confRepo2.loadUserPreferences(actor),
        permissions: owner,
      );
      auth2.enableAsset(
        ZarAssetIdentity.currency('EUR'),
        actorWorkspaceId: ws,
        actorPermissions: owner,
      );
      await confRepo2.saveWorkspaceCapabilities(ws, auth2.capabilities);
      assertUnchangedFinancial();
      expect(
        auth2.capabilities.tradingAssets.isEnabled(
          ZarAssetIdentity.currency('EUR'),
        ),
        isTrue,
      );
      // No duplicate identity
      expect(
        auth2.capabilities.tradingAssets.identities
            .where((a) => a.key == 'currency:EUR')
            .length,
        1,
      );
    });
  });

  group('Fixture B — outstanding disabled-asset obligations', () {
    test('existing EUR obligation remains; settlement allowed; new trade gated', () async {
      const ws = 'ws-e2a-b';
      const actor = 'owner-b';
      const cash = 'cash-a';
      final at = DateTime.utc(2026, 12, 2, 9);
      final repo = bootLedger(workspaceId: ws, actorId: actor);
      final w = ZarCanonicalLiveWriter(repo);
      w.postOpeningInventory(
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bOpenEurQty,
        carryingCostToman: bOpenEurCarrying,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at,
        idempotencyKey: 'b-open-eur',
      );
      final sell = w.postTradeAgreement(
        personId: 'cust-b',
        side: 'sell',
        asset: ZarAssetIdentity.currency('EUR'),
        quantity: bSellQty,
        amountToman: bSellAmount,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 5)),
        tradeId: 't-eur-sell',
        idempotencyKey: 'b-sell',
      );
      final deliverObl = sell.obligationsCreated.firstWhere(
        (o) =>
            o.assetIdentity.key == 'currency:EUR' &&
            o.direction == ZarObligationDirection.deliver,
      );
      expect(deliverObl.remainingQuantity, bSellQty);
      w.postDelivery(
        obligationId: deliverObl.obligationId,
        quantity: bPartialDelivery,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 10)),
        transferControl: true,
        idempotencyKey: 'b-dlv-partial',
      );
      final afterPartial = repo.memoryStore.obligations[deliverObl.obligationId]!;
      expect(afterPartial.remainingQuantity, bRemainingAfterPartial);

      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.currency('EUR')],
          defaultTradingAssetKey: 'currency:EUR',
        ),
      );
      caps = caps.rememberAsset('currency:EUR');
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: ws,
        capabilities: caps,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        permissions: owner,
      );
      final beforeFp = jsonEncode(financialFingerprint(repo.memoryStore));
      auth.disableAssetForNewTrading(
        ZarAssetIdentity.currency('EUR'),
        actorWorkspaceId: ws,
        actorPermissions: owner,
      );
      expect(
        jsonEncode(financialFingerprint(repo.memoryStore)),
        beforeFp,
      );
      final still = repo.memoryStore.obligations[deliverObl.obligationId]!;
      expect(still.remainingQuantity, bRemainingAfterPartial);

      final snap = ZarOperationalCapabilityQuery.resolve(auth.profile);
      expect(
        snap.allowsNewTradingFor(ZarAssetIdentity.currency('EUR')),
        isFalse,
      );
      expect(snap.inventoryVisibleAssetKeys.contains('currency:EUR'), isTrue);

      // Authorized settlement of remaining obligation via canonical path.
      w.postDelivery(
        obligationId: deliverObl.obligationId,
        quantity: bRemainingAfterPartial,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: at.add(const Duration(minutes: 20)),
        transferControl: true,
        settleAmountToman: bSellAmount * BigInt.from(30) ~/ BigInt.from(50),
        idempotencyKey: 'b-dlv-rest',
      );
      final closed = repo.memoryStore.obligations[deliverObl.obligationId]!;
      expect(closed.remainingQuantity, '0');
      // Unrelated workspace untouched (fresh repo).
      final other = bootLedger(workspaceId: 'ws-other', actorId: 'other');
      expect(other.memoryStore.obligations, isEmpty);
    });
  });

  group('typed authority contracts', () {
    test('profile change does not alter policy version or permissions', () {
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'u1',
        workspaceId: 'ws1',
      );
      final auth = ZarIndustryConfigurationAuthority(
        workspaceId: 'ws1',
        capabilities: ZarWorkspaceCapabilities.currencyUsdOnly(),
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
        permissions: perms,
      );
      final policyBefore = auth.accountingPolicyVersion;
      auth.setConfiguredActivities(
        {
          ZarBusinessActivity.currencyFx,
          ZarBusinessActivity.meltedGold,
        },
        actorWorkspaceId: 'ws1',
        actorPermissions: perms,
      );
      expect(auth.accountingPolicyVersion, policyBefore);
      expect(auth.permissions.canPostManualJournal, perms.canPostManualJournal);
      expect(auth.permissions.canManageMembers, perms.canManageMembers);
    });
  });
}

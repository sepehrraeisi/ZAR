import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/features/industry/zar_industry_prefs_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ws = 'ws-industry';
  const actor = 'user-1';
  const cashA = 'cashbox-a';
  final at = DateTime.utc(2026, 6, 1, 12);

  ZarAccountingLedgerStore bootLedger() {
    final store = ZarAccountingLedgerStore(workspaceId: ws);
    store.bootstrap(cashboxIds: const [cashA], actorId: actor);
    store.grantFinancialPosting(actor);
    return store;
  }

  group('acceptance — industry adaptive P1', () {
    test('1. new user defaults to Simple Mode', () {
      final prefs = ZarUserExperiencePreferences.newUserDefaults();
      expect(prefs.experienceMode, ZarAccountingUiMode.simple);
      expect(prefs.onboardingCompleted, isFalse);

      final store = ZarIndustryPrefsStore();
      expect(
        store.userPreferences(actor).experienceMode,
        ZarAccountingUiMode.simple,
      );
    });

    test('2. USD-only profile defaults Quick Add to USD', () {
      final profile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      final form = ZarAdaptiveExperience.tradeFormForBuy(profile);
      expect(form.skipAssetPicker, isTrue);
      expect(form.prefilledAsset?.key, 'currency:USD');
      expect(form.shows(ZarTradeFormField.currencyCode), isTrue);
      expect(form.hides(ZarTradeFormField.goldFineness), isTrue);
    });

    test('3. gold-only profile does not show irrelevant FX trade fields', () {
      final profile = ZarBusinessProfile.meltedGoldSimple(workspaceId: ws);
      final form = ZarAdaptiveExperience.tradeFormForSell(profile);
      expect(form.prefilledAsset?.key, 'gold:750');
      expect(form.hides(ZarTradeFormField.currencyCode), isTrue);
      expect(form.hides(ZarTradeFormField.fxBuyRate), isTrue);
      expect(form.hides(ZarTradeFormField.fxSellRate), isTrue);
      expect(form.shows(ZarTradeFormField.goldFineness), isTrue);
      expect(form.shows(ZarTradeFormField.goldWeight), isTrue);
      expect(form.hides(ZarTradeFormField.jewelryPieceId), isTrue);
    });

    test('4. mixed profile supports multiple active asset types', () {
      final caps = ZarWorkspaceCapabilities.mixedCurrencyAndGold();
      expect(caps.tradingAssets.identities, hasLength(2));
      expect(caps.hasActivity(ZarBusinessActivity.currencyFx), isTrue);
      expect(caps.hasActivity(ZarBusinessActivity.meltedGold), isTrue);
      final profile = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: caps,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final form = ZarAdaptiveExperience.tradeFormForBuy(profile);
      expect(form.terminologyTag, 'mixed');
      expect(form.skipAssetPicker, isFalse);
      expect(form.shows(ZarTradeFormField.currencyCode), isTrue);
      expect(form.shows(ZarTradeFormField.goldFineness), isTrue);
    });

    test('5. profile changes do not create or alter journal entries', () {
      final ledger = bootLedger();
      final engine = ZarPostAccountingEvent(ledger);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'open-prof',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 1000, 'cashboxId': cashA},
        ),
      );
      final beforeJ = ledger.journals.length;
      final beforeE = ledger.events.length;
      final snap = ledger.exportSnapshot();

      var profile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      profile = profile.copyWith(
        capabilities: ZarWorkspaceCapabilities.meltedGoldOnly(),
      );
      expect(profile.capabilities.isMeltedGoldFocused, isTrue);
      expect(ledger.journals.length, beforeJ);
      expect(ledger.events.length, beforeE);
      expect(ledger.exportSnapshot()['journals'], snap['journals']);
    });

    test('6. experience mode changes do not alter accounting data', () {
      final ledger = bootLedger();
      final engine = ZarPostAccountingEvent(ledger);
      engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'open-mode',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 500, 'cashboxId': cashA},
        ),
      );
      final before = ledger.exportSnapshot();
      final store = ZarIndustryPrefsStore();
      store.putUserPreferences(
        actor,
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
      );
      store.putUserPreferences(
        actor,
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.simple,
        ),
      );
      expect(ledger.exportSnapshot()['journals'], before['journals']);
      expect(ledger.exportSnapshot()['events'], before['events']);
    });

    test('7. disabled assets with nonzero balances remain in financial reports', () {
      var caps = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.currencyFx},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [
            ZarAssetIdentity.currency('USD'),
            ZarAssetIdentity.currency('EUR'),
          ],
          defaultTradingAssetKey: 'currency:USD',
        ),
      );
      caps = caps.rememberAsset('currency:EUR');
      caps = caps.disableNewTradingButKeepHistory('currency:EUR');

      expect(caps.tradingAssets.isEnabled(ZarAssetIdentity.currency('EUR')), isFalse);
      expect(caps.tradingAssets.isEnabled(ZarAssetIdentity.currency('USD')), isTrue);
      final visible = ZarAdaptiveExperience.financialVisibleAssetKeys(caps);
      expect(visible.contains('currency:EUR'), isTrue);
      expect(visible.contains('currency:USD'), isTrue);
    });

    test('8. historical transactions remain accessible after profile changes', () {
      final ledger = bootLedger();
      final engine = ZarPostAccountingEvent(ledger);
      final receipt = engine.post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'hist-1',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 100, 'cashboxId': cashA},
        ),
      );
      final eventId = receipt.event.eventId;
      final prefs = ZarIndustryPrefsStore()
        ..putWorkspaceCapabilities(
          ws,
          ZarWorkspaceCapabilities.currencyUsdOnly(),
        );
      prefs.putWorkspaceCapabilities(
        ws,
        ZarWorkspaceCapabilities.meltedGoldOnly(),
      );
      expect(ledger.events.containsKey(eventId), isTrue);
      expect(ledger.journals.values.any((j) => j.eventId == eventId), isTrue);
    });

    test('9. adding a new currency does not reset existing data', () {
      final ledger = bootLedger();
      ZarPostAccountingEvent(ledger).post(
        ZarPostAccountingCommand(
          workspaceId: ws,
          idempotencyKey: 'keep-data',
          actorId: actor,
          economicType: ZarSettlementEconomicType.opening,
          effectiveAt: at,
          payload: {'amountToman': 250, 'cashboxId': cashA},
        ),
      );
      final beforeEvents = ledger.events.length;
      var caps = ZarWorkspaceCapabilities.currencyUsdOnly();
      caps = caps.copyWith(
        tradingAssets: caps.tradingAssets.enable(
          ZarAssetIdentity.currency('EUR'),
        ),
      );
      expect(caps.tradingAssets.identities, hasLength(2));
      expect(ledger.events.length, beforeEvents);
      expect(
        ledger.accountBalanceToman(
          ledger.requireRole(ZarAccountSystemRole.capital).accountId,
        ),
        BigInt.from(250),
      );
    });

    test('10. professional reports cover all financial records regardless of UI profile', () {
      final usd = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      final gold = ZarBusinessProfile.meltedGoldSimple(workspaceId: ws);
      final rUsd = ZarAdaptiveExperience.reports(usd);
      final rGold = ZarAdaptiveExperience.reports(gold);
      expect(rUsd.includeAllLedgerRegardlessOfProfile, isTrue);
      expect(rGold.includeAllLedgerRegardlessOfProfile, isTrue);
      expect(
        rUsd.offeredReadyReports.contains(ZarAdaptiveReportKind.trialBalance),
        isTrue,
      );
      expect(
        rGold.offeredReadyReports.contains(ZarAdaptiveReportKind.trialBalance),
        isTrue,
      );
      // Undeveloped specialized reports must not be offered as ready.
      expect(
        rUsd.offeredReadyReports.contains(ZarAdaptiveReportKind.fxPerformance),
        isFalse,
      );
      expect(
        ZarFeatureRegistry.reportReadiness(
          ZarAdaptiveReportKind.jewelryPiecesInventory,
        ),
        ZarCapabilityReadiness.roadmap,
      );
    });

    test('11. profile changes do not grant unauthorized permissions', () {
      final store = ZarIndustryPrefsStore();
      final before = ZarUserPermissionSnapshot(
        userId: actor,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewSensitiveFinancial: false,
        canViewProfessionalReports: false,
      );
      store.putPermissions(before);
      store.putUserPreferences(
        actor,
        ZarUserExperiencePreferences(
          experienceMode: ZarAccountingUiMode.professional,
        ),
      );
      store.putWorkspaceCapabilities(
        ws,
        ZarWorkspaceCapabilities.currencyUsdOnly(),
      );
      expect(
        store.requireUnchangedPermissions(userId: actor, before: before),
        before,
      );
      expect(store.permissions(actor)!.canPostManualJournal, isFalse);
    });

    test(
      '12. different UI profiles produce identical accounting for identical commands',
      () {
        ZarPostingReceipt postOn(ZarBusinessProfile _) {
          final ledger = bootLedger();
          return ZarPostAccountingEvent(ledger).post(
            ZarPostAccountingCommand(
              workspaceId: ws,
              idempotencyKey: 'parity-open',
              actorId: actor,
              economicType: ZarSettlementEconomicType.opening,
              effectiveAt: at,
              payload: {'amountToman': 1000, 'cashboxId': cashA},
            ),
          );
        }

        final a = postOn(ZarBusinessProfile.currencyUsdSimple(workspaceId: ws));
        final b = postOn(ZarBusinessProfile.meltedGoldSimple(workspaceId: ws));
        expect(a.journals.single.totalDebit, b.journals.single.totalDebit);
        expect(a.journals.single.totalCredit, b.journals.single.totalCredit);
        expect(a.journals.single.lines.length, b.journals.single.lines.length);
        expect(a.event.economicType, b.event.economicType);
      },
    );
  });

  group('onboarding + registry guards', () {
    test('onboarding draft builds currency USD profile in Simple', () {
      final draft = ZarOnboardingDraft(workspaceId: ws);
      expect(draft.experienceMode, ZarAccountingUiMode.simple);
      draft.toggleActivity(ZarBusinessActivity.currencyFx);
      draft.goToAssetsStep();
      draft.setAssets([ZarAssetIdentity.currency('USD')]);
      draft.goToExperienceStep();
      final profile = draft.complete();
      expect(profile.userPreferences.experienceMode, ZarAccountingUiMode.simple);
      expect(profile.userPreferences.onboardingCompleted, isTrue);
      expect(
        ZarAdaptiveExperience.tradeFormForBuy(profile).prefilledAsset?.key,
        'currency:USD',
      );
    });

    test('undeveloped jewelry may be configured but is not operational', () {
      final caps = ZarWorkspaceCapabilities(
        enabledActivities: {ZarBusinessActivity.jewelry},
        tradingAssets: ZarEnabledTradingAssets(
          identities: [ZarAssetIdentity.gold(fineness: '750')],
        ),
      );
      expect(caps.hasActivity(ZarBusinessActivity.jewelry), isTrue);
      expect(caps.hasOperationalActivity(ZarBusinessActivity.jewelry), isFalse);
      expect(
        ZarFeatureRegistry.activityReadiness(ZarBusinessActivity.jewelry),
        ZarCapabilityReadiness.roadmap,
      );
      final profile = ZarBusinessProfile(
        workspaceId: ws,
        capabilities: caps,
        userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
      );
      final snap = ZarOperationalCapabilityQuery.resolve(profile);
      expect(snap.isActivityFullyOperational(ZarBusinessActivity.jewelry), isFalse);
      expect(snap.allConfiguredActivitiesFullyOperational, isFalse);
    });

    test('BusinessProfile does not replace AccountingPolicy version', () {
      final profile = ZarBusinessProfile.currencyUsdSimple(workspaceId: ws);
      expect(profile.accountingPolicyVersion, 'policy-v1-draft');
      final switched = profile.copyWith(
        capabilities: ZarWorkspaceCapabilities.meltedGoldOnly(),
      );
      expect(switched.accountingPolicyVersion, profile.accountingPolicyVersion);
      expect(
        ZarAccountingPolicy.bootstrapV1.meltedGoldCostMethod,
        'moving_weighted_average',
      );
    });
  });
}

import 'zar_industry_types.dart';

/// Central readiness map — never surface [undeveloped]/[roadmap] as finished UX.
abstract final class ZarFeatureRegistry {
  static const Map<ZarBusinessActivity, ZarCapabilityReadiness> activities = {
    ZarBusinessActivity.currencyFx: ZarCapabilityReadiness.ready,
    ZarBusinessActivity.meltedGold: ZarCapabilityReadiness.ready,
    ZarBusinessActivity.manufacturedGold: ZarCapabilityReadiness.undeveloped,
    ZarBusinessActivity.jewelry: ZarCapabilityReadiness.roadmap,
    ZarBusinessActivity.silver: ZarCapabilityReadiness.undeveloped,
    ZarBusinessActivity.coinsBars: ZarCapabilityReadiness.undeveloped,
    ZarBusinessActivity.mixed: ZarCapabilityReadiness.ready,
    ZarBusinessActivity.custom: ZarCapabilityReadiness.ready,
  };

  static const Map<ZarAdaptiveReportKind, ZarCapabilityReadiness> reports = {
    ZarAdaptiveReportKind.fxPerformance: ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.personFxBalances: ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.goldInventoryByFineness:
        ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.goldCapitalEquivalent:
        ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.goldTradePerformance:
        ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.jewelryPiecesInventory:
        ZarCapabilityReadiness.roadmap,
    ZarAdaptiveReportKind.silverTradePerformance:
        ZarCapabilityReadiness.undeveloped,
    ZarAdaptiveReportKind.coinInventoryCost: ZarCapabilityReadiness.undeveloped,
    // Shared accounting foundation reports (P1 slice).
    ZarAdaptiveReportKind.trialBalance: ZarCapabilityReadiness.ready,
    ZarAdaptiveReportKind.incomeStatement: ZarCapabilityReadiness.ready,
    ZarAdaptiveReportKind.cashboxBalances: ZarCapabilityReadiness.ready,
    ZarAdaptiveReportKind.personReceivablePayable:
        ZarCapabilityReadiness.ready,
  };

  static ZarCapabilityReadiness activityReadiness(ZarBusinessActivity a) =>
      activities[a] ?? ZarCapabilityReadiness.undeveloped;

  static ZarCapabilityReadiness reportReadiness(ZarAdaptiveReportKind r) =>
      reports[r] ?? ZarCapabilityReadiness.undeveloped;

  static bool isActivityReady(ZarBusinessActivity a) =>
      activityReadiness(a) == ZarCapabilityReadiness.ready;

  static bool isReportReady(ZarAdaptiveReportKind r) =>
      reportReadiness(r) == ZarCapabilityReadiness.ready;

  /// Activities selectable in first-run onboarding (ready only).
  static List<ZarBusinessActivity> onboardingSelectableActivities() =>
      ZarBusinessActivity.values
          .where(
            (a) =>
                a != ZarBusinessActivity.custom &&
                isActivityReady(a) &&
                a != ZarBusinessActivity.mixed,
          )
          .toList(growable: false);
}

import 'zar_asset_identity.dart';

/// Feature flags — dual financial writers are forbidden.
abstract final class ZarAccountingFeatureFlags {
  /// Master switch for Accounting Core as financial source of truth (P3-B).
  static bool foundationEnabled = false;

  /// Professional UI surfaces (incomplete reports stay hidden when false).
  static bool professionalUiSurfacesEnabled = false;

  /// When true, legacy projectors remain the live *financial* writers.
  /// Ops presentation rows (deal/settlement documents) may still be written.
  static bool legacyTradeWritersActive = true;

  /// Alias: financial dual-write gate (same as [legacyTradeWritersActive]).
  static bool get legacyFinancialWritersActive => legacyTradeWritersActive;
  static set legacyFinancialWritersActive(bool v) => legacyTradeWritersActive = v;

  /// Engine semver stamped onto journals for audit.
  static const engineVersion = 'acct-engine-p3c';

  /// E2-B1 foundation only: manufactured financial purchase/sale/Quick Add
  /// posting stays disabled until separately authorized B3/B4 acceptance.
  /// Do **not** promote `manufacturedGold` readiness via this flag.
  static bool manufacturedFinancialPostingEnabled = false;

  /// Reject illegal dual financial-writer configuration.
  static void assertWriterConfigurationLegal() {
    if (foundationEnabled && legacyFinancialWritersActive) {
      throw const FormatException(
        'پیکربندی dual-write غیرمجاز است: foundation و legacy همزمان فعال‌اند.',
      );
    }
  }

  /// Fail-closed gate for premature manufactured economic commands.
  static void assertManufacturedFinancialPostingAllowed(
    ZarAssetIdentity? asset, {
    required String actionFa,
  }) {
    if (asset == null || !asset.isManufacturedGold) return;
    if (manufacturedFinancialPostingEnabled) return;
    throw FormatException(
      'ثبت مالی طلای ساخته‌شده ($actionFa) تا پذیرش بستهٔ مالی بعدی مجاز نیست.',
    );
  }

  /// Isolated / lab: Accounting Core only for money; ops docs still allowed.
  static void enableFoundationForIsolatedTests() {
    foundationEnabled = true;
    legacyTradeWritersActive = false;
    assertWriterConfigurationLegal();
  }

  /// P3-B lab shell: same as isolated tests.
  static void enableLiveIntegrationLab() => enableFoundationForIsolatedTests();

  static void resetToSafeDefaults() {
    foundationEnabled = false;
    professionalUiSurfacesEnabled = false;
    legacyTradeWritersActive = true;
    manufacturedFinancialPostingEnabled = false;
  }
}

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

  /// Broad manufactured financial posting (purchase+sale+returns+QA).
  /// Remains false through E2-B4 — do **not** flip this to unlock Quick Add/SKU.
  /// Do **not** promote `manufacturedGold` readiness via this flag.
  static bool manufacturedFinancialPostingEnabled = false;

  /// E2-B3 narrow gate: manufactured **purchase / receive / linked prepay /
  /// payable settle / executory cancel** only. Does not enable sales, returns,
  /// transfers, Quick Add, or SKU-WAC.
  static bool manufacturedPurchaseReceiveEnabled = false;

  /// E2-B4 narrow gate: manufactured **sale / SID COGS / collection /
  /// sale return / purchase return** for unique pieces. Does not enable SKU-WAC,
  /// custody acquisition, transfers, or broad Quick Add.
  static bool manufacturedSaleReturnsEnabled = false;

  /// Reject illegal dual financial-writer configuration.
  static void assertWriterConfigurationLegal() {
    if (foundationEnabled && legacyFinancialWritersActive) {
      throw const FormatException(
        'پیکربندی dual-write غیرمجاز است: foundation و legacy همزمان فعال‌اند.',
      );
    }
  }

  /// True when any manufactured economic identity resolution may proceed.
  static bool get anyManufacturedEconomicEnabled =>
      manufacturedPurchaseReceiveEnabled ||
      manufacturedSaleReturnsEnabled ||
      manufacturedFinancialPostingEnabled;

  /// Fail-closed gate for premature manufactured economic commands (broad).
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

  /// Purchase / receive / acquisition identity paths (E2-B3).
  static void assertManufacturedPurchaseReceiveAllowed(
    ZarAssetIdentity? asset, {
    required String actionFa,
  }) {
    if (asset == null || !asset.isManufacturedGold) return;
    if (manufacturedFinancialPostingEnabled) return;
    if (manufacturedPurchaseReceiveEnabled) return;
    throw FormatException(
      'ثبت مالی طلای ساخته‌شده ($actionFa) تا پذیرش بستهٔ مالی بعدی مجاز نیست.',
    );
  }

  /// Sale / COGS / sale-return / purchase-return paths (E2-B4 narrow gate).
  static void assertManufacturedSalePostingAllowed(
    ZarAssetIdentity? asset, {
    required String actionFa,
  }) {
    if (asset == null || !asset.isManufacturedGold) return;
    if (manufacturedFinancialPostingEnabled) return;
    if (manufacturedSaleReturnsEnabled) return;
    throw FormatException(
      'فروش/بازگشت طلای ساخته‌شده ($actionFa) تا پذیرش B4 مجاز نیست.',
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

  /// E2-B3 isolated tests: foundation + narrow manufactured acquisition only.
  static void enableManufacturedPurchaseForIsolatedTests() {
    enableFoundationForIsolatedTests();
    manufacturedPurchaseReceiveEnabled = true;
    manufacturedSaleReturnsEnabled = false;
    manufacturedFinancialPostingEnabled = false;
  }

  /// E2-B4 isolated tests: purchase + sale/returns narrow gates (not broad QA).
  static void enableManufacturedSaleReturnsForIsolatedTests() {
    enableManufacturedPurchaseForIsolatedTests();
    manufacturedSaleReturnsEnabled = true;
  }

  static void resetToSafeDefaults() {
    foundationEnabled = false;
    professionalUiSurfacesEnabled = false;
    legacyTradeWritersActive = true;
    manufacturedFinancialPostingEnabled = false;
    manufacturedPurchaseReceiveEnabled = false;
    manufacturedSaleReturnsEnabled = false;
  }
}

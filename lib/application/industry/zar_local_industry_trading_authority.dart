import '../../domain/accounting/zar_accounting_ledger_store.dart';
import '../../domain/accounting/zar_asset_identity.dart';
import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_operational_capability_query.dart';
import '../../domain/industry/zar_user_experience_preferences.dart';
import '../../domain/industry/zar_workspace_capabilities.dart';
import '../accounting/zar_financial_commands.dart';

/// Local application industry authority for new-trading gates.
///
/// Resolves **authoritative** workspace configuration via [loadCapabilities].
/// Caller-supplied profiles are never a source of operational permission.
///
/// - `null` capabilities → legacy/unconfigured workspace (no industry gate).
/// - Present capabilities → enforce operational eligibility.
/// - Malformed load → fail closed (`industry_config_unavailable`).
///
/// Not server-side policy. Shared PocketBase industry config remains E3.
class ZarLocalIndustryTradingAuthority {
  ZarLocalIndustryTradingAuthority({
    required ZarWorkspaceCapabilities? Function(String workspaceId)
        loadCapabilities,
  }) : _loadCapabilities = loadCapabilities;

  final ZarWorkspaceCapabilities? Function(String workspaceId) _loadCapabilities;

  /// Returns denial when configured workspace forbids new trading for [asset].
  ZarFinancialCommandResult<void> denyNewTradingIfRestricted({
    required String workspaceId,
    required ZarAssetIdentity asset,
    ZarAccountingLedgerStore? ledger,
  }) {
    final ws = workspaceId.trim();
    if (ws.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'شناسه فضای کاری برای پیکربندی صنفی نامعتبر است.',
      );
    }
    late final ZarWorkspaceCapabilities? caps;
    try {
      caps = _loadCapabilities(ws);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: e.message,
      );
    } catch (_) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'پیکربندی صنفی فضای کاری در دسترس نیست.',
      );
    }
    if (caps == null) {
      // Legitimate legacy / unconfigured workspace — no industry restriction.
      return ZarFinancialCommandResult.ok(null);
    }
    final profile = ZarBusinessProfile(
      workspaceId: ws,
      capabilities: caps,
      userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
    );
    final snap = ZarOperationalCapabilityQuery.resolve(
      profile,
      ledger: ledger,
    );
    if (!snap.allowsNewTradingFor(asset)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_asset_unavailable',
        denialFa: 'دارایی برای معامله جدید در این پروفایل صنفی مجاز نیست.',
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }

  /// E2-B4 DEV sale eligibility for unique manufactured pieces.
  ///
  /// Requires authoritative persisted workspace configuration with:
  /// - configured manufactured activity, and
  /// - the exact piece identity enabled in [ZarEnabledTradingAssets]
  ///   (`mgold:piece:<id>` membership — not `gold:750`, not historical
  ///   visibility, and not FeatureRegistry readiness).
  ///
  /// Missing / malformed / unavailable configuration fail closed. Does **not**
  /// promote FeatureRegistry readiness or unlock Quick Add / SKU-WAC.
  ZarFinancialCommandResult<void> denyIfManufacturedDevSaleNotConfigured({
    required String workspaceId,
    required ZarAssetIdentity asset,
  }) {
    if (!asset.isManufacturedPiece) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'manufactured_sku_unavailable',
        denialFa: 'فروش SKU-WAC طلای ساخته‌شده در این بسته مجاز نیست.',
      );
    }
    final ws = workspaceId.trim();
    if (ws.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'شناسه فضای کاری برای پیکربندی صنفی نامعتبر است.',
      );
    }
    late final ZarWorkspaceCapabilities? caps;
    try {
      caps = _loadCapabilities(ws);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: e.message,
      );
    } catch (_) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'پیکربندی صنفی فضای کاری در دسترس نیست.',
      );
    }
    if (caps == null) {
      // New manufactured application sales are not a legacy/unconfigured path.
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'پیکربندی صنفی فضای کاری برای فروش مصنوعات موجود نیست.',
      );
    }
    if (!caps.configuredActivities.contains(
      ZarBusinessActivity.manufacturedGold,
    )) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_asset_unavailable',
        denialFa: 'دارایی برای معامله جدید در این پروفایل صنفی مجاز نیست.',
      );
    }
    // Explicit enabled-asset restriction (E2-A). Historical keys alone never
    // authorize new trading; gold:750 does not equate to manufactured pieces.
    if (!caps.tradingAssets.isEnabled(asset)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_asset_unavailable',
        denialFa: 'دارایی برای معامله جدید در این پروفایل صنفی مجاز نیست.',
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }

  /// New C3 quote/lot paths require configured melted activity. Unlike E1
  /// unconfigured harness, missing capabilities fail closed.
  ZarFinancialCommandResult<void> denyIfMeltedC3NotConfigured({
    required String workspaceId,
    required ZarAssetIdentity asset,
    required bool requireEnabledAsset,
    ZarAccountingLedgerStore? ledger,
  }) {
    final ws = workspaceId.trim();
    if (ws.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'شناسه فضای کاری برای پیکربندی صنفی نامعتبر است.',
      );
    }
    late final ZarWorkspaceCapabilities? caps;
    try {
      caps = _loadCapabilities(ws);
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: e.message,
      );
    } catch (_) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'پیکربندی صنفی فضای کاری در دسترس نیست.',
      );
    }
    if (caps == null) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_config_unavailable',
        denialFa: 'پیکربندی صنفی برای مسیر C3 آب‌شده موجود نیست.',
      );
    }
    if (!caps.configuredActivities.contains(ZarBusinessActivity.meltedGold)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_asset_unavailable',
        denialFa: 'فعالیت طلای آب‌شده در این پروفایل صنفی پیکربندی نشده است.',
      );
    }
    if (requireEnabledAsset && !caps.tradingAssets.isEnabled(asset)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'industry_asset_unavailable',
        denialFa: 'دارایی برای معامله جدید در این پروفایل صنفی مجاز نیست.',
      );
    }
    if (requireEnabledAsset) {
      return denyNewTradingIfRestricted(
        workspaceId: workspaceId,
        asset: asset,
        ledger: ledger,
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }
}

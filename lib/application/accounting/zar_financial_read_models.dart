import '../../application/customer_operational_balance_projector.dart';
import '../../application/zar_cash_projector.dart';
import '../../domain/accounting/zar_accounting_types.dart';
import 'zar_financial_authority.dart';

/// Generic application read result — never fabricates zeros for unavailable.
class ZarFinancialReadResult<T> {
  const ZarFinancialReadResult._({
    required this.authority,
    required this.scope,
    this.value,
    this.reasonFa,
  });

  factory ZarFinancialReadResult.legacy(
    T value, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) =>
      ZarFinancialReadResult._(
        authority: ZarFinancialAuthorityKind.legacy,
        scope: scope,
        value: value,
      );

  factory ZarFinancialReadResult.canonical(
    T value, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) =>
      ZarFinancialReadResult._(
        authority: ZarFinancialAuthorityKind.canonical,
        scope: scope,
        value: value,
      );

  factory ZarFinancialReadResult.unavailable({
    String? reasonFa,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) =>
      ZarFinancialReadResult._(
        authority: ZarFinancialAuthorityKind.unavailable,
        scope: scope,
        reasonFa: reasonFa ??
            ZarFinancialAuthority.reasonFa(
              ZarFinancialAuthorityKind.unavailable,
            ),
      );

  final ZarFinancialAuthorityKind authority;
  final ZarAccountingEffectScope scope;
  final T? value;
  final String? reasonFa;

  bool get isUnavailable =>
      authority == ZarFinancialAuthorityKind.unavailable;

  bool get hasValue => value != null && !isUnavailable;
}

/// Home / reports financial summary — roles not hardcoded account codes.
class ZarFinancialSummary {
  const ZarFinancialSummary({
    required this.cashToman,
    required this.receivablesToman,
    required this.payablesToman,
    this.bookEquityToman,
    this.periodProfitToman,
    this.marketNetWorthToman,
    this.marketAvailable = false,
    this.goldEquivalentBookFa,
    this.goldEquivalentMarketFa,
    this.completeness = ZarReportCompleteness.complete,
    this.noteFa,
  });

  final BigInt? cashToman;
  final BigInt? receivablesToman;
  final BigInt? payablesToman;
  final BigInt? bookEquityToman;
  final BigInt? periodProfitToman;
  final BigInt? marketNetWorthToman;
  final bool marketAvailable;
  final String? goldEquivalentBookFa;
  final String? goldEquivalentMarketFa;
  final ZarReportCompleteness completeness;
  final String? noteFa;
}

/// Partial purchase fulfilment position (fixture A).
class ZarPurchasePosition {
  const ZarPurchasePosition({
    required this.inventoryQuantity,
    required this.carryingCostToman,
    required this.recognizedPayableToman,
    required this.unexecutedContractualToman,
    required this.totalRemainingPaymentToman,
    required this.periodProfitToman,
    required this.assetIdentityKey,
    this.carryingCostIsCurrentLayer = true,
    this.carryingCostIsWorkspaceWide = true,
    this.completeness = ZarReportCompleteness.complete,
    this.noteFa,
  });

  final String inventoryQuantity;

  /// Null when carrying is incomplete / not reliably reconstructible for scope.
  final BigInt? carryingCostToman;
  final BigInt recognizedPayableToman;
  final BigInt unexecutedContractualToman;
  final BigInt totalRemainingPaymentToman;

  /// Null when P&L is incomplete — never substitute zero for unavailable profit.
  final BigInt? periodProfitToman;
  final String assetIdentityKey;

  /// Current WAC layers are not confirmed/historical cost evidence.
  final bool carryingCostIsCurrentLayer;

  /// Carrying cost is workspace-wide; inventory qty may be cashbox-scoped.
  final bool carryingCostIsWorkspaceWide;
  final ZarReportCompleteness completeness;
  final String? noteFa;
}

/// Confirmed vs operational receivable balances for one person (fixture B).
class ZarReceivableScopeBalances {
  const ZarReceivableScopeBalances({
    required this.personId,
    required this.confirmedToman,
    required this.operationalToman,
  });

  final String personId;
  final BigInt confirmedToman;
  final BigInt operationalToman;
}

/// Cost-basis honesty for ACC-15/16 — scope-aware workspace-wide WAC.
///
/// The mutable current layer is operational carrying evidence only. Confirmed
/// carrying is returned solely when all owned/cost effects for the asset are
/// acknowledged; otherwise carrying is null/incomplete (no invented historical
/// WAC or cashbox-partitioned cost). Rejected/conflict/missing sync never
/// silently become definitive.
class ZarCostBasisHonesty {
  const ZarCostBasisHonesty({
    required this.assetIdentityKey,
    required this.remainingQuantity,
    required this.carryingCostToman,
    required this.isWorkspaceWideCurrentLayer,
    required this.cashboxSpecificHistoricalAvailable,
    required this.completeness,
    this.labelsCurrentLayerAsConfirmedComplete = false,
    this.noteFa,
  });

  final String assetIdentityKey;

  /// Scope-filtered owned quantity when reconstructible; otherwise layer qty
  /// for operational reads, or null when unavailable.
  final String? remainingQuantity;
  final BigInt? carryingCostToman;
  final bool isWorkspaceWideCurrentLayer;
  final bool cashboxSpecificHistoricalAvailable;

  /// True only when confirmed scope returns fully acknowledged cost evidence.
  final bool labelsCurrentLayerAsConfirmedComplete;
  final ZarReportCompleteness completeness;
  final String? noteFa;
}

/// Cashbox projection wrapped for authority-aware consumers.
typedef ZarCashboxRead = ZarFinancialReadResult<ZarCashProjection>;

/// Person balance wrapped for authority-aware consumers.
typedef ZarPersonBalanceRead =
    ZarFinancialReadResult<ZarCustomerOperationalBalance>;

import '../../domain/accounting/zar_accounting.dart';

/// Values of one authorized [ZarReportingEngine] read.
///
/// The figures are copied at the read boundary. A later post does not change
/// this object. A newer financial position needs a new [authoritativeReport].
/// Incomplete figures may be present and are marked [definitive] false.
/// Missing amounts stay null; this object does not replace them with zero.
class ZarAuthoritativeFinancialReport {
  const ZarAuthoritativeFinancialReport({
    required this.workspaceId,
    required this.actorId,
    required this.scope,
    required this.cashFlowPeriod,
    required this.profitAndLoss,
    required this.balanceSheet,
    required this.bookEquity,
    required this.ownerCapital,
    required this.cashOnHandToman,
    required this.reconciliation,
    required this.cashFlow,
    required this.marketNetWorth,
    required this.goldEquivalent,
    required this.definitive,
    required this.profitAndLossCsv,
    required this.balanceSheetCsv,
    required this.cashFlowCsv,
    this.period,
    this.asOf,
    this.noteFa,
  });

  final String workspaceId;
  final String actorId;
  final ZarAccountingEffectScope scope;

  /// Effective period actually used by P&L / cash flow in this snapshot.
  final ZarReportPeriod? period;

  /// Effective cutoff actually used by balance sheet, capital, cash and recon.
  final DateTime? asOf;

  /// Same window as [period] after temporal resolution; kept for consumers.
  final ZarReportPeriod cashFlowPeriod;
  final ZarProfitAndLossReport profitAndLoss;
  final ZarBalanceSheetReport balanceSheet;
  final ZarBookEquity bookEquity;
  final ZarOwnerCapitalStatement ownerCapital;
  final BigInt? cashOnHandToman;
  final ZarControlReconciliationReport reconciliation;
  final ZarCashFlowReport cashFlow;
  final ZarMarketNetWorth marketNetWorth;
  final ZarGoldEquivalentCapital goldEquivalent;
  final bool definitive;
  final String profitAndLossCsv;
  final String balanceSheetCsv;
  final String cashFlowCsv;
  final String? noteFa;

  /// A short PDF is only offered when the frozen snapshot is definitive.
  /// Full PDF completion stays out of scope.
  bool get pdfExportAllowed => definitive;
}

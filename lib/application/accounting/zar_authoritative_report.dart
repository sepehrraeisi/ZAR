import '../../domain/accounting/zar_accounting.dart';

/// One authorized read of [ZarReportingEngine] for a consumer.
///
/// Incomplete figures may be present and are marked [definitive] false.
/// Missing amounts stay null on the underlying reports; this object does not
/// replace them with zero.
class ZarAuthoritativeFinancialReport {
  const ZarAuthoritativeFinancialReport({
    required this.scope,
    required this.reports,
    required this.definitive,
    required this.profitAndLossCsv,
    this.period,
    this.asOf,
    this.noteFa,
  });

  final ZarAccountingEffectScope scope;
  final ZarReportPeriod? period;
  final DateTime? asOf;
  final ZarAccountingReports reports;
  final bool definitive;
  final String profitAndLossCsv;
  final String? noteFa;
}

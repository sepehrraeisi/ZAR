import '../../domain/accounting/zar_accounting.dart';

/// Application adapters from domain financial projections to presentation /
/// legacy-compatible consumers.
///
/// Domain owns [ZarCustomerOperationalBalance] and [ZarCashProjection]. These
/// adapters are the explicit application seam: they preserve exact quantities,
/// completeness, and must not invent zeros or alternate arithmetic.
///
/// Prefer [ZarFinancialQueries] for authority-aware reads. Use these adapters
/// only when a domain projection is already in hand.
abstract final class ZarFinancialPresentationAdapters {
  /// Domain already owns the presentation-compatible result shape after E1-B.
  /// Identity preserves exact money/quantity/completeness; do not recalculate.
  static ZarCustomerOperationalBalance personBalance(
    ZarCustomerOperationalBalance domain,
  ) =>
      domain;

  static ZarCashProjection cashProjection(ZarCashProjection domain) => domain;
}

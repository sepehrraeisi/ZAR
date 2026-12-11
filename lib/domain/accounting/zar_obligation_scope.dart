import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_trade_obligation.dart';

/// Result of reconstructing an obligation remaining quantity under an effect
/// scope (confirmed vs operational).
///
/// Present-day [ZarTradeObligation.remainingQuantity] already nets every
/// fulfilment including provisional/rejected. Confirmed reads must rebuild from
/// original quantity minus only in-scope fulfilments.
class ZarScopedObligationQuantity {
  const ZarScopedObligationQuantity({
    required this.remainingQuantity,
    required this.completeness,
    required this.noteFa,
  });

  final String remainingQuantity;
  final ZarReportCompleteness completeness;
  final String? noteFa;

  bool get isUnsafe => completeness != ZarReportCompleteness.complete;

  BigInt get remainingUnscaled =>
      ZarExactDecimal.parseSigned(remainingQuantity).unscaled;

  bool get isOpenForScope => remainingUnscaled > BigInt.zero;
}

/// Shared domain reconstruction — used by reporting and customer balance.
///
/// Avoids duplicating financial algorithms across projectors.
abstract final class ZarObligationScope {
  /// Reconstruct remaining for [obligation] under [scope].
  ///
  /// When present-day remaining differs from original and fulfilment history is
  /// missing, returns [ZarReportCompleteness.incomplete] — callers must not
  /// treat that remaining as a definitive scoped balance.
  static ZarScopedObligationQuantity remaining({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    // Opening event itself must be in-scope; otherwise obligation is invisible.
    if (!store.includesEvent(obligation.eventId, scope)) {
      return const ZarScopedObligationQuantity(
        remainingQuantity: '0',
        completeness: ZarReportCompleteness.complete,
        noteFa: null,
      );
    }

    final hasFulfilmentHistory = store.obligationFulfilments.any(
      (f) => f.obligationId == obligation.obligationId,
    );

    if (hasFulfilmentHistory) {
      var rem = ZarExactDecimal.parse(obligation.originalQuantity);
      for (final f in store.obligationFulfilments) {
        if (f.obligationId != obligation.obligationId) continue;
        if (asOf != null && f.at.isAfter(asOf)) continue;
        if (!store.includesEvent(f.eventId, scope)) continue;
        rem = rem.add(ZarExactDecimal.parseSigned('-${f.quantity}'));
      }
      if (rem.unscaled < BigInt.zero) {
        rem = ZarExactDecimal.parse('0');
      }
      return ZarScopedObligationQuantity(
        remainingQuantity: rem.toString(),
        completeness: ZarReportCompleteness.complete,
        noteFa: null,
      );
    }

    // No fulfilment rows recorded.
    final original = ZarExactDecimal.parse(obligation.originalQuantity);
    final present = ZarExactDecimal.parse(obligation.remainingQuantity);
    final mutated = present.unscaled != original.unscaled;

    if (asOf == null) {
      if (!mutated) {
        return ZarScopedObligationQuantity(
          remainingQuantity: obligation.remainingQuantity,
          completeness: ZarReportCompleteness.complete,
          noteFa: null,
        );
      }
      // Mutated remaining without durable fulfilment history is incomplete.
      // Confirmed must not silently accept provisional/rejected nets → original.
      // Operational keeps the live row remaining but still flags incompleteness.
      return ZarScopedObligationQuantity(
        remainingQuantity: scope == ZarAccountingEffectScope.confirmed
            ? obligation.originalQuantity
            : obligation.remainingQuantity,
        completeness: ZarReportCompleteness.incomplete,
        noteFa:
            'تاریخچه ایفای تعهد موجود نیست؛ مانده scoped قابل اعتماد نیست.',
      );
    }

    if (obligation.closedAt != null &&
        !obligation.closedAt!.isAfter(asOf)) {
      return const ZarScopedObligationQuantity(
        remainingQuantity: '0',
        completeness: ZarReportCompleteness.complete,
        noteFa: null,
      );
    }

    if (mutated &&
        (obligation.closedAt == null ||
            obligation.closedAt!.isAfter(asOf))) {
      return ZarScopedObligationQuantity(
        remainingQuantity: scope == ZarAccountingEffectScope.confirmed
            ? obligation.originalQuantity
            : obligation.remainingQuantity,
        completeness: ZarReportCompleteness.incomplete,
        noteFa:
            'بدون تاریخچه ایفا، بازسازی تاریخی scoped ناقص است.',
      );
    }
    return ZarScopedObligationQuantity(
      remainingQuantity: obligation.remainingQuantity,
      completeness: ZarReportCompleteness.complete,
      noteFa: null,
    );
  }
}

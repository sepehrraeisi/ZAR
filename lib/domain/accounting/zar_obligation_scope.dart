import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_trade_obligation.dart';

/// Result of reconstructing an obligation remaining quantity under an effect
/// scope (confirmed vs operational).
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
abstract final class ZarObligationScope {
  /// Exact decimal equality after scale normalization (not raw unscaled).
  static bool quantitiesEqual(String a, String b) {
    final left = ZarExactDecimal.parseSigned(a);
    final right = ZarExactDecimal.parseSigned(b);
    final diff = left.add(ZarExactDecimal.parseSigned('-${right.toString()}'));
    return diff.unscaled == BigInt.zero;
  }

  /// Reconstruct remaining for [obligation] under [scope].
  ///
  /// Incomplete / inconsistent fulfilment history never reports
  /// [ZarReportCompleteness.complete].
  static ZarScopedObligationQuantity remaining({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    if (obligation.workspaceId != store.workspaceId) {
      return const ZarScopedObligationQuantity(
        remainingQuantity: '0',
        completeness: ZarReportCompleteness.incomplete,
        noteFa: 'تعهد متعلق به workspace دیگری است.',
      );
    }

    if (asOf != null && obligation.openedAt.isAfter(asOf)) {
      return const ZarScopedObligationQuantity(
        remainingQuantity: '0',
        completeness: ZarReportCompleteness.complete,
        noteFa: null,
      );
    }

    // Opening event itself must be in-scope; otherwise obligation is invisible.
    if (!store.includesEvent(obligation.eventId, scope)) {
      return const ZarScopedObligationQuantity(
        remainingQuantity: '0',
        completeness: ZarReportCompleteness.complete,
        noteFa: null,
      );
    }

    final fulfilments = store.obligationFulfilments
        .where((f) => f.obligationId == obligation.obligationId)
        .toList(growable: false);
    final hasFulfilmentHistory = fulfilments.isNotEmpty;

    if (hasFulfilmentHistory) {
      var rem = ZarExactDecimal.parse(obligation.originalQuantity);
      var historyIncomplete = false;
      String? noteFa;
      for (final f in fulfilments) {
        if (f.workspaceId != store.workspaceId &&
            f.workspaceId != obligation.workspaceId) {
          historyIncomplete = true;
          noteFa = 'ایفای تعهد با workspace ناسازگار است.';
          continue;
        }
        if (!store.events.containsKey(f.eventId)) {
          historyIncomplete = true;
          noteFa = 'رویداد ایفا در دفتر موجود نیست.';
          continue;
        }
        if (asOf != null && f.at.isAfter(asOf)) continue;
        if (!store.includesEvent(f.eventId, scope)) continue;
        rem = rem.add(ZarExactDecimal.parseSigned('-${f.quantity}'));
      }
      if (rem.unscaled < BigInt.zero) {
        historyIncomplete = true;
        noteFa ??= 'جمع ایفا از مقدار اصلی بیشتر است.';
        rem = ZarExactDecimal.parse('0');
      }

      return ZarScopedObligationQuantity(
        remainingQuantity: rem.toString(),
        completeness: historyIncomplete
            ? ZarReportCompleteness.incomplete
            : ZarReportCompleteness.complete,
        noteFa: noteFa,
      );
    }

    // No fulfilment rows recorded.
    final mutated = !quantitiesEqual(
      obligation.originalQuantity,
      obligation.remainingQuantity,
    );

    if (asOf == null) {
      if (!mutated) {
        return ZarScopedObligationQuantity(
          remainingQuantity: obligation.remainingQuantity,
          completeness: ZarReportCompleteness.complete,
          noteFa: null,
        );
      }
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
        noteFa: 'بدون تاریخچه ایفا، بازسازی تاریخی scoped ناقص است.',
      );
    }
    return ZarScopedObligationQuantity(
      remainingQuantity: obligation.remainingQuantity,
      completeness: ZarReportCompleteness.complete,
      noteFa: null,
    );
  }
}

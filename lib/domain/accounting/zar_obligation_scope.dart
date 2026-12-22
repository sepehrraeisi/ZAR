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
    final rightText = right.toString();
    final negatedRight = right.unscaled.isNegative
        ? rightText.substring(1)
        : (right.unscaled == BigInt.zero ? '0' : '-$rightText');
    final diff = left.add(ZarExactDecimal.parseSigned(negatedRight));
    return diff.unscaled == BigInt.zero;
  }

  /// Sum of fulfilment quantities whose events may mutate durable remaining
  /// (acknowledged + provisional). Rejected / conflict / missing stay out.
  ///
  /// This is **persisted-state** semantics — not a confirmed/operational
  /// reconstruction. Do not compare it to a single effect-scope remainder.
  static ZarExactDecimal _durableAffectingFulfilled({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    DateTime? asOf,
  }) {
    var sum = ZarExactDecimal.parse('0');
    for (final f in store.obligationFulfilments) {
      if (f.obligationId != obligation.obligationId) continue;
      if (f.workspaceId != store.workspaceId &&
          f.workspaceId != obligation.workspaceId) {
        continue;
      }
      if (!store.events.containsKey(f.eventId)) continue;
      if (!store.isOperationalEvent(f.eventId)) continue;
      if (f.at.isBefore(obligation.openedAt)) continue;
      if (asOf != null && f.at.isAfter(asOf)) continue;
      sum = sum.add(ZarExactDecimal.parse(f.quantity));
    }
    return sum;
  }

  /// Whether durable fulfilment rows explain present-day
  /// `original − remaining`.
  ///
  /// This is **persisted-state integrity**, independent of any historical
  /// [asOf] quantity reconstruction. A cutoff must not hide an incomplete
  /// ledger — compare only to [ZarTradeObligation.remainingQuantity], never
  /// to a scoped historical remainder.
  static bool durableHistoryExplainsPersistedRemaining({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
  }) {
    final original = ZarExactDecimal.parse(obligation.originalQuantity);
    final remaining =
        ZarExactDecimal.parseSigned(obligation.remainingQuantity);
    final expectedFulfilled =
        original.add(ZarExactDecimal.parseSigned('-${remaining.toString()}'));
    if (expectedFulfilled.unscaled < BigInt.zero) {
      return false;
    }
    final recorded = _durableAffectingFulfilled(
      store: store,
      obligation: obligation,
    );
    return quantitiesEqual(
      expectedFulfilled.toString(),
      recorded.toString(),
    );
  }

  /// Reconstruct remaining for [obligation] under [scope].
  ///
  /// Incomplete / inconsistent fulfilment history never reports
  /// [ZarReportCompleteness.complete]. Existence of some fulfilment rows is
  /// not sufficient — durable history must explain persisted remaining
  /// (current) or justify a historical close (as-of).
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
    final closedByAsOf = asOf != null &&
        obligation.closedAt != null &&
        !obligation.closedAt!.isAfter(asOf);
    final mutated = !quantitiesEqual(
      obligation.originalQuantity,
      obligation.remainingQuantity,
    );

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
        if (f.at.isBefore(obligation.openedAt)) {
          historyIncomplete = true;
          noteFa = 'تاریخ مؤثر ایفا قبل از گشایش تعهد است.';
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

      // Persisted-state integrity is independent of asOf quantity filtering.
      // Incomplete durable history must stay INCOMPLETE under any cutoff.
      if (!durableHistoryExplainsPersistedRemaining(
        store: store,
        obligation: obligation,
      )) {
        historyIncomplete = true;
        noteFa ??=
            'تاریخچه ایفا با مانده پایدار تعهد سازگار نیست؛ بازسازی ناقص است.';
      }

      // Historical close requires obligation-specific evidence under this scope.
      if (closedByAsOf) {
        final durableToAsOf = _durableAffectingFulfilled(
          store: store,
          obligation: obligation,
          asOf: asOf,
        );
        final original = ZarExactDecimal.parse(obligation.originalQuantity);
        final explainedClose = quantitiesEqual(
          durableToAsOf.toString(),
          original.toString(),
        );
        // Operational close claims zero remaining; confirmed may stay open
        // when only provisional fulfilments closed the row.
        if (scope == ZarAccountingEffectScope.operational &&
            (!explainedClose || rem.unscaled != BigInt.zero)) {
          historyIncomplete = true;
          noteFa ??=
              'تعهد بسته‌شده بدون تاریخچه ایفای کافی برای مانده تاریخی.';
        }
        if (scope == ZarAccountingEffectScope.confirmed &&
            rem.unscaled == BigInt.zero &&
            !explainedClose) {
          // Confirmed zero without durable evidence covering original.
          historyIncomplete = true;
          noteFa ??=
              'مانده تأییدشده صفر بدون شواهد ایفای کافی برای این تعهد.';
        }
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

    // Historical as-of without fulfilment history: never auto-confirm zero
    // for a closed or mutated obligation.
    if (closedByAsOf || mutated) {
      return ZarScopedObligationQuantity(
        remainingQuantity: scope == ZarAccountingEffectScope.confirmed
            ? obligation.originalQuantity
            : (closedByAsOf ? '0' : obligation.remainingQuantity),
        completeness: ZarReportCompleteness.incomplete,
        noteFa: closedByAsOf
            ? 'تعهد بسته‌شده بدون تاریخچه ایفا؛ صفر تاریخی تأیید نمی‌شود.'
            : 'بدون تاریخچه ایفا، بازسازی تاریخی scoped ناقص است.',
      );
    }

    return ZarScopedObligationQuantity(
      remainingQuantity: obligation.remainingQuantity,
      completeness: ZarReportCompleteness.complete,
      noteFa: null,
    );
  }
}

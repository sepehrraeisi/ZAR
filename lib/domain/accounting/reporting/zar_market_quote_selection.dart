import '../../zar_domain_models.dart';
import 'zar_market_rate_quote.dart';

/// Result of selecting a market quote under documented E1-A policy.
///
/// Policy (explicit, no invented freshness TTL):
/// - Exact asset identity key.
/// - Compatible fineness when present on quote / identity.
/// - Canonical unit only (`g` / `gram` / `grams`) — never treat mithqal as grams.
/// - Source kind required (always on [ZarMarketRateQuote]); label optional.
/// - [quotedAt] must be ≤ valuation [asOf] (future quotes rejected).
/// - Max-age / freshness windows are **not** defined here (E1 Core / DECISION).
enum ZarMarketQuoteStatus { selected, unavailable, incompatibleUnit, futureDated }

class ZarMarketQuoteSelectionResult {
  const ZarMarketQuoteSelectionResult({
    required this.status,
    this.quote,
    this.noteFa,
  });

  final ZarMarketQuoteStatus status;
  final ZarMarketRateQuote? quote;
  final String? noteFa;

  bool get isSelected =>
      status == ZarMarketQuoteStatus.selected && quote != null;

  BigInt? get unitPriceToman => quote?.unitPriceToman;
}

/// Shared validated quote selection — used by financial summary and capital.
abstract final class ZarMarketQuoteSelection {
  static const canonicalGoldUnits = {'g', 'gram', 'grams'};

  static bool isCanonicalGoldUnit(String unitLabel) {
    final u = unitLabel.trim().toLowerCase();
    return canonicalGoldUnits.contains(u);
  }

  /// Reject mithqal and other non-gram labels — never silent convert.
  static bool looksLikeMithqal(String unitLabel) {
    final u = unitLabel.trim().toLowerCase();
    return u.contains('mithqal') ||
        u.contains('mesghal') ||
        u.contains('مثقال');
  }

  static ZarMarketQuoteSelectionResult selectGold750PerGram({
    required Iterable<ZarMarketRateQuote> quotes,
    required DateTime asOf,
    String? workspaceId,
  }) {
    final asOfUtc = asOf.toUtc();
    ZarMarketRateQuote? best;
    var sawFuture = false;
    var sawBadUnit = false;

    for (final q in quotes) {
      if (workspaceId != null &&
          workspaceId.isNotEmpty &&
          q.workspaceId != workspaceId) {
        continue;
      }
      if (q.assetIdentity.key != 'gold:750') continue;
      if (q.assetIdentity.assetType != ZarAssetType.gold) continue;
      if (q.fineness != null && q.fineness != '750') continue;
      if (q.unitPriceToman <= BigInt.zero) continue;

      if (looksLikeMithqal(q.unitLabel) || !isCanonicalGoldUnit(q.unitLabel)) {
        sawBadUnit = true;
        continue;
      }
      if (q.quotedAt.toUtc().isAfter(asOfUtc)) {
        sawFuture = true;
        continue;
      }

      if (best == null || q.quotedAt.isAfter(best.quotedAt)) {
        best = q;
      }
    }

    if (best != null) {
      return ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.selected,
        quote: best,
      );
    }
    if (sawBadUnit) {
      return const ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.incompatibleUnit,
        noteFa:
            'واحد نرخ طلای ۷۵۰ باید گرم (g/gram) باشد؛ مثقال به‌عنوان گرم پذیرفته نمی‌شود.',
      );
    }
    if (sawFuture) {
      return const ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.futureDated,
        noteFa: 'نرخ با تاریخ بعد از ارزش‌گذاری پذیرفته نمی‌شود.',
      );
    }
    return const ZarMarketQuoteSelectionResult(
      status: ZarMarketQuoteStatus.unavailable,
      noteFa: 'نرخ معتبر طلای ۷۵۰ برای تاریخ ارزش‌گذاری موجود نیست.',
    );
  }

  /// Filter quotes eligible for market valuation of [assetKey] at [asOf].
  /// Gold assets require canonical gram units; other assets keep existing
  /// nonempty unit labels without inventing conversion.
  static bool isEligibleForValuation({
    required ZarMarketRateQuote quote,
    required String assetKey,
    required DateTime asOf,
    String? workspaceId,
  }) {
    if (workspaceId != null &&
        workspaceId.isNotEmpty &&
        quote.workspaceId != workspaceId) {
      return false;
    }
    if (quote.assetIdentity.key != assetKey) return false;
    if (quote.unitPriceToman <= BigInt.zero) return false;
    if (quote.quotedAt.toUtc().isAfter(asOf.toUtc())) return false;

    if (assetKey.startsWith('gold:')) {
      if (looksLikeMithqal(quote.unitLabel)) return false;
      if (!isCanonicalGoldUnit(quote.unitLabel)) return false;
      final expectedFineness = assetKey.substring('gold:'.length);
      if (quote.fineness != null && quote.fineness != expectedFineness) {
        return false;
      }
    } else if (assetKey.startsWith('currency:') &&
        assetKey != 'currency:TOMAN') {
      if (!isFxNativeUnit(quote.unitLabel, assetKey)) return false;
    } else {
      if (quote.unitLabel.trim().isEmpty) return false;
    }
    return true;
  }

  /// Directional FX quotes are per native currency unit, never gold grams.
  static bool isFxNativeUnit(String unitLabel, String assetKey) {
    if (!assetKey.startsWith('currency:') || assetKey == 'currency:TOMAN') {
      return false;
    }
    final code = assetKey.substring('currency:'.length).trim().toUpperCase();
    final unit = unitLabel.trim();
    if (unit.isEmpty) return false;
    if (isCanonicalGoldUnit(unit) || looksLikeMithqal(unit)) return false;
    return unit.toUpperCase() == code;
  }

  /// Directional FX board quote. Display-only. No freshness TTL is defined.
  static ZarMarketQuoteSelectionResult selectFxDirectional({
    required Iterable<ZarMarketRateQuote> quotes,
    required String assetKey,
    required String direction,
    required DateTime asOf,
    String? workspaceId,
  }) {
    if (!assetKey.startsWith('currency:') || assetKey == 'currency:TOMAN') {
      return const ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.unavailable,
        noteFa: 'نقل‌قول جهتی فقط برای ارز خارجی است.',
      );
    }
    if (direction != 'buy' && direction != 'sell') {
      return const ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.unavailable,
        noteFa: 'جهت نقل‌قول ارز نامعتبر است.',
      );
    }
    ZarMarketRateQuote? best;
    var sawFuture = false;
    var sawMismatch = false;
    for (final q in quotes) {
      if (workspaceId != null &&
          workspaceId.isNotEmpty &&
          q.workspaceId != workspaceId) {
        continue;
      }
      if (q.assetIdentity.key != assetKey) {
        if (q.assetIdentity.key.startsWith('currency:')) sawMismatch = true;
        continue;
      }
      final quoteDir = ZarMarketRateQuote.resolvePersistedDirection(
        explicitDirection: q.direction,
        sourceLabel: q.sourceLabel,
      );
      if ((quoteDir ?? '') != direction) continue;
      if (q.quotedAt.toUtc().isAfter(asOf.toUtc())) {
        sawFuture = true;
        continue;
      }
      if (!isEligibleForValuation(
        quote: q,
        assetKey: assetKey,
        asOf: asOf,
        workspaceId: workspaceId,
      )) {
        continue;
      }
      if (best == null || q.quotedAt.toUtc().isAfter(best.quotedAt.toUtc())) {
        best = q;
      }
    }
    if (best != null) {
      return ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.selected,
        quote: best,
      );
    }
    if (sawFuture) {
      return const ZarMarketQuoteSelectionResult(
        status: ZarMarketQuoteStatus.futureDated,
        noteFa: 'نقل‌قول آینده برای ارزش بازار مجاز نیست.',
      );
    }
    return ZarMarketQuoteSelectionResult(
      status: sawMismatch
          ? ZarMarketQuoteStatus.unavailable
          : ZarMarketQuoteStatus.unavailable,
      noteFa: 'نقل‌قول جهتی ارز ناموجود است.',
    );
  }
}

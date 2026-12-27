import '../zar_domain_models.dart';

/// Exact agreed FX trade ratio. Posted consideration is [numeratorToman];
/// native quantity is [quantity]. A rounded display rate is never authoritative.
class ZarFxAgreedRateRatio {
  ZarFxAgreedRateRatio({
    required this.numeratorToman,
    required this.quantity,
    required this.direction,
    required this.source,
    required this.timestamp,
    required this.assetIdentityKey,
  }) {
    if (numeratorToman <= BigInt.zero) {
      throw const FormatException('مبلغ توافقی ارز باید مثبت باشد.');
    }
    final qty = ZarExactDecimal.parse(quantity);
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار توافقی ارز باید مثبت باشد.');
    }
    if (direction != 'buy' && direction != 'sell') {
      throw const FormatException('جهت نرخ توافقی باید خرید یا فروش باشد.');
    }
  }

  final BigInt numeratorToman;
  final String quantity;
  final String direction;
  final String source;
  final DateTime timestamp;
  final String assetIdentityKey;

  /// Reduced exact ratio `toman / native`. Non-terminating ratios stay as
  /// numerator/denominator; this is the authoritative agreed rate.
  ({BigInt numerator, BigInt denominator}) get reduced {
    final qty = ZarExactDecimal.parse(quantity);
    var num = numeratorToman * _pow10(qty.scale);
    var den = qty.unscaled;
    final g = num.gcd(den);
    if (g > BigInt.one) {
      num = num ~/ g;
      den = den ~/ g;
    }
    return (numerator: num, denominator: den);
  }

  String get exactRatioLabel {
    final r = reduced;
    return '${r.numerator}/${r.denominator}';
  }

  /// Half-up integer Toman per 1 native unit. Display only.
  BigInt get displayRoundedTomanPerUnit {
    final qty = ZarExactDecimal.parse(quantity);
    final scaledNum = numeratorToman * _pow10(qty.scale);
    final half = qty.unscaled ~/ BigInt.two;
    return (scaledNum + half) ~/ qty.unscaled;
  }

  static BigInt _pow10(int scale) {
    var n = BigInt.one;
    for (var i = 0; i < scale; i++) {
      n *= BigInt.from(10);
    }
    return n;
  }
}

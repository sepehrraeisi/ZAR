import '../zar_domain_models.dart';

/// Exact TOMAN ↔ IRR and gold weight/fineness conversions (ACC-12 / ACC-14).
///
/// Never uses binary floating-point. Weight mithqal conversion is distinct from
/// market quotation / mizane conversion (ACC-14 / market-quote rules).
abstract final class ZarExactMoneyAndMetal {
  /// Iranian rial scale: 1 TOMAN = 10 IRR (exact integer).
  static const irrPerToman = 10;

  static BigInt tomanToIrr(BigInt wholeTomans) =>
      wholeTomans * BigInt.from(irrPerToman);

  static BigInt irrToToman(BigInt irr) {
    final scale = BigInt.from(irrPerToman);
    if (irr.remainder(scale) != BigInt.zero) {
      throw const FormatException(
        'مبلغ ریال باید مضرب صحیح ۱۰ باشد تا به تومان دقیق تبدیل شود.',
      );
    }
    return irr ~/ scale;
  }

  /// Weight mithqal → grams using registered convention [zarGramsPerMesghal].
  static String weightMithqalToGrams(String mithqalQuantity) =>
      zarGoldWeightInGrams(mithqalQuantity, ZarGoldUnit.mesghal);

  /// Pure gold grams = weight × fineness / 1000 (exact).
  static String pureGoldGrams({
    required String weightGrams,
    required String fineness,
  }) {
    final f = _parseFineness(fineness);
    final w = ZarExactDecimal.parse(weightGrams);
    return w
        .multiply(ZarExactDecimal.parse(f.toString()))
        .divide(ZarExactDecimal.parse('1000'), decimalPlaces: 12)
        .toString();
  }

  /// Equivalent grams at [targetFineness] =
  /// weight × sourceFineness / targetFineness (exact).
  /// Does **not** mutate the original asset identity.
  static String equivalentFinenessGrams({
    required String weightGrams,
    required String sourceFineness,
    required String targetFineness,
  }) {
    final src = _parseFineness(sourceFineness);
    final tgt = _parseFineness(targetFineness);
    if (tgt == BigInt.zero) {
      throw const FormatException('عیار مقصد نامعتبر است.');
    }
    final w = ZarExactDecimal.parse(weightGrams);
    return w
        .multiply(ZarExactDecimal.parse(src.toString()))
        .divide(ZarExactDecimal.parse(tgt.toString()), decimalPlaces: 12)
        .toString();
  }

  static BigInt _parseFineness(String raw) {
    final t = raw.trim();
    if (!RegExp(r'^\d{3,4}$').hasMatch(t)) {
      throw FormatException('عیار نامعتبر: $raw');
    }
    final v = BigInt.parse(t);
    if (v <= BigInt.zero || v > BigInt.from(1000)) {
      throw FormatException('عیار خارج از محدوده: $raw');
    }
    return v;
  }
}

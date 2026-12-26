import '../../domain/zar_amount_parser.dart';
import '../../domain/zar_domain_models.dart';

/// Trusted FX Quick Add consideration and scale. Display rates never rewrite
/// an explicit agreed integer Toman total.
abstract final class ZarFxQuickAddConsideration {
  static int trustedMinorUnitScale(String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    if (code.isEmpty) {
      throw const FormatException('نوع ارز را انتخاب کنید.');
    }
    if (code == 'TOMAN' || code == 'IRR') return 0;
    final scale = ZarAmountParser.defaultCurrencyScales[code];
    if (scale == null) {
      throw FormatException('مقیاس واحد خرد ارز $code مورد اعتماد نیست.');
    }
    return scale;
  }

  /// Authoritative posted consideration is [totalToman] when present.
  /// A rounded display rate is never substituted for that integer amount.
  static BigInt resolveAgreedToman({
    required String amount,
    required String tomanRate,
    String? totalToman,
  }) {
    final explicit = (totalToman ?? '').trim();
    if (explicit.isNotEmpty) {
      final parsed = BigInt.parse(
        normalizeDecimal(explicit).split('.').first,
      );
      if (parsed <= BigInt.zero) {
        throw const FormatException('مبلغ توافقی ارز باید مثبت باشد.');
      }
      return parsed;
    }
    final rate = normalizeDecimal(tomanRate);
    if (rate.contains('.')) {
      throw const FormatException(
        'نرخ نمایشی گرد جایگزین مبلغ توافقی نمی‌شود؛ مبلغ تومان صحیح را وارد کنید.',
      );
    }
    return BigInt.from(
      ZarCurrencyDealPricing.calculate(
        amount: amount,
        tomanPerUnit: rate,
      ).totalToman.wholeTomans,
    );
  }
}

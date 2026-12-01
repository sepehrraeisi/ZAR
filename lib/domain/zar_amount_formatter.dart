import 'zar_domain_models.dart';

/// Persian UI label for a stored currency code (`TOMAN` → `تومان`).
String zarCurrencyCodeLabel(String? code) {
  final raw = (code ?? '').trim();
  if (raw.isEmpty) return '';
  if (raw.toUpperCase() == 'TOMAN') return 'تومان';
  return raw.toUpperCase();
}

/// Formats exact currency minor units without converting through `double`.
class ZarAmountFormatter {
  const ZarAmountFormatter._();
  static String toman(BigInt amount) =>
      '${_persianDigits(_group(amount.toString())).replaceAll(',', '٬')} تومان';

  static String currency(ZarCurrencyAmount value) {
    final scale = value.minorUnitScale;
    final raw = value.minorUnits.toString().padLeft(scale + 1, '0');
    final whole = scale == 0 ? raw : raw.substring(0, raw.length - scale);
    final fraction = scale == 0 ? '' : raw.substring(raw.length - scale);
    final groupedWhole = _group(whole);
    final hasFraction =
        fraction.isNotEmpty && RegExp(r'[1-9]').hasMatch(fraction);
    final number = hasFraction ? '$groupedWhole٫$fraction' : groupedWhole;

    // Keep the numeric value first and the unit/code second. Callers place
    // this string in an explicit LTR span when it is mixed with Persian text,
    // so bidi reordering cannot turn `۱۰٬۰۰۰ USD` into an ambiguous display.
    final formatted = '$number ${zarCurrencyCodeLabel(value.code)}';
    return _persianDigits(formatted).replaceAll(',', '٬');
  }

  static String _group(String digits) {
    final buffer = StringBuffer();
    final first = digits.length % 3;
    var index = 0;
    if (first != 0) {
      buffer.write(digits.substring(0, first));
      index = first;
    }
    while (index < digits.length) {
      if (buffer.isNotEmpty) buffer.write(',');
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }
    return buffer.toString();
  }

  static String _persianDigits(String input) {
    const latin = '0123456789';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    var result = input;
    for (var index = 0; index < latin.length; index++) {
      result = result.replaceAll(latin[index], persian[index]);
    }
    return result;
  }
}

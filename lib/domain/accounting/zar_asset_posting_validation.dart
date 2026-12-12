import '../zar_amount_parser.dart';
import '../zar_domain_models.dart';
import 'zar_asset_identity.dart';
import 'zar_exact_money_and_metal.dart';

/// Shared domain validation for asset quantities at real posting boundaries
/// (trade agreement, opening inventory, physical delivery) — ACC-13.
///
/// UI parsers are not authoritative. This contract reuses existing precision
/// conventions ([ZarAmountParser.defaultCurrencyScales], ExactDecimal, fineness
/// rules) and does not invent new industry policies.
abstract final class ZarAssetPostingValidation {
  /// Default minor-unit scale for a currency code (configured catalog may override).
  static int currencyMinorUnitScale(
    String code, {
    int? configuredScale,
  }) {
    final normalized = code.trim().toUpperCase();
    if (configuredScale != null) {
      if (configuredScale < 0 || configuredScale > 6) {
        throw const FormatException('مقیاس اعشار ارز پیکربندی‌شده نامعتبر است.');
      }
      return configuredScale;
    }
    if (normalized == 'TOMAN' || normalized == 'IRR') return 0;
    return ZarAmountParser.defaultCurrencyScales[normalized] ?? 2;
  }

  /// Validates identity + positive quantity + asset-specific precision/units.
  ///
  /// Returns the normalized unsigned quantity string (ExactDecimal form).
  static String requireValidPostingQuantity({
    required ZarAssetIdentity asset,
    required String quantity,
    String? unitLabel,
    int? currencyMinorUnitScale,
    Iterable<String>? configuredCurrencyCodes,
  }) {
    final raw = quantity.trim();
    if (raw.isEmpty) {
      throw const FormatException('مقدار دارایی الزامی است.');
    }
    if (raw.startsWith('-')) {
      throw const FormatException('مقدار دارایی نمی‌تواند منفی باشد.');
    }

    final parsed = ZarExactDecimal.parse(raw);
    if (parsed.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار دارایی باید مثبت باشد.');
    }

    _requireValidIdentity(asset, configuredCurrencyCodes: configuredCurrencyCodes);
    _requireCompatibleUnit(asset: asset, unitLabel: unitLabel);

    switch (asset.assetType) {
      case ZarAssetType.currency:
        final code = asset.key.substring('currency:'.length);
        final scale = ZarAssetPostingValidation.currencyMinorUnitScale(
          code,
          configuredScale: currencyMinorUnitScale,
        );
        // Enforce minor-unit precision via the same contract as currency entry.
        ZarAmountParser.currency(raw, code: code, minorUnitScale: scale);
      case ZarAssetType.coin:
        if (parsed.scale != 0) {
          throw const FormatException(
            'تعداد سکه باید عدد صحیح باشد؛ مقدار اعشاری مجاز نیست.',
          );
        }
      case ZarAssetType.gold:
      case ZarAssetType.silver:
        _requireMetalFineness(asset);
    }

    return parsed.toString();
  }

  static void _requireValidIdentity(
    ZarAssetIdentity asset, {
    Iterable<String>? configuredCurrencyCodes,
  }) {
    // Re-parse to reject empty / unsupported key shapes.
    final again = ZarAssetIdentity.parse(asset.key);
    if (again.key != asset.key) {
      throw FormatException('شناسه دارایی نامعتبر: ${asset.key}');
    }
    if (asset.assetType == ZarAssetType.currency) {
      final code = asset.key.substring('currency:'.length).trim();
      if (code.isEmpty) {
        throw const FormatException('کد ارز الزامی است.');
      }
      if (configuredCurrencyCodes != null) {
        final allowed = {
          for (final c in configuredCurrencyCodes) c.trim().toUpperCase(),
        };
        // Empty allow-list means "no catalog supplied" — do not invent a ban.
        if (allowed.isNotEmpty && !allowed.contains(code)) {
          throw FormatException('ارز پیکربندی‌نشده یا پشتیبانی‌نشده: $code');
        }
      }
    }
    if (asset.assetType == ZarAssetType.coin) {
      final id = asset.key.substring('coin:'.length).trim();
      if (id.isEmpty) {
        throw const FormatException('شناسه سکه الزامی است.');
      }
    }
  }

  static void _requireMetalFineness(ZarAssetIdentity asset) {
    final prefix = asset.assetType == ZarAssetType.gold ? 'gold:' : 'silver:';
    final fineness = asset.key.substring(prefix.length);
    if (fineness == 'unknown' || fineness.trim().isEmpty) {
      throw const FormatException('عیار فلز برای ثبت الزامی است.');
    }
    // Reuse exact metal fineness rules (3–4 digit, 1..1000).
    ZarExactMoneyAndMetal.pureGoldGrams(weightGrams: '1', fineness: fineness);
  }

  static void _requireCompatibleUnit({
    required ZarAssetIdentity asset,
    String? unitLabel,
  }) {
    if (unitLabel == null || unitLabel.trim().isEmpty) return;
    final u = unitLabel.trim().toLowerCase();
    switch (asset.assetType) {
      case ZarAssetType.currency:
        final code = asset.key.substring('currency:'.length).toLowerCase();
        if (u != code && u != 'currency' && u != 'fx') {
          throw FormatException(
            'واحد مقدار با ارز سازگار نیست (انتظار: $code).',
          );
        }
      case ZarAssetType.gold:
      case ZarAssetType.silver:
        const ok = {'gram', 'g', 'grams', 'mesghal', 'mithqal', 'مثقال', 'گرم'};
        if (!ok.contains(u)) {
          throw FormatException('واحد وزن فلز نامعتبر است: $unitLabel');
        }
      case ZarAssetType.coin:
        const ok = {
          'piece',
          'pieces',
          'count',
          'coin',
          'عدد',
          'سکه',
        };
        if (!ok.contains(u) &&
            u != asset.key.substring('coin:'.length).toLowerCase()) {
          throw FormatException('واحد تعداد سکه نامعتبر است: $unitLabel');
        }
    }
  }
}

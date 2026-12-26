import '../zar_amount_parser.dart';
import '../zar_domain_models.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_asset_identity.dart';
import 'zar_exact_money_and_metal.dart';
import 'zar_inventory_accounting.dart';

/// Canonical quantity after posting-boundary validation.
///
/// Metal weights are grams. [sourceUnit] keeps the submitted unit when it
/// differed (provenance); accounting effects use [quantity] and [unitLabel].
class ZarCanonicalPostingQuantity {
  const ZarCanonicalPostingQuantity({
    required this.quantity,
    required this.unitLabel,
    this.sourceUnit,
  });

  final String quantity;
  final String unitLabel;
  final String? sourceUnit;
}

/// Shared domain validation for asset quantities at real posting boundaries
/// (trade agreement, opening inventory, physical delivery) — ACC-13.
///
/// UI parsers are not authoritative. Currency scale comes from the built-in
/// register or a trusted workspace catalog — never from the caller payload.
/// Weight mithqal/mesghal is converted once to grams ([zarGramsPerMesghal]).
abstract final class ZarAssetPostingValidation {
  static const builtInCurrencyCodes = {
    'TOMAN',
    'IRR',
    'USD',
    'EUR',
    'AED',
    'TRY',
    'GBP',
    'CAD',
  };

  static const _gramUnits = {'gram', 'g', 'grams', 'گرم'};
  static const _mithqalUnits = {'mesghal', 'mithqal', 'مثقال'};

  /// Authoritative minor-unit scale. Caller-supplied scales are ignored.
  ///
  /// Built-ins use the registered scale (TOMAN/IRR = 0, others from
  /// [ZarAmountParser.defaultCurrencyScales]). A trusted custom code that is
  /// not in that register uses the existing non-TOMAN scale of 2.
  static int authoritativeMinorUnitScale(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized == 'TOMAN' || normalized == 'IRR') return 0;
    return ZarAmountParser.defaultCurrencyScales[normalized] ?? 2;
  }

  /// Validates identity + positive quantity + asset-specific precision/units.
  ///
  /// Returns canonical quantity. Mithqal input is converted to grams once.
  /// Gram input is not converted again.
  static ZarCanonicalPostingQuantity requireValidPostingQuantity({
    required ZarAssetIdentity asset,
    required String quantity,
    String? unitLabel,
    Iterable<String>? trustedCurrencyCodes,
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

    _requireValidIdentity(asset, trustedCurrencyCodes: trustedCurrencyCodes);
    _requireCompatibleUnit(asset: asset, unitLabel: unitLabel);

    switch (asset.assetType) {
      case ZarAssetType.currency:
        final code = asset.key.substring('currency:'.length);
        final scale = authoritativeMinorUnitScale(code);
        ZarAmountParser.currency(raw, code: code, minorUnitScale: scale);
        return ZarCanonicalPostingQuantity(
          quantity: parsed.toString(),
          unitLabel: code,
          sourceUnit: unitLabel,
        );
      case ZarAssetType.coin:
        if (parsed.scale != 0) {
          throw const FormatException(
            'تعداد سکه باید عدد صحیح باشد؛ مقدار اعشاری مجاز نیست.',
          );
        }
        return ZarCanonicalPostingQuantity(
          quantity: parsed.toString(),
          unitLabel: 'piece',
          sourceUnit: unitLabel,
        );
      case ZarAssetType.gold:
      case ZarAssetType.silver:
        _requireMetalFineness(asset);
        return _canonicalMetalQuantity(parsed, unitLabel);
      case ZarAssetType.manufacturedGold:
        ZarAccountingFeatureFlags.assertManufacturedPurchaseReceiveAllowed(
          asset,
          actionFa: 'مقدارگذاری',
        );
        if (asset.isManufacturedSku) {
          throw const FormatException(
            'SKU-WAC طلای ساخته‌شده موکول است؛ فقط قطعه یکتا در B3 مجاز است.',
          );
        }
        // Unique piece: quantity is sealed net alloy grams (design A–D).
        _requireMetalFinenessForManufactured(asset);
        return _canonicalMetalQuantity(parsed, unitLabel);
      case ZarAssetType.jewelry:
        ZarAccountingFeatureFlags.assertJewelryFinancialPostingAllowed(
          asset,
          actionFa: 'مقدارگذاری',
        );
        ZarJewelryIdentityGate.requireStructural(asset);
        if (parsed.scale != 0 || parsed.toString() != '1') {
          throw const FormatException(
            'قطعه یکتای جواهر تفکیک‌ناپذیر است؛ تعداد باید دقیقاً ۱ باشد.',
          );
        }
        return ZarCanonicalPostingQuantity(
          quantity: '1',
          unitLabel: 'piece',
          sourceUnit: unitLabel,
        );
    }
  }

  static ZarCanonicalPostingQuantity _canonicalMetalQuantity(
    ZarExactDecimal parsed,
    String? unitLabel,
  ) {
    final unit = (unitLabel ?? 'gram').trim().toLowerCase();
    if (_mithqalUnits.contains(unit)) {
      final grams = ZarExactMoneyAndMetal.weightMithqalToGrams(parsed.toString());
      if (ZarExactDecimal.parse(grams).unscaled <= BigInt.zero) {
        throw const FormatException('مقدار دارایی باید مثبت باشد.');
      }
      return ZarCanonicalPostingQuantity(
        quantity: grams,
        unitLabel: 'gram',
        sourceUnit: unitLabel,
      );
    }
    if (_gramUnits.contains(unit)) {
      return ZarCanonicalPostingQuantity(
        quantity: parsed.toString(),
        unitLabel: 'gram',
        sourceUnit: unitLabel,
      );
    }
    throw FormatException('واحد وزن فلز نامعتبر است: $unitLabel');
  }

  static void _requireValidIdentity(
    ZarAssetIdentity asset, {
    Iterable<String>? trustedCurrencyCodes,
  }) {
    // Re-parse to reject empty / unsupported key shapes.
    final again = ZarAssetIdentity.parse(asset.key);
    if (again.key != asset.key) {
      throw FormatException('شناسه دارایی نامعتبر: ${asset.key}');
    }
    if (asset.assetType == ZarAssetType.currency) {
      final code = asset.key.substring('currency:'.length).trim().toUpperCase();
      if (code.isEmpty) {
        throw const FormatException('کد ارز الزامی است.');
      }
      final allowed = {
        for (final c in (trustedCurrencyCodes ?? builtInCurrencyCodes))
          c.trim().toUpperCase(),
      };
      if (!allowed.contains(code)) {
        throw FormatException('ارز پیکربندی‌نشده یا پشتیبانی‌نشده: $code');
      }
    }
    if (asset.assetType == ZarAssetType.coin) {
      ZarCoinIdentityGate.requireStructural(asset);
    }
    if (asset.assetType == ZarAssetType.silver) {
      ZarSilverIdentityGate.requireStructural(asset);
    }
    if (asset.assetType == ZarAssetType.jewelry) {
      ZarJewelryIdentityGate.requireStructural(asset);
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

  /// Manufactured piece identity carries fineness on the sealed catalog, not
  /// in the `mgold:piece:` key — quantity validation only checks enablement.
  static void _requireMetalFinenessForManufactured(ZarAssetIdentity asset) {
    if (!asset.isManufacturedPiece && !asset.isManufacturedSku) {
      throw FormatException('شناسه دارایی نامعتبر: ${asset.key}');
    }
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
      case ZarAssetType.manufacturedGold:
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
      case ZarAssetType.jewelry:
        const ok = {'piece', 'pieces', 'count', 'عدد', 'قطعه'};
        if (!ok.contains(u)) {
          throw FormatException('واحد قطعه جواهر نامعتبر است: $unitLabel');
        }
    }
  }
}

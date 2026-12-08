import '../zar_domain_models.dart';

/// Stable multi-asset identity for quantity ledger lines.
class ZarAssetIdentity {
  const ZarAssetIdentity._(this.key, this.assetType);

  factory ZarAssetIdentity.currency(String code) {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) {
      throw const FormatException('کد ارز الزامی است.');
    }
    return ZarAssetIdentity._('currency:$c', ZarAssetType.currency);
  }

  factory ZarAssetIdentity.gold({String? fineness}) => ZarAssetIdentity._(
    'gold:${fineness ?? 'unknown'}',
    ZarAssetType.gold,
  );

  factory ZarAssetIdentity.silver({String? fineness}) => ZarAssetIdentity._(
    'silver:${fineness ?? zarDefaultSilverFineness}',
    ZarAssetType.silver,
  );

  factory ZarAssetIdentity.coin(String identity) =>
      ZarAssetIdentity._('coin:$identity', ZarAssetType.coin);

  factory ZarAssetIdentity.parse(String key) {
    final k = key.trim();
    if (k.startsWith('currency:')) {
      return ZarAssetIdentity.currency(k.substring('currency:'.length));
    }
    if (k.startsWith('gold:')) {
      return ZarAssetIdentity.gold(fineness: k.substring('gold:'.length));
    }
    if (k.startsWith('silver:')) {
      return ZarAssetIdentity.silver(fineness: k.substring('silver:'.length));
    }
    if (k.startsWith('coin:')) {
      return ZarAssetIdentity.coin(k.substring('coin:'.length));
    }
    throw FormatException('شناسه دارایی نامعتبر: $key');
  }

  final String key;
  final ZarAssetType assetType;

  @override
  bool operator ==(Object other) =>
      other is ZarAssetIdentity && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => key;
}

/// Exact quantity string (ZarExactDecimal-compatible) or integer count.
class ZarAssetQuantity {
  ZarAssetQuantity({
    required this.amount,
    required this.unitLabel,
    this.allowSignedDelta = false,
  }) {
    final raw = amount.trim();
    if (raw.startsWith('-') && !allowSignedDelta) {
      throw const FormatException(
        'مقدار دارایی در فرم معامله نمی‌تواند منفی باشد.',
      );
    }
    // Signed parse only for movement deltas; trade form amounts stay unsigned.
    if (allowSignedDelta) {
      ZarExactDecimal.parseSigned(raw);
    } else {
      ZarExactDecimal.parse(raw);
    }
    if (unitLabel.trim().isEmpty) {
      throw const FormatException('واحد مقدار الزامی است.');
    }
  }

  /// Normalized decimal string; may be signed for deltas when allowed.
  final String amount;
  final String unitLabel;
  final bool allowSignedDelta;

  Map<String, Object?> toMap() => {
    'amount': amount,
    'unitLabel': unitLabel,
    'allowSignedDelta': allowSignedDelta,
  };

  factory ZarAssetQuantity.fromMap(Map<String, Object?> map) => ZarAssetQuantity(
    amount: map['amount']! as String,
    unitLabel: map['unitLabel']! as String,
    allowSignedDelta: map['allowSignedDelta'] as bool? ?? false,
  );
}

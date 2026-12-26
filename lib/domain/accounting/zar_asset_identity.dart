import '../zar_domain_models.dart';

/// Stable multi-asset identity for quantity ledger lines.
class ZarAssetIdentity {
  const ZarAssetIdentity._(this.key, this.assetType);

  static const manufacturedPiecePrefix = 'mgold:piece:';
  static const manufacturedSkuPrefix = 'mgold:sku:';
  static const jewelryPiecePrefix = 'jewelry:piece:';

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

  /// Unique manufactured piece: `mgold:piece:<pieceId>` (indivisible).
  factory ZarAssetIdentity.manufacturedPiece(String pieceId) {
    final id = assertManufacturedIdSegment(pieceId, label: 'pieceId');
    return ZarAssetIdentity._(
      '$manufacturedPiecePrefix$id',
      ZarAssetType.manufacturedGold,
    );
  }

  /// Unique jewelry piece: `jewelry:piece:<pieceId>` (indivisible count 1).
  factory ZarAssetIdentity.jewelryPiece(String pieceId) {
    final id = assertJewelryIdSegment(pieceId, label: 'pieceId');
    return ZarAssetIdentity._(
      '$jewelryPiecePrefix$id',
      ZarAssetType.jewelry,
    );
  }

  /// Fungible manufactured SKU lot identity: `mgold:sku:<skuId>`.
  ///
  /// SKU-WAC / financial SKU posting remain disabled until later packages.
  factory ZarAssetIdentity.manufacturedSku(String skuId) {
    final id = assertManufacturedIdSegment(skuId, label: 'skuId');
    return ZarAssetIdentity._(
      '$manufacturedSkuPrefix$id',
      ZarAssetType.manufacturedGold,
    );
  }

  factory ZarAssetIdentity.parse(String key) {
    final k = key.trim();
    if (k.isEmpty) {
      throw const FormatException('شناسه دارایی خالی است.');
    }
    // Raw canonical jewelry identity must not hide unauthorized whitespace.
    if (key != k &&
        (key.contains('jewelry:') || k.startsWith('jewelry:'))) {
      throw FormatException(
        'شناسه جواهر نباید فاصلهٔ ابتدا/انتها داشته باشد.',
      );
    }
    if (k.startsWith(manufacturedPiecePrefix)) {
      final id = k.substring(manufacturedPiecePrefix.length);
      return ZarAssetIdentity.manufacturedPiece(id);
    }
    if (k.startsWith(manufacturedSkuPrefix)) {
      final id = k.substring(manufacturedSkuPrefix.length);
      return ZarAssetIdentity.manufacturedSku(id);
    }
    if (k.startsWith('mgold:')) {
      throw FormatException(
        'شناسه طلای ساخته‌شده نامعتبر است (فقط mgold:piece: یا mgold:sku:): $key',
      );
    }
    if (k.startsWith(jewelryPiecePrefix)) {
      final id = k.substring(jewelryPiecePrefix.length);
      return ZarAssetIdentity.jewelryPiece(id);
    }
    if (k.startsWith('jewelry:')) {
      throw FormatException(
        'شناسه جواهر نامعتبر است (فقط jewelry:piece:): $key',
      );
    }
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

  /// Rejects empty / whitespace / colon-bearing manufactured id segments.
  static String assertManufacturedIdSegment(
    String raw, {
    required String label,
  }) {
    final id = raw.trim();
    if (id.isEmpty) {
      throw FormatException('$label طلای ساخته‌شده الزامی است.');
    }
    if (id != raw) {
      throw FormatException('$label نباید فاصلهٔ ابتدا/انتها داشته باشد.');
    }
    if (id.contains(':')) {
      throw FormatException('$label نمی‌تواند شامل جداکننده : باشد.');
    }
    return id;
  }

  final String key;
  final ZarAssetType assetType;

  bool get isManufacturedGold => assetType == ZarAssetType.manufacturedGold;
  bool get isManufacturedPiece => key.startsWith(manufacturedPiecePrefix);
  bool get isManufacturedSku => key.startsWith(manufacturedSkuPrefix);
  bool get isMeltedGold => assetType == ZarAssetType.gold;
  bool get isJewelryPiece =>
      assetType == ZarAssetType.jewelry && key.startsWith(jewelryPiecePrefix);

  String? get manufacturedId {
    if (isManufacturedPiece) {
      return key.substring(manufacturedPiecePrefix.length);
    }
    if (isManufacturedSku) {
      return key.substring(manufacturedSkuPrefix.length);
    }
    return null;
  }

  String? get jewelryPieceId {
    if (!isJewelryPiece) return null;
    return key.substring(jewelryPiecePrefix.length);
  }

  /// Rejects empty / whitespace / colon-bearing jewelry piece id segments.
  static String assertJewelryIdSegment(
    String raw, {
    required String label,
  }) {
    final id = raw.trim();
    if (id.isEmpty) {
      throw FormatException('$label جواهر الزامی است.');
    }
    if (id != raw) {
      throw FormatException('$label نباید فاصلهٔ ابتدا/انتها داشته باشد.');
    }
    if (RegExp(r'\s').hasMatch(id)) {
      throw FormatException('$label نباید فاصله داشته باشد.');
    }
    if (id.contains(':')) {
      throw FormatException('$label نمی‌تواند شامل جداکننده : باشد.');
    }
    if (id.startsWith('gold:') ||
        id.startsWith('silver:') ||
        id.startsWith('coin:') ||
        id.startsWith('currency:') ||
        id.startsWith('mgold:')) {
      throw FormatException('$label جواهر نباید به خانواده دارایی دیگری نگاشت شود.');
    }
    return id;
  }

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

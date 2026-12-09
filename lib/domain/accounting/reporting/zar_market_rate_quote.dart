import '../zar_asset_identity.dart';

enum ZarMarketRateSourceKind { manual, external }

/// Managerial market quote — never posts journals by itself.
class ZarMarketRateQuote {
  ZarMarketRateQuote({
    required this.quoteId,
    required this.workspaceId,
    required this.assetIdentity,
    required this.unitPriceToman,
    required this.quotedAt,
    required this.sourceKind,
    this.fineness,
    this.unitLabel = 'g',
    this.sourceLabel,
    this.actorId,
  }) {
    if (quoteId.trim().isEmpty || workspaceId.trim().isEmpty) {
      throw const FormatException('نقل‌قول نرخ بازار ناقص است.');
    }
    if (unitPriceToman <= BigInt.zero) {
      throw const FormatException('نرخ بازار باید مثبت باشد.');
    }
  }

  final String quoteId;
  final String workspaceId;
  final ZarAssetIdentity assetIdentity;
  final BigInt unitPriceToman;
  final DateTime quotedAt;
  final ZarMarketRateSourceKind sourceKind;
  final String? fineness;
  final String unitLabel;
  final String? sourceLabel;
  final String? actorId;

  Map<String, Object?> toMap() => {
        'quoteId': quoteId,
        'workspaceId': workspaceId,
        'assetIdentityKey': assetIdentity.key,
        'unitPriceToman': unitPriceToman.toString(),
        'quotedAt': quotedAt.toUtc().toIso8601String(),
        'sourceKind': sourceKind.name,
        'fineness': fineness,
        'unitLabel': unitLabel,
        'sourceLabel': sourceLabel,
        'actorId': actorId,
      };

  factory ZarMarketRateQuote.fromMap(Map<String, Object?> map) =>
      ZarMarketRateQuote(
        quoteId: map['quoteId']! as String,
        workspaceId: map['workspaceId']! as String,
        assetIdentity: ZarAssetIdentity.parse(
          map['assetIdentityKey']! as String,
        ),
        unitPriceToman: BigInt.parse(map['unitPriceToman']! as String),
        quotedAt: DateTime.parse(map['quotedAt']! as String).toUtc(),
        sourceKind: ZarMarketRateSourceKind.values.byName(
          map['sourceKind']! as String,
        ),
        fineness: map['fineness'] as String?,
        unitLabel: (map['unitLabel'] as String?) ?? 'g',
        sourceLabel: map['sourceLabel'] as String?,
        actorId: map['actorId'] as String?,
      );
}

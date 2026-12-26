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
    this.direction,
  }) {
    final dir = (direction ?? '').trim();
    if (dir.isNotEmpty && dir != 'buy' && dir != 'sell') {
      throw const FormatException('جهت نقل‌قول ارز باید خرید یا فروش باشد.');
    }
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

  /// Optional FX board side. Display-only; never posts journals.
  final String? direction;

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
        if ((direction ?? '').trim().isNotEmpty) 'direction': direction,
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
        direction: map['direction'] as String?,
      );

  /// Persist source independently of direction. A source label that begins
  /// with `fxdir:` must not override an explicit quote direction.
  static String encodePersistedSourceLabel({
    String? sourceLabel,
    String? direction,
  }) {
    final decoded = decodePersistedSourceLabel(sourceLabel);
    final cleaned = (decoded.sourceLabel ?? '').trim();
    if (cleaned.isNotEmpty) return cleaned;
    final raw = (sourceLabel ?? '').trim();
    if (raw.startsWith('fxdir:')) return '';
    return raw;
  }

  static ({String? direction, String? sourceLabel}) decodePersistedSourceLabel(
    String? raw,
  ) {
    final value = (raw ?? '').trim();
    if (!value.startsWith('fxdir:')) {
      return (direction: null, sourceLabel: raw);
    }
    final rest = value.substring('fxdir:'.length);
    final split = rest.split('|');
    final dir = split.first.trim();
    final label = split.length > 1 ? split.sublist(1).join('|') : null;
    return (
      direction: dir == 'buy' || dir == 'sell' ? dir : null,
      sourceLabel: (label ?? '').trim().isEmpty ? null : label,
    );
  }

  /// Dedicated persisted direction wins over any `fxdir:` source prefix.
  static String? resolvePersistedDirection({
    String? explicitDirection,
    String? sourceLabel,
  }) {
    final explicit = (explicitDirection ?? '').trim();
    if (explicit == 'buy' || explicit == 'sell') return explicit;
    return decodePersistedSourceLabel(sourceLabel).direction;
  }
}

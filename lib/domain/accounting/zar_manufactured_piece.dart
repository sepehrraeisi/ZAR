import '../zar_domain_models.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';

/// Sealed manufactured piece / SKU catalog attributes (E2-B1 foundation).
///
/// Financial purchase/sale posting remains unavailable until later B3/B4 slices.
/// Unique pieces are indivisible (`pieceCount == 1`). SKU-WAC is deferred.
class ZarManufacturedPieceRecord {
  ZarManufacturedPieceRecord({
    required this.workspaceId,
    required this.identity,
    required this.pieceCount,
    required this.grossGrams,
    required this.nonMetalGrams,
    required this.netAlloyGrams,
    required this.fineness,
    required this.pureMetalGrams,
    required this.ownership,
    required this.cashboxId,
    this.skuId,
    this.productLabel,
    DateTime? sealedAt,
  }) : sealedAt = (sealedAt ?? DateTime.now()).toUtc() {
    ZarManufacturedPieceContract.validate(
      workspaceId: workspaceId,
      identity: identity,
      pieceCount: pieceCount,
      grossGrams: grossGrams,
      nonMetalGrams: nonMetalGrams,
      netAlloyGrams: netAlloyGrams,
      fineness: fineness,
      pureMetalGrams: pureMetalGrams,
      ownership: ownership,
      cashboxId: cashboxId,
      skuId: skuId,
    );
  }

  final String workspaceId;
  final ZarAssetIdentity identity;
  final int pieceCount;
  final String grossGrams;
  final String nonMetalGrams;
  final String netAlloyGrams;
  final String fineness;
  final String pureMetalGrams;
  final ZarOwnershipKind ownership;
  final String cashboxId;
  final String? skuId;
  final String? productLabel;
  final DateTime sealedAt;

  bool get isUniquePiece => identity.isManufacturedPiece;
  bool get isSkuLot => identity.isManufacturedSku;

  Map<String, Object?> toMap() => {
        'workspaceId': workspaceId,
        'identityKey': identity.key,
        'pieceCount': pieceCount,
        'grossGrams': grossGrams,
        'nonMetalGrams': nonMetalGrams,
        'netAlloyGrams': netAlloyGrams,
        'fineness': fineness,
        'pureMetalGrams': pureMetalGrams,
        'ownership': ownership.name,
        'cashboxId': cashboxId,
        'skuId': skuId,
        'productLabel': productLabel,
        'sealedAt': sealedAt.toIso8601String(),
      };

  factory ZarManufacturedPieceRecord.fromMap(Map<String, Object?> map) {
    final ownershipName = (map['ownership'] as String?)?.trim() ?? '';
    return ZarManufacturedPieceRecord(
      workspaceId: (map['workspaceId'] as String?) ?? '',
      identity: ZarAssetIdentity.parse((map['identityKey'] as String?) ?? ''),
      pieceCount: map['pieceCount'] is int
          ? map['pieceCount'] as int
          : int.parse('${map['pieceCount']}'),
      grossGrams: (map['grossGrams'] as String?) ?? '',
      nonMetalGrams: (map['nonMetalGrams'] as String?) ?? '',
      netAlloyGrams: (map['netAlloyGrams'] as String?) ?? '',
      fineness: (map['fineness'] as String?) ?? '',
      pureMetalGrams: (map['pureMetalGrams'] as String?) ?? '',
      ownership: ZarOwnershipKind.values.byName(ownershipName),
      cashboxId: (map['cashboxId'] as String?) ?? '',
      skuId: map['skuId'] as String?,
      productLabel: map['productLabel'] as String?,
      sealedAt: DateTime.parse((map['sealedAt'] as String?) ?? ''),
    );
  }

  /// Rejects any sealed-field mutation attempt (B1 immutable seal).
  void assertSealedUnchanged(ZarManufacturedPieceRecord other) {
    if (workspaceId != other.workspaceId ||
        identity.key != other.identity.key ||
        pieceCount != other.pieceCount ||
        grossGrams != other.grossGrams ||
        nonMetalGrams != other.nonMetalGrams ||
        netAlloyGrams != other.netAlloyGrams ||
        fineness != other.fineness ||
        pureMetalGrams != other.pureMetalGrams ||
        ownership != other.ownership ||
        cashboxId != other.cashboxId ||
        skuId != other.skuId) {
      throw const FormatException(
        'ویژگی‌های مهر‌شده قطعه طلای ساخته‌شده قابل تغییر نیست.',
      );
    }
  }
}

/// Validation + pure-metal arithmetic for manufactured identities (exact decimal).
abstract final class ZarManufacturedPieceContract {
  static void validate({
    required String workspaceId,
    required ZarAssetIdentity identity,
    required int pieceCount,
    required String grossGrams,
    required String nonMetalGrams,
    required String netAlloyGrams,
    required String fineness,
    required String pureMetalGrams,
    required ZarOwnershipKind ownership,
    required String cashboxId,
    String? skuId,
  }) {
    if (workspaceId.trim().isEmpty) {
      throw const FormatException('شناسه فضای کاری الزامی است.');
    }
    if (!identity.isManufacturedGold) {
      throw const FormatException(
        'رکورد قطعه فقط برای هویت mgold مجاز است.',
      );
    }
    if (cashboxId.trim().isEmpty) {
      throw const FormatException('صندوق/مکان نگهداری الزامی است.');
    }
    if (pieceCount < 1) {
      throw const FormatException('تعداد قطعه باید عدد صحیح مثبت باشد.');
    }
    if (identity.isManufacturedPiece && pieceCount != 1) {
      throw const FormatException(
        'قطعه یکتا تفکیک‌ناپذیر است؛ تعداد باید دقیقاً ۱ باشد.',
      );
    }
    if (skuId != null) {
      ZarAssetIdentity.assertManufacturedIdSegment(skuId, label: 'skuId');
      if (identity.isManufacturedSku && identity.manufacturedId != skuId) {
        throw const FormatException(
          'skuId با هویت mgold:sku هم‌خوان نیست.',
        );
      }
    }

    final g = _requireNonNegativeWeight(grossGrams, 'وزن ناخالص');
    final s = _requireNonNegativeWeight(nonMetalGrams, 'وزن غیر فلز');
    final n = _requirePositiveWeight(netAlloyGrams, 'وزن خالص آلیاژ');
    final expectedNet =
        g.add(ZarExactDecimal.parseSigned('-${s.toString()}'));
    if (expectedNet.toString() != n.toString()) {
      throw const FormatException(
        'وزن خالص باید برابر وزن ناخالص منهای غیر فلز باشد.',
      );
    }
    if (expectedNet.unscaled <= BigInt.zero) {
      throw const FormatException(
        'وزن ناخالص باید از وزن غیر فلز بزرگ‌تر باشد.',
      );
    }

    final f = ZarExactDecimal.parse(fineness.trim());
    if (f.unscaled <= BigInt.zero) {
      throw const FormatException('عیار باید بزرگ‌تر از صفر باشد.');
    }
    final cmp = f
        .add(ZarExactDecimal.parseSigned('-1000'))
        .unscaled;
    if (cmp > BigInt.zero) {
      throw const FormatException('عیار نمی‌تواند از ۱۰۰۰ بیشتر باشد.');
    }

    final expectedPure = computePureMetalGrams(
      netAlloyGrams: netAlloyGrams,
      fineness: fineness,
    );
    final givenPure = ZarExactDecimal.parse(pureMetalGrams.trim()).toString();
    if (givenPure != ZarExactDecimal.parse(expectedPure).toString()) {
      throw FormatException(
        'معادل فلز خالص نادرست است؛ انتظار: $expectedPure',
      );
    }

    // Touch ownership to keep sealed enum in the contract surface.
    if (ownership != ZarOwnershipKind.owned &&
        ownership != ZarOwnershipKind.consignment) {
      throw const FormatException('مالکیت نامعتبر است.');
    }
  }

  /// Exact pure-metal grams: `P = N × F × 0.001` (ExactDecimal multiply only).
  ///
  /// No divide-with-decimalPlaces rounding. Silent rounding to zero is rejected
  /// when N>0 and F>0 would imply P>0.
  static String computePureMetalGrams({
    required String netAlloyGrams,
    required String fineness,
  }) {
    final n = ZarExactDecimal.parse(netAlloyGrams.trim());
    final f = ZarExactDecimal.parse(fineness.trim());
    if (n.unscaled <= BigInt.zero || f.unscaled <= BigInt.zero) {
      throw const FormatException('وزن خالص و عیار باید مثبت باشند.');
    }
    final p = n
        .multiply(f)
        .multiply(ZarExactDecimal.parse('0.001'));
    if (p.unscaled <= BigInt.zero) {
      throw const FormatException(
        'معادل فلز خالص پس از محاسبه دقیق صفر شد؛ ورودی رد شد.',
      );
    }
    return p.toString();
  }

  static ZarExactDecimal _requireNonNegativeWeight(String raw, String label) {
    final t = raw.trim();
    if (t.isEmpty) {
      throw FormatException('$label الزامی است.');
    }
    if (t.startsWith('-')) {
      throw FormatException('$label نمی‌تواند منفی باشد.');
    }
    return ZarExactDecimal.parse(t);
  }

  static ZarExactDecimal _requirePositiveWeight(String raw, String label) {
    final v = _requireNonNegativeWeight(raw, label);
    if (v.unscaled <= BigInt.zero) {
      throw FormatException('$label باید بزرگ‌تر از صفر باشد.');
    }
    return v;
  }
}

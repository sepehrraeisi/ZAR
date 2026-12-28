import '../zar_domain_models.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_exact_money_and_metal.dart';

/// Workspace-scoped unique jewelry piece catalog record (E2-G bounded DEV).
///
/// Catalog identity is not proof of currently owned stock. At most one active
/// physical instance may exist across cashboxes and ownership kinds.
class ZarJewelryPieceRecord {
  ZarJewelryPieceRecord({
    required this.workspaceId,
    required this.pieceId,
    required this.metalNetGrams,
    required this.stoneCarats,
    required this.metalFineness,
    required this.ownership,
    required this.cashboxId,
    this.serial,
    this.certificate,
    this.sku,
    this.active = false,
    DateTime? sealedAt,
  }) : sealedAt = (sealedAt ?? DateTime.now()).toUtc() {
    ZarJewelryPieceContract.validate(this);
  }

  final String workspaceId;
  final String pieceId;
  final String metalNetGrams;
  final String stoneCarats;
  final String metalFineness;
  final ZarOwnershipKind ownership;
  final String cashboxId;
  final String? serial;
  final String? certificate;
  final String? sku;
  final bool active;
  final DateTime sealedAt;

  ZarAssetIdentity get identity => ZarAssetIdentity.jewelryPiece(pieceId);

  String? get normalizedSerial => ZarJewelryPieceContract.normalizeOptional(serial);
  String? get normalizedCertificate =>
      ZarJewelryPieceContract.normalizeOptional(certificate);

  ZarJewelryPieceRecord copyWith({
    ZarOwnershipKind? ownership,
    String? cashboxId,
    bool? active,
    String? serial,
    String? certificate,
    String? sku,
    String? metalNetGrams,
    String? stoneCarats,
    String? metalFineness,
  }) {
    return ZarJewelryPieceRecord(
      workspaceId: workspaceId,
      pieceId: pieceId,
      metalNetGrams: metalNetGrams ?? this.metalNetGrams,
      stoneCarats: stoneCarats ?? this.stoneCarats,
      metalFineness: metalFineness ?? this.metalFineness,
      ownership: ownership ?? this.ownership,
      cashboxId: cashboxId ?? this.cashboxId,
      serial: serial ?? this.serial,
      certificate: certificate ?? this.certificate,
      sku: sku ?? this.sku,
      active: active ?? this.active,
      sealedAt: sealedAt,
    );
  }

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'pieceId': pieceId,
    'identityKey': identity.key,
    'metalNetGrams': metalNetGrams,
    'stoneCarats': stoneCarats,
    'metalFineness': metalFineness,
    'ownership': ownership.name,
    'cashboxId': cashboxId,
    'serial': serial,
    'certificate': certificate,
    'sku': sku,
    'active': active,
    'sealedAt': sealedAt.toIso8601String(),
  };

  factory ZarJewelryPieceRecord.fromMap(Map<String, Object?> map) {
    final ownershipName = (map['ownership'] as String?)?.trim() ?? '';
    return ZarJewelryPieceRecord(
      workspaceId: (map['workspaceId'] as String?) ?? '',
      pieceId: (map['pieceId'] as String?) ?? '',
      metalNetGrams: (map['metalNetGrams'] as String?) ?? '',
      stoneCarats: (map['stoneCarats'] as String?) ?? '',
      metalFineness: (map['metalFineness'] as String?) ?? '',
      ownership: ZarOwnershipKind.values.byName(
        ownershipName.isEmpty ? 'owned' : ownershipName,
      ),
      cashboxId: (map['cashboxId'] as String?) ?? '',
      serial: map['serial'] as String?,
      certificate: map['certificate'] as String?,
      sku: map['sku'] as String?,
      active: map['active'] == true,
      sealedAt: map['sealedAt'] is String
          ? DateTime.parse(map['sealedAt'] as String).toUtc()
          : null,
    );
  }
}

abstract final class ZarJewelryPieceContract {
  static String? normalizeOptional(String? raw) {
    if (raw == null) return null;
    final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.isEmpty) return null;
    return collapsed.toLowerCase();
  }

  static void validate(ZarJewelryPieceRecord piece) {
    final ws = piece.workspaceId.trim();
    if (ws.isEmpty) {
      throw const FormatException('شناسه فضای کاری قطعه جواهر الزامی است.');
    }
    ZarAssetIdentity.assertJewelryIdSegment(piece.pieceId, label: 'pieceId');
    _requirePositiveExact(piece.metalNetGrams, 'وزن خالص فلز');
    _requireNonNegativeExact(piece.stoneCarats, 'قیراط سنگ');
    ZarExactMoneyAndMetal.pureGoldGrams(
      weightGrams: '1',
      fineness: piece.metalFineness,
    );
    if (piece.cashboxId.trim().isEmpty && piece.active) {
      throw const FormatException('مکان قطعه فعال جواهر الزامی است.');
    }
  }

  static void _requirePositiveExact(String raw, String label) {
    final parsed = ZarExactDecimal.parse(raw.trim());
    if (parsed.unscaled <= BigInt.zero) {
      throw FormatException('$label باید مقدار اعشاری دقیق مثبت باشد.');
    }
  }

  static void _requireNonNegativeExact(String raw, String label) {
    final parsed = ZarExactDecimal.parse(raw.trim());
    if (parsed.unscaled < BigInt.zero) {
      throw FormatException('$label نمی‌تواند منفی باشد.');
    }
  }
}

/// In-memory jewelry catalog authority attached to the canonical ledger.
class ZarJewelryCatalog {
  final Map<String, ZarJewelryPieceRecord> pieces = {};

  ZarJewelryPieceRecord? lookup(String pieceId) => pieces[pieceId.trim()];

  ZarJewelryPieceRecord require(String pieceId) {
    final row = lookup(pieceId);
    if (row == null) {
      throw FormatException('قطعه جواهر در کاتالوگ این فضای کاری نیست: $pieceId');
    }
    return row;
  }

  void upsert(ZarJewelryPieceRecord piece) {
    ZarJewelryPieceContract.validate(piece);
    _assertUniqueIdentifiers(piece);
    pieces[piece.pieceId] = piece;
  }

  void _assertUniqueIdentifiers(ZarJewelryPieceRecord piece) {
    final serial = piece.normalizedSerial;
    final certificate = piece.normalizedCertificate;
    for (final other in pieces.values) {
      if (other.pieceId == piece.pieceId) continue;
      if (other.workspaceId != piece.workspaceId) continue;
      if (serial != null && other.normalizedSerial == serial) {
        throw FormatException(
          'سریال جواهر در این فضای کاری تکراری است: ${piece.serial}',
        );
      }
      if (certificate != null && other.normalizedCertificate == certificate) {
        throw FormatException(
          'شماره گواهی جواهر در این فضای کاری تکراری است: ${piece.certificate}',
        );
      }
    }
  }

  Map<String, Object?> toMap() => {
    for (final e in pieces.entries) e.key: e.value.toMap(),
  };

  void restore(Map<String, Object?>? raw) {
    pieces.clear();
    if (raw == null) return;
    for (final e in raw.entries) {
      final row = ZarJewelryPieceRecord.fromMap(
        Map<String, Object?>.from(e.value as Map),
      );
      pieces[row.pieceId] = row;
    }
  }
}

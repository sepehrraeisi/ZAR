import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';

/// Canonical physical custody movement at a cashbox / location.
/// Quantity sign: positive = into location, negative = out of location.
class ZarPhysicalAssetMovement {
  ZarPhysicalAssetMovement({
    required this.movementId,
    required this.workspaceId,
    required this.eventId,
    required this.cashboxId,
    required this.assetIdentity,
    required this.quantityDelta,
    required this.ownership,
    required this.effectiveAt,
    this.costBasisRef,
    this.transferGroupId,
  }) {
    if (movementId.trim().isEmpty ||
        workspaceId.trim().isEmpty ||
        eventId.trim().isEmpty ||
        cashboxId.trim().isEmpty) {
      throw const FormatException('گردش فیزیکی ناقص است.');
    }
  }

  final String movementId;
  final String workspaceId;
  final String eventId;
  final String cashboxId;
  final ZarAssetIdentity assetIdentity;

  /// Signed decimal string (ExactDecimal).
  final String quantityDelta;
  final ZarOwnershipKind ownership;
  final DateTime effectiveAt;
  final String? costBasisRef;
  final String? transferGroupId;

  Map<String, Object?> toMap() => {
    'movementId': movementId,
    'workspaceId': workspaceId,
    'eventId': eventId,
    'cashboxId': cashboxId,
    'assetIdentity': assetIdentity.key,
    'quantityDelta': quantityDelta,
    'ownership': ownership.name,
    'effectiveAt': effectiveAt.toUtc().toIso8601String(),
    'costBasisRef': costBasisRef,
    'transferGroupId': transferGroupId,
  };

  factory ZarPhysicalAssetMovement.fromMap(Map<String, Object?> map) =>
      ZarPhysicalAssetMovement(
        movementId: map['movementId']! as String,
        workspaceId: map['workspaceId']! as String,
        eventId: map['eventId']! as String,
        cashboxId: map['cashboxId']! as String,
        assetIdentity: ZarAssetIdentity.parse(map['assetIdentity']! as String),
        quantityDelta: map['quantityDelta']! as String,
        ownership: ZarOwnershipKind.values.byName(map['ownership']! as String),
        effectiveAt: DateTime.parse(map['effectiveAt']! as String).toUtc(),
        costBasisRef: map['costBasisRef'] as String?,
        transferGroupId: map['transferGroupId'] as String?,
      );
}

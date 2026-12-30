import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';

/// Open multi-asset obligation between workspace and a person.
class ZarTradeObligation {
  ZarTradeObligation({
    required this.obligationId,
    required this.workspaceId,
    required this.eventId,
    required this.personId,
    required this.direction,
    required this.assetIdentity,
    required this.originalQuantity,
    required this.remainingQuantity,
    required this.openedAt,
    this.sourceDealId,
    this.unitLabel = 'unit',
    this.closedAt,
    this.economicKind = ZarObligationEconomicKind.executoryTrade,
    this.linkedTradeId,
    this.counterpartObligationId,
    this.totalConsiderationToman,
    this.totalAssetQuantity,
    this.allocatedConsiderationToman,
    this.pricingSnapshotId,
    this.intendedCashboxId,
    this.tx14Version,
  }) {
    if (obligationId.trim().isEmpty ||
        workspaceId.trim().isEmpty ||
        personId.trim().isEmpty) {
      throw const FormatException('تعهد تجاری ناقص است.');
    }
  }

  final String obligationId;
  final String workspaceId;
  final String eventId;
  final String personId;
  final ZarObligationDirection direction;
  final ZarAssetIdentity assetIdentity;
  final String originalQuantity;
  final String remainingQuantity;
  final String unitLabel;
  final DateTime openedAt;
  final DateTime? closedAt;
  final String? sourceDealId;
  final ZarObligationEconomicKind economicKind;
  /// Shared trade id linking asset + money legs.
  final String? linkedTradeId;
  final String? counterpartObligationId;
  /// Original trade monetary consideration (for proportional recognition).
  final String? totalConsiderationToman;
  /// Original trade asset quantity (for proportional recognition).
  final String? totalAssetQuantity;

  /// Cumulative consideration already recognized on this asset leg (residual-safe).
  final String? allocatedConsiderationToman;

  /// Immutable B2 pricing snapshot bound at manufactured purchase agreement.
  final String? pricingSnapshotId;

  /// Intended receiving location from sealed catalog (manufactured buy).
  final String? intendedCashboxId;

  /// Durable TX-14 sale-agreement lineage. Independent of journal memo/booking.
  final String? tx14Version;

  bool get isOpen => closedAt == null;

  bool get isRecognizedReceivable =>
      economicKind == ZarObligationEconomicKind.recognizedReceivable;
  bool get isRecognizedPayable =>
      economicKind == ZarObligationEconomicKind.recognizedPayable;

  ZarTradeObligation copyWithRemaining(
    String remaining, {
    DateTime? closedAt,
    ZarObligationEconomicKind? economicKind,
    String? allocatedConsiderationToman,
  }) =>
      ZarTradeObligation(
        obligationId: obligationId,
        workspaceId: workspaceId,
        eventId: eventId,
        personId: personId,
        direction: direction,
        assetIdentity: assetIdentity,
        originalQuantity: originalQuantity,
        remainingQuantity: remaining,
        unitLabel: unitLabel,
        openedAt: openedAt,
        closedAt: closedAt,
        sourceDealId: sourceDealId,
        economicKind: economicKind ?? this.economicKind,
        linkedTradeId: linkedTradeId,
        counterpartObligationId: counterpartObligationId,
        totalConsiderationToman: totalConsiderationToman,
        totalAssetQuantity: totalAssetQuantity,
        allocatedConsiderationToman:
            allocatedConsiderationToman ?? this.allocatedConsiderationToman,
        pricingSnapshotId: pricingSnapshotId,
        intendedCashboxId: intendedCashboxId,
        tx14Version: tx14Version,
      );

  Map<String, Object?> toMap() => {
        'obligationId': obligationId,
        'workspaceId': workspaceId,
        'eventId': eventId,
        'personId': personId,
        'direction': direction.name,
        'assetIdentity': assetIdentity.key,
        'originalQuantity': originalQuantity,
        'remainingQuantity': remainingQuantity,
        'unitLabel': unitLabel,
        'openedAt': openedAt.toUtc().toIso8601String(),
        'closedAt': closedAt?.toUtc().toIso8601String(),
        'sourceDealId': sourceDealId,
        'economicKind': economicKind.name,
        'linkedTradeId': linkedTradeId,
        'counterpartObligationId': counterpartObligationId,
        'totalConsiderationToman': totalConsiderationToman,
        'totalAssetQuantity': totalAssetQuantity,
        'allocatedConsiderationToman': allocatedConsiderationToman,
        'pricingSnapshotId': pricingSnapshotId,
        'intendedCashboxId': intendedCashboxId,
        'tx14Version': tx14Version,
      };

  factory ZarTradeObligation.fromMap(Map<String, Object?> map) =>
      ZarTradeObligation(
        obligationId: map['obligationId']! as String,
        workspaceId: map['workspaceId']! as String,
        eventId: map['eventId']! as String,
        personId: map['personId']! as String,
        direction: ZarObligationDirection.values.byName(
          map['direction']! as String,
        ),
        assetIdentity: ZarAssetIdentity.parse(map['assetIdentity']! as String),
        originalQuantity: map['originalQuantity']! as String,
        remainingQuantity: map['remainingQuantity']! as String,
        unitLabel: map['unitLabel'] as String? ?? 'unit',
        openedAt: DateTime.parse(map['openedAt']! as String).toUtc(),
        closedAt: map['closedAt'] == null
            ? null
            : DateTime.parse(map['closedAt']! as String).toUtc(),
        sourceDealId: map['sourceDealId'] as String?,
        economicKind: map['economicKind'] == null
            ? ZarObligationEconomicKind.executoryTrade
            : ZarObligationEconomicKind.values.byName(
                map['economicKind']! as String,
              ),
        linkedTradeId: map['linkedTradeId'] as String?,
        counterpartObligationId: map['counterpartObligationId'] as String?,
        totalConsiderationToman: map['totalConsiderationToman'] as String?,
        totalAssetQuantity: map['totalAssetQuantity'] as String?,
        allocatedConsiderationToman:
            map['allocatedConsiderationToman'] as String?,
        pricingSnapshotId: map['pricingSnapshotId'] as String?,
        intendedCashboxId: map['intendedCashboxId'] as String?,
        tx14Version: map['tx14Version'] as String?,
      );
}

/// Quantity reduction against an obligation (settlement / delivery / collection).
class ZarObligationFulfilment {
  ZarObligationFulfilment({
    required this.fulfilmentId,
    required this.obligationId,
    required this.workspaceId,
    required this.eventId,
    required this.quantity,
    required this.at,
    this.before,
    this.after,
  });

  final String fulfilmentId;
  final String obligationId;
  final String workspaceId;
  final String eventId;
  final String quantity;
  final DateTime at;
  final String? before;
  final String? after;

  Map<String, Object?> toMap() => {
        'fulfilmentId': fulfilmentId,
        'obligationId': obligationId,
        'workspaceId': workspaceId,
        'eventId': eventId,
        'quantity': quantity,
        'at': at.toUtc().toIso8601String(),
        if (before != null) 'before': before,
        if (after != null) 'after': after,
      };

  factory ZarObligationFulfilment.fromMap(Map<String, Object?> map) =>
      ZarObligationFulfilment(
        fulfilmentId: map['fulfilmentId']! as String,
        obligationId: map['obligationId']! as String,
        workspaceId: map['workspaceId']! as String,
        eventId: map['eventId']! as String,
        quantity: map['quantity']! as String,
        at: DateTime.parse(map['at']! as String).toUtc(),
        before: map['before']?.toString(),
        after: map['after']?.toString(),
      );
}

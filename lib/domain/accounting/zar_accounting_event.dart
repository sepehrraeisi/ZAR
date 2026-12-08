import 'zar_accounting_types.dart';

/// Root commercial/accounting command that may emit 0..N journals.
class ZarAccountingEvent {
  ZarAccountingEvent({
    required this.eventId,
    required this.workspaceId,
    required this.idempotencyKey,
    required this.economicType,
    required this.effectiveAt,
    required this.createdAt,
    required this.actorId,
    required this.payloadFingerprint,
    this.sourceDealId,
    this.sourceSettlementId,
    this.memo,
  }) {
    if (eventId.trim().isEmpty ||
        workspaceId.trim().isEmpty ||
        idempotencyKey.trim().isEmpty ||
        actorId.trim().isEmpty) {
      throw const FormatException('رویداد حسابداری ناقص است.');
    }
  }

  final String eventId;
  final String workspaceId;

  /// Unique per workspace; retries with same key+fingerprint are no-ops.
  final String idempotencyKey;
  final ZarSettlementEconomicType economicType;
  final DateTime effectiveAt;
  final DateTime createdAt;
  final String actorId;

  /// Stable hash/fingerprint of the command payload (not a secret).
  final String payloadFingerprint;
  final String? sourceDealId;
  final String? sourceSettlementId;
  final String? memo;

  Map<String, Object?> toMap() => {
    'eventId': eventId,
    'workspaceId': workspaceId,
    'idempotencyKey': idempotencyKey,
    'economicType': economicType.name,
    'effectiveAt': effectiveAt.toUtc().toIso8601String(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'actorId': actorId,
    'payloadFingerprint': payloadFingerprint,
    'sourceDealId': sourceDealId,
    'sourceSettlementId': sourceSettlementId,
    'memo': memo,
  };

  factory ZarAccountingEvent.fromMap(Map<String, Object?> map) =>
      ZarAccountingEvent(
        eventId: map['eventId']! as String,
        workspaceId: map['workspaceId']! as String,
        idempotencyKey: map['idempotencyKey']! as String,
        economicType: ZarSettlementEconomicType.values.byName(
          map['economicType']! as String,
        ),
        effectiveAt: DateTime.parse(map['effectiveAt']! as String).toUtc(),
        createdAt: DateTime.parse(map['createdAt']! as String).toUtc(),
        actorId: map['actorId']! as String,
        payloadFingerprint: map['payloadFingerprint']! as String,
        sourceDealId: map['sourceDealId'] as String?,
        sourceSettlementId: map['sourceSettlementId'] as String?,
        memo: map['memo'] as String?,
      );
}

import 'zar_accounting_event.dart';
import 'zar_cost_basis.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_trade_obligation.dart';

class ZarPostingReceipt {
  const ZarPostingReceipt({
    required this.event,
    required this.journals,
    required this.movements,
    required this.obligationsCreated,
    required this.obligationsUpdated,
    required this.replayed,
    required this.postedAt,
    this.costLayersUpserted = const [],
  });

  final ZarAccountingEvent event;
  final List<ZarJournalEntry> journals;
  final List<ZarPhysicalAssetMovement> movements;
  final List<ZarTradeObligation> obligationsCreated;
  final List<ZarTradeObligation> obligationsUpdated;

  /// Durable cost-basis layers mutated by this posting (atomic with journals).
  final List<ZarCostBasisLayer> costLayersUpserted;

  /// True when idempotent retry returned the prior posting.
  final bool replayed;
  final DateTime postedAt;

  Map<String, Object?> toMap() => {
    'eventId': event.eventId,
    'idempotencyKey': event.idempotencyKey,
    'journalIds': journals.map((j) => j.journalId).toList(growable: false),
    'movementIds':
        movements.map((m) => m.movementId).toList(growable: false),
    'costLayerIds': costLayersUpserted
        .map((c) => c.layerId)
        .toList(growable: false),
    'replayed': replayed,
    'postedAt': postedAt.toUtc().toIso8601String(),
  };
}

class ZarAuditEvent {
  ZarAuditEvent({
    required this.auditId,
    required this.workspaceId,
    required this.eventId,
    required this.actorId,
    required this.action,
    required this.at,
    this.detail,
  });

  final String auditId;
  final String workspaceId;
  final String eventId;
  final String actorId;
  final String action;
  final DateTime at;
  final String? detail;

  Map<String, Object?> toMap() => {
    'auditId': auditId,
    'workspaceId': workspaceId,
    'eventId': eventId,
    'actorId': actorId,
    'action': action,
    'at': at.toUtc().toIso8601String(),
    'detail': detail,
  };

  factory ZarAuditEvent.fromMap(Map<String, Object?> map) => ZarAuditEvent(
    auditId: map['auditId']! as String,
    workspaceId: map['workspaceId']! as String,
    eventId: map['eventId']! as String,
    actorId: map['actorId']! as String,
    action: map['action']! as String,
    at: DateTime.parse(map['at']! as String).toUtc(),
    detail: map['detail'] as String?,
  );
}

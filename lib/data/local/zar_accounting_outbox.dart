import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/zar_id_generator.dart';
import 'zar_local_database.dart';
import 'zar_sync_outbox.dart';

/// Accounting sync unit statuses (compound event — never partial journal sync).
abstract final class ZarAccountingSyncStatus {
  static const pending = 'pending';
  static const acknowledged = 'acknowledged';
  static const conflict = 'conflict';
  static const rejected = 'rejected';
}

/// Enqueues a whole AccountingEvent command as one outbox row.
class ZarAccountingOutbox {
  ZarAccountingOutbox(this._db);

  final ZarLocalDatabase _db;

  static const entityType = 'accounting_event';

  Future<String> enqueueCommand({
    required String eventId,
    required Map<String, Object?> commandEnvelope,
    required int baseRevision,
    String? idempotencyKey,
  }) {
    return ZarSyncOutbox(_db).enqueue(
      entityType: entityType,
      entityId: eventId,
      op: 'post',
      payload: {
        'syncUnit': 'accounting_event',
        'status': ZarAccountingSyncStatus.pending,
        'command': commandEnvelope,
      },
      baseRevision: baseRevision,
      idempotencyKey: idempotencyKey ?? zarNewId('acct-outbox'),
    );
  }

  Future<void> markStatus(String outboxId, String status, {String? lastError}) async {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final rows = await (_db.select(_db.zarSyncOutboxEntries)
          ..where((r) => r.id.equals(outboxId)))
        .get();
    if (rows.isEmpty) return;
    final payload = Map<String, Object?>.from(
      jsonDecode(rows.single.payloadJson) as Map,
    );
    payload['status'] = status;
    await (_db.update(_db.zarSyncOutboxEntries)
          ..where((r) => r.id.equals(outboxId)))
        .write(
          ZarSyncOutboxEntriesCompanion(
            payloadJson: Value(jsonEncode(payload)),
            status: Value(
              status == ZarAccountingSyncStatus.pending
                  ? ZarSyncOutbox.statusPending
                  : ZarSyncOutbox.statusParked,
            ),
            lastError: Value(lastError),
            updatedAtMicros: Value(now),
          ),
        );
  }

  Future<List<ZarSyncOutboxEntryRow>> pending({int limit = 50}) {
    return ZarSyncOutbox(_db).pending(limit: limit);
  }

  /// Rewrites a pending delivery command's `obligationId` after authoritative
  /// server obligation mint (chained offline agreement → delivery).
  ///
  /// Preserves outbox row id / idempotency key. Caller must also update the
  /// provisional event fingerprint to match the remapped payload.
  Future<void> rewritePendingDeliveryObligationId({
    required String outboxId,
    required String serverObligationId,
  }) async {
    final sid = serverObligationId.trim();
    if (sid.isEmpty) {
      throw const FormatException('شناسه تعهد سرور برای remap خالی است.');
    }
    final rows = await (_db.select(_db.zarSyncOutboxEntries)
          ..where((r) => r.id.equals(outboxId)))
        .get();
    if (rows.isEmpty) {
      throw FormatException('ردیف outbox برای remap یافت نشد: $outboxId');
    }
    final row = rows.single;
    if (row.entityType != entityType) {
      throw FormatException('نوع outbox برای remap نامعتبر: ${row.entityType}');
    }
    final envelope = Map<String, Object?>.from(
      jsonDecode(row.payloadJson) as Map,
    );
    final command = Map<String, Object?>.from(envelope['command'] as Map);
    if (command['economicType'] != 'delivery') {
      throw FormatException(
        'فقط فرمان delivery قابل remap است: ${command['economicType']}',
      );
    }
    final payload = Map<String, Object?>.from(command['payload'] as Map);
    final prior = (payload['obligationId'] as String?)?.trim() ?? '';
    if (prior == sid) return;
    payload['obligationId'] = sid;
    command['payload'] = payload;
    envelope['command'] = command;
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await (_db.update(_db.zarSyncOutboxEntries)
          ..where((r) => r.id.equals(outboxId)))
        .write(
          ZarSyncOutboxEntriesCompanion(
            payloadJson: Value(jsonEncode(envelope)),
            updatedAtMicros: Value(now),
          ),
        );
  }

  /// Posts one pending accounting_event row via [transport].
  /// Returns server JSON (including replayed) and updates local status.
  Future<Map<String, Object?>> drainOne({
    required ZarSyncOutboxEntryRow row,
    required Future<Map<String, Object?>> Function(Map<String, Object?> body)
        transport,
  }) async {
    if (row.entityType != entityType) {
      throw FormatException('outbox entityType unexpected: ${row.entityType}');
    }
    final envelope = Map<String, Object?>.from(
      jsonDecode(row.payloadJson) as Map,
    );
    final command = Map<String, Object?>.from(envelope['command'] as Map);
    await ZarSyncOutbox(_db).markAttempt(row.id, attempts: row.attempts + 1);
    try {
      final response = await transport(command);
      await markStatus(row.id, ZarAccountingSyncStatus.acknowledged);
      return response;
    } on ZarAccountingOutboxRejected catch (e) {
      await markStatus(
        row.id,
        ZarAccountingSyncStatus.rejected,
        lastError: e.message,
      );
      rethrow;
    } on ZarAccountingOutboxConflict catch (e) {
      await markStatus(
        row.id,
        ZarAccountingSyncStatus.conflict,
        lastError: e.message,
      );
      rethrow;
    } catch (e) {
      // Transport timeout / unknown — leave pending for retry with same key.
      await markStatus(
        row.id,
        ZarAccountingSyncStatus.pending,
        lastError: e.toString(),
      );
      rethrow;
    }
  }
}

class ZarAccountingOutboxRejected implements Exception {
  ZarAccountingOutboxRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

class ZarAccountingOutboxConflict implements Exception {
  ZarAccountingOutboxConflict(this.message);
  final String message;
  @override
  String toString() => message;
}

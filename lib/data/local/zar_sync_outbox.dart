import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/zar_id_generator.dart';
import 'zar_local_database.dart';

/// Durable offline write queue (ADR offline cold-start + outbox).
class ZarSyncOutbox {
  ZarSyncOutbox(this._db);

  final ZarLocalDatabase _db;

  static const statusPending = 'pending';
  static const statusParked = 'parked';

  Future<String> enqueue({
    required String entityType,
    required String entityId,
    required String op,
    required Map<String, Object?> payload,
    required int baseRevision,
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? zarNewId('outbox');
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await _db
        .into(_db.zarSyncOutboxEntries)
        .insertOnConflictUpdate(
          ZarSyncOutboxEntriesCompanion.insert(
            id: key,
            entityType: entityType,
            entityId: entityId,
            op: op,
            payloadJson: jsonEncode(payload),
            baseRevision: baseRevision,
            attempts: const Value(0),
            status: const Value(statusPending),
            createdAtMicros: now,
            updatedAtMicros: now,
          ),
        );
    return key;
  }

  Future<List<ZarSyncOutboxEntryRow>> pending({int limit = 50}) {
    return (_db.select(_db.zarSyncOutboxEntries)
          ..where((row) => row.status.equals(statusPending))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAtMicros)])
          ..limit(limit))
        .get();
  }

  Future<void> markAttempt(String id, {required int attempts}) async {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await (_db.update(_db.zarSyncOutboxEntries)
          ..where((row) => row.id.equals(id)))
        .write(
          ZarSyncOutboxEntriesCompanion(
            attempts: Value(attempts),
            updatedAtMicros: Value(now),
          ),
        );
  }

  Future<void> markParked(String id, {String? lastError}) async {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await (_db.update(_db.zarSyncOutboxEntries)
          ..where((row) => row.id.equals(id)))
        .write(
          ZarSyncOutboxEntriesCompanion(
            status: const Value(statusParked),
            lastError: Value(lastError),
            updatedAtMicros: Value(now),
          ),
        );
  }

  Future<void> remove(String id) async {
    await (_db.delete(
      _db.zarSyncOutboxEntries,
    )..where((row) => row.id.equals(id))).go();
  }

  /// Drops every outbox row (pending + parked). Used on workspace switch so
  /// stale ops from the previous pin cannot drain into the next workspace.
  Future<void> clearAll() async {
    await _db.delete(_db.zarSyncOutboxEntries).go();
  }

  Future<int> pendingCount() async {
    final rows = await (_db.select(
      _db.zarSyncOutboxEntries,
    )..where((row) => row.status.equals(statusPending))).get();
    return rows.length;
  }
}

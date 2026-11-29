import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../local/zar_local_database.dart';
import '../local/zar_local_repository.dart';
import '../local/zar_sync_outbox.dart';
import '../zar_domain_backup_codec.dart';
import '../zar_domain_repository.dart';
import 'zar_pocketbase_client.dart';
import 'zar_pocketbase_repository.dart';

/// Cloud repository with local Drift mirror + durable outbox (ADR offline).
class ZarCloudOfflineRepository
    implements
        ZarDomainRepository,
        ZarCashRepository,
        ZarPaymentAllocationRepository,
        ZarCoinCatalogRepository,
        ZarCurrencyCatalogRepository,
        ZarWorkspaceEpochSource {
  ZarCloudOfflineRepository({
    required ZarPocketBaseRepository remote,
    required ZarLocalRepository local,
    required ZarSyncOutbox outbox,
    ValueNotifier<ZarCloudSyncStatus>? syncStatus,
  }) : _remote = remote,
       _local = local,
       _outbox = outbox,
       syncStatus = syncStatus ?? ValueNotifier(ZarCloudSyncStatus.online);

  final ZarPocketBaseRepository _remote;
  final ZarLocalRepository _local;
  final ZarSyncOutbox _outbox;
  final ValueNotifier<ZarCloudSyncStatus> syncStatus;
  final ZarDomainBackupCodec _codec = const ZarDomainBackupCodec();

  static const people = 'zar_people';
  static const deals = 'zar_deals';
  static const settlements = 'zar_settlements';

  bool get isOffline => syncStatus.value == ZarCloudSyncStatus.offline;

  void _markOnline() {
    if (syncStatus.value != ZarCloudSyncStatus.online) {
      syncStatus.value = ZarCloudSyncStatus.online;
    }
  }

  void _markOffline() {
    if (syncStatus.value != ZarCloudSyncStatus.offline) {
      syncStatus.value = ZarCloudSyncStatus.offline;
    }
  }

  bool _isTransport(Object error) =>
      error is ZarPocketBaseTransportException ||
      (error is ZarPocketBaseException &&
          (error.statusCode == 0 ||
              (error.statusCode >= 500 && error.statusCode < 600)));

  ZarPerson _copyPerson(ZarPerson person, {required bool archived}) =>
      ZarPerson(
        id: person.id,
        displayName: person.displayName,
        phone: person.phone,
        note: person.note,
        archived: archived,
        createdAt: person.createdAt,
        updatedAt: DateTime.now().toUtc(),
        createdBy: person.createdBy,
        createdFromDevice: person.createdFromDevice,
        updatedFromDevice: person.updatedFromDevice,
      );

  @override
  int? get lastKnownEpoch => _remote.lastKnownEpoch;

  @override
  Stream<void>? openRemoteChangeSignals() =>
      isOffline ? null : _remote.openRemoteChangeSignals();

  @override
  void closeRemoteChangeSignals() => _remote.closeRemoteChangeSignals();

  @override
  Future<int?> peekRemoteEpoch() async {
    try {
      final epoch = await _remote.peekRemoteEpoch();
      _markOnline();
      return epoch;
    } catch (error) {
      if (_isTransport(error)) {
        _markOffline();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<ZarDomainSnapshot> loadCompleteSnapshot() async {
    try {
      final remote = await _remote.loadCompleteSnapshot();
      _markOnline();
      await _local.replaceCompleteSnapshot(remote);
      await _persistRevisionMap();
      unawaited(drainOutbox());
      return remote;
    } catch (error) {
      if (_isTransport(error)) {
        _markOffline();
        await _restoreRevisionMap();
        return _local.loadCompleteSnapshot();
      }
      rethrow;
    }
  }

  Future<void> _persistRevisionMap() async {
    final snapshot = await _local.loadCompleteSnapshot();
    final rebuilt = <String, int>{};
    for (final p in snapshot.people) {
      rebuilt['$people:${p.id}'] = _remote.readRevision(people, p.id);
    }
    for (final d in snapshot.deals) {
      rebuilt['$deals:${d.id}'] = _remote.readRevision(deals, d.id);
    }
    for (final s in snapshot.settlements) {
      rebuilt['$settlements:${s.id}'] = _remote.readRevision(
        settlements,
        s.id,
      );
    }
    await _local.database
        .into(_local.database.zarLocalMetadata)
        .insertOnConflictUpdate(
          ZarLocalMetadataCompanion.insert(
            key: 'cloud_revisions_json',
            value: jsonEncode(rebuilt),
          ),
        );
  }

  Future<void> _restoreRevisionMap() async {
    final rows = await (_local.database.select(
      _local.database.zarLocalMetadata,
    )..where((row) => row.key.equals('cloud_revisions_json'))).get();
    if (rows.isEmpty) return;
    final decoded = jsonDecode(rows.first.value);
    if (decoded is! Map) return;
    decoded.forEach((key, value) {
      if (key is! String) return;
      final parts = key.split(':');
      if (parts.length < 2) return;
      final revision = switch (value) {
        int v => v,
        num v => v.toInt(),
        _ => null,
      };
      if (revision == null) return;
      final collection = parts.first;
      final id = parts.sublist(1).join(':');
      _remote.adoptRevision(collection, id, revision);
    });
  }

  /// Call once after construction when opening from a cold offline start.
  Future<void> prepareOfflineSession() => _restoreRevisionMap();

  Future<void> drainOutbox() async {
    final pending = await _outbox.pending();
    for (final entry in pending) {
      try {
        final payload = Map<String, Object?>.from(
          jsonDecode(entry.payloadJson) as Map,
        );
        await _remote.syncCasUpsert(
          collection: entry.entityType,
          id: entry.entityId,
          data: payload,
          idempotencyKey: entry.id,
          expectedRevision: entry.baseRevision,
        );
        await _outbox.remove(entry.id);
        await _persistRevisionMap();
        _markOnline();
      } on ZarCloudWriteConflictException catch (error) {
        await _outbox.markParked(entry.id, lastError: error.code);
      } catch (error) {
        if (_isTransport(error)) {
          _markOffline();
          return;
        }
        await _outbox.markAttempt(entry.id, attempts: entry.attempts + 1);
        if (entry.attempts + 1 >= 8) {
          await _outbox.markParked(entry.id, lastError: error.toString());
        }
      }
    }
  }

  Future<void> _enqueueAndLocal({
    required String collection,
    required String id,
    required Map<String, Object?> data,
    required Future<void> Function() localWrite,
  }) async {
    final base = _remote.readRevision(collection, id);
    await localWrite();
    await _outbox.enqueue(
      entityType: collection,
      entityId: id,
      op: 'upsert',
      payload: data,
      baseRevision: base,
    );
    _markOffline();
  }

  Future<void> _saveCas({
    required String collection,
    required String id,
    required Map<String, Object?> data,
    required Future<void> Function() localWrite,
    required Future<void> Function() remoteWrite,
  }) async {
    try {
      await remoteWrite();
      _markOnline();
      await localWrite();
      await _persistRevisionMap();
      unawaited(drainOutbox());
    } catch (error) {
      if (_isTransport(error)) {
        await _enqueueAndLocal(
          collection: collection,
          id: id,
          data: data,
          localWrite: localWrite,
        );
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> savePerson(ZarPerson person, {String auditAction = 'edit'}) =>
      _saveCas(
        collection: people,
        id: person.id,
        data: _codec.personRecord(person),
        localWrite: () => _local.savePerson(person, auditAction: auditAction),
        remoteWrite: () =>
            _remote.savePerson(person, auditAction: auditAction),
      );

  @override
  Future<void> saveDeal(ZarDeal deal, {String auditAction = 'edit'}) =>
      _saveCas(
        collection: deals,
        id: deal.id,
        data: _codec.dealRecord(deal),
        localWrite: () => _local.saveDeal(deal, auditAction: auditAction),
        remoteWrite: () => _remote.saveDeal(deal, auditAction: auditAction),
      );

  @override
  Future<void> saveSettlement(
    ZarSettlement settlement, {
    String auditAction = 'edit',
  }) => _saveCas(
    collection: settlements,
    id: settlement.id,
    data: _codec.settlementRecord(settlement),
    localWrite: () =>
        _local.saveSettlement(settlement, auditAction: auditAction),
    remoteWrite: () =>
        _remote.saveSettlement(settlement, auditAction: auditAction),
  );

  @override
  Future<void> archivePerson(ZarPerson person) =>
      savePerson(_copyPerson(person, archived: true), auditAction: 'archive');

  @override
  Future<void> restorePerson(ZarPerson person) =>
      savePerson(_copyPerson(person, archived: false), auditAction: 'restore');

  @override
  Future<void> replaceCompleteSnapshot(
    ZarDomainSnapshot snapshot, {
    String? confirmationSecret,
  }) => _remote.replaceCompleteSnapshot(
    snapshot,
    confirmationSecret: confirmationSecret,
  );

  @override
  Future<void> appendCashEntry(ZarCashEntry entry) async {
    try {
      await _remote.appendCashEntry(entry);
      _markOnline();
      await _local.appendCashEntry(entry);
    } catch (error) {
      if (_isTransport(error)) {
        await _local.appendCashEntry(entry);
        _markOffline();
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> savePaymentAllocations(
    String settlementId,
    List<ZarPaymentAllocation> allocations,
  ) async {
    try {
      await _remote.savePaymentAllocations(settlementId, allocations);
      _markOnline();
      await _local.savePaymentAllocations(settlementId, allocations);
    } catch (error) {
      if (_isTransport(error)) {
        await _local.savePaymentAllocations(settlementId, allocations);
        _markOffline();
        return;
      }
      rethrow;
    }
  }

  @override
  Future<List<ZarPerson>> loadActivePeople({int limit = 100}) =>
      _local.loadActivePeople(limit: limit);

  @override
  Future<List<ZarPerson>> loadArchivedPeople({int limit = 100}) =>
      _local.loadArchivedPeople(limit: limit);

  @override
  Future<List<ZarSettlement>> loadOpenSettlements({
    required DateTime from,
    required DateTime through,
    int limit = 250,
  }) => _local.loadOpenSettlements(
    from: from,
    through: through,
    limit: limit,
  );

  @override
  Future<List<ZarSettlement>> loadOverdueSettlements({
    required DateTime now,
    int limit = 100,
  }) => _local.loadOverdueSettlements(now: now, limit: limit);

  @override
  Future<List<ZarSettlement>> loadRecentSettlements({int limit = 250}) =>
      _local.loadRecentSettlements(limit: limit);

  @override
  Future<List<ZarDeal>> loadRecentDeals({int limit = 250}) =>
      _local.loadRecentDeals(limit: limit);

  @override
  Future<List<ZarSettlement>> loadPersonSettlements({
    required String personId,
    int limit = 100,
  }) => _local.loadPersonSettlements(personId: personId, limit: limit);

  @override
  Future<List<ZarDeal>> loadPersonDeals({
    required String personId,
    int limit = 100,
  }) => _local.loadPersonDeals(personId: personId, limit: limit);

  @override
  Future<List<ZarCoinType>> loadCoinTypes({bool includeArchived = false}) =>
      _local.loadCoinTypes(includeArchived: includeArchived);

  @override
  Future<void> saveCoinType(ZarCoinType coinType) async {
    try {
      await _remote.saveCoinType(coinType);
      await _local.saveCoinType(coinType);
      _markOnline();
    } catch (error) {
      if (_isTransport(error)) {
        await _local.saveCoinType(coinType);
        _markOffline();
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> archiveCoinType(ZarCoinType coinType) => saveCoinType(
    coinType.copyWith(archived: true, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> restoreCoinType(ZarCoinType coinType) => saveCoinType(
    coinType.copyWith(archived: false, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<List<ZarCurrencyType>> loadCurrencyTypes({
    bool includeArchived = false,
  }) => _local.loadCurrencyTypes(includeArchived: includeArchived);

  @override
  Future<void> saveCurrencyType(ZarCurrencyType currencyType) async {
    try {
      await _remote.saveCurrencyType(currencyType);
      await _local.saveCurrencyType(currencyType);
      _markOnline();
    } catch (error) {
      if (_isTransport(error)) {
        await _local.saveCurrencyType(currencyType);
        _markOffline();
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> archiveCurrencyType(ZarCurrencyType currencyType) =>
      saveCurrencyType(
        currencyType.copyWith(
          archived: true,
          updatedAt: DateTime.now().toUtc(),
        ),
      );

  @override
  Future<void> restoreCurrencyType(ZarCurrencyType currencyType) =>
      saveCurrencyType(
        currencyType.copyWith(
          archived: false,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
}

enum ZarCloudSyncStatus { online, offline, degraded }

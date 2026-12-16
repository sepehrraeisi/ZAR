import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_cashbox.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_id_generator.dart';
import '../../domain/zar_payment_allocation.dart';
import '../local/zar_accounting_outbox.dart';
import '../local/zar_accounting_sqlite.dart';
import '../local/zar_local_database.dart';
import '../local/zar_local_repository.dart';
import '../local/zar_sync_outbox.dart';
import '../../domain/accounting/zar_accounting_ledger_store.dart';
import '../../domain/accounting/zar_accounting_types.dart';
import '../../domain/accounting/zar_canonical_command.dart';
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
        ZarCashboxCatalogRepository,
        ZarWorkspaceEpochSource {
  ZarCloudOfflineRepository({
    required ZarPocketBaseRepository remote,
    required ZarLocalRepository local,
    required ZarSyncOutbox outbox,
    ZarAccountingSqlite? accounting,
    ValueNotifier<ZarCloudSyncStatus>? syncStatus,
    void Function()? onAccountingSnapshotApplied,
  }) : _remote = remote,
       _local = local,
       _outbox = outbox,
       _accounting = accounting,
       syncStatus = syncStatus ?? ValueNotifier(ZarCloudSyncStatus.online),
       onAccountingSnapshotApplied = onAccountingSnapshotApplied;

  final ZarPocketBaseRepository _remote;
  final ZarLocalRepository _local;
  final ZarSyncOutbox _outbox;
  final ZarAccountingSqlite? _accounting;
  final ValueNotifier<ZarCloudSyncStatus> syncStatus;

  /// Last non-transport accounting snapshot/ack failure (UI-visible).
  final ValueNotifier<String?> accountingSyncError = ValueNotifier<String?>(null);

  /// Invoked after a successful authoritative accounting snapshot commit so the
  /// in-memory ledger / UI store can re-hydrate from SQLite.
  void Function()? onAccountingSnapshotApplied;

  /// Lab-only: force the next N authoritative accounting pulls used by the
  /// agreement ack→remap path to fail so retention-until-remap can be tested.
  @visibleForTesting
  int debugFailAuthoritativePullRemaining = 0;

  final ZarDomainBackupCodec _codec = const ZarDomainBackupCodec();

  static const people = 'zar_people';
  static const deals = 'zar_deals';
  static const settlements = 'zar_settlements';
  static const coinTypes = 'zar_coin_types';
  static const currencyTypes = 'zar_currency_types';
  static const cashboxes = 'zar_cashboxes';
  static const cashEntries = 'zar_cash_entries';
  static const allocationCollection = 'zar_allocations';

  static const opUpsert = 'upsert';
  static const opCashAppend = 'cash_append';
  static const opCashTransfer = 'cash_transfer';
  static const opAllocReplace = 'alloc_replace';

  bool get isOffline => syncStatus.value == ZarCloudSyncStatus.offline;

  void _markOnline() {
    // An unresolved accounting snapshot/mapping fault must stay degraded —
    // a later ops/post success must not silently claim full synced health.
    if (accountingSyncError.value != null) {
      if (syncStatus.value != ZarCloudSyncStatus.degraded) {
        syncStatus.value = ZarCloudSyncStatus.degraded;
      }
      return;
    }
    if (syncStatus.value != ZarCloudSyncStatus.online) {
      syncStatus.value = ZarCloudSyncStatus.online;
    }
  }

  void _markOffline() {
    if (syncStatus.value != ZarCloudSyncStatus.offline) {
      syncStatus.value = ZarCloudSyncStatus.offline;
    }
  }

  void _markDegraded(String reason) {
    accountingSyncError.value = reason;
    if (syncStatus.value != ZarCloudSyncStatus.degraded) {
      syncStatus.value = ZarCloudSyncStatus.degraded;
    }
  }

  void _clearAccountingSyncError() {
    if (accountingSyncError.value != null) {
      accountingSyncError.value = null;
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

  /// Local ops mirror only — does **not** drain the outbox (backup export).
  Future<ZarDomainSnapshot> loadLocalMirrorSnapshot() async {
    await _restoreRevisionMap();
    return _local.loadCompleteSnapshot();
  }

  @override
  Future<ZarDomainSnapshot> loadCompleteSnapshot() async {
    try {
      // Drain before replacing the local mirror so offline creates/edits are
      // pushed (outbox payloads) and then included in the remote snapshot.
      // Must be awaited — a fire-and-forget drain raced the UI refresh and
      // looked like lost offline writes during airplane QA on APK 20094.
      await drainOutbox();
      if (isOffline) {
        await _restoreRevisionMap();
        await ensureDefaultCatalogs(pushRemote: false);
        return await _local.loadCompleteSnapshot();
      }
      final remote = await _remote.loadCompleteSnapshot();
      _markOnline();
      await _local.replaceCompleteSnapshot(remote);
      await _pullAuthoritativeAccounting();
      await _persistRevisionMap();
      await ensureDefaultCatalogs(pushRemote: true);
      await drainOutbox();
      // Drift mappers still omit updatedBy / activityLog / device refs.
      // Keep cloud people/deals/settlements/cash (attribution intact) and take
      // catalogs from local so default seeds are visible after ensureDefaultCatalogs.
      // Catalog-only loads — avoid re-hydrating every deal from Drift just for
      // coin/currency/cashbox lists (silver pricing kind bugs used to hard-fail).
      final coinTypes = await _local.loadCoinTypes(includeArchived: true);
      final currencyTypes = await _local.loadCurrencyTypes(
        includeArchived: true,
      );
      final cashboxes = await _local.loadCashboxes(includeArchived: true);
      return ZarDomainSnapshot(
        workspaceDisplayName: remote.workspaceDisplayName,
        people: remote.people,
        deals: remote.deals,
        settlements: remote.settlements,
        paymentAllocations: remote.paymentAllocations,
        cashEntries: remote.cashEntries,
        coinTypes: coinTypes,
        currencyTypes: currencyTypes,
        cashboxes: cashboxes,
      );
    } catch (error) {
      if (_isTransport(error)) {
        _markOffline();
        await _restoreRevisionMap();
        await ensureDefaultCatalogs(pushRemote: false);
        return await _local.loadCompleteSnapshot();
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
    for (final c in snapshot.coinTypes) {
      rebuilt['$coinTypes:${c.id}'] = _remote.readRevision(coinTypes, c.id);
    }
    for (final c in snapshot.currencyTypes) {
      rebuilt['$currencyTypes:${c.id}'] = _remote.readRevision(
        currencyTypes,
        c.id,
      );
    }
    for (final c in snapshot.cashboxes) {
      rebuilt['$cashboxes:${c.id}'] = _remote.readRevision(cashboxes, c.id);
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
  Future<void> prepareOfflineSession() async {
    await _restoreRevisionMap();
    await ensureDefaultCatalogs(pushRemote: false);
  }

  /// Inserts missing default coin/currency/cashbox rows without overwriting
  /// user edits.
  ///
  /// When [pushRemote] is true (online path), ids that were absent before the
  /// local seed pass are upserted to the server (fresh workspace / gaps only).
  /// Catalog domain ids are a **global** PocketBase PK today — never push the
  /// legacy shared seeds (`cashbox-main`, `coin-emami`, …) into a workspace
  /// that already has its own rows, and skip foreign-workspace collisions so
  /// workspace switch cannot fail the whole snapshot load.
  Future<void> ensureDefaultCatalogs({bool pushRemote = true}) async {
    final priorCoinIds = (await _local.loadCoinTypes(includeArchived: true))
        .map((row) => row.id)
        .toSet();
    final priorCurrencyIds =
        (await _local.loadCurrencyTypes(includeArchived: true))
            .map((row) => row.id)
            .toSet();
    final priorCashboxIds = (await _local.loadCashboxes(includeArchived: true))
        .map((row) => row.id)
        .toSet();
    await _local.ensureReady();
    if (!pushRemote || isOffline) return;

    Future<void> pushIgnoringForeignWorkspace(
      Future<void> Function() write,
    ) async {
      try {
        await write();
      } on ZarPocketBaseException catch (error) {
        final foreign = error.statusCode == 403 &&
            error.message.contains('another workspace');
        if (foreign) return;
        rethrow;
      }
    }

    // Coins: legacy shared ids collide across workspaces (global PK). Prefer a
    // scoped id when the seed is new to this device so deals can save.
    for (final seed in zarInitialCoinTypes()) {
      if (priorCoinIds.contains(seed.id)) continue;
      try {
        await saveCoinType(seed);
      } on ZarPocketBaseException catch (error) {
        final foreign = error.statusCode == 403 &&
            error.message.contains('another workspace');
        if (!foreign) rethrow;
        final scoped = ZarCoinType(
          id: zarNewId('coin'),
          name: seed.name,
          category: seed.category,
          defaultWeightGrams: seed.defaultWeightGrams,
          defaultFineness: seed.defaultFineness,
          defaultPricingMethod: seed.defaultPricingMethod,
          archived: seed.archived,
          createdAt: seed.createdAt,
          updatedAt: DateTime.now().toUtc(),
        );
        await _local.saveCoinType(scoped);
        await pushIgnoringForeignWorkspace(() => saveCoinType(scoped));
      }
    }
    for (final seed in zarInitialCurrencyTypes()) {
      if (priorCurrencyIds.contains(seed.id)) continue;
      await pushIgnoringForeignWorkspace(() => saveCurrencyType(seed));
    }

    // Cashboxes: global PK — never push legacy `cashbox-main` when this
    // workspace already has any till (prod چناران uses scoped ids; زر پلاس
    // owns `cashbox-main`). Empty workspaces get a fresh scoped id instead.
    for (final seed in zarInitialCashboxes()) {
      if (priorCashboxIds.contains(seed.id)) continue;
      if (seed.id == zarDefaultCashboxId && priorCashboxIds.isNotEmpty) {
        continue;
      }
      final row = seed.id == zarDefaultCashboxId
          ? ZarCashbox(
              id: zarNewId('cbox'),
              name: seed.name,
              archived: seed.archived,
              createdAt: seed.createdAt,
              updatedAt: DateTime.now().toUtc(),
              createdBy: seed.createdBy,
            )
          : seed;
      await pushIgnoringForeignWorkspace(() => saveCashbox(row));
    }
  }

  Future<void> drainOutbox() async {
    final pending = await _outbox.pending();
    // Prefer tradeAgreement before dependent delivery/payment children so
    // chained offline compounds can remap obligation ids after agreement ack.
    final ordered = [...pending]..sort((a, b) {
      int rank(ZarSyncOutboxEntryRow e) {
        if (e.entityType != ZarAccountingOutbox.entityType) return 1;
        try {
          final envelope = Map<String, Object?>.from(
            jsonDecode(e.payloadJson) as Map,
          );
          final command = Map<String, Object?>.from(
            envelope['command'] as Map,
          );
          final t = '${command['economicType'] ?? ''}';
          if (t == 'tradeAgreement') return 0;
          if (t == 'delivery' ||
              t == 'supplierPrepayment' ||
              t == 'customerAdvance' ||
              t == 'payablePayment' ||
              t == 'collection') {
            return 2;
          }
        } catch (_) {}
        return 1;
      }

      final ra = rank(a);
      final rb = rank(b);
      if (ra != rb) return ra.compareTo(rb);
      return a.createdAtMicros.compareTo(b.createdAtMicros);
    });
    for (final entry in ordered) {
      try {
        if (entry.entityType == ZarAccountingOutbox.entityType) {
          final acctOutbox = ZarAccountingOutbox(_local.database);
          try {
            // Always re-read payload — chained remap may have rewritten
            // obligationId after a prior tradeAgreement ack in this drain.
            final freshRows = await (_local.database.select(
                  _local.database.zarSyncOutboxEntries,
                )..where((r) => r.id.equals(entry.id)))
                .get();
            if (freshRows.isEmpty) continue;
            final fresh = freshRows.single;
            if (fresh.status != ZarSyncOutbox.statusPending) continue;
            final envelope = Map<String, Object?>.from(
              jsonDecode(fresh.payloadJson) as Map,
            );
            var command = Map<String, Object?>.from(
              envelope['command'] as Map,
            );
            // Recover half-applied remaps, and re-resolve authoritative
            // obligation ids when agreement was already acked but dependent
            // remap was interrupted before the delivery POST.
            if ('${command['economicType'] ?? ''}' == 'delivery') {
              // If agreement outbox is still pending (e.g. ack→remap failed),
              // do not remap/POST delivery in this drain — retain recoverability.
              if (await _deliveryStillWaitingAgreementRemap()) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for agreement obligation remap',
                );
                continue;
              }
              final recovered = _accounting?.recoverPendingDeliveryRemapIfNeeded(
                    outboxId: entry.id,
                    eventId: entry.entityId,
                  ) ??
                  false;
              var remapped = recovered;
              if (!remapped) {
                remapped = await _remapDeliveryIfAuthoritativeObligationReady(
                  outboxId: entry.id,
                  eventId: entry.entityId,
                  command: command,
                );
              }
              if (remapped) {
                final refreshed = await (_local.database.select(
                      _local.database.zarSyncOutboxEntries,
                    )..where((t) => t.id.equals(entry.id)))
                    .get();
                if (refreshed.isEmpty) continue;
                final env2 = Map<String, Object?>.from(
                  jsonDecode(refreshed.single.payloadJson) as Map,
                );
                command = Map<String, Object?>.from(env2['command'] as Map);
              }
            }
            await _outbox.markAttempt(entry.id, attempts: fresh.attempts + 1);
            late final Map<String, Object?> response;
            try {
              response = await _remote.syncAccountingPost(command);
            } on ZarPocketBaseException catch (error) {
              final msg = error.message;
              if (error.statusCode == 409 ||
                  msg.contains('idempotency key reused')) {
                throw ZarAccountingOutboxConflict(msg);
              }
              if (error.statusCode >= 400 && error.statusCode < 500) {
                throw ZarAccountingOutboxRejected(msg);
              }
              rethrow;
            }
            final ok = _acceptAccountingPostResponse(
              outboxRow: entry,
              command: command,
              response: response,
            );
            if (!ok) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError: 'accounting ack validation failed',
              );
              continue;
            }
            // Mark the local event acknowledged first, but keep the outbox row
            // until dependent delivery remap finishes so an interruption between
            // agreement ack and remap remains recoverable on the next drain
            // (idempotent agreement replay → capture/pull/remap again).
            _markAccountingEventStatus(
              entry.entityId,
              ZarAccountingLedgerStore.syncAcknowledged,
            );
            _markOnline();
            final economicType = '${command['economicType'] ?? ''}';
            if (economicType == 'tradeAgreement') {
              try {
                final pendingRemaps =
                    await _capturePendingDeliveryObligationRemaps(
                  agreementCommand: command,
                );
                // Agreement-only (no dependent delivery) needs no snapshot remap.
                if (pendingRemaps.isNotEmpty) {
                  await _pullAuthoritativeAccountingForRemap();
                  await _applyPendingDeliveryObligationRemaps(pendingRemaps);
                  if (!await _pendingDeliveryRemapsApplied(pendingRemaps)) {
                    throw StateError(
                      'dependent delivery remap incomplete after agreement ack',
                    );
                  }
                }
              } catch (error, stack) {
                debugPrint(
                  'chained delivery remap after agreement failed: $error\n$stack',
                );
                // Retain agreement outbox — remap did not complete. Dependent
                // delivery must not proceed on a stale local obligation id.
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'agreement remap incomplete: $error',
                );
                continue;
              }
            }
            await acctOutbox.markStatus(
              entry.id,
              ZarAccountingSyncStatus.acknowledged,
            );
            await _outbox.remove(entry.id);
            // Ops revision map is best-effort — never block accounting ack/remap.
            try {
              await _persistRevisionMap();
            } catch (error, stack) {
              debugPrint(
                'persistRevisionMap after accounting ack failed: $error\n$stack',
              );
            }
          } on ZarAccountingOutboxRejected catch (error) {
            await acctOutbox.markStatus(
              entry.id,
              ZarAccountingSyncStatus.rejected,
              lastError: error.message,
            );
            _markAccountingEventStatus(
              entry.entityId,
              ZarAccountingLedgerStore.syncRejected,
            );
          } on ZarAccountingOutboxConflict catch (error) {
            await acctOutbox.markStatus(
              entry.id,
              ZarAccountingSyncStatus.conflict,
              lastError: error.message,
            );
            _markAccountingEventStatus(
              entry.entityId,
              ZarAccountingLedgerStore.syncConflict,
            );
          } catch (error) {
            if (_isTransport(error)) {
              _markOffline();
              return;
            }
            await acctOutbox.markStatus(
              entry.id,
              ZarAccountingSyncStatus.pending,
              lastError: error.toString(),
            );
          }
          continue;
        }
        final payload = Map<String, Object?>.from(
          jsonDecode(entry.payloadJson) as Map,
        );
        switch (entry.op) {
          case opCashAppend:
            await _remote.syncCashAppend(
              entry: ZarCashEntry.fromMap(payload),
              idempotencyKey: entry.id,
            );
          case opCashTransfer:
            final outMap = payload['out'];
            final inMap = payload['in'];
            final transferId = payload['transferId'];
            if (outMap is! Map || inMap is! Map || transferId is! String) {
              throw const FormatException('Invalid cash transfer outbox payload.');
            }
            await _remote.syncCashTransfer(
              transferId: transferId,
              out: ZarCashEntry.fromMap(Map<String, Object?>.from(outMap)),
              inEntry: ZarCashEntry.fromMap(Map<String, Object?>.from(inMap)),
              idempotencyKey: entry.id,
            );
          case opAllocReplace:
            final rawAllocs = payload['allocations'];
            final rawBefore = payload['expectedBefore'];
            if (rawAllocs is! List || rawBefore is! List) {
              throw const FormatException('Invalid allocation outbox payload.');
            }
            await _remote.syncAllocationsReplace(
              settlementId: entry.entityId,
              allocations: [
                for (final row in rawAllocs)
                  ZarPaymentAllocation.fromMap(
                    Map<String, Object?>.from(row as Map),
                  ),
              ],
              expectedBefore: [
                for (final row in rawBefore)
                  Map<String, Object?>.from(row as Map),
              ],
              idempotencyKey: entry.id,
            );
          default:
            await _remote.syncCasUpsert(
              collection: entry.entityType,
              id: entry.entityId,
              data: payload,
              idempotencyKey: entry.id,
              expectedRevision: entry.baseRevision,
            );
        }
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

  void _markAccountingEventStatus(String eventId, String status) {
    final accounting = _accounting;
    if (accounting == null || eventId.trim().isEmpty) return;
    accounting.markEventSyncStatus(eventId, status);
  }

  bool _acceptAccountingPostResponse({
    required ZarSyncOutboxEntryRow outboxRow,
    required Map<String, Object?> command,
    required Map<String, Object?> response,
  }) {
    final eventId = response['eventId'];
    final fingerprint = response['payloadFingerprint'];
    final responseKey = response['idempotencyKey'];
    final responseWs = response['workspaceId'];
    if (eventId is! String || eventId.trim().isEmpty) {
      return false;
    }
    if (fingerprint is! String || fingerprint.trim().isEmpty) {
      return false;
    }
    if (responseKey is! String || responseKey.trim().isEmpty) {
      return false;
    }
    if (responseWs is! String || responseWs.trim().isEmpty) {
      return false;
    }
    if (responseWs != _remote.workspaceId) {
      return false;
    }
    final commandKey = command['idempotencyKey'];
    final commandWs = command['workspaceId'];
    if (commandKey is! String ||
        commandKey.isEmpty ||
        commandKey != outboxRow.id) {
      return false;
    }
    if (responseKey != commandKey || responseKey != outboxRow.id) {
      return false;
    }
    if (commandWs is String &&
        commandWs.isNotEmpty &&
        commandWs != responseWs) {
      return false;
    }
    // Local provisional event must exist with matching fingerprint — never
    // promote confirmed without a durable local identity. Server may mint a
    // different eventId; idempotencyKey + fingerprint bind the command.
    final accounting = _accounting;
    if (accounting == null) return false;
    if (outboxRow.entityId.trim().isEmpty) return false;
    final localFp = accounting.eventPayloadFingerprint(outboxRow.entityId);
    if (localFp == null || localFp.isEmpty || localFp != fingerprint) {
      return false;
    }
    // Effects must already be present locally before confirmed promotion.
    // tradeAgreement creates obligations only (no journal) — still valid.
    if (!accounting.hasPostedEffectsForEvent(outboxRow.entityId)) {
      return false;
    }
    return true;
  }

  /// When agreement ack already completed but dependent remap was interrupted,
  /// pull the authoritative snapshot (if needed) and remap a still-local
  /// delivery obligation via durable correlation — never by guessing.
  Future<bool> _remapDeliveryIfAuthoritativeObligationReady({
    required String outboxId,
    required String eventId,
    required Map<String, Object?> command,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return false;
    final payload = Map<String, Object?>.from(
      (command['payload'] as Map?) ?? const {},
    );
    final localObl = (payload['obligationId'] as String?)?.trim() ?? '';
    if (localObl.isEmpty) return false;
    final keys = accounting.obligationCorrelationKeys(localObl);
    if (keys == null) {
      // Local dependency identity missing — leave unresolved; do not invent.
      return false;
    }
    final ws = (command['workspaceId'] as String?)?.trim() ?? '';
    final at = (command['effectiveAt'] as String?)?.trim() ?? '';
    final localEventId =
        (command['localEventId'] as String?)?.trim() ?? eventId.trim();
    if (ws.isEmpty || at.isEmpty || localEventId.isEmpty) return false;

    String? serverObl = accounting.findObligationIdByCorrelation(
      workspaceId: ws,
      linkedTradeId: keys.linkedTradeId,
      assetIdentityKey: keys.assetIdentityKey,
      direction: keys.direction,
    );
    if (serverObl == null || serverObl.trim().isEmpty || serverObl == localObl) {
      // Authoritative id may arrive only after a snapshot pull.
      await _pullAuthoritativeAccounting();
      serverObl = accounting.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: keys.linkedTradeId,
        assetIdentityKey: keys.assetIdentityKey,
        direction: keys.direction,
      );
    }
    if (serverObl == null || serverObl.trim().isEmpty || serverObl == localObl) {
      return false;
    }
    final remappedPayload = Map<String, Object?>.from(payload)
      ..['obligationId'] = serverObl
      ..remove('localObligationIdPrior');
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: DateTime.parse(at).toUtc(),
      payload: remappedPayload,
    );
    accounting.remapPendingDeliveryAtomically(
      outboxId: outboxId,
      eventId: localEventId,
      localObligationId: localObl,
      serverObligationId: serverObl,
      newFingerprint: fp,
    );
    try {
      onAccountingSnapshotApplied?.call();
    } catch (error, stack) {
      debugPrint(
        'accounting rehydrate after interrupted delivery remap failed: '
        '$error\n$stack',
      );
    }
    return true;
  }

  /// Capture local obligation correlation for pending delivery outbox rows
  /// before an agreement snapshot supersedes locally minted ids.
  Future<List<({
    String outboxId,
    String localEventId,
    String localObligationId,
    String linkedTradeId,
    String assetIdentityKey,
    String direction,
    String workspaceId,
    String effectiveAt,
    Map<String, Object?> payload,
  })>> _capturePendingDeliveryObligationRemaps({
    required Map<String, Object?> agreementCommand,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return const [];
    final agrPayload = Map<String, Object?>.from(
      (agreementCommand['payload'] as Map?) ?? const {},
    );
    final agrTrade = (agrPayload['tradeId'] as String?)?.trim() ??
        (agrPayload['dealId'] as String?)?.trim() ??
        '';
    final agrAsset = (agrPayload['assetIdentityKey'] as String?)?.trim() ?? '';
    final agrSide = (agrPayload['side'] as String?)?.trim() ?? '';
    final agrDirection = agrSide == 'sell' ? 'deliver' : 'receive';
    final pending = await _outbox.pending();
    final out = <({
      String outboxId,
      String localEventId,
      String localObligationId,
      String linkedTradeId,
      String assetIdentityKey,
      String direction,
      String workspaceId,
      String effectiveAt,
      Map<String, Object?> payload,
    })>[];
    for (final entry in pending) {
      if (entry.entityType != ZarAccountingOutbox.entityType) continue;
      final envelope = Map<String, Object?>.from(
        jsonDecode(entry.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      if (command['economicType'] != 'delivery') continue;
      final payload = Map<String, Object?>.from(command['payload'] as Map);
      final localObl = (payload['obligationId'] as String?)?.trim() ?? '';
      if (localObl.isEmpty) continue;
      var linked = '';
      var asset = '';
      var direction = '';
      // Require durable local obligation correlation — never invent linkage
      // from the just-acked agreement when the dependency identity is missing.
      final keys = accounting.obligationCorrelationKeys(localObl);
      if (keys == null) {
        debugPrint(
          'delivery remap deferred: missing local obligation correlation '
          'for $localObl (outbox=${entry.id})',
        );
        continue;
      }
      linked = keys.linkedTradeId;
      asset = keys.assetIdentityKey;
      direction = keys.direction;
      // Only remap deliveries that belong to this agreement trade/asset.
      if (agrTrade.isEmpty || linked != agrTrade) continue;
      if (agrAsset.isEmpty || asset != agrAsset) continue;
      if (direction != agrDirection) continue;
      final ws = (command['workspaceId'] as String?)?.trim() ?? '';
      final at = (command['effectiveAt'] as String?)?.trim() ?? '';
      final localEventId =
          (command['localEventId'] as String?)?.trim() ?? entry.entityId;
      if (ws.isEmpty || at.isEmpty || localEventId.isEmpty) continue;
      out.add((
        outboxId: entry.id,
        localEventId: localEventId,
        localObligationId: localObl,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
        workspaceId: ws,
        effectiveAt: at,
        payload: payload,
      ));
    }
    return out;
  }

  Future<void> _applyPendingDeliveryObligationRemaps(
    List<({
      String outboxId,
      String localEventId,
      String localObligationId,
      String linkedTradeId,
      String assetIdentityKey,
      String direction,
      String workspaceId,
      String effectiveAt,
      Map<String, Object?> payload,
    })> pendingRemaps,
  ) async {
    final accounting = _accounting;
    if (accounting == null || pendingRemaps.isEmpty) return;
    for (final item in pendingRemaps) {
      final serverObl = accounting.findObligationIdByCorrelation(
        workspaceId: item.workspaceId,
        linkedTradeId: item.linkedTradeId,
        assetIdentityKey: item.assetIdentityKey,
        direction: item.direction,
      );
      if (serverObl == null || serverObl.trim().isEmpty) {
        debugPrint(
          'delivery remap deferred: no server obligation for '
          '${item.linkedTradeId}/${item.assetIdentityKey}/${item.direction} '
          'ws=${item.workspaceId} localObl=${item.localObligationId}',
        );
        continue;
      }
      if (serverObl == item.localObligationId) continue;
      debugPrint(
        'delivery remap ${item.localObligationId} -> $serverObl '
        'outbox=${item.outboxId}',
      );
      // Fingerprint must match the transport command (no local-only keys).
      final remappedPayload = Map<String, Object?>.from(item.payload)
        ..['obligationId'] = serverObl
        ..remove('localObligationIdPrior');
      final fp = ZarCanonicalAccountingCommand.fingerprint(
        workspaceId: item.workspaceId,
        economicType: ZarSettlementEconomicType.delivery,
        effectiveAt: DateTime.parse(item.effectiveAt).toUtc(),
        payload: remappedPayload,
      );
      // Single SQLite transaction: outbox + provisional event + fulfilment.
      accounting.remapPendingDeliveryAtomically(
        outboxId: item.outboxId,
        eventId: item.localEventId,
        localObligationId: item.localObligationId,
        serverObligationId: serverObl,
        newFingerprint: fp,
      );
    }
    try {
      onAccountingSnapshotApplied?.call();
    } catch (error, stack) {
      debugPrint('accounting rehydrate after delivery remap failed: $error\n$stack');
    }
  }

  Future<void> _pullAuthoritativeAccounting() async {
    try {
      await _pullAuthoritativeAccountingForRemap();
    } catch (error) {
      if (_isTransport(error)) {
        _markOffline();
        return;
      }
      _markDegraded('accounting snapshot failed: $error');
      // Do not claim online/synced for accounting after a mapping/server fault.
    }
  }

  /// Authoritative pull that surfaces failures to the agreement ack→remap path
  /// so the agreement outbox is retained until remap can complete.
  Future<void> _pullAuthoritativeAccountingForRemap() async {
    final accounting = _accounting;
    if (accounting == null) return;
    if (debugFailAuthoritativePullRemaining > 0) {
      debugFailAuthoritativePullRemaining -= 1;
      throw StateError('debug forced authoritative pull failure');
    }
    final snap = await _remote.fetchAccountingSnapshot();
    if (snap['complete'] == false || snap['truncated'] == true) {
      throw const FormatException(
        'اسنپ‌شات حسابداری ناقص/truncated است؛ رد شد.',
      );
    }
    final snapWs = snap['workspaceId'];
    if (snapWs is! String || snapWs != _remote.workspaceId) {
      throw const FormatException('اسنپ‌شات متعلق به این فضا نیست.');
    }
    accounting.applyServerAccountingSnapshot(
      snap,
      workspaceId: _remote.workspaceId,
    );
    // Snapshot is durable in SQLite — clear degrade even if in-memory
    // rehydrate below fails (otherwise banner sticks forever).
    _clearAccountingSyncError();
    try {
      onAccountingSnapshotApplied?.call();
    } catch (error, stack) {
      debugPrint('accounting rehydrate after snapshot failed: $error\n$stack');
    }
    _markOnline();
  }

  /// True when a tradeAgreement outbox row is still pending — delivery must
  /// wait so a failed agreement ack→remap cannot race a stale local POST.
  Future<bool> _deliveryStillWaitingAgreementRemap() async {
    final pending = await _outbox.pending();
    for (final row in pending) {
      if (row.entityType != ZarAccountingOutbox.entityType) continue;
      try {
        final envelope = Map<String, Object?>.from(
          jsonDecode(row.payloadJson) as Map,
        );
        final peer = Map<String, Object?>.from(envelope['command'] as Map);
        if ('${peer['economicType'] ?? ''}' == 'tradeAgreement') {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  Future<bool> _pendingDeliveryRemapsApplied(
    List<({
      String outboxId,
      String localEventId,
      String localObligationId,
      String linkedTradeId,
      String assetIdentityKey,
      String direction,
      String workspaceId,
      String effectiveAt,
      Map<String, Object?> payload,
    })> pendingRemaps,
  ) async {
    if (pendingRemaps.isEmpty) return true;
    for (final item in pendingRemaps) {
      final rows = await _outbox.pending();
      final match = rows.where((r) => r.id == item.outboxId).toList();
      if (match.isEmpty) {
        // Delivery already drained — treat as resolved only if event payload
        // no longer references the pre-remap local obligation.
        continue;
      }
      final envelope = Map<String, Object?>.from(
        jsonDecode(match.first.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      final payload = Map<String, Object?>.from(command['payload'] as Map);
      final obl = (payload['obligationId'] as String?)?.trim() ?? '';
      if (obl.isEmpty || obl == item.localObligationId) {
        return false;
      }
    }
    return true;
  }

  Future<void> _enqueueAndLocal({
    required String collection,
    required String id,
    required Map<String, Object?> data,
    required Future<void> Function() localWrite,
    String op = opUpsert,
    int? baseRevision,
  }) async {
    final base = baseRevision ?? _remote.readRevision(collection, id);
    await localWrite();
    await _outbox.enqueue(
      entityType: collection,
      entityId: id,
      op: op,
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
      unawaited(drainOutbox());
    } catch (error) {
      if (_isTransport(error)) {
        await _enqueueAndLocal(
          collection: cashEntries,
          id: entry.id,
          data: entry.toMap(),
          op: opCashAppend,
          baseRevision: 0,
          localWrite: () => _local.appendCashEntry(entry),
        );
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> transferCashBetweenCashboxes({
    required ZarCashEntry out,
    required ZarCashEntry inEntry,
  }) async {
    final transferId = out.transferId ?? inEntry.transferId;
    if (transferId == null) {
      throw const FormatException('Transfer id is required.');
    }
    try {
      await _remote.transferCashBetweenCashboxes(out: out, inEntry: inEntry);
      _markOnline();
      await _local.transferCashBetweenCashboxes(out: out, inEntry: inEntry);
      unawaited(drainOutbox());
    } catch (error) {
      if (_isTransport(error)) {
        await _enqueueAndLocal(
          collection: cashEntries,
          id: transferId,
          data: {
            'transferId': transferId,
            'out': out.toMap(),
            'in': inEntry.toMap(),
          },
          op: opCashTransfer,
          baseRevision: 0,
          localWrite: () =>
              _local.transferCashBetweenCashboxes(out: out, inEntry: inEntry),
        );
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
      unawaited(drainOutbox());
    } catch (error) {
      if (_isTransport(error)) {
        final snapshot = await _local.loadCompleteSnapshot();
        final prior = snapshot.paymentAllocations
            .where((row) => row.settlementId == settlementId)
            .toList(growable: false);
        final expectedBefore = [
          for (final row in prior)
            {
              'id': _remote.allocationRecordId(row),
              'data': row.toMap(),
            },
        ]..sort(
          (a, b) => (a['id']! as String).compareTo(b['id']! as String),
        );
        await _enqueueAndLocal(
          collection: allocationCollection,
          id: settlementId,
          op: opAllocReplace,
          baseRevision: 0,
          data: {
            'expectedBefore': expectedBefore,
            'allocations': [
              for (final row in allocations) row.toMap(),
            ],
          },
          localWrite: () =>
              _local.savePaymentAllocations(settlementId, allocations),
        );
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
  Future<void> saveCoinType(ZarCoinType coinType) => _saveCas(
    collection: coinTypes,
    id: coinType.id,
    data: coinType.toMap(),
    localWrite: () => _local.saveCoinType(coinType),
    remoteWrite: () => _remote.saveCoinType(coinType),
  );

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
  Future<void> saveCurrencyType(ZarCurrencyType currencyType) => _saveCas(
    collection: currencyTypes,
    id: currencyType.id,
    data: currencyType.toMap(),
    localWrite: () => _local.saveCurrencyType(currencyType),
    remoteWrite: () => _remote.saveCurrencyType(currencyType),
  );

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

  @override
  Future<List<ZarCashbox>> loadCashboxes({bool includeArchived = false}) =>
      _local.loadCashboxes(includeArchived: includeArchived);

  @override
  Future<void> saveCashbox(ZarCashbox cashbox) => _saveCas(
    collection: cashboxes,
    id: cashbox.id,
    data: cashbox.toMap(),
    localWrite: () => _local.saveCashbox(cashbox),
    remoteWrite: () => _remote.saveCashbox(cashbox),
  );

  @override
  Future<void> archiveCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: true, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> restoreCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: false, updatedAt: DateTime.now().toUtc()),
  );
}

enum ZarCloudSyncStatus { online, offline, degraded }

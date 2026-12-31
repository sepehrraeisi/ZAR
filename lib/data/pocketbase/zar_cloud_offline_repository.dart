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
import '../../domain/accounting/zar_stocktake_observation.dart';
import '../../domain/accounting/zar_c4_noloss_policy.dart';
import '../../domain/accounting/zar_canonical_command.dart';
import '../../domain/accounting/zar_cost_basis.dart';
import '../zar_domain_backup_codec.dart';
import '../zar_domain_repository.dart';
import 'zar_pocketbase_client.dart';
import 'zar_pocketbase_repository.dart';

/// Disposable-lab capture of one accounting POST and its actual outcome.
class ZarAccountingPostCapture {
  const ZarAccountingPostCapture({required this.body, this.error});

  final Map<String, Object?> body;
  final Object? error;
}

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
  final ValueNotifier<String?> accountingSyncError = ValueNotifier<String?>(
    null,
  );

  /// Invoked after a successful authoritative accounting snapshot commit so the
  /// in-memory ledger / UI store can re-hydrate from SQLite.
  void Function()? onAccountingSnapshotApplied;

  /// Lab-only: force the next N authoritative accounting pulls used by the
  /// agreement ack→remap path to fail so retention-until-remap can be tested.
  @visibleForTesting
  int debugFailAuthoritativePullRemaining = 0;

  /// Lab-only: after stocktake ACK, fail before outbox removal.
  @visibleForTesting
  String? debugFailAfterStocktakeAckIdempotencyKey;

  /// Lab-only override for stocktake observe responses.
  @visibleForTesting
  Map<String, Object?>? debugStocktakeObserveResponseOverride;

  /// Lab-only: after a successful authoritative snapshot apply, fail before
  /// durable delivery remap so post-snapshot recovery can be tested.
  @visibleForTesting
  int debugFailAfterAuthoritativeSnapshotRemaining = 0;

  /// Lab-only: after committed delivery remap (incl. cleared remapCorrelation)
  /// but before agreement outbox finalization.
  @visibleForTesting
  int debugFailAfterCommittedRemapRemaining = 0;

  /// Lab-only: after a successful accounting POST, fail before local
  /// acknowledgement so interrupted-ack recovery can be tested.
  @visibleForTesting
  int debugFailAfterAccountingPostRemaining = 0;

  /// Lab-only: interrupt acknowledgement only after this idempotency key posts.
  @visibleForTesting
  String? debugFailAfterAccountingPostIdempotencyKey;

  /// Lab-only: interrupt stocktake acknowledgement after a successful observe POST.
  @visibleForTesting
  String? debugFailAfterStocktakeObserveIdempotencyKey;

  /// Lab-only: after a successful native-FX sale preflight and before POST.
  @visibleForTesting
  Future<void> Function()? debugAfterFxSalePreflight;

  /// Opt-in disposable-lab capture. Ordinary runtime leaves this false.
  @visibleForTesting
  bool debugCaptureAccountingPosts = false;

  /// Paired accounting POST body and outcome. Populated only when capture is on.
  @visibleForTesting
  final List<ZarAccountingPostCapture> debugAccountingPostCaptures = [];

  void _recordAccountingPostCapture(
    Map<String, Object?> postBody,
    Object? error,
  ) {
    if (!debugCaptureAccountingPosts) return;
    debugAccountingPostCaptures.add(
      ZarAccountingPostCapture(
        body: Map<String, Object?>.from(postBody),
        error: error,
      ),
    );
  }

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
      rebuilt['$settlements:${s.id}'] = _remote.readRevision(settlements, s.id);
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
    final priorCoinIds = (await _local.loadCoinTypes(
      includeArchived: true,
    )).map((row) => row.id).toSet();
    final priorCurrencyIds = (await _local.loadCurrencyTypes(
      includeArchived: true,
    )).map((row) => row.id).toSet();
    final priorCashboxIds = (await _local.loadCashboxes(
      includeArchived: true,
    )).map((row) => row.id).toSet();
    await _local.ensureReady();
    if (!pushRemote || isOffline) return;

    Future<void> pushIgnoringForeignWorkspace(
      Future<void> Function() write,
    ) async {
      try {
        await write();
      } on ZarPocketBaseException catch (error) {
        final foreign =
            error.statusCode == 403 &&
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
        final foreign =
            error.statusCode == 403 &&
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
    final ordered = [...pending]
      ..sort((a, b) {
        int rank(ZarSyncOutboxEntryRow e) {
          if (e.entityType == 'stocktake_observation') return 6;
          if (e.entityType != ZarAccountingOutbox.entityType) return 1;
          try {
            final envelope = Map<String, Object?>.from(
              jsonDecode(e.payloadJson) as Map,
            );
            final command = Map<String, Object?>.from(
              envelope['command'] as Map,
            );
            final t = '${command['economicType'] ?? ''}';
            if (t == 'tradeAgreement' || t == 'fxArConversionAgreement') {
              return 0;
            }
            if (t == 'delivery') return 2;
            if (t == 'saleReturn' ||
                t == 'purchaseReturn' ||
                t == 'fxArConversionReceiptReversal') {
              return 3;
            }
            if (t == 'supplierPrepayment' ||
                t == 'customerAdvance' ||
                t == 'payablePayment' ||
                t == 'collection' ||
                t == 'fxArConversionReceipt' ||
                t == 'posCapture' ||
                t == 'checkReceive' ||
                t == 'checkIssue' ||
                t == 'bankTransferInitiate') {
              return 4;
            }
            if (t == 'posSettlement' ||
                t == 'posCancel' ||
                t == 'checkPresent' ||
                t == 'checkCollect' ||
                t == 'checkPay' ||
                t == 'checkCancel' ||
                t == 'checkReturn' ||
                t == 'bankTransferConfirm' ||
                t == 'bankTransferReturn') {
              return 5;
            }
          } catch (_) {}
          return 1;
        }

        final ra = rank(a);
        final rb = rank(b);
        if (ra != rb) return ra.compareTo(rb);
        return a.createdAtMicros.compareTo(b.createdAtMicros);
      });
    final pendingDeliveryAssets = <String>{};
    for (final entry in ordered) {
      try {
        if (entry.entityType == 'stocktake_observation') {
          await _drainStocktakeObservation(entry);
          continue;
        }
        if (entry.entityType == ZarAccountingOutbox.entityType) {
          final acctOutbox = ZarAccountingOutbox(_local.database);
          var accountingType = '';
          var envelope = <String, Object?>{};
          var command = <String, Object?>{};
          try {
            // Always re-read payload — chained remap may have rewritten
            // obligationId after a prior tradeAgreement ack in this drain.
            final freshRows = await (_local.database.select(
              _local.database.zarSyncOutboxEntries,
            )..where((r) => r.id.equals(entry.id))).get();
            if (freshRows.isEmpty) continue;
            final fresh = freshRows.single;
            if (fresh.status != ZarSyncOutbox.statusPending) continue;
            envelope = Map<String, Object?>.from(
              jsonDecode(fresh.payloadJson) as Map,
            );
            command = Map<String, Object?>.from(envelope['command'] as Map);
            accountingType = '${command['economicType'] ?? ''}';
            if (_isC4HeldAccountingCommand(
              command: command,
              eventId: fresh.entityId,
            )) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError:
                    'C4 lab transform transport blocked; pending payload retained',
              );
              continue;
            }
            // Recover half-applied remaps, and re-resolve authoritative
            // obligation ids when agreement was already acked but dependent
            // remap was interrupted before the delivery POST.
            if (_isC3BoundAccountingCommand(
                  command: command,
                  eventId: fresh.entityId,
                ) &&
                _settlementDependsOnHeldC3Delivery(
                  command: command,
                  settlementEventId: fresh.entityId,
                ) &&
                await _c3OpeningDeliveryStillPending(
                  command: command,
                  settlementEventId: fresh.entityId,
                )) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError: 'waiting for C3 delivery POST',
              );
              continue;
            }
            final pendingType = '${command['economicType'] ?? ''}';
            if (_isObligationLinkedSettlement(pendingType) &&
                await _openingDeliveryStillPending(
                  command: command,
                  settlementEventId: fresh.entityId,
                )) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError: 'waiting for opening delivery POST',
              );
              continue;
            }
            if (_isObligationLinkedSettlement(pendingType)) {
              final remappedSettlement =
                  await _remapSettlementIfAuthoritativeObligationReady(
                    outboxId: entry.id,
                    eventId: entry.entityId,
                    command: command,
                  );
              if (!remappedSettlement) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for settlement obligation remap',
                );
                continue;
              }
              final refreshedSettlement = await (_local.database.select(
                _local.database.zarSyncOutboxEntries,
              )..where((t) => t.id.equals(entry.id))).get();
              if (refreshedSettlement.isEmpty) continue;
              final envSettle = Map<String, Object?>.from(
                jsonDecode(refreshedSettlement.single.payloadJson) as Map,
              );
              command = Map<String, Object?>.from(envSettle['command'] as Map);
              if ((pendingType == 'posCapture' ||
                      pendingType == 'checkReceive' ||
                      pendingType == 'checkIssue') &&
                  debugFailAfterCommittedRemapRemaining > 0) {
                debugFailAfterCommittedRemapRemaining -= 1;
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'debug forced failure after committed E2-H remap',
                );
                continue;
              }
            }
            if ('${command['economicType'] ?? ''}' == 'delivery') {
              final deliveryAsset = await _deliveryAssetIdentity(
                deliveryCommand: command,
                deliveryEnvelope: envelope,
              );
              // Hold only the proven affected pool. Independent EUR traffic
              // must not wait for a pending USD receipt/sale.
              if (deliveryAsset.isNotEmpty &&
                  pendingDeliveryAssets.contains(deliveryAsset)) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for earlier delivery POST',
                );
                continue;
              }
              // Only block this delivery when its own agreement remap is still
              // pending — unrelated deliveries must not be stalled.
              if (await _deliveryStillWaitingAgreementRemap(
                deliveryCommand: command,
                deliveryEnvelope: envelope,
              )) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for agreement obligation remap',
                );
                if (deliveryAsset.isNotEmpty) {
                  pendingDeliveryAssets.add(deliveryAsset);
                }
                continue;
              }
              final recovered =
                  _accounting?.recoverPendingDeliveryRemapIfNeeded(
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
                )..where((t) => t.id.equals(entry.id))).get();
                if (refreshed.isEmpty) continue;
                final env2 = Map<String, Object?>.from(
                  jsonDecode(refreshed.single.payloadJson) as Map,
                );
                command = Map<String, Object?>.from(env2['command'] as Map);
                accountingType = '${command['economicType'] ?? ''}';
              }
              // Server POST allocates COGS from the current acknowledged layer.
              // A backdated pending sale whose immutable local COGS would be
              // repriced by that basis must stay held; do not POST.
              if (await _fxSaleWouldRepriceOnServerPost(
                eventId: fresh.entityId,
                command: command,
                envelope: envelope,
              )) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError:
                      'waiting for compatible server cost basis; pending FX sale retained',
                );
                if (deliveryAsset.isNotEmpty) {
                  pendingDeliveryAssets.add(deliveryAsset);
                }
                continue;
              }
              final afterPreflight = debugAfterFxSalePreflight;
              if (afterPreflight != null &&
                  await _isPendingCostConsumingSale(
                    eventId: fresh.entityId,
                    command: command,
                    envelope: envelope,
                  )) {
                debugAfterFxSalePreflight = null;
                await afterPreflight();
              }
            }
            await _outbox.markAttempt(entry.id, attempts: fresh.attempts + 1);
            final economicType = '${command['economicType'] ?? ''}';
            final commandKey = '${command['idempotencyKey'] ?? ''}'.trim();
            // Already-acked agreement retained for remap after snapshot/restart:
            // skip HTTP POST (local event id may have been superseded) and only
            // complete durable dependent remap.
            final alreadyAckedAgreement =
                economicType == 'tradeAgreement' &&
                commandKey.isNotEmpty &&
                (_accounting?.isIdempotencyAcknowledged(commandKey) ?? false);
            if (alreadyAckedAgreement &&
                !_validateAlreadyAcknowledgedAgreement(
                  outboxRow: entry,
                  command: command,
                )) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError:
                    'acknowledged agreement fingerprint/workspace mismatch',
              );
              continue;
            }
            if (await _e2hLifecycleOriginStillPending(command)) {
              await acctOutbox.markStatus(
                entry.id,
                ZarAccountingSyncStatus.pending,
                lastError: 'waiting for E2-H origin POST',
              );
              continue;
            }
            if (_isTx16AgreementLinked('${command['economicType'] ?? ''}')) {
              final remappedAgreement =
                  await _remapTx16AgreementEventIdIfAuthoritativeReady(
                    outboxId: entry.id,
                    command: command,
                  );
              if (!remappedAgreement) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for TX-16 agreement event remap',
                );
                continue;
              }
              final refreshedAgreement = await (_local.database.select(
                _local.database.zarSyncOutboxEntries,
              )..where((t) => t.id.equals(entry.id))).get();
              if (refreshedAgreement.isEmpty) continue;
              final envAgreement = Map<String, Object?>.from(
                jsonDecode(refreshedAgreement.single.payloadJson) as Map,
              );
              command = Map<String, Object?>.from(
                envAgreement['command'] as Map,
              );
              envelope = envAgreement;
            }
            if (_isE2hOriginalEventLinked('${command['economicType'] ?? ''}')) {
              final remappedOriginal =
                  await _remapE2hOriginalEventIdIfAuthoritativeReady(
                    outboxId: entry.id,
                    command: command,
                  );
              if (!remappedOriginal) {
                await acctOutbox.markStatus(
                  entry.id,
                  ZarAccountingSyncStatus.pending,
                  lastError: 'waiting for E2-H original event remap',
                );
                continue;
              }
              final refreshedOriginal = await (_local.database.select(
                _local.database.zarSyncOutboxEntries,
              )..where((t) => t.id.equals(entry.id))).get();
              if (refreshedOriginal.isEmpty) continue;
              final envOriginal = Map<String, Object?>.from(
                jsonDecode(refreshedOriginal.single.payloadJson) as Map,
              );
              command = Map<String, Object?>.from(
                envOriginal['command'] as Map,
              );
              envelope = envOriginal;
            }
            if (!alreadyAckedAgreement) {
              late final Map<String, Object?> response;
              try {
                final postBody = await _accountingPostBody(
                  eventId: entry.entityId,
                  command: command,
                  envelope: envelope,
                );
                if (await _isPendingCostConsumingSale(
                      eventId: entry.entityId,
                      command: command,
                      envelope: envelope,
                    ) &&
                    '${postBody['expectedCogsToman'] ?? ''}'.trim().isEmpty) {
                  await acctOutbox.markStatus(
                    entry.id,
                    ZarAccountingSyncStatus.pending,
                    lastError:
                        'waiting for compatible server cost basis; pending FX sale retained',
                  );
                  if (accountingType == 'delivery') {
                    final heldAsset = await _deliveryAssetIdentity(
                      deliveryCommand: command,
                      deliveryEnvelope: envelope,
                    );
                    if (heldAsset.isNotEmpty) {
                      pendingDeliveryAssets.add(heldAsset);
                    }
                  }
                  continue;
                }
                try {
                  response = await _remote.syncAccountingPost(postBody);
                  _recordAccountingPostCapture(postBody, null);
                } catch (error) {
                  _recordAccountingPostCapture(postBody, error);
                  rethrow;
                }
              } on ZarPocketBaseException catch (error) {
                final msg = error.message;
                if (error.statusCode == 409 ||
                    msg.contains('idempotency key reused')) {
                  throw ZarAccountingOutboxConflict(msg);
                }
                if (msg.toLowerCase().contains(
                      'native fx sale cogs precondition failed',
                    ) ||
                    msg.toLowerCase().contains(
                      'coin sale cogs precondition failed',
                    ) ||
                    msg.toLowerCase().contains(
                      'silver sale cogs precondition failed',
                    ) ||
                    msg.toLowerCase().contains(
                      'jewelry sale cogs precondition failed',
                    )) {
                  await acctOutbox.markStatus(
                    entry.id,
                    ZarAccountingSyncStatus.pending,
                    lastError:
                        'waiting for compatible server cost basis; pending FX sale retained',
                  );
                  if (accountingType == 'delivery') {
                    final heldAsset = await _deliveryAssetIdentity(
                      deliveryCommand: command,
                      deliveryEnvelope: envelope,
                    );
                    if (heldAsset.isNotEmpty) {
                      pendingDeliveryAssets.add(heldAsset);
                    }
                  }
                  continue;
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
              final interruptKey =
                  debugFailAfterAccountingPostIdempotencyKey?.trim() ?? '';
              if (ok && interruptKey.isNotEmpty && commandKey == interruptKey) {
                debugFailAfterAccountingPostIdempotencyKey = null;
                throw StateError(
                  'debug forced interrupted acknowledgement after POST',
                );
              }
              if (ok && debugFailAfterAccountingPostRemaining > 0) {
                debugFailAfterAccountingPostRemaining -= 1;
                throw StateError(
                  'debug forced interrupted acknowledgement after POST',
                );
              }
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
            }
            _markOnline();
            if (economicType == 'tradeAgreement') {
              try {
                final pendingRemaps =
                    await _capturePendingDeliveryObligationRemaps(
                      agreementCommand: command,
                    );
                // Missing capture must not mean "done" when a dependent delivery
                // still carries an unresolved local obligation / durable corr.
                if (pendingRemaps.isEmpty &&
                    await _agreementHasUnresolvedDeliveryRemap(
                      agreementCommand: command,
                    )) {
                  throw StateError(
                    'dependent delivery remap correlation missing or incomplete',
                  );
                }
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
                // Remap committed + corr cleared; agreement outbox still present.
                if (debugFailAfterCommittedRemapRemaining > 0) {
                  debugFailAfterCommittedRemapRemaining -= 1;
                  throw StateError(
                    'debug forced failure after committed remap '
                    'before agreement outbox finalization',
                  );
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
                final stalled = await _agreementDependentAssets(
                  agreementCommand: command,
                );
                pendingDeliveryAssets.addAll(stalled);
                continue;
              }
            }
            if (economicType == 'delivery') {
              try {
                await _hydrateAndRemapSettlementsAfterDeliveryAck();
              } catch (error, stack) {
                debugPrint(
                  'post-delivery snapshot/settlement remap deferred: '
                  '$error\n$stack',
                );
              }
            }
            await acctOutbox.markStatus(
              entry.id,
              ZarAccountingSyncStatus.acknowledged,
            );
            await _outbox.remove(entry.id);
            if ('${command['economicType'] ?? ''}' == 'delivery') {
              final doneAsset = await _deliveryAssetIdentity(
                deliveryCommand: command,
                deliveryEnvelope: envelope,
              );
              if (doneAsset.isNotEmpty) {
                pendingDeliveryAssets.remove(doneAsset);
              }
            }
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
            if (accountingType == 'delivery') {
              final rejectedAsset = await _deliveryAssetIdentity(
                deliveryCommand: command,
                deliveryEnvelope: envelope,
              );
              if (rejectedAsset.isNotEmpty) {
                pendingDeliveryAssets.add(rejectedAsset);
              }
            }
            try {
              onAccountingSnapshotApplied?.call();
            } catch (error, stack) {
              debugPrint(
                'accounting rehydrate after rejection failed: $error\n$stack',
              );
            }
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
            try {
              onAccountingSnapshotApplied?.call();
            } catch (error, stack) {
              debugPrint(
                'accounting rehydrate after conflict failed: $error\n$stack',
              );
            }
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
            if (accountingType == 'delivery') {
              final failedAsset = await _deliveryAssetIdentity(
                deliveryCommand: command,
                deliveryEnvelope: envelope,
              );
              if (failedAsset.isNotEmpty) {
                pendingDeliveryAssets.add(failedAsset);
              }
            }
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
              throw const FormatException(
                'Invalid cash transfer outbox payload.',
              );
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

  /// C3 lot-bound deliveries/returns. C5 remaps identities after HTTP sync.
  bool _isC3BoundAccountingCommand({
    required Map<String, Object?> command,
    required String eventId,
  }) {
    final payload = command['payload'];
    final map = payload is Map
        ? Map<String, Object?>.from(payload)
        : const <String, Object?>{};
    final lot = (map['meltedLotId'] as String?)?.trim() ?? '';
    if (lot.isNotEmpty) return true;
    final accounting = _accounting;
    if (accounting == null) return false;
    final bindings = accounting.loadMeltedLotBindings(_remote.workspaceId);
    final id = eventId.trim();
    if (bindings.any((b) => b.eventId == id)) return true;
    final type = '${command['economicType'] ?? ''}';
    if (type == 'saleReturn' || type == 'purchaseReturn') {
      final original = (map['originalEventId'] as String?)?.trim() ?? '';
      if (original.isNotEmpty && bindings.any((b) => b.eventId == original)) {
        return true;
      }
    }
    if (_settlementDependsOnHeldC3Delivery(
      command: command,
      settlementEventId: id,
    )) {
      return true;
    }
    return false;
  }

  /// Recognized AP/AR that originated from a C3 delivery must POST after that delivery.
  bool _settlementDependsOnHeldC3Delivery({
    required Map<String, Object?> command,
    required String settlementEventId,
  }) {
    final type = '${command['economicType'] ?? ''}';
    if (type != 'payablePayment' &&
        type != 'collection' &&
        type != 'fxArConversionReceipt' &&
        type != 'fxArConversionAgreement') {
      return false;
    }
    final accounting = _accounting;
    if (accounting == null || settlementEventId.trim().isEmpty) return false;
    final payload = command['payload'];
    final map = payload is Map
        ? Map<String, Object?>.from(payload)
        : const <String, Object?>{};
    final fulfillments = accounting.obligationIdsFulfilledBySettlementEvent(
      settlementEventId,
    );
    final obligationIds = <String>{...fulfillments};
    final explicit = (map['obligationId'] as String?)?.trim() ?? '';
    if (explicit.isNotEmpty) obligationIds.add(explicit);
    // Implicit selection is recorded only by fulfilment rows. Missing lineage
    // cannot prove independence from a held C3 delivery.
    if (obligationIds.isEmpty) return true;
    if (explicit.isNotEmpty &&
        fulfillments.isNotEmpty &&
        !fulfillments.contains(explicit)) {
      return true;
    }
    for (final obl in obligationIds) {
      final opening = accounting.obligationOpeningEventId(obl);
      if (opening == null || opening.isEmpty) return true;
      if (_eventIdIsC3LotBound(opening)) return true;
    }
    return false;
  }

  /// Recognized AP/AR opened by a delivery must POST after that delivery ack.
  Future<bool> _openingDeliveryStillPending({
    required Map<String, Object?> command,
    required String settlementEventId,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return true;
    final payload = command['payload'];
    final map = payload is Map
        ? Map<String, Object?>.from(payload)
        : const <String, Object?>{};
    final obligationIds = <String>{
      ...accounting.obligationIdsFulfilledBySettlementEvent(settlementEventId),
    };
    final explicit = (map['obligationId'] as String?)?.trim() ?? '';
    if (explicit.isNotEmpty) obligationIds.add(explicit);
    if (obligationIds.isEmpty) return false;
    for (final obl in obligationIds) {
      final opening = accounting.obligationOpeningEventId(obl);
      if (opening == null || opening.isEmpty) continue;
      final rows = accounting.rawDatabase.select(
        '''SELECT economic_type, sync_status FROM zar_acct_events
           WHERE event_id = ? LIMIT 1''',
        [opening],
      );
      if (rows.isEmpty) continue;
      if ('${rows.first['economic_type'] ?? ''}' != 'delivery') continue;
      if ('${rows.first['sync_status'] ?? ''}' !=
          ZarAccountingLedgerStore.syncAcknowledged) {
        return true;
      }
    }
    return false;
  }

  /// C4 events and later affected-pool cost-dependent posts stay pre-transport.
  bool _isC4HeldAccountingCommand({
    required Map<String, Object?> command,
    required String eventId,
  }) {
    final type = '${command['economicType'] ?? ''}';
    if (ZarC4NoLossPolicy.isC4EconomicTypeName(type)) return true;
    final accounting = _accounting;
    if (accounting == null) return false;
    return accounting.eventIsC4Held(
      workspaceId: _remote.workspaceId,
      eventId: eventId,
    );
  }

  Future<void> _drainStocktakeObservation(ZarSyncOutboxEntryRow entry) async {
    final accounting = _accounting;
    if (accounting == null) return;
    final envelope = Map<String, Object?>.from(
      jsonDecode(entry.payloadJson) as Map,
    );
    final observation = Map<String, Object?>.from(
      (envelope['observation'] as Map?) ?? const {},
    );
    final key = '${observation['idempotencyKey'] ?? entry.id}';
    try {
      final local = accounting.loadStocktakeByIdempotency(
        workspaceId: _remote.workspaceId,
        idempotencyKey: key,
      );
      if (local == null) {
        throw const FormatException('local stocktake observation missing.');
      }
      _assertStocktakeOutboxMatchesLocal(
        local: local,
        observation: observation,
      );
      final response =
          debugStocktakeObserveResponseOverride ??
          await _remote.syncStocktakeObserve({
            'workspaceId': _remote.workspaceId,
            ...observation,
          });
      debugStocktakeObserveResponseOverride = null;
      final interrupt =
          debugFailAfterStocktakeObserveIdempotencyKey?.trim() ?? '';
      if (interrupt.isNotEmpty && interrupt == key) {
        debugFailAfterStocktakeObserveIdempotencyKey = null;
        throw StateError(
          'debug forced interrupted acknowledgement after stocktake observe',
        );
      }
      final rawObservation = response['observation'];
      if (rawObservation is! Map) {
        throw const FormatException('stocktake observe response incomplete.');
      }
      final remoteObservation = Map<String, Object?>.from(rawObservation);
      _assertAuthoritativeStocktakeAck(local: local, remote: remoteObservation);
      accounting.markStocktakeAcknowledged(
        workspaceId: _remote.workspaceId,
        idempotencyKey: key,
        recordedAt: DateTime.parse(
          '${remoteObservation['recordedAt']}',
        ).toUtc(),
        captureBasis: ZarStocktakeCapture.parseCaptureBasis(
          remoteObservation['captureBasis'],
        ),
        authoritySeal: '${remoteObservation['authoritySeal'] ?? ''}',
      );
      final ackInterrupt =
          debugFailAfterStocktakeAckIdempotencyKey?.trim() ?? '';
      if (ackInterrupt.isNotEmpty && ackInterrupt == key) {
        debugFailAfterStocktakeAckIdempotencyKey = null;
        throw StateError(
          'debug forced interrupted outbox removal after stocktake ack',
        );
      }
      await ZarSyncOutbox(_local.database).remove(entry.id);
      _markOnline();
    } on FormatException {
      rethrow;
    } on ZarPocketBaseException catch (error) {
      if (_isTransport(error)) {
        _markOffline();
        return;
      }
      await ZarAccountingOutbox(_local.database).markStatus(
        entry.id,
        error.statusCode == 409
            ? ZarAccountingSyncStatus.conflict
            : ZarAccountingSyncStatus.rejected,
        lastError: error.message,
      );
    }
  }

  void _assertStocktakeOutboxMatchesLocal({
    required ZarStocktakeObservation local,
    required Map<String, Object?> observation,
  }) {
    if ('${observation['observationId'] ?? ''}' != local.observationId ||
        '${observation['idempotencyKey'] ?? ''}' != local.idempotencyKey ||
        '${observation['payloadFingerprint'] ?? ''}' !=
            local.payloadFingerprint ||
        jsonEncode(
              ZarStocktakeCapture.parseCaptureBasis(
                observation['captureBasis'],
              ),
            ) !=
            jsonEncode(local.captureBasis)) {
      throw const FormatException(
        'stocktake outbox payload conflicts with local observation.',
      );
    }
  }

  void _assertAuthoritativeStocktakeAck({
    required ZarStocktakeObservation local,
    required Map<String, Object?> remote,
  }) {
    const requiredFields = [
      'observationId',
      'workspaceId',
      'cashboxId',
      'assetIdentityKey',
      'unit',
      'ownership',
      'cutoffAt',
      'bookQuantity',
      'observedQuantity',
      'difference',
      'reason',
      'actorId',
      'permission',
      'recordedAt',
      'idempotencyKey',
      'payloadFingerprint',
      'lineage',
      'syncStatus',
      'effectScope',
      'captureBasis',
      'authoritySeal',
    ];
    for (final field in requiredFields) {
      if (!remote.containsKey(field) || remote[field] == null) {
        throw const FormatException('stocktake observe response incomplete.');
      }
      if (field != 'captureBasis' && '${remote[field]}'.trim().isEmpty) {
        throw const FormatException('stocktake observe response incomplete.');
      }
    }
    final canonicalId = ZarStocktakeCapture.observationIdFor(
      workspaceId: local.workspaceId,
      idempotencyKey: local.idempotencyKey,
    );
    final remoteRecordedAt = DateTime.tryParse('${remote['recordedAt']}');
    final remoteCutoff = DateTime.tryParse('${remote['cutoffAt']}');
    if (remoteRecordedAt == null || remoteCutoff == null) {
      throw const FormatException(
        'stocktake observe response recording/cutoff time invalid.',
      );
    }
    if ('${remote['syncStatus']}' !=
        ZarAccountingLedgerStore.syncAcknowledged) {
      throw const FormatException(
        'stocktake observe response is not authoritatively acknowledged.',
      );
    }
    if ('${remote['observationId']}' != canonicalId ||
        local.observationId != canonicalId ||
        '${remote['workspaceId']}' != local.workspaceId ||
        '${remote['cashboxId']}' != local.cashboxId ||
        '${remote['assetIdentityKey']}' != local.assetIdentityKey ||
        '${remote['unit']}' != local.unit ||
        '${remote['ownership']}' != local.ownership.name ||
        remoteCutoff.toUtc().toIso8601String() !=
            local.cutoffAt.toUtc().toIso8601String() ||
        '${remote['reason']}' != local.reason ||
        '${remote['actorId']}' != local.actorId ||
        '${remote['permission']}' != local.permission ||
        '${remote['idempotencyKey']}' != local.idempotencyKey ||
        '${remote['effectScope']}' != local.effectScope ||
        '${remote['payloadFingerprint']}' != local.payloadFingerprint ||
        '${remote['lineage']}' != local.lineage ||
        jsonEncode(
              ZarStocktakeCapture.parseCaptureBasis(remote['captureBasis']),
            ) !=
            jsonEncode(local.captureBasis) ||
        ZarExactDecimal.parse('${remote['observedQuantity']}').toString() !=
            ZarExactDecimal.parse(local.observedQuantity).toString() ||
        ZarExactDecimal.parse('${remote['bookQuantity']}').toString() !=
            ZarExactDecimal.parse(local.bookQuantity).toString() ||
        ZarExactDecimal.parseSigned('${remote['difference']}').toString() !=
            ZarExactDecimal.parseSigned(local.difference).toString()) {
      throw const FormatException(
        'stocktake observe response conflicts with local observation.',
      );
    }
    final expectedSeal = ZarStocktakeCapture.authoritySealFor(
      observationId: '${remote['observationId']}',
      payloadFingerprint: '${remote['payloadFingerprint']}',
      recordedAt: remoteRecordedAt.toUtc(),
    );
    if ('${remote['authoritySeal']}' != expectedSeal) {
      throw const FormatException(
        'stocktake observe response authority seal does not match recording time.',
      );
    }
    if (local.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
      if (local.recordedAt.toUtc().millisecondsSinceEpoch !=
              remoteRecordedAt.toUtc().millisecondsSinceEpoch ||
          local.authoritySeal != '${remote['authoritySeal']}') {
        throw const FormatException(
          'acknowledged stocktake recording time cannot be replaced.',
        );
      }
    }
    ZarStocktakeCapture.assertInternallyConsistent(
      ZarStocktakeObservation.fromMap({
        ...remote,
        'syncStatus': ZarAccountingLedgerStore.syncAcknowledged,
      }),
    );
  }

  /// Lab witness: transport classification uses the shared durable hold.
  @visibleForTesting
  bool debugIsC4HeldAccountingCommand({
    required Map<String, Object?> command,
    required String eventId,
  }) => _isC4HeldAccountingCommand(command: command, eventId: eventId);

  bool _eventIdIsC3LotBound(String eventId) {
    final accounting = _accounting;
    final id = eventId.trim();
    if (accounting == null || id.isEmpty) return false;
    final bindings = accounting.loadMeltedLotBindings(_remote.workspaceId);
    if (bindings.any((b) => b.eventId == id)) return true;
    final rows = accounting.rawDatabase.select(
      '''SELECT economic_type, payload_json FROM zar_acct_events
         WHERE event_id = ? LIMIT 1''',
      [id],
    );
    if (rows.isEmpty) return false;
    try {
      final commandPayload = Map<String, Object?>.from(
        jsonDecode(rows.first['payload_json'] as String) as Map,
      );
      if ('${commandPayload['meltedLotId'] ?? ''}'.trim().isNotEmpty) {
        return true;
      }
      final economicType = '${rows.first['economic_type'] ?? ''}';
      if (economicType == 'saleReturn' || economicType == 'purchaseReturn') {
        final original = '${commandPayload['originalEventId'] ?? ''}'.trim();
        if (original.isNotEmpty && bindings.any((b) => b.eventId == original)) {
          return true;
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  bool _outboxRowIsC3Bound(ZarSyncOutboxEntryRow row) {
    if (row.entityType != ZarAccountingOutbox.entityType) return false;
    try {
      final envelope = Map<String, Object?>.from(
        jsonDecode(row.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      // C5: C3 rows remap with B5 delivery remap. C4 remains held separately.
      return _isC4HeldAccountingCommand(
        command: command,
        eventId: row.entityId,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> _c3OpeningDeliveryStillPending({
    required Map<String, Object?> command,
    required String settlementEventId,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return true;
    final payload = command['payload'];
    final map = payload is Map
        ? Map<String, Object?>.from(payload)
        : const <String, Object?>{};
    final obligationIds = <String>{
      ...accounting.obligationIdsFulfilledBySettlementEvent(settlementEventId),
    };
    final explicit = (map['obligationId'] as String?)?.trim() ?? '';
    if (explicit.isNotEmpty) obligationIds.add(explicit);
    if (obligationIds.isEmpty) return true;
    for (final obl in obligationIds) {
      final opening = accounting.obligationOpeningEventId(obl);
      if (opening == null || opening.isEmpty) return true;
      if (!_eventIdIsC3LotBound(opening)) continue;
      final rows = accounting.rawDatabase.select(
        'SELECT sync_status FROM zar_acct_events WHERE event_id = ? LIMIT 1',
        [opening],
      );
      if (rows.isEmpty) return true;
      if ('${rows.first['sync_status'] ?? ''}' !=
          ZarAccountingLedgerStore.syncAcknowledged) {
        return true;
      }
    }
    return false;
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
    // After authoritative snapshot, the outbox entityId may be superseded —
    // resolve by idempotency key when the original local id is gone.
    final accounting = _accounting;
    if (accounting == null) return false;
    var localEventId = outboxRow.entityId.trim();
    if (localEventId.isEmpty) return false;
    var localFp = accounting.eventPayloadFingerprint(localEventId);
    if (localFp == null || localFp.isEmpty || localFp != fingerprint) {
      final byKey = accounting.eventIdForIdempotencyKey(commandKey);
      if (byKey == null || byKey.isEmpty) return false;
      localEventId = byKey;
      localFp = accounting.eventPayloadFingerprint(localEventId);
      if (localFp == null || localFp.isEmpty || localFp != fingerprint) {
        return false;
      }
    }
    // Effects must already be present locally before confirmed promotion.
    // tradeAgreement creates obligations only (no journal) — still valid.
    if (!accounting.hasPostedEffectsForEvent(localEventId)) {
      return false;
    }
    return true;
  }

  Future<void> _hydrateAndRemapSettlementsAfterDeliveryAck() async {
    await _capturePendingSettlementCorrelations();
    await _pullAuthoritativeAccountingForRemap();
    await _remapPendingSettlements();
  }

  Future<void> _capturePendingSettlementCorrelations() async {
    final accounting = _accounting;
    if (accounting == null) return;
    final pending = await _outbox.pending();
    for (final entry in pending) {
      if (entry.entityType != ZarAccountingOutbox.entityType) continue;
      final envelope = Map<String, Object?>.from(
        jsonDecode(entry.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      final type = '${command['economicType'] ?? ''}';
      if (!_isObligationLinkedSettlement(type)) continue;
      final payload = Map<String, Object?>.from(
        (command['payload'] as Map?) ?? const {},
      );
      final localObl = _settlementLocalObligationId(
        accounting: accounting,
        eventId: entry.entityId,
        payload: payload,
        envelope: envelope,
      );
      if (localObl.isEmpty) continue;
      await _persistOpeningObligationLineage(
        accounting: accounting,
        outboxId: entry.id,
        envelope: envelope,
        localObligationId: localObl,
      );
      final keys = accounting.obligationCorrelationKeys(localObl);
      final durable = _readRemapCorrelation(envelope);
      final linked = keys?.linkedTradeId ?? durable?.linkedTradeId ?? '';
      final asset = keys?.assetIdentityKey ?? durable?.assetIdentityKey ?? '';
      final direction = keys?.direction ?? durable?.direction ?? '';
      if (linked.isEmpty || asset.isEmpty || direction.isEmpty) continue;
      await _persistRemapCorrelation(
        outboxId: entry.id,
        envelope: envelope,
        localObligationId: durable?.localObligationId ?? localObl,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
      );
    }
  }

  String _settlementLocalObligationId({
    required ZarAccountingSqlite accounting,
    required String eventId,
    required Map<String, Object?> payload,
    required Map<String, Object?> envelope,
  }) {
    final explicit = (payload['obligationId'] as String?)?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final prior = _envelopeLocalObligationIdPrior(envelope);
    if (prior.isNotEmpty) return prior;
    final durable = _readRemapCorrelation(envelope);
    if (durable != null) return durable.localObligationId;
    final fulfilled = accounting.obligationIdsFulfilledBySettlementEvent(
      eventId,
    );
    if (fulfilled.length == 1) return fulfilled.single;
    return '';
  }

  Future<void> _remapPendingSettlements() async {
    final pending = await _outbox.pending();
    for (final entry in pending) {
      if (entry.entityType != ZarAccountingOutbox.entityType) continue;
      final envelope = Map<String, Object?>.from(
        jsonDecode(entry.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      final type = '${command['economicType'] ?? ''}';
      if (!_isObligationLinkedSettlement(type)) continue;
      if (_isC4HeldAccountingCommand(
        command: command,
        eventId: entry.entityId,
      )) {
        continue;
      }
      await _remapSettlementIfAuthoritativeObligationReady(
        outboxId: entry.id,
        eventId: entry.entityId,
        command: command,
        pullIfNeeded: false,
      );
    }
  }

  Future<bool> _remapSettlementIfAuthoritativeObligationReady({
    required String outboxId,
    required String eventId,
    required Map<String, Object?> command,
    bool pullIfNeeded = true,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return false;
    final type = '${command['economicType'] ?? ''}';
    if (!_isObligationLinkedSettlement(type)) return true;
    final payload = Map<String, Object?>.from(
      (command['payload'] as Map?) ?? const {},
    );
    final ws = (command['workspaceId'] as String?)?.trim() ?? '';
    final at = (command['effectiveAt'] as String?)?.trim() ?? '';
    final localEventId =
        (command['localEventId'] as String?)?.trim() ?? eventId.trim();
    if (ws.isEmpty || at.isEmpty || localEventId.isEmpty) return false;

    Map<String, Object?>? envelope;
    final rows = await (_local.database.select(
      _local.database.zarSyncOutboxEntries,
    )..where((r) => r.id.equals(outboxId))).get();
    if (rows.isNotEmpty) {
      envelope = Map<String, Object?>.from(
        jsonDecode(rows.single.payloadJson) as Map,
      );
    }
    var localObl = _settlementLocalObligationId(
      accounting: accounting,
      eventId: localEventId,
      payload: payload,
      envelope: envelope ?? const {},
    );
    var linked = '';
    var asset = '';
    var direction = '';
    final keys = localObl.isEmpty
        ? null
        : accounting.obligationCorrelationKeys(localObl);
    final durable = envelope == null ? null : _readRemapCorrelation(envelope);
    if (keys != null) {
      linked = keys.linkedTradeId;
      asset = keys.assetIdentityKey;
      direction = keys.direction;
    } else if (durable != null) {
      linked = durable.linkedTradeId;
      asset = durable.assetIdentityKey;
      direction = durable.direction;
      localObl = durable.localObligationId;
    }
    if (linked.isEmpty && localObl.isNotEmpty) {
      if (envelope != null) {
        await _persistOpeningObligationLineage(
          accounting: accounting,
          outboxId: outboxId,
          envelope: envelope,
          localObligationId: localObl,
        );
      }
      if (pullIfNeeded) {
        try {
          await _pullAuthoritativeAccountingForRemap();
        } catch (error, stack) {
          debugPrint(
            'opening obligation remap snapshot failed: $error\n$stack',
          );
          return false;
        }
        final refreshed = await (_local.database.select(
          _local.database.zarSyncOutboxEntries,
        )..where((r) => r.id.equals(outboxId))).get();
        if (refreshed.isNotEmpty) {
          final envRefresh = Map<String, Object?>.from(
            jsonDecode(refreshed.single.payloadJson) as Map,
          );
          final cmdRefresh = Map<String, Object?>.from(
            envRefresh['command'] as Map,
          );
          payload
            ..clear()
            ..addAll(
              Map<String, Object?>.from(
                (cmdRefresh['payload'] as Map?) ?? const {},
              ),
            );
          envelope = envRefresh;
          localObl = _settlementLocalObligationId(
            accounting: accounting,
            eventId: localEventId,
            payload: payload,
            envelope: envRefresh,
          );
        }
      }
      if (envelope != null) {
        await _persistOpeningObligationLineage(
          accounting: accounting,
          outboxId: outboxId,
          envelope: envelope,
          localObligationId: localObl,
        );
      }
      final opening = _openingObligationMatch(
        accounting: accounting,
        workspaceId: ws,
        localObligationId: localObl,
        personId: '${payload['personId'] ?? ''}'.trim(),
        economicKind: _obligationLinkedKind(type),
        envelope: envelope,
      );
      if (opening != null) {
        final currentObl = (payload['obligationId'] as String?)?.trim() ?? '';
        if (currentObl == opening) return true;
        final remappedPayload = _settlementRemapPayload(
          type: type,
          payload: payload,
          targetObligationId: opening,
        );
        final fp = ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.values.byName(type),
          effectiveAt: DateTime.parse(at).toUtc(),
          payload: remappedPayload,
        );
        accounting.remapPendingDeliveryAtomically(
          outboxId: outboxId,
          eventId: localEventId,
          localObligationId: localObl,
          serverObligationId: opening,
          newFingerprint: fp,
        );
        return true;
      }
      if (pullIfNeeded) {
        try {
          await _pullAuthoritativeAccountingForRemap();
        } catch (error, stack) {
          debugPrint(
            'opening obligation remap snapshot failed: $error\n$stack',
          );
          return false;
        }
        final retryEnvelopeRows = await (_local.database.select(
          _local.database.zarSyncOutboxEntries,
        )..where((r) => r.id.equals(outboxId))).get();
        final retryEnvelope = retryEnvelopeRows.isEmpty
            ? envelope
            : Map<String, Object?>.from(
                jsonDecode(retryEnvelopeRows.single.payloadJson) as Map,
              );
        final retry = _openingObligationMatch(
          accounting: accounting,
          workspaceId: ws,
          localObligationId: localObl,
          personId: '${payload['personId'] ?? ''}'.trim(),
          economicKind: _obligationLinkedKind(type),
          envelope: retryEnvelope,
        );
        if (retry != null) {
          final remappedPayload = _settlementRemapPayload(
            type: type,
            payload: payload,
            targetObligationId: retry,
          );
          final fp = ZarCanonicalAccountingCommand.fingerprint(
            workspaceId: ws,
            economicType: ZarSettlementEconomicType.values.byName(type),
            effectiveAt: DateTime.parse(at).toUtc(),
            payload: remappedPayload,
          );
          accounting.remapPendingDeliveryAtomically(
            outboxId: outboxId,
            eventId: localEventId,
            localObligationId: localObl,
            serverObligationId: retry,
            newFingerprint: fp,
          );
          return true;
        }
      }
    }

    if (localObl.isNotEmpty &&
        linked.isNotEmpty &&
        asset.isNotEmpty &&
        direction.isNotEmpty &&
        envelope != null) {
      await _persistRemapCorrelation(
        outboxId: outboxId,
        envelope: envelope,
        localObligationId: localObl,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
      );
    }

    Future<String?> resolveServer() async {
      if (linked.isEmpty || asset.isEmpty || direction.isEmpty) {
        return null;
      }
      return accounting.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
        excludeObligationId: localObl,
        economicKind: _obligationLinkedKind(type),
      );
    }

    var serverObl = await resolveServer();
    if ((serverObl == null || serverObl == localObl) && pullIfNeeded) {
      try {
        await _capturePendingSettlementCorrelations();
        await _pullAuthoritativeAccountingForRemap();
      } catch (error, stack) {
        debugPrint('settlement remap snapshot failed: $error\n$stack');
        return false;
      }
      serverObl = await resolveServer();
    }
    final localPresentAfter =
        localObl.isNotEmpty &&
        accounting.rawDatabase.select(
          'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
          [localObl],
        ).isNotEmpty;
    String? target = serverObl;
    if (target == null || target.trim().isEmpty || target == localObl) {
      // Same-id is not confirmation: correlation and payload must still match.
      if (localPresentAfter) {
        final keys = accounting.obligationCorrelationKeys(localObl);
        if (keys == null ||
            keys.linkedTradeId != linked ||
            keys.assetIdentityKey != asset ||
            keys.direction != direction) {
          return false;
        }
        target = localObl;
      } else {
        return false;
      }
    } else {
      final keys = accounting.obligationCorrelationKeys(target);
      if (keys != null &&
          (keys.linkedTradeId != linked ||
              keys.assetIdentityKey != asset ||
              keys.direction != direction)) {
        return false;
      }
    }
    final currentObl = (payload['obligationId'] as String?)?.trim() ?? '';
    if (currentObl == target && localObl == target) {
      await _clearRemapCorrelation(outboxId);
      return true;
    }
    final remappedPayload = _settlementRemapPayload(
      type: type,
      payload: payload,
      targetObligationId: target,
    );
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.values.byName(type),
      effectiveAt: DateTime.parse(at).toUtc(),
      payload: remappedPayload,
    );
    accounting.remapPendingDeliveryAtomically(
      outboxId: outboxId,
      eventId: localEventId,
      localObligationId: localObl.isNotEmpty ? localObl : target,
      serverObligationId: target,
      newFingerprint: fp,
    );
    await _clearRemapCorrelation(outboxId);
    try {
      onAccountingSnapshotApplied?.call();
    } catch (error, stack) {
      debugPrint(
        'accounting rehydrate after settlement remap failed: $error\n$stack',
      );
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
    final ws = (command['workspaceId'] as String?)?.trim() ?? '';
    final at = (command['effectiveAt'] as String?)?.trim() ?? '';
    final localEventId =
        (command['localEventId'] as String?)?.trim() ?? eventId.trim();
    if (ws.isEmpty || at.isEmpty || localEventId.isEmpty) return false;

    String linked = '';
    String asset = '';
    String direction = '';
    String priorLocal = localObl;
    Map<String, Object?>? envelope;
    final rows = await (_local.database.select(
      _local.database.zarSyncOutboxEntries,
    )..where((r) => r.id.equals(outboxId))).get();
    if (rows.isNotEmpty) {
      envelope = Map<String, Object?>.from(
        jsonDecode(rows.single.payloadJson) as Map,
      );
    }
    final priorEvidence = envelope == null
        ? ''
        : _envelopeLocalObligationIdPrior(envelope);
    final durable = envelope == null ? null : _readRemapCorrelation(envelope);
    final keys = accounting.obligationCorrelationKeys(localObl);
    if (keys != null) {
      linked = keys.linkedTradeId;
      asset = keys.assetIdentityKey;
      direction = keys.direction;
      if (priorEvidence.isNotEmpty) {
        priorLocal = priorEvidence;
      }
    } else if (durable != null) {
      linked = durable.linkedTradeId;
      asset = durable.assetIdentityKey;
      direction = durable.direction;
      priorLocal = durable.localObligationId;
    } else if (priorEvidence.isNotEmpty) {
      // Local row gone; durable corr cleared after committed remap — still
      // need linkage from live obligation or fail closed.
      return false;
    } else {
      // Local dependency identity missing — leave unresolved; do not invent.
      return false;
    }

    if (envelope != null &&
        _deliveryRemapAlreadyAuthoritative(
          accounting: accounting,
          envelope: envelope,
          command: command,
          payload: payload,
          linkedTradeId: linked,
          assetIdentityKey: asset,
          direction: direction,
          eventId: localEventId,
        )) {
      return true;
    }

    String? serverObl = accounting.findObligationIdByCorrelation(
      workspaceId: ws,
      linkedTradeId: linked,
      assetIdentityKey: asset,
      direction: direction,
      excludeObligationId: priorLocal,
    );
    if (serverObl == null ||
        serverObl.trim().isEmpty ||
        serverObl == localObl ||
        serverObl == priorLocal) {
      // Authoritative id may arrive only after a snapshot pull.
      await _pullAuthoritativeAccounting();
      serverObl = accounting.findObligationIdByCorrelation(
        workspaceId: ws,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
        excludeObligationId: priorLocal,
      );
    }
    if (serverObl == null ||
        serverObl.trim().isEmpty ||
        serverObl == localObl ||
        serverObl == priorLocal) {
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
      localObligationId: priorLocal,
      serverObligationId: serverObl,
      newFingerprint: fp,
    );
    await _clearRemapCorrelation(outboxId);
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

  static const _remapCorrelationKey = 'remapCorrelation';
  static const _openingLineageKey = 'openingObligationLineage';

  /// Capture local obligation correlation for pending delivery outbox rows
  /// and persist it on the outbox envelope **before** snapshot supersedes
  /// locally minted obligation rows.
  Future<
    List<
      ({
        String outboxId,
        String localEventId,
        String localObligationId,
        String linkedTradeId,
        String assetIdentityKey,
        String direction,
        String workspaceId,
        String effectiveAt,
        Map<String, Object?> payload,
      })
    >
  >
  _capturePendingDeliveryObligationRemaps({
    required Map<String, Object?> agreementCommand,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return const [];
    final agr = _agreementTradeAssetDirection(agreementCommand);
    if (agr == null) return const [];
    final pending = await _outbox.pending();
    final out =
        <
          ({
            String outboxId,
            String localEventId,
            String localObligationId,
            String linkedTradeId,
            String assetIdentityKey,
            String direction,
            String workspaceId,
            String effectiveAt,
            Map<String, Object?> payload,
          })
        >[];
    for (final entry in pending) {
      if (entry.entityType != ZarAccountingOutbox.entityType) continue;
      if (_outboxRowIsC3Bound(entry)) continue;
      final envelope = Map<String, Object?>.from(
        jsonDecode(entry.payloadJson) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      if (_isC4HeldAccountingCommand(
        command: command,
        eventId: entry.entityId,
      )) {
        continue;
      }
      if (command['economicType'] != 'delivery') continue;
      final payload = Map<String, Object?>.from(command['payload'] as Map);
      final localObl = (payload['obligationId'] as String?)?.trim() ?? '';
      if (localObl.isEmpty) continue;

      // Prefer live obligation row; fall back to durable envelope correlation
      // after an authoritative snapshot removed the locally minted id.
      var linked = '';
      var asset = '';
      var direction = '';
      final durable = _readRemapCorrelation(envelope);
      final priorEvidence = _envelopeLocalObligationIdPrior(envelope);
      final keys = accounting.obligationCorrelationKeys(localObl);
      if (keys != null) {
        linked = keys.linkedTradeId;
        asset = keys.assetIdentityKey;
        direction = keys.direction;
      } else if (durable != null) {
        linked = durable.linkedTradeId;
        asset = durable.assetIdentityKey;
        direction = durable.direction;
      } else {
        debugPrint(
          'delivery remap deferred: missing local obligation correlation '
          'for $localObl (outbox=${entry.id})',
        );
        continue;
      }
      if (linked != agr.tradeId ||
          asset != agr.assetIdentityKey ||
          direction != agr.direction) {
        continue;
      }
      final ws = (command['workspaceId'] as String?)?.trim() ?? '';
      final at = (command['effectiveAt'] as String?)?.trim() ?? '';
      final localEventId =
          (command['localEventId'] as String?)?.trim() ?? entry.entityId;
      if (ws.isEmpty || at.isEmpty || localEventId.isEmpty) continue;

      // Already remapped (committed) — do not treat authoritative id as local.
      if (_deliveryRemapAlreadyAuthoritative(
        accounting: accounting,
        envelope: envelope,
        command: command,
        payload: payload,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
        eventId: localEventId,
      )) {
        continue;
      }

      // Persist correlation before snapshot so restart/hydration can rematch.
      // Never overwrite a recorded prior with the post-remap authoritative id.
      final priorLocal =
          (durable?.localObligationId ??
                  (priorEvidence.isNotEmpty ? priorEvidence : localObl))
              .trim();
      await _persistRemapCorrelation(
        outboxId: entry.id,
        envelope: envelope,
        localObligationId: priorLocal.isNotEmpty ? priorLocal : localObl,
        linkedTradeId: linked,
        assetIdentityKey: asset,
        direction: direction,
      );

      out.add((
        outboxId: entry.id,
        localEventId: localEventId,
        localObligationId: priorLocal.isNotEmpty ? priorLocal : localObl,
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
    List<
      ({
        String outboxId,
        String localEventId,
        String localObligationId,
        String linkedTradeId,
        String assetIdentityKey,
        String direction,
        String workspaceId,
        String effectiveAt,
        Map<String, Object?> payload,
      })
    >
    pendingRemaps,
  ) async {
    final accounting = _accounting;
    if (accounting == null || pendingRemaps.isEmpty) return;
    for (final item in pendingRemaps) {
      // Live envelope may already carry a committed remap from a prior drain.
      final liveRows = accounting.rawDatabase.select(
        'SELECT payload_json FROM zar_sync_outbox_entries WHERE id = ?',
        [item.outboxId],
      );
      if (liveRows.isNotEmpty) {
        final liveEnv = Map<String, Object?>.from(
          jsonDecode(liveRows.first['payload_json'] as String) as Map,
        );
        final liveCmd = Map<String, Object?>.from(liveEnv['command'] as Map);
        final livePayload = Map<String, Object?>.from(
          (liveCmd['payload'] as Map?) ?? const {},
        );
        if (_deliveryRemapAlreadyAuthoritative(
          accounting: accounting,
          envelope: liveEnv,
          command: liveCmd,
          payload: livePayload,
          linkedTradeId: item.linkedTradeId,
          assetIdentityKey: item.assetIdentityKey,
          direction: item.direction,
          eventId: item.localEventId,
        )) {
          await _clearRemapCorrelation(item.outboxId);
          continue;
        }
      }
      final serverObl = accounting.findObligationIdByCorrelation(
        workspaceId: item.workspaceId,
        linkedTradeId: item.linkedTradeId,
        assetIdentityKey: item.assetIdentityKey,
        direction: item.direction,
        excludeObligationId: item.localObligationId,
      );
      if (serverObl == null || serverObl.trim().isEmpty) {
        final localStill = accounting.rawDatabase.select(
          'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
          [item.localObligationId],
        ).isNotEmpty;
        if (localStill) {
          // Same-id lab snapshot keeps the locally minted obligation authoritative.
          await _clearRemapCorrelation(item.outboxId);
          continue;
        }
        debugPrint(
          'delivery remap deferred: no server obligation for '
          '${item.linkedTradeId}/${item.assetIdentityKey}/${item.direction} '
          'ws=${item.workspaceId} localObl=${item.localObligationId}',
        );
        continue;
      }
      if (serverObl == item.localObligationId) continue;
      final currentObl =
          (item.payload['obligationId'] as String?)?.trim() ?? '';
      if (currentObl == serverObl) {
        // Payload already authoritative; ensure prior evidence retained.
        await _clearRemapCorrelation(item.outboxId);
        continue;
      }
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
      await _clearRemapCorrelation(item.outboxId);
    }
    try {
      onAccountingSnapshotApplied?.call();
    } catch (error, stack) {
      debugPrint(
        'accounting rehydrate after delivery remap failed: $error\n$stack',
      );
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
    if (debugFailAfterAuthoritativeSnapshotRemaining > 0) {
      debugFailAfterAuthoritativeSnapshotRemaining -= 1;
      throw StateError(
        'debug forced failure after authoritative snapshot before remap',
      );
    }
  }

  ({String tradeId, String assetIdentityKey, String direction})?
  _agreementTradeAssetDirection(Map<String, Object?> agreementCommand) {
    final agrPayload = Map<String, Object?>.from(
      (agreementCommand['payload'] as Map?) ?? const {},
    );
    final trade =
        (agrPayload['tradeId'] as String?)?.trim() ??
        (agrPayload['dealId'] as String?)?.trim() ??
        '';
    final asset = (agrPayload['assetIdentityKey'] as String?)?.trim() ?? '';
    final side = (agrPayload['side'] as String?)?.trim() ?? '';
    final direction = side == 'sell' ? 'deliver' : 'receive';
    if (trade.isEmpty || asset.isEmpty) return null;
    return (tradeId: trade, assetIdentityKey: asset, direction: direction);
  }

  ({
    String localObligationId,
    String linkedTradeId,
    String assetIdentityKey,
    String direction,
  })?
  _readRemapCorrelation(Map<String, Object?> envelope) {
    final raw = envelope[_remapCorrelationKey];
    if (raw is! Map) return null;
    final local = '${raw['localObligationId'] ?? ''}'.trim();
    final linked = '${raw['linkedTradeId'] ?? ''}'.trim();
    final asset = '${raw['assetIdentityKey'] ?? ''}'.trim();
    final direction = '${raw['direction'] ?? ''}'.trim();
    if (local.isEmpty || linked.isEmpty || asset.isEmpty || direction.isEmpty) {
      return null;
    }
    return (
      localObligationId: local,
      linkedTradeId: linked,
      assetIdentityKey: asset,
      direction: direction,
    );
  }

  Future<void> _persistRemapCorrelation({
    required String outboxId,
    required Map<String, Object?> envelope,
    required String localObligationId,
    required String linkedTradeId,
    required String assetIdentityKey,
    required String direction,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return;
    final next = Map<String, Object?>.from(envelope);
    next[_remapCorrelationKey] = {
      'localObligationId': localObligationId,
      'linkedTradeId': linkedTradeId,
      'assetIdentityKey': assetIdentityKey,
      'direction': direction,
    };
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    accounting.rawDatabase.execute(
      '''UPDATE zar_sync_outbox_entries
         SET payload_json = ?, updated_at_micros = ?
         WHERE id = ?''',
      [jsonEncode(next), now, outboxId],
    );
  }

  ({
    String localObligationId,
    String openingEventId,
    String openingIdempotencyKey,
  })?
  _readOpeningObligationLineage(Map<String, Object?> envelope) {
    final raw = envelope[_openingLineageKey];
    if (raw is! Map) return null;
    final local = '${raw['localObligationId'] ?? ''}'.trim();
    final eventId = '${raw['openingEventId'] ?? ''}'.trim();
    final idem = '${raw['openingIdempotencyKey'] ?? ''}'.trim();
    if (local.isEmpty || eventId.isEmpty || idem.isEmpty) return null;
    return (
      localObligationId: local,
      openingEventId: eventId,
      openingIdempotencyKey: idem,
    );
  }

  Future<void> _persistOpeningObligationLineage({
    required ZarAccountingSqlite accounting,
    required String outboxId,
    required Map<String, Object?> envelope,
    required String localObligationId,
  }) async {
    final local = localObligationId.trim();
    if (local.isEmpty) return;
    final openingEventId = accounting.obligationOpeningEventId(local);
    final openingIdem = accounting.obligationOpeningIdempotencyKey(local);
    if (openingEventId == null ||
        openingEventId.isEmpty ||
        openingIdem == null ||
        openingIdem.isEmpty) {
      return;
    }
    final next = Map<String, Object?>.from(envelope);
    next[_openingLineageKey] = {
      'localObligationId': local,
      'openingEventId': openingEventId,
      'openingIdempotencyKey': openingIdem,
    };
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    accounting.rawDatabase.execute(
      '''UPDATE zar_sync_outbox_entries
         SET payload_json = ?, updated_at_micros = ?
         WHERE id = ?''',
      [jsonEncode(next), now, outboxId],
    );
    envelope
      ..clear()
      ..addAll(next);
  }

  Future<void> _clearRemapCorrelation(String outboxId) async {
    final accounting = _accounting;
    if (accounting == null) return;
    final rows = accounting.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries WHERE id = ?',
      [outboxId],
    );
    if (rows.isEmpty) return;
    final envelope = Map<String, Object?>.from(
      jsonDecode(rows.first['payload_json'] as String) as Map,
    );
    if (!envelope.containsKey(_remapCorrelationKey)) return;
    envelope.remove(_remapCorrelationKey);
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    accounting.rawDatabase.execute(
      '''UPDATE zar_sync_outbox_entries
         SET payload_json = ?, updated_at_micros = ?
         WHERE id = ?''',
      [jsonEncode(envelope), now, outboxId],
    );
  }

  String _envelopeLocalObligationIdPrior(Map<String, Object?> envelope) {
    return '${envelope['localObligationIdPrior'] ?? ''}'.trim();
  }

  /// Workspace + fingerprint validation for an already-acked agreement retained
  /// solely for dependent remap finalization (no second HTTP POST).
  bool _validateAlreadyAcknowledgedAgreement({
    required ZarSyncOutboxEntryRow outboxRow,
    required Map<String, Object?> command,
  }) {
    final accounting = _accounting;
    if (accounting == null) return false;
    final commandKey = '${command['idempotencyKey'] ?? ''}'.trim();
    final commandWs = '${command['workspaceId'] ?? ''}'.trim();
    if (commandKey.isEmpty || commandKey != outboxRow.id) return false;
    if (commandWs.isNotEmpty && commandWs != _remote.workspaceId) return false;
    if (!accounting.isIdempotencyAcknowledged(commandKey)) return false;
    final at = '${command['effectiveAt'] ?? ''}'.trim();
    final payloadRaw = command['payload'];
    if (at.isEmpty || payloadRaw is! Map) return false;
    final payload = Map<String, Object?>.from(payloadRaw);
    final expected = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: commandWs.isNotEmpty ? commandWs : _remote.workspaceId,
      economicType: ZarSettlementEconomicType.tradeAgreement,
      effectiveAt: DateTime.parse(at).toUtc(),
      payload: payload,
    );
    var eventId = accounting.eventIdForIdempotencyKey(commandKey)?.trim() ?? '';
    if (eventId.isEmpty) {
      eventId = outboxRow.entityId.trim();
    }
    if (eventId.isEmpty) return false;
    final localFp = accounting.eventPayloadFingerprint(eventId);
    if (localFp == null || localFp.isEmpty || localFp != expected) {
      return false;
    }
    if (!accounting.hasPostedEffectsForEvent(eventId)) return false;
    return true;
  }

  /// True when delivery already carries the authoritative obligation id with
  /// durable prior evidence, matching fingerprint and fulfilment consistency.
  bool _deliveryRemapAlreadyAuthoritative({
    required ZarAccountingSqlite accounting,
    required Map<String, Object?> envelope,
    required Map<String, Object?> command,
    required Map<String, Object?> payload,
    required String linkedTradeId,
    required String assetIdentityKey,
    required String direction,
    required String eventId,
  }) {
    final obl = (payload['obligationId'] as String?)?.trim() ?? '';
    final prior = _envelopeLocalObligationIdPrior(envelope);
    if (obl.isEmpty || prior.isEmpty || obl == prior) return false;
    final ws = (command['workspaceId'] as String?)?.trim() ?? '';
    final at = (command['effectiveAt'] as String?)?.trim() ?? '';
    if (ws.isEmpty || at.isEmpty || eventId.trim().isEmpty) return false;
    if (ws != _remote.workspaceId) return false;
    final server = accounting.findObligationIdByCorrelation(
      workspaceId: ws,
      linkedTradeId: linkedTradeId,
      assetIdentityKey: assetIdentityKey,
      direction: direction,
      excludeObligationId: prior,
    );
    if (server == null || server.trim().isEmpty || server != obl) return false;
    final remappedPayload = Map<String, Object?>.from(payload)
      ..['obligationId'] = obl
      ..remove('localObligationIdPrior');
    final expected = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: DateTime.parse(at).toUtc(),
      payload: remappedPayload,
    );
    final localFp = accounting.eventPayloadFingerprint(eventId);
    if (localFp == null || localFp.isEmpty || localFp != expected) {
      return false;
    }
    final ful = accounting.rawDatabase.select(
      '''SELECT obligation_id FROM zar_acct_obligation_fulfilments
         WHERE event_id = ?''',
      [eventId],
    );
    if (ful.isNotEmpty) {
      final fObl = (ful.first['obligation_id'] as String?)?.trim() ?? '';
      if (fObl.isNotEmpty && fObl != obl) return false;
    }
    return true;
  }

  /// True when a dependent delivery for this agreement still needs remap
  /// (stale local obligation id and/or durable correlation still present).
  Future<bool> _agreementHasUnresolvedDeliveryRemap({
    required Map<String, Object?> agreementCommand,
  }) async {
    final agr = _agreementTradeAssetDirection(agreementCommand);
    if (agr == null) return false;
    final accounting = _accounting;
    final pending = await _outbox.pending();
    for (final row in pending) {
      if (row.entityType != ZarAccountingOutbox.entityType) continue;
      if (_outboxRowIsC3Bound(row)) continue;
      try {
        final envelope = Map<String, Object?>.from(
          jsonDecode(row.payloadJson) as Map,
        );
        final command = Map<String, Object?>.from(envelope['command'] as Map);
        if ('${command['economicType'] ?? ''}' != 'delivery') continue;
        final payload = Map<String, Object?>.from(
          (command['payload'] as Map?) ?? const {},
        );
        final obl = (payload['obligationId'] as String?)?.trim() ?? '';
        final durable = _readRemapCorrelation(envelope);
        String linked = durable?.linkedTradeId ?? '';
        String asset = durable?.assetIdentityKey ?? '';
        String direction = durable?.direction ?? '';
        if ((linked.isEmpty || asset.isEmpty || direction.isEmpty) &&
            obl.isNotEmpty &&
            accounting != null) {
          final keys = accounting.obligationCorrelationKeys(obl);
          if (keys != null) {
            linked = keys.linkedTradeId;
            asset = keys.assetIdentityKey;
            direction = keys.direction;
          }
        }
        if (linked != agr.tradeId ||
            asset != agr.assetIdentityKey ||
            direction != agr.direction) {
          continue;
        }
        final eventId =
            (command['localEventId'] as String?)?.trim() ?? row.entityId;
        if (accounting != null &&
            _deliveryRemapAlreadyAuthoritative(
              accounting: accounting,
              envelope: envelope,
              command: command,
              payload: payload,
              linkedTradeId: linked,
              assetIdentityKey: asset,
              direction: direction,
              eventId: eventId,
            )) {
          continue;
        }
        // Unresolved when durable corr remains, or obligation id still equals
        // the recorded local prior / is absent from authoritative store.
        final prior = _envelopeLocalObligationIdPrior(envelope);
        if (durable != null) {
          if (obl.isEmpty || obl == durable.localObligationId) return true;
          final server = accounting?.findObligationIdByCorrelation(
            workspaceId:
                (command['workspaceId'] as String?)?.trim() ??
                _remote.workspaceId,
            linkedTradeId: linked,
            assetIdentityKey: asset,
            direction: direction,
            excludeObligationId: durable.localObligationId,
          );
          if (server == null || server != obl) return true;
        } else if (prior.isNotEmpty) {
          if (obl.isEmpty || obl == prior) return true;
          final server = accounting?.findObligationIdByCorrelation(
            workspaceId:
                (command['workspaceId'] as String?)?.trim() ??
                _remote.workspaceId,
            linkedTradeId: linked,
            assetIdentityKey: asset,
            direction: direction,
            excludeObligationId: prior,
          );
          if (server == null || server != obl) return true;
        } else if (obl.isNotEmpty && accounting != null) {
          final keys = accounting.obligationCorrelationKeys(obl);
          if (keys != null) return true; // still local-minted / unresolved
        }
      } catch (_) {}
    }
    return false;
  }

  /// True when this delivery's matching tradeAgreement outbox is still pending.
  Future<bool> _deliveryStillWaitingAgreementRemap({
    required Map<String, Object?> deliveryCommand,
    required Map<String, Object?> deliveryEnvelope,
  }) async {
    final accounting = _accounting;
    final payload = Map<String, Object?>.from(
      (deliveryCommand['payload'] as Map?) ?? const {},
    );
    final obl = (payload['obligationId'] as String?)?.trim() ?? '';
    String linked = '';
    String asset = '';
    String direction = '';
    if (obl.isNotEmpty && accounting != null) {
      final keys = accounting.obligationCorrelationKeys(obl);
      if (keys != null) {
        linked = keys.linkedTradeId;
        asset = keys.assetIdentityKey;
        direction = keys.direction;
      }
    }
    if (linked.isEmpty || asset.isEmpty || direction.isEmpty) {
      final durable = _readRemapCorrelation(deliveryEnvelope);
      if (durable != null) {
        linked = durable.linkedTradeId;
        asset = durable.assetIdentityKey;
        direction = durable.direction;
      }
    }
    if (linked.isEmpty || asset.isEmpty || direction.isEmpty) {
      // Locally minted obligation ids must not POST before remap correlation
      // is durable. Missing keys after a snapshot remint is not independence.
      return obl.startsWith('tob-');
    }

    final pending = await _outbox.pending();
    for (final row in pending) {
      if (row.entityType != ZarAccountingOutbox.entityType) continue;
      try {
        final envelope = Map<String, Object?>.from(
          jsonDecode(row.payloadJson) as Map,
        );
        final peer = Map<String, Object?>.from(envelope['command'] as Map);
        if ('${peer['economicType'] ?? ''}' != 'tradeAgreement') continue;
        final agr = _agreementTradeAssetDirection(peer);
        if (agr == null) continue;
        if (agr.tradeId == linked &&
            agr.assetIdentityKey == asset &&
            agr.direction == direction) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  bool _isNativeFxKey(String key) =>
      key.startsWith('currency:') &&
      key != 'currency:TOMAN' &&
      key != 'currency:IRR';

  bool _isCoinKey(String key) => key.startsWith('coin:');

  bool _isSilverKey(String key) => key.startsWith('silver:');

  bool _isJewelryKey(String key) => key.startsWith('jewelry:piece:');

  /// True when posting this pending native-FX sale would change immutable COGS
  /// because the server allocates from its current cost layer.
  Future<bool> _fxSaleWouldRepriceOnServerPost({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return false;
    final asset = await _deliveryAssetIdentity(
      deliveryCommand: command,
      deliveryEnvelope: envelope,
    );
    if (!_isNativeFxKey(asset) && !_isCoinKey(asset) && !_isSilverKey(asset)) {
      return false;
    }

    var outboundQty = '';
    try {
      final moves = accounting.rawDatabase.select(
        '''SELECT quantity_delta FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
        [_remote.workspaceId, eventId, asset],
      );
      for (final row in moves) {
        final delta = '${row['quantity_delta'] ?? '0'}'.trim();
        if (delta.startsWith('-') && delta != '-0') {
          outboundQty = delta.substring(1);
        }
      }
    } catch (_) {
      return true;
    }
    if (outboundQty.isEmpty) return false;

    BigInt localCogs;
    try {
      final credits = accounting.rawDatabase.select(
        '''SELECT l.credit_toman
           FROM zar_acct_journal_lines l
           JOIN zar_acct_journals j ON j.journal_id = l.journal_id
           JOIN zar_acct_accounts a ON a.account_id = l.account_id
           WHERE l.workspace_id = ? AND j.event_id = ?
             AND a.system_role = ?''',
        [
          _remote.workspaceId,
          eventId,
          _isCoinKey(asset)
              ? ZarAccountSystemRole.inventoryCoin
              : _isSilverKey(asset)
              ? ZarAccountSystemRole.inventorySilver
              : ZarAccountSystemRole.inventoryFx,
        ],
      );
      localCogs = BigInt.zero;
      var sawCredit = false;
      for (final row in credits) {
        final credit = BigInt.parse('${row['credit_toman'] ?? '0'}');
        if (credit > BigInt.zero) sawCredit = true;
        localCogs += credit;
      }
      if (!sawCredit) return true;
    } catch (_) {
      return true;
    }

    final snap = await _remote.fetchAccountingSnapshot();
    final commandKey = '${command['idempotencyKey'] ?? ''}'.trim();
    if (commandKey.isNotEmpty && _snapshotHasIdempotencyKey(snap, commandKey)) {
      return false;
    }
    String remaining = '';
    BigInt carrying = BigInt.zero;
    var found = false;
    for (final raw in (snap['costBasis'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final key = '${row['assetIdentityKey'] ?? data['assetIdentityKey'] ?? ''}'
          .trim();
      if (key != asset) continue;
      remaining = '${data['remainingQuantity'] ?? data['quantity'] ?? ''}';
      carrying = BigInt.parse('${data['carryingCostToman'] ?? '0'}');
      found = true;
      break;
    }
    if (!found || remaining.trim().isEmpty) return true;
    try {
      final simulated = ZarMovingWeightedAverage.allocateCogs(
        layer: ZarCostBasisLayer(
          layerId: 'server-post-basis',
          workspaceId: _remote.workspaceId,
          assetIdentityKey: asset,
          originalQuantity: remaining,
          remainingQuantity: remaining,
          carryingCostToman: carrying,
          method: 'moving_weighted_average',
          policyVersion: 'server',
          acquisitionEventId: 'server',
          effectiveAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        ),
        soldQuantity: outboundQty,
      );
      return simulated != localCogs;
    } catch (_) {
      return true;
    }
  }

  bool _snapshotHasIdempotencyKey(Map<String, Object?> snap, String key) {
    for (final raw in (snap['events'] as List? ?? const [])) {
      if (raw is! Map) continue;
      if ('${raw['idempotencyKey'] ?? ''}'.trim() == key) return true;
    }
    return false;
  }

  Future<bool> _isPendingCostConsumingSale({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    if (await _isPendingNativeFxSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    )) {
      return true;
    }
    if (await _isPendingCoinSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    )) {
      return true;
    }
    if (await _isPendingSilverSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    )) {
      return true;
    }
    return _isPendingJewelrySale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    );
  }

  Future<bool> _isPendingJewelrySale({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    if ('${command['economicType'] ?? ''}' != 'delivery') return false;
    final accounting = _accounting;
    if (accounting == null) return false;
    final asset = await _deliveryAssetIdentity(
      deliveryCommand: command,
      deliveryEnvelope: envelope,
    );
    if (!_isJewelryKey(asset)) return false;
    try {
      final moves = accounting.rawDatabase.select(
        '''SELECT quantity_delta FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
        [_remote.workspaceId, eventId, asset],
      );
      for (final row in moves) {
        final delta = '${row['quantity_delta'] ?? '0'}'.trim();
        if (delta.startsWith('-') && delta != '-0') return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<bool> _isPendingSilverSale({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    if ('${command['economicType'] ?? ''}' != 'delivery') return false;
    final accounting = _accounting;
    if (accounting == null) return false;
    final asset = await _deliveryAssetIdentity(
      deliveryCommand: command,
      deliveryEnvelope: envelope,
    );
    if (!_isSilverKey(asset)) return false;
    try {
      final moves = accounting.rawDatabase.select(
        '''SELECT quantity_delta FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
        [_remote.workspaceId, eventId, asset],
      );
      for (final row in moves) {
        final delta = '${row['quantity_delta'] ?? '0'}'.trim();
        if (delta.startsWith('-') && delta != '-0') return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<bool> _isPendingCoinSale({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    if ('${command['economicType'] ?? ''}' != 'delivery') return false;
    final accounting = _accounting;
    if (accounting == null) return false;
    final asset = await _deliveryAssetIdentity(
      deliveryCommand: command,
      deliveryEnvelope: envelope,
    );
    if (!_isCoinKey(asset)) return false;
    try {
      final moves = accounting.rawDatabase.select(
        '''SELECT quantity_delta FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
        [_remote.workspaceId, eventId, asset],
      );
      for (final row in moves) {
        final delta = '${row['quantity_delta'] ?? '0'}'.trim();
        if (delta.startsWith('-') && delta != '-0') return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<bool> _isPendingNativeFxSale({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    if ('${command['economicType'] ?? ''}' != 'delivery') return false;
    final accounting = _accounting;
    if (accounting == null) return false;
    final asset = await _deliveryAssetIdentity(
      deliveryCommand: command,
      deliveryEnvelope: envelope,
    );
    if (!_isNativeFxKey(asset)) return false;
    try {
      final moves = accounting.rawDatabase.select(
        '''SELECT quantity_delta FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
        [_remote.workspaceId, eventId, asset],
      );
      for (final row in moves) {
        final delta = '${row['quantity_delta'] ?? '0'}'.trim();
        if (delta.startsWith('-') && delta != '-0') return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<Map<String, Object?>> _accountingPostBody({
    required String eventId,
    required Map<String, Object?> command,
    required Map<String, Object?> envelope,
  }) async {
    final body = Map<String, Object?>.from(command);
    final pendingFx = await _isPendingNativeFxSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    );
    final pendingCoin = await _isPendingCoinSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    );
    final pendingSilver = await _isPendingSilverSale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    );
    final pendingJewelry = await _isPendingJewelrySale(
      eventId: eventId,
      command: command,
      envelope: envelope,
    );
    if (!pendingFx && !pendingCoin && !pendingSilver && !pendingJewelry) {
      return body;
    }
    final accounting = _accounting;
    if (accounting == null) return body;
    try {
      final credits = accounting.rawDatabase.select(
        '''SELECT l.credit_toman
           FROM zar_acct_journal_lines l
           JOIN zar_acct_journals j ON j.journal_id = l.journal_id
           JOIN zar_acct_accounts a ON a.account_id = l.account_id
           WHERE l.workspace_id = ? AND j.event_id = ?
             AND a.system_role = ?''',
        [
          _remote.workspaceId,
          eventId,
          pendingCoin
              ? ZarAccountSystemRole.inventoryCoin
              : pendingSilver
              ? ZarAccountSystemRole.inventorySilver
              : pendingJewelry
              ? ZarAccountSystemRole.inventoryJewelry
              : ZarAccountSystemRole.inventoryFx,
        ],
      );
      var localCogs = BigInt.zero;
      var sawCredit = false;
      for (final row in credits) {
        final credit = BigInt.parse('${row['credit_toman'] ?? '0'}');
        if (credit > BigInt.zero) sawCredit = true;
        localCogs += credit;
      }
      if (sawCredit) {
        body['expectedCogsToman'] = localCogs.toString();
      }
    } catch (_) {}
    return body;
  }

  Future<String> _deliveryAssetIdentity({
    required Map<String, Object?> deliveryCommand,
    required Map<String, Object?> deliveryEnvelope,
  }) async {
    final accounting = _accounting;
    final payload = Map<String, Object?>.from(
      (deliveryCommand['payload'] as Map?) ?? const {},
    );
    final fromPayload = '${payload['assetIdentityKey'] ?? ''}'.trim();
    if (fromPayload.isNotEmpty) return fromPayload;
    final obl = (payload['obligationId'] as String?)?.trim() ?? '';
    if (obl.isNotEmpty && accounting != null) {
      final keys = accounting.obligationCorrelationKeys(obl);
      if (keys != null && keys.assetIdentityKey.trim().isNotEmpty) {
        return keys.assetIdentityKey.trim();
      }
    }
    final durable = _readRemapCorrelation(deliveryEnvelope);
    return (durable?.assetIdentityKey ?? '').trim();
  }

  Future<Set<String>> _agreementDependentAssets({
    required Map<String, Object?> agreementCommand,
  }) async {
    final assets = <String>{};
    final agr = _agreementTradeAssetDirection(agreementCommand);
    if (agr != null && agr.assetIdentityKey.trim().isNotEmpty) {
      assets.add(agr.assetIdentityKey.trim());
    }
    return assets;
  }

  Future<bool> _pendingDeliveryRemapsApplied(
    List<
      ({
        String outboxId,
        String localEventId,
        String localObligationId,
        String linkedTradeId,
        String assetIdentityKey,
        String direction,
        String workspaceId,
        String effectiveAt,
        Map<String, Object?> payload,
      })
    >
    pendingRemaps,
  ) async {
    if (pendingRemaps.isEmpty) return true;
    final accounting = _accounting;
    if (accounting == null) return false;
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
      if (_deliveryRemapAlreadyAuthoritative(
        accounting: accounting,
        envelope: envelope,
        command: command,
        payload: payload,
        linkedTradeId: item.linkedTradeId,
        assetIdentityKey: item.assetIdentityKey,
        direction: item.direction,
        eventId: item.localEventId,
      )) {
        continue;
      }
      if (obl.isEmpty) return false;
      if (obl == item.localObligationId) {
        final localStill = accounting.rawDatabase.select(
          'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
          [item.localObligationId],
        ).isNotEmpty;
        if (localStill) continue;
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
        remoteWrite: () => _remote.savePerson(person, auditAction: auditAction),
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
            {'id': _remote.allocationRecordId(row), 'data': row.toMap()},
        ]..sort((a, b) => (a['id']! as String).compareTo(b['id']! as String));
        await _enqueueAndLocal(
          collection: allocationCollection,
          id: settlementId,
          op: opAllocReplace,
          baseRevision: 0,
          data: {
            'expectedBefore': expectedBefore,
            'allocations': [for (final row in allocations) row.toMap()],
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
  }) => _local.loadOpenSettlements(from: from, through: through, limit: limit);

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

  String? _openingObligationMatch({
    required ZarAccountingSqlite accounting,
    required String workspaceId,
    required String localObligationId,
    required String personId,
    required String economicKind,
    Map<String, Object?>? envelope,
  }) {
    final localPresent = accounting.rawDatabase.select(
      'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
      [localObligationId],
    ).isNotEmpty;
    if (localPresent) {
      return localObligationId;
    }
    final durable = envelope == null
        ? null
        : _readOpeningObligationLineage(envelope);
    final openingIdem =
        accounting.obligationOpeningIdempotencyKey(localObligationId) ??
        durable?.openingIdempotencyKey ??
        '';
    if (openingIdem.trim().isEmpty) return null;
    return accounting.findObligationIdByOpeningLineage(
      workspaceId: workspaceId,
      openingIdempotencyKey: openingIdem,
      personId: personId,
      economicKind: economicKind,
    );
  }

  bool _isTx16AgreementLinked(String type) => type == 'fxArConversionReceipt';

  bool _isE2hOriginalEventLinked(String type) =>
      type == 'bankTransferConfirm' ||
      type == 'bankTransferReturn' ||
      type == 'posCancel' ||
      type == 'checkCancel' ||
      type == 'checkReturn' ||
      type == 'fxArConversionReceiptReversal';

  Future<bool> _remapTx16AgreementEventIdIfAuthoritativeReady({
    required String outboxId,
    required Map<String, Object?> command,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return false;
    final payload = Map<String, Object?>.from(
      (command['payload'] as Map?) ?? const {},
    );
    final original = '${payload['agreementEventId'] ?? ''}'.trim();
    if (original.isEmpty) return true;
    final localOrigin = accounting.rawDatabase.select(
      '''SELECT idempotency_key FROM zar_acct_events
         WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
      [_remote.workspaceId, original],
    );
    if (localOrigin.isEmpty) return true;
    final originIdem = '${localOrigin.first['idempotency_key'] ?? ''}'.trim();
    if (originIdem.isEmpty) return false;
    try {
      await _pullAuthoritativeAccountingForRemap();
    } catch (error, stack) {
      debugPrint('TX-16 agreement event remap snapshot failed: $error\n$stack');
      return false;
    }
    final refreshed = await (_local.database.select(
      _local.database.zarSyncOutboxEntries,
    )..where((r) => r.id.equals(outboxId))).get();
    if (refreshed.isEmpty) return false;
    Map<String, Object?> remappedPayload;
    try {
      final envelope = Map<String, Object?>.from(
        jsonDecode(refreshed.single.payloadJson) as Map,
      );
      final remappedCommand = Map<String, Object?>.from(
        envelope['command'] as Map,
      );
      remappedPayload = Map<String, Object?>.from(
        (remappedCommand['payload'] as Map?) ?? const {},
      );
    } catch (_) {
      return false;
    }
    final remapped = '${remappedPayload['agreementEventId'] ?? ''}'.trim();
    if (remapped.isEmpty) return false;
    final originRows = accounting.rawDatabase.select(
      '''SELECT event_id, sync_status FROM zar_acct_events
         WHERE workspace_id = ? AND idempotency_key = ?''',
      [_remote.workspaceId, originIdem],
    );
    if (originRows.length != 1) return false;
    final localNow = '${originRows.first['event_id'] ?? ''}'.trim();
    if (localNow.isEmpty) return false;
    if (remapped != original) return true;
    if (remapped != localNow) return true;
    return !localNow.startsWith('aev-') &&
        '${originRows.first['sync_status'] ?? ''}' == 'acknowledged';
  }

  /// POST originalEventId must be the unique authoritative origin identity.
  /// Local event ids are remapped only through the origin idempotency key.
  Future<bool> _remapE2hOriginalEventIdIfAuthoritativeReady({
    required String outboxId,
    required Map<String, Object?> command,
  }) async {
    final accounting = _accounting;
    if (accounting == null) return false;
    final payload = Map<String, Object?>.from(
      (command['payload'] as Map?) ?? const {},
    );
    final original = '${payload['originalEventId'] ?? ''}'.trim();
    if (original.isEmpty) return false;
    final localOrigin = accounting.rawDatabase.select(
      '''SELECT idempotency_key FROM zar_acct_events
         WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
      [_remote.workspaceId, original],
    );
    if (localOrigin.isEmpty) return true;
    final originIdem = '${localOrigin.first['idempotency_key'] ?? ''}'.trim();
    if (originIdem.isEmpty) return false;
    try {
      await _pullAuthoritativeAccountingForRemap();
    } catch (error, stack) {
      debugPrint('E2-H original event remap snapshot failed: $error\n$stack');
      return false;
    }
    final refreshed = await (_local.database.select(
      _local.database.zarSyncOutboxEntries,
    )..where((r) => r.id.equals(outboxId))).get();
    if (refreshed.isEmpty) return false;
    Map<String, Object?> remappedPayload;
    try {
      final envelope = Map<String, Object?>.from(
        jsonDecode(refreshed.single.payloadJson) as Map,
      );
      final remappedCommand = Map<String, Object?>.from(
        envelope['command'] as Map,
      );
      remappedPayload = Map<String, Object?>.from(
        (remappedCommand['payload'] as Map?) ?? const {},
      );
    } catch (_) {
      return false;
    }
    final remapped = '${remappedPayload['originalEventId'] ?? ''}'.trim();
    if (remapped.isEmpty) return false;
    final originRows = accounting.rawDatabase.select(
      '''SELECT event_id, sync_status FROM zar_acct_events
         WHERE workspace_id = ? AND idempotency_key = ?''',
      [_remote.workspaceId, originIdem],
    );
    if (originRows.length != 1) return false;
    final localNow = '${originRows.first['event_id'] ?? ''}'.trim();
    if (localNow.isEmpty) return false;
    if (remapped != original) return true;
    if (remapped != localNow) return true;
    // After authoritative pull, a remaining client-generated origin id is held.
    return !localNow.startsWith('aev-') &&
        '${originRows.first['sync_status'] ?? ''}' == 'acknowledged';
  }

  Future<bool> _e2hLifecycleOriginStillPending(
    Map<String, Object?> command,
  ) async {
    final type = '${command['economicType'] ?? ''}';
    final payload = Map<String, Object?>.from(
      (command['payload'] as Map?) ?? const {},
    );
    final origins = <String>{};
    var idKey = '';
    switch (type) {
      case 'checkPresent':
      case 'checkCollect':
      case 'checkPay':
      case 'checkCancel':
      case 'checkReturn':
        origins.addAll(const {'checkReceive', 'checkIssue'});
        idKey = 'checkId';
      case 'posSettlement':
      case 'posCancel':
        origins.add('posCapture');
        idKey = 'captureId';
      case 'bankTransferConfirm':
      case 'bankTransferReturn':
        origins.add('bankTransferInitiate');
        idKey = 'transferId';
      default:
        return false;
    }
    final id = '${payload[idKey] ?? ''}'.trim();
    if (id.isEmpty) return false;
    final pending = await _outbox.pending();
    for (final entry in pending) {
      if (entry.entityType != ZarAccountingOutbox.entityType) continue;
      try {
        final envelope = Map<String, Object?>.from(
          jsonDecode(entry.payloadJson) as Map,
        );
        final pendingCommand = Map<String, Object?>.from(
          envelope['command'] as Map,
        );
        final pendingType = '${pendingCommand['economicType'] ?? ''}';
        if (!origins.contains(pendingType)) continue;
        final pendingPayload = Map<String, Object?>.from(
          (pendingCommand['payload'] as Map?) ?? const {},
        );
        if ('${pendingPayload[idKey] ?? ''}'.trim() == id) return true;
      } catch (_) {}
    }
    return false;
  }
}

Map<String, Object?> _settlementRemapPayload({
  required String type,
  required Map<String, Object?> payload,
  required String targetObligationId,
}) {
  final remapped = Map<String, Object?>.from(payload)
    ..remove('localObligationIdPrior');
  final implicitCollection =
      type == 'collection' &&
      '${payload['obligationId'] ?? ''}'.trim().isEmpty;
  if (!implicitCollection) {
    remapped['obligationId'] = targetObligationId;
  }
  return remapped;
}

bool _isObligationLinkedSettlement(String type) =>
    type == 'payablePayment' ||
    type == 'collection' ||
    type == 'posCapture' ||
    type == 'checkReceive' ||
    type == 'checkIssue' ||
    type == 'fxArConversionAgreement' ||
    type == 'fxArConversionReceipt';

String _obligationLinkedKind(String type) =>
    type == 'payablePayment' || type == 'checkIssue'
    ? ZarObligationEconomicKind.recognizedPayable.name
    : ZarObligationEconomicKind.recognizedReceivable.name;

enum ZarCloudSyncStatus { online, offline, degraded }

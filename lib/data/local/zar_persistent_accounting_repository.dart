import 'dart:convert';

import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_amount_parser.dart';
import 'zar_accounting_outbox.dart';
import 'zar_accounting_sqlite.dart';
import 'zar_sqlite_manufactured_purchase_authority.dart';
import 'zar_sync_outbox.dart';

/// Posts through the in-process engine then commits effects in SQLite.
/// After reopen, [bootstrap] hydrates the in-memory store from SQLite (SoT).
class ZarPersistentAccountingRepository {
  ZarPersistentAccountingRepository({
    required this.db,
    required this.workspaceId,
    this.enqueueOutbox = true,
  });

  final ZarAccountingSqlite db;
  final String workspaceId;

  /// When true (default), each durable posting also enqueues an accounting
  /// outbox command inside the same SQLite transaction.
  final bool enqueueOutbox;

  ZarAccountingLedgerStore? _store;
  ZarPostAccountingEvent? _engine;
  ZarAccountingOutbox? _outbox;

  ZarMeltedLotC3Binder _c3Binder() => ZarMeltedLotC3Binder(
    loadLot: (lotId) =>
        db.loadMeltedLotInternal(workspaceId: workspaceId, lotId: lotId),
    loadAssays: (lotId) =>
        db.loadMeltedAssaysInternal(workspaceId: workspaceId, lotId: lotId),
    loadBindings: () => db.loadMeltedLotBindings(workspaceId),
  );

  String meltedLotRemainingGrams(String lotId) =>
      _c3Binder().remainingForLot(lotId, memoryStore);

  ZarAccountingOutbox? get outbox {
    final local = db.local;
    if (local == null) return null;
    return _outbox ??= ZarAccountingOutbox(local);
  }

  bool get isReady => _store != null;

  /// Loads durable state from SQLite when present; otherwise seeds defaults.
  /// Never overwrites existing accounts/policy/period rows on reopen.
  void bootstrap({
    required Iterable<String> cashboxIds,
    required String actorId,

    /// Lab/shell must pass true only after an authoritative permission check.
    /// Membership alone never implies financial posting.
    bool authorizeActorToPost = false,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    if (db.hasAccounts(workspaceId)) {
      db.hydrateInto(store);
      // Current session authorization only — never infer membership from
      // historical event actorId values.
      store.memberUserIds
        ..clear()
        ..add(actorId);
      store.financialPosterIds.clear();
    } else {
      store.bootstrap(cashboxIds: cashboxIds, actorId: actorId);
      // bootstrap() seeds membership for CoA creation; posting still gated.
      store.financialPosterIds.clear();
      db.bootstrapAccounts(store.accounts.values);
      db.upsertPolicy(store.policy, workspaceId: workspaceId);
      db.upsertPeriod(store.openPeriod!);
    }
    if (authorizeActorToPost) {
      store.grantFinancialPosting(actorId);
    }
    // Durable manufactured purchase binding (E2-B3) — SQLite authority.
    store.manufacturedPurchaseAuthority =
        ZarSqliteManufacturedPurchaseAuthority(db);
    _store = store;
    _engine = ZarPostAccountingEvent(store);
  }

  /// Bind trusted session permissions for manufactured catalog/pricing reads.
  void bindManufacturedAuthSession(ZarUserPermissionSnapshot permissions) {
    final store = _store;
    if (store == null) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    store.manufacturedAuthSession = permissions;
  }

  /// Isolated/lab helper: membership + explicit posting grant in one step.
  void bootstrapLab({
    required Iterable<String> cashboxIds,
    required String actorId,
  }) {
    bootstrap(
      cashboxIds: cashboxIds,
      actorId: actorId,
      authorizeActorToPost: true,
    );
    bindManufacturedAuthSession(
      ZarUserPermissionSnapshot.localOwner(
        userId: actorId,
        workspaceId: workspaceId,
      ),
    );
  }

  ZarPostingReceipt post(ZarPostAccountingCommand command) {
    return runAtomic((postOne) => postOne(command)).single;
  }

  /// Posts one or more economic commands in a single SQLite transaction.
  /// [body] may call [postOne] repeatedly (e.g. trade then delivery) using
  /// prior receipt ids; any failure rolls back durable + memory state.
  ///
  /// When [opsWriter] is provided it runs inside the same `BEGIN IMMEDIATE`
  /// after accounting receipts/outbox and before `COMMIT`. Use it to persist
  /// the operational presentation document so ops+accounting+outbox share one
  /// commit boundary. If [opsWriter] throws, accounting effects roll back too.
  ///
  /// [debugFailAt] lab-only: `before_ops` | `after_ops` | `before_commit`.
  List<ZarPostingReceipt> runAtomic(
    void Function(
      ZarPostingReceipt Function(ZarPostAccountingCommand command) postOne,
    )
    body, {
    void Function()? opsWriter,
    String? debugFailAt,
  }) {
    final engine = _engine;
    final store = _store;
    if (engine == null || store == null) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    final snapshot = store.exportSnapshot();
    db.rawDatabase.execute('BEGIN IMMEDIATE');
    try {
      final receipts = <ZarPostingReceipt>[];
      ZarPostingReceipt postOne(ZarPostAccountingCommand command) {
        final existing = store.idempotencyToEventId.containsKey(
          command.idempotencyKey,
        );
        if (!existing) {
          _c3Binder().validateBeforePost(command: command, store: store);
        }
        final receipt = engine.post(command);
        if (!receipt.replayed) {
          // Demote to provisional only when a real sync outbox exists.
          // Lab/memory DBs without local outbox keep engine acknowledged so
          // confirmed reports remain usable; operational scope still covers
          // explicit provisional marks in counterexample tests.
          final pendingSync = enqueueOutbox && db.local != null;
          db.commitReceipt(
            receipt: receipt,
            commandPayload: command.payload,
            engineVersion: ZarAccountingFeatureFlags.engineVersion,
            ensureAccounts: store.accounts.values,
            syncStatus: pendingSync
                ? ZarAccountingLedgerStore.syncProvisional
                : ZarAccountingLedgerStore.syncAcknowledged,
            alreadyInTransaction: true,
          );
          store.eventSyncStatus[receipt.event.eventId] = pendingSync
              ? ZarAccountingLedgerStore.syncProvisional
              : ZarAccountingLedgerStore.syncAcknowledged;
          if (pendingSync) {
            _enqueueOutboxRaw(eventId: receipt.event.eventId, command: command);
          }
          if (debugFailAt == 'after_accounting_before_lot') {
            throw const FormatException(
              'injected failure between accounting and lot writes',
            );
          }
          final binding = _c3Binder().bindAfterPost(
            command: command,
            receipt: receipt,
            store: store,
          );
          if (binding != null) {
            db.insertMeltedLotBinding(binding, alreadyInTransaction: true);
          }
        }
        receipts.add(receipt);
        return receipt;
      }

      body(postOne);
      if (receipts.isEmpty) {
        throw const FormatException('حداقل یک فرمان مالی لازم است.');
      }
      if (debugFailAt == 'before_ops') {
        throw const FormatException('injected failure before ops');
      }
      // Complete identical replay must not re-execute operational writers.
      final anyFresh = receipts.any((r) => !r.replayed);
      if (anyFresh) {
        opsWriter?.call();
      }
      if (debugFailAt == 'after_ops') {
        throw const FormatException('injected failure after ops');
      }
      if (debugFailAt == 'before_commit') {
        throw const FormatException('injected failure before commit');
      }
      if (receipts.any((r) => !r.replayed)) {
        _c3Binder().assertPostCommitInvariants(store: store);
      }
      db.rawDatabase.execute('COMMIT');
      return receipts;
    } catch (e) {
      try {
        db.rawDatabase.execute('ROLLBACK');
      } on Object {
        // Connection may already be rolled back.
      }
      store.restoreSnapshot(snapshot);
      rethrow;
    }
  }

  /// Inserts a minimal gold/currency deal row inside an open raw transaction.
  void insertOpsDealRaw({
    required String id,
    required String businessId,
    required String type,
    required String personId,
    required String assetType,
    required int dealAtMicros,
    required String status,
    required String createdBy,
    required int createdAtMicros,
    required int updatedAtMicros,
    String? goldDecimal,
    String? goldUnit,
    String? goldPurity,
    String? currencyCode,
    int? currencyMinorUnits,
    int? currencyMinorUnitScale,
    String? pricingKind,
    String? goldFinenessDecimal,
    String? goldPriceReferenceFineness,
    String? goldInputDecimal,
    String? goldInputUnit,
    String? goldPriceUnit,
    String? tomanRateDecimal,
    int? totalToman,
    String? note,
    String? cashboxId,
  }) {
    if (assetType == 'currency') {
      if (currencyCode == null ||
          currencyCode.trim().isEmpty ||
          currencyMinorUnits == null ||
          currencyMinorUnitScale == null) {
        throw const FormatException(
          'معامله ارزی بدون currency_minor_units قابل ذخیره نیست.',
        );
      }
    }
    db.rawDatabase.execute(
      '''
INSERT INTO zar_deals (
  id, business_id, type, person_id, asset_type,
  gold_decimal, gold_unit, gold_purity,
  currency_code, currency_minor_units, currency_minor_unit_scale,
  pricing_kind, gold_fineness, gold_fineness_decimal,
  gold_price_reference_fineness, gold_input_decimal, gold_input_unit,
  gold_price_unit, toman_rate_decimal, total_toman,
  deal_at_micros, status, note, created_by,
  created_at_micros, updated_at_micros, cashbox_id
) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET
  updated_at_micros=excluded.updated_at_micros,
  status=excluded.status,
  note=excluded.note,
  total_toman=excluded.total_toman,
  currency_code=excluded.currency_code,
  currency_minor_units=excluded.currency_minor_units,
  currency_minor_unit_scale=excluded.currency_minor_unit_scale
''',
      [
        id,
        businessId,
        type,
        personId,
        assetType,
        goldDecimal,
        goldUnit,
        goldPurity,
        currencyCode,
        currencyMinorUnits,
        currencyMinorUnitScale,
        pricingKind,
        null,
        goldFinenessDecimal,
        goldPriceReferenceFineness,
        goldInputDecimal,
        goldInputUnit,
        goldPriceUnit,
        tomanRateDecimal,
        totalToman,
        dealAtMicros,
        status,
        note,
        createdBy,
        createdAtMicros,
        updatedAtMicros,
        cashboxId,
      ],
    );
  }

  /// Backfills ops currency deal rows missing minor units from accounting events.
  /// Safe to call on every bootstrap; only updates incomplete rows.
  int repairOpsCurrencyMinorUnits() {
    final rows = db.rawDatabase.select('''
SELECT id, currency_code
FROM zar_deals
WHERE asset_type = 'currency'
  AND currency_code IS NOT NULL
  AND (currency_minor_units IS NULL OR currency_minor_unit_scale IS NULL)
''');
    var fixed = 0;
    for (final row in rows) {
      final id = row['id'] as String;
      final code = (row['currency_code'] as String).toUpperCase();
      final events = db.rawDatabase.select(
        '''
SELECT payload_json FROM zar_acct_events
WHERE economic_type = 'tradeAgreement'
  AND (payload_json LIKE ? OR payload_json LIKE ?)
ORDER BY created_at DESC
LIMIT 1
''',
        ['%"dealId":"$id"%', '%"tradeId":"$id"%'],
      );
      if (events.isEmpty) continue;
      final payload = jsonDecode(events.first['payload_json'] as String) as Map;
      final qtyRaw = payload['quantity']?.toString();
      if (qtyRaw == null || qtyRaw.trim().isEmpty) continue;
      try {
        final parsed = ZarAmountParser.currency(qtyRaw, code: code);
        db.rawDatabase.execute(
          '''
UPDATE zar_deals
SET currency_minor_units = ?,
    currency_minor_unit_scale = ?
WHERE id = ?
''',
          [parsed.minorUnits, parsed.minorUnitScale, id],
        );
        fixed++;
      } catch (_) {
        // Leave incomplete; soft-load path still boots workspace.
      }
    }
    return fixed;
  }

  /// Inserts a settlement presentation row inside an open raw transaction.
  void insertOpsSettlementRaw({
    required String id,
    required String businessId,
    required String personId,
    required String direction,
    required String assetType,
    required int scheduledAtMicros,
    required bool hasTime,
    required String status,
    required String createdBy,
    required int createdAtMicros,
    required int updatedAtMicros,
    String? dealId,
    String? goldDecimal,
    String? goldUnit,
    String? goldPurity,
    String? currencyCode,
    int? currencyMinorUnits,
    int? currencyMinorUnitScale,
    String? note,
    String? cashboxId,
  }) {
    db.rawDatabase.execute(
      '''
INSERT INTO zar_settlements (
  id, business_id, deal_id, person_id, direction, asset_type,
  gold_decimal, gold_unit, gold_purity,
  currency_code, currency_minor_units, currency_minor_unit_scale,
  scheduled_at_micros, has_time, status,
  snoozed_until_micros, completed_at_micros, completed_by,
  note, created_by, created_at_micros, updated_at_micros, cashbox_id
) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
ON CONFLICT(id) DO UPDATE SET
  updated_at_micros=excluded.updated_at_micros,
  status=excluded.status,
  note=excluded.note
''',
      [
        id,
        businessId,
        dealId,
        personId,
        direction,
        assetType,
        goldDecimal,
        goldUnit,
        goldPurity,
        currencyCode,
        currencyMinorUnits,
        currencyMinorUnitScale,
        scheduledAtMicros,
        hasTime ? 1 : 0,
        status,
        null,
        null,
        null,
        note,
        createdBy,
        createdAtMicros,
        updatedAtMicros,
        cashboxId,
      ],
    );
  }

  /// Convenience: post a fixed command list atomically.
  List<ZarPostingReceipt> postAll(List<ZarPostAccountingCommand> commands) {
    if (commands.isEmpty) {
      throw const FormatException('حداقل یک فرمان مالی لازم است.');
    }
    return runAtomic((postOne) {
      for (final c in commands) {
        postOne(c);
      }
    });
  }

  /// Raw insert into zar_sync_outbox_entries inside the open accounting txn.
  /// Uses the stable command idempotencyKey as the outbox row id so retries
  /// of the same economic operation do not create a second queue entry.
  void _enqueueOutboxRaw({
    required String eventId,
    required ZarPostAccountingCommand command,
  }) {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final envelope = <String, Object?>{
      'schemaVersion': 'acct-cmd-v1',
      'workspaceId': command.workspaceId,
      'economicType': command.economicType.name,
      'effectiveAt': command.effectiveAt.toUtc().toIso8601String(),
      'payload': command.payload,
      'idempotencyKey': command.idempotencyKey,
      'actorId': command.actorId,
      'localEventId': eventId,
    };
    final payload = <String, Object?>{
      'syncUnit': 'accounting_event',
      'status': ZarAccountingSyncStatus.pending,
      'command': envelope,
    };
    final id = command.idempotencyKey;
    db.rawDatabase.execute(
      '''
INSERT INTO zar_sync_outbox_entries (
  id, entity_type, entity_id, op, payload_json, base_revision,
  attempts, status, last_error, created_at_micros, updated_at_micros
) VALUES (?, ?, ?, ?, ?, ?, 0, ?, NULL, ?, ?)
ON CONFLICT(id) DO UPDATE SET
  payload_json = excluded.payload_json,
  updated_at_micros = excluded.updated_at_micros,
  status = excluded.status
''',
      [
        id,
        ZarAccountingOutbox.entityType,
        eventId,
        'post',
        jsonEncode(payload),
        1,
        ZarSyncOutbox.statusPending,
        now,
        now,
      ],
    );
  }

  /// Clears in-memory financial authorization (workspace / account switch).
  void clearSessionAuthorization() {
    final store = _store;
    if (store == null) return;
    store.financialPosterIds.clear();
    store.memberUserIds.clear();
  }

  ZarPostingReceipt postCustomerOpeningReceivable({
    required String personId,
    required BigInt amountToman,
    required String idempotencyKey,
    required String actorId,
    required DateTime effectiveAt,
  }) {
    final engine = _engine;
    final store = _store;
    if (engine == null || store == null) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    final snapshot = store.exportSnapshot();
    try {
      final receipt = engine.postCustomerOpeningReceivable(
        personId: personId,
        amountToman: amountToman,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        effectiveAt: effectiveAt,
      );
      if (!receipt.replayed) {
        final pendingSync = enqueueOutbox && db.local != null;
        db.commitReceipt(
          receipt: receipt,
          commandPayload: {
            'personId': personId,
            // Exact string — never coerce BigInt through int (precision loss).
            'amountToman': amountToman.toString(),
          },
          engineVersion: ZarAccountingFeatureFlags.engineVersion,
          ensureAccounts: store.accounts.values,
          syncStatus: pendingSync
              ? ZarAccountingLedgerStore.syncProvisional
              : ZarAccountingLedgerStore.syncAcknowledged,
        );
        if (pendingSync) {
          store.eventSyncStatus[receipt.event.eventId] =
              ZarAccountingLedgerStore.syncProvisional;
        }
      }
      return receipt;
    } catch (e) {
      store.restoreSnapshot(snapshot);
      rethrow;
    }
  }

  ZarPostingReceipt postCustomerOpeningPayable({
    required String personId,
    required BigInt amountToman,
    required String idempotencyKey,
    required String actorId,
    required DateTime effectiveAt,
  }) {
    final engine = _engine;
    final store = _store;
    if (engine == null || store == null) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    final snapshot = store.exportSnapshot();
    try {
      final receipt = engine.postCustomerOpeningPayable(
        personId: personId,
        amountToman: amountToman,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        effectiveAt: effectiveAt,
      );
      if (!receipt.replayed) {
        final pendingSync = enqueueOutbox && db.local != null;
        db.commitReceipt(
          receipt: receipt,
          commandPayload: {
            'personId': personId,
            'amountToman': amountToman.toString(),
          },
          engineVersion: ZarAccountingFeatureFlags.engineVersion,
          ensureAccounts: store.accounts.values,
          syncStatus: pendingSync
              ? ZarAccountingLedgerStore.syncProvisional
              : ZarAccountingLedgerStore.syncAcknowledged,
        );
        if (pendingSync) {
          store.eventSyncStatus[receipt.event.eventId] =
              ZarAccountingLedgerStore.syncProvisional;
        }
      }
      return receipt;
    } catch (e) {
      store.restoreSnapshot(snapshot);
      rethrow;
    }
  }

  ZarAccountingLedgerStore get memoryStore => _store!;

  ZarAccount requireRole(String role) => _store!.requireRole(role);

  /// Re-loads the in-memory store from SQLite after an authoritative snapshot.
  /// Preserves current-session membership / posting grants.
  void rehydrateFromSqlite() {
    final store = _store;
    if (store == null) return;
    final members = store.memberUserIds.toSet();
    final posters = store.financialPosterIds.toSet();
    db.hydrateInto(store);
    store.memberUserIds
      ..clear()
      ..addAll(members);
    store.financialPosterIds
      ..clear()
      ..addAll(posters);
  }
}

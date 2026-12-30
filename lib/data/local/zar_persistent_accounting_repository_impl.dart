part of 'zar_c4_trusted_atomic_authority.dart';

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

  ZarC4NoLossBinder _c4Binder() => ZarC4NoLossBinder(
    loadLot: (lotId) =>
        db.loadMeltedLotInternal(workspaceId: workspaceId, lotId: lotId),
    loadAssays: (lotId) =>
        db.loadMeltedAssaysInternal(workspaceId: workspaceId, lotId: lotId),
    loadBindings: () => db.loadMeltedLotBindings(workspaceId),
    loadProvenance: () => db.loadC4PolicyProvenance(workspaceId),
    hasLaterPoolCostEffect:
        ({
          required String originalEventId,
          required String sourceAssetKey,
          required String destAssetKey,
        }) => db.hasLaterC4PoolCostEffect(
          workspaceId: workspaceId,
          originalEventId: originalEventId,
          sourceAssetKey: sourceAssetKey,
          destAssetKey: destAssetKey,
        ),
  );

  /// Isolated disposable lab authorization. Industry config cannot activate C4.
  void authorizeC4Lab({
    String policyId = ZarC4NoLossPolicy.policyId,
    String policyVersion = ZarC4NoLossPolicy.policyVersion,
  }) {
    db.authorizeC4LabWorkspace(
      workspaceId: workspaceId,
      policyId: policyId,
      policyVersion: policyVersion,
    );
    final labPermit = db.loadC4LabAuthorization(workspaceId);
    final store = _store;
    if (store == null) return;
    if (labPermit == null ||
        !db.disposableC4LabFixture ||
        !labPermit.disposable ||
        labPermit.labWorkspaceId != workspaceId ||
        !ZarC4NoLossPolicy.isExactPolicy(
          policyId: labPermit.policyId,
          policyVersion: labPermit.policyVersion,
        )) {
      store.c4LabAuthorized = false;
      store.c4LabWorkspaceId = null;
      store.c4PolicyId = null;
      store.c4PolicyVersion = null;
      throw const FormatException(
        'مجوز آزمایشگاهی C4 در مرز نویسنده موجود نیست.',
      );
    }
    store.c4LabAuthorized = true;
    store.c4LabWorkspaceId = labPermit.labWorkspaceId;
    store.c4PolicyId = labPermit.policyId;
    store.c4PolicyVersion = labPermit.policyVersion;
  }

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
    db.ensureSchema();
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    if (db.hasAccounts(workspaceId)) {
      db.hydrateInto(store);
      if (store.ensureInventoryCoinRole()) {
        final coin = store.accounts.values.firstWhere(
          (a) => a.code == '1420' && a.workspaceId == workspaceId,
        );
        db.bootstrapAccounts([coin]);
      }
      if (store.ensureInventorySilverRole()) {
        final silver = store.accounts.values.firstWhere(
          (a) => a.code == '1410' && a.workspaceId == workspaceId,
        );
        db.bootstrapAccounts([silver]);
      }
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
    recoverStrandedStocktakeObservations();
  }

  void _validateTx14IfBound() {
    final store = _store;
    if (store == null) return;
    final hasTx14Obligation = store.obligations.values.any(
      (o) => (o.tx14Version ?? '').trim().isNotEmpty,
    );
    if ((store.eventTx14Bookings.isNotEmpty || hasTx14Obligation) &&
        (store.manufacturedPurchaseAuthority == null ||
            store.manufacturedAuthSession == null)) {
      throw const FormatException(
        'مرجع اسنپ‌شات برای بازسازی TX-14 موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    if (store.manufacturedPurchaseAuthority == null ||
        store.manufacturedAuthSession == null) {
      return;
    }
    ZarManufacturedTx14Reconstruct.validate(store);
  }

  /// Bind trusted session permissions for manufactured catalog/pricing reads.
  void bindManufacturedAuthSession(ZarUserPermissionSnapshot permissions) {
    final store = _store;
    if (store == null) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    store.manufacturedAuthSession = permissions;
    _validateTx14IfBound();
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
  /// [debugFailAt] lab-only: `before_ops` | `after_ops` | `before_commit` |
  /// `after_lot_before_accounting` | `after_accounting_before_lot`.
  List<ZarPostingReceipt> runAtomic(
    void Function(
      ZarPostingReceipt Function(ZarPostAccountingCommand command) postOne,
    )
    body, {
    void Function()? opsWriter,
    void Function()? beforePost,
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
      beforePost?.call();
      if (debugFailAt == 'after_lot_before_accounting') {
        throw const FormatException(
          'injected failure after lot create before accounting',
        );
      }
      final receipts = <ZarPostingReceipt>[];
      ZarPostingReceipt postOne(ZarPostAccountingCommand command) {
        final existing = store.idempotencyToEventId.containsKey(
          command.idempotencyKey,
        );
        if (!existing) {
          _assertPersistedC3Industry(command: command, store: store);
          _c3Binder().validateBeforePost(command: command, store: store);
          _assertC4WriterBoundary(command: command, store: store);
        }
        final c4Atomic = ZarC4NoLossPolicy.isC4EconomicType(
          command.economicType,
        );
        final c4Authority = c4Atomic ? _issueC4TrustedAtomicAuthority() : null;
        final receipt = engine.post(
          command,
          c4TrustedAtomicAuthority: c4Authority,
        );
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
            c4TrustedAtomicAuthority: c4Authority,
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
          if (ZarC4NoLossPolicy.isC4EconomicType(command.economicType)) {
            if (debugFailAt == 'after_accounting_before_c4_lot') {
              throw const FormatException(
                'injected failure between accounting and C4 lot writes',
              );
            }
            final child = _c4Binder().destLotToInsert(
              command: command,
              receipt: receipt,
            );
            if (child != null) {
              db.insertC4ChildLot(
                child,
                alreadyInTransaction: true,
                c4TrustedAtomicAuthority: c4Authority,
              );
            }
            final c4Bindings = _c4Binder().bindAfterPost(
              command: command,
              receipt: receipt,
              store: store,
            );
            if (c4Bindings.isNotEmpty) {
              db.insertC4LotBindingPair(
                c4Bindings,
                alreadyInTransaction: true,
                c4TrustedAtomicAuthority: c4Authority,
              );
            }
            final provenance = _c4Binder().provenanceAfterPost(
              command: command,
              receipt: receipt,
              store: store,
            );
            db.insertC4PolicyProvenance(
              provenance,
              alreadyInTransaction: true,
              c4TrustedAtomicAuthority: c4Authority,
            );
            store.c4Provenance[provenance.eventId] = provenance;
            if (command.economicType ==
                ZarSettlementEconomicType.physicalTransformationReversal) {
              final originalId = (command.payload['originalEventId'] as String)
                  .trim();
              db.markC4ProvenanceReversed(
                workspaceId: workspaceId,
                originalEventId: originalId,
                reversalEventId: receipt.event.eventId,
                alreadyInTransaction: true,
                c4TrustedAtomicAuthority: c4Authority,
              );
              final prior = store.c4Provenance[originalId];
              if (prior != null) {
                store.c4Provenance[originalId] = prior.copyWith(
                  reversedByEventId: receipt.event.eventId,
                );
              }
            }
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
        final tx16Touched = store.events.values.any(
          (event) => ZarTx16Conversion.isType(event.economicType),
        );
        if (tx16Touched) {
          final durable = ZarAccountingLedgerStore(workspaceId: workspaceId);
          db.hydrateInto(durable);
          ZarTx16Conversion.assertSnapshotIntegrity(durable);
        }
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

  /// Non-duplicating operational coin child-line evidence. Posts no journals.
  void insertOpsDealCoinLineRaw({
    required String dealId,
    required String lineId,
    required int position,
    required String coinTypeId,
    required String coinTypeNameSnapshot,
    required int quantity,
    required String pricingMethod,
    required int unitPriceToman,
    required int rowTotalToman,
    String? weightPerPieceGrams,
    String? fineness,
    String? priceReferenceFineness,
  }) {
    db.rawDatabase.execute(
      '''
INSERT INTO zar_deal_coin_lines (
  deal_id, line_id, position, coin_type_id, coin_type_name_snapshot,
  quantity, weight_per_piece_grams, fineness, pricing_method,
  unit_price_toman, price_reference_fineness, row_total_toman
) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)
ON CONFLICT(deal_id, line_id) DO UPDATE SET
  quantity=excluded.quantity,
  row_total_toman=excluded.row_total_toman
''',
      [
        dealId,
        lineId,
        position,
        coinTypeId,
        coinTypeNameSnapshot,
        quantity,
        weightPerPieceGrams,
        fineness,
        pricingMethod,
        unitPriceToman,
        priceReferenceFineness,
        rowTotalToman,
      ],
    );
  }

  void insertOpsSettlementCoinLineRaw({
    required String settlementId,
    required String lineId,
    required int position,
    required String coinTypeId,
    required String coinTypeNameSnapshot,
    required int quantity,
    String? weightPerPieceGrams,
    String? fineness,
  }) {
    db.rawDatabase.execute(
      '''
INSERT INTO zar_settlement_coin_lines (
  settlement_id, line_id, position, coin_type_id, coin_type_name_snapshot,
  quantity, weight_per_piece_grams, fineness
) VALUES (?,?,?,?,?,?,?,?)
ON CONFLICT(settlement_id, line_id) DO UPDATE SET
  quantity=excluded.quantity
''',
      [
        settlementId,
        lineId,
        position,
        coinTypeId,
        coinTypeNameSnapshot,
        quantity,
        weightPerPieceGrams,
        fineness,
      ],
    );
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
    if (command.economicType == ZarSettlementEconomicType.delivery) {
      final localObl = '${command.payload['obligationId'] ?? ''}'.trim();
      final keys = localObl.isEmpty
          ? null
          : db.obligationCorrelationKeys(localObl);
      if (keys != null) {
        payload['remapCorrelation'] = {
          'localObligationId': localObl,
          'linkedTradeId': keys.linkedTradeId,
          'assetIdentityKey': keys.assetIdentityKey,
          'direction': keys.direction,
        };
      }
    }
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
    return post(
      ZarPostAccountingCommand(
        workspaceId: workspaceId,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        economicType: ZarSettlementEconomicType.openingReceivable,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
  }

  ZarPostingReceipt postCustomerOpeningPayable({
    required String personId,
    required BigInt amountToman,
    required String idempotencyKey,
    required String actorId,
    required DateTime effectiveAt,
  }) {
    return post(
      ZarPostAccountingCommand(
        workspaceId: workspaceId,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        economicType: ZarSettlementEconomicType.openingPayable,
        effectiveAt: effectiveAt,
        payload: {
          'personId': personId,
          'amountToman': amountToman.toString(),
        },
      ),
    );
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
    _validateTx14IfBound();
    recoverStrandedStocktakeObservations();
  }

  /// Authoritative C3 eligibility from persisted industry config.
  /// Replay of an existing idempotency key is skipped by the caller.
  void _assertPersistedC3Industry({
    required ZarPostAccountingCommand command,
    required ZarAccountingLedgerStore store,
  }) {
    final path = _explicitC3IndustryPath(command, store);
    if (path == null) return;
    late final Map<String, Object?>? raw;
    try {
      raw = db.loadIndustryConfig(workspaceId);
    } on Object {
      throw const FormatException('پیکربندی صنفی فضای کاری در دسترس نیست.');
    }
    if (raw == null) {
      throw const FormatException(
        'پیکربندی صنفی برای مسیر C3 آب‌شده موجود نیست.',
      );
    }
    late final ZarWorkspaceCapabilities caps;
    try {
      caps = ZarWorkspaceCapabilities.fromMap(raw);
    } on FormatException {
      throw const FormatException('پیکربندی صنفی فضای کاری در دسترس نیست.');
    }
    if (!caps.configuredActivities.contains(ZarBusinessActivity.meltedGold)) {
      throw const FormatException(
        'فعالیت طلای آب‌شده در این پروفایل صنفی پیکربندی نشده است.',
      );
    }
    if (path.requireEnabledAsset && !caps.tradingAssets.isEnabled(path.asset)) {
      throw const FormatException(
        'دارایی برای معامله جدید در این پروفایل صنفی مجاز نیست.',
      );
    }
  }

  ({ZarAssetIdentity asset, bool requireEnabledAsset})? _explicitC3IndustryPath(
    ZarPostAccountingCommand command,
    ZarAccountingLedgerStore store,
  ) {
    final payload = command.payload;
    final type = command.economicType;
    final lot = (payload['meltedLotId'] as String?)?.trim() ?? '';
    final quote =
        payload['meltedQuotation'] != null ||
        payload['meltedQuoteId'] != null ||
        payload['meltedQuoteFingerprint'] != null ||
        payload['agreedConsiderationToman'] != null;
    if (type == ZarSettlementEconomicType.tradeAgreement && quote) {
      final key = payload['assetIdentityKey'] as String?;
      if (key == null || key.isEmpty) {
        throw const FormatException('هویت دارایی معامله C3 نامعتبر است.');
      }
      final asset = ZarAssetIdentity.parse(key);
      if (!asset.isMeltedGold) return null;
      return (asset: asset, requireEnabledAsset: true);
    }
    if (type == ZarSettlementEconomicType.delivery && lot.isNotEmpty) {
      final oblId = payload['obligationId'] as String?;
      final obl = oblId == null ? null : store.obligations[oblId];
      final asset = obl?.assetIdentity;
      if (asset == null || !asset.isMeltedGold) {
        throw const FormatException(
          'تعهد تحویل پیوندخورده برای احراز صنفی موجود نیست.',
        );
      }
      return (asset: asset, requireEnabledAsset: true);
    }
    if (type == ZarSettlementEconomicType.saleReturn ||
        type == ZarSettlementEconomicType.purchaseReturn) {
      final original = (payload['originalEventId'] as String?)?.trim() ?? '';
      final originalBound =
          original.isNotEmpty &&
          db
              .loadMeltedLotBindings(workspaceId)
              .any((b) => b.eventId == original);
      if (lot.isEmpty && !originalBound) return null;
      ZarAssetIdentity? asset;
      final key = payload['assetIdentityKey'] as String?;
      if (key != null && key.isNotEmpty) {
        asset = ZarAssetIdentity.parse(key);
      } else {
        for (final m in store.movements.values) {
          if (m.eventId != original) continue;
          asset = m.assetIdentity;
          break;
        }
      }
      if (asset == null || !asset.isMeltedGold) return null;
      return (asset: asset, requireEnabledAsset: false);
    }
    return null;
  }

  void _assertC4WriterBoundary({
    required ZarPostAccountingCommand command,
    required ZarAccountingLedgerStore store,
  }) {
    if (!ZarC4NoLossPolicy.isC4EconomicType(command.economicType)) {
      return;
    }
    if (!db.disposableC4LabFixture) {
      throw const FormatException(
        'تبدیل عیار C4 فقط روی مخزن آزمایشگاهی ایزوله مجاز است.',
      );
    }
    final labPermit = db.loadC4LabAuthorization(workspaceId);
    if (labPermit == null ||
        !labPermit.disposable ||
        labPermit.labWorkspaceId != workspaceId ||
        !ZarC4NoLossPolicy.isExactPolicy(
          policyId: labPermit.policyId,
          policyVersion: labPermit.policyVersion,
        )) {
      throw const FormatException(
        'مجوز آزمایشگاهی C4 در مرز نویسنده موجود نیست.',
      );
    }
    store.c4LabAuthorized = true;
    store.c4LabWorkspaceId = labPermit.labWorkspaceId;
    store.c4PolicyId = labPermit.policyId;
    store.c4PolicyVersion = labPermit.policyVersion;
    ZarC4NoLossPolicy.assertLabAuthorized(store);
    _c4Binder().validateBeforePost(command: command, store: store);
    try {
      final raw = db.loadIndustryConfig(workspaceId);
      if (raw == null) {
        throw const FormatException(
          'پیکربندی صنفی برای مسیر C4 آب‌شده موجود نیست.',
        );
      }
      final caps = ZarWorkspaceCapabilities.fromMap(raw);
      if (!caps.configuredActivities.contains(ZarBusinessActivity.meltedGold)) {
        throw const FormatException(
          'فعالیت طلای آب‌شده در این پروفایل صنفی پیکربندی نشده است.',
        );
      }
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('پیکربندی صنفی فضای کاری در دسترس نیست.');
    }
  }

  List<ZarStocktakeObservation> listStocktakeObservations() =>
      db.listStocktakeObservations(workspaceId);

  Map<String, Object?> _stocktakeOutboxPayload(ZarStocktakeObservation row) => {
    'syncUnit': 'stocktake_observation',
    'observation': db.dumpStocktakeServerPayload(row),
  };

  void recoverStrandedStocktakeObservations() {
    if (!enqueueOutbox || db.local == null) return;
    for (final row in db.listStocktakeObservations(workspaceId)) {
      if (row.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
        continue;
      }
      db.ensureStocktakeOutbox(
        row: row,
        outboxId: ZarStocktakeCapture.outboxIdFor(
          workspaceId: row.workspaceId,
          idempotencyKey: row.idempotencyKey,
        ),
        payload: _stocktakeOutboxPayload(row),
      );
    }
  }

  /// Capture-only observational stocktake. Never posts journals or movements.
  Future<ZarStocktakeObservation> recordStocktakeCapture({
    required ZarStocktakeCaptureRequest request,
    required ZarUserPermissionSnapshot permissions,
    Set<String> knownCashboxIds = const {},
  }) async {
    ZarStocktakeCapture.assertEnabled();
    if (permissions.workspaceId != null &&
        permissions.workspaceId != workspaceId) {
      throw const FormatException('دسترسی بین فضای کاری مجاز نیست.');
    }
    if (permissions.userId != request.actorId) {
      throw const FormatException('عامل ثبت با مجوز نشست هم‌خوان نیست.');
    }
    if (!permissions.canPostManualJournal) {
      throw const FormatException(
        'ثبت انبارگردانی مشاهده‌ای برای این مجوز مجاز نیست.',
      );
    }
    if (!isReady) {
      throw const FormatException('مخزن حسابداری آماده نیست.');
    }
    final store = memoryStore;
    store.assertWorkspace(request.workspaceId);
    recoverStrandedStocktakeObservations();
    final existing = db.loadStocktakeByIdempotency(
      workspaceId: workspaceId,
      idempotencyKey: request.idempotencyKey,
    );
    if (existing != null) {
      if (ZarStocktakeCapture.clientReplayMatches(
        existing: existing,
        request: request,
      )) {
        recoverStrandedStocktakeObservations();
        return existing;
      }
      throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
    }
    final sealed = ZarStocktakeCapture.seal(
      store: store,
      request: request,
      knownCashboxIds: knownCashboxIds,
    );
    if (enqueueOutbox && db.local != null) {
      db.persistStocktakeObservationAndOutbox(
        row: sealed,
        outboxId: ZarStocktakeCapture.outboxIdFor(
          workspaceId: sealed.workspaceId,
          idempotencyKey: sealed.idempotencyKey,
        ),
        payload: _stocktakeOutboxPayload(sealed),
      );
    } else {
      db.persistStocktakeObservation(sealed);
      db.markStocktakeAcknowledged(
        workspaceId: workspaceId,
        idempotencyKey: sealed.idempotencyKey,
      );
    }
    return db.loadStocktakeByIdempotency(
          workspaceId: workspaceId,
          idempotencyKey: sealed.idempotencyKey,
        ) ??
        sealed;
  }

  void rejectStocktakeShortageOrSurplusPosting() =>
      ZarStocktakeCapture.rejectShortageOrSurplusPosting();

  void rejectDirectInventoryOverwrite() =>
      ZarStocktakeCapture.rejectDirectBalanceOverwrite();

  void rejectStocktakeProcessLossPosting() =>
      ZarStocktakeCapture.rejectProcessLossPosting();
}

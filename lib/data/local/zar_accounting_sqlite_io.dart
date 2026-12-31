import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../domain/accounting/zar_account_role_map.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/accounting/zar_melted_lot_binding.dart';
import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_operational_capability_query.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/industry/zar_user_experience_preferences.dart';
import '../../domain/industry/zar_workspace_capabilities.dart';
import '../../domain/zar_amount_parser.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_id_generator.dart';
import 'zar_accounting_ddl.dart';
import 'zar_c4_trusted_atomic_authority.dart';
import 'zar_local_database.dart';

/// Accounting persistence on the unified local SQLite connection (P2.2).
///
/// Prefer [openUnifiedMemory] / [openUnifiedFile] so Drift ops tables and
/// `zar_acct_*` share one connection and one transaction boundary.
class _C4CausalGraph {
  _C4CausalGraph({
    required this.typeByEvent,
    required this.predecessors,
    required this.deltas,
    required this.provenance,
  });

  final Map<String, String> typeByEvent;
  final Map<String, Set<String>> predecessors;
  final Map<String, Map<String, ZarExactDecimal>> deltas;
  final List<ZarC4PolicyProvenanceRecord> provenance;
}

class ZarAccountingSqlite {
  ZarAccountingSqlite._(
    this._db, {
    this.ownsDatabase = true,
    this.local,
    this.disposableC4LabFixture = false,
  });

  final Database _db;

  /// When opened via [openUnifiedMemory], the Drift wrapper on the same file.
  final ZarLocalDatabase? local;

  final bool ownsDatabase;

  /// Process-bound trusted disposable C4 lab fixture context (GOV-R2 / C4-R1).
  /// Not restorable from backup; ordinary/live opens remain false.
  final bool disposableC4LabFixture;

  static const _c4FixtureSealKey = 'disposable_c4_lab_fixture';

  static const schemaVersion = ZarAccountingDdl.schemaVersion;

  /// Test-only clock for I2 monotonic recordedAt proofs. Production ignores.
  @visibleForTesting
  static DateTime Function()? meltedAssayClockForTest;

  @visibleForTesting
  static void resetMeltedAssayClockForTest() {
    meltedAssayClockForTest = null;
  }

  static DateTime _meltedAssayClockUtc() =>
      (meltedAssayClockForTest?.call() ?? DateTime.now()).toUtc();

  /// Strictly monotonic append clock relative to [history] max recordedAt.
  static DateTime nextMonotonicAssayRecordedAt(
    List<ZarMeltedAssayRecord> history, {
    DateTime? nowUtc,
  }) {
    final candidate = (nowUtc ?? _meltedAssayClockUtc()).toUtc();
    if (history.isEmpty) return candidate;
    var maxPrior = history.first.recordedAt.toUtc();
    for (final a in history) {
      final t = a.recordedAt.toUtc();
      if (t.isAfter(maxPrior)) maxPrior = t;
    }
    if (!candidate.isAfter(maxPrior)) {
      // Millisecond step — durable ISO/SQLite text ordering stays strict.
      return maxPrior.add(const Duration(milliseconds: 1));
    }
    return candidate;
  }

  /// Shared in-memory Drift + accounting (one sqlite connection).
  static Future<ZarAccountingSqlite> openUnifiedMemory() async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = ON');
    final local = ZarLocalDatabase(NativeDatabase.opened(raw));
    await local.ensureReady();
    return ZarAccountingSqlite._(raw, ownsDatabase: true, local: local);
  }

  /// Trusted disposable C4 lab fixture (in-memory). Not a live/customer store.
  static Future<ZarAccountingSqlite> openDisposableC4LabFixtureMemory() async {
    final raw = sqlite3.openInMemory();
    raw.execute('PRAGMA foreign_keys = ON');
    final local = ZarLocalDatabase(NativeDatabase.opened(raw));
    await local.ensureReady();
    final store = ZarAccountingSqlite._(
      raw,
      ownsDatabase: true,
      local: local,
      disposableC4LabFixture: true,
    );
    store.ensureSchema();
    store._stampC4LabFixtureSeal();
    return store;
  }

  /// Shared on-disk Drift + accounting.
  static Future<ZarAccountingSqlite> openUnifiedFile(String path) async {
    final raw = sqlite3.open(path);
    raw.execute('PRAGMA foreign_keys = ON');
    final local = ZarLocalDatabase(NativeDatabase.opened(raw));
    await local.ensureReady();
    return ZarAccountingSqlite._(raw, ownsDatabase: true, local: local);
  }

  /// Trusted disposable C4 lab fixture (on-disk). Creation stamps an
  /// independent file seal. Reopen requires that seal and rejects ordinary
  /// existing files before mutation. Ordinary [openUnifiedFile] never grants
  /// C4 authority.
  static Future<ZarAccountingSqlite> openDisposableC4LabFixtureFile(
    String path,
  ) async {
    final file = File(path);
    final existed = file.existsSync() && file.lengthSync() > 0;
    if (existed) {
      final probe = sqlite3.open(path);
      try {
        probe.execute('PRAGMA foreign_keys = ON');
        if (!_rawHasC4LabFixtureSeal(probe)) {
          throw const FormatException(
            'باز کردن مخزن عادی به‌عنوان فیکسچر آزمایشگاهی C4 رد شد.',
          );
        }
      } finally {
        probe.close();
      }
    }
    final raw = sqlite3.open(path);
    raw.execute('PRAGMA foreign_keys = ON');
    final local = ZarLocalDatabase(NativeDatabase.opened(raw));
    await local.ensureReady();
    final store = ZarAccountingSqlite._(
      raw,
      ownsDatabase: true,
      local: local,
      disposableC4LabFixture: true,
    );
    store.ensureSchema();
    if (existed) {
      store._assertC4LabFixtureSeal();
    } else {
      store._stampC4LabFixtureSeal();
    }
    return store;
  }

  static bool _rawHasC4LabFixtureSeal(Database raw) {
    try {
      final rows = raw.select(
        'SELECT value FROM zar_acct_c4_lab_fixture_seal WHERE key = ?',
        [_c4FixtureSealKey],
      );
      return rows.isNotEmpty && '${rows.first['value']}' == '1';
    } on Object {
      return false;
    }
  }

  /// Lab/tests: accounting-only (still same DDL). Prefer unified openers.
  static ZarAccountingSqlite memory() {
    final db = sqlite3.openInMemory();
    final store = ZarAccountingSqlite._(db);
    store._migrate();
    return store;
  }

  static ZarAccountingSqlite openFile(String path) {
    final db = sqlite3.open(path);
    final store = ZarAccountingSqlite._(db);
    store._migrate();
    return store;
  }

  /// Attach to an already-open sqlite3 DB (must already have zar_acct_*).
  /// Set [ownsDatabase] true when this wrapper should dispose the raw handle.
  static ZarAccountingSqlite fromSharedDatabase(
    Database db, {
    ZarLocalDatabase? local,
    bool ownsDatabase = false,
  }) {
    return ZarAccountingSqlite._(db, ownsDatabase: ownsDatabase, local: local);
  }

  /// Idempotent DDL apply (safe after Drift migrations).
  void ensureSchema() => _migrate();

  bool _closed = false;

  void close() {
    // Prefer [closeAsync] when Drift local is attached so dispose races are
    // awaited. Sync path still schedules Drift close then disposes raw.
    if (_closed) return;
    _closed = true;
    final loc = local;
    if (loc != null) {
      // ignore: unawaited_futures
      loc.close().whenComplete(() {
        if (ownsDatabase) {
          try {
            _db.close();
          } on Object {
            // Already disposed — ignore.
          }
        }
      });
      return;
    }
    if (ownsDatabase) {
      try {
        _db.close();
      } on Object {
        // Already disposed by peer close — ignore.
      }
    }
  }

  /// Awaits Drift close before disposing the shared raw sqlite handle.
  Future<void> closeAsync() async {
    if (_closed) return;
    _closed = true;
    final loc = local;
    if (loc != null) {
      try {
        await loc.close();
      } on Object {
        // Ignore double-close from peer.
      }
    }
    if (ownsDatabase) {
      try {
        _db.close();
      } on Object {
        // Already disposed — ignore.
      }
    }
  }

  void _migrate() {
    _db.execute('PRAGMA foreign_keys = ON');
    for (final sql in ZarAccountingDdl.statements) {
      _db.execute(sql);
    }
    _ensureEventsPostingSeqColumn();
    _ensureMarketRateDirectionColumn();
    _ensureStocktakeCaptureBasisColumn();
    _ensureStocktakeAuthoritySealColumn();
  }

  void _ensureStocktakeCaptureBasisColumn() {
    final cols = _db.select(
      'PRAGMA table_info(zar_acct_stocktake_observations)',
    );
    final hasBasis = cols.any((c) => '${c['name']}' == 'capture_basis_json');
    if (!hasBasis) {
      _db.execute(
        'ALTER TABLE zar_acct_stocktake_observations ADD COLUMN capture_basis_json TEXT',
      );
    }
  }

  void _ensureStocktakeAuthoritySealColumn() {
    final cols = _db.select(
      'PRAGMA table_info(zar_acct_stocktake_observations)',
    );
    final hasSeal = cols.any((c) => '${c['name']}' == 'authority_seal');
    if (!hasSeal) {
      _db.execute(
        'ALTER TABLE zar_acct_stocktake_observations ADD COLUMN authority_seal TEXT',
      );
    }
  }

  void _ensureMarketRateDirectionColumn() {
    final cols = _db.select('PRAGMA table_info(zar_acct_market_rates)');
    final hasDirection = cols.any((c) => '${c['name']}' == 'direction');
    if (!hasDirection) {
      _db.execute(
        'ALTER TABLE zar_acct_market_rates ADD COLUMN direction TEXT',
      );
    }
  }

  void _ensureEventsPostingSeqColumn() {
    final cols = _db.select('PRAGMA table_info(zar_acct_events)');
    final hasSeq = cols.any((c) => '${c['name']}' == 'posting_seq');
    if (!hasSeq) {
      _db.execute('ALTER TABLE zar_acct_events ADD COLUMN posting_seq INTEGER');
    }
    _backfillMissingPostingSeq();
  }

  /// Legacy schema-9 rows keep original insert order as durable posting_seq.
  void _backfillMissingPostingSeq() {
    final workspaces = _db.select(
      '''SELECT DISTINCT workspace_id FROM zar_acct_events
         WHERE posting_seq IS NULL''',
    );
    for (final wsRow in workspaces) {
      final ws = '${wsRow['workspace_id']}';
      final maxRows = _db.select(
        'SELECT COALESCE(MAX(posting_seq), 0) AS m FROM zar_acct_events WHERE workspace_id = ?',
        [ws],
      );
      final maxRaw = maxRows.first['m'];
      var next = (maxRaw is int ? maxRaw : int.tryParse('$maxRaw') ?? 0) + 1;
      final missing = _db.select(
        '''SELECT event_id FROM zar_acct_events
           WHERE workspace_id = ? AND posting_seq IS NULL
           ORDER BY rowid ASC''',
        [ws],
      );
      for (final row in missing) {
        _db.execute(
          'UPDATE zar_acct_events SET posting_seq = ? WHERE event_id = ?',
          [next, row['event_id']],
        );
        next += 1;
      }
    }
  }

  void _stampC4LabFixtureSeal() {
    _db.execute(
      '''INSERT OR REPLACE INTO zar_acct_c4_lab_fixture_seal(key, value)
         VALUES (?, ?)''',
      [_c4FixtureSealKey, '1'],
    );
  }

  void _assertC4LabFixtureSeal() {
    if (!_rawHasC4LabFixtureSeal(_db)) {
      throw const FormatException('هویت فایل فیکسچر آزمایشگاهی C4 تأیید نشد.');
    }
  }

  bool get hasC4LabFixtureSeal => _rawHasC4LabFixtureSeal(_db);

  void _assertC4TrustedAtomicAuthority(Object? authority) {
    if (!zarIsC4TrustedAtomicAuthority(authority)) {
      throw const FormatException(
        'نوشتن C4 فقط با مرجع اتمیک مخزن آزمایشگاهی مجاز است.',
      );
    }
  }

  /// Expose raw DB for nested multi-table transactions (ops + accounting).
  Database get rawDatabase => _db;

  /// Persist a posting receipt atomically. Rolls back all effects on failure.
  void commitReceipt({
    required ZarPostingReceipt receipt,
    required Map<String, Object?> commandPayload,
    required String engineVersion,
    bool debugFailAfterJournal = false,
    Iterable<ZarAccount> ensureAccounts = const [],
    ZarAccountingPolicy? policy,
    ZarAccountingOpenPeriod? period,

    /// Local-only posts must stay provisional until server ack.
    String syncStatus = 'provisional',
    bool alreadyInTransaction = false,
    Object? c4TrustedAtomicAuthority,
  }) {
    if (ZarC4NoLossPolicy.isC4EconomicType(receipt.event.economicType) &&
        (!disposableC4LabFixture ||
            !zarIsC4TrustedAtomicAuthority(c4TrustedAtomicAuthority) ||
            !hasC4LabFixtureSeal)) {
      throw const FormatException(
        'ثبت رسید C4 فقط در نشست اتمیک مخزن آزمایشگاهی ایزوله مجاز است.',
      );
    }
    if (!alreadyInTransaction) {
      _db.execute('BEGIN IMMEDIATE');
    }
    try {
      if (policy != null) {
        _db.execute(
          'INSERT OR REPLACE INTO zar_acct_policies(workspace_id, version, payload_json) VALUES (?,?,?)',
          [
            receipt.event.workspaceId,
            policy.version,
            jsonEncode(policy.toMap()),
          ],
        );
      }
      if (period != null) {
        _db.execute(
          'INSERT OR REPLACE INTO zar_acct_periods(period_id, workspace_id, label, starts_at, ends_at, locked) VALUES (?,?,?,?,?,?)',
          [
            period.periodId,
            period.workspaceId,
            period.label,
            period.startsAt.toUtc().toIso8601String(),
            period.endsAt.toUtc().toIso8601String(),
            period.locked ? 1 : 0,
          ],
        );
      }
      for (final a in ensureAccounts) {
        _upsertAccount(a);
      }

      final existing = _db.select(
        'SELECT event_id, payload_fingerprint FROM zar_acct_events WHERE workspace_id = ? AND idempotency_key = ?',
        [receipt.event.workspaceId, receipt.event.idempotencyKey],
      );
      if (existing.isNotEmpty) {
        final row = existing.first;
        if (row['payload_fingerprint'] != receipt.event.payloadFingerprint) {
          throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
        }
        final storedTypeRows = _db.select(
          'SELECT economic_type, payload_json FROM zar_acct_events WHERE event_id = ?',
          ['${row['event_id']}'],
        );
        final storedType = storedTypeRows.isEmpty
            ? ''
            : '${storedTypeRows.first['economic_type'] ?? ''}';
        final storedPayloadRaw = storedTypeRows.isEmpty
            ? '{}'
            : '${storedTypeRows.first['payload_json'] ?? '{}'}';
        final storedPayload = Map<String, Object?>.from(
          jsonDecode(storedPayloadRaw) as Map,
        );
        final storedJournals = _db.select(
          'SELECT document_number FROM zar_acct_journals WHERE event_id = ?',
          ['${row['event_id']}'],
        );
        final conversionJournal = storedJournals.any(
          (journal) => ZarTx16Conversion.looksLikeConversionJournal(
            '${journal['document_number'] ?? ''}',
          ),
        );
        if (ZarTx16Conversion.isType(receipt.event.economicType) ||
            ZarTx16Conversion.isTypeName(storedType) ||
            ZarTx16Conversion.looksLikeConversionPayload(storedPayload) ||
            ZarTx16Conversion.looksLikeConversionPayload(commandPayload) ||
            conversionJournal) {
          _assertPersistedTx16Integrity(
            workspaceId: receipt.event.workspaceId,
            eventId: '${row['event_id']}',
            expectedType: receipt.event.economicType,
          );
        }
        if (_workspaceHasTx16Lineage(receipt.event.workspaceId)) {
          _assertDurableTx16Lineage(receipt.event.workspaceId);
        }
        if (!alreadyInTransaction) {
          _db.execute('COMMIT');
        }
        return;
      }

      final postingSeq = _nextPostingSeq(receipt.event.workspaceId);
      final persistedPayload = Map<String, Object?>.from(commandPayload);
      final booking = _tx14BookingForReceipt(
        receipt,
        commandPayload,
        ensureAccounts,
      );
      if (booking != null) {
        persistedPayload['tx14Booking'] = booking;
      }
      _db.execute(
        '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json, sync_status,
          posting_seq
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
        [
          receipt.event.eventId,
          receipt.event.workspaceId,
          receipt.event.idempotencyKey,
          receipt.event.payloadFingerprint,
          receipt.event.economicType.name,
          receipt.event.effectiveAt.toUtc().toIso8601String(),
          receipt.event.createdAt.toUtc().toIso8601String(),
          receipt.event.actorId,
          jsonEncode(persistedPayload),
          syncStatus,
          postingSeq,
        ],
      );

      for (final j in receipt.journals) {
        _db.execute(
          '''INSERT INTO zar_acct_journals(
            journal_id, workspace_id, event_id, document_number, effective_at,
            created_at, period_id, status, policy_version, engine_version,
            actor_id, reverses_journal_id, memo
          ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)''',
          [
            j.journalId,
            j.workspaceId,
            j.eventId,
            j.documentNumber,
            j.effectiveAt.toUtc().toIso8601String(),
            j.createdAt.toUtc().toIso8601String(),
            j.periodId,
            j.status.name,
            j.policyVersion,
            engineVersion,
            j.actorId,
            j.reversesJournalId,
            j.memo,
          ],
        );
        var pos = 0;
        for (final line in j.lines) {
          _db.execute(
            '''INSERT INTO zar_acct_journal_lines(
              line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
              person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
              original_currency_code, valuation_rate, valuation_date, valuation_basis,
              source_document_id, memo, position
            ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
            [
              line.lineId,
              j.journalId,
              j.workspaceId,
              line.accountId,
              line.debitToman.toString(),
              line.creditToman.toString(),
              line.personId,
              line.cashboxId,
              line.branchId,
              line.assetIdentityKey,
              line.quantity == null ? null : jsonEncode(line.quantity!.toMap()),
              line.originalCurrencyCode,
              line.valuationRate,
              line.valuationDate?.toUtc().toIso8601String(),
              line.valuationBasis,
              line.sourceDocumentId,
              line.memo,
              pos++,
            ],
          );
        }
      }

      if (debugFailAfterJournal) {
        throw const FormatException('شبیه‌سازی شکست پس از ایجاد سند');
      }

      for (final m in receipt.movements) {
        _db.execute(
          '''INSERT INTO zar_acct_movements(
            movement_id, workspace_id, event_id, cashbox_id, asset_identity_key,
            quantity_delta, ownership, effective_at, cost_basis_ref, transfer_group_id
          ) VALUES (?,?,?,?,?,?,?,?,?,?)''',
          [
            m.movementId,
            m.workspaceId,
            m.eventId,
            m.cashboxId,
            m.assetIdentity.key,
            m.quantityDelta,
            m.ownership.name,
            m.effectiveAt.toUtc().toIso8601String(),
            m.costBasisRef,
            m.transferGroupId,
          ],
        );
      }

      for (final o in receipt.obligationsCreated) {
        _upsertObligation(o);
        final original = ZarExactDecimal.parse(o.originalQuantity);
        final after = ZarExactDecimal.parse(o.remainingQuantity);
        final fulfilled = original.add(
          ZarExactDecimal.parseSigned('-${after.toString()}'),
        );
        final reverseRestore = fulfilled.unscaled < BigInt.zero;
        if (fulfilled.unscaled > BigInt.zero || reverseRestore) {
          final quantity = reverseRestore
              ? after.add(
                  ZarExactDecimal.parseSigned('-${original.toString()}'),
                )
              : fulfilled;
          _db.execute(
            '''INSERT INTO zar_acct_obligation_fulfilments(
              fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
            ) VALUES (?,?,?,?,?,?,?)''',
            [
              zarNewId('ful'),
              o.obligationId,
              o.workspaceId,
              receipt.event.eventId,
              quantity.toString(),
              receipt.event.effectiveAt.toUtc().toIso8601String(),
              jsonEncode({
                'before': original.toString(),
                'after': after.toString(),
              }),
            ],
          );
        }
      }
      for (final o in receipt.obligationsUpdated) {
        final prior = _db.select(
          'SELECT remaining_quantity FROM zar_acct_obligations WHERE obligation_id = ?',
          [o.obligationId],
        );
        final before = prior.isEmpty
            ? ZarExactDecimal.parse(o.originalQuantity)
            : ZarExactDecimal.parse(
                prior.first['remaining_quantity'] as String,
              );
        final after = ZarExactDecimal.parse(o.remainingQuantity);
        final fulfilled = before.add(
          ZarExactDecimal.parseSigned('-${after.toString()}'),
        );
        _upsertObligation(o);
        final reverseRestore = fulfilled.unscaled < BigInt.zero;
        if (fulfilled.unscaled > BigInt.zero || reverseRestore) {
          final quantity = reverseRestore
              ? after.add(ZarExactDecimal.parseSigned('-${before.toString()}'))
              : fulfilled;
          _db.execute(
            '''INSERT INTO zar_acct_obligation_fulfilments(
              fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
            ) VALUES (?,?,?,?,?,?,?)''',
            [
              zarNewId('ful'),
              o.obligationId,
              o.workspaceId,
              receipt.event.eventId,
              quantity.toString(),
              receipt.event.effectiveAt.toUtc().toIso8601String(),
              jsonEncode({
                'before': before.toString(),
                'after': after.toString(),
              }),
            ],
          );
        }
      }

      for (final layer in receipt.costLayersUpserted) {
        _db.execute(
          '''INSERT OR REPLACE INTO zar_acct_cost_basis(
            basis_id, workspace_id, asset_identity_key, quantity,
            unit_cost_toman, method, payload_json
          ) VALUES (?,?,?,?,?,?,?)''',
          [
            layer.layerId,
            layer.workspaceId,
            layer.assetIdentityKey,
            layer.remainingQuantity,
            layer.unitCostToman.toString(),
            layer.method,
            jsonEncode(layer.toMap()),
          ],
        );
      }

      final receiptId = zarNewId('rcpt');
      _db.execute(
        '''INSERT INTO zar_acct_receipts(
          receipt_id, workspace_id, event_id, idempotency_key, payload_fingerprint,
          posted_at, replayed, payload_json
        ) VALUES (?,?,?,?,?,?,?,?)''',
        [
          receiptId,
          receipt.event.workspaceId,
          receipt.event.eventId,
          receipt.event.idempotencyKey,
          receipt.event.payloadFingerprint,
          receipt.postedAt.toUtc().toIso8601String(),
          receipt.replayed ? 1 : 0,
          jsonEncode({
            'eventId': receipt.event.eventId,
            'journalIds': receipt.journals.map((j) => j.journalId).toList(),
          }),
        ],
      );

      _db.execute(
        '''INSERT INTO zar_acct_audits(
          audit_id, workspace_id, event_id, actor_id, action, at, detail
        ) VALUES (?,?,?,?,?,?,?)''',
        [
          zarNewId('aud'),
          receipt.event.workspaceId,
          receipt.event.eventId,
          receipt.event.actorId,
          'post',
          receipt.postedAt.toUtc().toIso8601String(),
          receipt.event.economicType.name,
        ],
      );

      _assertDurableTx16Lineage(receipt.event.workspaceId);

      if (!alreadyInTransaction) {
        _db.execute('COMMIT');
      }
    } catch (e) {
      if (!alreadyInTransaction) {
        _db.execute('ROLLBACK');
      }
      rethrow;
    }
  }

  void _upsertObligation(ZarTradeObligation o) {
    _db.execute(
      '''INSERT OR REPLACE INTO zar_acct_obligations(
        obligation_id, workspace_id, event_id, person_id, direction,
        asset_identity_key, opened_quantity, remaining_quantity, opened_at,
        is_open, payload_json
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
      [
        o.obligationId,
        o.workspaceId,
        o.eventId,
        o.personId,
        o.direction.name,
        o.assetIdentity.key,
        o.originalQuantity,
        o.remainingQuantity,
        o.openedAt.toUtc().toIso8601String(),
        o.isOpen ? 1 : 0,
        jsonEncode(o.toMap()),
      ],
    );
  }

  void _upsertAccount(ZarAccount a) {
    _db.execute(
      '''INSERT OR REPLACE INTO zar_acct_accounts(
        account_id, workspace_id, code, name, account_type, parent_account_id,
        normal_balance, control_account, system_role, posting_allowed, active
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
      [
        a.accountId,
        a.workspaceId,
        a.code,
        a.name,
        a.accountType.name,
        a.parentAccountId,
        a.normalBalance.name,
        a.controlAccount ? 1 : 0,
        a.systemRole,
        a.postingAllowed ? 1 : 0,
        a.active ? 1 : 0,
      ],
    );
  }

  void bootstrapAccounts(Iterable<ZarAccount> accounts) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final a in accounts) {
        _upsertAccount(a);
      }
      _db.execute('COMMIT');
    } catch (e) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void upsertPolicy(ZarAccountingPolicy policy, {required String workspaceId}) {
    _db.execute(
      'INSERT OR REPLACE INTO zar_acct_policies(workspace_id, version, payload_json) VALUES (?,?,?)',
      [workspaceId, policy.version, jsonEncode(policy.toMap())],
    );
  }

  void upsertPeriod(ZarAccountingOpenPeriod period) {
    _db.execute(
      'INSERT OR REPLACE INTO zar_acct_periods(period_id, workspace_id, label, starts_at, ends_at, locked) VALUES (?,?,?,?,?,?)',
      [
        period.periodId,
        period.workspaceId,
        period.label,
        period.startsAt.toUtc().toIso8601String(),
        period.endsAt.toUtc().toIso8601String(),
        period.locked ? 1 : 0,
      ],
    );
  }

  BigInt accountBalanceToman({
    required String workspaceId,
    required String accountId,
    required ZarNormalBalance normal,
    DateTime? asOf,
  }) {
    final rows = _db.select(
      '''
SELECT l.debit_toman, l.credit_toman, j.effective_at
FROM zar_acct_journal_lines l
JOIN zar_acct_journals j ON j.journal_id = l.journal_id
WHERE l.workspace_id = ? AND l.account_id = ? AND j.status = 'posted'
''',
      [workspaceId, accountId],
    );
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final row in rows) {
      final eff = DateTime.parse(row['effective_at'] as String).toUtc();
      if (asOf != null && eff.isAfter(asOf)) continue;
      debit += BigInt.parse(row['debit_toman'] as String);
      credit += BigInt.parse(row['credit_toman'] as String);
    }
    return normal == ZarNormalBalance.debit ? debit - credit : credit - debit;
  }

  String cashboxQuantity({
    required String workspaceId,
    required String cashboxId,
    required String assetIdentityKey,
  }) {
    final rows = _db.select(
      '''
SELECT quantity_delta FROM zar_acct_movements
WHERE workspace_id = ? AND cashbox_id = ? AND asset_identity_key = ?
''',
      [workspaceId, cashboxId, assetIdentityKey],
    );
    var sum = ZarExactDecimal.parse('0');
    for (final row in rows) {
      sum = sum.add(
        ZarExactDecimal.parseSigned(row['quantity_delta'] as String),
      );
    }
    return sum.toString();
  }

  BigInt personReceivableToman(String workspaceId, String personId) {
    final rows = _db.select(
      '''
SELECT remaining_quantity FROM zar_acct_obligations
WHERE workspace_id = ? AND person_id = ? AND direction = 'receive'
  AND asset_identity_key = 'currency:TOMAN'
''',
      [workspaceId, personId],
    );
    var total = BigInt.zero;
    for (final row in rows) {
      total += BigInt.parse(row['remaining_quantity'] as String);
    }
    return total;
  }

  int journalCount(String workspaceId) {
    final rows = _db.select(
      'SELECT COUNT(*) AS c FROM zar_acct_journals WHERE workspace_id = ?',
      [workspaceId],
    );
    return rows.first['c'] as int;
  }

  int eventCount(String workspaceId) {
    final rows = _db.select(
      'SELECT COUNT(*) AS c FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    return rows.first['c'] as int;
  }

  /// Workspace financial backup. User prefs / credentials / permissions excluded.
  Map<String, Object?> exportBackup(
    String workspaceId, {
    bool includeUserPrefs = false,
  }) {
    Map<String, List<Map<String, Object?>>> dump(String sql) {
      final rows = _db.select(sql, [workspaceId]);
      return {
        'rows': [
          for (final r in rows) {for (final k in r.keys) k: r[k]},
        ],
      };
    }

    final out = <String, Object?>{
      'schemaVersion': schemaVersion,
      'workspaceId': workspaceId,
      'kind': 'workspace-financial',
      'policies': dump(
        'SELECT * FROM zar_acct_policies WHERE workspace_id = ?',
      ),
      'periods': dump('SELECT * FROM zar_acct_periods WHERE workspace_id = ?'),
      'accounts': dump(
        'SELECT * FROM zar_acct_accounts WHERE workspace_id = ?',
      ),
      'events': dump('SELECT * FROM zar_acct_events WHERE workspace_id = ?'),
      'journals': dump(
        'SELECT * FROM zar_acct_journals WHERE workspace_id = ?',
      ),
      'lines': dump(
        'SELECT * FROM zar_acct_journal_lines WHERE workspace_id = ?',
      ),
      'movements': dump(
        'SELECT * FROM zar_acct_movements WHERE workspace_id = ?',
      ),
      'obligations': dump(
        'SELECT * FROM zar_acct_obligations WHERE workspace_id = ?',
      ),
      'fulfilments': dump(
        'SELECT * FROM zar_acct_obligation_fulfilments WHERE workspace_id = ?',
      ),
      'receipts': dump(
        'SELECT * FROM zar_acct_receipts WHERE workspace_id = ?',
      ),
      'audits': dump('SELECT * FROM zar_acct_audits WHERE workspace_id = ?'),
      'costBasis': dump(
        'SELECT * FROM zar_acct_cost_basis WHERE workspace_id = ?',
      ),
      'industry': dump(
        'SELECT * FROM zar_acct_industry_config WHERE workspace_id = ?',
      ),
      'marketRates': dump(
        'SELECT * FROM zar_acct_market_rates WHERE workspace_id = ?',
      ),
      // E2-C1 non-financial provenance overlay (not journals/events).
      'meltedLots': dump(
        'SELECT * FROM zar_acct_melted_lots WHERE workspace_id = ?',
      ),
      'meltedAssays': dump(
        'SELECT * FROM zar_acct_melted_assays WHERE workspace_id = ?',
      ),
      // E2-C3 movement-bound remaining (derived from these rows; not a stock ledger).
      'meltedLotBindings': dump(
        'SELECT * FROM zar_acct_melted_lot_bindings WHERE workspace_id = ?',
      ),
      // Backup key must not contain "authorization"; V11 codec scrubs that substring.
      'c4LabPermit': dump(
        'SELECT * FROM zar_acct_c4_lab_authorization WHERE workspace_id = ?',
      ),
      'c4PolicyProvenance': dump(
        'SELECT * FROM zar_acct_c4_policy_provenance WHERE workspace_id = ?',
      ),
      'mgoldCatalog': dump(
        'SELECT * FROM zar_acct_mgold_catalog WHERE workspace_id = ?',
      ),
      'mgoldPricingSnapshots': dump(
        'SELECT * FROM zar_acct_mgold_pricing_snapshots WHERE workspace_id = ?',
      ),
      'stocktakeObservations': dump(
        'SELECT * FROM zar_acct_stocktake_observations WHERE workspace_id = ?',
      ),
    };
    if (includeUserPrefs) {
      out['userPrefs'] = dump(
        'SELECT * FROM zar_acct_user_prefs WHERE workspace_id = ?',
      );
    }
    // When unified with Drift, include operational + sync blocks (same file).
    if (local != null) {
      List<Map<String, Object?>> dumpOps(String sql) {
        final rows = _db.select(sql);
        return [
          for (final r in rows) {for (final k in r.keys) k: r[k]},
        ];
      }

      out['ops'] = {
        'people': dumpOps('SELECT * FROM zar_people'),
        'cashboxes': dumpOps('SELECT * FROM zar_cashboxes'),
        'coinTypes': dumpOps('SELECT * FROM zar_coin_types'),
        'currencyTypes': dumpOps('SELECT * FROM zar_currency_types'),
        'deals': dumpOps('SELECT * FROM zar_deals'),
        'settlements': dumpOps('SELECT * FROM zar_settlements'),
        // Child coin-line tables — must round-trip with parent deals/settlements.
        'dealCoinLines': dumpOps('SELECT * FROM zar_deal_coin_lines'),
        'settlementCoinLines': dumpOps(
          'SELECT * FROM zar_settlement_coin_lines',
        ),
        'paymentAllocations': dumpOps('SELECT * FROM zar_payment_allocations'),
        'cashEntries': dumpOps('SELECT * FROM zar_cash_entries'),
        'reminderRules': dumpOps('SELECT * FROM zar_reminder_rules'),
        // pending + parked + rejected/conflict payloads live here
        'syncOutbox': dumpOps('SELECT * FROM zar_sync_outbox_entries'),
      };
    }
    return out;
  }

  /// Restores backup into authorized [targetWorkspaceId] (not trusted from file alone).
  void restoreBackup(
    Map<String, Object?> backup, {
    required String targetWorkspaceId,
    bool restoreUserPrefs = false,
  }) {
    final version = backup['schemaVersion'];
    final fileWs = backup['workspaceId'] as String?;
    final versionOk =
        version == schemaVersion ||
        version == 2 ||
        version == 3 ||
        version == 4 ||
        version == 5 ||
        version == 6 ||
        version == 7 ||
        version == 8 ||
        version == 9;
    if (!versionOk ||
        fileWs == null ||
        fileWs.isEmpty ||
        targetWorkspaceId.trim().isEmpty) {
      throw const FormatException('نسخه یا فضای کاری بک‌آپ نامعتبر است.');
    }
    if (fileWs != targetWorkspaceId) {
      throw const FormatException(
        'بک‌آپ متعلق به فضای کاری دیگری است؛ restore رد شد.',
      );
    }
    _validateBackupJournals(backup, workspaceId: targetWorkspaceId);
    _validateFxInventoryAgainstCostLayers(
      backup,
      workspaceId: targetWorkspaceId,
    );
    _assertTx16SnapshotIntegrity(backup, workspaceId: targetWorkspaceId);
    _validateCoinInventoryAgainstCostLayers(
      backup,
      workspaceId: targetWorkspaceId,
    );
    _validateSilverInventoryAgainstCostLayers(
      backup,
      workspaceId: targetWorkspaceId,
    );
    _validateSilverCarryingAgainstGl(backup, workspaceId: targetWorkspaceId);
    _validateJewelryInventoryAgainstCostLayers(
      backup,
      workspaceId: targetWorkspaceId,
    );
    _validateJewelryCarryingAgainstGl(backup, workspaceId: targetWorkspaceId);
    _validateMeltedBackupBlocks(
      backup,
      workspaceId: targetWorkspaceId,
      schemaVersion: version,
    );
    _validateC4BackupBlocks(
      backup,
      workspaceId: targetWorkspaceId,
      schemaVersion: version,
      requireTrustedLabFixture: true,
      trustedLabFixture: disposableC4LabFixture && hasC4LabFixtureSeal,
    );
    _validateStocktakeBackupBlocks(
      backup,
      workspaceId: targetWorkspaceId,
      schemaVersion: version,
    );

    _db.execute('BEGIN IMMEDIATE');
    try {
      _restoreBackupInOpenTxn(
        backup,
        targetWorkspaceId: targetWorkspaceId,
        restoreUserPrefs: restoreUserPrefs,
        restoreC4LabPermitAuthority: false,
      );
      validateDurableMeltedBindings(targetWorkspaceId);
      _validateDurableJewelryInventoryCostAndGl(targetWorkspaceId);
      _validateDurableE2hInstruments(targetWorkspaceId);
      _assertDurableTx14Lineage(targetWorkspaceId);
      _assertDurableTx16Lineage(targetWorkspaceId);
      // Pending outbox policy: acknowledged receipts stay acknowledged;
      // pending events remain pending and must not auto-repost.
      _db.execute('COMMIT');
    } catch (e) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Caller must already be inside an open write transaction.
  void _restoreBackupInOpenTxn(
    Map<String, Object?> backup, {
    required String targetWorkspaceId,
    bool restoreUserPrefs = false,
    bool restoreC4LabPermitAuthority = false,
  }) {
    // Account ids are not workspace-prefixed (acct-1400, …). Stale rows from
    // another local workspace id (e.g. preview-business) can still FK-reference
    // those account ids and block DELETE … zar_acct_accounts for the target.
    _db.execute(
      '''
DELETE FROM zar_acct_journal_lines
WHERE account_id IN (
  SELECT account_id FROM zar_acct_accounts WHERE workspace_id = ?
)
''',
      [targetWorkspaceId],
    );

    for (final table in [
      'zar_acct_obligation_fulfilments',
      'zar_acct_journal_lines',
      'zar_acct_journals',
      'zar_acct_movements',
      'zar_acct_receipts',
      'zar_acct_audits',
      'zar_acct_obligations',
      'zar_acct_events',
      'zar_acct_cost_basis',
      'zar_acct_accounts',
      'zar_acct_periods',
      'zar_acct_policies',
      'zar_acct_industry_config',
      'zar_acct_market_rates',
      'zar_acct_c4_policy_provenance',
      'zar_acct_c4_lab_authorization',
      'zar_acct_melted_lot_bindings',
      'zar_acct_melted_assays',
      'zar_acct_melted_lots',
      if (backup.containsKey('mgoldCatalog')) 'zar_acct_mgold_catalog',
      if (backup.containsKey('mgoldPricingSnapshots'))
        'zar_acct_mgold_pricing_snapshots',
      'zar_acct_stocktake_observations',
      if (restoreUserPrefs) 'zar_acct_user_prefs',
    ]) {
      _db.execute('DELETE FROM $table WHERE workspace_id = ?', [
        targetWorkspaceId,
      ]);
    }

    void insertRows(String table, List cols, String key) {
      final block = backup[key] as Map?;
      final rows = (block?['rows'] as List?) ?? const [];
      for (final raw in rows) {
        final row = Map<String, Object?>.from(raw as Map);
        final placeholders = List.filled(cols.length, '?').join(',');
        _db.execute(
          'INSERT INTO $table (${cols.join(',')}) VALUES ($placeholders)',
          [for (final c in cols) row[c]],
        );
      }
    }

    insertRows('zar_acct_policies', [
      'workspace_id',
      'version',
      'payload_json',
    ], 'policies');
    insertRows('zar_acct_periods', [
      'period_id',
      'workspace_id',
      'label',
      'starts_at',
      'ends_at',
      'locked',
    ], 'periods');
    insertRows('zar_acct_accounts', [
      'account_id',
      'workspace_id',
      'code',
      'name',
      'account_type',
      'parent_account_id',
      'normal_balance',
      'control_account',
      'system_role',
      'posting_allowed',
      'active',
    ], 'accounts');
    _insertBackupEventRows(
      ((backup['events'] as Map?)?['rows'] as List?) ?? const [],
      requirePostingSeq: _backupHasC4Payload(backup),
    );
    final journalCols = [
      'journal_id',
      'workspace_id',
      'event_id',
      'document_number',
      'effective_at',
      'created_at',
      'period_id',
      'status',
      'policy_version',
      'engine_version',
      'actor_id',
      'reverses_journal_id',
      'memo',
    ];
    final pendingJournals = [
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        Map<String, Object?>.from(raw as Map),
    ];
    final insertedJournals = <String>{};
    while (pendingJournals.isNotEmpty) {
      final ready = pendingJournals.where((row) {
        final target = row['reverses_journal_id'];
        return target == null ||
            target == '' ||
            insertedJournals.contains(target);
      }).toList();
      if (ready.isEmpty) {
        throw StateError('journal reversal target missing from snapshot');
      }
      for (final row in ready) {
        final placeholders = List.filled(journalCols.length, '?').join(',');
        _db.execute(
          'INSERT INTO zar_acct_journals (${journalCols.join(',')}) VALUES ($placeholders)',
          [for (final c in journalCols) row[c]],
        );
        final id = row['journal_id'];
        if (id is String && id.isNotEmpty) insertedJournals.add(id);
        pendingJournals.remove(row);
      }
    }
    insertRows('zar_acct_journal_lines', [
      'line_id',
      'journal_id',
      'workspace_id',
      'account_id',
      'debit_toman',
      'credit_toman',
      'person_id',
      'cashbox_id',
      'branch_id',
      'asset_identity_key',
      'quantity_json',
      'original_currency_code',
      'valuation_rate',
      'valuation_date',
      'valuation_basis',
      'source_document_id',
      'memo',
      'position',
    ], 'lines');
    insertRows('zar_acct_movements', [
      'movement_id',
      'workspace_id',
      'event_id',
      'cashbox_id',
      'asset_identity_key',
      'quantity_delta',
      'ownership',
      'effective_at',
      'cost_basis_ref',
      'transfer_group_id',
    ], 'movements');
    insertRows('zar_acct_obligations', [
      'obligation_id',
      'workspace_id',
      'event_id',
      'person_id',
      'direction',
      'asset_identity_key',
      'opened_quantity',
      'remaining_quantity',
      'opened_at',
      'is_open',
      'payload_json',
    ], 'obligations');
    insertRows('zar_acct_obligation_fulfilments', [
      'fulfilment_id',
      'obligation_id',
      'workspace_id',
      'event_id',
      'quantity',
      'at',
      'payload_json',
    ], 'fulfilments');
    insertRows('zar_acct_receipts', [
      'receipt_id',
      'workspace_id',
      'event_id',
      'idempotency_key',
      'payload_fingerprint',
      'posted_at',
      'replayed',
      'payload_json',
    ], 'receipts');
    insertRows('zar_acct_audits', [
      'audit_id',
      'workspace_id',
      'event_id',
      'actor_id',
      'action',
      'at',
      'detail',
    ], 'audits');
    insertRows('zar_acct_cost_basis', [
      'basis_id',
      'workspace_id',
      'asset_identity_key',
      'quantity',
      'unit_cost_toman',
      'method',
      'payload_json',
    ], 'costBasis');
    insertRows('zar_acct_industry_config', [
      'workspace_id',
      'payload_json',
      'updated_at',
    ], 'industry');
    insertRows('zar_acct_market_rates', [
      'quote_id',
      'workspace_id',
      'asset_identity_key',
      'unit_price_toman',
      'quoted_at',
      'source_kind',
      'fineness',
      'unit_label',
      'source_label',
      'actor_id',
      'direction',
    ], 'marketRates');
    insertRows('zar_acct_melted_lots', [
      'workspace_id',
      'lot_id',
      'payload_json',
      'created_at',
      'actor_id',
    ], 'meltedLots');
    insertRows('zar_acct_stocktake_observations', [
      'observation_id',
      'workspace_id',
      'cashbox_id',
      'asset_identity_key',
      'unit',
      'ownership',
      'cutoff_at',
      'book_quantity',
      'observed_quantity',
      'difference',
      'reason',
      'actor_id',
      'permission',
      'recorded_at',
      'idempotency_key',
      'payload_fingerprint',
      'lineage',
      'sync_status',
      'effect_scope',
      'capture_basis_json',
      'authority_seal',
    ], 'stocktakeObservations');
    insertRows('zar_acct_melted_assays', [
      'workspace_id',
      'assay_id',
      'lot_id',
      'payload_json',
      'recorded_at',
      'actor_id',
      'content_fingerprint',
    ], 'meltedAssays');
    insertRows('zar_acct_melted_lot_bindings', [
      'workspace_id',
      'binding_id',
      'lot_id',
      'event_id',
      'movement_id',
      'economic_asset_key',
      'cashbox_id',
      'ownership',
      'quantity_grams',
      'kind',
      'bound_at',
      'actor_id',
    ], 'meltedLotBindings');
    // C4-R1: imported permit rows never grant writer authority. Only an
    // independently authorized trusted fixture session may write the permit.
    if (restoreC4LabPermitAuthority && backup.containsKey('c4LabPermit')) {
      insertRows('zar_acct_c4_lab_authorization', [
        'workspace_id',
        'lab_workspace_id',
        'policy_id',
        'policy_version',
        'authorized_at',
        'disposable',
      ], 'c4LabPermit');
    }
    if (backup.containsKey('c4PolicyProvenance')) {
      insertRows('zar_acct_c4_policy_provenance', [
        'workspace_id',
        'event_id',
        'policy_id',
        'policy_version',
        'kind',
        'source_lot_id',
        'dest_lot_id',
        'source_asset_key',
        'dest_asset_key',
        'source_alloy_grams',
        'dest_alloy_grams',
        'allocated_carrying_toman',
        'source_qty_after',
        'source_carrying_after',
        'dest_qty_after',
        'dest_carrying_after',
        'actor_id',
        'recorded_at',
        'original_event_id',
        'reversed_by_event_id',
      ], 'c4PolicyProvenance');
    }
    if (backup.containsKey('mgoldCatalog')) {
      insertRows('zar_acct_mgold_catalog', [
        'workspace_id',
        'identity_key',
        'payload_json',
        'sealed_at',
        'actor_id',
      ], 'mgoldCatalog');
    }
    if (backup.containsKey('mgoldPricingSnapshots')) {
      insertRows('zar_acct_mgold_pricing_snapshots', [
        'workspace_id',
        'snapshot_id',
        'identity_key',
        'payload_json',
        'content_fingerprint',
        'captured_at',
        'actor_id',
      ], 'mgoldPricingSnapshots');
    }
    if (restoreUserPrefs) {
      insertRows('zar_acct_user_prefs', [
        'workspace_id',
        'user_id',
        'payload_json',
        'updated_at',
      ], 'userPrefs');
    }

    // Unified ops restore (same SQLite file) — atomic with accounting.
    final ops = backup['ops'] as Map?;
    if (ops != null && local != null) {
      void wipe(String table) {
        _db.execute('DELETE FROM $table');
      }

      void putAll(String table, List<String> cols, String key) {
        final rows = (ops[key] as List?) ?? const [];
        for (final raw in rows) {
          final row = Map<String, Object?>.from(raw as Map);
          final ph = List.filled(cols.length, '?').join(',');
          _db.execute('INSERT INTO $table (${cols.join(',')}) VALUES ($ph)', [
            for (final c in cols) row[c],
          ]);
        }
      }

      wipe('zar_payment_allocations');
      wipe('zar_reminder_rules');
      wipe('zar_deal_coin_lines');
      wipe('zar_settlement_coin_lines');
      wipe('zar_deals');
      wipe('zar_settlements');
      wipe('zar_cash_entries');
      wipe('zar_sync_outbox_entries');
      wipe('zar_people');
      wipe('zar_cashboxes');
      wipe('zar_coin_types');
      wipe('zar_currency_types');
      putAll('zar_people', [
        'id',
        'display_name',
        'phone',
        'note',
        'archived',
        'created_at_micros',
        'updated_at_micros',
        'created_by',
      ], 'people');
      putAll('zar_cashboxes', [
        'id',
        'name',
        'archived',
        'created_at_micros',
        'updated_at_micros',
        'created_by',
      ], 'cashboxes');
      for (final entry in {
        'coinTypes': 'zar_coin_types',
        'currencyTypes': 'zar_currency_types',
        'deals': 'zar_deals',
        'settlements': 'zar_settlements',
        // After parents — FK cascade targets.
        'dealCoinLines': 'zar_deal_coin_lines',
        'settlementCoinLines': 'zar_settlement_coin_lines',
        'paymentAllocations': 'zar_payment_allocations',
        'cashEntries': 'zar_cash_entries',
        'reminderRules': 'zar_reminder_rules',
        'syncOutbox': 'zar_sync_outbox_entries',
      }.entries) {
        final rows = (ops[entry.key] as List?) ?? const [];
        for (final raw in rows) {
          final row = Map<String, Object?>.from(raw as Map);
          final cols = row.keys.toList();
          if (cols.isEmpty) continue;
          final ph = List.filled(cols.length, '?').join(',');
          _db.execute(
            'INSERT INTO ${entry.value} (${cols.join(',')}) VALUES ($ph)',
            [for (final c in cols) row[c]],
          );
        }
      }
    } else if (ops != null && local == null) {
      throw const FormatException(
        'بک‌آپ ops دارد ولی اتصال یکپارچه Drift موجود نیست؛ restore ناقص رد شد.',
      );
    }
  }

  void _validateBackupJournals(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    for (final key in [
      'accounts',
      'events',
      'journals',
      'lines',
      'obligations',
      'receipts',
    ]) {
      if (backup[key] == null) {
        throw FormatException('بک‌آپ ناقص است: بلوک $key');
      }
    }
    final accounts =
        ((backup['accounts'] as Map?)?['rows'] as List?) ?? const [];
    final accountIds = <String>{};
    for (final raw in accounts) {
      final a = Map<String, Object?>.from(raw as Map);
      if (a['workspace_id'] != workspaceId) {
        throw const FormatException('حساب خارج از فضای کاری در بک‌آپ');
      }
      accountIds.add(a['account_id'] as String);
    }
    final journals =
        ((backup['journals'] as Map?)?['rows'] as List?) ?? const [];
    final lines = ((backup['lines'] as Map?)?['rows'] as List?) ?? const [];
    final byJournal = <String, List<Map<String, Object?>>>{};
    for (final raw in lines) {
      final row = Map<String, Object?>.from(raw as Map);
      if (row['workspace_id'] != workspaceId) {
        throw const FormatException('سطر سند خارج از فضای کاری');
      }
      final aid = row['account_id'] as String?;
      if (aid == null || !accountIds.contains(aid)) {
        throw FormatException('ارجاع حساب نامعتبر در بک‌آپ: $aid');
      }
      final d = BigInt.parse(row['debit_toman'] as String);
      final c = BigInt.parse(row['credit_toman'] as String);
      if (d < BigInt.zero || c < BigInt.zero) {
        throw const FormatException('مبلغ منفی در سطر بک‌آپ');
      }
      if ((d > BigInt.zero && c > BigInt.zero) ||
          (d == BigInt.zero && c == BigInt.zero)) {
        throw const FormatException('سطر باید بدهکار XOR بستانکار باشد');
      }
      final jid = row['journal_id'] as String;
      byJournal.putIfAbsent(jid, () => []).add(row);
    }
    for (final raw in journals) {
      final j = Map<String, Object?>.from(raw as Map);
      if (j['workspace_id'] != workspaceId) {
        throw const FormatException('سند خارج از فضای کاری');
      }
      final jid = j['journal_id'] as String;
      final jl = byJournal[jid] ?? const [];
      if (jl.isEmpty) {
        throw FormatException('سند بدون سطر: $jid');
      }
      var d = BigInt.zero;
      var c = BigInt.zero;
      for (final line in jl) {
        d += BigInt.parse(line['debit_toman'] as String);
        c += BigInt.parse(line['credit_toman'] as String);
      }
      if (d != c || d == BigInt.zero) {
        throw FormatException('بک‌آپ سند نامتوازن یا صفر دارد: $jid');
      }
    }
    final events = ((backup['events'] as Map?)?['rows'] as List?) ?? const [];
    final keys = <String>{};
    for (final raw in events) {
      final e = Map<String, Object?>.from(raw as Map);
      if (e['workspace_id'] != workspaceId) {
        throw const FormatException('رویداد خارج از فضای کاری');
      }
      final k = '${e['workspace_id']}|${e['idempotency_key']}';
      if (!keys.add(k)) {
        throw const FormatException('کلید رویداد تکراری در بک‌آپ');
      }
    }
    final eventIds = <String>{
      for (final raw in events)
        Map<String, Object?>.from(raw as Map)['event_id'] as String,
    };
    final journalIds = <String>{
      for (final raw in journals)
        Map<String, Object?>.from(raw as Map)['journal_id'] as String,
    };
    for (final raw in journals) {
      final j = Map<String, Object?>.from(raw as Map);
      final eid = j['event_id'] as String?;
      if (eid == null || !eventIds.contains(eid)) {
        throw FormatException('سند با رویداد یتیم: ${j['journal_id']}');
      }
    }
    for (final jid in byJournal.keys) {
      if (!journalIds.contains(jid)) {
        throw FormatException('سطر سند یتیم: $jid');
      }
    }
    final obligations =
        ((backup['obligations'] as Map?)?['rows'] as List?) ?? const [];
    final obligationIds = <String>{};
    for (final raw in obligations) {
      final o = Map<String, Object?>.from(raw as Map);
      if (o['workspace_id'] != workspaceId) {
        throw const FormatException('تعهد خارج از فضای کاری');
      }
      final eid = o['event_id'] as String?;
      if (eid == null || !eventIds.contains(eid)) {
        throw FormatException('تعهد با رویداد یتیم: ${o['obligation_id']}');
      }
      obligationIds.add(o['obligation_id'] as String);
      final assetKey = o['asset_identity_key'] as String? ?? '';
      final openedRaw = o['opened_quantity'] as String;
      final remRaw = o['remaining_quantity'] as String;
      if (assetKey == 'currency:TOMAN' || assetKey == 'currency:IRR') {
        final opened = BigInt.parse(openedRaw);
        final rem = BigInt.parse(remRaw);
        if (opened < BigInt.zero || rem < BigInt.zero || rem > opened) {
          throw const FormatException('مقدار تعهد ارزی در بک‌آپ نامعتبر است');
        }
      } else if (assetKey.startsWith('currency:')) {
        // Native FX quantities are exact decimals at trusted minor-unit scale.
        final opened = ZarExactDecimal.parse(openedRaw);
        final rem = ZarExactDecimal.parse(remRaw);
        if (opened.unscaled < BigInt.zero || rem.unscaled < BigInt.zero) {
          throw const FormatException('مقدار تعهد ارزی در بک‌آپ نامعتبر است');
        }
        final remainingHeadroom = opened.add(
          ZarExactDecimal.parseSigned('-${rem.toString()}'),
        );
        if (remainingHeadroom.unscaled < BigInt.zero) {
          throw const FormatException(
            'باقیمانده تعهد ارزی بیش از مقدار افتتاح است',
          );
        }
      } else {
        // Gold/silver weights: ExactDecimal, never BigInt.parse.
        final opened = ZarExactDecimal.parse(openedRaw);
        final rem = ZarExactDecimal.parse(remRaw);
        if (opened.unscaled < BigInt.zero || rem.unscaled < BigInt.zero) {
          throw const FormatException('مقدار تعهد وزنی منفی در بک‌آپ');
        }
        final remainingHeadroom = opened.add(
          ZarExactDecimal.parseSigned('-${rem.toString()}'),
        );
        if (remainingHeadroom.unscaled < BigInt.zero) {
          throw const FormatException(
            'باقیمانده تعهد وزنی بیش از مقدار افتتاح است',
          );
        }
      }
    }
    final fulfilments =
        ((backup['fulfilments'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in fulfilments) {
      final f = Map<String, Object?>.from(raw as Map);
      if (f['workspace_id'] != workspaceId) {
        throw const FormatException('ایفا خارج از فضای کاری');
      }
      final oid = f['obligation_id'] as String?;
      final eid = f['event_id'] as String?;
      if (oid == null || !obligationIds.contains(oid)) {
        throw FormatException('ایفا با تعهد یتیم: $oid');
      }
      if (eid == null || !eventIds.contains(eid)) {
        throw FormatException('ایفا با رویداد یتیم: $eid');
      }
      final qty = f['quantity'] as String?;
      if (qty == null || qty.isEmpty) {
        throw const FormatException('مقدار ایفا نامعتبر است');
      }
      // Accept toman integers or ExactDecimal weights.
      if (RegExp(r'^(0|[1-9]\d*)$').hasMatch(qty)) {
        if (BigInt.parse(qty) <= BigInt.zero) {
          throw const FormatException('مقدار ایفا باید مثبت باشد');
        }
      } else {
        final d = ZarExactDecimal.parse(qty);
        if (d.unscaled <= BigInt.zero) {
          throw const FormatException('مقدار ایفا وزنی باید مثبت باشد');
        }
      }
    }
  }

  /// Native FX owned quantity must match the independent cost-layer remainder.
  /// A snapshot that rewrites a currency movement without the matching layer
  /// is malformed and must not replace durable state.
  void _validateFxInventoryAgainstCostLayers(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final owned = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) {
        throw const FormatException('حرکت خارج از فضای کاری در بک‌آپ');
      }
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!key.startsWith('currency:') ||
          key == 'currency:TOMAN' ||
          key == 'currency:IRR') {
        continue;
      }
      if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
      final delta = ZarExactDecimal.parseSigned(
        '${row['quantity_delta'] ?? '0'}',
      );
      owned[key] = (owned[key] ?? ZarExactDecimal.parse('0')).add(delta);
    }
    final layers = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!key.startsWith('currency:') ||
          key == 'currency:TOMAN' ||
          key == 'currency:IRR') {
        continue;
      }
      final remaining = ZarExactDecimal.parse(
        '${row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
      if (remaining.unscaled < BigInt.zero) {
        throw FormatException('مقدار لایه بهای ارز منفی است ($key).');
      }
      final code = key.substring('currency:'.length);
      final trusted = ZarAmountParser.defaultCurrencyScales[code];
      if (trusted != null && remaining.scale > trusted) {
        throw FormatException(
          'مقیاس مقدار لایه بهای ارز با هویت $key سازگار نیست.',
        );
      }
      layers[key] = remaining;
    }
    final keys = {...owned.keys, ...layers.keys};
    for (final key in keys) {
      final qty = owned[key] ?? ZarExactDecimal.parse('0');
      final layer = layers[key] ?? ZarExactDecimal.parse('0');
      final delta = qty.add(
        ZarExactDecimal.parseSigned('-${layer.toString()}'),
      );
      if (delta.unscaled != BigInt.zero) {
        throw FormatException(
          'مانده موجودی ارزی با لایه بهای تمام‌شده هم‌خوان نیست ($key).',
        );
      }
    }
  }

  void _validateFxCarryingAgainstGl(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final carrying = <String, BigInt>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isNativeFxKey(key)) continue;
      final payload = _costPayload(row);
      carrying[key] =
          (carrying[key] ?? BigInt.zero) +
          BigInt.parse('${payload['carryingCostToman'] ?? '0'}');
    }
    var carryingSum = BigInt.zero;
    for (final value in carrying.values) {
      carryingSum += value;
    }
    final gl = _fxInventoryGlFromBackup(backup, workspaceId: workspaceId);
    if (gl == null) {
      if (carryingSum != BigInt.zero) {
        throw const FormatException(
          'شاهد دفترکل موجودی ارز در اسنپ‌شات موجود نیست.',
        );
      }
      return;
    }
    if (gl != carryingSum) {
      throw const FormatException('بهای تمام‌شده ارز با دفترکل هم‌خوان نیست.');
    }
  }

  void _validateDurableFxInventoryCostAndGl(String workspaceId) {
    final backup = exportBackup(workspaceId);
    _validateFxInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateFxCarryingAgainstGl(backup, workspaceId: workspaceId);
  }

  bool _isNativeFxKey(String key) =>
      key.startsWith('currency:') &&
      key != 'currency:TOMAN' &&
      key != 'currency:IRR';

  Map<String, Object?> _costPayload(Map<String, Object?> row) {
    final raw = row['payload_json'];
    if (raw is String && raw.trim().isNotEmpty) {
      return Map<String, Object?>.from(jsonDecode(raw) as Map);
    }
    return row;
  }

  BigInt? _fxInventoryGlFromBackup(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    String? accountId;
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' == ZarAccountSystemRole.inventoryFx) {
        accountId = '${row['account_id'] ?? ''}'.trim();
        break;
      }
    }
    accountId ??= 'acct-1300';
    final posted = <String>{
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['status'] ?? 'posted'}' == 'posted')
          '${raw['journal_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    var saw = false;
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != accountId) continue;
      final journalId = '${row['journal_id'] ?? ''}'.trim();
      if (posted.isNotEmpty && !posted.contains(journalId)) continue;
      saw = true;
      debit += BigInt.parse('${row['debit_toman'] ?? '0'}');
      credit += BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    if (!saw && debit == BigInt.zero && credit == BigInt.zero) {
      return carryingIsZeroHint(backup, workspaceId) ? BigInt.zero : null;
    }
    return debit - credit;
  }

  bool carryingIsZeroHint(Map<String, Object?> backup, String workspaceId) {
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if (!_isNativeFxKey('${row['asset_identity_key'] ?? ''}')) continue;
      final payload = _costPayload(row);
      if (BigInt.parse('${payload['carryingCostToman'] ?? '0'}') !=
          BigInt.zero) {
        return false;
      }
    }
    return true;
  }

  bool _isCoinKey(String key) => key.startsWith('coin:');

  void _validateCoinInventoryAgainstCostLayers(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final owned = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) {
        throw const FormatException('حرکت خارج از فضای کاری در بک‌آپ');
      }
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isCoinKey(key)) continue;
      final delta = ZarExactDecimal.parseSigned(
        '${row['quantity_delta'] ?? '0'}',
      );
      if (delta.scale != 0) {
        throw FormatException('تعداد سکه باید عدد صحیح باشد ($key).');
      }
      if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
      owned[key] = (owned[key] ?? ZarExactDecimal.parse('0')).add(delta);
    }
    final layers = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isCoinKey(key)) continue;
      final remaining = ZarExactDecimal.parse(
        '${row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
      if (remaining.scale != 0) {
        throw FormatException('تعداد لایه بهای سکه باید عدد صحیح باشد ($key).');
      }
      if (remaining.unscaled < BigInt.zero) {
        throw FormatException('مقدار لایه بهای سکه منفی است ($key).');
      }
      layers[key] = remaining;
    }
    final keys = {...owned.keys, ...layers.keys};
    for (final key in keys) {
      final qty = owned[key] ?? ZarExactDecimal.parse('0');
      final layer = layers[key] ?? ZarExactDecimal.parse('0');
      final delta = qty.add(
        ZarExactDecimal.parseSigned('-${layer.toString()}'),
      );
      if (delta.unscaled != BigInt.zero) {
        throw FormatException(
          'مانده موجودی سکه با لایه بهای تمام‌شده هم‌خوان نیست ($key).',
        );
      }
    }
  }

  void _validateCoinCarryingAgainstGl(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    var carryingSum = BigInt.zero;
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isCoinKey(key)) continue;
      final payload = _costPayload(row);
      carryingSum += BigInt.parse('${payload['carryingCostToman'] ?? '0'}');
    }
    final gl = _coinInventoryGlFromBackup(backup, workspaceId: workspaceId);
    if (gl == null) {
      if (carryingSum != BigInt.zero) {
        throw const FormatException(
          'شاهد دفترکل موجودی سکه در اسنپ‌شات موجود نیست.',
        );
      }
      return;
    }
    if (gl != carryingSum) {
      throw const FormatException('بهای تمام‌شده سکه با دفترکل هم‌خوان نیست.');
    }
  }

  BigInt? _coinInventoryGlFromBackup(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    String? accountId;
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' == ZarAccountSystemRole.inventoryCoin ||
          '${row['code'] ?? ''}' == '1420') {
        accountId = '${row['account_id'] ?? ''}'.trim();
        break;
      }
    }
    accountId ??= 'acct-1420';
    final posted = <String>{
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['status'] ?? 'posted'}' == 'posted')
          '${raw['journal_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    var saw = false;
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != accountId) continue;
      final journalId = '${row['journal_id'] ?? ''}'.trim();
      if (posted.isNotEmpty && !posted.contains(journalId)) continue;
      saw = true;
      debit += BigInt.parse('${row['debit_toman'] ?? '0'}');
      credit += BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    if (!saw && debit == BigInt.zero && credit == BigInt.zero) {
      return carryingSumIsZeroCoin(backup, workspaceId) ? BigInt.zero : null;
    }
    return debit - credit;
  }

  bool carryingSumIsZeroCoin(Map<String, Object?> backup, String workspaceId) {
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if (!_isCoinKey('${row['asset_identity_key'] ?? ''}')) continue;
      final payload = _costPayload(row);
      if (BigInt.parse('${payload['carryingCostToman'] ?? '0'}') !=
          BigInt.zero) {
        return false;
      }
    }
    return true;
  }

  void _validateDurableCoinInventoryCostAndGl(String workspaceId) {
    final backup = exportBackup(workspaceId);
    _validateCoinInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateCoinCarryingAgainstGl(backup, workspaceId: workspaceId);
  }

  bool _isSilverKey(String key) => key.startsWith('silver:');

  bool _isJewelryKey(String key) => key.startsWith('jewelry:piece:');

  void _hydrateJewelryCatalog(
    ZarAccountingLedgerStore store,
    String workspaceId,
  ) {
    final eventRows = _db.select(
      'SELECT event_id, payload_json, economic_type FROM zar_acct_events WHERE workspace_id = ? ORDER BY posting_seq ASC',
      [workspaceId],
    );
    final original = <String>{};
    for (final r in eventRows) {
      final raw = r['payload_json'] as String?;
      if (raw == null || raw.trim().isEmpty) continue;
      final payload = Map<String, Object?>.from(jsonDecode(raw) as Map);
      final economic = '${r['economic_type'] ?? ''}'.trim();
      if (economic != 'tradeAgreement' && economic != 'delivery') continue;
      if (economic == 'tradeAgreement' &&
          '${payload['side'] ?? 'buy'}'.trim() != 'buy') {
        continue;
      }
      final key = '${payload['assetIdentityKey'] ?? ''}'.trim();
      final pieceId = key.startsWith('jewelry:piece:')
          ? key.substring('jewelry:piece:'.length)
          : '${payload['jewelryPieceId'] ?? payload['pieceId'] ?? ''}'.trim();
      if (pieceId.isEmpty) continue;
      if (original.contains(pieceId)) continue;
      final metal = '${payload['metalNetGrams'] ?? ''}'.trim();
      final stone = '${payload['stoneCarats'] ?? ''}'.trim();
      final fineness =
          '${payload['metalFineness'] ?? payload['fineness'] ?? ''}'.trim();
      if (metal.isEmpty || stone.isEmpty || fineness.isEmpty) continue;
      store.jewelryCatalog.upsert(
        ZarJewelryPieceRecord(
          workspaceId: workspaceId,
          pieceId: pieceId,
          metalNetGrams: metal,
          stoneCarats: stone,
          metalFineness: fineness,
          ownership: ZarOwnershipKind.owned,
          cashboxId: '${payload['cashboxId'] ?? 'main'}',
          serial: payload['serial'] as String?,
          certificate: payload['certificate'] as String?,
          sku: payload['sku'] as String?,
          active: false,
        ),
      );
      original.add(pieceId);
    }
    final lastMove = <String, ZarPhysicalAssetMovement>{};
    for (final m in store.movements.values) {
      if (!m.assetIdentity.isJewelryPiece) continue;
      final pieceId = m.assetIdentity.jewelryPieceId ?? '';
      lastMove[pieceId] = m;
    }
    for (final e in lastMove.entries) {
      final existing = store.jewelryCatalog.lookup(e.key);
      if (existing == null) {
        throw FormatException(
          'منشأ تحصیل قطعه جواهر برای بازسازی کاتالوگ موجود نیست: ${e.key}',
        );
      }
      var physical = ZarExactDecimal.parse('0');
      String? location;
      ZarOwnershipKind? ownership;
      final boxes = <String>{
        for (final m in store.movements.values)
          if (m.assetIdentity.jewelryPieceId == e.key) m.cashboxId,
      };
      for (final cashboxId in boxes) {
        final qty = store.cashboxQuantity(
          cashboxId: cashboxId,
          identity: ZarAssetIdentity.jewelryPiece(e.key),
        );
        final parsed = ZarExactDecimal.parse(qty);
        if (parsed.unscaled > BigInt.zero) {
          physical = physical.add(parsed);
          location = cashboxId;
          ownership = lastMove[e.key]?.ownership;
        }
      }
      if (physical.unscaled > BigInt.one) {
        throw FormatException(
          'نمونه فیزیکی تکراری یا تقسیم‌شده قطعه جواهر رد شد: ${e.key}',
        );
      }
      store.jewelryCatalog.upsert(
        existing.copyWith(
          active: physical.unscaled == BigInt.one,
          cashboxId: location ?? existing.cashboxId,
          ownership: ownership ?? existing.ownership,
        ),
      );
    }
  }

  bool _workspaceHasE2hActivity(String workspaceId) {
    final chart = _db.select(
      '''SELECT 1 AS ok FROM zar_acct_accounts
         WHERE workspace_id = ? AND system_role = ? LIMIT 1''',
      [workspaceId, ZarAccountSystemRole.bankControl],
    );
    if (chart.isNotEmpty) return true;
    final events = _db.select(
      '''SELECT 1 AS ok FROM zar_acct_events
         WHERE workspace_id = ? AND economic_type IN (
           'bankAccountRegister','bankOpening','bankTransferInitiate',
           'bankTransferConfirm','bankTransferReturn','posCapture',
           'posSettlement','posCancel','checkReceive','checkIssue',
           'checkPresent','checkCollect','checkPay','checkCancel','checkReturn'
         ) LIMIT 1''',
      [workspaceId],
    );
    return events.isNotEmpty;
  }

  void _hydrateE2hCatalog(ZarAccountingLedgerStore store, String workspaceId) {
    if (!_workspaceHasE2hActivity(workspaceId)) {
      store.e2hCatalog.clear();
      return;
    }
    final eventRows = _db.select(
      'SELECT event_id, payload_json, economic_type, effective_at, sync_status FROM zar_acct_events WHERE workspace_id = ? ORDER BY posting_seq ASC',
      [workspaceId],
    );
    final events =
        <
          ({
            String eventId,
            String economicType,
            Map<String, Object?> payload,
            DateTime effectiveAt,
          })
        >[];
    for (final r in eventRows) {
      final sync = '${r['sync_status'] ?? ''}';
      if (sync == 'rejected' || sync == 'conflict') continue;
      final raw = r['payload_json'] as String?;
      final payload = raw == null || raw.trim().isEmpty
          ? <String, Object?>{}
          : Map<String, Object?>.from(jsonDecode(raw) as Map);
      events.add((
        eventId: '${r['event_id']}',
        economicType: '${r['economic_type'] ?? ''}',
        payload: payload,
        effectiveAt: DateTime.parse('${r['effective_at']}').toUtc(),
      ));
    }
    ZarE2hReconstruct.into(store, events: events);
    ZarE2hCoa.assertNoHistoricalPostingOnLegacy1200(store);
    ZarE2hReconstruct.assertCarryingMatchesGl(store);
    ZarE2hReconstruct.assertBankBalancesMatchReplay(store, events: events);
    ZarE2hReconstruct.assertInstrumentLineage(store, events: events);
  }

  void _validateDurableE2hInstruments(String workspaceId) {
    if (!_workspaceHasE2hActivity(workspaceId)) return;
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    hydrateInto(store);
    ZarE2hReconstruct.assertCarryingMatchesGl(store);
    final eventRows = _db.select(
      'SELECT event_id, payload_json, economic_type, effective_at, sync_status FROM zar_acct_events WHERE workspace_id = ? ORDER BY posting_seq ASC',
      [workspaceId],
    );
    final events =
        <
          ({
            String eventId,
            String economicType,
            Map<String, Object?> payload,
            DateTime effectiveAt,
          })
        >[];
    for (final r in eventRows) {
      final sync = '${r['sync_status'] ?? ''}';
      if (sync == 'rejected' || sync == 'conflict') continue;
      final raw = r['payload_json'] as String?;
      final payload = raw == null || raw.trim().isEmpty
          ? <String, Object?>{}
          : Map<String, Object?>.from(jsonDecode(raw) as Map);
      events.add((
        eventId: '${r['event_id']}',
        economicType: '${r['economic_type'] ?? ''}',
        payload: payload,
        effectiveAt: DateTime.parse('${r['effective_at']}').toUtc(),
      ));
    }
    ZarE2hReconstruct.assertInstrumentLineage(store, events: events);
  }

  void _validateDurableJewelryInventoryCostAndGl(String workspaceId) {
    final backup = exportBackup(workspaceId);
    _validateJewelryInventoryAgainstCostLayers(
      backup,
      workspaceId: workspaceId,
    );
    _validateJewelryCarryingAgainstGl(backup, workspaceId: workspaceId);
  }

  BigInt? _jewelryJournalCarrying(String workspaceId, String assetKey) {
    final jewelryId = () {
      final rows = _db.select(
        '''SELECT account_id FROM zar_acct_accounts
           WHERE workspace_id = ? AND (system_role = ? OR code = ?) LIMIT 1''',
        [workspaceId, ZarAccountSystemRole.inventoryJewelry, '1430'],
      );
      if (rows.isEmpty) return 'acct-1430';
      return '${rows.first['account_id'] ?? 'acct-1430'}';
    }();
    var net = BigInt.zero;
    var saw = false;
    for (final event in _db.select(
      'SELECT event_id FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    )) {
      final eventId = '${event['event_id'] ?? ''}';
      final moved = _db.select(
        '''SELECT 1 AS ok FROM zar_acct_movements
           WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?
           LIMIT 1''',
        [workspaceId, eventId, assetKey],
      );
      if (moved.isEmpty) continue;
      for (final line in _db.select(
        '''SELECT l.debit_toman, l.credit_toman
           FROM zar_acct_journal_lines l
           JOIN zar_acct_journals j ON j.journal_id = l.journal_id
           WHERE l.workspace_id = ? AND j.event_id = ? AND l.account_id = ?''',
        [workspaceId, eventId, jewelryId],
      )) {
        saw = true;
        net += BigInt.parse('${line['debit_toman'] ?? '0'}');
        net -= BigInt.parse('${line['credit_toman'] ?? '0'}');
      }
    }
    return saw ? net : null;
  }

  void _validateSilverInventoryAgainstCostLayers(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final owned = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) {
        throw const FormatException('حرکت خارج از فضای کاری در بک‌آپ');
      }
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isSilverKey(key)) continue;
      final delta = ZarExactDecimal.parseSigned(
        '${row['quantity_delta'] ?? '0'}',
      );
      if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
      owned[key] = (owned[key] ?? ZarExactDecimal.parse('0')).add(delta);
    }
    final layers = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isSilverKey(key)) continue;
      final remaining = ZarExactDecimal.parse(
        '${row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
      if (remaining.unscaled < BigInt.zero) {
        throw FormatException('مقدار لایه بهای نقره منفی است ($key).');
      }
      layers[key] = remaining;
    }
    final keys = {...owned.keys, ...layers.keys};
    for (final key in keys) {
      final qty = owned[key] ?? ZarExactDecimal.parse('0');
      final layer = layers[key] ?? ZarExactDecimal.parse('0');
      final delta = qty.add(
        ZarExactDecimal.parseSigned('-${layer.toString()}'),
      );
      if (delta.unscaled != BigInt.zero) {
        throw FormatException(
          'مانده موجودی نقره با لایه بهای تمام‌شده هم‌خوان نیست ($key).',
        );
      }
    }
  }

  bool _backupHistoricalSilverOnGold(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    String? goldId;
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' == ZarAccountSystemRole.inventoryGold ||
          '${row['code'] ?? ''}' == '1400') {
        goldId = '${row['account_id'] ?? ''}'.trim();
        break;
      }
    }
    goldId ??= 'acct-1400';
    final silverEvents = <String>{
      for (final raw
          in ((backup['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && _isSilverKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (silverEvents.isEmpty) return false;
    final journalToEvent = <String, String>{
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map)
          '${raw['journal_id'] ?? ''}'.trim(): '${raw['event_id'] ?? ''}'
              .trim(),
    };
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != goldId) continue;
      final eventId = journalToEvent['${row['journal_id'] ?? ''}'.trim()] ?? '';
      if (!silverEvents.contains(eventId)) continue;
      final debit = BigInt.parse('${row['debit_toman'] ?? '0'}');
      final credit = BigInt.parse('${row['credit_toman'] ?? '0'}');
      if (debit > BigInt.zero || credit > BigInt.zero) return true;
    }
    return false;
  }

  String _backupAccountIdForRoleOrCode(
    Map<String, Object?> backup, {
    required String workspaceId,
    required String role,
    required String code,
    required String fallback,
  }) {
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' == role ||
          '${row['code'] ?? ''}' == code) {
        final id = '${row['account_id'] ?? ''}'.trim();
        if (id.isNotEmpty) return id;
      }
    }
    return fallback;
  }

  Map<String, Set<String>> _backupSilverIdentitiesByEvent(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final out = <String, Set<String>>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isSilverKey(key)) continue;
      final eventId = '${row['event_id'] ?? ''}'.trim();
      if (eventId.isEmpty) continue;
      (out[eventId] ??= <String>{}).add(key);
    }
    return out;
  }

  Map<String, BigInt> _reconstructSilverCarryingFromJournals(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Set<String> inventoryAccountIds,
  }) {
    final identitiesByEvent = _backupSilverIdentitiesByEvent(
      backup,
      workspaceId: workspaceId,
    );
    final journalToEvent =
        <String, String>{
          for (final raw
              in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
            if (raw is Map && '${raw['status'] ?? 'posted'}' == 'posted')
              '${raw['journal_id'] ?? ''}'.trim(): '${raw['event_id'] ?? ''}'
                  .trim(),
        }..removeWhere(
          (journalId, eventId) => journalId.isEmpty || eventId.isEmpty,
        );
    final reconstructed = <String, BigInt>{};
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final accountId = '${row['account_id'] ?? ''}'.trim();
      if (!inventoryAccountIds.contains(accountId)) continue;
      final journalId = '${row['journal_id'] ?? ''}'.trim();
      final eventId = journalToEvent[journalId] ?? '';
      if (eventId.isEmpty) continue;
      final eventKeys = identitiesByEvent[eventId];
      if (eventKeys == null || eventKeys.isEmpty) continue;
      var lineAsset = '${row['asset_identity_key'] ?? ''}'.trim();
      if (lineAsset.isEmpty) {
        if (eventKeys.length != 1) {
          throw const FormatException(
            'تخصیص دفترکل نقره بدون هویت مستقل قابل اثبات نیست.',
          );
        }
        lineAsset = eventKeys.single;
      }
      if (!_isSilverKey(lineAsset) || !eventKeys.contains(lineAsset)) {
        throw FormatException(
          'تخصیص دفترکل نقره با هویت رویداد هم‌خوان نیست ($lineAsset).',
        );
      }
      reconstructed[lineAsset] =
          (reconstructed[lineAsset] ?? BigInt.zero) +
          BigInt.parse('${row['debit_toman'] ?? '0'}') -
          BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    return reconstructed;
  }

  void _validateSilverCarryingAgainstGl(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final historical = _backupHistoricalSilverOnGold(
      backup,
      workspaceId: workspaceId,
    );
    final silverId = _backupAccountIdForRoleOrCode(
      backup,
      workspaceId: workspaceId,
      role: ZarAccountSystemRole.inventorySilver,
      code: '1410',
      fallback: 'acct-1410',
    );
    final goldId = _backupAccountIdForRoleOrCode(
      backup,
      workspaceId: workspaceId,
      role: ZarAccountSystemRole.inventoryGold,
      code: '1400',
      fallback: 'acct-1400',
    );
    final layerCount = <String, int>{};
    final layerCarry = <String, BigInt>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isSilverKey(key)) continue;
      layerCount[key] = (layerCount[key] ?? 0) + 1;
      if ((layerCount[key] ?? 0) > 1) {
        throw FormatException('لایه بهای نقره تکراری است ($key).');
      }
      final payload = _costPayload(row);
      final remaining = ZarExactDecimal.parse(
        '${payload['remainingQuantity'] ?? row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
      final rawCarry = payload['carryingCostToman'];
      final carryMissing =
          !payload.containsKey('carryingCostToman') ||
          rawCarry == null ||
          '$rawCarry'.trim().isEmpty;
      if (carryMissing && remaining.unscaled != BigInt.zero) {
        throw FormatException(
          'بهای لایه نقره موجود نیست؛ صفر مستند از شاهد مفقود جدا است ($key).',
        );
      }
      if (carryMissing) {
        layerCarry[key] = BigInt.zero;
        continue;
      }
      final carrying = BigInt.parse('$rawCarry');
      if (carrying < BigInt.zero) {
        throw FormatException('بهای لایه نقره نامعتبر است ($key).');
      }
      layerCarry[key] = carrying;
    }

    final inventoryAccounts = <String>{silverId, if (historical) goldId};
    final reconstructed = _reconstructSilverCarryingFromJournals(
      backup,
      workspaceId: workspaceId,
      inventoryAccountIds: inventoryAccounts,
    );
    final keys = {...layerCarry.keys, ...reconstructed.keys};
    var carryingSum = BigInt.zero;
    var fresh1410Sum = BigInt.zero;
    final reconstructed1410 = historical
        ? _reconstructSilverCarryingFromJournals(
            backup,
            workspaceId: workspaceId,
            inventoryAccountIds: {silverId},
          )
        : reconstructed;
    final remainingByKey = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isSilverKey(key)) continue;
      final payload = _costPayload(row);
      remainingByKey[key] = ZarExactDecimal.parse(
        '${payload['remainingQuantity'] ?? row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
    }
    for (final key in keys) {
      final layer = layerCarry[key];
      final remaining = remainingByKey[key] ?? ZarExactDecimal.parse('0');
      final hasProvenance = reconstructed.containsKey(key);
      if (!hasProvenance) {
        if (remaining.unscaled != BigInt.zero ||
            (layer != null && layer != BigInt.zero)) {
          throw FormatException(
            'شاهد دفترکل موجودی نقره برای اثبات بهای هویت موجود نیست ($key).',
          );
        }
        continue;
      }
      final proven = reconstructed[key]!;
      if (layer == null) {
        if (proven != BigInt.zero) {
          throw FormatException(
            'بهای دفترکل نقره بدون لایه مستقل قابل اثبات نیست ($key).',
          );
        }
        continue;
      }
      if (layer != proven) {
        throw FormatException(
          'بهای تمام‌شده نقره با تخصیص دفترکل هویت هم‌خوان نیست ($key).',
        );
      }
      carryingSum += layer;
      fresh1410Sum += reconstructed1410[key] ?? BigInt.zero;
    }

    final gl = _silverInventoryGlFromBackup(backup, workspaceId: workspaceId);
    if (historical) {
      // Historical 1400 carrying stays immutable. Fresh 1410 must still match
      // independently; the hold is not an integrity-validation bypass.
      if (gl == null) {
        if (fresh1410Sum != BigInt.zero) {
          throw const FormatException(
            'شاهد دفترکل موجودی نقره در اسنپ‌شات موجود نیست.',
          );
        }
        return;
      }
      if (gl != fresh1410Sum) {
        throw const FormatException(
          'بهای تمام‌شده نقره تازه با دفترکل ۱۴۱۰ هم‌خوان نیست.',
        );
      }
      return;
    }
    if (gl == null) {
      if (carryingSum != BigInt.zero) {
        throw const FormatException(
          'شاهد دفترکل موجودی نقره در اسنپ‌شات موجود نیست.',
        );
      }
      return;
    }
    if (gl != carryingSum) {
      throw const FormatException('بهای تمام‌شده نقره با دفترکل هم‌خوان نیست.');
    }
  }

  BigInt? _silverInventoryGlFromBackup(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    String? accountId;
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' ==
              ZarAccountSystemRole.inventorySilver ||
          '${row['code'] ?? ''}' == '1410') {
        accountId = '${row['account_id'] ?? ''}'.trim();
        break;
      }
    }
    accountId ??= 'acct-1410';
    final posted = <String>{
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['status'] ?? 'posted'}' == 'posted')
          '${raw['journal_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    var saw = false;
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != accountId) continue;
      final journalId = '${row['journal_id'] ?? ''}'.trim();
      if (posted.isNotEmpty && !posted.contains(journalId)) continue;
      saw = true;
      debit += BigInt.parse('${row['debit_toman'] ?? '0'}');
      credit += BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    if (!saw && debit == BigInt.zero && credit == BigInt.zero) {
      return carryingSumIsZeroSilver(backup, workspaceId) ? BigInt.zero : null;
    }
    return debit - credit;
  }

  bool carryingSumIsZeroSilver(
    Map<String, Object?> backup,
    String workspaceId,
  ) {
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if (!_isSilverKey('${row['asset_identity_key'] ?? ''}')) continue;
      final payload = _costPayload(row);
      if (BigInt.parse('${payload['carryingCostToman'] ?? '0'}') !=
          BigInt.zero) {
        return false;
      }
    }
    return true;
  }

  void _validateDurableSilverInventoryCostAndGl(String workspaceId) {
    final backup = exportBackup(workspaceId);
    _validateSilverInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateSilverCarryingAgainstGl(backup, workspaceId: workspaceId);
  }

  void _reconcilePendingCoinCostLayers({
    required String workspaceId,
    required Map<String, Object?> keep,
  }) {
    final pendingEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            '${raw['sync_status'] ?? ''}' != 'rejected' &&
            '${raw['sync_status'] ?? ''}' != 'conflict')
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (pendingEventIds.isEmpty) return;

    final pendingAssets = <String>{
      for (final raw
          in ((keep['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            pendingEventIds.contains('${raw['event_id'] ?? ''}'.trim()) &&
            _isCoinKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['asset_identity_key'] ?? ''}'.trim(),
    };
    if (pendingAssets.isEmpty) return;

    final invAccount = () {
      final rows = _db.select(
        '''SELECT account_id FROM zar_acct_accounts
           WHERE workspace_id = ? AND (system_role = ? OR code = ?) LIMIT 1''',
        [workspaceId, ZarAccountSystemRole.inventoryCoin, '1420'],
      );
      if (rows.isEmpty) return 'acct-1420';
      return '${rows.first['account_id'] ?? 'acct-1420'}';
    }();

    for (final key in pendingAssets) {
      final events = [
        for (final r in _db.select(
          '''SELECT event_id, economic_type, effective_at, created_at,
                    posting_seq, sync_status
             FROM zar_acct_events WHERE workspace_id = ?''',
          [workspaceId],
        ))
          {for (final k in r.keys) k: r[k]},
      ]..sort(_compareCanonicalEvents);

      ZarCostBasisLayer? layer;
      var sawPoolEvent = false;
      for (final event in events) {
        if (_syncStatusUnusable('${event['sync_status'] ?? ''}')) continue;
        final eventId = '${event['event_id'] ?? ''}'.trim();
        if (eventId.isEmpty) continue;
        var qtyDelta = ZarExactDecimal.parse('0');
        for (final mv in _db.select(
          '''SELECT quantity_delta, ownership FROM zar_acct_movements
             WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
          [workspaceId, eventId, key],
        )) {
          if ('${mv['ownership'] ?? 'owned'}' != 'owned') continue;
          qtyDelta = qtyDelta.add(
            ZarExactDecimal.parseSigned('${mv['quantity_delta'] ?? '0'}'),
          );
        }
        if (qtyDelta.unscaled == BigInt.zero) continue;
        if (qtyDelta.scale != 0) {
          throw FormatException('تعداد سکه باید عدد صحیح باشد ($key).');
        }
        sawPoolEvent = true;
        var invNet = BigInt.zero;
        var sawInv = false;
        for (final line in _db.select(
          '''SELECT l.debit_toman, l.credit_toman, l.asset_identity_key
             FROM zar_acct_journal_lines l
             JOIN zar_acct_journals j ON j.journal_id = l.journal_id
             WHERE l.workspace_id = ? AND j.event_id = ? AND l.account_id = ?''',
          [workspaceId, eventId, invAccount],
        )) {
          var lineAsset = '${line['asset_identity_key'] ?? ''}'.trim();
          if (lineAsset.isEmpty) lineAsset = key;
          if (lineAsset != key) continue;
          sawInv = true;
          invNet += BigInt.parse('${line['debit_toman'] ?? '0'}');
          invNet -= BigInt.parse('${line['credit_toman'] ?? '0'}');
        }
        final type = '${event['economic_type'] ?? ''}'.trim();
        final pending = pendingEventIds.contains(eventId);
        if (qtyDelta.unscaled > BigInt.zero) {
          if (!sawInv || invNet <= BigInt.zero) {
            throw FormatException(
              'تحصیل سکه بدون بهای دفترکل قابل اثبات نیست ($key).',
            );
          }
          if (type == 'saleReturn') {
            if (layer == null) {
              throw FormatException(
                'برگشت فروش سکه بدون لایه مبدأ رد شد ($key).',
              );
            }
            final nextQty = ZarExactDecimal.parse(
              layer.remainingQuantity,
            ).add(qtyDelta);
            layer.remainingQuantity = nextQty.toString();
            layer.carryingCostToman += invNet;
          } else {
            layer = ZarMovingWeightedAverage.acquireOnto(
              existing: layer,
              workspaceId: workspaceId,
              asset: ZarAssetIdentity.parse(key),
              acquiredQuantity: qtyDelta.toString(),
              acquisitionCostToman: invNet,
              acquisitionEventId: eventId,
              effectiveAt: DateTime.parse('${event['effective_at']}').toUtc(),
              policy: ZarAccountingPolicy.bootstrapV1,
              method: 'moving_weighted_average',
            );
          }
          continue;
        }

        final sold = ZarExactDecimal.parse(
          qtyDelta.toString().replaceFirst('-', ''),
        );
        if (layer == null) {
          throw FormatException(
            'خروج سکه معلق بدون لایه بهای معتبر رد شد ($key).',
          );
        }
        if (type == 'purchaseReturn') {
          if (!sawInv || invNet >= BigInt.zero) {
            throw FormatException(
              'برگشت خرید سکه بدون بهای اصلی قابل اثبات نیست ($key).',
            );
          }
          final nextQty = ZarExactDecimal.parse(
            layer.remainingQuantity,
          ).add(ZarExactDecimal.parseSigned('-${sold.toString()}'));
          final nextCarry = layer.carryingCostToman + invNet;
          if (nextQty.unscaled < BigInt.zero || nextCarry < BigInt.zero) {
            throw FormatException(
              'برگشت خرید سکه لایه را نامعتبر می‌کند ($key).',
            );
          }
          layer.remainingQuantity = nextQty.toString();
          layer.carryingCostToman = nextCarry;
          continue;
        }
        final simulated = ZarMovingWeightedAverage.allocateCogs(
          layer: layer,
          soldQuantity: sold.toString(),
        );
        if (pending) {
          if (!sawInv) {
            throw FormatException(
              'تخصیص بهای فروش معلق سکه بدون سطر موجودی رد شد ($key).',
            );
          }
          final posted = -invNet;
          if (posted != simulated) {
            throw FormatException(
              'تخصیص بهای فروش معلق سکه با ترتیب متعارف لایه سرور سازگار نیست ($key).',
            );
          }
        } else if (sawInv && -invNet != simulated) {
          throw FormatException(
            'تخصیص بهای فروش تأییدشده سکه با بازپخش متعارف سازگار نیست ($key).',
          );
        }
      }

      if (!sawPoolEvent) continue;
      if (layer == null) {
        throw FormatException('بازپخش لایه بهای سکه ممکن نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled <
              BigInt.zero ||
          layer.carryingCostToman < BigInt.zero) {
        throw FormatException('اثر معلق سکه با لایه سرور سازگار نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled ==
              BigInt.zero &&
          layer.carryingCostToman != BigInt.zero) {
        throw FormatException(
          'لایه سکه با مقدار صفر و بهای باقی‌مانده رد شد ($key).',
        );
      }

      final layerRows = _db.select(
        '''SELECT * FROM zar_acct_cost_basis
           WHERE workspace_id = ? AND asset_identity_key = ?''',
        [workspaceId, key],
      );
      if (layerRows.length > 1) {
        throw FormatException('لایه بهای سکه سرور مبهم است ($key).');
      }
      final unitCost =
          ZarExactDecimal.parse(layer.remainingQuantity).unscaled == BigInt.zero
          ? '0'
          : ZarExactDecimal.parse(layer.carryingCostToman.toString())
                .divide(
                  ZarExactDecimal.parse(layer.remainingQuantity),
                  decimalPlaces: 0,
                )
                .toString();
      if (layerRows.isEmpty) {
        final payload = layer.toMap();
        _db.execute(
          '''INSERT INTO zar_acct_cost_basis(
               basis_id, workspace_id, asset_identity_key, quantity,
               unit_cost_toman, method, payload_json
             ) VALUES (?,?,?,?,?,?,?)''',
          [
            payload['layerId'],
            workspaceId,
            key,
            layer.remainingQuantity,
            unitCost,
            payload['method'],
            jsonEncode(payload),
          ],
        );
        continue;
      }
      final row = layerRows.single;
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json']}') as Map,
      );
      payload['remainingQuantity'] = layer.remainingQuantity;
      payload['carryingCostToman'] = layer.carryingCostToman.toString();
      _db.execute(
        '''UPDATE zar_acct_cost_basis
           SET quantity = ?, unit_cost_toman = ?, payload_json = ?
           WHERE workspace_id = ? AND basis_id = ?''',
        [
          layer.remainingQuantity,
          unitCost,
          jsonEncode(payload),
          workspaceId,
          row['basis_id'],
        ],
      );
    }
  }

  void _reconcilePendingSilverCostLayers({
    required String workspaceId,
    required Map<String, Object?> keep,
  }) {
    final pendingEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            '${raw['sync_status'] ?? ''}' != 'rejected' &&
            '${raw['sync_status'] ?? ''}' != 'conflict')
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (pendingEventIds.isEmpty) return;

    final pendingAssets = <String>{
      for (final raw
          in ((keep['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            pendingEventIds.contains('${raw['event_id'] ?? ''}'.trim()) &&
            _isSilverKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['asset_identity_key'] ?? ''}'.trim(),
    };
    if (pendingAssets.isEmpty) return;

    final invAccount = () {
      final rows = _db.select(
        '''SELECT account_id FROM zar_acct_accounts
           WHERE workspace_id = ? AND (system_role = ? OR code = ?) LIMIT 1''',
        [workspaceId, ZarAccountSystemRole.inventorySilver, '1410'],
      );
      if (rows.isEmpty) return 'acct-1410';
      return '${rows.first['account_id'] ?? 'acct-1410'}';
    }();
    final goldAccount = () {
      final rows = _db.select(
        '''SELECT account_id FROM zar_acct_accounts
           WHERE workspace_id = ? AND (system_role = ? OR code = ?) LIMIT 1''',
        [workspaceId, ZarAccountSystemRole.inventoryGold, '1400'],
      );
      if (rows.isEmpty) return 'acct-1400';
      return '${rows.first['account_id'] ?? 'acct-1400'}';
    }();

    for (final key in pendingAssets) {
      final events = [
        for (final r in _db.select(
          '''SELECT event_id, economic_type, effective_at, created_at,
                    posting_seq, sync_status
             FROM zar_acct_events WHERE workspace_id = ?''',
          [workspaceId],
        ))
          {for (final k in r.keys) k: r[k]},
      ]..sort(_compareCanonicalEvents);

      ZarCostBasisLayer? layer;
      var sawPoolEvent = false;
      for (final event in events) {
        if (_syncStatusUnusable('${event['sync_status'] ?? ''}')) continue;
        final eventId = '${event['event_id'] ?? ''}'.trim();
        if (eventId.isEmpty) continue;
        var qtyDelta = ZarExactDecimal.parse('0');
        for (final mv in _db.select(
          '''SELECT quantity_delta, ownership FROM zar_acct_movements
             WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
          [workspaceId, eventId, key],
        )) {
          if ('${mv['ownership'] ?? 'owned'}' != 'owned') continue;
          qtyDelta = qtyDelta.add(
            ZarExactDecimal.parseSigned('${mv['quantity_delta'] ?? '0'}'),
          );
        }
        if (qtyDelta.unscaled == BigInt.zero) continue;
        sawPoolEvent = true;
        var invNet = BigInt.zero;
        var sawInv = false;
        for (final line in _db.select(
          '''SELECT l.debit_toman, l.credit_toman, l.asset_identity_key, l.account_id
             FROM zar_acct_journal_lines l
             JOIN zar_acct_journals j ON j.journal_id = l.journal_id
             WHERE l.workspace_id = ? AND j.event_id = ?
               AND (l.account_id = ? OR l.account_id = ?)''',
          [workspaceId, eventId, invAccount, goldAccount],
        )) {
          var lineAsset = '${line['asset_identity_key'] ?? ''}'.trim();
          if (lineAsset.isEmpty) lineAsset = key;
          if (lineAsset != key) continue;
          sawInv = true;
          invNet += BigInt.parse('${line['debit_toman'] ?? '0'}');
          invNet -= BigInt.parse('${line['credit_toman'] ?? '0'}');
        }
        final type = '${event['economic_type'] ?? ''}'.trim();
        final pending = pendingEventIds.contains(eventId);
        if (qtyDelta.unscaled > BigInt.zero) {
          if (!sawInv) {
            throw FormatException(
              'تحصیل نقره بدون بهای دفترکل قابل اثبات نیست ($key).',
            );
          }
          if (type == 'saleReturn') {
            if (invNet <= BigInt.zero) {
              throw FormatException(
                'برگشت فروش نقره با بهای صفر یا مفقود مسدود است ($key).',
              );
            }
            if (layer == null) {
              throw FormatException(
                'برگشت فروش نقره بدون لایه مبدأ رد شد ($key).',
              );
            }
            final nextQty = ZarExactDecimal.parse(
              layer.remainingQuantity,
            ).add(qtyDelta);
            layer.remainingQuantity = nextQty.toString();
            layer.carryingCostToman += invNet;
          } else if (invNet < BigInt.zero) {
            throw FormatException('تحصیل نقره با بهای منفی رد شد ($key).');
          } else if (invNet == BigInt.zero) {
            // Documented zero acquisition: journal evidence exists and nets to
            // zero. Missing journal evidence remains fail-closed above.
            if (layer == null) {
              layer = ZarCostBasisLayer(
                layerId: 'pending-$eventId-$key',
                workspaceId: workspaceId,
                assetIdentityKey: key,
                originalQuantity: qtyDelta.toString(),
                remainingQuantity: qtyDelta.toString(),
                carryingCostToman: BigInt.zero,
                method: 'moving_weighted_average',
                policyVersion: ZarAccountingPolicy.bootstrapV1.version,
                acquisitionEventId: eventId,
                effectiveAt: DateTime.parse('${event['effective_at']}').toUtc(),
              );
            } else {
              final nextQty = ZarExactDecimal.parse(
                layer.remainingQuantity,
              ).add(qtyDelta);
              layer.remainingQuantity = nextQty.toString();
            }
          } else {
            layer = ZarMovingWeightedAverage.acquireOnto(
              existing: layer,
              workspaceId: workspaceId,
              asset: ZarAssetIdentity.parse(key),
              acquiredQuantity: qtyDelta.toString(),
              acquisitionCostToman: invNet,
              acquisitionEventId: eventId,
              effectiveAt: DateTime.parse('${event['effective_at']}').toUtc(),
              policy: ZarAccountingPolicy.bootstrapV1,
              method: 'moving_weighted_average',
            );
          }
          continue;
        }

        final sold = ZarExactDecimal.parse(
          qtyDelta.toString().replaceFirst('-', ''),
        );
        if (layer == null) {
          throw FormatException(
            'خروج نقره معلق بدون لایه بهای معتبر رد شد ($key).',
          );
        }
        if (type == 'purchaseReturn') {
          if (!sawInv || invNet >= BigInt.zero) {
            throw FormatException(
              'برگشت خرید نقره بدون بهای اصلی قابل اثبات نیست ($key).',
            );
          }
          final nextQty = ZarExactDecimal.parse(
            layer.remainingQuantity,
          ).add(ZarExactDecimal.parseSigned('-${sold.toString()}'));
          final nextCarry = layer.carryingCostToman + invNet;
          if (nextQty.unscaled < BigInt.zero || nextCarry < BigInt.zero) {
            throw FormatException(
              'برگشت خرید نقره لایه را نامعتبر می‌کند ($key).',
            );
          }
          layer.remainingQuantity = nextQty.toString();
          layer.carryingCostToman = nextCarry;
          continue;
        }
        final simulated = ZarMovingWeightedAverage.allocateCogs(
          layer: layer,
          soldQuantity: sold.toString(),
        );
        if (pending) {
          if (!sawInv) {
            throw FormatException(
              'تخصیص بهای فروش معلق نقره بدون سطر موجودی رد شد ($key).',
            );
          }
          final posted = -invNet;
          if (posted != simulated) {
            throw FormatException(
              'تخصیص بهای فروش معلق نقره با ترتیب متعارف لایه سرور سازگار نیست ($key).',
            );
          }
        } else if (sawInv && -invNet != simulated) {
          throw FormatException(
            'تخصیص بهای فروش تأییدشده نقره با بازپخش متعارف سازگار نیست ($key).',
          );
        }
      }

      if (!sawPoolEvent) continue;
      if (layer == null) {
        throw FormatException('بازپخش لایه بهای نقره ممکن نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled <
              BigInt.zero ||
          layer.carryingCostToman < BigInt.zero) {
        throw FormatException('اثر معلق نقره با لایه سرور سازگار نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled ==
              BigInt.zero &&
          layer.carryingCostToman != BigInt.zero) {
        throw FormatException(
          'لایه نقره با مقدار صفر و بهای باقی‌مانده رد شد ($key).',
        );
      }

      final layerRows = _db.select(
        '''SELECT * FROM zar_acct_cost_basis
           WHERE workspace_id = ? AND asset_identity_key = ?''',
        [workspaceId, key],
      );
      if (layerRows.length > 1) {
        throw FormatException('لایه بهای نقره سرور مبهم است ($key).');
      }
      final unitCost =
          ZarExactDecimal.parse(layer.remainingQuantity).unscaled == BigInt.zero
          ? '0'
          : ZarExactDecimal.parse(layer.carryingCostToman.toString())
                .divide(
                  ZarExactDecimal.parse(layer.remainingQuantity),
                  decimalPlaces: 0,
                )
                .toString();
      if (layerRows.isEmpty) {
        final payload = layer.toMap();
        _db.execute(
          '''INSERT INTO zar_acct_cost_basis(
               basis_id, workspace_id, asset_identity_key, quantity,
               unit_cost_toman, method, payload_json
             ) VALUES (?,?,?,?,?,?,?)''',
          [
            payload['layerId'],
            workspaceId,
            key,
            layer.remainingQuantity,
            unitCost,
            payload['method'],
            jsonEncode(payload),
          ],
        );
        continue;
      }
      final row = layerRows.single;
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json']}') as Map,
      );
      payload['remainingQuantity'] = layer.remainingQuantity;
      payload['carryingCostToman'] = layer.carryingCostToman.toString();
      _db.execute(
        '''UPDATE zar_acct_cost_basis
           SET quantity = ?, unit_cost_toman = ?, payload_json = ?
           WHERE workspace_id = ? AND basis_id = ?''',
        [
          layer.remainingQuantity,
          unitCost,
          jsonEncode(payload),
          workspaceId,
          row['basis_id'],
        ],
      );
    }
  }

  void _validateJewelryInventoryAgainstCostLayers(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final owned = <String, ZarExactDecimal>{};
    final physicalByBox = <String, Map<String, ZarExactDecimal>>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) {
        throw const FormatException('حرکت خارج از فضای کاری در بک‌آپ');
      }
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      final delta = ZarExactDecimal.parseSigned(
        '${row['quantity_delta'] ?? '0'}',
      );
      if ('${row['ownership'] ?? 'owned'}' == 'owned') {
        owned[key] = (owned[key] ?? ZarExactDecimal.parse('0')).add(delta);
      }
      final box = '${row['cashbox_id'] ?? ''}'.trim();
      physicalByBox.putIfAbsent(key, () => <String, ZarExactDecimal>{});
      physicalByBox[key]![box] =
          (physicalByBox[key]![box] ?? ZarExactDecimal.parse('0')).add(delta);
    }
    for (final e in owned.entries) {
      if (e.value.unscaled != BigInt.zero && e.value.toString() != '1') {
        throw FormatException(
          'مقدار فیزیکی قطعه جواهر باید ۰ یا ۱ باشد (${e.key}).',
        );
      }
    }
    for (final e in physicalByBox.entries) {
      var activeBoxes = 0;
      var total = ZarExactDecimal.parse('0');
      for (final qty in e.value.values) {
        if (qty.unscaled < BigInt.zero) {
          throw FormatException('مقدار فیزیکی قطعه جواهر منفی است (${e.key}).');
        }
        total = total.add(qty);
        if (qty.unscaled > BigInt.zero) {
          if (qty.toString() != '1') {
            throw FormatException(
              'تقسیم قطعه جواهر بین صندوق‌ها رد شد (${e.key}).',
            );
          }
          activeBoxes += 1;
        }
      }
      if (total.unscaled > BigInt.one || activeBoxes > 1) {
        throw FormatException(
          'نمونه فیزیکی تکراری قطعه جواهر در بک‌آپ رد شد (${e.key}).',
        );
      }
    }
    final layers = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      if (layers.containsKey(key)) {
        throw FormatException('لایه بهای جواهر تکراری است ($key).');
      }
      final payload = _costPayload(row);
      layers[key] = ZarExactDecimal.parse(
        '${payload['remainingQuantity'] ?? row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
    }
    final keys = {...owned.keys, ...layers.keys};
    for (final key in keys) {
      final qty = owned[key] ?? ZarExactDecimal.parse('0');
      final layer = layers[key] ?? ZarExactDecimal.parse('0');
      final delta = qty.add(
        ZarExactDecimal.parseSigned('-${layer.toString()}'),
      );
      if (delta.unscaled != BigInt.zero) {
        throw FormatException(
          'مانده موجودی جواهر با لایه بهای تمام‌شده هم‌خوان نیست ($key).',
        );
      }
    }
  }

  Map<String, Set<String>> _backupJewelryIdentitiesByEvent(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final out = <String, Set<String>>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      final eventId = '${row['event_id'] ?? ''}'.trim();
      if (eventId.isEmpty) continue;
      (out[eventId] ??= <String>{}).add(key);
    }
    return out;
  }

  bool _backupHistoricalJewelryOnGold(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    String? goldId;
    for (final raw
        in ((backup['accounts'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      if ('${row['system_role'] ?? ''}' == ZarAccountSystemRole.inventoryGold ||
          '${row['code'] ?? ''}' == '1400') {
        goldId = '${row['account_id'] ?? ''}'.trim();
        break;
      }
    }
    goldId ??= 'acct-1400';
    final jewelryEvents = <String>{
      for (final raw
          in ((backup['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && _isJewelryKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (jewelryEvents.isEmpty) return false;
    final journalToEvent = <String, String>{
      for (final raw
          in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map)
          '${raw['journal_id'] ?? ''}'.trim(): '${raw['event_id'] ?? ''}'
              .trim(),
    };
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != goldId) continue;
      final eventId = journalToEvent['${row['journal_id'] ?? ''}'.trim()] ?? '';
      if (!jewelryEvents.contains(eventId)) continue;
      final debit = BigInt.parse('${row['debit_toman'] ?? '0'}');
      final credit = BigInt.parse('${row['credit_toman'] ?? '0'}');
      if (debit > BigInt.zero || credit > BigInt.zero) return true;
    }
    return false;
  }

  Map<String, BigInt> _reconstructJewelryCarryingFromJournals(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Set<String> inventoryAccountIds,
  }) {
    final identitiesByEvent = _backupJewelryIdentitiesByEvent(
      backup,
      workspaceId: workspaceId,
    );
    final journalToEvent =
        <String, String>{
          for (final raw
              in ((backup['journals'] as Map?)?['rows'] as List?) ?? const [])
            if (raw is Map && '${raw['status'] ?? 'posted'}' == 'posted')
              '${raw['journal_id'] ?? ''}'.trim(): '${raw['event_id'] ?? ''}'
                  .trim(),
        }..removeWhere(
          (journalId, eventId) => journalId.isEmpty || eventId.isEmpty,
        );
    final reconstructed = <String, BigInt>{};
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if (!inventoryAccountIds.contains('${row['account_id'] ?? ''}'.trim())) {
        continue;
      }
      final journalId = '${row['journal_id'] ?? ''}'.trim();
      final eventId = journalToEvent[journalId] ?? '';
      if (eventId.isEmpty) continue;
      final eventKeys = identitiesByEvent[eventId];
      if (eventKeys == null || eventKeys.isEmpty) continue;
      var lineAsset = '${row['asset_identity_key'] ?? ''}'.trim();
      if (lineAsset.isEmpty) {
        if (eventKeys.length != 1) {
          throw const FormatException(
            'تخصیص دفترکل جواهر بدون هویت مستقل قابل اثبات نیست.',
          );
        }
        lineAsset = eventKeys.single;
      }
      if (!_isJewelryKey(lineAsset) || !eventKeys.contains(lineAsset)) {
        throw FormatException(
          'تخصیص دفترکل جواهر با هویت رویداد هم‌خوان نیست ($lineAsset).',
        );
      }
      reconstructed[lineAsset] =
          (reconstructed[lineAsset] ?? BigInt.zero) +
          BigInt.parse('${row['debit_toman'] ?? '0'}') -
          BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    return reconstructed;
  }

  void _validateJewelryCarryingAgainstGl(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final jewelryId = _backupAccountIdForRoleOrCode(
      backup,
      workspaceId: workspaceId,
      role: ZarAccountSystemRole.inventoryJewelry,
      code: '1430',
      fallback: 'acct-1430',
    );
    final layerCount = <String, int>{};
    final layerCarry = <String, BigInt>{};
    final remainingByKey = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) continue;
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      layerCount[key] = (layerCount[key] ?? 0) + 1;
      if ((layerCount[key] ?? 0) > 1) {
        throw FormatException('لایه بهای جواهر تکراری است ($key).');
      }
      final payload = _costPayload(row);
      final remaining = ZarExactDecimal.parse(
        '${payload['remainingQuantity'] ?? row['remaining_quantity'] ?? row['quantity'] ?? '0'}',
      );
      remainingByKey[key] = remaining;
      final rawCarry = payload['carryingCostToman'];
      final carryMissing =
          !payload.containsKey('carryingCostToman') ||
          rawCarry == null ||
          '$rawCarry'.trim().isEmpty;
      if (carryMissing && remaining.unscaled != BigInt.zero) {
        throw FormatException(
          'بهای لایه جواهر موجود نیست؛ صفر مستند از شاهد مفقود جدا است ($key).',
        );
      }
      if (carryMissing) {
        layerCarry[key] = BigInt.zero;
        continue;
      }
      final carrying = BigInt.parse('$rawCarry');
      if (remaining.unscaled > BigInt.zero && carrying <= BigInt.zero) {
        throw FormatException('بهای قطعه جواهر باید مثبت باشد ($key).');
      }
      layerCarry[key] = carrying;
    }
    final historical = _backupHistoricalJewelryOnGold(
      backup,
      workspaceId: workspaceId,
    );
    final goldId = _backupAccountIdForRoleOrCode(
      backup,
      workspaceId: workspaceId,
      role: ZarAccountSystemRole.inventoryGold,
      code: '1400',
      fallback: 'acct-1400',
    );
    final reconstructed = _reconstructJewelryCarryingFromJournals(
      backup,
      workspaceId: workspaceId,
      inventoryAccountIds: {jewelryId, if (historical) goldId},
    );
    final reconstructed1430 = historical
        ? _reconstructJewelryCarryingFromJournals(
            backup,
            workspaceId: workspaceId,
            inventoryAccountIds: {jewelryId},
          )
        : reconstructed;
    final keys = {...layerCarry.keys, ...reconstructed.keys};
    var carryingSum = BigInt.zero;
    var fresh1430Sum = BigInt.zero;
    for (final key in keys) {
      final layer = layerCarry[key];
      final remaining = remainingByKey[key] ?? ZarExactDecimal.parse('0');
      final hasProvenance = reconstructed.containsKey(key);
      if (!hasProvenance) {
        if (remaining.unscaled != BigInt.zero ||
            (layer != null && layer != BigInt.zero)) {
          throw FormatException(
            'شاهد دفترکل موجودی جواهر برای اثبات بهای هویت موجود نیست ($key).',
          );
        }
        continue;
      }
      final proven = reconstructed[key]!;
      if (layer == null) {
        if (proven != BigInt.zero) {
          throw FormatException(
            'بهای دفترکل جواهر بدون لایه مستقل قابل اثبات نیست ($key).',
          );
        }
        continue;
      }
      if (layer != proven) {
        throw FormatException(
          'بهای تمام‌شده جواهر با تخصیص دفترکل هویت هم‌خوان نیست ($key).',
        );
      }
      if (remaining.unscaled > BigInt.zero) {
        carryingSum += layer;
        fresh1430Sum += reconstructed1430[key] ?? BigInt.zero;
      }
    }
    var gl = BigInt.zero;
    var sawGl = false;
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      if ('${row['account_id'] ?? ''}' != jewelryId) continue;
      sawGl = true;
      gl += BigInt.parse('${row['debit_toman'] ?? '0'}');
      gl -= BigInt.parse('${row['credit_toman'] ?? '0'}');
    }
    if (historical) {
      if (!sawGl) {
        if (fresh1430Sum != BigInt.zero) {
          throw const FormatException(
            'شاهد دفترکل موجودی جواهر در اسنپ‌شات موجود نیست.',
          );
        }
        return;
      }
      if (gl != fresh1430Sum) {
        throw const FormatException(
          'بهای تمام‌شده جواهر تازه با دفترکل ۱۴۳۰ هم‌خوان نیست.',
        );
      }
      return;
    }
    if (!sawGl) {
      if (carryingSum != BigInt.zero) {
        throw const FormatException(
          'شاهد دفترکل موجودی جواهر در اسنپ‌شات موجود نیست.',
        );
      }
      return;
    }
    if (gl != carryingSum) {
      throw const FormatException(
        'مانده ۱۴۳۰ با جمع بهای قطعات جواهر هم‌خوان نیست.',
      );
    }
  }

  void _stripConflictingPendingJewelrySaleEffects({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
  }) {
    final serverOwned = <String, ZarExactDecimal>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
      serverOwned[key] = (serverOwned[key] ?? ZarExactDecimal.parse('0')).add(
        ZarExactDecimal.parseSigned('${row['quantity_delta'] ?? '0'}'),
      );
    }
    final conflictEventIds = <String>{};
    for (final raw
        in ((keep['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final key = '${row['asset_identity_key'] ?? ''}'.trim();
      if (!_isJewelryKey(key)) continue;
      if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
      final delta = ZarExactDecimal.parseSigned(
        '${row['quantity_delta'] ?? '0'}',
      );
      if (delta.unscaled >= BigInt.zero) continue;
      final owned = serverOwned[key] ?? ZarExactDecimal.parse('0');
      if (owned.unscaled == BigInt.zero) {
        final eventId = '${row['event_id'] ?? ''}'.trim();
        if (eventId.isNotEmpty) conflictEventIds.add(eventId);
      }
    }
    if (conflictEventIds.isEmpty) return;

    void stripBlock(String block, String eventField) {
      final container = keep[block];
      if (container is! Map) return;
      final rows = container['rows'];
      if (rows is! List) return;
      container['rows'] = [
        for (final raw in rows)
          if (raw is Map &&
              !conflictEventIds.contains('${raw[eventField] ?? ''}'.trim()))
            Map<String, Object?>.from(raw),
      ];
    }

    final journalIds = <String>{
      for (final raw
          in ((keep['journals'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            conflictEventIds.contains('${raw['event_id'] ?? ''}'.trim()))
          '${raw['journal_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    stripBlock('journals', 'event_id');
    stripBlock('movements', 'event_id');
    stripBlock('fulfilments', 'event_id');
    stripBlock('receipts', 'event_id');
    stripBlock('audits', 'event_id');
    final lines = keep['lines'];
    if (lines is Map) {
      final rows = lines['rows'];
      if (rows is List) {
        lines['rows'] = [
          for (final raw in rows)
            if (raw is Map &&
                !journalIds.contains('${raw['journal_id'] ?? ''}'.trim()))
              Map<String, Object?>.from(raw),
        ];
      }
    }
  }

  void _reconcilePendingJewelryCostLayers({
    required String workspaceId,
    required Map<String, Object?> keep,
  }) {
    final pendingEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            '${raw['sync_status'] ?? ''}' != 'rejected' &&
            '${raw['sync_status'] ?? ''}' != 'conflict')
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (pendingEventIds.isEmpty) return;

    final pendingAssets = <String>{
      for (final raw
          in ((keep['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            pendingEventIds.contains('${raw['event_id'] ?? ''}'.trim()) &&
            _isJewelryKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['asset_identity_key'] ?? ''}'.trim(),
    };
    if (pendingAssets.isEmpty) return;

    for (final key in pendingAssets) {
      var owned = ZarExactDecimal.parse('0');
      for (final mv in _db.select(
        '''SELECT quantity_delta, ownership FROM zar_acct_movements
           WHERE workspace_id = ? AND asset_identity_key = ?''',
        [workspaceId, key],
      )) {
        if ('${mv['ownership'] ?? 'owned'}' != 'owned') continue;
        owned = owned.add(
          ZarExactDecimal.parseSigned('${mv['quantity_delta'] ?? '0'}'),
        );
      }
      if (owned.unscaled != BigInt.zero && owned.toString() != '1') {
        throw FormatException(
          'مقدار فیزیکی قطعه جواهر معلق باید ۰ یا ۱ باشد ($key).',
        );
      }
      final proven = _jewelryJournalCarrying(workspaceId, key);
      if (owned.toString() == '1') {
        if (proven == null || proven <= BigInt.zero) {
          throw FormatException(
            'بهای قطعه جواهر معلق با شاهد دفترکل مستقل هم‌خوان نیست ($key).',
          );
        }
      }
      final remaining = owned.toString() == '1' ? '1' : '0';
      final carrying = remaining == '1' ? proven! : BigInt.zero;
      final layerRows = _db.select(
        '''SELECT * FROM zar_acct_cost_basis
           WHERE workspace_id = ? AND asset_identity_key = ?''',
        [workspaceId, key],
      );
      if (layerRows.length > 1) {
        throw FormatException('لایه بهای جواهر تکراری است ($key).');
      }
      final existingPayload = layerRows.isEmpty
          ? <String, Object?>{}
          : Map<String, Object?>.from(
              jsonDecode('${layerRows.single['payload_json']}') as Map,
            );
      final acquisitionEventId =
          '${existingPayload['acquisitionEventId'] ?? ''}'.trim().isNotEmpty
          ? '${existingPayload['acquisitionEventId']}'
          : pendingEventIds.first;
      final effectiveAt =
          '${existingPayload['effectiveAt'] ?? ''}'.trim().isNotEmpty
          ? '${existingPayload['effectiveAt']}'
          : DateTime.now().toUtc().toIso8601String();
      final payload = <String, Object?>{
        ...existingPayload,
        'layerId': layerRows.isEmpty
            ? 'pending-$key'
            : '${layerRows.single['basis_id']}',
        'workspaceId': workspaceId,
        'assetIdentityKey': key,
        'originalQuantity': '1',
        'remainingQuantity': remaining,
        'carryingCostToman': carrying.toString(),
        'method': 'specific_identification',
        'policyVersion': '${existingPayload['policyVersion'] ?? 'lab-default'}',
        'acquisitionEventId': acquisitionEventId,
        'effectiveAt': effectiveAt,
        'originalCurrencyCode':
            existingPayload['originalCurrencyCode'] ?? 'TOMAN',
      };
      if (layerRows.isEmpty) {
        _db.execute(
          '''INSERT INTO zar_acct_cost_basis(
               basis_id, workspace_id, asset_identity_key, quantity,
               unit_cost_toman, method, payload_json
             ) VALUES (?,?,?,?,?,?,?)''',
          [
            payload['layerId'],
            workspaceId,
            key,
            remaining,
            carrying.toString(),
            'specific_identification',
            jsonEncode(payload),
          ],
        );
      } else {
        _db.execute(
          '''UPDATE zar_acct_cost_basis
             SET quantity = ?, unit_cost_toman = ?, payload_json = ?
             WHERE workspace_id = ? AND basis_id = ?''',
          [
            remaining,
            carrying.toString(),
            jsonEncode({
              ...Map<String, Object?>.from(
                jsonDecode('${layerRows.single['payload_json']}') as Map,
              ),
              ...payload,
            }),
            workspaceId,
            layerRows.single['basis_id'],
          ],
        );
      }
    }
  }

  int _compareCanonicalEvents(Map<String, Object?> a, Map<String, Object?> b) {
    final ae = '${a['effective_at'] ?? ''}';
    final be = '${b['effective_at'] ?? ''}';
    final byEffective = ae.compareTo(be);
    if (byEffective != 0) return byEffective;
    final ac = '${a['created_at'] ?? ''}';
    final bc = '${b['created_at'] ?? ''}';
    final byCreated = ac.compareTo(bc);
    if (byCreated != 0) return byCreated;
    final as = int.tryParse('${a['posting_seq'] ?? ''}') ?? 0;
    final bs = int.tryParse('${b['posting_seq'] ?? ''}') ?? 0;
    if (as != bs) return as.compareTo(bs);
    return '${a['event_id'] ?? ''}'.compareTo('${b['event_id'] ?? ''}');
  }

  /// Replay canonical WAC for pending FX pools. Pending cost-consuming
  /// allocations must match established event order; otherwise reject.
  /// Immutable journals are never rewritten.
  void _reconcilePendingFxCostLayers({
    required String workspaceId,
    required Map<String, Object?> keep,
  }) {
    final pendingEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            '${raw['sync_status'] ?? ''}' != 'rejected' &&
            '${raw['sync_status'] ?? ''}' != 'conflict')
          '${raw['event_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    if (pendingEventIds.isEmpty) return;

    final pendingAssets = <String>{
      for (final raw
          in ((keep['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map &&
            pendingEventIds.contains('${raw['event_id'] ?? ''}'.trim()) &&
            _isNativeFxKey('${raw['asset_identity_key'] ?? ''}'))
          '${raw['asset_identity_key'] ?? ''}'.trim(),
    };
    if (pendingAssets.isEmpty) return;

    final invAccount = () {
      final rows = _db.select(
        '''SELECT account_id FROM zar_acct_accounts
           WHERE workspace_id = ? AND system_role = ? LIMIT 1''',
        [workspaceId, ZarAccountSystemRole.inventoryFx],
      );
      if (rows.isEmpty) return 'acct-1300';
      return '${rows.first['account_id'] ?? 'acct-1300'}';
    }();

    for (final key in pendingAssets) {
      final events = [
        for (final r in _db.select(
          '''SELECT event_id, economic_type, effective_at, created_at,
                    posting_seq, sync_status
             FROM zar_acct_events WHERE workspace_id = ?''',
          [workspaceId],
        ))
          {for (final k in r.keys) k: r[k]},
      ]..sort(_compareCanonicalEvents);

      ZarCostBasisLayer? layer;
      var sawPoolEvent = false;
      for (final event in events) {
        if (_syncStatusUnusable('${event['sync_status'] ?? ''}')) continue;
        final eventId = '${event['event_id'] ?? ''}'.trim();
        if (eventId.isEmpty) continue;
        var qtyDelta = ZarExactDecimal.parse('0');
        for (final mv in _db.select(
          '''SELECT quantity_delta, ownership FROM zar_acct_movements
             WHERE workspace_id = ? AND event_id = ? AND asset_identity_key = ?''',
          [workspaceId, eventId, key],
        )) {
          if ('${mv['ownership'] ?? 'owned'}' != 'owned') continue;
          qtyDelta = qtyDelta.add(
            ZarExactDecimal.parseSigned('${mv['quantity_delta'] ?? '0'}'),
          );
        }
        if (qtyDelta.unscaled == BigInt.zero) continue;
        sawPoolEvent = true;
        var invNet = BigInt.zero;
        var sawInv = false;
        for (final line in _db.select(
          '''SELECT l.debit_toman, l.credit_toman, l.asset_identity_key
             FROM zar_acct_journal_lines l
             JOIN zar_acct_journals j ON j.journal_id = l.journal_id
             WHERE l.workspace_id = ? AND j.event_id = ? AND l.account_id = ?''',
          [workspaceId, eventId, invAccount],
        )) {
          var lineAsset = '${line['asset_identity_key'] ?? ''}'.trim();
          if (lineAsset.isEmpty) lineAsset = key;
          if (lineAsset != key) continue;
          sawInv = true;
          invNet += BigInt.parse('${line['debit_toman'] ?? '0'}');
          invNet -= BigInt.parse('${line['credit_toman'] ?? '0'}');
        }
        final type = '${event['economic_type'] ?? ''}'.trim();
        final pending = pendingEventIds.contains(eventId);
        if (qtyDelta.unscaled > BigInt.zero) {
          if (!sawInv || invNet <= BigInt.zero) {
            if (type == 'saleReturn') {
              throw FormatException(
                'برگشت فروش ارز بدون بهای اصلی قابل اثبات نیست ($key).',
              );
            }
            throw FormatException(
              'تحصیل ارز بدون بهای دفترکل قابل اثبات نیست ($key).',
            );
          }
          if (type == 'saleReturn') {
            if (layer == null) {
              throw FormatException(
                'برگشت فروش ارز بدون لایه مبدأ رد شد ($key).',
              );
            }
            final nextQty = ZarExactDecimal.parse(
              layer.remainingQuantity,
            ).add(qtyDelta);
            layer.remainingQuantity = nextQty.toString();
            layer.carryingCostToman += invNet;
          } else {
            layer = ZarMovingWeightedAverage.acquireOnto(
              existing: layer,
              workspaceId: workspaceId,
              asset: ZarAssetIdentity.parse(key),
              acquiredQuantity: qtyDelta.toString(),
              acquisitionCostToman: invNet,
              acquisitionEventId: eventId,
              effectiveAt: DateTime.parse('${event['effective_at']}').toUtc(),
              policy: ZarAccountingPolicy.bootstrapV1,
              method: 'moving_weighted_average',
            );
          }
          continue;
        }

        final sold = ZarExactDecimal.parse(
          qtyDelta.toString().replaceFirst('-', ''),
        );
        if (layer == null) {
          throw FormatException(
            'خروج ارز معلق بدون لایه بهای معتبر رد شد ($key).',
          );
        }
        if (type == 'purchaseReturn' ||
            type == 'fxArConversionReceiptReversal') {
          if (!sawInv || invNet >= BigInt.zero) {
            throw FormatException(
              type == 'fxArConversionReceiptReversal'
                  ? 'برگشت دریافت تبدیل بدون بهای توافقی اصلی قابل اثبات نیست ($key).'
                  : 'برگشت خرید ارز بدون بهای اصلی قابل اثبات نیست ($key).',
            );
          }
          final nextQty = ZarExactDecimal.parse(
            layer.remainingQuantity,
          ).add(ZarExactDecimal.parseSigned('-${sold.toString()}'));
          final nextCarry = layer.carryingCostToman + invNet;
          if (nextQty.unscaled < BigInt.zero || nextCarry < BigInt.zero) {
            throw FormatException(
              type == 'fxArConversionReceiptReversal'
                  ? 'برگشت دریافت تبدیل لایه را نامعتبر می‌کند ($key).'
                  : 'برگشت خرید ارز لایه را نامعتبر می‌کند ($key).',
            );
          }
          layer.remainingQuantity = nextQty.toString();
          layer.carryingCostToman = nextCarry;
          continue;
        }
        final simulated = ZarMovingWeightedAverage.allocateCogs(
          layer: layer,
          soldQuantity: sold.toString(),
        );
        if (pending) {
          if (!sawInv) {
            throw FormatException(
              'تخصیص بهای فروش معلق بدون سطر موجودی رد شد ($key).',
            );
          }
          final posted = -invNet;
          if (posted != simulated) {
            throw FormatException(
              'تخصیص بهای فروش معلق با ترتیب متعارف لایه سرور سازگار نیست ($key).',
            );
          }
        } else if (sawInv && -invNet != simulated) {
          throw FormatException(
            'تخصیص بهای فروش تأییدشده با بازپخش متعارف سازگار نیست ($key).',
          );
        }
      }

      if (!sawPoolEvent) continue;
      if (layer == null) {
        throw FormatException('بازپخش لایه بهای ارز ممکن نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled <
              BigInt.zero ||
          layer.carryingCostToman < BigInt.zero) {
        throw FormatException('اثر معلق ارز با لایه سرور سازگار نیست ($key).');
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).unscaled ==
              BigInt.zero &&
          layer.carryingCostToman != BigInt.zero) {
        throw FormatException(
          'لایه ارز با مقدار صفر و بهای باقی‌مانده رد شد ($key).',
        );
      }

      final layerRows = _db.select(
        '''SELECT * FROM zar_acct_cost_basis
           WHERE workspace_id = ? AND asset_identity_key = ?''',
        [workspaceId, key],
      );
      if (layerRows.length > 1) {
        throw FormatException('لایه بهای ارز سرور مبهم است ($key).');
      }
      final unitCost =
          ZarExactDecimal.parse(layer.remainingQuantity).unscaled == BigInt.zero
          ? '0'
          : ZarExactDecimal.parse(layer.carryingCostToman.toString())
                .divide(
                  ZarExactDecimal.parse(layer.remainingQuantity),
                  decimalPlaces: 0,
                )
                .toString();
      if (layerRows.isEmpty) {
        final payload = layer.toMap();
        _db.execute(
          '''INSERT INTO zar_acct_cost_basis(
               basis_id, workspace_id, asset_identity_key, quantity,
               unit_cost_toman, method, payload_json
             ) VALUES (?,?,?,?,?,?,?)''',
          [
            payload['layerId'],
            workspaceId,
            key,
            layer.remainingQuantity,
            unitCost,
            payload['method'],
            jsonEncode(payload),
          ],
        );
        continue;
      }
      final row = layerRows.single;
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json']}') as Map,
      );
      payload['remainingQuantity'] = layer.remainingQuantity;
      payload['carryingCostToman'] = layer.carryingCostToman.toString();
      _db.execute(
        '''UPDATE zar_acct_cost_basis
           SET quantity = ?, unit_cost_toman = ?, payload_json = ?
           WHERE workspace_id = ? AND basis_id = ?''',
        [
          layer.remainingQuantity,
          unitCost,
          jsonEncode(payload),
          workspaceId,
          row['basis_id'],
        ],
      );
    }
  }

  /// Historical remaining for a receivable after fulfilments up to [asOf].
  BigInt receivableAsOf({
    required String workspaceId,
    required String personId,
    required DateTime asOf,
  }) {
    final obls = _db.select(
      '''
SELECT obligation_id, opened_quantity, opened_at FROM zar_acct_obligations
WHERE workspace_id = ? AND person_id = ? AND direction = 'receive'
  AND asset_identity_key = 'currency:TOMAN'
''',
      [workspaceId, personId],
    );
    var total = BigInt.zero;
    final asOfMs = asOf.toUtc().millisecondsSinceEpoch;
    for (final o in obls) {
      final openedAt = DateTime.parse(o['opened_at'] as String).toUtc();
      if (openedAt.millisecondsSinceEpoch > asOfMs) continue;
      var rem = BigInt.parse(o['opened_quantity'] as String);
      final fuls = _db.select(
        '''
SELECT quantity, at FROM zar_acct_obligation_fulfilments
WHERE obligation_id = ? AND workspace_id = ?
''',
        [o['obligation_id'], workspaceId],
      );
      for (final f in fuls) {
        final at = DateTime.parse(f['at'] as String).toUtc();
        if (at.millisecondsSinceEpoch <= asOfMs) {
          rem -= BigInt.parse(f['quantity'] as String);
        }
      }
      if (rem > BigInt.zero) total += rem;
    }
    return total;
  }

  /// Load durable ledger rows into an in-memory store (SQLite is source of truth).
  /// Does not grant membership from historical actorId values.
  void hydrateInto(ZarAccountingLedgerStore store) {
    final ws = store.workspaceId;
    store.accounts.clear();
    store.events.clear();
    store.journals.clear();
    store.movements.clear();
    store.obligations.clear();
    store.obligationFulfilments.clear();
    store.eventTx14Bookings.clear();
    store.eventOriginalEventIds.clear();
    store.eventCommandPayloads.clear();
    store.costLayers.clear();
    store.audits.clear();
    store.idempotencyToEventId.clear();
    store.idempotencyFingerprint.clear();
    store.eventSyncStatus.clear();
    store.receiptByIdempotencyKey.clear();
    store.periods.clear();
    store.openPeriod = null;

    final accountRows = _db.select(
      'SELECT * FROM zar_acct_accounts WHERE workspace_id = ?',
      [ws],
    );
    for (final r in accountRows) {
      final a = ZarAccount(
        accountId: r['account_id'] as String,
        workspaceId: r['workspace_id'] as String,
        code: r['code'] as String,
        name: r['name'] as String,
        accountType: ZarAccountType.values.byName(r['account_type'] as String),
        normalBalance: ZarNormalBalance.values.byName(
          r['normal_balance'] as String,
        ),
        parentAccountId: r['parent_account_id'] as String?,
        controlAccount: (r['control_account'] as int) == 1,
        systemRole: r['system_role'] as String?,
        postingAllowed: (r['posting_allowed'] as int) == 1,
        active: (r['active'] as int) == 1,
      );
      store.accounts[a.accountId] = a;
    }
    store.ensureInventoryCoinRole();
    store.ensureInventorySilverRole();

    final policyRows = _db.select(
      'SELECT payload_json FROM zar_acct_policies WHERE workspace_id = ? ORDER BY version DESC LIMIT 1',
      [ws],
    );
    if (policyRows.isNotEmpty) {
      store.policy = ZarAccountingPolicy.fromMap(
        Map<String, Object?>.from(
          jsonDecode(policyRows.first['payload_json'] as String) as Map,
        ),
      );
    }

    final periodRows = _db.select(
      'SELECT * FROM zar_acct_periods WHERE workspace_id = ? ORDER BY starts_at ASC',
      [ws],
    );
    for (final p in periodRows) {
      final period = ZarAccountingOpenPeriod(
        periodId: p['period_id'] as String,
        workspaceId: p['workspace_id'] as String,
        label: p['label'] as String,
        startsAt: DateTime.parse(p['starts_at'] as String).toUtc(),
        endsAt: DateTime.parse(p['ends_at'] as String).toUtc(),
        locked: (p['locked'] as int) == 1,
      );
      store.periods.add(period);
      if (store.openPeriod == null && !period.locked) {
        store.openPeriod = period;
      }
    }
    store.openPeriod ??= store.periods.isEmpty ? null : store.periods.last;
    _hydrateC4LabAuthorization(store);

    final eventRows = _db.select(
      'SELECT * FROM zar_acct_events WHERE workspace_id = ?',
      [ws],
    );
    for (final r in eventRows) {
      final event = ZarAccountingEvent(
        eventId: r['event_id'] as String,
        workspaceId: r['workspace_id'] as String,
        idempotencyKey: r['idempotency_key'] as String,
        payloadFingerprint: r['payload_fingerprint'] as String,
        economicType: ZarSettlementEconomicType.values.byName(
          r['economic_type'] as String,
        ),
        effectiveAt: DateTime.parse(r['effective_at'] as String).toUtc(),
        createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
        actorId: r['actor_id'] as String,
      );
      store.events[event.eventId] = event;
      try {
        final payload = Map<String, Object?>.from(
          jsonDecode('${r['payload_json'] ?? '{}'}') as Map,
        );
        store.rememberEventPayloadAuthority(event.eventId, payload);
      } on Object {
        throw FormatException(
          'hydrate: event payload is not authoritative JSON: ${event.eventId}',
        );
      }
      store.idempotencyToEventId[event.idempotencyKey] = event.eventId;
      store.idempotencyFingerprint[event.idempotencyKey] =
          event.payloadFingerprint;
      store.eventSyncStatus[event.eventId] =
          (r['sync_status'] as String?) ??
          ZarAccountingLedgerStore.syncAcknowledged;
    }

    final lineRows = _db.select(
      '''SELECT * FROM zar_acct_journal_lines WHERE workspace_id = ?
         ORDER BY journal_id ASC, position ASC''',
      [ws],
    );
    final linesByJournal = <String, List<ZarJournalLine>>{};
    for (final r in lineRows) {
      final jid = r['journal_id'] as String;
      final qtyRaw = r['quantity_json'] as String?;
      linesByJournal
          .putIfAbsent(jid, () => [])
          .add(
            ZarJournalLine(
              lineId: r['line_id'] as String,
              accountId: r['account_id'] as String,
              debitToman: BigInt.parse(r['debit_toman'] as String),
              creditToman: BigInt.parse(r['credit_toman'] as String),
              personId: r['person_id'] as String?,
              cashboxId: r['cashbox_id'] as String?,
              branchId: r['branch_id'] as String?,
              assetIdentityKey: r['asset_identity_key'] as String?,
              quantity: qtyRaw == null
                  ? null
                  : ZarAssetQuantity.fromMap(
                      Map<String, Object?>.from(jsonDecode(qtyRaw) as Map),
                    ),
              originalCurrencyCode: r['original_currency_code'] as String?,
              valuationRate: r['valuation_rate'] as String?,
              valuationDate: r['valuation_date'] == null
                  ? null
                  : DateTime.parse(r['valuation_date'] as String).toUtc(),
              valuationBasis: r['valuation_basis'] as String?,
              sourceDocumentId: r['source_document_id'] as String?,
              memo: r['memo'] as String?,
            ),
          );
    }

    final journalRows = _db.select(
      'SELECT * FROM zar_acct_journals WHERE workspace_id = ?',
      [ws],
    );
    for (final r in journalRows) {
      final jid = r['journal_id'] as String;
      final lines = linesByJournal[jid] ?? const <ZarJournalLine>[];
      if (lines.isEmpty) {
        throw FormatException('hydrate: journal without lines: $jid');
      }
      final journal = ZarJournalEntry(
        journalId: jid,
        workspaceId: r['workspace_id'] as String,
        eventId: r['event_id'] as String,
        documentNumber: r['document_number'] as String,
        effectiveAt: DateTime.parse(r['effective_at'] as String).toUtc(),
        createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
        periodId: r['period_id'] as String,
        status: ZarJournalStatus.values.byName(r['status'] as String),
        policyVersion: r['policy_version'] as String,
        actorId: r['actor_id'] as String,
        lines: List<ZarJournalLine>.unmodifiable(lines),
        reversesJournalId: r['reverses_journal_id'] as String?,
        memo: r['memo'] as String?,
      );
      store.journals[journal.journalId] = journal;
    }

    final oblRows = _db.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE workspace_id = ?',
      [ws],
    );
    for (final r in oblRows) {
      final o = ZarTradeObligation.fromMap(
        Map<String, Object?>.from(
          jsonDecode(r['payload_json'] as String) as Map,
        ),
      );
      store.obligations[o.obligationId] = o;
    }

    final fulRows = _db.select(
      '''SELECT fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
         FROM zar_acct_obligation_fulfilments WHERE workspace_id = ?''',
      [ws],
    );
    for (final r in fulRows) {
      final payloadRaw = r['payload_json'];
      final payload = payloadRaw == null || '$payloadRaw'.trim().isEmpty
          ? <String, Object?>{}
          : (payloadRaw is Map
                ? Map<String, Object?>.from(payloadRaw)
                : Map<String, Object?>.from(jsonDecode('$payloadRaw') as Map));
      store.obligationFulfilments.add(
        ZarObligationFulfilment(
          fulfilmentId: r['fulfilment_id'] as String,
          obligationId: r['obligation_id'] as String,
          workspaceId: r['workspace_id'] as String,
          eventId: r['event_id'] as String,
          quantity: r['quantity'] as String,
          at: DateTime.parse(r['at'] as String).toUtc(),
          before: payload['before']?.toString(),
          after: payload['after']?.toString(),
        ),
      );
    }

    final moveRows = _db.select(
      'SELECT * FROM zar_acct_movements WHERE workspace_id = ?',
      [ws],
    );
    for (final r in moveRows) {
      final m = ZarPhysicalAssetMovement(
        movementId: r['movement_id'] as String,
        workspaceId: r['workspace_id'] as String,
        eventId: r['event_id'] as String,
        cashboxId: r['cashbox_id'] as String,
        assetIdentity: ZarAssetIdentity.parse(
          r['asset_identity_key'] as String,
        ),
        quantityDelta: r['quantity_delta'] as String,
        ownership: ZarOwnershipKind.values.byName(r['ownership'] as String),
        effectiveAt: DateTime.parse(r['effective_at'] as String).toUtc(),
        costBasisRef: r['cost_basis_ref'] as String?,
        transferGroupId: r['transfer_group_id'] as String?,
      );
      store.movements[m.movementId] = m;
    }

    final receiptRows = _db.select(
      'SELECT * FROM zar_acct_receipts WHERE workspace_id = ?',
      [ws],
    );
    for (final r in receiptRows) {
      final key = r['idempotency_key'] as String;
      store.receiptByIdempotencyKey[key] = {
        'receiptId': r['receipt_id'],
        'eventId': r['event_id'],
        'idempotencyKey': key,
        'payloadFingerprint': r['payload_fingerprint'],
        'postedAt': r['posted_at'],
        'replayed': (r['replayed'] as int) == 1,
        'payload': jsonDecode(r['payload_json'] as String),
      };
    }

    final costRows = _db.select(
      'SELECT payload_json FROM zar_acct_cost_basis WHERE workspace_id = ?',
      [ws],
    );
    for (final r in costRows) {
      final layer = ZarCostBasisLayer.fromMap(
        Map<String, Object?>.from(
          jsonDecode(r['payload_json'] as String) as Map,
        ),
      );
      store.costLayers[layer.layerId] = layer;
    }

    final auditRows = _db.select(
      'SELECT * FROM zar_acct_audits WHERE workspace_id = ? ORDER BY at ASC',
      [ws],
    );
    for (final r in auditRows) {
      store.audits.add(
        ZarAuditEvent(
          auditId: r['audit_id'] as String,
          workspaceId: r['workspace_id'] as String,
          eventId: r['event_id'] as String,
          actorId: r['actor_id'] as String,
          action: r['action'] as String,
          at: DateTime.parse(r['at'] as String).toUtc(),
          detail: r['detail'] as String?,
        ),
      );
    }

    _hydrateJewelryCatalog(store, ws);
    _hydrateE2hCatalog(store, ws);
    if (store.manufacturedPurchaseAuthority != null &&
        store.manufacturedAuthSession != null) {
      ZarManufacturedTx14Reconstruct.validate(store);
    }

    if (local != null) {
      final codes = _db.select(
        'SELECT code FROM zar_currency_types WHERE archived = 0',
      );
      store.trustConfiguredCurrencies([
        for (final row in codes) '${row['code']}',
      ]);
    }
    validateDurableMeltedBindings(ws);
  }

  /// Read a previously committed receipt payload directly from SQLite.
  Map<String, Object?>? loadReceiptByIdempotencyKey({
    required String workspaceId,
    required String idempotencyKey,
  }) {
    final rows = _db.select(
      '''SELECT * FROM zar_acct_receipts
         WHERE workspace_id = ? AND idempotency_key = ? LIMIT 1''',
      [workspaceId, idempotencyKey],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return {
      'receiptId': r['receipt_id'],
      'eventId': r['event_id'],
      'idempotencyKey': r['idempotency_key'],
      'payloadFingerprint': r['payload_fingerprint'],
      'postedAt': r['posted_at'],
      'replayed': (r['replayed'] as int) == 1,
      'payload': jsonDecode(r['payload_json'] as String),
    };
  }

  bool hasAccounts(String workspaceId) {
    final rows = _db.select(
      'SELECT 1 AS x FROM zar_acct_accounts WHERE workspace_id = ? LIMIT 1',
      [workspaceId],
    );
    return rows.isNotEmpty;
  }

  void saveIndustryConfig(String workspaceId, Map<String, Object?> payload) {
    _db.execute(
      'INSERT OR REPLACE INTO zar_acct_industry_config(workspace_id, payload_json, updated_at) VALUES (?,?,?)',
      [
        workspaceId,
        jsonEncode(payload),
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  void upsertMarketRateQuote(ZarMarketRateQuote quote) {
    _db.execute(
      '''INSERT OR REPLACE INTO zar_acct_market_rates(
        quote_id, workspace_id, asset_identity_key, unit_price_toman,
        quoted_at, source_kind, fineness, unit_label, source_label, actor_id,
        direction
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
      [
        quote.quoteId,
        quote.workspaceId,
        quote.assetIdentity.key,
        quote.unitPriceToman.toString(),
        quote.quotedAt.toUtc().toIso8601String(),
        quote.sourceKind.name,
        quote.fineness,
        quote.unitLabel,
        ZarMarketRateQuote.encodePersistedSourceLabel(
          sourceLabel: quote.sourceLabel,
          direction: quote.direction,
        ),
        quote.actorId,
        ZarMarketRateQuote.resolvePersistedDirection(
          explicitDirection: quote.direction,
          sourceLabel: quote.sourceLabel,
        ),
      ],
    );
  }

  List<ZarMarketRateQuote> listMarketRateQuotes(String workspaceId) {
    final rows = _db.select(
      '''SELECT * FROM zar_acct_market_rates
         WHERE workspace_id = ?
         ORDER BY quoted_at ASC''',
      [workspaceId],
    );
    return [
      for (final r in rows)
        ZarMarketRateQuote(
          quoteId: r['quote_id']! as String,
          workspaceId: r['workspace_id']! as String,
          assetIdentity: ZarAssetIdentity.parse(
            r['asset_identity_key']! as String,
          ),
          unitPriceToman: BigInt.parse(r['unit_price_toman']! as String),
          quotedAt: DateTime.parse(r['quoted_at']! as String).toUtc(),
          sourceKind: ZarMarketRateSourceKind.values.byName(
            r['source_kind']! as String,
          ),
          fineness: r['fineness'] as String?,
          unitLabel: (r['unit_label'] as String?) ?? 'g',
          sourceLabel: ZarMarketRateQuote.decodePersistedSourceLabel(
            r['source_label'] as String?,
          ).sourceLabel,
          actorId: r['actor_id'] as String?,
          direction: ZarMarketRateQuote.resolvePersistedDirection(
            explicitDirection: r['direction'] as String?,
            sourceLabel: r['source_label'] as String?,
          ),
        ),
    ];
  }

  Map<String, Object?>? loadIndustryConfig(String workspaceId) {
    final rows = _db.select(
      'SELECT payload_json FROM zar_acct_industry_config WHERE workspace_id = ?',
      [workspaceId],
    );
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(
      jsonDecode(rows.first['payload_json'] as String) as Map,
    );
  }

  /// E2-B1 authorized catalog write — typed mgold only; atomic vs existing
  /// catalog integrity. Returns the verified sealed record (no post-commit
  /// re-hydration of the full catalog).
  ZarManufacturedPieceRecord insertAuthorizedManufacturedCatalogRow({
    required ZarManufacturedPieceRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) {
    _requireManufacturedCatalogOwnerWrite(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
      record: record,
    );
    final identityKey = record.identity.key;
    final workspaceId = boundWorkspaceId.trim();
    final payload = record.toMap();
    if (payload['workspaceId'] != workspaceId ||
        payload['identityKey'] != identityKey) {
      throw const FormatException(
        'کلید هویت/فضای کاری با payload هم‌خوان نیست.',
      );
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      // Validate existing durable rows before mutation — corrupt catalog
      // fails closed without inserting the new piece.
      final existing = _hydrateManufacturedCatalogRecords(workspaceId);
      if (existing.containsKey(identityKey)) {
        throw const FormatException('هویت قطعه تکراری است.');
      }
      _db.execute(
        '''INSERT INTO zar_acct_mgold_catalog(
             workspace_id, identity_key, payload_json, sealed_at, actor_id
           ) VALUES (?,?,?,?,?)''',
        [
          workspaceId,
          identityKey,
          jsonEncode(payload),
          record.sealedAt.toUtc().toIso8601String(),
          actorId,
        ],
      );
      final verify = _db.select(
        '''SELECT payload_json FROM zar_acct_mgold_catalog
           WHERE workspace_id = ? AND identity_key = ?''',
        [workspaceId, identityKey],
      );
      if (verify.isEmpty) {
        throw const FormatException(
          'پایداری کاتالوگ طلای ساخته‌شده ناموفق بود.',
        );
      }
      final roundTrip = ZarManufacturedPieceRecord.fromMap(
        Map<String, Object?>.from(
          jsonDecode(verify.first['payload_json'] as String) as Map,
        ),
      );
      if (roundTrip.identity.key != identityKey ||
          roundTrip.workspaceId != workspaceId) {
        throw const FormatException(
          'پایداری کاتالوگ طلای ساخته‌شده ناموفق بود.',
        );
      }
      // Full catalog still hydrates after insert (atomic integrity).
      _hydrateManufacturedCatalogRecords(workspaceId);
      _db.execute('COMMIT');
      return roundTrip;
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore rollback errors
      }
      rethrow;
    }
  }

  /// Application-facing authorized single-row catalog read.
  ZarManufacturedPieceRecord? loadAuthorizedManufacturedCatalogRow({
    required String boundWorkspaceId,
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireManufacturedCatalogRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final records = _hydrateManufacturedCatalogRecords(boundWorkspaceId.trim());
    return records[identityKey.trim()];
  }

  /// Application-facing authorized catalog list/read.
  Map<String, ZarManufacturedPieceRecord> loadAuthorizedManufacturedCatalog({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireManufacturedCatalogRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    return Map.unmodifiable(
      _hydrateManufacturedCatalogRecords(boundWorkspaceId.trim()),
    );
  }

  void _requireManufacturedCatalogRead({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    final ws = boundWorkspaceId.trim();
    if (ws.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    final bound = trustedPermissions.workspaceId;
    if (bound == null || bound.trim().isEmpty) {
      throw const FormatException('مجوز بدون workspace معتبر رد شد.');
    }
    if (bound.trim() != ws) {
      throw const FormatException('دسترسی بین workspace مجاز نیست.');
    }
    if (trustedPermissions.userId.trim() != actorId.trim()) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    final role = trustedPermissions.role?.trim();
    if (role == null || role.isEmpty) {
      throw const FormatException('عضویت workspace معتبر نیست.');
    }
    if (!trustedPermissions.canViewSensitiveFinancial) {
      throw const FormatException(
        'دسترسی کاتالوگ طلای ساخته‌شده بدون مجوز مالی رد شد.',
      );
    }
  }

  void _requireManufacturedCatalogOwnerWrite({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required ZarManufacturedPieceRecord record,
  }) {
    _requireManufacturedCatalogRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    if (trustedPermissions.role != 'owner' ||
        !trustedPermissions.canPostManualJournal) {
      throw const FormatException(
        'ایجاد کاتالوگ طلای ساخته‌شده فقط برای مالک مجاز است.',
      );
    }
    if (!record.identity.isManufacturedGold) {
      throw const FormatException('رکورد قطعه فقط برای هویت mgold مجاز است.');
    }
    if (record.workspaceId.trim() != boundWorkspaceId.trim()) {
      throw const FormatException('رکورد متعلق به فضای کاری دیگری است.');
    }
  }

  /// Fail-closed typed hydrate of durable catalog rows (internal).
  Map<String, ZarManufacturedPieceRecord> _hydrateManufacturedCatalogRecords(
    String workspaceId,
  ) {
    final rows = _db.select(
      '''SELECT identity_key, payload_json FROM zar_acct_mgold_catalog
         WHERE workspace_id = ?''',
      [workspaceId],
    );
    final out = <String, ZarManufacturedPieceRecord>{};
    for (final r in rows) {
      final key = r['identity_key'] as String;
      final id = ZarAssetIdentity.parse(key);
      if (!id.isManufacturedGold) {
        throw const FormatException('کلید کاتالوگ باید هویت mgold باشد.');
      }
      final map = Map<String, Object?>.from(
        jsonDecode(r['payload_json'] as String) as Map,
      );
      final record = ZarManufacturedPieceRecord.fromMap(map);
      if (record.identity.key != key ||
          record.workspaceId.trim() != workspaceId.trim()) {
        throw const FormatException(
          'هیدریشن کاتالوگ با کلید/workspace ناسازگار است.',
        );
      }
      out[key] = record;
    }
    return out;
  }

  // --- E2-C1 melted lot / assay provenance (non-financial metadata) ---

  void _requireMeltedLotRead({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    final ws = boundWorkspaceId.trim();
    if (ws.isEmpty) {
      throw const FormatException('شناسه فضای کاری نامعتبر است.');
    }
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    final bound = trustedPermissions.workspaceId;
    if (bound == null || bound.trim().isEmpty) {
      throw const FormatException('مجوز بدون workspace معتبر رد شد.');
    }
    if (bound.trim() != ws) {
      throw const FormatException('دسترسی بین workspace مجاز نیست.');
    }
    if (trustedPermissions.userId.trim() != actorId.trim()) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    final role = trustedPermissions.role?.trim();
    if (role == null || role.isEmpty) {
      throw const FormatException('عضویت workspace معتبر نیست.');
    }
    if (!trustedPermissions.canViewSensitiveFinancial) {
      throw const FormatException(
        'دسترسی محمولهٔ آب‌شده بدون مجوز مالی رد شد.',
      );
    }
  }

  void _requireMeltedLotOwnerWrite({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireMeltedLotRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    if (trustedPermissions.role != 'owner' ||
        !trustedPermissions.canPostManualJournal) {
      throw const FormatException(
        'ثبت محموله/ری‌گیری آب‌شده فقط برای مالک مجاز است.',
      );
    }
  }

  /// Authoritative cashbox: CoA cashbox account must exist for the workspace.
  void _requireAuthoritativeMeltedCashbox({
    required String workspaceId,
    required String cashboxId,
  }) {
    final id = cashboxId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه صندوق/مکان الزامی است.');
    }
    final accountId = 'acct-cashbox-$id';
    final rows = _db.select(
      '''SELECT 1 AS x FROM zar_acct_accounts
         WHERE workspace_id = ? AND account_id = ? LIMIT 1''',
      [workspaceId, accountId],
    );
    if (rows.isEmpty) {
      throw const FormatException(
        'صندوق/مکان در فضای کاری یافت نشد یا مرجع نامعتبر است.',
      );
    }
  }

  /// Fail-closed eligibility for **new** C1 melted observational writes.
  ///
  /// Missing industry config is rejected (I1). Do not inherit the E2-A
  /// financial legacy-null allowance — new C1 provenance writes require an
  /// authoritative melted-eligible configuration. Historical read/restore
  /// paths do not call this gate.
  void _requireMeltedAssetEligible({
    required String workspaceId,
    required String economicAssetKey,
  }) {
    final identity = ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(
      economicAssetKey,
    );
    final raw = loadIndustryConfig(workspaceId);
    if (raw == null) {
      throw const FormatException(
        'پیکربندی صنفی برای ثبت محمولهٔ آب‌شده موجود نیست.',
      );
    }
    final caps = ZarWorkspaceCapabilities.fromMap(raw);
    if (!caps.configuredActivities.contains(ZarBusinessActivity.meltedGold)) {
      throw const FormatException(
        'فعالیت طلای آب‌شده در پیکربندی صنفی این فضا فعال نیست.',
      );
    }
    final profile = ZarBusinessProfile(
      workspaceId: workspaceId,
      capabilities: caps,
      userPreferences: ZarUserExperiencePreferences.newUserDefaults(),
    );
    final snap = ZarOperationalCapabilityQuery.resolve(profile);
    if (!snap.allowsNewTradingFor(identity)) {
      throw const FormatException(
        'دارایی اقتصادی برای محمولهٔ آب‌شده در این پروفایل صنفی مجاز نیست.',
      );
    }
  }

  Map<String, ZarMeltedLotRecord> _hydrateMeltedLots(String workspaceId) {
    final rows = _db.select(
      '''SELECT lot_id, payload_json FROM zar_acct_melted_lots
         WHERE workspace_id = ?''',
      [workspaceId],
    );
    final out = <String, ZarMeltedLotRecord>{};
    for (final r in rows) {
      final lotId = r['lot_id'] as String;
      final map = Map<String, Object?>.from(
        jsonDecode(r['payload_json'] as String) as Map,
      );
      final record = ZarMeltedLotRecord.fromMap(map);
      if (record.lotId != lotId ||
          record.workspaceId.trim() != workspaceId.trim()) {
        throw const FormatException(
          'هیدریشن محمولهٔ آب‌شده با کلید/workspace ناسازگار است.',
        );
      }
      out[lotId] = record;
    }
    return out;
  }

  List<ZarMeltedAssayRecord> _hydrateMeltedAssaysForLot({
    required String workspaceId,
    required String lotId,
    required String declaredFineness,
  }) {
    final rows = _db.select(
      '''SELECT assay_id, payload_json, content_fingerprint FROM zar_acct_melted_assays
         WHERE workspace_id = ? AND lot_id = ?
         ORDER BY recorded_at ASC, assay_id ASC''',
      [workspaceId, lotId],
    );
    final out = <ZarMeltedAssayRecord>[];
    for (final r in rows) {
      final assayId = r['assay_id'] as String;
      final map = Map<String, Object?>.from(
        jsonDecode(r['payload_json'] as String) as Map,
      );
      final record = ZarMeltedAssayRecord.fromMap(map);
      if (record.assayId != assayId ||
          record.workspaceId.trim() != workspaceId.trim() ||
          record.lotId != lotId) {
        throw const FormatException('هیدریشن ری‌گیری آب‌شده ناسازگار است.');
      }
      final colFp = (r['content_fingerprint'] as String?)?.trim() ?? '';
      final derived = ZarMeltedLotContract.fingerprintOf(record);
      if (colFp.isEmpty ||
          record.contentFingerprint != derived ||
          colFp != derived) {
        throw const FormatException('اثرانگشت ری‌گیری ذخیره‌شده ناسازگار است.');
      }
      out.add(record);
    }
    ZarMeltedLotContract.assertAssayHistoryIntegrity(
      out,
      workspaceId: workspaceId,
      lotId: lotId,
      declaredFineness: declaredFineness,
    );
    return out;
  }

  /// Authorized create of an observational melted lot (no financial effects).
  ///
  /// When [alreadyInTransaction] is true the caller owns BEGIN/COMMIT so a
  /// later rejected compound can roll the lot back with accounting/ops/outbox.
  ZarMeltedLotRecord insertAuthorizedMeltedLot({
    required ZarMeltedLotRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
    bool alreadyInTransaction = false,
  }) {
    _requireMeltedLotOwnerWrite(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final ws = boundWorkspaceId.trim();
    final actor = actorId.trim();
    // Exact canonical identity: no pad/normalize-on-write mismatch vs restore.
    if (boundWorkspaceId != ws || record.workspaceId != ws) {
      throw const FormatException('رکورد متعلق به فضای کاری دیگری است.');
    }
    if (actorId != actor || record.actorId != actor) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    if (record.assayMismatchNoted) {
      throw const FormatException(
        'پرچم ناهم‌خوانی ری‌گیری در ایجاد محموله جعلی است و رد شد.',
      );
    }
    if (record.originalLotId != null &&
        record.originalLotId!.trim().isNotEmpty) {
      throw const FormatException(
        'ارجاع محمولهٔ والد در C1 مجاز نیست تا بستهٔ جداگانه تأیید شود.',
      );
    }
    ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(
      record.economicAssetKey,
    );
    _requireAuthoritativeMeltedCashbox(
      workspaceId: ws,
      cashboxId: record.cashboxId,
    );
    _requireMeltedAssetEligible(
      workspaceId: ws,
      economicAssetKey: record.economicAssetKey,
    );
    if (!alreadyInTransaction) {
      _db.execute('BEGIN IMMEDIATE');
    }
    try {
      final existing = _hydrateMeltedLots(ws);
      if (existing.containsKey(record.lotId)) {
        throw const FormatException('شناسه محموله تکراری است.');
      }
      final payload = record.toMap();
      _db.execute(
        '''INSERT INTO zar_acct_melted_lots(
             workspace_id, lot_id, payload_json, created_at, actor_id
           ) VALUES (?,?,?,?,?)''',
        [
          ws,
          record.lotId,
          jsonEncode(payload),
          record.createdAt.toUtc().toIso8601String(),
          actor,
        ],
      );
      final verify = _db.select(
        '''SELECT payload_json FROM zar_acct_melted_lots
           WHERE workspace_id = ? AND lot_id = ?''',
        [ws, record.lotId],
      );
      if (verify.isEmpty) {
        throw const FormatException('پایداری محمولهٔ آب‌شده ناموفق بود.');
      }
      final roundTrip = ZarMeltedLotRecord.fromMap(
        Map<String, Object?>.from(
          jsonDecode(verify.first['payload_json'] as String) as Map,
        ),
      );
      if (!alreadyInTransaction) {
        _db.execute('COMMIT');
      }
      return roundTrip;
    } catch (e) {
      if (!alreadyInTransaction) {
        try {
          _db.execute('ROLLBACK');
        } on Object {
          // ignore
        }
      }
      rethrow;
    }
  }

  ZarMeltedLotRecord? loadAuthorizedMeltedLot({
    required String boundWorkspaceId,
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireMeltedLotRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    return _hydrateMeltedLots(boundWorkspaceId.trim())[lotId.trim()];
  }

  Map<String, ZarMeltedLotRecord> loadAuthorizedMeltedLots({
    required String boundWorkspaceId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireMeltedLotRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    return Map.unmodifiable(_hydrateMeltedLots(boundWorkspaceId.trim()));
  }

  /// Append-only assay with internally derived fingerprint + lifecycle gates.
  ZarMeltedAssayRecord appendAuthorizedMeltedAssay({
    required ZarMeltedAssayRecord record,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) {
    _requireMeltedLotOwnerWrite(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final ws = boundWorkspaceId.trim();
    final actor = actorId.trim();
    // Exact canonical identity: no pad/normalize-on-write mismatch vs restore.
    if (boundWorkspaceId != ws || record.workspaceId != ws) {
      throw const FormatException('رکورد متعلق به فضای کاری دیگری است.');
    }
    if (actorId != actor || record.actorId != actor) {
      throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
    }
    if (record.status == ZarMeltedAssayStatus.superseded) {
      throw const FormatException('وضعیت superseded قابل درج مستقیم نیست.');
    }

    _db.execute('BEGIN IMMEDIATE');
    try {
      final lots = _hydrateMeltedLots(ws);
      final lot = lots[record.lotId];
      if (lot == null) {
        throw const FormatException('محموله یافت نشد.');
      }
      if (lot.declaredFineness != record.declaredFinenessContext) {
        throw const FormatException('بافت عیار اعلامی با محموله هم‌خوان نیست.');
      }

      final existingAssay = _db.select(
        '''SELECT payload_json, content_fingerprint FROM zar_acct_melted_assays
           WHERE workspace_id = ? AND assay_id = ?''',
        [ws, record.assayId],
      );
      if (existingAssay.isNotEmpty) {
        final row = existingAssay.first;
        final prior = ZarMeltedAssayRecord.fromMap(
          Map<String, Object?>.from(
            jsonDecode(row['payload_json'] as String) as Map,
          ),
        );
        final colFp = row['content_fingerprint'] as String;
        final derivedPrior = ZarMeltedLotContract.fingerprintOf(prior);
        if (prior.contentFingerprint != derivedPrior || colFp != derivedPrior) {
          throw const FormatException(
            'اثرانگشت ری‌گیری ذخیره‌شده ناسازگار است.',
          );
        }
        // Exact logical replay only — same hash with changed payload is reject.
        if (!ZarMeltedLotContract.sameAssayLogicalIdentity(prior, record)) {
          throw const FormatException('کلید ری‌گیری با محتوای متفاوت رد شد.');
        }
        _db.execute('COMMIT');
        return prior;
      }

      final history = _hydrateMeltedAssaysForLot(
        workspaceId: ws,
        lotId: record.lotId,
        declaredFineness: lot.declaredFineness,
      );
      final current = ZarMeltedLotContract.currentAssay(history);

      if (record.supersedesAssayId != null) {
        final sid = record.supersedesAssayId!.trim();
        final prior = history.where((a) => a.assayId == sid).toList();
        if (prior.isEmpty) {
          throw const FormatException('ری‌گیری قبلی برای جایگزینی یافت نشد.');
        }
        if (prior.single.lotId != record.lotId ||
            prior.single.workspaceId.trim() != ws) {
          throw const FormatException('جایگزینی بین محموله/workspace رد شد.');
        }
        if (prior.single.status != ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'فقط ری‌گیری confirmed قابل superseded شدن است.',
          );
        }
        // Must supersede the *current* confirmed observation — not an older one.
        if (current == null ||
            current.assayId != sid ||
            current.status != ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'جایگزینی فقط برای ری‌گیری تأییدشدهٔ جاری مجاز است.',
          );
        }
        if (record.status != ZarMeltedAssayStatus.pending &&
            record.status != ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'جایگزینی فقط با مشاهدهٔ pending یا confirmed جدید مجاز است.',
          );
        }
      } else if (record.status == ZarMeltedAssayStatus.confirmed ||
          record.status == ZarMeltedAssayStatus.rejected) {
        if (current == null || current.status != ZarMeltedAssayStatus.pending) {
          throw const FormatException('گذار ری‌گیری فقط از pending مجاز است.');
        }
      } else if (record.status == ZarMeltedAssayStatus.pending) {
        if (current?.status == ZarMeltedAssayStatus.pending) {
          throw const FormatException(
            'شاخهٔ pending موازی رد شد؛ یک مشاهدهٔ باز کافی است.',
          );
        }
        if (current?.status == ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'برای جایگزینی ری‌گیری تأییدشده، supersedesAssayId الزامی است.',
          );
        }
      }

      // Authoritative monotonic append clock — observation time stays in assayAt.
      final recordedAt = nextMonotonicAssayRecordedAt(history);
      final fp = ZarMeltedLotContract.deriveAssayFingerprint(
        workspaceId: ws,
        assayId: record.assayId,
        lotId: record.lotId,
        declaredFinenessContext: record.declaredFinenessContext,
        status: record.status,
        actorId: actor,
        recordedAt: recordedAt,
        assayedFineness: record.assayedFineness,
        assayCode: record.assayCode,
        assayLab: record.assayLab,
        assayAt: record.assayAt,
        supersedesAssayId: record.supersedesAssayId,
      );
      final sealed = ZarMeltedAssayRecord(
        workspaceId: ws,
        assayId: record.assayId,
        lotId: record.lotId,
        declaredFinenessContext: record.declaredFinenessContext,
        status: record.status,
        actorId: actor,
        recordedAt: recordedAt,
        assayedFineness: record.assayedFineness,
        assayCode: record.assayCode,
        assayLab: record.assayLab,
        assayAt: record.assayAt,
        supersedesAssayId: record.supersedesAssayId,
        contentFingerprint: fp,
      );

      _db.execute(
        '''INSERT INTO zar_acct_melted_assays(
             workspace_id, assay_id, lot_id, payload_json,
             recorded_at, actor_id, content_fingerprint
           ) VALUES (?,?,?,?,?,?,?)''',
        [
          ws,
          sealed.assayId,
          sealed.lotId,
          jsonEncode(sealed.toMap()),
          sealed.recordedAt.toUtc().toIso8601String(),
          actor,
          fp,
        ],
      );

      final nextHistory = [...history, sealed];
      ZarMeltedLotContract.assertAssayHistoryIntegrity(
        nextHistory,
        workspaceId: ws,
        lotId: sealed.lotId,
        declaredFineness: lot.declaredFineness,
      );
      final nextCurrent = ZarMeltedLotContract.currentAssay(nextHistory);
      final mismatch = ZarMeltedLotContract.hasAssayMismatch(
        declaredFineness: lot.declaredFineness,
        current: nextCurrent,
      );
      if (mismatch != lot.assayMismatchNoted) {
        final updated = lot.copyWith(assayMismatchNoted: mismatch);
        _db.execute(
          '''UPDATE zar_acct_melted_lots
             SET payload_json = ?
             WHERE workspace_id = ? AND lot_id = ?''',
          [jsonEncode(updated.toMap()), ws, lot.lotId],
        );
      }

      final verify = _db.select(
        '''SELECT payload_json, content_fingerprint FROM zar_acct_melted_assays
           WHERE workspace_id = ? AND assay_id = ?''',
        [ws, sealed.assayId],
      );
      final roundTrip = ZarMeltedAssayRecord.fromMap(
        Map<String, Object?>.from(
          jsonDecode(verify.first['payload_json'] as String) as Map,
        ),
      );
      if (roundTrip.contentFingerprint != fp ||
          verify.first['content_fingerprint'] != fp) {
        throw const FormatException('پایداری اثرانگشت ری‌گیری ناموفق بود.');
      }
      _db.execute('COMMIT');
      return roundTrip;
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore
      }
      rethrow;
    }
  }

  List<ZarMeltedAssayRecord> loadAuthorizedMeltedAssayHistory({
    required String boundWorkspaceId,
    required String lotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    _requireMeltedLotRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final ws = boundWorkspaceId.trim();
    final lots = _hydrateMeltedLots(ws);
    final lot = lots[lotId.trim()];
    if (lot == null) {
      throw const FormatException('محموله یافت نشد.');
    }
    return List.unmodifiable(
      _hydrateMeltedAssaysForLot(
        workspaceId: ws,
        lotId: lotId.trim(),
        declaredFineness: lot.declaredFineness,
      ),
    );
  }

  /// Internal C3 bind reads — financial posting already authorized the actor.
  ZarMeltedLotRecord? loadMeltedLotInternal({
    required String workspaceId,
    required String lotId,
  }) => _hydrateMeltedLots(workspaceId.trim())[lotId.trim()];

  Map<String, ZarMeltedLotRecord> loadMeltedLotsInternal(String workspaceId) =>
      _hydrateMeltedLots(workspaceId.trim());

  List<ZarMeltedAssayRecord> loadMeltedAssaysInternal({
    required String workspaceId,
    required String lotId,
  }) {
    final lot = loadMeltedLotInternal(workspaceId: workspaceId, lotId: lotId);
    if (lot == null) return const [];
    return _hydrateMeltedAssaysForLot(
      workspaceId: workspaceId.trim(),
      lotId: lotId.trim(),
      declaredFineness: lot.declaredFineness,
    );
  }

  List<ZarMeltedLotBindingRecord> loadMeltedLotBindings(String workspaceId) {
    final rows = _db.select(
      '''SELECT * FROM zar_acct_melted_lot_bindings
         WHERE workspace_id = ?
         ORDER BY bound_at ASC, binding_id ASC''',
      [workspaceId.trim()],
    );
    return [
      for (final r in rows)
        ZarMeltedLotBindingRecord.fromSqlRow({for (final k in r.keys) k: r[k]}),
    ];
  }

  void insertMeltedLotBinding(
    ZarMeltedLotBindingRecord record, {
    required bool alreadyInTransaction,
    bool validateNow = true,
  }) {
    if (!alreadyInTransaction || _db.autocommit) {
      throw const FormatException(
        'پیوند محمولهٔ C3 فقط در تراکنش اتمیک حسابداری مجاز است.',
      );
    }
    if (!validateNow) {
      throw const FormatException(
        'رد اعتبارسنجی پیوند محموله از API عمومی مجاز نیست.',
      );
    }
    _insertMeltedLotBindingRow(record);
    validateDurableMeltedBindings(record.workspaceId);
  }

  /// C4 pair staging is internal: both rows insert, then durable validation
  /// runs before commit. Public callers cannot skip validation.
  void insertC4LotBindingPair(
    List<ZarMeltedLotBindingRecord> pair, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) {
    if (!alreadyInTransaction || _db.autocommit) {
      throw const FormatException(
        'پیوند محمولهٔ C4 فقط در تراکنش اتمیک حسابداری مجاز است.',
      );
    }
    _assertC4TrustedAtomicAuthority(c4TrustedAtomicAuthority);
    if (pair.length != 2) {
      throw const FormatException(
        'درج جفت پیوند C4 فقط در نشست اتمیک مخزن مجاز است.',
      );
    }
    for (final record in pair) {
      _insertMeltedLotBindingRow(record);
    }
    validateDurableMeltedBindings(pair.first.workspaceId);
  }

  void _insertMeltedLotBindingRow(ZarMeltedLotBindingRecord record) {
    _db.execute(
      '''INSERT INTO zar_acct_melted_lot_bindings(
        workspace_id, binding_id, lot_id, event_id, movement_id,
        economic_asset_key, cashbox_id, ownership, quantity_grams, kind,
        bound_at, actor_id
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        record.workspaceId,
        record.bindingId,
        record.lotId,
        record.eventId,
        record.movementId,
        record.economicAssetKey,
        record.cashboxId,
        record.ownership.name,
        record.quantityGrams,
        record.kind.name,
        record.boundAt.toUtc().toIso8601String(),
        record.actorId,
      ],
    );
  }

  void _hydrateC4LabAuthorization(ZarAccountingLedgerStore store) {
    store.c4LabAuthorized = false;
    store.c4LabWorkspaceId = null;
    store.c4PolicyId = null;
    store.c4PolicyVersion = null;
    store.c4Provenance.clear();
    // C4-R1: restored/imported permit rows alone never grant authority.
    // Activation requires a trusted disposable fixture open plus a durable
    // independently authorized permit (reopen of the same fixture store).
    final labPermit = loadC4LabAuthorization(store.workspaceId);
    if (disposableC4LabFixture &&
        hasC4LabFixtureSeal &&
        labPermit != null &&
        labPermit.disposable &&
        ZarC4NoLossPolicy.isDisposableLabWorkspaceId(
          labPermit.labWorkspaceId,
        ) &&
        labPermit.labWorkspaceId == store.workspaceId &&
        ZarC4NoLossPolicy.isExactPolicy(
          policyId: labPermit.policyId,
          policyVersion: labPermit.policyVersion,
        )) {
      store.c4LabAuthorized = true;
      store.c4LabWorkspaceId = labPermit.labWorkspaceId;
      store.c4PolicyId = labPermit.policyId;
      store.c4PolicyVersion = labPermit.policyVersion;
    }
    for (final row in loadC4PolicyProvenance(store.workspaceId)) {
      store.c4Provenance[row.eventId] = row;
    }
  }

  ZarC4LabAuthorizationRecord? loadC4LabAuthorization(String workspaceId) {
    final rows = _db.select(
      'SELECT * FROM zar_acct_c4_lab_authorization WHERE workspace_id = ?',
      [workspaceId],
    );
    if (rows.isEmpty) return null;
    return ZarC4LabAuthorizationRecord.fromSqlRow({
      for (final k in rows.first.keys) k: rows.first[k],
    });
  }

  List<ZarC4PolicyProvenanceRecord> loadC4PolicyProvenance(String workspaceId) {
    final rows = _db.select(
      'SELECT * FROM zar_acct_c4_policy_provenance WHERE workspace_id = ?',
      [workspaceId],
    );
    return [
      for (final r in rows)
        ZarC4PolicyProvenanceRecord.fromSqlRow({
          for (final k in r.keys) k: r[k],
        }),
    ];
  }

  /// Isolated lab fixture authorization. Not reachable from industry config.
  /// Requires a process-bound disposable C4 fixture open (C4-R1).
  void authorizeC4LabWorkspace({
    required String workspaceId,
    required String policyId,
    required String policyVersion,
  }) {
    if (!disposableC4LabFixture || !hasC4LabFixtureSeal) {
      throw const FormatException(
        'مجوز C4 فقط روی مخزن آزمایشگاهی ایزوله قابل صدور است.',
      );
    }
    if (!ZarC4NoLossPolicy.isDisposableLabWorkspaceId(workspaceId)) {
      throw const FormatException(
        'مجوز C4 فقط برای فضای کاری آزمایشگاهی ایزوله مجاز است.',
      );
    }
    ZarC4NoLossPolicy.assertExactPolicy(
      policyId: policyId,
      policyVersion: policyVersion,
    );
    _db.execute(
      '''INSERT OR REPLACE INTO zar_acct_c4_lab_authorization(
           workspace_id, lab_workspace_id, policy_id, policy_version,
           authorized_at, disposable
         ) VALUES (?,?,?,?,?,1)''',
      [
        workspaceId,
        workspaceId,
        policyId,
        policyVersion,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  /// Later cost-consuming movements on either C4 pool.
  ///
  /// Backup `posting_seq` positivity/uniqueness is not causal authority.
  /// An affected-pool cost event counts as later unless accounting history
  /// independently proves it occurred before the original transformation.
  bool hasLaterC4PoolCostEffect({
    required String workspaceId,
    required String originalEventId,
    required String sourceAssetKey,
    required String destAssetKey,
  }) {
    final graph = _c4LoadCausalGraph(workspaceId);
    if (graph == null) return true;
    ZarC4PolicyProvenanceRecord? original;
    for (final rec in graph.provenance) {
      if (rec.eventId == originalEventId &&
          rec.kind == 'physicalTransformation') {
        original = rec;
        break;
      }
    }
    if (original == null) return true;
    if (original.sourceAssetKey != sourceAssetKey ||
        original.destAssetKey != destAssetKey) {
      return true;
    }
    const costTypes = {
      'delivery',
      'saleReturn',
      'purchaseReturn',
      'physicalTransformation',
      'physicalTransformationReversal',
    };
    for (final entry in graph.typeByEvent.entries) {
      final eventId = entry.key;
      if (eventId == originalEventId) continue;
      if (!costTypes.contains(entry.value)) continue;
      final deltas = graph.deltas[eventId];
      if (deltas == null) continue;
      final touches =
          (deltas[sourceAssetKey]?.unscaled ?? BigInt.zero) != BigInt.zero ||
          (deltas[destAssetKey]?.unscaled ?? BigInt.zero) != BigInt.zero;
      if (!touches) continue;
      if (!_c4EventProvenBeforeTransform(
        graph: graph,
        eventId: eventId,
        transform: original,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Containment hold: affected-pool transport stays held unless history
  /// independently proves the event preceded every relevant C4 transform.
  /// Shared durable C4 hold used by SQLite remap and cloud transport.
  ///
  /// Clean workspaces with no C4 provenance and no orphan C4 events keep
  /// ordinary settlements eligible. Missing or ambiguous C4 authority fails
  /// closed. Settlement expansion inspects opening events and related
  /// deliveries without treating the settlement itself, or a repeated valid
  /// dependency, as a C4 cycle.
  bool eventIsC4Held({required String workspaceId, required String eventId}) {
    final id = eventId.trim();
    if (id.isEmpty) return true;
    try {
      final rows = _db.select(
        '''SELECT economic_type, payload_json FROM zar_acct_events
           WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
        [workspaceId, id],
      );
      if (rows.isEmpty) return false;
      final type = '${rows.first['economic_type'] ?? ''}';
      if (ZarC4NoLossPolicy.isC4EconomicTypeName(type)) return true;
      final provenance = loadC4PolicyProvenance(workspaceId);
      if (provenance.isEmpty) {
        final orphanC4 = _db.select(
          '''SELECT 1 AS hit FROM zar_acct_events
             WHERE workspace_id = ?
               AND economic_type IN (
                 'physicalTransformation',
                 'physicalTransformationReversal'
               )
             LIMIT 1''',
          [workspaceId],
        );
        return orphanC4.isNotEmpty;
      }
      if (provenance.any((p) => p.eventId == id)) return true;
      final hasTransform = provenance.any(
        (p) => p.kind == 'physicalTransformation',
      );
      if (!hasTransform) return true;
      if (c4AffectedPoolEventMustHold(workspaceId: workspaceId, eventId: id)) {
        return true;
      }
      if (type != 'payablePayment' && type != 'collection') return false;
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${rows.first['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        return true;
      }
      final fulfillments = obligationIdsFulfilledBySettlementEvent(id);
      final explicit = '${payload['obligationId'] ?? ''}'.trim();
      final obligationIds = <String>{...fulfillments};
      if (explicit.isNotEmpty) obligationIds.add(explicit);
      if (obligationIds.isEmpty) return true;
      for (final obl in obligationIds) {
        final opening = obligationOpeningEventId(obl);
        if (opening == null || opening.isEmpty) return true;
        if (_eventIsDirectC4Held(workspaceId: workspaceId, eventId: opening)) {
          return true;
        }
        final corr = obligationCorrelationKeys(obl);
        if (corr == null) continue;
        final trade = corr.linkedTradeId;
        if (trade.isEmpty) continue;
        final related = _db.select(
          '''SELECT f.event_id AS event_id, o.payload_json AS payload_json
             FROM zar_acct_obligation_fulfilments f
             JOIN zar_acct_obligations o ON o.obligation_id = f.obligation_id
             WHERE o.workspace_id = ?''',
          [workspaceId],
        );
        for (final row in related) {
          try {
            final payloadMap = Map<String, Object?>.from(
              jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
            );
            final linked =
                '${payloadMap['linkedTradeId'] ?? payloadMap['sourceDealId'] ?? ''}'
                    .trim();
            if (linked != trade) continue;
            final relatedId = '${row['event_id'] ?? ''}'.trim();
            if (relatedId.isEmpty || relatedId == id) continue;
            if (_eventIsDirectC4Held(
              workspaceId: workspaceId,
              eventId: relatedId,
            )) {
              return true;
            }
          } catch (_) {
            return true;
          }
        }
      }
      return false;
    } on Object {
      return true;
    }
  }

  /// Direct C4 / affected-pool hold without settlement descendant expansion.
  bool _eventIsDirectC4Held({
    required String workspaceId,
    required String eventId,
  }) {
    final id = eventId.trim();
    if (id.isEmpty) return true;
    final rows = _db.select(
      '''SELECT economic_type FROM zar_acct_events
         WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
      [workspaceId, id],
    );
    if (rows.isEmpty) return false;
    final type = '${rows.first['economic_type'] ?? ''}';
    if (ZarC4NoLossPolicy.isC4EconomicTypeName(type)) return true;
    final provenance = loadC4PolicyProvenance(workspaceId);
    if (provenance.isEmpty) {
      final orphanC4 = _db.select(
        '''SELECT 1 AS hit FROM zar_acct_events
           WHERE workspace_id = ?
             AND economic_type IN (
               'physicalTransformation',
               'physicalTransformationReversal'
             )
           LIMIT 1''',
        [workspaceId],
      );
      return orphanC4.isNotEmpty;
    }
    if (provenance.any((p) => p.eventId == id)) return true;
    final hasTransform = provenance.any(
      (p) => p.kind == 'physicalTransformation',
    );
    if (!hasTransform) return true;
    return c4AffectedPoolEventMustHold(workspaceId: workspaceId, eventId: id);
  }

  bool c4AffectedPoolEventMustHold({
    required String workspaceId,
    required String eventId,
  }) {
    final id = eventId.trim();
    if (id.isEmpty) return true;
    final graph = _c4LoadCausalGraph(workspaceId);
    if (graph == null) return true;
    if (graph.provenance.any((p) => p.eventId == id)) return true;
    if (graph.provenance.isEmpty) {
      return graph.typeByEvent.values.any(
        ZarC4NoLossPolicy.isC4EconomicTypeName,
      );
    }
    final deltas = graph.deltas[id] ?? const <String, ZarExactDecimal>{};
    final touched = <ZarC4PolicyProvenanceRecord>[];
    for (final rec in graph.provenance) {
      if (rec.kind != 'physicalTransformation') continue;
      final sourceHit =
          (deltas[rec.sourceAssetKey]?.unscaled ?? BigInt.zero) != BigInt.zero;
      final destHit =
          (deltas[rec.destAssetKey]?.unscaled ?? BigInt.zero) != BigInt.zero;
      if (sourceHit || destHit) touched.add(rec);
    }
    if (touched.isEmpty) return false;
    for (final rec in touched) {
      if (!_c4EventProvenBeforeTransform(
        graph: graph,
        eventId: id,
        transform: rec,
      )) {
        return true;
      }
    }
    return false;
  }

  int? eventRowId(String eventId) {
    final rows = _db.select(
      'SELECT rowid FROM zar_acct_events WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    if (rows.isEmpty) return null;
    final v = rows.first['rowid'];
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    return int.tryParse('$v');
  }

  int? eventPostingSeq(String eventId) {
    final rows = _db.select(
      'SELECT posting_seq FROM zar_acct_events WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    if (rows.isEmpty) return null;
    final v = rows.first['posting_seq'];
    if (v == null) return null;
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    return int.tryParse('$v');
  }

  int _nextPostingSeq(String workspaceId) {
    final rows = _db.select(
      'SELECT COALESCE(MAX(posting_seq), 0) AS m FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    final v = rows.first['m'];
    final max = v is int ? v : int.tryParse('$v') ?? 0;
    return max + 1;
  }

  bool _backupHasC4Payload(Map<String, Object?> backup) {
    final events = ((backup['events'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in events) {
      if (raw is! Map) continue;
      if (ZarC4NoLossPolicy.isC4EconomicTypeName(
        '${raw['economic_type'] ?? ''}',
      )) {
        return true;
      }
    }
    for (final key in ['c4LabPermit', 'c4PolicyProvenance']) {
      final rows = ((backup[key] as Map?)?['rows'] as List?) ?? const [];
      if (rows.isNotEmpty) return true;
    }
    return false;
  }

  void _insertBackupEventRows(List rows, {required bool requirePostingSeq}) {
    var assigned = 0;
    for (final raw in rows) {
      final row = Map<String, Object?>.from(raw as Map);
      final seq = _parsePostingSeq(row['posting_seq']);
      if (requirePostingSeq && seq == null) {
        throw const FormatException(
          'ترتیب معنایی ثبت رویداد C4 در بک‌آپ موجود نیست.',
        );
      }
      assigned += 1;
      _db.execute(
        '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json,
          sync_status, posting_seq
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
        [
          row['event_id'],
          row['workspace_id'],
          row['idempotency_key'],
          row['payload_fingerprint'],
          row['economic_type'],
          row['effective_at'],
          row['created_at'],
          row['actor_id'],
          row['payload_json'],
          row['sync_status'],
          seq ?? assigned,
        ],
      );
    }
  }

  void _mergeBackupEventRows(List rows) {
    for (final raw in rows) {
      final row = Map<String, Object?>.from(raw as Map);
      final seq =
          _parsePostingSeq(row['posting_seq']) ??
          _nextPostingSeq('${row['workspace_id'] ?? ''}');
      _db.execute(
        '''INSERT OR REPLACE INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json,
          sync_status, posting_seq
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
        [
          row['event_id'],
          row['workspace_id'],
          row['idempotency_key'],
          row['payload_fingerprint'],
          row['economic_type'],
          row['effective_at'],
          row['created_at'],
          row['actor_id'],
          row['payload_json'],
          row['sync_status'],
          seq,
        ],
      );
    }
  }

  void _stampMissingPostingSeqForValidation(Map<String, Object?> backup) {
    final block = backup['events'];
    if (block is! Map || block['rows'] is! List) return;
    final rows = [
      for (final raw in block['rows'] as List)
        Map<String, Object?>.from(raw as Map),
    ];
    var maxSeq = 0;
    for (final row in rows) {
      final seq = _parsePostingSeq(row['posting_seq']);
      if (seq != null && seq > maxSeq) maxSeq = seq;
    }
    for (final row in rows) {
      if (_parsePostingSeq(row['posting_seq']) != null) continue;
      maxSeq += 1;
      row['posting_seq'] = maxSeq;
    }
    backup['events'] = {'rows': rows};
  }

  int? _parsePostingSeq(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is BigInt) return raw.toInt();
    return int.tryParse('$raw');
  }

  _C4CausalGraph? _c4LoadCausalGraph(String workspaceId) {
    try {
      final events = _db.select(
        '''SELECT event_id, economic_type, payload_json
           FROM zar_acct_events WHERE workspace_id = ?''',
        [workspaceId],
      );
      final typeByEvent = <String, String>{};
      final payloadByEvent = <String, Map<String, Object?>>{};
      for (final row in events) {
        final id = '${row['event_id'] ?? ''}'.trim();
        if (id.isEmpty) return null;
        typeByEvent[id] = '${row['economic_type'] ?? ''}';
        payloadByEvent[id] = Map<String, Object?>.from(
          jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
        );
      }
      final deltas = <String, Map<String, ZarExactDecimal>>{};
      final movements = _db.select(
        '''SELECT event_id, asset_identity_key, quantity_delta, ownership
           FROM zar_acct_movements WHERE workspace_id = ?''',
        [workspaceId],
      );
      for (final row in movements) {
        if ('${row['ownership'] ?? 'owned'}' != 'owned') continue;
        final eventId = '${row['event_id'] ?? ''}'.trim();
        final key = '${row['asset_identity_key'] ?? ''}'.trim();
        if (eventId.isEmpty || key.isEmpty) continue;
        final delta = ZarExactDecimal.parseSigned(
          '${row['quantity_delta'] ?? '0'}',
        );
        final byKey = deltas.putIfAbsent(
          eventId,
          () => <String, ZarExactDecimal>{},
        );
        byKey[key] = (byKey[key] ?? ZarExactDecimal.parse('0')).add(delta);
      }
      final openingByObligation = <String, String>{};
      for (final row in _db.select(
        '''SELECT obligation_id, event_id FROM zar_acct_obligations
           WHERE workspace_id = ?''',
        [workspaceId],
      )) {
        final oid = '${row['obligation_id'] ?? ''}'.trim();
        final eid = '${row['event_id'] ?? ''}'.trim();
        if (oid.isEmpty || eid.isEmpty) continue;
        openingByObligation[oid] = eid;
      }
      final predecessors = <String, Set<String>>{
        for (final id in typeByEvent.keys) id: <String>{},
      };
      for (final entry in payloadByEvent.entries) {
        final id = entry.key;
        final payload = entry.value;
        final original = '${payload['originalEventId'] ?? ''}'.trim();
        if (original.isNotEmpty && typeByEvent.containsKey(original)) {
          predecessors[id]!.add(original);
        }
        final obligationId = '${payload['obligationId'] ?? ''}'.trim();
        final opening = openingByObligation[obligationId];
        if (opening != null &&
            opening.isNotEmpty &&
            opening != id &&
            typeByEvent.containsKey(opening)) {
          predecessors[id]!.add(opening);
        }
      }
      return _C4CausalGraph(
        typeByEvent: typeByEvent,
        predecessors: predecessors,
        deltas: deltas,
        provenance: loadC4PolicyProvenance(workspaceId),
      );
    } on Object {
      return null;
    }
  }

  bool _c4EventProvenBeforeTransform({
    required _C4CausalGraph graph,
    required String eventId,
    required ZarC4PolicyProvenanceRecord transform,
  }) {
    if (eventId == transform.eventId) return false;
    if (!graph.typeByEvent.containsKey(eventId)) return false;
    if (_c4HardDependsOn(
      graph: graph,
      eventId: eventId,
      ancestorId: transform.eventId,
    )) {
      return false;
    }
    final prefixes = _c4FeasiblePrefixesBeforeTransform(
      graph: graph,
      transform: transform,
    );
    if (prefixes == null || prefixes.isEmpty) return false;
    return prefixes.every((prefix) => prefix.contains(eventId));
  }

  bool _c4HardDependsOn({
    required _C4CausalGraph graph,
    required String eventId,
    required String ancestorId,
  }) {
    final seen = <String>{};
    final stack = <String>[eventId];
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (!seen.add(current)) continue;
      for (final pred in graph.predecessors[current] ?? const <String>{}) {
        if (pred == ancestorId) return true;
        stack.add(pred);
      }
    }
    return false;
  }

  List<Set<String>>? _c4FeasiblePrefixesBeforeTransform({
    required _C4CausalGraph graph,
    required ZarC4PolicyProvenanceRecord transform,
  }) {
    final requiredSource = ZarExactDecimal.parse(
      transform.sourceQtyAfter,
    ).add(ZarExactDecimal.parse(transform.sourceAlloyGrams));
    final requiredDest = ZarExactDecimal.parse(
      transform.destQtyAfter,
    ).add(ZarExactDecimal.parseSigned('-${transform.destAlloyGrams}'));
    final candidates = <String>[];
    for (final id in graph.typeByEvent.keys) {
      if (id == transform.eventId) continue;
      if (_c4HardDependsOn(
        graph: graph,
        eventId: id,
        ancestorId: transform.eventId,
      )) {
        continue;
      }
      candidates.add(id);
    }
    candidates.sort();
    // Bounded lab history only. Oversized graphs cannot establish order.
    if (candidates.length > 16) return null;
    final feasible = <Set<String>>[];
    final limit = 1 << candidates.length;
    for (var mask = 0; mask < limit; mask++) {
      final prefix = <String>{};
      for (var i = 0; i < candidates.length; i++) {
        if ((mask & (1 << i)) != 0) prefix.add(candidates[i]);
      }
      if (!_c4PrefixIsDependencyClosed(graph: graph, prefix: prefix)) {
        continue;
      }
      if (!_c4PrefixReachesRequiredPools(
        graph: graph,
        prefix: prefix,
        sourceAssetKey: transform.sourceAssetKey,
        destAssetKey: transform.destAssetKey,
        requiredSource: requiredSource,
        requiredDest: requiredDest,
      )) {
        continue;
      }
      feasible.add(prefix);
    }
    return feasible;
  }

  bool _c4PrefixIsDependencyClosed({
    required _C4CausalGraph graph,
    required Set<String> prefix,
  }) {
    for (final id in prefix) {
      for (final pred in graph.predecessors[id] ?? const <String>{}) {
        if (!prefix.contains(pred)) return false;
      }
    }
    return true;
  }

  bool _c4PrefixReachesRequiredPools({
    required _C4CausalGraph graph,
    required Set<String> prefix,
    required String sourceAssetKey,
    required String destAssetKey,
    required ZarExactDecimal requiredSource,
    required ZarExactDecimal requiredDest,
  }) {
    final remaining = prefix.toList()..sort();
    final placed = <String>{};
    var source = ZarExactDecimal.parse('0');
    var dest = ZarExactDecimal.parse('0');

    bool search() {
      if (remaining.isEmpty) {
        return source.toString() == requiredSource.toString() &&
            dest.toString() == requiredDest.toString();
      }
      for (var i = 0; i < remaining.length; i++) {
        final id = remaining[i];
        final preds = graph.predecessors[id] ?? const <String>{};
        if (preds.any(
          (pred) => prefix.contains(pred) && !placed.contains(pred),
        )) {
          continue;
        }
        final nextSource = source.add(
          graph.deltas[id]?[sourceAssetKey] ?? ZarExactDecimal.parse('0'),
        );
        final nextDest = dest.add(
          graph.deltas[id]?[destAssetKey] ?? ZarExactDecimal.parse('0'),
        );
        if (nextSource.unscaled.isNegative || nextDest.unscaled.isNegative) {
          continue;
        }
        remaining.removeAt(i);
        placed.add(id);
        final prevSource = source;
        final prevDest = dest;
        source = nextSource;
        dest = nextDest;
        if (search()) return true;
        source = prevSource;
        dest = prevDest;
        placed.remove(id);
        remaining.insert(i, id);
      }
      return false;
    }

    return search();
  }

  void insertC4ChildLot(
    ZarMeltedLotRecord record, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) {
    if (!alreadyInTransaction || _db.autocommit) {
      throw const FormatException(
        'ایجاد محموله مقصد C4 فقط در تراکنش اتمیک حسابداری مجاز است.',
      );
    }
    _assertC4TrustedAtomicAuthority(c4TrustedAtomicAuthority);
    if ((record.originalLotId ?? '').trim().isEmpty) {
      throw const FormatException('محموله مقصد C4 نیازمند lineage مبدأ است.');
    }
    _db.execute(
      '''INSERT INTO zar_acct_melted_lots(
           workspace_id, lot_id, payload_json, created_at, actor_id
         ) VALUES (?,?,?,?,?)''',
      [
        record.workspaceId,
        record.lotId,
        jsonEncode(record.toMap()),
        record.createdAt.toUtc().toIso8601String(),
        record.actorId,
      ],
    );
  }

  void insertC4PolicyProvenance(
    ZarC4PolicyProvenanceRecord record, {
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) {
    if (!alreadyInTransaction || _db.autocommit) {
      throw const FormatException(
        'سابقه سیاست C4 فقط در تراکنش اتمیک حسابداری مجاز است.',
      );
    }
    _assertC4TrustedAtomicAuthority(c4TrustedAtomicAuthority);
    final row = record.toSqlRow();
    _db.execute(
      '''INSERT INTO zar_acct_c4_policy_provenance(
           workspace_id, event_id, policy_id, policy_version, kind,
           source_lot_id, dest_lot_id, source_asset_key, dest_asset_key,
           source_alloy_grams, dest_alloy_grams, allocated_carrying_toman,
           source_qty_after, source_carrying_after, dest_qty_after,
           dest_carrying_after, actor_id, recorded_at, original_event_id,
           reversed_by_event_id
         ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        row['workspace_id'],
        row['event_id'],
        row['policy_id'],
        row['policy_version'],
        row['kind'],
        row['source_lot_id'],
        row['dest_lot_id'],
        row['source_asset_key'],
        row['dest_asset_key'],
        row['source_alloy_grams'],
        row['dest_alloy_grams'],
        row['allocated_carrying_toman'],
        row['source_qty_after'],
        row['source_carrying_after'],
        row['dest_qty_after'],
        row['dest_carrying_after'],
        row['actor_id'],
        row['recorded_at'],
        row['original_event_id'],
        row['reversed_by_event_id'],
      ],
    );
  }

  void markC4ProvenanceReversed({
    required String workspaceId,
    required String originalEventId,
    required String reversalEventId,
    required bool alreadyInTransaction,
    Object? c4TrustedAtomicAuthority,
  }) {
    if (!alreadyInTransaction || _db.autocommit) {
      throw const FormatException(
        'علامت برگشت C4 فقط در تراکنش اتمیک حسابداری مجاز است.',
      );
    }
    _assertC4TrustedAtomicAuthority(c4TrustedAtomicAuthority);
    _db.execute(
      '''UPDATE zar_acct_c4_policy_provenance
         SET reversed_by_event_id = ?
         WHERE workspace_id = ? AND event_id = ?''',
      [reversalEventId, workspaceId, originalEventId],
    );
  }

  void _validateC4BackupBlocks(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Object? schemaVersion,
    bool requireTrustedLabFixture = false,
    bool trustedLabFixture = false,
  }) {
    final isSchema9 =
        schemaVersion == ZarAccountingDdl.schemaVersion ||
        schemaVersion == 9 ||
        schemaVersion == 10;
    final hasAuth = backup.containsKey('c4LabPermit');
    final hasProv = backup.containsKey('c4PolicyProvenance');
    if (isSchema9 && (!hasAuth || !hasProv)) {
      throw const FormatException(
        'بک‌آپ schema-9 بدون بلوک مجوز/سابقه C4 ناقص است.',
      );
    }
    bool nonemptyBlock(String key) {
      if (!backup.containsKey(key)) return false;
      final block = backup[key];
      if (block is! Map || block['rows'] is! List) return true;
      return (block['rows'] as List).isNotEmpty;
    }

    List<Map<String, Object?>> rowsOf(String key) {
      if (!backup.containsKey(key)) return const [];
      final block = backup[key];
      if (block is! Map || block['rows'] is! List) {
        throw FormatException('بلوک $key باید map با rows باشد.');
      }
      return [
        for (final raw in block['rows'] as List)
          Map<String, Object?>.from(raw as Map),
      ];
    }

    final events = <String, Map<String, Object?>>{};
    final eventBlock = backup['events'];
    if (eventBlock is Map && eventBlock['rows'] is List) {
      for (final raw in eventBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        events[(row['event_id'] as String?) ?? ''] = row;
      }
    }
    var hasC4Event = false;
    for (final ev in events.values) {
      final type = (ev['economic_type'] as String?) ?? '';
      if (ZarC4NoLossPolicy.isC4EconomicTypeName(type)) {
        hasC4Event = true;
        break;
      }
    }
    final lots = <String, ZarMeltedLotRecord>{};
    final lotBlock = backup['meltedLots'];
    if (lotBlock is Map && lotBlock['rows'] is List) {
      for (final raw in lotBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        final payload = Map<String, Object?>.from(
          jsonDecode(row['payload_json'] as String) as Map,
        );
        final lot = ZarMeltedLotRecord.fromMap(payload);
        lots[lot.lotId] = lot;
      }
    }
    final lineageLots = lots.values
        .where((l) => (l.originalLotId ?? '').trim().isNotEmpty)
        .toList();
    final authRows = rowsOf('c4LabPermit');
    final provRows = rowsOf('c4PolicyProvenance');
    final hasC4Payload =
        hasC4Event ||
        lineageLots.isNotEmpty ||
        authRows.isNotEmpty ||
        provRows.isNotEmpty;
    if (!isSchema9 &&
        (hasC4Event ||
            lineageLots.isNotEmpty ||
            nonemptyBlock('c4LabPermit') ||
            nonemptyBlock('c4PolicyProvenance'))) {
      throw const FormatException(
        'بک‌آپ غیر schema-9 نمی‌تواند رکورد آزمایشگاهی C4 را حمل کند.',
      );
    }
    if (!isSchema9) return;

    // C4-R1/R2: provenance-only and permit-only rows are also non-lab guards.
    if (!ZarC4NoLossPolicy.isDisposableLabWorkspaceId(workspaceId) &&
        hasC4Payload) {
      throw const FormatException(
        'بازیابی رکورد آزمایشگاهی C4 به فضای غیرآزمایشگاهی رد شد.',
      );
    }
    if (requireTrustedLabFixture && hasC4Payload && !trustedLabFixture) {
      throw const FormatException(
        'بازیابی رکورد C4 فقط روی مخزن آزمایشگاهی ایزوله مجاز است.',
      );
    }
    for (final row in authRows) {
      final labPermit = ZarC4LabAuthorizationRecord.fromSqlRow(row);
      if (labPermit.workspaceId != workspaceId ||
          labPermit.labWorkspaceId != workspaceId ||
          !ZarC4NoLossPolicy.isDisposableLabWorkspaceId(workspaceId) ||
          !ZarC4NoLossPolicy.isExactPolicy(
            policyId: labPermit.policyId,
            policyVersion: labPermit.policyVersion,
          )) {
        throw const FormatException(
          'مجوز آزمایشگاهی C4 در بک‌آپ با فضای مقصد هم‌خوان نیست.',
        );
      }
    }

    final movementsByEvent = <String, List<Map<String, Object?>>>{};
    final moveBlock = backup['movements'];
    if (moveBlock is Map && moveBlock['rows'] is List) {
      for (final raw in moveBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        final eid = (row['event_id'] as String?) ?? '';
        (movementsByEvent[eid] ??= <Map<String, Object?>>[]).add(row);
      }
    }
    final bindingsByEvent = <String, List<Map<String, Object?>>>{};
    final bindBlock = backup['meltedLotBindings'];
    if (bindBlock is Map && bindBlock['rows'] is List) {
      for (final raw in bindBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        final eid = (row['event_id'] as String?) ?? '';
        (bindingsByEvent[eid] ??= <Map<String, Object?>>[]).add(row);
      }
    }
    final journalsByEvent = <String, List<Map<String, Object?>>>{};
    final journalBlock = backup['journals'];
    if (journalBlock is Map && journalBlock['rows'] is List) {
      for (final raw in journalBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        final eid = (row['event_id'] as String?) ?? '';
        (journalsByEvent[eid] ??= <Map<String, Object?>>[]).add(row);
      }
    }
    final linesByJournal = <String, List<Map<String, Object?>>>{};
    final lineBlock = backup['lines'];
    if (lineBlock is Map && lineBlock['rows'] is List) {
      for (final raw in lineBlock['rows'] as List) {
        final row = Map<String, Object?>.from(raw as Map);
        final jid = (row['journal_id'] as String?) ?? '';
        (linesByJournal[jid] ??= <Map<String, Object?>>[]).add(row);
      }
    }

    final provByEvent = <String, ZarC4PolicyProvenanceRecord>{};
    for (final row in provRows) {
      final rec = ZarC4PolicyProvenanceRecord.fromSqlRow(row);
      if (rec.workspaceId != workspaceId) {
        throw const FormatException('سابقه سیاست C4 متعلق به فضای دیگری است.');
      }
      if (rec.policyId != ZarC4NoLossPolicy.policyId ||
          rec.policyVersion != ZarC4NoLossPolicy.policyVersion) {
        throw const FormatException('نسخه سیاست سابقه C4 نامعتبر است.');
      }
      final ev = events[rec.eventId];
      if (ev == null) {
        throw const FormatException(
          'سابقه سیاست C4 به رویداد ناموجود اشاره دارد.',
        );
      }
      final type = (ev['economic_type'] as String?) ?? '';
      if (type != rec.kind || !ZarC4NoLossPolicy.isC4EconomicTypeName(type)) {
        throw const FormatException(
          'نوع رویداد C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      if (((ev['actor_id'] as String?) ?? '') != rec.actorId) {
        throw const FormatException(
          'بازیگر رویداد C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      if (((ev['workspace_id'] as String?) ?? '') != workspaceId) {
        throw const FormatException('رویداد C4 متعلق به فضای دیگری است.');
      }
      final evCreatedRaw = (ev['created_at'] as String?) ?? '';
      if (evCreatedRaw.isEmpty ||
          DateTime.parse(evCreatedRaw).toUtc() != rec.recordedAt.toUtc()) {
        throw const FormatException(
          'زمان رویداد C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      if (provByEvent.containsKey(rec.eventId)) {
        throw const FormatException('سابقه سیاست C4 تکراری رد شد.');
      }
      provByEvent[rec.eventId] = rec;
    }
    for (final ev in events.values) {
      final type = (ev['economic_type'] as String?) ?? '';
      if (!ZarC4NoLossPolicy.isC4EconomicTypeName(type)) continue;
      final id = (ev['event_id'] as String?) ?? '';
      final prov = provByEvent[id];
      if (prov == null) {
        throw const FormatException('رویداد C4 بدون سابقه سیاست رد شد.');
      }
      final moves = movementsByEvent[id] ?? const <Map<String, Object?>>[];
      if (moves.length != 2) {
        throw const FormatException(
          'رویداد C4 باید دقیقاً دو گردش فیزیکی داشته باشد.',
        );
      }
      Map<String, Object?>? consume;
      Map<String, Object?>? produce;
      for (final m in moves) {
        final delta = ZarExactDecimal.parseSigned(
          (m['quantity_delta'] as String?) ?? '0',
        );
        if (delta.unscaled < BigInt.zero) consume = m;
        if (delta.unscaled > BigInt.zero) produce = m;
      }
      if (consume == null || produce == null) {
        throw const FormatException('جهت گردش رویداد C4 نامعتبر است.');
      }
      final isReversal = type == 'physicalTransformationReversal';
      final expectedConsumeKey = isReversal
          ? prov.destAssetKey
          : prov.sourceAssetKey;
      final expectedProduceKey = isReversal
          ? prov.sourceAssetKey
          : prov.destAssetKey;
      final expectedConsumeQty = isReversal
          ? prov.destAlloyGrams
          : prov.sourceAlloyGrams;
      final expectedProduceQty = isReversal
          ? prov.sourceAlloyGrams
          : prov.destAlloyGrams;
      if ((consume['asset_identity_key'] as String?) != expectedConsumeKey ||
          (produce['asset_identity_key'] as String?) != expectedProduceKey) {
        throw const FormatException(
          'کلید دارایی گردش C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      if (ZarExactDecimal.parseSigned(
                (consume['quantity_delta'] as String?) ?? '0',
              ).unsignedMagnitude().toString() !=
              expectedConsumeQty ||
          ZarExactDecimal.parseSigned(
                (produce['quantity_delta'] as String?) ?? '0',
              ).unsignedMagnitude().toString() !=
              expectedProduceQty) {
        throw const FormatException(
          'مقدار گردش C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      final binds = bindingsByEvent[id] ?? const <Map<String, Object?>>[];
      if (binds.length != 2) {
        throw const FormatException(
          'رویداد C4 باید دقیقاً دو پیوند محموله داشته باشد.',
        );
      }
      final consumeBind = binds.cast<Map<String, Object?>?>().firstWhere(
        (b) => b?['movement_id'] == consume!['movement_id'],
        orElse: () => null,
      );
      final produceBind = binds.cast<Map<String, Object?>?>().firstWhere(
        (b) => b?['movement_id'] == produce!['movement_id'],
        orElse: () => null,
      );
      if (consumeBind == null || produceBind == null) {
        throw const FormatException('پیوند محموله C4 با گردش هم‌خوان نیست.');
      }
      final expectConsumeLot = isReversal ? prov.destLotId : prov.sourceLotId;
      final expectProduceLot = isReversal ? prov.sourceLotId : prov.destLotId;
      final expectConsumeKind = isReversal
          ? ZarMeltedLotBindingKind.transformReverseConsume.name
          : ZarMeltedLotBindingKind.transformConsume.name;
      final expectProduceKind = isReversal
          ? ZarMeltedLotBindingKind.transformReverseProduce.name
          : ZarMeltedLotBindingKind.transformProduce.name;
      if ((consumeBind['lot_id'] as String?) != expectConsumeLot ||
          (produceBind['lot_id'] as String?) != expectProduceLot ||
          (consumeBind['kind'] as String?) != expectConsumeKind ||
          (produceBind['kind'] as String?) != expectProduceKind) {
        throw const FormatException(
          'هویت/نوع پیوند محموله C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      final allocated = BigInt.parse(prov.allocatedCarryingToman);
      final journals = journalsByEvent[id] ?? const <Map<String, Object?>>[];
      if (allocated == BigInt.zero) {
        if (journals.isNotEmpty) {
          throw const FormatException(
            'تبدیل با تخصیص صفر نباید سند حسابداری داشته باشد.',
          );
        }
      } else {
        if (journals.length != 1) {
          throw const FormatException(
            'رویداد C4 باید دقیقاً یک سند موجودی متوازن داشته باشد.',
          );
        }
        final jid = (journals.first['journal_id'] as String?) ?? '';
        final lines = linesByJournal[jid] ?? const <Map<String, Object?>>[];
        _assertC4InventoryJournalLines(
          backup: backup,
          workspaceId: workspaceId,
          lines: lines,
          allocated: allocated,
        );
      }
      _assertC4CommandPayloadMatchesProvenance(ev, prov);
      if (isReversal) {
        final originalId = (prov.originalEventId ?? '').trim();
        final original = provByEvent[originalId];
        if (originalId.isEmpty || original == null) {
          throw const FormatException(
            'برگشت C4 بدون پیوند reciprocal به رویداد اصلی رد شد.',
          );
        }
        if (original.allocatedCarryingToman != prov.allocatedCarryingToman ||
            original.sourceLotId != prov.sourceLotId ||
            original.destLotId != prov.destLotId) {
          throw const FormatException(
            'برگشت C4 با رویداد اصلی از نظر بهای انتقال/محموله هم‌خوان نیست.',
          );
        }
        if ((original.reversedByEventId ?? '').trim() != id) {
          throw const FormatException(
            'برگشت C4 بدون پیوند reciprocal معکوس به رویداد اصلی رد شد.',
          );
        }
        if ((prov.originalEventId ?? '').trim() != original.eventId) {
          throw const FormatException(
            'پیوند رویداد اصلی برگشت C4 با سابقه سیاست هم‌خوان نیست.',
          );
        }
      } else if ((prov.originalEventId ?? '').trim().isNotEmpty) {
        throw const FormatException(
          'رویداد تبدیل C4 نباید پیوند رویداد اصلی داشته باشد.',
        );
      }
    }
    for (final rec in provByEvent.values) {
      if (rec.kind != 'physicalTransformation') continue;
      final reversedBy = (rec.reversedByEventId ?? '').trim();
      if (reversedBy.isEmpty) {
        final dangling = provByEvent.values.any(
          (p) =>
              p.kind == 'physicalTransformationReversal' &&
              (p.originalEventId ?? '').trim() == rec.eventId,
        );
        if (dangling) {
          throw const FormatException(
            'برگشت C4 بدون علامت reciprocal روی رویداد اصلی رد شد.',
          );
        }
        continue;
      }
      final reversal = provByEvent[reversedBy];
      if (reversal == null ||
          reversal.kind != 'physicalTransformationReversal' ||
          (reversal.originalEventId ?? '').trim() != rec.eventId) {
        throw const FormatException(
          'پیوند reciprocal برگشت C4 ناقص یا ناسازگار است.',
        );
      }
    }
    for (final lot in lineageLots) {
      final parent = lots[lot.originalLotId!];
      if (parent == null) {
        throw const FormatException('محموله والد C4 در بک‌آپ موجود نیست.');
      }
      final matched = provByEvent.values.any(
        (p) => p.destLotId == lot.lotId && p.sourceLotId == lot.originalLotId,
      );
      if (!matched) {
        throw const FormatException(
          'ارجاع والد محموله بدون سابقه تبدیل C4 رد شد.',
        );
      }
    }
    if (hasC4Payload) {
      _assertC4PostingOrderAndFinance(
        backup: backup,
        workspaceId: workspaceId,
        events: events,
        provByEvent: provByEvent,
        movementsByEvent: movementsByEvent,
      );
    }
  }

  void _assertC4InventoryJournalLines({
    required Map<String, Object?> backup,
    required String workspaceId,
    required List<Map<String, Object?>> lines,
    required BigInt allocated,
  }) {
    final accounts =
        ((backup['accounts'] as Map?)?['rows'] as List?) ?? const [];
    String? inventoryId;
    for (final raw in accounts) {
      final a = Map<String, Object?>.from(raw as Map);
      if (a['workspace_id'] == workspaceId &&
          '${a['system_role'] ?? ''}' == 'inventory_gold') {
        inventoryId = a['account_id'] as String?;
        break;
      }
    }
    inventoryId ??= 'acct-1400';
    if (lines.length != 2) {
      throw const FormatException(
        'سند C4 باید دقیقاً دو سطر موجودی طلا داشته باشد.',
      );
    }
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    var debitLines = 0;
    var creditLines = 0;
    for (final line in lines) {
      if ('${line['account_id'] ?? ''}' != inventoryId) {
        throw const FormatException('نقش حساب سند C4 باید موجودی طلا باشد.');
      }
      final d = BigInt.parse('${line['debit_toman'] ?? 0}');
      final c = BigInt.parse('${line['credit_toman'] ?? 0}');
      if (d > BigInt.zero && c == BigInt.zero) debitLines += 1;
      if (c > BigInt.zero && d == BigInt.zero) creditLines += 1;
      debit += d;
      credit += c;
    }
    if (debitLines != 1 ||
        creditLines != 1 ||
        debit != allocated ||
        credit != allocated) {
      throw const FormatException(
        'مبلغ سند C4 با بهای انتقال‌یافته سابقه هم‌خوان نیست.',
      );
    }
  }

  void _assertC4CommandPayloadMatchesProvenance(
    Map<String, Object?> eventRow,
    ZarC4PolicyProvenanceRecord prov,
  ) {
    Map<String, Object?> payload;
    try {
      payload = Map<String, Object?>.from(
        jsonDecode('${eventRow['payload_json'] ?? '{}'}') as Map,
      );
    } on Object {
      throw const FormatException('بار فرمان رویداد C4 نامعتبر است.');
    }
    if (prov.kind == 'physicalTransformation') {
      if ('${payload['sourceLotId'] ?? ''}'.trim() != prov.sourceLotId ||
          '${payload['destLotId'] ?? ''}'.trim() != prov.destLotId ||
          ZarC4NoLossPolicy.parsePhysicalGrams(
                '${payload['sourceAlloyGrams'] ?? ''}',
              ).toString() !=
              prov.sourceAlloyGrams ||
          ZarC4NoLossPolicy.parsePhysicalGrams(
                '${payload['destAlloyGrams'] ?? ''}',
              ).toString() !=
              prov.destAlloyGrams ||
          ZarC4NoLossPolicy.canonicalGoldKey(
                ZarC4NoLossPolicy.parseFineness(
                  '${payload['sourceFineness'] ?? ''}',
                ),
              ) !=
              prov.sourceAssetKey ||
          ZarC4NoLossPolicy.canonicalGoldKey(
                ZarC4NoLossPolicy.parseFineness(
                  '${payload['destFineness'] ?? ''}',
                ),
              ) !=
              prov.destAssetKey) {
        throw const FormatException(
          'هویت فرمان C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      final sourceQty = ZarC4NoLossPolicy.parsePhysicalGrams(
        prov.sourceAlloyGrams,
      );
      final destQty = ZarC4NoLossPolicy.parsePhysicalGrams(prov.destAlloyGrams);
      if (!ZarC4NoLossPolicy.exactNoLossMatch(
        sourceAlloy: sourceQty,
        sourceFineness: ZarC4NoLossPolicy.parseFineness(
          '${payload['sourceFineness'] ?? ''}',
        ),
        destAlloy: destQty,
        destFineness: ZarC4NoLossPolicy.parseFineness(
          '${payload['destFineness'] ?? ''}',
        ),
      )) {
        throw const FormatException(
          'بقای طلای خالص رویداد C4 در بک‌آپ برقرار نیست.',
        );
      }
    } else if ('${payload['originalEventId'] ?? ''}'.trim() !=
        (prov.originalEventId ?? '').trim()) {
      throw const FormatException(
        'پیوند فرمان برگشت C4 با سابقه سیاست هم‌خوان نیست.',
      );
    }
    if (!ZarC4NoLossPolicy.isExactPolicy(
      policyId: payload['policyId'] as String?,
      policyVersion: payload['policyVersion'] as String?,
    )) {
      throw const FormatException(
        'سیاست فرمان C4 با قرارداد پذیرفته‌شده هم‌خوان نیست.',
      );
    }
  }

  void _assertC4PostingOrderAndFinance({
    required Map<String, Object?> backup,
    required String workspaceId,
    required Map<String, Map<String, Object?>> events,
    required Map<String, ZarC4PolicyProvenanceRecord> provByEvent,
    required Map<String, List<Map<String, Object?>>> movementsByEvent,
  }) {
    final seqByEvent = <String, int>{};
    final seenSeq = <int>{};
    for (final ev in events.values) {
      final id = '${ev['event_id'] ?? ''}';
      final seq = _parsePostingSeq(ev['posting_seq']);
      if (seq == null || seq <= 0 || !seenSeq.add(seq)) {
        throw const FormatException(
          'ترتیب معنایی ثبت رویداد C4 در بک‌آپ نامعتبر است.',
        );
      }
      seqByEvent[id] = seq;
    }
    for (final rec in provByEvent.values) {
      final seq = seqByEvent[rec.eventId];
      if (seq == null) {
        throw const FormatException(
          'ترتیب معنایی رویداد C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
      if (rec.kind == 'physicalTransformationReversal') {
        final originalSeq = seqByEvent[(rec.originalEventId ?? '').trim()];
        if (originalSeq == null || originalSeq >= seq) {
          throw const FormatException(
            'ترتیب برگشت C4 نسبت به رویداد اصلی نامعتبر است.',
          );
        }
      }
    }

    final ordered = events.values.toList()
      ..sort(
        (a, b) => seqByEvent['${a['event_id']}']!.compareTo(
          seqByEvent['${b['event_id']}']!,
        ),
      );
    final qty = <String, ZarExactDecimal>{};
    final carrying = <String, BigInt>{};
    ZarExactDecimal qtyOf(String key) => qty[key] ?? ZarExactDecimal.parse('0');
    BigInt carryingOf(String key) => carrying[key] ?? BigInt.zero;

    final journalsByEvent = <String, List<Map<String, Object?>>>{};
    for (final raw
        in ((backup['journals'] as Map?)?['rows'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      if (row['workspace_id'] != workspaceId) continue;
      final eid = '${row['event_id'] ?? ''}';
      (journalsByEvent[eid] ??= <Map<String, Object?>>[]).add(row);
    }
    final linesByJournal = <String, List<Map<String, Object?>>>{};
    for (final raw
        in ((backup['lines'] as Map?)?['rows'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      if (row['workspace_id'] != workspaceId) continue;
      final jid = '${row['journal_id'] ?? ''}';
      (linesByJournal[jid] ??= <Map<String, Object?>>[]).add(row);
    }
    final inventoryGoldId = _c4BackupAccountId(
      backup: backup,
      workspaceId: workspaceId,
      systemRole: 'inventory_gold',
      fallback: 'acct-1400',
    );
    final cogsId = _c4BackupAccountId(
      backup: backup,
      workspaceId: workspaceId,
      systemRole: 'cogs',
      fallback: 'acct-5000',
    );
    final affected = <String>{
      for (final p in provByEvent.values) p.sourceAssetKey,
      for (final p in provByEvent.values) p.destAssetKey,
    };

    for (final ev in ordered) {
      final id = '${ev['event_id'] ?? ''}';
      final qtyBefore = <String, ZarExactDecimal>{
        for (final key in affected) key: qtyOf(key),
      };
      final ownedDeltas = <String, ZarExactDecimal>{};
      for (final m in movementsByEvent[id] ?? const <Map<String, Object?>>[]) {
        if ('${m['ownership'] ?? 'owned'}' != 'owned') continue;
        final key = '${m['asset_identity_key'] ?? ''}';
        if (key.isEmpty) continue;
        final delta = ZarExactDecimal.parseSigned(
          '${m['quantity_delta'] ?? '0'}',
        );
        qty[key] = qtyOf(key).add(delta);
        if (affected.contains(key) && delta.unscaled != BigInt.zero) {
          ownedDeltas[key] = (ownedDeltas[key] ?? ZarExactDecimal.parse('0'))
              .add(delta);
        }
      }
      final prov = provByEvent[id];
      if (prov != null) {
        if (qtyOf(prov.sourceAssetKey).toString() != prov.sourceQtyAfter ||
            qtyOf(prov.destAssetKey).toString() != prov.destQtyAfter) {
          throw const FormatException(
            'مانده مقدار استخر C4 با سابقه سیاست هم‌خوان نیست.',
          );
        }
        _applyC4CarryingFromHistory(
          prov: prov,
          provByEvent: provByEvent,
          sourceQtyBefore: qtyBefore[prov.sourceAssetKey]!,
          destQtyBefore: qtyBefore[prov.destAssetKey]!,
          carrying: carrying,
        );
        if (carryingOf(prov.sourceAssetKey).toString() !=
                prov.sourceCarryingAfter ||
            carryingOf(prov.destAssetKey).toString() !=
                prov.destCarryingAfter) {
          throw const FormatException(
            'بهای انتقال‌یافته استخر C4 با سابقه سیاست هم‌خوان نیست.',
          );
        }
        continue;
      }
      if (ownedDeltas.isEmpty) continue;
      if (ownedDeltas.length != 1) {
        throw const FormatException(
          'اثر هزینه‌ای چنداستخری پس از C4 بدون شواهد کافی رد شد.',
        );
      }
      final key = ownedDeltas.keys.single;
      _applyLaterC4PoolCarryingFromHistory(
        event: ev,
        key: key,
        qtyBefore: qtyBefore[key]!,
        qtyAfter: qtyOf(key),
        delta: ownedDeltas[key]!,
        carrying: carrying,
        journals: journalsByEvent[id] ?? const <Map<String, Object?>>[],
        linesByJournal: linesByJournal,
        inventoryGoldId: inventoryGoldId,
        cogsId: cogsId,
        journalsByEvent: journalsByEvent,
      );
    }

    final costRows =
        ((backup['costBasis'] as Map?)?['rows'] as List?) ?? const [];
    final costByKey = <String, Map<String, Object?>>{};
    for (final raw in costRows) {
      final row = Map<String, Object?>.from(raw as Map);
      if (row['workspace_id'] != workspaceId) continue;
      costByKey['${row['asset_identity_key'] ?? ''}'] = row;
    }
    for (final key in affected) {
      final reconstructedQty = qtyOf(key).toString();
      final reconstructedCarry = carryingOf(key);
      final cost = costByKey[key];
      if (cost == null) {
        if (reconstructedQty != '0' || reconstructedCarry != BigInt.zero) {
          throw const FormatException(
            'بهای تمام‌شده استخر C4 در بک‌آپ موجود نیست.',
          );
        }
        continue;
      }
      if ('${cost['quantity'] ?? ''}' != reconstructedQty) {
        throw const FormatException(
          'مقدار بهای تمام‌شده استخر C4 با گردش‌ها هم‌خوان نیست.',
        );
      }
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${cost['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException('بار بهای تمام‌شده C4 نامعتبر است.');
      }
      final storedCarry = '${payload['carryingCostToman'] ?? ''}';
      if (storedCarry.isEmpty) {
        throw const FormatException(
          'بهای انتقال‌یافته استخر C4 در بک‌آپ ناقص است.',
        );
      }
      if (storedCarry != reconstructedCarry.toString()) {
        throw const FormatException(
          'بهای انتقال‌یافته استخر C4 با سابقه سیاست هم‌خوان نیست.',
        );
      }
    }
  }

  String _c4BackupAccountId({
    required Map<String, Object?> backup,
    required String workspaceId,
    required String systemRole,
    required String fallback,
  }) {
    final accounts =
        ((backup['accounts'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in accounts) {
      final a = Map<String, Object?>.from(raw as Map);
      if (a['workspace_id'] == workspaceId &&
          '${a['system_role'] ?? ''}' == systemRole) {
        final id = '${a['account_id'] ?? ''}'.trim();
        if (id.isNotEmpty) return id;
      }
    }
    return fallback;
  }

  BigInt _c4ParseToman(Object? raw) {
    try {
      return BigInt.parse('${raw ?? 0}');
    } on Object {
      throw const FormatException('مبلغ حسابداری C4 در بک‌آپ نامعتبر است.');
    }
  }

  ({BigInt invDebit, BigInt invCredit, BigInt cogsDebit, BigInt cogsCredit})
  _c4EventInventoryTotals({
    required List<Map<String, Object?>> journals,
    required Map<String, List<Map<String, Object?>>> linesByJournal,
    required String inventoryGoldId,
    required String cogsId,
  }) {
    var invDebit = BigInt.zero;
    var invCredit = BigInt.zero;
    var cogsDebit = BigInt.zero;
    var cogsCredit = BigInt.zero;
    for (final journal in journals) {
      final jid = '${journal['journal_id'] ?? ''}';
      for (final line
          in linesByJournal[jid] ?? const <Map<String, Object?>>[]) {
        final accountId = '${line['account_id'] ?? ''}';
        final debit = _c4ParseToman(line['debit_toman']);
        final credit = _c4ParseToman(line['credit_toman']);
        if (accountId == inventoryGoldId) {
          invDebit += debit;
          invCredit += credit;
        } else if (accountId == cogsId) {
          cogsDebit += debit;
          cogsCredit += credit;
        }
      }
    }
    return (
      invDebit: invDebit,
      invCredit: invCredit,
      cogsDebit: cogsDebit,
      cogsCredit: cogsCredit,
    );
  }

  BigInt _c4AllocateWacCogs({
    required BigInt carrying,
    required String remainingQuantity,
    required String soldQuantity,
  }) {
    final layer = ZarCostBasisLayer(
      layerId: 'c4-recon',
      workspaceId: 'c4-recon',
      assetIdentityKey: 'c4-recon',
      originalQuantity: remainingQuantity,
      remainingQuantity: remainingQuantity,
      carryingCostToman: carrying,
      method: 'moving_weighted_average',
      policyVersion: 'c4-recon',
      acquisitionEventId: 'c4-recon',
      effectiveAt: DateTime.utc(2026, 12, 21),
    );
    return ZarMovingWeightedAverage.allocateCogs(
      layer: layer,
      soldQuantity: soldQuantity,
    );
  }

  Map<String, Object?> _c4EventPayload(Map<String, Object?> event) {
    try {
      return Map<String, Object?>.from(
        jsonDecode('${event['payload_json'] ?? '{}'}') as Map,
      );
    } on Object {
      throw const FormatException('بار رویداد حسابداری C4 نامعتبر است.');
    }
  }

  void _applyC4CarryingFromHistory({
    required ZarC4PolicyProvenanceRecord prov,
    required Map<String, ZarC4PolicyProvenanceRecord> provByEvent,
    required ZarExactDecimal sourceQtyBefore,
    required ZarExactDecimal destQtyBefore,
    required Map<String, BigInt> carrying,
  }) {
    final allocated = BigInt.tryParse(prov.allocatedCarryingToman);
    if (allocated == null || allocated < BigInt.zero) {
      throw const FormatException(
        'بهای انتقال‌یافته سابقه C4 برای تطبیق مالی نامعتبر است.',
      );
    }
    if (prov.kind == 'physicalTransformation') {
      final reconstructed = _c4AllocateWacCogs(
        carrying: carrying[prov.sourceAssetKey] ?? BigInt.zero,
        remainingQuantity: sourceQtyBefore.toString(),
        soldQuantity: prov.sourceAlloyGrams,
      );
      if (reconstructed != allocated) {
        throw const FormatException(
          'تخصیص بهای C4 با بهای مبدأ بازسازی‌شده هم‌خوان نیست.',
        );
      }
      final sourceCarry = carrying[prov.sourceAssetKey] ?? BigInt.zero;
      if (sourceCarry < allocated) {
        throw const FormatException('بهای مبدأ برای تبدیل C4 کافی نیست.');
      }
      carrying[prov.sourceAssetKey] = sourceCarry - allocated;
      carrying[prov.destAssetKey] =
          (carrying[prov.destAssetKey] ?? BigInt.zero) + allocated;
      if (_c4QtyAfterZeroWithCarry(
            qty: prov.sourceQtyAfter,
            carrying: carrying[prov.sourceAssetKey]!,
          ) ||
          _c4QtyAfterZeroWithCarry(
            qty: prov.destQtyAfter,
            carrying: carrying[prov.destAssetKey]!,
          )) {
        throw const FormatException(
          'استخر C4 نمی‌تواند مقدار صفر با بهای غیرصفر باقی بگذارد.',
        );
      }
      return;
    }
    if (prov.kind != 'physicalTransformationReversal') {
      throw const FormatException('نوع سابقه سیاست C4 نامعتبر است.');
    }
    final original = provByEvent[(prov.originalEventId ?? '').trim()];
    if (original == null) {
      throw const FormatException(
        'برگشت C4 بدون سابقه اصلی برای تطبیق مالی رد شد.',
      );
    }
    if (original.allocatedCarryingToman != prov.allocatedCarryingToman) {
      throw const FormatException('بهای برگشت C4 با رویداد اصلی هم‌خوان نیست.');
    }
    if ((carrying[prov.sourceAssetKey] ?? BigInt.zero).toString() !=
            original.sourceCarryingAfter ||
        (carrying[prov.destAssetKey] ?? BigInt.zero).toString() !=
            original.destCarryingAfter ||
        sourceQtyBefore.toString() != original.sourceQtyAfter ||
        destQtyBefore.toString() != original.destQtyAfter) {
      throw const FormatException(
        'برگشت C4 با مانده بازسازی‌شده مبدأ/مقصد هم‌خوان نیست.',
      );
    }
    final destCarry = carrying[prov.destAssetKey] ?? BigInt.zero;
    if (destCarry < allocated) {
      throw const FormatException('بهای مقصد برای برگشت دقیق کافی نیست.');
    }
    carrying[prov.destAssetKey] = destCarry - allocated;
    carrying[prov.sourceAssetKey] =
        (carrying[prov.sourceAssetKey] ?? BigInt.zero) + allocated;
  }

  bool _c4QtyAfterZeroWithCarry({
    required String qty,
    required BigInt carrying,
  }) {
    try {
      return ZarExactDecimal.parse(qty).unscaled == BigInt.zero &&
          carrying != BigInt.zero;
    } on Object {
      return true;
    }
  }

  void _applyLaterC4PoolCarryingFromHistory({
    required Map<String, Object?> event,
    required String key,
    required ZarExactDecimal qtyBefore,
    required ZarExactDecimal qtyAfter,
    required ZarExactDecimal delta,
    required Map<String, BigInt> carrying,
    required List<Map<String, Object?>> journals,
    required Map<String, List<Map<String, Object?>>> linesByJournal,
    required String inventoryGoldId,
    required String cogsId,
    required Map<String, List<Map<String, Object?>>> journalsByEvent,
  }) {
    final type = '${event['economic_type'] ?? ''}';
    final totals = _c4EventInventoryTotals(
      journals: journals,
      linesByJournal: linesByJournal,
      inventoryGoldId: inventoryGoldId,
      cogsId: cogsId,
    );
    final current = carrying[key] ?? BigInt.zero;
    if (type == 'openingInventory' ||
        (type == 'delivery' && delta.unscaled > BigInt.zero)) {
      if (totals.invDebit <= BigInt.zero || totals.invCredit != BigInt.zero) {
        throw const FormatException(
          'شواهد بهای تحصیل استخر C4 برای تطبیق مالی کافی نیست.',
        );
      }
      carrying[key] = current + totals.invDebit;
      return;
    }
    if (type == 'delivery' && delta.unscaled < BigInt.zero) {
      final soldQty = delta.unsignedMagnitude().toString();
      final expected = _c4AllocateWacCogs(
        carrying: current,
        remainingQuantity: qtyBefore.toString(),
        soldQuantity: soldQty,
      );
      final validZero = journals.any(
        (j) => '${j['memo'] ?? ''}'.contains('cogs:validZero'),
      );
      if (expected == BigInt.zero) {
        if (!validZero &&
            (totals.invCredit != BigInt.zero ||
                totals.cogsDebit != BigInt.zero)) {
          throw const FormatException(
            'بهای صفر فروش استخر C4 با سند حسابداری هم‌خوان نیست.',
          );
        }
      } else if (totals.invCredit != expected || totals.cogsDebit != expected) {
        throw const FormatException(
          'بهای تمام‌شده فروش استخر C4 با تاریخچه حسابداری هم‌خوان نیست.',
        );
      }
      if (current < expected) {
        throw const FormatException('بهای استخر C4 برای فروش کافی نیست.');
      }
      carrying[key] = current - expected;
      if (qtyAfter.unscaled == BigInt.zero && carrying[key] != BigInt.zero) {
        throw const FormatException(
          'فروش نمی‌تواند مقدار صفر با بهای غیرصفر باقی بگذارد.',
        );
      }
      return;
    }
    if (type == 'saleReturn') {
      if (delta.unscaled <= BigInt.zero) {
        throw const FormatException('جهت برگشت فروش استخر C4 نامعتبر است.');
      }
      if (totals.invDebit <= BigInt.zero ||
          totals.invDebit != totals.cogsCredit) {
        throw const FormatException(
          'شواهد بهای برگشت فروش استخر C4 کافی نیست.',
        );
      }
      final originalId = '${_c4EventPayload(event)['originalEventId'] ?? ''}'
          .trim();
      if (originalId.isEmpty) {
        throw const FormatException(
          'برگشت فروش استخر C4 بدون رویداد اصلی رد شد.',
        );
      }
      final originalTotals = _c4EventInventoryTotals(
        journals: journalsByEvent[originalId] ?? const <Map<String, Object?>>[],
        linesByJournal: linesByJournal,
        inventoryGoldId: inventoryGoldId,
        cogsId: cogsId,
      );
      if (originalTotals.cogsDebit <= BigInt.zero &&
          originalTotals.invCredit <= BigInt.zero) {
        throw const FormatException(
          'بهای فروش اصلی برای برگشت استخر C4 موجود نیست.',
        );
      }
      final originalCogs = originalTotals.cogsDebit > BigInt.zero
          ? originalTotals.cogsDebit
          : originalTotals.invCredit;
      if (totals.invDebit > originalCogs) {
        throw const FormatException(
          'بهای برگشت فروش از بهای فروش اصلی بیشتر است.',
        );
      }
      carrying[key] = current + totals.invDebit;
      return;
    }
    if (type == 'purchaseReturn') {
      if (delta.unscaled >= BigInt.zero) {
        throw const FormatException('جهت برگشت خرید استخر C4 نامعتبر است.');
      }
      if (totals.invCredit <= BigInt.zero) {
        throw const FormatException(
          'شواهد بهای برگشت خرید استخر C4 کافی نیست.',
        );
      }
      if (current < totals.invCredit) {
        throw const FormatException('بهای استخر C4 برای برگشت خرید کافی نیست.');
      }
      carrying[key] = current - totals.invCredit;
      if (qtyAfter.unscaled == BigInt.zero && carrying[key] != BigInt.zero) {
        throw const FormatException(
          'برگشت خرید نمی‌تواند مقدار صفر با بهای غیرصفر باقی بگذارد.',
        );
      }
      return;
    }
    throw const FormatException(
      'اثر هزینه‌ای بعدی روی استخر C4 بدون شواهد کافی رد شد.',
    );
  }

  /// Schema-7 melted blocks: real map+list rows required; legacy v5/v6 omit OK.
  void _validateMeltedBackupBlocks(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Object? schemaVersion,
  }) {
    final hasLotsKey = backup.containsKey('meltedLots');
    final hasAssaysKey = backup.containsKey('meltedAssays');
    final isSchema7 = schemaVersion == 7;
    final isSchema8 = schemaVersion == 8;
    final isSchema9 =
        schemaVersion == ZarAccountingDdl.schemaVersion ||
        schemaVersion == 9 ||
        schemaVersion == 10;
    final isCurrent = isSchema7 || isSchema8 || isSchema9;
    // Legacy v5/v6: melted keys optional; C3-intent stripping is never skipped.
    if (!hasLotsKey && !hasAssaysKey) {
      if (isCurrent) {
        throw const FormatException(
          'بک‌آپ schema-7/8/9 بدون بلوک meltedLots/meltedAssays ناقص است.',
        );
      }
      _rejectStrippedC3BindingEvidence(backup, workspaceId: workspaceId);
      return;
    }
    if (hasLotsKey != hasAssaysKey) {
      throw const FormatException(
        'بلوک‌های meltedLots و meltedAssays باید هم‌زمان حاضر باشند.',
      );
    }
    if (!hasLotsKey) return;

    List<Object?> requireRows(String key) {
      final block = backup[key];
      if (block is! Map) {
        throw FormatException('بلوک $key باید map با rows باشد.');
      }
      final rows = block['rows'];
      if (rows is! List) {
        throw FormatException('بلوک $key.rows باید list باشد.');
      }
      return rows;
    }

    final lotRows = requireRows('meltedLots');
    final assayRows = requireRows('meltedAssays');
    final ws = workspaceId.trim();
    final lotsById = <String, ZarMeltedLotRecord>{};

    String exactSqlId(Object? value, String expected) {
      if (value is! String || value != expected) {
        throw const FormatException(
          'شناسه SQL بک‌آپ با مقدار مورد انتظار ناسازگار است.',
        );
      }
      return value;
    }

    for (final raw in lotRows) {
      if (raw is! Map) {
        throw const FormatException(
          'ردیف محمولهٔ آب‌شده در بک‌آپ نامعتبر است.',
        );
      }
      final row = Map<String, Object?>.from(raw);
      final rowWsRaw = row['workspace_id'];
      final lotIdRaw = row['lot_id'];
      final rowActorRaw = row['actor_id'];
      final rowCreatedRaw = row['created_at'];
      if (rowWsRaw is! String ||
          lotIdRaw is! String ||
          rowActorRaw is! String ||
          rowCreatedRaw is! String) {
        throw const FormatException(
          'ردیف محمولهٔ آب‌شده در بک‌آپ نامعتبر است.',
        );
      }
      // Exact typed identity — no trim/normalize that would accept padded keys.
      exactSqlId(rowWsRaw, ws);
      ZarMeltedLotContract.validateLotId(lotIdRaw);
      final lotId = lotIdRaw;
      final payloadRaw = row['payload_json'];
      if (payloadRaw is! String || payloadRaw.trim().isEmpty) {
        throw const FormatException('payload محموله در بک‌آپ نامعتبر است.');
      }
      final map = Map<String, Object?>.from(jsonDecode(payloadRaw) as Map);
      final lot = ZarMeltedLotRecord.fromMap(map);
      if (lot.lotId != lotId || lot.workspaceId != rowWsRaw) {
        throw const FormatException(
          'payload محموله با کلید ردیف بک‌آپ ناسازگار است.',
        );
      }
      if (lot.actorId != rowActorRaw ||
          lot.createdAt.toUtc().toIso8601String() != rowCreatedRaw) {
        throw const FormatException(
          'actor/زمان محموله با ردیف SQL بک‌آپ ناسازگار است.',
        );
      }
      if (lot.originalLotId != null && lot.originalLotId!.trim().isNotEmpty) {
        if (schemaVersion != 9 &&
            schemaVersion != 10 &&
            schemaVersion != ZarAccountingDdl.schemaVersion) {
          throw const FormatException('بک‌آپ شامل ارجاع والد غیرمجاز C1 است.');
        }
      }
      if (lotsById.containsKey(lotId)) {
        throw const FormatException('شناسه محموله در بک‌آپ تکراری است.');
      }
      lotsById[lotId] = lot;
    }

    final assaysByLot = <String, List<ZarMeltedAssayRecord>>{};
    for (final raw in assayRows) {
      if (raw is! Map) {
        throw const FormatException('ردیف ری‌گیری بک‌آپ نامعتبر است.');
      }
      final row = Map<String, Object?>.from(raw);
      final rowWsRaw = row['workspace_id'];
      final lotIdRaw = row['lot_id'];
      final assayIdRaw = row['assay_id'];
      final colFpRaw = row['content_fingerprint'];
      final rowActorRaw = row['actor_id'];
      final rowRecordedRaw = row['recorded_at'];
      if (rowWsRaw is! String ||
          lotIdRaw is! String ||
          assayIdRaw is! String ||
          colFpRaw is! String ||
          rowActorRaw is! String ||
          rowRecordedRaw is! String) {
        throw const FormatException('ردیف ری‌گیری بک‌آپ نامعتبر است.');
      }
      exactSqlId(rowWsRaw, ws);
      ZarMeltedLotContract.validateLotId(lotIdRaw);
      final lotId = lotIdRaw;
      final assayId = assayIdRaw;
      // Reject padded assay ids (same canonical boundary as durable writes).
      if (assayId.trim().isEmpty ||
          assayId.trim() != assayId ||
          assayId.contains(':')) {
        throw const FormatException('ردیف ری‌گیری بک‌آپ نامعتبر است.');
      }
      if (!lotsById.containsKey(lotId)) {
        throw const FormatException('ری‌گیری یتیم بدون محموله در بک‌آپ رد شد.');
      }
      final payloadRaw = row['payload_json'];
      if (payloadRaw is! String || payloadRaw.trim().isEmpty) {
        throw const FormatException('payload ری‌گیری در بک‌آپ نامعتبر است.');
      }
      final map = Map<String, Object?>.from(jsonDecode(payloadRaw) as Map);
      final assay = ZarMeltedAssayRecord.fromMap(map);
      if (assay.assayId != assayId ||
          assay.lotId != lotId ||
          assay.workspaceId != rowWsRaw) {
        throw const FormatException(
          'payload ری‌گیری با کلید ردیف بک‌آپ ناسازگار است.',
        );
      }
      if (assay.actorId != rowActorRaw ||
          assay.recordedAt.toUtc().toIso8601String() != rowRecordedRaw) {
        throw const FormatException(
          'actor/زمان ری‌گیری با ردیف SQL بک‌آپ ناسازگار است.',
        );
      }
      final derived = ZarMeltedLotContract.fingerprintOf(assay);
      if (colFpRaw.isEmpty ||
          assay.contentFingerprint != derived ||
          colFpRaw != derived) {
        throw const FormatException('اثرانگشت ری‌گیری در بک‌آپ ناسازگار است.');
      }
      assaysByLot.putIfAbsent(lotId, () => []).add(assay);
    }

    // Validate every lot — including lots with zero assays (forged mismatch).
    for (final entry in lotsById.entries) {
      final lot = entry.value;
      final assays = assaysByLot[entry.key] ?? const <ZarMeltedAssayRecord>[];
      ZarMeltedLotContract.assertAssayHistoryIntegrity(
        assays,
        workspaceId: workspaceId,
        lotId: entry.key,
        declaredFineness: lot.declaredFineness,
      );
      final current = ZarMeltedLotContract.currentAssay(assays);
      final expectedMismatch = ZarMeltedLotContract.hasAssayMismatch(
        declaredFineness: lot.declaredFineness,
        current: current,
      );
      if (lot.assayMismatchNoted != expectedMismatch) {
        throw const FormatException(
          'پرچم ناهم‌خوانی محموله با تاریخچه ری‌گیری ناسازگار است.',
        );
      }
    }

    _validateMeltedBindingBackupBlock(
      backup,
      workspaceId: workspaceId,
      schemaVersion: schemaVersion,
      lotsById: lotsById,
    );
    _rejectStrippedC3BindingEvidence(backup, workspaceId: workspaceId);
  }

  void _validateMeltedBindingBackupBlock(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Object? schemaVersion,
    required Map<String, ZarMeltedLotRecord> lotsById,
  }) {
    final isSchema8 = schemaVersion == 8;
    final isSchema9 =
        schemaVersion == ZarAccountingDdl.schemaVersion ||
        schemaVersion == 9 ||
        schemaVersion == 10;
    final hasKey = backup.containsKey('meltedLotBindings');
    if (!hasKey) {
      if (isSchema8 || isSchema9) {
        throw const FormatException(
          'بک‌آپ schema-8/9 بدون بلوک meltedLotBindings ناقص است.',
        );
      }
      return;
    }
    final block = backup['meltedLotBindings'];
    if (block is! Map) {
      throw const FormatException(
        'بلوک meltedLotBindings باید map با rows باشد.',
      );
    }
    final rows = block['rows'];
    if (rows is! List) {
      throw const FormatException(
        'بلوک meltedLotBindings.rows باید list باشد.',
      );
    }
    final ws = workspaceId.trim();
    final parsed = <ZarMeltedLotBindingRecord>[];
    final seen = <String>{};
    for (final raw in rows) {
      if (raw is! Map) {
        throw const FormatException('ردیف پیوند محموله در بک‌آپ نامعتبر است.');
      }
      final row = Map<String, Object?>.from(raw);
      final rec = ZarMeltedLotBindingRecord.fromSqlRow(row);
      if (rec.workspaceId != ws) {
        throw const FormatException(
          'پیوند محموله متعلق به فضای کاری دیگری است.',
        );
      }
      if (!lotsById.containsKey(rec.lotId)) {
        throw const FormatException(
          'پیوند محموله به محمولهٔ ناموجود اشاره دارد.',
        );
      }
      final lot = lotsById[rec.lotId]!;
      if (lot.economicAssetKey != rec.economicAssetKey ||
          lot.cashboxId != rec.cashboxId ||
          lot.ownership != rec.ownership) {
        throw const FormatException(
          'پیوند محموله با مشخصات محموله ناسازگار است.',
        );
      }
      if (!seen.add(rec.bindingId)) {
        throw const FormatException('شناسه پیوند محموله تکراری است.');
      }
      parsed.add(rec);
    }
    final byLot = <String, List<ZarMeltedLotBindingRecord>>{};
    for (final b in parsed) {
      byLot.putIfAbsent(b.lotId, () => []).add(b);
    }
    for (final list in byLot.values) {
      ZarMeltedLotC3Math.remainingGrams(list);
    }
    _validateMeltedBindingAccountingLinks(
      backup,
      workspaceId: ws,
      bindings: parsed,
      lotsById: lotsById,
    );
  }

  void _rejectStrippedC3BindingEvidence(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    final block = backup['meltedLotBindings'];
    final rows = (block is Map ? (block['rows'] as List?) : null) ?? const [];
    if (rows.isNotEmpty) return;
    final events = (backup['events'] as Map?)?['rows'] as List? ?? const [];
    for (final raw in events) {
      if (raw is! Map) continue;
      final ws = (raw['workspace_id'] as String?)?.trim();
      if (ws != workspaceId.trim()) continue;
      final payloadJson = raw['payload_json'] as String?;
      if (payloadJson == null || payloadJson.isEmpty) continue;
      final payload = Map<String, Object?>.from(jsonDecode(payloadJson) as Map);
      final lot = (payload['meltedLotId'] as String?)?.trim();
      if (lot != null && lot.isNotEmpty) {
        throw const FormatException(
          'حذف پیوندهای C3 هنگام وجود meltedLotId در رویدادها رد شد.',
        );
      }
    }
  }

  void _validateMeltedBindingAccountingLinks(
    Map<String, Object?> backup, {
    required String workspaceId,
    required List<ZarMeltedLotBindingRecord> bindings,
    required Map<String, ZarMeltedLotRecord> lotsById,
  }) {
    final events = <String, Map<String, Object?>>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final id = raw['event_id'] as String?;
      if (id == null || id.isEmpty) continue;
      events[id] = Map<String, Object?>.from(raw);
    }
    final movements = <String, Map<String, Object?>>{};
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final id = raw['movement_id'] as String?;
      if (id == null || id.isEmpty) continue;
      movements[id] = Map<String, Object?>.from(raw);
    }
    ZarMeltedLotC3Math.validateDurableBindingGraph(
      workspaceId: workspaceId,
      bindings: bindings,
      eventsById: events,
      movementsById: movements,
      lotsById: lotsById,
    );
  }

  void validateDurableMeltedBindings(String workspaceId) {
    final ws = workspaceId.trim();
    final lots = _hydrateMeltedLots(ws);
    final bindings = loadMeltedLotBindings(ws);
    final events = <String, Map<String, Object?>>{
      for (final r in _db.select(
        'SELECT * FROM zar_acct_events WHERE workspace_id = ?',
        [ws],
      ))
        r['event_id'] as String: {for (final k in r.keys) k: r[k]},
    };
    final movements = <String, Map<String, Object?>>{
      for (final r in _db.select(
        'SELECT * FROM zar_acct_movements WHERE workspace_id = ?',
        [ws],
      ))
        r['movement_id'] as String: {for (final k in r.keys) k: r[k]},
    };
    ZarMeltedLotC3Math.validateDurableBindingGraph(
      workspaceId: ws,
      bindings: bindings,
      eventsById: events,
      movementsById: movements,
      lotsById: lots,
    );
    final backup = {
      'events': {'rows': events.values.toList()},
      'meltedLotBindings': {
        'rows': [for (final b in bindings) b.toSqlRow()],
      },
    };
    _rejectStrippedC3BindingEvidence(backup, workspaceId: ws);
  }

  static const _pricingSnapshotSelectCols =
      '''workspace_id, snapshot_id, identity_key, payload_json,
         content_fingerprint, captured_at, actor_id''';

  ZarManufacturedPricingSnapshot _validatePricingSnapshotRow(
    Map<String, Object?> row,
  ) {
    return zarValidateDurablePricingSnapshotRow(
      workspaceId: row['workspace_id']! as String,
      snapshotId: row['snapshot_id']! as String,
      identityKey: row['identity_key']! as String,
      actorId: row['actor_id']! as String,
      capturedAt: row['captured_at']! as String,
      contentFingerprint: row['content_fingerprint']! as String,
      payloadMap: Map<String, Object?>.from(
        jsonDecode(row['payload_json'] as String) as Map,
      ),
    );
  }

  /// E2-B2 authorized immutable pricing snapshot write — no financial effects.
  ///
  /// Requires the manufactured piece to exist in the authoritative catalog for
  /// [boundWorkspaceId] and binds N/F/P + sealed attributes before mutation.
  ZarManufacturedPricingSnapshot insertAuthorizedManufacturedPricingSnapshot({
    required ZarManufacturedPricingSnapshot snapshot,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    required String boundWorkspaceId,
  }) {
    zarRequireManufacturedPricingOwnerWrite(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final ws = boundWorkspaceId.trim();
    if (snapshot.workspaceId.trim() != ws) {
      throw const FormatException('اسنپ‌شات متعلق به فضای کاری دیگری است.');
    }
    if (snapshot.actorId.trim() != actorId.trim()) {
      throw const FormatException('عامل اسنپ‌شات با مجوز هم‌خوان نیست.');
    }
    // Re-hydrate + re-verify fingerprint/policy before any durable mutation.
    final verified = ZarManufacturedPricingSnapshot.fromMap(snapshot.toMap());
    if (verified.contentFingerprint != snapshot.contentFingerprint ||
        verified.snapshotId != snapshot.snapshotId ||
        verified.workspaceId.trim() != ws ||
        verified.identityKey != snapshot.identityKey ||
        verified.actorId.trim() != actorId.trim() ||
        verified.capturedAt.toUtc().toIso8601String() !=
            snapshot.capturedAt.toUtc().toIso8601String()) {
      throw const FormatException('اسنپ‌شات قیمت از نظر داخلی ناسازگار است.');
    }

    final existing = _db.select(
      '''SELECT $_pricingSnapshotSelectCols
         FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ? AND snapshot_id = ?''',
      [ws, verified.snapshotId],
    );
    if (existing.isNotEmpty) {
      final prior = _validatePricingSnapshotRow(existing.first);
      final priorJson = ZarCanonicalAccountingCommand.canonicalJson(
        prior.toMap(),
      );
      final verifiedJson = ZarCanonicalAccountingCommand.canonicalJson(
        verified.toMap(),
      );
      if (prior.contentFingerprint == verified.contentFingerprint &&
          priorJson == verifiedJson) {
        return prior;
      }
      throw const FormatException(
        'شناسه اسنپ‌شات تکراری با محتوای متفاوت رد شد.',
      );
    }

    _db.execute('BEGIN IMMEDIATE');
    try {
      // Authoritative catalog must exist and match sealed pricing attributes.
      final catalog = _hydrateManufacturedCatalogRecords(ws);
      final piece = catalog[verified.identityKey];
      if (piece == null) {
        throw const FormatException(
          'قطعه در کاتالوگ مهرشده یافت نشد؛ ثبت اسنپ‌شات قیمت رد شد.',
        );
      }
      zarAssertPricingBoundToSealedCatalog(
        catalogPiece: piece,
        input: verified.pricing.policyInput,
        pricing: verified.pricing,
      );
      final expectedSealedFp = zarManufacturedSealedAttributeFingerprint(piece);
      if (expectedSealedFp != verified.sealedAttributeFingerprint) {
        throw const FormatException(
          'اثرانگشت ویژگی‌های مهرشده با کاتالوگ ناسازگار است.',
        );
      }
      if (piece.workspaceId.trim() != ws) {
        throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
      }

      final payload = verified.toMap();
      final capturedIso = verified.capturedAt.toUtc().toIso8601String();
      _db.execute(
        '''INSERT INTO zar_acct_mgold_pricing_snapshots(
             workspace_id, snapshot_id, identity_key, payload_json,
             content_fingerprint, captured_at, actor_id
           ) VALUES (?,?,?,?,?,?,?)''',
        [
          ws,
          verified.snapshotId,
          verified.identityKey,
          jsonEncode(payload),
          verified.contentFingerprint,
          capturedIso,
          actorId,
        ],
      );
      final verifyRows = _db.select(
        '''SELECT $_pricingSnapshotSelectCols
           FROM zar_acct_mgold_pricing_snapshots
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [ws, verified.snapshotId],
      );
      if (verifyRows.isEmpty) {
        throw const FormatException('پایداری اسنپ‌شات قیمت ناموفق بود.');
      }
      final roundTrip = _validatePricingSnapshotRow(verifyRows.first);
      if (roundTrip.contentFingerprint != verified.contentFingerprint) {
        throw const FormatException('پایداری اسنپ‌شات قیمت ناموفق بود.');
      }
      _db.execute('COMMIT');
      return roundTrip;
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore
      }
      rethrow;
    }
  }

  ZarManufacturedPricingSnapshot? loadAuthorizedManufacturedPricingSnapshot({
    required String boundWorkspaceId,
    required String snapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    zarRequireManufacturedPricingRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final rows = _db.select(
      '''SELECT $_pricingSnapshotSelectCols
         FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ? AND snapshot_id = ?''',
      [boundWorkspaceId.trim(), snapshotId.trim()],
    );
    if (rows.isEmpty) return null;
    return _validatePricingSnapshotRow(rows.first);
  }

  /// Latest sealed pricing snapshot id for a manufactured identity (newest first).
  String? latestAuthorizedManufacturedPricingSnapshotId({
    required String boundWorkspaceId,
    required String identityKey,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
  }) {
    zarRequireManufacturedPricingRead(
      boundWorkspaceId: boundWorkspaceId,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    final rows = _db.select(
      '''SELECT snapshot_id FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ? AND identity_key = ?
         ORDER BY captured_at DESC, snapshot_id DESC
         LIMIT 1''',
      [boundWorkspaceId.trim(), identityKey.trim()],
    );
    if (rows.isEmpty) return null;
    return rows.first['snapshot_id'] as String?;
  }

  /// E2-B3: authoritative durable catalog + pricing for purchase binding.
  ///
  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  })
  _resolveTx14IntegrityBinding({
    required String workspaceId,
    required String identityKey,
    required String pricingSnapshotId,
  }) {
    final ws = workspaceId.trim();
    final ik = identityKey.trim();
    final sid = pricingSnapshotId.trim();
    final catalog = _hydrateManufacturedCatalogRecords(ws);
    final piece = catalog[ik];
    if (piece == null) {
      throw const FormatException(
        'قطعه در کاتالوگ مهرشده یافت نشد؛ بازسازی TX-14 متوقف شد.',
      );
    }
    if (piece.workspaceId.trim() != ws) {
      throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
    }
    final rows = _db.select(
      '''SELECT $_pricingSnapshotSelectCols
         FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ? AND snapshot_id = ?''',
      [ws, sid],
    );
    if (rows.isEmpty) {
      throw const FormatException(
        'اسنپ‌شات قیمت مهرشده یافت نشد؛ بازسازی TX-14 متوقف شد.',
      );
    }
    final snapshot = _validatePricingSnapshotRow(rows.first);
    if (snapshot.identityKey != ik) {
      throw const FormatException(
        'اسنپ‌شات قیمت به قطعهٔ دیگری پیوند خورده است.',
      );
    }
    zarAssertPricingBoundToSealedCatalog(
      catalogPiece: piece,
      input: snapshot.pricing.policyInput,
      pricing: snapshot.pricing,
    );
    return (catalogPiece: piece, pricingSnapshot: snapshot);
  }

  /// Caller maps are ignored — both rows must exist in SQLite and pass the
  /// accepted B1/B2 hydrate / durable-row validators under [trustedPermissions].
  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  })
  resolveAuthoritativeManufacturedPurchaseBinding({
    required String boundWorkspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    Map<String, Object?>? callerCatalogPiece,
    Map<String, Object?>? callerPricingSnapshot,
  }) {
    final ws = boundWorkspaceId.trim();
    final ik = identityKey.trim();
    final sid = pricingSnapshotId.trim();
    zarRequireManufacturedPricingRead(
      boundWorkspaceId: ws,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );
    _requireManufacturedCatalogRead(
      boundWorkspaceId: ws,
      actorId: actorId,
      trustedPermissions: trustedPermissions,
    );

    final catalog = _hydrateManufacturedCatalogRecords(ws);
    final piece = catalog[ik];
    if (piece == null) {
      throw const FormatException(
        'قطعه در کاتالوگ مهرشده یافت نشد؛ توافق خرید رد شد.',
      );
    }
    if (piece.workspaceId.trim() != ws) {
      throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
    }

    final rows = _db.select(
      '''SELECT $_pricingSnapshotSelectCols
         FROM zar_acct_mgold_pricing_snapshots
         WHERE workspace_id = ? AND snapshot_id = ?''',
      [ws, sid],
    );
    if (rows.isEmpty) {
      throw const FormatException(
        'اسنپ‌شات قیمت مهرشده یافت نشد؛ توافق خرید رد شد.',
      );
    }
    final snapshot = _validatePricingSnapshotRow(rows.first);
    if (snapshot.identityKey != ik) {
      throw const FormatException(
        'اسنپ‌شات قیمت به قطعهٔ دیگری پیوند خورده است.',
      );
    }
    zarAssertPricingBoundToSealedCatalog(
      catalogPiece: piece,
      input: snapshot.pricing.policyInput,
      pricing: snapshot.pricing,
    );
    final expectedSealedFp = zarManufacturedSealedAttributeFingerprint(piece);
    if (expectedSealedFp != snapshot.sealedAttributeFingerprint) {
      throw const FormatException(
        'اثرانگشت ویژگی‌های مهرشده با کاتالوگ ناسازگار است.',
      );
    }

    // Caller maps, if present, must match durable canonical content exactly.
    if (callerCatalogPiece != null) {
      final caller = ZarManufacturedPieceRecord.fromMap(
        Map<String, Object?>.from(callerCatalogPiece),
      );
      final durableJson = ZarCanonicalAccountingCommand.canonicalJson(
        piece.toMap(),
      );
      final callerJson = ZarCanonicalAccountingCommand.canonicalJson(
        caller.toMap(),
      );
      if (durableJson != callerJson) {
        throw const FormatException(
          'payload کاتالوگ با رکورد پایدار هم‌خوان نیست.',
        );
      }
    }
    if (callerPricingSnapshot != null) {
      final caller = ZarManufacturedPricingSnapshot.fromMap(
        Map<String, Object?>.from(callerPricingSnapshot),
      );
      if (caller.contentFingerprint != snapshot.contentFingerprint ||
          ZarCanonicalAccountingCommand.canonicalJson(caller.toMap()) !=
              ZarCanonicalAccountingCommand.canonicalJson(snapshot.toMap())) {
        throw const FormatException(
          'payload اسنپ‌شات با رکورد پایدار هم‌خوان نیست.',
        );
      }
    }

    return (catalogPiece: piece, pricingSnapshot: snapshot);
  }

  void saveUserPrefs(
    String workspaceId,
    String userId,
    Map<String, Object?> payload,
  ) {
    _db.execute(
      'INSERT OR REPLACE INTO zar_acct_user_prefs(workspace_id, user_id, payload_json, updated_at) VALUES (?,?,?,?)',
      [
        workspaceId,
        userId,
        jsonEncode(payload),
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Map<String, Object?>? loadUserPrefs(String workspaceId, String userId) {
    final rows = _db.select(
      'SELECT payload_json FROM zar_acct_user_prefs WHERE workspace_id = ? AND user_id = ?',
      [workspaceId, userId],
    );
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(
      jsonDecode(rows.first['payload_json'] as String) as Map,
    );
  }

  void rejectDirectJournalUpdate(String journalId) {
    final rows = _db.select(
      'SELECT status FROM zar_acct_journals WHERE journal_id = ?',
      [journalId],
    );
    if (rows.isEmpty) {
      throw const FormatException('سند یافت نشد.');
    }
    if (rows.first['status'] == 'posted') {
      throw const FormatException(
        'سند ثبت‌شده قابل ویرایش/حذف مستقیم نیست؛ از reversal استفاده کنید.',
      );
    }
  }

  /// Updates durable sync status for one event (ack / reject / conflict).
  void markEventSyncStatus(String eventId, String syncStatus) {
    _db.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      [syncStatus, eventId],
    );
  }

  String? eventPayloadFingerprint(String eventId) {
    final rows = _db.select(
      'SELECT payload_fingerprint FROM zar_acct_events WHERE event_id = ?',
      [eventId],
    );
    if (rows.isEmpty) return null;
    return rows.first['payload_fingerprint'] as String?;
  }

  /// Resolves the durable event id for an idempotency key (post-snapshot safe).
  String? eventIdForIdempotencyKey(String idempotencyKey) {
    final key = idempotencyKey.trim();
    if (key.isEmpty) return null;
    final rows = _db.select(
      '''SELECT event_id FROM zar_acct_events
         WHERE idempotency_key = ? LIMIT 1''',
      [key],
    );
    if (rows.isEmpty) return null;
    return (rows.first['event_id'] as String?)?.trim();
  }

  /// True when the durable event for [idempotencyKey] is already acknowledged.
  bool isIdempotencyAcknowledged(String idempotencyKey) {
    final key = idempotencyKey.trim();
    if (key.isEmpty) return false;
    final rows = _db.select(
      '''SELECT sync_status FROM zar_acct_events
         WHERE idempotency_key = ? LIMIT 1''',
      [key],
    );
    if (rows.isEmpty) return false;
    return (rows.first['sync_status'] as String?) ==
        ZarAccountingLedgerStore.syncAcknowledged;
  }

  /// Updates provisional delivery event payload + fingerprint after obligation
  /// remap. Does not change economic meaning beyond the server-minted id.
  void rewriteProvisionalDeliveryObligation({
    required String eventId,
    required String serverObligationId,
    required String newFingerprint,
  }) {
    final eid = eventId.trim();
    final sid = serverObligationId.trim();
    final fp = newFingerprint.trim();
    if (eid.isEmpty || sid.isEmpty || fp.isEmpty) {
      throw const FormatException('remap تحویل: شناسه یا اثرانگشت خالی است.');
    }
    final rows = _db.select(
      '''SELECT payload_json, sync_status, economic_type, idempotency_key
         FROM zar_acct_events WHERE event_id = ?''',
      [eid],
    );
    if (rows.isEmpty) {
      throw FormatException('رویداد provisional برای remap یافت نشد: $eid');
    }
    final row = rows.first;
    if (row['economic_type'] != 'delivery') {
      throw FormatException(
        'فقط رویداد delivery قابل remap است: ${row['economic_type']}',
      );
    }
    final status = (row['sync_status'] as String?) ?? '';
    // Remap is allowed while still provisional/pending confirmation. Rejected
    // or already-acknowledged rows must not change economic fingerprint.
    if (status == ZarAccountingLedgerStore.syncAcknowledged ||
        status == ZarAccountingLedgerStore.syncRejected ||
        status == ZarAccountingLedgerStore.syncConflict) {
      throw FormatException(
        'remap فقط برای رویداد provisional مجاز است: $status',
      );
    }
    final payload = Map<String, Object?>.from(
      jsonDecode(row['payload_json'] as String) as Map,
    );
    final priorLocal = (payload['obligationId'] as String?)?.trim() ?? '';
    payload['obligationId'] = sid;
    final rewrittenBooking = _rewriteTx14BookingIfProvenRemap(
      booking: payload['tx14Booking'],
      eventId: eid,
      provenPriorObligationId: priorLocal,
      nextObligationId: sid,
    );
    if (rewrittenBooking != null) {
      payload['tx14Booking'] = rewrittenBooking;
    }
    payload.remove('localObligationIdPrior');
    _db.execute(
      '''UPDATE zar_acct_events
         SET payload_json = ?, payload_fingerprint = ?
         WHERE event_id = ?''',
      [jsonEncode(payload), fp, eid],
    );
    // Keep fulfilment FK aligned only when the target obligation row exists.
    // Never rewrite sibling recognized AR/AP fulfilments onto the native id.
    final oblExists = _db.select(
      'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
      [sid],
    );
    if (oblExists.isNotEmpty) {
      _retargetNativeDeliveryFulfilment(
        eventId: eid,
        serverObligationId: sid,
        localObligationId: priorLocal.isNotEmpty ? priorLocal : sid,
      );
    }
  }

  /// Atomically remaps pending delivery outbox payload + provisional event
  /// fingerprint + fulfilment FK in one SQLite transaction (unified DB).
  void remapPendingDeliveryAtomically({
    required String outboxId,
    required String eventId,
    required String localObligationId,
    required String serverObligationId,
    required String newFingerprint,
  }) {
    final oid = outboxId.trim();
    final eid = eventId.trim();
    final local = localObligationId.trim();
    final sid = serverObligationId.trim();
    final fp = newFingerprint.trim();
    if (oid.isEmpty ||
        eid.isEmpty ||
        local.isEmpty ||
        sid.isEmpty ||
        fp.isEmpty) {
      throw const FormatException('remap اتمی: شناسه خالی است.');
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      final outRows = _db.select(
        '''SELECT payload_json, entity_type, status
           FROM zar_sync_outbox_entries WHERE id = ?''',
        [oid],
      );
      if (outRows.isEmpty) {
        throw FormatException('ردیف outbox برای remap یافت نشد: $oid');
      }
      final out = outRows.first;
      if (out['entity_type'] != 'accounting_event') {
        throw FormatException(
          'نوع outbox برای remap نامعتبر: ${out['entity_type']}',
        );
      }
      if ((out['status'] as String?) != 'pending') {
        throw FormatException(
          'remap فقط برای outbox pending مجاز است: ${out['status']}',
        );
      }
      final envelope = Map<String, Object?>.from(
        jsonDecode(out['payload_json'] as String) as Map,
      );
      final command = Map<String, Object?>.from(envelope['command'] as Map);
      final economicType = '${command['economicType'] ?? ''}';
      if (economicType != 'delivery' &&
          economicType != 'payablePayment' &&
          economicType != 'collection' &&
          economicType != 'posCapture' &&
          economicType != 'checkReceive' &&
          economicType != 'checkIssue') {
        throw FormatException(
          'فقط فرمان delivery/payablePayment/collection/posCapture/checkReceive/checkIssue قابل remap است: $economicType',
        );
      }
      final payload = Map<String, Object?>.from(command['payload'] as Map);
      final prior = (payload['obligationId'] as String?)?.trim() ?? '';
      final implicitCollection = economicType == 'collection' && prior.isEmpty;
      if (local == sid && (prior == sid || implicitCollection)) {
        _db.execute('COMMIT');
        return;
      }
      if (prior.isNotEmpty && prior != local && prior != sid) {
        throw FormatException(
          'obligationId outbox با شناسه محلی مورد انتظار هم‌خوان نیست: $prior',
        );
      }
      // Implicit ordinary collection keeps the original omitted obligationId.
      // Fulfilment FK remap remains the allocation authority.
      if (!implicitCollection) {
        payload['obligationId'] = sid;
      }
      payload.remove('localObligationIdPrior');
      command['payload'] = payload;
      envelope['command'] = command;
      envelope['localObligationIdPrior'] = local;
      final now = DateTime.now().toUtc().microsecondsSinceEpoch;
      _db.execute(
        '''UPDATE zar_sync_outbox_entries
           SET payload_json = ?, updated_at_micros = ?
           WHERE id = ?''',
        [jsonEncode(envelope), now, oid],
      );

      final evRows = _db.select(
        '''SELECT payload_json, sync_status, economic_type
           FROM zar_acct_events WHERE event_id = ?''',
        [eid],
      );
      if (evRows.isEmpty) {
        throw FormatException('رویداد provisional برای remap یافت نشد: $eid');
      }
      final ev = evRows.first;
      final eventType = '${ev['economic_type'] ?? ''}';
      if (eventType != 'delivery' &&
          eventType != 'payablePayment' &&
          eventType != 'collection' &&
          eventType != 'posCapture' &&
          eventType != 'checkReceive' &&
          eventType != 'checkIssue') {
        throw FormatException(
          'فقط رویداد delivery/payablePayment/collection/posCapture/checkReceive/checkIssue قابل remap است: $eventType',
        );
      }
      final status = (ev['sync_status'] as String?) ?? '';
      if (status == ZarAccountingLedgerStore.syncAcknowledged ||
          status == ZarAccountingLedgerStore.syncRejected ||
          status == ZarAccountingLedgerStore.syncConflict) {
        throw FormatException(
          'remap فقط برای رویداد provisional مجاز است: $status',
        );
      }
      final evPayload = Map<String, Object?>.from(
        jsonDecode(ev['payload_json'] as String) as Map,
      );
      // Event payload mirrors transport command (no local-only keys).
      // Implicit ordinary collection keeps omitted obligationId and original
      // fingerprint; fulfilment FK remap remains the allocation authority.
      if (eventType == 'collection' && prior.isEmpty) {
        evPayload.remove('obligationId');
      } else if (!(eventType == 'collection' &&
          '${evPayload['obligationId'] ?? ''}'.trim().isEmpty)) {
        evPayload['obligationId'] = sid;
      }
      final rewrittenBooking = _rewriteTx14BookingIfProvenRemap(
        booking: evPayload['tx14Booking'],
        eventId: eid,
        provenPriorObligationId: local,
        nextObligationId: sid,
      );
      if (rewrittenBooking != null) {
        evPayload['tx14Booking'] = rewrittenBooking;
      }
      evPayload.remove('localObligationIdPrior');
      final storedFingerprint =
          (eventType == 'collection' &&
              '${evPayload['obligationId'] ?? ''}'.trim().isEmpty)
          ? ZarCanonicalAccountingCommand.fingerprint(
              workspaceId: '${command['workspaceId'] ?? ''}',
              economicType: ZarSettlementEconomicType.collection,
              effectiveAt: DateTime.parse(
                '${command['effectiveAt'] ?? ''}',
              ).toUtc(),
              payload: evPayload,
            )
          : fp;
      _db.execute(
        '''UPDATE zar_acct_events
           SET payload_json = ?, payload_fingerprint = ?
           WHERE event_id = ?''',
        [jsonEncode(evPayload), storedFingerprint, eid],
      );
      // Fulfilment FK can only move onto an already-present obligation row
      // (authoritative snapshot / agreement apply). Otherwise leave the local
      // fulfilment id; outbox+event still remapped for transport.
      // Sibling recognized AR/AP rows stay on their own obligation ids.
      final oblExists = _db.select(
        'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
        [sid],
      );
      if (oblExists.isNotEmpty) {
        _retargetNativeDeliveryFulfilment(
          eventId: eid,
          serverObligationId: sid,
          localObligationId: local,
        );
      }
      _db.execute('COMMIT');
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore
      }
      rethrow;
    }
  }

  /// Repairs a half-applied remap after crash: if outbox already has the
  /// server id but the provisional event still references the local id (or
  /// vice versa), align both to the authoritative server id when recoverable.
  bool recoverPendingDeliveryRemapIfNeeded({
    required String outboxId,
    required String eventId,
  }) {
    final oid = outboxId.trim();
    final eid = eventId.trim();
    if (oid.isEmpty || eid.isEmpty) return false;
    final outRows = _db.select(
      'SELECT payload_json, status FROM zar_sync_outbox_entries WHERE id = ?',
      [oid],
    );
    final evRows = _db.select(
      '''SELECT payload_json, sync_status, payload_fingerprint, economic_type
         FROM zar_acct_events WHERE event_id = ?''',
      [eid],
    );
    if (outRows.isEmpty || evRows.isEmpty) return false;
    if ((outRows.first['status'] as String?) != 'pending') return false;
    final ev = evRows.first;
    if (ev['economic_type'] != 'delivery') return false;
    final status = (ev['sync_status'] as String?) ?? '';
    if (status == ZarAccountingLedgerStore.syncAcknowledged ||
        status == ZarAccountingLedgerStore.syncRejected ||
        status == ZarAccountingLedgerStore.syncConflict) {
      return false;
    }
    final envelope = Map<String, Object?>.from(
      jsonDecode(outRows.first['payload_json'] as String) as Map,
    );
    final command = Map<String, Object?>.from(envelope['command'] as Map);
    final outPayload = Map<String, Object?>.from(command['payload'] as Map);
    final evPayload = Map<String, Object?>.from(
      jsonDecode(ev['payload_json'] as String) as Map,
    );
    final outObl = (outPayload['obligationId'] as String?)?.trim() ?? '';
    final evObl = (evPayload['obligationId'] as String?)?.trim() ?? '';
    final prior = (envelope['localObligationIdPrior'] as String?)?.trim() ?? '';
    if (outObl.isEmpty || evObl.isEmpty) return false;
    if (outObl == evObl) {
      // Already aligned; ensure prior correspondence is recorded.
      if (prior.isEmpty) return false;
      return false;
    }
    // Half-applied: prefer server id already present on either side, using
    // recorded prior local id when available.
    final String server;
    final String local;
    if (prior.isNotEmpty) {
      if (outObl == prior && evObl != prior) {
        local = prior;
        server = evObl;
      } else if (evObl == prior && outObl != prior) {
        local = prior;
        server = outObl;
      } else {
        return false;
      }
    } else {
      return false;
    }
    final at = (command['effectiveAt'] as String?)?.trim() ?? '';
    final ws = (command['workspaceId'] as String?)?.trim() ?? '';
    if (at.isEmpty || ws.isEmpty) return false;
    final remapped = Map<String, Object?>.from(outPayload)
      ..['obligationId'] = server
      ..remove('localObligationIdPrior');
    final fp = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: ws,
      economicType: ZarSettlementEconomicType.delivery,
      effectiveAt: DateTime.parse(at).toUtc(),
      payload: remapped,
    );
    remapPendingDeliveryAtomically(
      outboxId: oid,
      eventId: eid,
      localObligationId: local,
      serverObligationId: server,
      newFingerprint: fp,
    );
    return true;
  }

  /// Opening-event idempotency that created this obligation row.
  String? obligationOpeningIdempotencyKey(String obligationId) {
    final opening = obligationOpeningEventId(obligationId);
    if (opening == null || opening.isEmpty) return null;
    final rows = _db.select(
      'SELECT workspace_id FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
      [obligationId.trim()],
    );
    if (rows.isEmpty) return null;
    return _localEventIdempotency(
      workspaceId: '${rows.first['workspace_id'] ?? ''}',
      eventId: opening,
    );
  }

  /// Unique current obligation proven by opening-event idempotency.
  /// Person/kind/amount alone are not identity.
  String? findObligationIdByOpeningLineage({
    required String workspaceId,
    required String openingIdempotencyKey,
    required String personId,
    required String economicKind,
  }) {
    final wantIdem = openingIdempotencyKey.trim();
    if (wantIdem.isEmpty) return null;
    final hits = <String>[];
    final rows = _db.select(
      '''SELECT o.obligation_id, o.event_id, o.person_id, o.payload_json
         FROM zar_acct_obligations o
         WHERE o.workspace_id = ?''',
      [workspaceId.trim()],
    );
    for (final row in rows) {
      final id = '${row['obligation_id'] ?? ''}'.trim();
      final eventId = '${row['event_id'] ?? ''}'.trim();
      if (id.isEmpty || eventId.isEmpty) continue;
      final idem = _localEventIdempotency(
        workspaceId: workspaceId,
        eventId: eventId,
      );
      if (idem != wantIdem) continue;
      Map<String, Object?> map;
      try {
        map = Map<String, Object?>.from(
          jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        continue;
      }
      if ('${map['economicKind'] ?? ''}' != economicKind) continue;
      if (personId.isNotEmpty &&
          '${map['personId'] ?? row['person_id'] ?? ''}' != personId) {
        continue;
      }
      hits.add(id);
    }
    if (hits.length != 1) return null;
    return hits.single;
  }

  /// Opening accounting event that created this obligation row.
  String? obligationOpeningEventId(String obligationId) {
    final oid = obligationId.trim();
    if (oid.isEmpty) return null;
    final rows = _db.select(
      'SELECT event_id FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
      [oid],
    );
    if (rows.isEmpty) return null;
    final eventId = (rows.first['event_id'] as String?)?.trim() ?? '';
    return eventId.isEmpty ? null : eventId;
  }

  /// Obligation ids fulfilled (reduced) by a settlement posting event.
  Set<String> obligationIdsFulfilledBySettlementEvent(
    String settlementEventId,
  ) {
    final eid = settlementEventId.trim();
    if (eid.isEmpty) return const {};
    final rows = _db.select(
      '''SELECT obligation_id FROM zar_acct_obligation_fulfilments
         WHERE event_id = ?''',
      [eid],
    );
    return {
      for (final r in rows)
        if ('${r['obligation_id'] ?? ''}'.trim().isNotEmpty)
          '${r['obligation_id']}'.trim(),
    };
  }

  /// True when obligation is recognized AP/AR (not executory trade leg).
  bool obligationIsRecognizedMonetary(String obligationId) {
    final oid = obligationId.trim();
    if (oid.isEmpty) return false;
    final rows = _db.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
      [oid],
    );
    if (rows.isEmpty) return false;
    final map = Map<String, Object?>.from(
      jsonDecode(rows.first['payload_json'] as String) as Map,
    );
    final kind = '${map['economicKind'] ?? ''}';
    return kind == ZarObligationEconomicKind.recognizedPayable.name ||
        kind == ZarObligationEconomicKind.recognizedReceivable.name;
  }

  /// Reads durable obligation correlation keys for a local obligation id.
  ({String linkedTradeId, String assetIdentityKey, String direction})?
  obligationCorrelationKeys(String obligationId) {
    final oid = obligationId.trim();
    if (oid.isEmpty) return null;
    final rows = _db.select(
      '''SELECT payload_json FROM zar_acct_obligations
         WHERE obligation_id = ? LIMIT 1''',
      [oid],
    );
    if (rows.isEmpty) return null;
    final map = Map<String, Object?>.from(
      jsonDecode(rows.first['payload_json'] as String) as Map,
    );
    final linked =
        (map['linkedTradeId'] as String?)?.trim() ??
        (map['sourceDealId'] as String?)?.trim() ??
        '';
    final asset = (map['assetIdentity'] as String?)?.trim() ?? '';
    final direction = (map['direction'] as String?)?.trim() ?? '';
    if (linked.isEmpty || asset.isEmpty || direction.isEmpty) return null;
    return (
      linkedTradeId: linked,
      assetIdentityKey: asset,
      direction: direction,
    );
  }

  /// Finds the authoritative open obligation matching trade/asset/direction.
  ///
  /// When [excludeObligationId] is set (locally minted prior), that id is
  /// removed from candidates so a keep-merge after snapshot cannot make the
  /// match ambiguous with the superseded local row.
  String? findObligationIdByCorrelation({
    required String workspaceId,
    required String linkedTradeId,
    required String assetIdentityKey,
    required String direction,
    String? excludeObligationId,
    String? economicKind,
  }) {
    final rows = _db.select(
      '''SELECT obligation_id, payload_json, remaining_quantity, is_open,
                asset_identity_key, direction
         FROM zar_acct_obligations WHERE workspace_id = ?''',
      [workspaceId.trim()],
    );
    final wantTrade = linkedTradeId.trim();
    final wantAsset = assetIdentityKey.trim();
    final wantDir = direction.trim();
    final exclude = (excludeObligationId ?? '').trim();
    final openMatches = <String>[];
    final closedMatches = <String>[];
    for (final r in rows) {
      final rem = (r['remaining_quantity'] as String?) ?? '0';
      final remainingZero =
          ZarExactDecimal.parseSigned(rem).unscaled == BigInt.zero;
      final openRaw = r['is_open'];
      final isOpen =
          openRaw == 1 ||
          openRaw == true ||
          openRaw == '1' ||
          openRaw == 'true';
      final map = Map<String, Object?>.from(
        jsonDecode(r['payload_json'] as String) as Map,
      );
      final linked =
          (map['linkedTradeId'] as String?)?.trim() ??
          (map['sourceDealId'] as String?)?.trim() ??
          '';
      final asset =
          (map['assetIdentity'] as String?)?.trim() ??
          (map['assetIdentityKey'] as String?)?.trim() ??
          (r['asset_identity_key'] as String?)?.trim() ??
          '';
      final dir =
          (map['direction'] as String?)?.trim() ??
          (r['direction'] as String?)?.trim() ??
          '';
      final kind = '${map['economicKind'] ?? ''}'.trim();
      final wantKind = (economicKind ?? '').trim();
      if (wantKind.isNotEmpty && kind != wantKind) continue;
      if (linked == wantTrade && asset == wantAsset && dir == wantDir) {
        final oid = (r['obligation_id'] as String?)?.trim() ?? '';
        if (oid.isEmpty || oid == exclude) continue;
        if (!remainingZero && isOpen) {
          openMatches.add(oid);
        } else {
          closedMatches.add(oid);
        }
      }
    }
    // Prefer a unique open match. After pending local fulfilment, remaining
    // may already be zero while the reminted server id is still required.
    if (openMatches.length == 1) return openMatches.single;
    if (openMatches.isEmpty && closedMatches.length == 1) {
      return closedMatches.single;
    }
    return null;
  }

  /// True when durable effects exist for [eventId].
  ///
  /// Journals are the common case, but executory trades (e.g. tradeAgreement)
  /// post obligations only — no GL journal — and must still ack.
  bool hasPostedEffectsForEvent(String eventId) {
    final journals = _db.select(
      'SELECT 1 AS ok FROM zar_acct_journals WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    if (journals.isNotEmpty) return true;
    final obligations = _db.select(
      'SELECT 1 AS ok FROM zar_acct_obligations WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    if (obligations.isNotEmpty) return true;
    final movements = _db.select(
      'SELECT 1 AS ok FROM zar_acct_movements WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    if (movements.isNotEmpty) return true;
    final receipts = _db.select(
      'SELECT 1 AS ok FROM zar_acct_receipts WHERE event_id = ? LIMIT 1',
      [eventId],
    );
    return receipts.isNotEmpty;
  }

  String? eventIdForIdempotency(String workspaceId, String idempotencyKey) {
    final rows = _db.select(
      'SELECT event_id FROM zar_acct_events WHERE workspace_id = ? AND idempotency_key = ?',
      [workspaceId, idempotencyKey],
    );
    if (rows.isEmpty) return null;
    return rows.first['event_id'] as String?;
  }

  /// Merges authoritative server accounting into local SQLite.
  ///
  /// Server rows become `acknowledged`. Local-only events whose idempotency key
  /// is absent on the server (still pending / rejected / conflict) are kept so
  /// user operational context is not wiped.
  void applyServerAccountingSnapshot(
    Map<String, Object?> server, {
    required String workspaceId,
  }) {
    final serverWs = server['workspaceId'] as String?;
    if (serverWs == null || serverWs != workspaceId) {
      throw const FormatException('اسنپ‌شات حسابداری متعلق به این فضا نیست.');
    }
    if (server['complete'] == false || server['truncated'] == true) {
      throw const FormatException(
        'اسنپ‌شات حسابداری ناقص/truncated است؛ رد شد.',
      );
    }
    final serverEvents = (server['events'] as List?) ?? const [];
    final serverKeys = <String>{};
    for (final raw in serverEvents) {
      final row = Map<String, Object?>.from(raw as Map);
      final key = row['idempotencyKey'] as String?;
      if (key != null && key.isNotEmpty) serverKeys.add(key);
    }

    // Preserve local CoA / policy / period / industry when server omits them.
    final localAccounts = exportBackup(workspaceId);
    final localStocktakeKeep = [
      for (final row in listStocktakeObservations(workspaceId)) row,
    ];
    _assertStocktakeSnapshotPreservesAcknowledged(
      workspaceId: workspaceId,
      server: server,
      localRows: localStocktakeKeep,
    );
    final keep = _exportLocalEventsNotOnServer(workspaceId, serverKeys);
    final backup = _serverSnapshotToBackup(
      server,
      workspaceId: workspaceId,
      fallbackAccounts: localAccounts['accounts'] as Map<String, Object?>?,
      fallbackPolicies: localAccounts['policies'] as Map<String, Object?>?,
      fallbackPeriods: localAccounts['periods'] as Map<String, Object?>?,
      fallbackIndustry: localAccounts['industry'] as Map<String, Object?>?,
      fallbackAudits: localAccounts['audits'] as Map<String, Object?>?,
    );
    _validateBackupJournals(backup, workspaceId: workspaceId);
    _validateFxInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateFxCarryingAgainstGl(backup, workspaceId: workspaceId);
    _assertTx16SnapshotIntegrity(backup, workspaceId: workspaceId);
    _validateCoinInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateCoinCarryingAgainstGl(backup, workspaceId: workspaceId);
    _validateSilverInventoryAgainstCostLayers(backup, workspaceId: workspaceId);
    _validateSilverCarryingAgainstGl(backup, workspaceId: workspaceId);
    _validateJewelryInventoryAgainstCostLayers(
      backup,
      workspaceId: workspaceId,
    );
    _validateJewelryCarryingAgainstGl(backup, workspaceId: workspaceId);
    final keepWithNativeFulfilments =
        _rewriteKeepFulfilmentsOntoProvenSnapshotObligations(
          workspaceId: workspaceId,
          backup: backup,
          keep: keep,
        );
    final c3EventMap = _remapC3BindingsIntoSnapshotBackup(
      workspaceId: workspaceId,
      backup: backup,
      keep: keep,
    );
    _assertC3BindingsSurviveSnapshot(
      workspaceId: workspaceId,
      backup: backup,
      keep: keep,
    );
    final c4Keep = _exportLocalC4BlocksForSnapshot(workspaceId, keep);
    _assertC4EffectsSurviveSnapshot(
      workspaceId: workspaceId,
      keep: keep,
      c4Keep: c4Keep,
    );
    _assertC4SnapshotMergeSafe(
      workspaceId: workspaceId,
      serverBackup: backup,
      keep: keep,
      c4Keep: c4Keep,
    );
    _stripHeldEventsFromServerBackup(
      workspaceId: workspaceId,
      backup: backup,
      keep: keep,
    );
    _stripConflictingPendingJewelrySaleEffects(
      workspaceId: workspaceId,
      backup: backup,
      keep: keep,
    );
    final validationBackup = <String, Object?>{
      ...backup,
      'events': {
        'rows': [
          ...(((backup['events'] as Map?)?['rows'] as List?) ?? const []),
          ...(((keep['events'] as Map?)?['rows'] as List?) ?? const []),
        ],
      },
      'movements': {
        'rows': [
          ...(((backup['movements'] as Map?)?['rows'] as List?) ?? const []),
          ...(((keep['movements'] as Map?)?['rows'] as List?) ?? const []),
        ],
      },
      'journals': {
        'rows': [
          ...(((backup['journals'] as Map?)?['rows'] as List?) ?? const []),
          ...(((keep['journals'] as Map?)?['rows'] as List?) ?? const []),
        ],
      },
      'lines': {
        'rows': [
          ...(((backup['lines'] as Map?)?['rows'] as List?) ?? const []),
          ...(((keep['lines'] as Map?)?['rows'] as List?) ?? const []),
        ],
      },
      'meltedLotBindings': {
        'rows': [
          ...(((backup['meltedLotBindings'] as Map?)?['rows'] as List?) ??
              const []),
          ...(((keep['meltedLotBindings'] as Map?)?['rows'] as List?) ??
              const []),
        ],
      },
      'c4LabPermit': c4Keep['c4LabPermit'],
      'c4PolicyProvenance': c4Keep['c4PolicyProvenance'],
      'costBasis': {
        'rows': [
          ...(((backup['costBasis'] as Map?)?['rows'] as List?) ?? const []),
          ...(((c4Keep['costBasis'] as Map?)?['rows'] as List?) ?? const []),
        ],
      },
    };
    _stampMissingPostingSeqForValidation(validationBackup);
    _validateMeltedBackupBlocks(
      validationBackup,
      workspaceId: workspaceId,
      schemaVersion: backup['schemaVersion'] ?? schemaVersion,
    );
    _validateC4BackupBlocks(
      validationBackup,
      workspaceId: workspaceId,
      schemaVersion: backup['schemaVersion'] ?? schemaVersion,
      requireTrustedLabFixture: true,
      trustedLabFixture:
          (disposableC4LabFixture && hasC4LabFixtureSeal) ||
          !(((c4Keep['c4PolicyProvenance'] as Map?)?['rows'] as List?)
                  ?.isNotEmpty ??
              false),
    );
    _validateStocktakeBackupBlocks(
      validationBackup,
      workspaceId: workspaceId,
      schemaVersion: backup['schemaVersion'] ?? schemaVersion,
    );

    // Single transaction boundary: restore + merge keep, or full rollback.
    _db.execute('BEGIN IMMEDIATE');
    try {
      _restoreBackupInOpenTxn(
        backup,
        targetWorkspaceId: workspaceId,
        restoreC4LabPermitAuthority: false,
      );
      // Native fulfilments were reminted onto proven snapshot obligation ids
      // before restore. Remaining unmatched rejected/conflict rows may drop;
      // a missing native fulfilment is not replaced by a sibling AR/AP row.
      _mergeInsertBackupRows(
        _filterKeepFulfilmentsToExistingObligations(keepWithNativeFulfilments),
      );
      // Server remaining/closure is authoritative for acknowledged effects.
      // Apply only proven pending obligation deltas; never reconstruct every
      // obligation as opened minus fulfilments (that reopens cancellations).
      _applyPendingObligationEffects(
        workspaceId: workspaceId,
        keep: keepWithNativeFulfilments,
        serverKeys: serverKeys,
      );
      _mergeInsertBackupRows({
        'c4PolicyProvenance': c4Keep['c4PolicyProvenance'],
        'costBasis': {
          'rows': [
            ...(((c4Keep['costBasis'] as Map?)?['rows'] as List?) ?? const []),
          ],
        },
      });
      _reconcilePendingFxCostLayers(workspaceId: workspaceId, keep: keep);
      _validateDurableFxInventoryCostAndGl(workspaceId);
      _reconcilePendingCoinCostLayers(workspaceId: workspaceId, keep: keep);
      _validateDurableCoinInventoryCostAndGl(workspaceId);
      _reconcilePendingSilverCostLayers(workspaceId: workspaceId, keep: keep);
      _validateDurableSilverInventoryCostAndGl(workspaceId);
      _reconcilePendingJewelryCostLayers(workspaceId: workspaceId, keep: keep);
      _validateDurableJewelryInventoryCostAndGl(workspaceId);
      _validateDurableE2hInstruments(workspaceId);
      // Preserve independently established local permit only on a trusted
      // disposable fixture; never import authority from the server map.
      if (disposableC4LabFixture) {
        _mergeInsertBackupRows({'c4LabPermit': c4Keep['c4LabPermit']});
      }
      validateDurableMeltedBindings(workspaceId);
      _remapPendingOutboxOriginalEventIds(
        workspaceId: workspaceId,
        eventMap: c3EventMap,
      );
      _assertDurableTx14Lineage(workspaceId);
      _assertDurableTx16Lineage(workspaceId);
      final serverStocktakeByKey = <String, ZarStocktakeObservation>{};
      for (final raw
          in (server['stocktakeObservations'] as List?) ?? const []) {
        final observation = _stocktakeServerRowToObservation(
          Map<String, Object?>.from(raw as Map),
          workspaceId: workspaceId,
        );
        serverStocktakeByKey[observation.idempotencyKey] = observation;
      }
      for (final local in localStocktakeKeep) {
        final serverRow = serverStocktakeByKey[local.idempotencyKey];
        if (serverRow == null) {
          if (local.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
            throw const FormatException(
              'اسنپ‌شات مشاهده تأییدشده را حذف کرده است؛ رد شد.',
            );
          }
          persistStocktakeObservation(local);
          continue;
        }
        if (!_stocktakeSameSealedContent(local, serverRow) &&
            local.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
          throw const FormatException(
            'مشاهده تأییدشده با محتوای متفاوت جایگزین نمی‌شود.',
          );
        }
        if (!_stocktakeSameSealedContent(local, serverRow) &&
            local.syncStatus != ZarAccountingLedgerStore.syncAcknowledged) {
          throw const FormatException(
            'مشاهده در انتظار با محتوای متفاوت سرور جایگزین نمی‌شود.',
          );
        }
      }
      _db.execute('COMMIT');
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore
      }
      rethrow;
    }
  }

  Map<String, Object?> _exportLocalC4BlocksForSnapshot(
    String workspaceId,
    Map<String, Object?> keep,
  ) {
    final keepEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['event_id'] is String) raw['event_id'] as String,
    };
    final provRows = [
      for (final r in _db.select(
        'SELECT * FROM zar_acct_c4_policy_provenance WHERE workspace_id = ?',
        [workspaceId],
      ))
        {for (final k in r.keys) k: r[k]},
    ];
    for (final row in provRows) {
      final eid = (row['event_id'] as String?) ?? '';
      if (!keepEventIds.contains(eid)) {
        throw const FormatException(
          'اسنپ‌شات سرور نمی‌تواند سابقه C4 محلی را بدون keep حذف کند.',
        );
      }
    }
    final affectedKeys = <String>{
      for (final row in provRows) '${row['source_asset_key'] ?? ''}',
      for (final row in provRows) '${row['dest_asset_key'] ?? ''}',
    }..removeWhere((k) => k.isEmpty);
    final costRows = <Map<String, Object?>>[];
    if (affectedKeys.isNotEmpty) {
      final placeholders = List.filled(affectedKeys.length, '?').join(',');
      for (final r in _db.select(
        '''SELECT * FROM zar_acct_cost_basis
           WHERE workspace_id = ?
             AND asset_identity_key IN ($placeholders)''',
        [workspaceId, ...affectedKeys],
      )) {
        costRows.add({for (final k in r.keys) k: r[k]});
      }
    }
    final permitRows = [
      for (final r in _db.select(
        'SELECT * FROM zar_acct_c4_lab_authorization WHERE workspace_id = ?',
        [workspaceId],
      ))
        {for (final k in r.keys) k: r[k]},
    ];
    return {
      'c4LabPermit': {'rows': permitRows},
      'c4PolicyProvenance': {'rows': provRows},
      'costBasis': {'rows': costRows},
    };
  }

  void _assertC4SnapshotMergeSafe({
    required String workspaceId,
    required Map<String, Object?> serverBackup,
    required Map<String, Object?> keep,
    required Map<String, Object?> c4Keep,
  }) {
    final provRows =
        ((c4Keep['c4PolicyProvenance'] as Map?)?['rows'] as List?) ?? const [];
    if (provRows.isEmpty) return;
    final affected = <String>{};
    for (final raw in provRows) {
      if (raw is! Map) continue;
      affected.add('${raw['source_asset_key'] ?? ''}');
      affected.add('${raw['dest_asset_key'] ?? ''}');
    }
    affected.removeWhere((k) => k.isEmpty);

    Set<String> ids(Map<String, Object?> block, String key, String field) => {
      for (final raw in ((block[key] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw[field] is String) raw[field] as String,
    };
    final keepEventIds = ids(keep, 'events', 'event_id');
    final keepMovementIds = ids(keep, 'movements', 'movement_id');
    final keepCostIds = ids(c4Keep, 'costBasis', 'basis_id');

    final serverEvents =
        ((serverBackup['events'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in serverEvents) {
      if (raw is! Map) continue;
      final eid = '${raw['event_id'] ?? ''}';
      if (keepEventIds.contains(eid)) {
        throw const FormatException(
          'برخورد هویت رویداد سرور با اثر محلی C4 رد شد.',
        );
      }
    }
    final serverMoves =
        ((serverBackup['movements'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in serverMoves) {
      if (raw is! Map) continue;
      final mid = '${raw['movement_id'] ?? ''}';
      if (keepMovementIds.contains(mid)) {
        throw const FormatException(
          'برخورد هویت گردش سرور با اثر محلی C4 رد شد.',
        );
      }
      if (affected.contains('${raw['asset_identity_key'] ?? ''}')) {
        throw const FormatException(
          'اسنپ‌شات سرور اثر استخر متأثر C4 را بدون تطبیق رد کرد.',
        );
      }
    }
    final serverCost =
        ((serverBackup['costBasis'] as Map?)?['rows'] as List?) ?? const [];
    for (final raw in serverCost) {
      if (raw is! Map) continue;
      if (!affected.contains('${raw['asset_identity_key'] ?? ''}')) continue;
      final basisId = '${raw['basis_id'] ?? ''}';
      if (keepCostIds.contains(basisId) ||
          affected.contains('${raw['asset_identity_key'] ?? ''}')) {
        throw const FormatException(
          'اسنپ‌شات سرور بهای استخر متأثر C4 را با وضعیت محلی ناسازگار یافت.',
        );
      }
    }
  }

  void _assertC4EffectsSurviveSnapshot({
    required String workspaceId,
    required Map<String, Object?> keep,
    required Map<String, Object?> c4Keep,
  }) {
    final localProv = loadC4PolicyProvenance(workspaceId);
    if (localProv.isEmpty) return;
    final keepEventIds = <String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['event_id'] is String) raw['event_id'] as String,
    };
    for (final p in localProv) {
      if (!keepEventIds.contains(p.eventId)) {
        throw const FormatException(
          'اسنپ‌شات سرور اثر C4 محلی را بدون حفظ رویداد رد کرد.',
        );
      }
    }
    final keptProv =
        (((c4Keep['c4PolicyProvenance'] as Map?)?['rows'] as List?) ?? const [])
            .length;
    if (keptProv != localProv.length) {
      throw const FormatException(
        'اسنپ‌شات سرور سابقه سیاست C4 محلی را ناقص حفظ کرد.',
      );
    }
  }

  /// Keep-local rejected/pending fulfilments must not FK-break restore when
  /// their opening obligation id was superseded by the server mint.
  Map<String, Object?> _filterKeepFulfilmentsToExistingObligations(
    Map<String, Object?> keep,
  ) {
    final keepOblIds = <String>{
      for (final raw
          in ((keep['obligations'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['obligation_id'] is String)
          raw['obligation_id'] as String,
    };
    final dbOblIds = <String>{
      for (final r in _db.select(
        'SELECT obligation_id FROM zar_acct_obligations',
      ))
        r['obligation_id'] as String,
    };
    final allowed = keepOblIds.union(dbOblIds);
    final fulBlock = keep['fulfilments'] as Map?;
    final fulRows = (fulBlock?['rows'] as List?) ?? const [];
    final filtered = <Map<String, Object?>>[
      for (final raw in fulRows)
        if (raw is Map && allowed.contains(raw['obligation_id'] as String?))
          Map<String, Object?>.from(raw),
    ];
    return {
      ...keep,
      'fulfilments': {'rows': filtered},
    };
  }

  /// Rewrite keep fulfilments whose native obligation was reminted on the
  /// server. Sibling recognized AR/AP rows stay on their own ids. Unproven
  /// remints fail closed unless the keep event is already rejected/conflict.
  Map<String, Object?> _rewriteKeepFulfilmentsOntoProvenSnapshotObligations({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
  }) {
    final snapshotOblIds = <String>{
      for (final raw
          in ((backup['obligations'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['obligation_id'] ?? ''}'.trim().isNotEmpty)
          '${raw['obligation_id']}'.trim(),
    };
    final keepOblIds = <String>{
      for (final raw
          in ((keep['obligations'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['obligation_id'] ?? ''}'.trim().isNotEmpty)
          '${raw['obligation_id']}'.trim(),
    };
    final keepEventStatus = <String, String>{
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && '${raw['event_id'] ?? ''}'.trim().isNotEmpty)
          '${raw['event_id']}'.trim(): '${raw['sync_status'] ?? ''}',
    };
    final rewritten = <Map<String, Object?>>[];
    for (final raw
        in ((keep['fulfilments'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final oid = '${row['obligation_id'] ?? ''}'.trim();
      final eventId = '${row['event_id'] ?? ''}'.trim();
      if (oid.isEmpty) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ تبار ایفای تعهد حفظ نشد.',
        );
      }
      if (snapshotOblIds.contains(oid) || keepOblIds.contains(oid)) {
        rewritten.add(row);
        continue;
      }
      final reminted = _provenSnapshotRemintOfLocalObligation(
        workspaceId: workspaceId,
        backup: backup,
        localObligationId: oid,
      );
      if (reminted != null && reminted.isNotEmpty) {
        row['obligation_id'] = reminted;
        try {
          final payload = Map<String, Object?>.from(
            jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
          );
          payload['obligationId'] = reminted;
          row['payload_json'] = jsonEncode(payload);
        } on Object {
          // Row identity is authoritative; unreadable payload stays as-is.
        }
        final keepEvents =
            ((keep['events'] as Map?)?['rows'] as List?) ?? const [];
        for (var i = 0; i < keepEvents.length; i++) {
          final eventRaw = keepEvents[i];
          if (eventRaw is! Map) continue;
          final eventRow = Map<String, Object?>.from(eventRaw);
          if ('${eventRow['event_id'] ?? ''}'.trim() != eventId) continue;
          try {
            final eventPayload = Map<String, Object?>.from(
              jsonDecode('${eventRow['payload_json'] ?? '{}'}') as Map,
            );
            final prior = '${eventPayload['obligationId'] ?? ''}'.trim();
            final eventType = '${eventRow['economic_type'] ?? ''}'.trim();
            // Implicit ordinary collection keeps omitted obligationId.
            // Fulfilment FK remint remains the allocation authority.
            final implicitCollection =
                eventType == 'collection' && prior.isEmpty;
            // Native delivery obligation only. Sibling recognized AR/AP
            // fulfilments on the same event must not rewrite TX-14 booking.
            final nativeDelivery =
                !implicitCollection && (prior == oid || prior.isEmpty);
            if (nativeDelivery) {
              eventPayload['obligationId'] = reminted;
            }
            final booking = eventPayload['tx14Booking'];
            if (booking is Map && nativeDelivery) {
              final rewritten = _rewriteTx14BookingIfProvenRemap(
                booking: booking,
                eventId: eventId,
                provenPriorObligationId: oid.isNotEmpty ? oid : prior,
                nextObligationId: reminted,
              );
              if (rewritten != null) {
                eventPayload['tx14Booking'] = rewritten;
              }
            }
            eventRow['payload_json'] = jsonEncode(eventPayload);
            keepEvents[i] = eventRow;
          } on Object {
            // Keep the original event payload if it cannot be rewritten.
          }
        }
        rewritten.add(row);
        continue;
      }
      final status = keepEventStatus[eventId] ?? '';
      if (status == ZarAccountingLedgerStore.syncRejected ||
          status == ZarAccountingLedgerStore.syncConflict ||
          status == 'rejected' ||
          status == 'conflict') {
        continue;
      }
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تبار ایفای تعهد حفظ نشد.',
      );
    }
    return {
      ...keep,
      'fulfilments': {'rows': rewritten},
    };
  }

  /// Rewrite TX-14 booking IDs only when the previous booking ID matches the
  /// proven prior event/obligation ID. Contradictory canonical IDs stay intact
  /// so reconstruct can freeze instead of silently healing lineage.
  Map<String, Object?>? _rewriteTx14BookingIfProvenRemap({
    required Object? booking,
    required String eventId,
    required String provenPriorObligationId,
    required String nextObligationId,
  }) {
    if (booking is! Map) return null;
    final next = Map<String, Object?>.from(booking);
    final booked = '${next['obligationId'] ?? ''}'.trim();
    final bookedEvent = '${next['eventId'] ?? ''}'.trim();
    final prior = provenPriorObligationId.trim();
    final nextId = nextObligationId.trim();
    final eid = eventId.trim();
    if (booked.isNotEmpty && booked == prior && nextId.isNotEmpty) {
      next['obligationId'] = nextId;
    }
    if (bookedEvent.isNotEmpty && bookedEvent == eid) {
      next['eventId'] = eid;
    }
    return next;
  }

  /// Unique snapshot remint of a still-present local obligation. Fulfilment
  /// rows on the server are not required: the pending delivery may not have
  /// posted yet. Economic facts alone are not identity.
  String? _provenSnapshotRemintOfLocalObligation({
    required String workspaceId,
    required Map<String, Object?> backup,
    required String localObligationId,
  }) {
    final localKeys =
        _localObligationCorrelationMap(localObligationId) ??
        _localObligationCorrelationMap(
          localObligationId,
          allowOpeningWithoutTrade: true,
        );
    if (localKeys == null) return null;
    final localOpening = obligationOpeningEventId(localObligationId);
    if (localOpening == null || localOpening.isEmpty) return null;
    final localOpeningIdem = _localEventIdempotency(
      workspaceId: workspaceId,
      eventId: localOpening,
    );
    if (localOpeningIdem == null) return null;
    final serverOpeningIds = <String>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['idempotency_key'] ?? ''}'.trim() != localOpeningIdem) {
        continue;
      }
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      if (eventId.isNotEmpty) serverOpeningIds.add(eventId);
    }
    if (serverOpeningIds.length != 1) return null;
    final serverOpening = serverOpeningIds.single;
    final opened = <String>[];
    for (final raw
        in ((backup['obligations'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final rowId = '${raw['obligation_id'] ?? ''}'.trim();
      if (rowId.isEmpty) continue;
      if ('${raw['event_id'] ?? ''}'.trim() != serverOpening) continue;
      if (!_snapshotObligationMatchesLocalKeys(
        row: Map<String, Object?>.from(raw),
        localKeys: localKeys,
      )) {
        continue;
      }
      opened.add(rowId);
    }
    if (opened.length != 1) return null;
    return opened.single;
  }

  /// Move only the native executory fulfilment onto the server obligation.
  /// Recognized AR/AP sibling fulfilments are never retargeted.
  void _retargetNativeDeliveryFulfilment({
    required String eventId,
    required String serverObligationId,
    required String localObligationId,
  }) {
    final eid = eventId.trim();
    final sid = serverObligationId.trim();
    final local = localObligationId.trim();
    if (eid.isEmpty || sid.isEmpty) return;
    if (local.isNotEmpty) {
      _db.execute(
        '''UPDATE zar_acct_obligation_fulfilments
           SET obligation_id = ?
           WHERE event_id = ? AND obligation_id = ?''',
        [sid, eid, local],
      );
    }
    final targetKeys = obligationCorrelationKeys(sid);
    if (targetKeys == null) return;
    final rows = _db.select(
      '''SELECT f.fulfilment_id, f.obligation_id, f.payload_json, o.payload_json AS obl_payload
         FROM zar_acct_obligation_fulfilments f
         JOIN zar_acct_obligations o ON o.obligation_id = f.obligation_id
         WHERE f.event_id = ? AND f.obligation_id != ?''',
      [eid, sid],
    );
    for (final row in rows) {
      Map<String, Object?> oblPayload;
      try {
        oblPayload = Map<String, Object?>.from(
          jsonDecode('${row['obl_payload'] ?? '{}'}') as Map,
        );
      } on Object {
        continue;
      }
      final kind = '${oblPayload['economicKind'] ?? ''}'.trim();
      if (kind == ZarObligationEconomicKind.recognizedPayable.name ||
          kind == ZarObligationEconomicKind.recognizedReceivable.name) {
        continue;
      }
      final linked =
          '${oblPayload['linkedTradeId'] ?? oblPayload['sourceDealId'] ?? ''}'
              .trim();
      final asset = '${oblPayload['assetIdentity'] ?? ''}'.trim();
      final direction = '${oblPayload['direction'] ?? ''}'.trim();
      if (linked != targetKeys.linkedTradeId ||
          asset != targetKeys.assetIdentityKey ||
          direction != targetKeys.direction) {
        continue;
      }
      final fulfilmentId = '${row['fulfilment_id'] ?? ''}'.trim();
      if (fulfilmentId.isEmpty) continue;
      var payloadJson = '${row['payload_json'] ?? '{}'}';
      try {
        final payload = Map<String, Object?>.from(
          jsonDecode(payloadJson) as Map,
        );
        payload['obligationId'] = sid;
        payloadJson = jsonEncode(payload);
      } on Object {
        // Keep original payload if it cannot be rewritten.
      }
      _db.execute(
        '''UPDATE zar_acct_obligation_fulfilments
           SET obligation_id = ?, payload_json = ?
           WHERE fulfilment_id = ?''',
        [sid, payloadJson, fulfilmentId],
      );
    }
  }

  bool _syncStatusUnusable(String status) =>
      status == ZarAccountingLedgerStore.syncRejected ||
      status == ZarAccountingLedgerStore.syncConflict ||
      status == 'rejected' ||
      status == 'conflict';

  /// Keep authoritative remaining/closure after snapshot restore.
  /// Apply only pending fulfilments and pending cancellations from [keep].
  void _applyPendingObligationEffects({
    required String workspaceId,
    required Map<String, Object?> keep,
    required Set<String> serverKeys,
  }) {
    final pendingEventIds = <String>{};
    final pendingEventKeys = <String, String>{};
    for (final raw
        in ((keep['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if (_syncStatusUnusable('${raw['sync_status'] ?? ''}')) continue;
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      if (eventId.isEmpty) continue;
      pendingEventIds.add(eventId);
      pendingEventKeys[eventId] = '${raw['idempotency_key'] ?? ''}'.trim();
    }
    bool alreadyOnServer(String eventId) {
      final key = pendingEventKeys[eventId] ?? '';
      return key.isNotEmpty && serverKeys.contains(key);
    }

    final pendingCancels = <String, Map<String, Object?>>{};
    for (final raw
        in ((keep['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['economic_type'] ?? ''}' != 'agreementCancellation') continue;
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      if (!pendingEventIds.contains(eventId)) continue;
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'رویداد ابطال معلق خراب است؛ ادغام اسنپ‌شات متوقف شد.',
        );
      }
      final tradeId = '${payload['tradeId'] ?? ''}'.trim();
      if (tradeId.isEmpty) {
        throw const FormatException('ابطال معلق بدون شناسه معامله رد شد.');
      }
      if (pendingCancels.containsKey(tradeId)) {
        throw const FormatException('ابطال معلق برای یک معامله مبهم است.');
      }
      pendingCancels[tradeId] = {
        'eventId': eventId,
        'effectiveAt': '${raw['effective_at'] ?? ''}'.trim(),
        'payload': payload,
      };
    }

    final pendingFulfilments = <String, List<Map<String, Object?>>>{};
    for (final raw
        in ((keep['fulfilments'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      if (!pendingEventIds.contains(eventId)) continue;
      final oid = '${raw['obligation_id'] ?? ''}'.trim();
      if (oid.isEmpty) continue;
      if (alreadyOnServer(eventId)) continue;
      pendingFulfilments
          .putIfAbsent(oid, () => <Map<String, Object?>>[])
          .add(Map<String, Object?>.from(raw));
    }
    final obligations = _db.select(
      '''SELECT obligation_id, opened_quantity, remaining_quantity, is_open,
                payload_json
         FROM zar_acct_obligations WHERE workspace_id = ?''',
      [workspaceId],
    );
    for (final obl in obligations) {
      final oid = '${obl['obligation_id'] ?? ''}'.trim();
      if (oid.isEmpty) continue;
      final original = ZarExactDecimal.parse(
        '${obl['opened_quantity'] ?? '0'}',
      );
      var remaining = ZarExactDecimal.parse(
        '${obl['remaining_quantity'] ?? '0'}',
      );
      if (remaining.unscaled < BigInt.zero ||
          original
                  .add(ZarExactDecimal.parseSigned('-${remaining.toString()}'))
                  .unscaled <
              BigInt.zero) {
        throw const FormatException(
          'مانده معتبر سرور برای تعهد خارج از بازه است.',
        );
      }
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${obl['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'تعهد محلی خراب است؛ اعمال اثر معلق ممکن نیست.',
        );
      }
      final linkedTrade =
          '${payload['linkedTradeId'] ?? payload['sourceDealId'] ?? ''}'.trim();
      final economicKind = '${payload['economicKind'] ?? ''}'.trim();
      final restoredClosedAt = payload['closedAt'];
      final restoredOpen =
          obl['is_open'] == 1 ||
          obl['is_open'] == true ||
          obl['is_open'] == '1';

      final ackTypes = <String>{};
      var hasAnyFulfilment = false;
      var ackFulfilled = ZarExactDecimal.parse('0');
      for (final ful in _db.select(
        '''SELECT f.quantity, e.sync_status, e.economic_type, e.event_id
           FROM zar_acct_obligation_fulfilments f
           JOIN zar_acct_events e ON e.event_id = f.event_id
           WHERE f.workspace_id = ? AND f.obligation_id = ?''',
        [workspaceId, oid],
      )) {
        if (_syncStatusUnusable('${ful['sync_status'] ?? ''}')) continue;
        hasAnyFulfilment = true;
        final eventId = '${ful['event_id'] ?? ''}'.trim();
        if (pendingEventIds.contains(eventId) && !alreadyOnServer(eventId)) {
          continue;
        }
        final economicType = '${ful['economic_type'] ?? ''}'.trim();
        final qty = ZarExactDecimal.parse('${ful['quantity'] ?? '0'}');
        if (economicType == 'fxArConversionReceiptReversal') {
          ackFulfilled = ackFulfilled.add(
            ZarExactDecimal.parseSigned('-${qty.toString()}'),
          );
        } else {
          ackFulfilled = ackFulfilled.add(qty);
        }
        if (economicType.isNotEmpty) ackTypes.add(economicType);
      }

      String? lastPendingFulfilmentAt;
      var pendingQty = ZarExactDecimal.parse('0');
      var pendingRestore = ZarExactDecimal.parse('0');
      final pendingTypes = <String>{};
      for (final ful in pendingFulfilments[oid] ?? const []) {
        final at = '${ful['at'] ?? ''}'.trim();
        if (at.isNotEmpty) lastPendingFulfilmentAt = at;
        final eventId = '${ful['event_id'] ?? ''}'.trim();
        final ev = _db.select(
          'SELECT economic_type FROM zar_acct_events WHERE event_id = ?',
          [eventId],
        );
        final t = ev.isEmpty
            ? ''
            : '${ev.first['economic_type'] ?? ''}'.trim();
        if (t.isNotEmpty) pendingTypes.add(t);
        final qty = ZarExactDecimal.parse('${ful['quantity'] ?? '0'}');
        if (t == 'fxArConversionReceiptReversal') {
          pendingRestore = pendingRestore.add(qty);
        } else {
          pendingQty = pendingQty.add(qty);
        }
      }

      if (pendingQty.unscaled > BigInt.zero ||
          pendingRestore.unscaled > BigInt.zero) {
        bool qtyEq(ZarExactDecimal left, ZarExactDecimal right) =>
            left
                .add(ZarExactDecimal.parseSigned('-${right.toString()}'))
                .unscaled ==
            BigInt.zero;
        bool qtyLte(ZarExactDecimal left, ZarExactDecimal right) =>
            right
                .add(ZarExactDecimal.parseSigned('-${left.toString()}'))
                .unscaled >=
            BigInt.zero;
        final afterAck = original.add(
          ZarExactDecimal.parseSigned('-${ackFulfilled.toString()}'),
        );
        final afterPending = afterAck
            .add(ZarExactDecimal.parseSigned('-${pendingQty.toString()}'))
            .add(pendingRestore);
        final mixedReturnAndSettlement =
            (ackTypes.contains('saleReturn') ||
                ackTypes.contains('purchaseReturn')) &&
            (pendingTypes.contains('collection') ||
                pendingTypes.contains('payablePayment'));
        final remainingClosed =
            remaining.unscaled == BigInt.zero && !restoredOpen;
        final currentValid =
            remaining.unscaled >= BigInt.zero &&
            original
                    .add(
                      ZarExactDecimal.parseSigned('-${remaining.toString()}'),
                    )
                    .unscaled >=
                BigInt.zero;
        final cancelledWithoutFulfilment =
            remainingClosed &&
            !hasAnyFulfilment &&
            original.unscaled > BigInt.zero;
        if (cancelledWithoutFulfilment) {
          throw const FormatException(
            'اثر معلق ایفا با مانده معتبر تعهد سازگار نیست؛ ادغام رد شد.',
          );
        }
        final alreadyApplied =
            afterPending.unscaled >= BigInt.zero &&
            qtyEq(remaining, afterPending);
        final pendingNotYetApplied = qtyEq(remaining, afterAck);
        if (alreadyApplied) {
          // Snapshot/keep already carries remaining after these pending rows.
        } else if (pendingNotYetApplied) {
          final next = remaining
              .add(ZarExactDecimal.parseSigned('-${pendingQty.toString()}'))
              .add(pendingRestore);
          if (next.unscaled < BigInt.zero ||
              original
                      .add(ZarExactDecimal.parseSigned('-${next.toString()}'))
                      .unscaled <
                  BigInt.zero) {
            if (!mixedReturnAndSettlement ||
                !remainingClosed ||
                !currentValid) {
              throw const FormatException(
                'اثر معلق ایفا با مانده معتبر تعهد سازگار نیست؛ ادغام رد شد.',
              );
            }
          } else {
            remaining = next;
          }
        } else if (mixedReturnAndSettlement &&
            remainingClosed &&
            currentValid) {
          // Accepted C5: return can close remaining before pending collection.
        } else if (currentValid &&
            afterPending.unscaled >= BigInt.zero &&
            qtyLte(remaining, afterPending) &&
            pendingRestore.unscaled == BigInt.zero) {
          // Snapshot remaining already reflects pending effects even when
          // acknowledged fulfilment rows are absent from the snapshot.
        } else if (currentValid &&
            pendingRestore.unscaled == BigInt.zero &&
            qtyLte(pendingQty, remaining)) {
          remaining = remaining.add(
            ZarExactDecimal.parseSigned('-${pendingQty.toString()}'),
          );
        } else if (currentValid &&
            pendingQty.unscaled == BigInt.zero &&
            pendingRestore.unscaled > BigInt.zero) {
          final next = remaining.add(pendingRestore);
          if (original
                  .add(ZarExactDecimal.parseSigned('-${next.toString()}'))
                  .unscaled <
              BigInt.zero) {
            throw const FormatException(
              'اثر معلق ایفا با مانده معتبر تعهد سازگار نیست؛ ادغام رد شد.',
            );
          }
          remaining = next;
        } else {
          throw const FormatException(
            'اثر معلق ایفا با مانده معتبر تعهد سازگار نیست؛ ادغام رد شد.',
          );
        }
      }

      final pendingCancel = pendingCancels[linkedTrade];
      if (pendingCancel != null &&
          alreadyOnServer('${pendingCancel['eventId']}')) {
        pendingCancels.remove(linkedTrade);
      }
      final livePendingCancel = pendingCancels[linkedTrade];
      if (livePendingCancel != null) {
        final cancelEventId = '${livePendingCancel['eventId'] ?? ''}'.trim();
        var foreignFulfilment = false;
        for (final ful in _db.select(
          '''SELECT f.event_id, e.sync_status, e.economic_type
             FROM zar_acct_obligation_fulfilments f
             JOIN zar_acct_events e ON e.event_id = f.event_id
             WHERE f.workspace_id = ? AND f.obligation_id = ?''',
          [workspaceId, oid],
        )) {
          if (_syncStatusUnusable('${ful['sync_status'] ?? ''}')) continue;
          final eventId = '${ful['event_id'] ?? ''}'.trim();
          if (eventId == cancelEventId) continue;
          if ('${ful['economic_type'] ?? ''}' == 'agreementCancellation') {
            continue;
          }
          foreignFulfilment = true;
        }
        if (foreignFulfilment) {
          throw const FormatException(
            'ابطال معلق با تاریخچه ایفای تعهد سازگار نیست.',
          );
        }
        if (economicKind.isNotEmpty && economicKind != 'executoryTrade') {
          throw const FormatException(
            'ابطال معلق فقط تعهد اجرایی توافق را می‌بندد.',
          );
        }
        remaining = ZarExactDecimal.parse('0');
        final cancelAt = '${livePendingCancel['effectiveAt'] ?? ''}'.trim();
        if (cancelAt.isEmpty) {
          throw const FormatException('ابطال معلق بدون زمان مؤثر رد شد.');
        }
        payload['closedAt'] = cancelAt;
        payload['cancelledByEventId'] = livePendingCancel['eventId'];
      } else if (remaining.unscaled == BigInt.zero) {
        payload['closedAt'] ??=
            lastPendingFulfilmentAt ?? restoredClosedAt ?? payload['openedAt'];
      } else {
        final pendingReverseReopen =
            pendingRestore.unscaled > BigInt.zero &&
            remaining.unscaled > BigInt.zero;
        if (!pendingReverseReopen &&
            !restoredOpen &&
            remaining.unscaled > BigInt.zero) {
          throw const FormatException(
            'تعهد بسته‌شده سرور با مانده باز محلی ناسازگار است.',
          );
        }
        payload['closedAt'] = pendingReverseReopen ? null : restoredClosedAt;
      }

      payload['remainingQuantity'] = remaining.toString();
      final closed = remaining.unscaled == BigInt.zero;
      _db.execute(
        '''UPDATE zar_acct_obligations
           SET remaining_quantity = ?, is_open = ?, payload_json = ?
           WHERE obligation_id = ? AND workspace_id = ?''',
        [
          remaining.toString(),
          closed ? 0 : 1,
          jsonEncode(payload),
          oid,
          workspaceId,
        ],
      );
    }
  }

  void _stripHeldEventsFromServerBackup({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
  }) {
    final heldKeys = <String>{};
    final heldIds = <String>{};
    for (final raw
        in ((keep['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      final key = '${raw['idempotency_key'] ?? ''}'.trim();
      if (eventId.isEmpty) continue;
      if (!_sqliteEventIsC4Held(workspaceId: workspaceId, eventId: eventId)) {
        continue;
      }
      heldIds.add(eventId);
      if (key.isNotEmpty) heldKeys.add(key);
    }
    if (heldIds.isEmpty && heldKeys.isEmpty) return;

    void stripBlock(String block, String idField, String eventField) {
      final container = backup[block];
      if (container is! Map) return;
      final rows = container['rows'];
      if (rows is! List) return;
      container['rows'] = [
        for (final raw in rows)
          if (raw is Map &&
              !heldIds.contains('${raw[eventField] ?? ''}'.trim()) &&
              !heldIds.contains('${raw[idField] ?? ''}'.trim()))
            Map<String, Object?>.from(raw),
      ];
    }

    final eventsBlock = backup['events'];
    if (eventsBlock is Map) {
      final rows = eventsBlock['rows'];
      if (rows is List) {
        final kept = <Object?>[];
        for (final raw in rows) {
          if (raw is! Map) continue;
          final eventId = '${raw['event_id'] ?? ''}'.trim();
          final key = '${raw['idempotency_key'] ?? ''}'.trim();
          if (heldIds.contains(eventId) || heldKeys.contains(key)) {
            if (eventId.isNotEmpty) heldIds.add(eventId);
            continue;
          }
          kept.add(raw);
        }
        eventsBlock['rows'] = [
          for (final raw in kept)
            if (raw is Map) Map<String, Object?>.from(raw),
        ];
      }
    }
    stripBlock('journals', 'journal_id', 'event_id');
    stripBlock('movements', 'movement_id', 'event_id');
    stripBlock('obligations', 'obligation_id', 'event_id');
    stripBlock('fulfilments', 'fulfilment_id', 'event_id');
    stripBlock('receipts', 'receipt_id', 'event_id');
    final journals =
        ((backup['journals'] as Map?)?['rows'] as List?) ?? const [];
    final journalIds = <String>{
      for (final raw in journals)
        if (raw is Map) '${raw['journal_id'] ?? ''}'.trim(),
    }..removeWhere((id) => id.isEmpty);
    final linesBlock = backup['lines'];
    if (linesBlock is Map) {
      final rows = linesBlock['rows'];
      if (rows is List) {
        linesBlock['rows'] = [
          for (final raw in rows)
            if (raw is Map &&
                journalIds.contains('${raw['journal_id'] ?? ''}'.trim()))
              Map<String, Object?>.from(raw),
        ];
      }
    }
    final bindingsBlock = backup['meltedLotBindings'];
    if (bindingsBlock is Map) {
      final rows = bindingsBlock['rows'];
      if (rows is List) {
        bindingsBlock['rows'] = [
          for (final raw in rows)
            if (raw is Map &&
                !heldIds.contains('${raw['event_id'] ?? ''}'.trim()))
              Map<String, Object?>.from(raw),
        ];
      }
    }
  }

  Map<String, Object?> _exportLocalEventsNotOnServer(
    String workspaceId,
    Set<String> serverKeys,
  ) {
    final eventRows = _db.select(
      'SELECT * FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    final keepEventIds = <String>{};
    final events = <Map<String, Object?>>[];
    for (final r in eventRows) {
      final key = r['idempotency_key'] as String;
      final status = (r['sync_status'] as String?) ?? 'acknowledged';
      final eventId = r['event_id'] as String;
      final held = _sqliteEventIsC4Held(
        workspaceId: workspaceId,
        eventId: eventId,
      );
      // Conservative no-rewrite: C4 events and held descendants stay local
      // even when the snapshot echoes the same idempotency key.
      if (!held && serverKeys.contains(key) && status == 'acknowledged') {
        continue;
      }
      if (!held && serverKeys.contains(key) && status == 'provisional') {
        continue;
      }
      keepEventIds.add(eventId);
      events.add({for (final k in r.keys) k: r[k]});
    }
    if (keepEventIds.isEmpty) {
      return {
        'schemaVersion': schemaVersion,
        'workspaceId': workspaceId,
        'events': {'rows': <Map<String, Object?>>[]},
        'journals': {'rows': <Map<String, Object?>>[]},
        'lines': {'rows': <Map<String, Object?>>[]},
        'movements': {'rows': <Map<String, Object?>>[]},
        'obligations': {'rows': <Map<String, Object?>>[]},
        'fulfilments': {'rows': <Map<String, Object?>>[]},
        'receipts': {'rows': <Map<String, Object?>>[]},
        'audits': {'rows': <Map<String, Object?>>[]},
        'costBasis': {'rows': <Map<String, Object?>>[]},
        'accounts': {'rows': <Map<String, Object?>>[]},
        'periods': {'rows': <Map<String, Object?>>[]},
        'policies': {'rows': <Map<String, Object?>>[]},
        'meltedLotBindings': {'rows': <Map<String, Object?>>[]},
      };
    }
    final idList = keepEventIds.toList();
    final placeholders = List.filled(idList.length, '?').join(',');
    List<Map<String, Object?>> dump(String sql, List<Object?> args) => [
      for (final r in _db.select(sql, args)) {for (final k in r.keys) k: r[k]},
    ];
    return {
      'schemaVersion': schemaVersion,
      'workspaceId': workspaceId,
      'events': {'rows': events},
      'journals': {
        'rows': dump(
          'SELECT * FROM zar_acct_journals WHERE workspace_id = ? AND event_id IN ($placeholders)',
          [workspaceId, ...idList],
        ),
      },
      'lines': {
        'rows': dump(
          '''SELECT l.* FROM zar_acct_journal_lines l
             INNER JOIN zar_acct_journals j ON j.journal_id = l.journal_id
             WHERE l.workspace_id = ? AND j.event_id IN ($placeholders)''',
          [workspaceId, ...idList],
        ),
      },
      'movements': {
        'rows': dump(
          'SELECT * FROM zar_acct_movements WHERE workspace_id = ? AND event_id IN ($placeholders)',
          [workspaceId, ...idList],
        ),
      },
      'obligations': {
        'rows': dump(
          'SELECT * FROM zar_acct_obligations WHERE workspace_id = ? AND event_id IN ($placeholders)',
          [workspaceId, ...idList],
        ),
      },
      'fulfilments': {
        'rows': dump(
          'SELECT * FROM zar_acct_obligation_fulfilments WHERE workspace_id = ? AND event_id IN ($placeholders)',
          [workspaceId, ...idList],
        ),
      },
      'receipts': {
        'rows': dump(
          'SELECT * FROM zar_acct_receipts WHERE workspace_id = ? AND event_id IN ($placeholders)',
          [workspaceId, ...idList],
        ),
      },
      'audits': {'rows': <Map<String, Object?>>[]},
      // Server FX/gold cost basis stays authoritative. Pending native FX
      // effects are reconciled after restore; local layers are never copied
      // over a newer server pool.
      'costBasis': {'rows': <Map<String, Object?>>[]},
      'accounts': {'rows': <Map<String, Object?>>[]},
      'periods': {'rows': <Map<String, Object?>>[]},
      'policies': {'rows': <Map<String, Object?>>[]},
      'meltedLotBindings': {
        'rows': [
          for (final r in _db.select(
            'SELECT * FROM zar_acct_melted_lot_bindings WHERE workspace_id = ? AND event_id IN ($placeholders)',
            [workspaceId, ...idList],
          ))
            if (_sqliteEventIsC4Held(
              workspaceId: workspaceId,
              eventId: '${r['event_id'] ?? ''}',
            ))
              {for (final k in r.keys) k: r[k]},
        ],
      },
    };
  }

  Map<String, Object?> _serverSnapshotToBackup(
    Map<String, Object?> server, {
    required String workspaceId,
    Map<String, Object?>? fallbackAccounts,
    Map<String, Object?>? fallbackPolicies,
    Map<String, Object?>? fallbackPeriods,
    Map<String, Object?>? fallbackIndustry,
    Map<String, Object?>? fallbackAudits,
  }) {
    final events = <Map<String, Object?>>[];
    for (final raw in (server['events'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final eventId = row['id'];
      final idem = row['idempotencyKey'];
      final fp = row['payloadFingerprint'];
      final economicType = data['economicType'];
      final effectiveAt = data['effectiveAt'];
      final actorId = data['actorId'];
      if (eventId is! String ||
          eventId.isEmpty ||
          idem is! String ||
          idem.isEmpty ||
          fp is! String ||
          fp.isEmpty ||
          economicType is! String ||
          economicType.isEmpty ||
          effectiveAt is! String ||
          effectiveAt.isEmpty ||
          actorId is! String ||
          actorId.isEmpty) {
        throw const FormatException('رویداد سرور ناقص است؛ snapshot رد شد.');
      }
      events.add({
        'event_id': eventId,
        'workspace_id': workspaceId,
        'idempotency_key': idem,
        'payload_fingerprint': fp,
        'economic_type': economicType,
        'effective_at': effectiveAt,
        'created_at': data['createdAt'] ?? effectiveAt,
        'actor_id': actorId,
        'payload_json': jsonEncode(
          data['payload'] ?? const <String, Object?>{},
        ),
        'sync_status': ZarAccountingLedgerStore.syncAcknowledged,
      });
    }

    final periodRowsFromServer = <Map<String, Object?>>[];
    for (final raw in (server['periods'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final periodId = row['id'] ?? data['id'] ?? data['periodId'];
      final startsAt = data['startsAt'] ?? data['starts_at'];
      final endsAt = data['endsAt'] ?? data['ends_at'];
      if (periodId is! String ||
          periodId.isEmpty ||
          startsAt is! String ||
          endsAt is! String) {
        throw const FormatException('دوره حسابداری سرور ناقص است.');
      }
      periodRowsFromServer.add({
        'period_id': periodId,
        'workspace_id': workspaceId,
        'label': data['label'] ?? periodId,
        'starts_at': startsAt,
        'ends_at': endsAt,
        'locked': (data['locked'] == true || data['locked'] == 1) ? 1 : 0,
      });
    }
    String? fallbackPeriodId;
    final fallbackPeriodRows =
        ((fallbackPeriods?['rows'] as List?) ?? const []);
    if (fallbackPeriodRows.isNotEmpty) {
      for (final raw in fallbackPeriodRows) {
        final p = Map<String, Object?>.from(raw as Map);
        if ((p['locked'] as int? ?? 0) == 0) {
          fallbackPeriodId = p['period_id'] as String?;
          break;
        }
      }
      fallbackPeriodId ??=
          (fallbackPeriodRows.first as Map)['period_id'] as String?;
    }
    // Lab/server journals often omit periodId; snapshot may also omit periods.
    // Synthesize a covering open period so apply does not degrade forever.
    if (periodRowsFromServer.isEmpty &&
        (fallbackPeriodId == null || fallbackPeriodId.isEmpty)) {
      periodRowsFromServer.add({
        'period_id': 'period-open',
        'workspace_id': workspaceId,
        'label': 'دوره باز (اسنپ‌شات)',
        'starts_at': '2020-01-01T00:00:00.000Z',
        'ends_at': '2099-12-31T23:59:59.000Z',
        'locked': 0,
      });
      fallbackPeriodId = 'period-open';
    }
    final defaultPeriodId = periodRowsFromServer.isNotEmpty
        ? periodRowsFromServer.first['period_id'] as String
        : fallbackPeriodId;

    final journals = <Map<String, Object?>>[];
    final lines = <Map<String, Object?>>[];
    var lineSeq = 0;
    for (final raw in (server['journals'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final jid = row['id'];
      final eventId = data['eventId'];
      final effectiveAt = data['effectiveAt'];
      final doc = data['documentNumber'];
      final periodId = data['periodId'] ?? defaultPeriodId;
      final policyVersion = data['policyVersion'];
      final actorId = data['actorId'];
      if (jid is! String ||
          jid.isEmpty ||
          eventId is! String ||
          eventId.isEmpty ||
          effectiveAt is! String ||
          effectiveAt.isEmpty ||
          doc is! String ||
          doc.isEmpty ||
          periodId is! String ||
          periodId.isEmpty ||
          policyVersion is! String ||
          policyVersion.isEmpty ||
          actorId is! String ||
          actorId.isEmpty) {
        throw const FormatException(
          'سند حسابداری سرور ناقص است؛ snapshot رد شد.',
        );
      }
      journals.add({
        'journal_id': jid,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'document_number': doc,
        'effective_at': effectiveAt,
        'created_at': data['createdAt'] ?? effectiveAt,
        'period_id': periodId,
        'status': data['status'] ?? 'posted',
        'policy_version': policyVersion,
        'engine_version': data['engineVersion'] ?? 'acct-engine-p3a',
        'actor_id': actorId,
        'reverses_journal_id': data['reversesJournalId'],
        'memo': data['memo'],
      });
      final rawLines = (data['lines'] as List?) ?? const [];
      if (rawLines.length < 2) {
        throw FormatException('سند $jid کمتر از دو سطر دارد.');
      }
      var pos = 0;
      for (final lr in rawLines) {
        final line = Map<String, Object?>.from(lr as Map);
        lineSeq += 1;
        pos += 1;
        final debit = line['debitToman'] ?? line['debit_toman'];
        final credit = line['creditToman'] ?? line['credit_toman'];
        if (debit == null || credit == null) {
          throw FormatException('سطر سند $jid مبلغ بدهکار/بستانکار ندارد.');
        }
        final accountId = ZarAccountRoleMap.requireAccountId(
          accountId:
              line['accountId'] as String? ?? line['account_id'] as String?,
          accountRole:
              line['accountRole'] as String? ?? line['account_role'] as String?,
        );
        lines.add({
          'line_id': line['lineId'] ?? line['line_id'] ?? 'ln-$jid-$lineSeq',
          'journal_id': jid,
          'workspace_id': workspaceId,
          'account_id': accountId,
          'debit_toman': '$debit',
          'credit_toman': '$credit',
          'person_id': line['personId'] ?? line['person_id'],
          'cashbox_id': line['cashboxId'] ?? line['cashbox_id'],
          'branch_id': line['branchId'] ?? line['branch_id'],
          'asset_identity_key':
              line['assetIdentityKey'] ?? line['asset_identity_key'],
          'quantity_json': line['quantity'] == null
              ? null
              : jsonEncode(line['quantity']),
          'original_currency_code':
              line['originalCurrencyCode'] ?? line['original_currency_code'],
          'valuation_rate': line['valuationRate'] ?? line['valuation_rate'],
          'valuation_date': line['valuationDate'] ?? line['valuation_date'],
          'valuation_basis': line['valuationBasis'] ?? line['valuation_basis'],
          'source_document_id':
              line['sourceDocumentId'] ?? line['source_document_id'],
          'memo': line['memo'],
          'position': line['position'] ?? pos,
        });
      }
    }

    Map<String, Object?> blockFrom(
      List? raw,
      Map<String, Object?> Function(Map<String, Object?>) map,
    ) => {
      'rows': [
        for (final item in raw ?? const [])
          map(Map<String, Object?>.from(item as Map)),
      ],
    };

    String requireNonEmpty(Object? value, String field) {
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('فیلد اجباری snapshot خالی است: $field');
      }
      return value.trim();
    }

    final serverAccounts = blockFrom(server['accounts'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      // Ledger identity is the logical accountId. PocketBase record id is a
      // workspace-local physical key and must not replace the journal account.
      final accountId = requireNonEmpty(
        data['accountId'] ?? data['account_id'] ?? row['id'],
        'account.id',
      );
      final code = requireNonEmpty(data['code'], 'account.code');
      final name = requireNonEmpty(data['name'], 'account.name');
      final accountType = requireNonEmpty(
        data['accountType'] ?? data['account_type'],
        'account.accountType',
      );
      final normalBalance = requireNonEmpty(
        data['normalBalance'] ?? data['normal_balance'],
        'account.normalBalance',
      );
      return {
        'account_id': accountId,
        'workspace_id': workspaceId,
        'code': code,
        'name': name,
        'account_type': accountType,
        'parent_account_id':
            data['parentAccountId'] ?? data['parent_account_id'],
        'normal_balance': normalBalance,
        'control_account':
            (data['controlAccount'] == true || data['control_account'] == 1)
            ? 1
            : 0,
        'system_role': data['systemRole'] ?? data['system_role'],
        'posting_allowed':
            (data['postingAllowed'] == false || data['posting_allowed'] == 0)
            ? 0
            : 1,
        'active': (data['active'] == false || data['active'] == 0) ? 0 : 1,
      };
    });
    final accountRows = (serverAccounts['rows'] as List?) ?? const [];
    Map<String, Object?> accountsBlock =
        accountRows.isEmpty && fallbackAccounts != null
        ? fallbackAccounts
        : serverAccounts;

    final cashboxIds = <String>{'main'};
    void addCashbox(Object? raw) {
      if (raw is String && raw.trim().isNotEmpty) {
        cashboxIds.add(raw.trim());
      }
    }

    void addCashboxFromAccountId(Object? raw) {
      if (raw is! String) return;
      const prefix = 'acct-cashbox-';
      if (raw.startsWith(prefix) && raw.length > prefix.length) {
        cashboxIds.add(raw.substring(prefix.length));
      }
    }

    for (final raw in (server['movements'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      addCashbox(data['cashboxId'] ?? data['cashbox_id']);
    }
    for (final raw in (server['journals'] as List?) ?? const []) {
      final row = Map<String, Object?>.from(raw as Map);
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      for (final lr in (data['lines'] as List?) ?? const []) {
        final line = Map<String, Object?>.from(lr as Map);
        addCashbox(line['cashboxId'] ?? line['cashbox_id']);
        addCashboxFromAccountId(line['accountId'] ?? line['account_id']);
      }
    }

    // Merge default CoA whenever server CoA is empty OR local fallback CoA is
    // missing cashbox accounts referenced by journal lines (e.g. lab uses
    // cashbox-main while bootstrapLab only seeded `main`).
    final existingIds = <String>{
      for (final raw in ((accountsBlock['rows'] as List?) ?? const []))
        if (raw is Map && raw['account_id'] is String)
          raw['account_id'] as String,
    };
    final needsSeed =
        existingIds.isEmpty ||
        cashboxIds.any((id) => !existingIds.contains('acct-cashbox-$id'));
    if (needsSeed) {
      final seeded = <String, Map<String, Object?>>{};
      for (final raw in ((accountsBlock['rows'] as List?) ?? const [])) {
        if (raw is! Map) continue;
        final id = raw['account_id'];
        if (id is! String || id.isEmpty) continue;
        seeded[id] = Map<String, Object?>.from(raw);
      }
      final usedCodes = <String>{
        for (final row in seeded.values)
          if (row['code'] is String) row['code'] as String,
      };
      String uniqueCode(String preferred) {
        if (usedCodes.add(preferred)) return preferred;
        for (var n = 1101; n <= 1199; n++) {
          final candidate = '$n';
          if (usedCodes.add(candidate)) return candidate;
        }
        for (var n = 1; n < 10000; n++) {
          final candidate = 'cb$n';
          if (usedCodes.add(candidate)) return candidate;
        }
        throw StateError('no free account code for hydration');
      }

      for (final a in zarBootstrapDefaultChartOfAccounts(
        workspaceId: workspaceId,
        cashboxIds: cashboxIds,
      )) {
        seeded.putIfAbsent(a.accountId, () {
          return {
            'account_id': a.accountId,
            'workspace_id': workspaceId,
            'code': uniqueCode(a.code),
            'name': a.name,
            'account_type': a.accountType.name,
            'parent_account_id': a.parentAccountId,
            'normal_balance': a.normalBalance.name,
            'control_account': a.controlAccount ? 1 : 0,
            'system_role': a.systemRole,
            'posting_allowed': a.postingAllowed ? 1 : 0,
            'active': a.active ? 1 : 0,
          };
        });
      }
      accountsBlock = {'rows': seeded.values.toList(growable: false)};
    }

    final serverPolicies = blockFrom(server['policies'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      final version = requireNonEmpty(
        data['version'] ?? row['id'],
        'policy.version',
      );
      return {
        'workspace_id': workspaceId,
        'version': version,
        'payload_json': jsonEncode(data.isEmpty ? row : data),
      };
    });
    final policyRows = (serverPolicies['rows'] as List?) ?? const [];
    final policiesBlock = policyRows.isNotEmpty
        ? serverPolicies
        : (fallbackPolicies ?? {'rows': <Map<String, Object?>>[]});

    final periodsBlock = periodRowsFromServer.isNotEmpty
        ? {'rows': periodRowsFromServer}
        : (fallbackPeriods ?? {'rows': <Map<String, Object?>>[]});

    final movements = blockFrom(server['movements'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final movementId = requireNonEmpty(row['id'], 'movement.id');
      final eventId = requireNonEmpty(data['eventId'], 'movement.eventId');
      final cashboxId = requireNonEmpty(
        data['cashboxId'] ?? data['cashbox_id'],
        'movement.cashboxId',
      );
      final identity = requireNonEmpty(
        data['assetIdentityKey'] ??
            data['asset_identity_key'] ??
            (data['assetIdentity'] is Map
                ? (data['assetIdentity'] as Map)['key']
                : null) ??
            (data['assetIdentity'] is String ? data['assetIdentity'] : null),
        'movement.assetIdentityKey',
      );
      final qty = requireNonEmpty(
        '${data['quantityDelta'] ?? data['quantity_delta'] ?? ''}',
        'movement.quantityDelta',
      );
      final ownership = requireNonEmpty(
        data['ownership'],
        'movement.ownership',
      );
      final effectiveAt = requireNonEmpty(
        data['effectiveAt'] ?? data['effective_at'],
        'movement.effectiveAt',
      );
      return {
        'movement_id': movementId,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'cashbox_id': cashboxId,
        'asset_identity_key': identity,
        'quantity_delta': qty,
        'ownership': ownership,
        'effective_at': effectiveAt,
        'cost_basis_ref': data['costBasisRef'] ?? data['cost_basis_ref'],
        'transfer_group_id':
            data['transferGroupId'] ?? data['transfer_group_id'],
      };
    });

    final obligations = blockFrom(server['obligations'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final obligationId = requireNonEmpty(
        row['id'] ?? data['obligationId'],
        'obligation.id',
      );
      final eventId = requireNonEmpty(
        data['eventId'] ?? data['openedByEventId'],
        'obligation.eventId',
      );
      final personId = requireNonEmpty(data['personId'], 'obligation.personId');
      final direction = requireNonEmpty(
        data['direction'],
        'obligation.direction',
      );
      final assetKey = requireNonEmpty(
        data['assetIdentityKey'] ??
            data['assetIdentity'] ??
            data['asset_identity_key'],
        'obligation.assetIdentityKey',
      );
      final opened = requireNonEmpty(
        '${data['originalQuantity'] ?? data['openedQuantity'] ?? ''}',
        'obligation.openedQuantity',
      );
      final remaining = requireNonEmpty(
        '${data['remainingQuantity'] ?? ''}',
        'obligation.remainingQuantity',
      );
      final openedAt = requireNonEmpty(
        data['openedAt'] ?? data['effectiveAt'],
        'obligation.openedAt',
      );
      final unitLabel = () {
        final raw = '${data['unitLabel'] ?? data['unit'] ?? ''}'.trim();
        if (raw.isNotEmpty && raw.toLowerCase() != 'unit') return raw;
        // Server rows historically omitted unitLabel; never hydrate metal as
        // the sentinel "unit" (breaks manufactured delivery posting).
        if (assetKey.startsWith('mgold:') ||
            assetKey.startsWith('gold:') ||
            assetKey.startsWith('silver:')) {
          return 'g';
        }
        if (assetKey.startsWith('currency:')) {
          return assetKey.substring('currency:'.length);
        }
        if (assetKey.startsWith('coin:')) return 'piece';
        return raw.isEmpty ? 'unit' : raw;
      }();
      final payload = <String, Object?>{
        'obligationId': obligationId,
        'workspaceId': workspaceId,
        'eventId': eventId,
        'personId': personId,
        'direction': direction,
        'assetIdentity': assetKey,
        'originalQuantity': opened,
        'remainingQuantity': remaining,
        'unitLabel': unitLabel,
        'openedAt': openedAt,
        'closedAt': data['closedAt'],
        'sourceDealId': data['sourceDealId'],
        'economicKind': data['economicKind'] ?? 'executoryTrade',
        'linkedTradeId': data['linkedTradeId'],
        'counterpartObligationId': data['counterpartObligationId'],
        'totalConsiderationToman': data['totalConsiderationToman'],
        'totalAssetQuantity': data['totalAssetQuantity'],
        'allocatedConsiderationToman': data['allocatedConsiderationToman'],
        'pricingSnapshotId': data['pricingSnapshotId'],
        'intendedCashboxId': data['intendedCashboxId'],
        'tx14Version': data['tx14Version'],
      };
      return {
        'obligation_id': obligationId,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'person_id': personId,
        'direction': direction,
        'asset_identity_key': assetKey,
        'opened_quantity': opened,
        'remaining_quantity': remaining,
        'opened_at': openedAt,
        'is_open': (data['isOpen'] == false || remaining == '0') ? 0 : 1,
        'payload_json': jsonEncode(payload),
      };
    });

    final fulfilments = blockFrom(server['fulfilments'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final fulfilmentId = requireNonEmpty(row['id'], 'fulfilment.id');
      final obligationId = requireNonEmpty(
        data['obligationId'],
        'fulfilment.obligationId',
      );
      final eventId = requireNonEmpty(data['eventId'], 'fulfilment.eventId');
      final quantity = requireNonEmpty(
        '${data['quantity'] ?? ''}',
        'fulfilment.quantity',
      );
      final at = requireNonEmpty(
        data['at'] ?? data['effectiveAt'],
        'fulfilment.at',
      );
      return {
        'fulfilment_id': fulfilmentId,
        'obligation_id': obligationId,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'quantity': quantity,
        'at': at,
        'payload_json': jsonEncode(data),
      };
    });

    final receipts = blockFrom(server['receipts'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final receiptId = requireNonEmpty(row['id'], 'receipt.id');
      final eventId = requireNonEmpty(data['eventId'], 'receipt.eventId');
      final idem = requireNonEmpty(
        data['idempotencyKey'] ?? row['idempotencyKey'],
        'receipt.idempotencyKey',
      );
      final fp = requireNonEmpty(
        data['payloadFingerprint'] ?? row['payloadFingerprint'],
        'receipt.payloadFingerprint',
      );
      final postedAt = requireNonEmpty(
        data['postedAt'] ??
            data['createdAt'] ??
            row['created'] ??
            row['updated'],
        'receipt.postedAt',
      );
      return {
        'receipt_id': receiptId,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'idempotency_key': idem,
        'payload_fingerprint': fp,
        'posted_at': postedAt,
        'replayed': data['replayed'] == true ? 1 : 0,
        'payload_json': jsonEncode(data),
      };
    });

    final costBasis = blockFrom(server['costBasis'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? const {});
      final layerId = requireNonEmpty(
        row['id'] ?? data['layerId'] ?? data['basisId'],
        'costBasis.id',
      );
      final assetKey = requireNonEmpty(
        row['assetIdentityKey'] ?? data['assetIdentityKey'],
        'costBasis.assetIdentityKey',
      );
      final remaining = requireNonEmpty(
        '${data['remainingQuantity'] ?? data['quantity'] ?? ''}',
        'costBasis.remainingQuantity',
      );
      final carrying = requireNonEmpty(
        '${data['carryingCostToman'] ?? ''}',
        'costBasis.carryingCostToman',
      );
      final method = requireNonEmpty(data['method'], 'costBasis.method');
      final policyVersion = requireNonEmpty(
        data['policyVersion'],
        'costBasis.policyVersion',
      );
      final acquisitionEventId = requireNonEmpty(
        data['acquisitionEventId'],
        'costBasis.acquisitionEventId',
      );
      final effectiveAt = requireNonEmpty(
        data['effectiveAt'] ?? data['lastEffectiveAt'],
        'costBasis.effectiveAt',
      );
      final originalQuantity = requireNonEmpty(
        '${data['originalQuantity'] ?? remaining}',
        'costBasis.originalQuantity',
      );
      final layerMap = <String, Object?>{
        'layerId': layerId,
        'workspaceId': workspaceId,
        'assetIdentityKey': assetKey,
        'originalQuantity': originalQuantity,
        'remainingQuantity': remaining,
        'carryingCostToman': carrying,
        'method': method,
        'policyVersion': policyVersion,
        'acquisitionEventId': acquisitionEventId,
        'effectiveAt': effectiveAt,
        'originalCurrencyCode': data['originalCurrencyCode'] ?? 'TOMAN',
        'valuationRate': data['valuationRate'],
      };
      // Managerial display column only — hydrate uses payload_json.
      final qty = ZarExactDecimal.parse(remaining);
      final cost = ZarExactDecimal.parse(carrying);
      final unitCost = qty.unscaled == BigInt.zero
          ? '0'
          : cost.divide(qty, decimalPlaces: 0).toString();
      return {
        'basis_id': layerId,
        'workspace_id': workspaceId,
        'asset_identity_key': assetKey,
        'quantity': remaining,
        'unit_cost_toman': unitCost,
        'method': method,
        'payload_json': jsonEncode(layerMap),
      };
    });

    final industryBlock =
        fallbackIndustry ?? {'rows': <Map<String, Object?>>[]};

    // Audits must FK to events that survive this restore. Server event ids are
    // often PocketBase ids while local provisional audits still point at
    // aev-… ids that were dropped when the same idempotency key landed on the
    // server — blind fallbackAudits caused FOREIGN KEY 787 and a permanent
    // «همگام‌سازی حسابداری ناقص» banner after an otherwise-good sync.
    final restoredEventIds = <String>{
      for (final e in events)
        if (e['event_id'] is String && (e['event_id'] as String).isNotEmpty)
          e['event_id'] as String,
    };
    final serverAudits = blockFrom(server['audits'] as List?, (row) {
      final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
      final auditId = requireNonEmpty(
        row['id'] ?? data['auditId'] ?? data['audit_id'],
        'audit.id',
      );
      final eventId = requireNonEmpty(
        data['eventId'] ?? data['event_id'],
        'audit.eventId',
      );
      final actorId = requireNonEmpty(
        data['actorId'] ?? data['actor_id'],
        'audit.actorId',
      );
      final action = requireNonEmpty(data['action'], 'audit.action');
      final at = requireNonEmpty(
        data['at'] ?? data['createdAt'] ?? row['created'],
        'audit.at',
      );
      return {
        'audit_id': auditId,
        'workspace_id': workspaceId,
        'event_id': eventId,
        'actor_id': actorId,
        'action': action,
        'at': at,
        'detail': data['detail'],
      };
    });
    final serverAuditRows = (serverAudits['rows'] as List?) ?? const [];
    final fallbackAuditRows = ((fallbackAudits?['rows'] as List?) ?? const []);
    final auditSource = serverAuditRows.isNotEmpty
        ? serverAuditRows
        : fallbackAuditRows;
    final auditsBlock = {
      'rows': [
        for (final raw in auditSource)
          if (raw is Map &&
              restoredEventIds.contains(raw['event_id'] as String?))
            Map<String, Object?>.from(raw),
      ],
    };

    return {
      'schemaVersion': schemaVersion,
      'workspaceId': workspaceId,
      'kind': 'workspace-financial',
      'policies': policiesBlock,
      'periods': periodsBlock,
      'accounts': accountsBlock,
      'events': {'rows': events},
      'journals': {'rows': journals},
      'lines': {'rows': lines},
      'movements': movements,
      'obligations': obligations,
      'fulfilments': fulfilments,
      'receipts': receipts,
      'audits': auditsBlock,
      'costBasis': costBasis,
      'industry': industryBlock,
      'marketRates': {
        'rows': [
          for (final r in _db.select(
            'SELECT * FROM zar_acct_market_rates WHERE workspace_id = ?',
            [workspaceId],
          ))
            {for (final k in r.keys) k: r[k]},
        ],
      },
      'meltedLots': {
        'rows': [
          for (final r in _db.select(
            'SELECT * FROM zar_acct_melted_lots WHERE workspace_id = ?',
            [workspaceId],
          ))
            {for (final k in r.keys) k: r[k]},
        ],
      },
      'meltedAssays': {
        'rows': [
          for (final r in _db.select(
            'SELECT * FROM zar_acct_melted_assays WHERE workspace_id = ?',
            [workspaceId],
          ))
            {for (final k in r.keys) k: r[k]},
        ],
      },
      'meltedLotBindings': {
        'rows': [
          for (final r in _db.select(
            'SELECT * FROM zar_acct_melted_lot_bindings WHERE workspace_id = ?',
            [workspaceId],
          ))
            {for (final k in r.keys) k: r[k]},
        ],
      },
      'stocktakeObservations': _stocktakeObservationsFromServerOrLocal(
        server,
        workspaceId: workspaceId,
      ),
    };
  }

  Map<String, Object?> _stocktakeObservationsFromServerOrLocal(
    Map<String, Object?> server, {
    required String workspaceId,
  }) {
    final serverRows = server['stocktakeObservations'];
    if (!server.containsKey('stocktakeObservations')) {
      final acknowledged = listStocktakeObservations(workspaceId).where(
        (row) => row.syncStatus == ZarAccountingLedgerStore.syncAcknowledged,
      );
      if (acknowledged.isNotEmpty) {
        throw const FormatException(
          'اسنپ‌شات حسابداری بدون بلوک انبارگردانی مشاهده‌ای ناقص است.',
        );
      }
      return {'rows': <Map<String, Object?>>[]};
    }
    if (serverRows is! List) {
      throw const FormatException(
        'خواندن فهرست انبارگردانی مشاهده‌ای نامعتبر است.',
      );
    }
    return {
      'rows': [
        for (final raw in serverRows)
          () {
            final local = _stocktakeServerRowToLocal(
              Map<String, Object?>.from(raw as Map),
              workspaceId: workspaceId,
            );
            ZarStocktakeCapture.assertInternallyConsistent(
              ZarStocktakeObservation.fromMap(local),
            );
            return local;
          }(),
      ],
    };
  }

  ZarStocktakeObservation _stocktakeServerRowToObservation(
    Map<String, Object?> row, {
    required String workspaceId,
  }) {
    final observation = ZarStocktakeObservation.fromMap(
      _stocktakeServerRowToLocal(row, workspaceId: workspaceId),
    );
    ZarStocktakeCapture.assertInternallyConsistent(observation);
    return observation;
  }

  bool _stocktakeSameSealedContent(
    ZarStocktakeObservation left,
    ZarStocktakeObservation right,
  ) {
    return left.workspaceId == right.workspaceId &&
        left.cashboxId == right.cashboxId &&
        left.assetIdentityKey == right.assetIdentityKey &&
        left.unit == right.unit &&
        left.ownership == right.ownership &&
        left.cutoffAt.toUtc().toIso8601String() ==
            right.cutoffAt.toUtc().toIso8601String() &&
        ZarExactDecimal.parse(left.bookQuantity).toString() ==
            ZarExactDecimal.parse(right.bookQuantity).toString() &&
        ZarExactDecimal.parse(left.observedQuantity).toString() ==
            ZarExactDecimal.parse(right.observedQuantity).toString() &&
        ZarExactDecimal.parseSigned(left.difference).toString() ==
            ZarExactDecimal.parseSigned(right.difference).toString() &&
        left.reason == right.reason &&
        left.actorId == right.actorId &&
        left.idempotencyKey == right.idempotencyKey &&
        left.effectScope == right.effectScope &&
        left.payloadFingerprint == right.payloadFingerprint &&
        left.observationId == right.observationId &&
        left.permission == right.permission &&
        left.lineage == right.lineage &&
        jsonEncode(left.captureBasis) == jsonEncode(right.captureBasis) &&
        (left.syncStatus != ZarAccountingLedgerStore.syncAcknowledged ||
            right.syncStatus != ZarAccountingLedgerStore.syncAcknowledged ||
            (left.recordedAt.toUtc().millisecondsSinceEpoch ==
                    right.recordedAt.toUtc().millisecondsSinceEpoch &&
                left.authoritySeal == right.authoritySeal));
  }

  void _assertStocktakeSnapshotPreservesAcknowledged({
    required String workspaceId,
    required Map<String, Object?> server,
    required List<ZarStocktakeObservation> localRows,
  }) {
    if (!server.containsKey('stocktakeObservations')) {
      if (localRows.any(
        (row) => row.syncStatus == ZarAccountingLedgerStore.syncAcknowledged,
      )) {
        throw const FormatException(
          'اسنپ‌شات حسابداری بدون بلوک انبارگردانی مشاهده‌ای ناقص است.',
        );
      }
      return;
    }
    if (server['stocktakeObservations'] is! List) {
      throw const FormatException(
        'خواندن فهرست انبارگردانی مشاهده‌ای نامعتبر است.',
      );
    }
    final serverByKey = <String, ZarStocktakeObservation>{};
    for (final raw in server['stocktakeObservations'] as List) {
      final observation = _stocktakeServerRowToObservation(
        Map<String, Object?>.from(raw as Map),
        workspaceId: workspaceId,
      );
      serverByKey[observation.idempotencyKey] = observation;
    }
    for (final local in localRows) {
      if (local.syncStatus != ZarAccountingLedgerStore.syncAcknowledged) {
        continue;
      }
      final serverRow = serverByKey[local.idempotencyKey];
      if (serverRow == null) {
        throw const FormatException(
          'اسنپ‌شات مشاهده تأییدشده را حذف کرده است؛ رد شد.',
        );
      }
      if (!_stocktakeSameSealedContent(local, serverRow)) {
        throw const FormatException(
          'مشاهده تأییدشده با محتوای متفاوت جایگزین نمی‌شود.',
        );
      }
    }
  }

  Map<String, Object?> _stocktakeServerRowToLocal(
    Map<String, Object?> row, {
    required String workspaceId,
  }) {
    final data = Map<String, Object?>.from((row['data'] as Map?) ?? row);
    final outerWorkspace = '${row['workspace'] ?? data['workspaceId'] ?? ''}';
    final innerWorkspace = '${data['workspaceId'] ?? ''}';
    if (outerWorkspace != workspaceId || innerWorkspace != workspaceId) {
      throw const FormatException(
        'هویت فضای کاری ردیف انبارگردانی با اسنپ‌شات هم‌خوان نیست.',
      );
    }
    final outerId = '${row['id'] ?? ''}';
    final innerId = '${data['observationId'] ?? ''}';
    if (outerId.isEmpty || innerId.isEmpty || outerId != innerId) {
      throw const FormatException(
        'هویت ردیف انبارگردانی بیرونی/درونی هم‌خوان نیست.',
      );
    }
    final outerKey = '${row['idempotencyKey'] ?? ''}';
    final innerKey = '${data['idempotencyKey'] ?? ''}';
    if (outerKey.isEmpty || innerKey.isEmpty || outerKey != innerKey) {
      throw const FormatException(
        'کلید تکرار ردیف انبارگردانی بیرونی/درونی هم‌خوان نیست.',
      );
    }
    final canonicalId = ZarStocktakeCapture.observationIdFor(
      workspaceId: workspaceId,
      idempotencyKey: innerKey,
    );
    if (outerId != canonicalId || innerId != canonicalId) {
      throw const FormatException(
        'شناسه مشاهده با فضای کاری و کلید تکرار هم‌خوان نیست.',
      );
    }
    final recordedAt = DateTime.tryParse('${data['recordedAt'] ?? ''}');
    if (recordedAt == null) {
      throw const FormatException('زمان ثبت مشاهده سرور نامعتبر است.');
    }
    if ('${data['syncStatus'] ?? ''}' !=
        ZarAccountingLedgerStore.syncAcknowledged) {
      throw const FormatException('وضعیت تأیید مشاهده سرور نامعتبر است.');
    }
    final outerFp = '${row['payloadFingerprint'] ?? ''}';
    final innerFp = '${data['payloadFingerprint'] ?? ''}';
    if (outerFp.isEmpty || innerFp.isEmpty || outerFp != innerFp) {
      throw const FormatException(
        'اثرانگشت ردیف انبارگردانی بیرونی/درونی هم‌خوان نیست.',
      );
    }
    return {
      'observation_id': innerId,
      'workspace_id': innerWorkspace,
      'cashbox_id': '${data['cashboxId'] ?? ''}',
      'asset_identity_key': '${data['assetIdentityKey'] ?? ''}',
      'unit': '${data['unit'] ?? ''}',
      'ownership': '${data['ownership'] ?? ''}',
      'cutoff_at': '${data['cutoffAt'] ?? ''}',
      'book_quantity': '${data['bookQuantity'] ?? ''}',
      'observed_quantity': '${data['observedQuantity'] ?? ''}',
      'difference': '${data['difference'] ?? ''}',
      'reason': '${data['reason'] ?? ''}',
      'actor_id': '${data['actorId'] ?? ''}',
      'permission': '${data['permission'] ?? ''}',
      'recorded_at': '${data['recordedAt'] ?? ''}',
      'idempotency_key': innerKey,
      'payload_fingerprint': innerFp,
      'lineage': '${data['lineage'] ?? ''}',
      'sync_status': ZarAccountingLedgerStore.syncAcknowledged,
      'effect_scope': '${data['effectScope'] ?? ''}',
      'capture_basis_json': jsonEncode(
        ZarStocktakeCapture.parseCaptureBasis(data['captureBasis']),
      ),
      'authority_seal':
          '${data['authoritySeal'] ?? data['authority_seal'] ?? ''}',
    };
  }

  /// C5: rewrite local C3/C4 binding identities onto authoritative snapshot
  /// event/movement ids via idempotency key + unique movement match.
  /// Bindings are never discarded. Ambiguous or unmatched remap fails closed.
  Map<String, String> _remapC3BindingsIntoSnapshotBackup({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
  }) {
    final localBindings = loadMeltedLotBindings(workspaceId);
    final eventMap = _c3LocalToServerEventIds(
      workspaceId: workspaceId,
      backup: backup,
    );
    _rewriteProvenSnapshotObligationReferences(
      workspaceId: workspaceId,
      backup: backup,
      eventMap: eventMap,
    );
    _preserveLocalCreatedAtForRemappedC3Events(
      workspaceId: workspaceId,
      backup: backup,
      eventMap: eventMap,
    );
    if (localBindings.isNotEmpty) {
      final remappedRows = <Map<String, Object?>>[];
      final keepEventIds = <String>{
        for (final raw
            in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
          if (raw is Map && raw['event_id'] is String)
            raw['event_id'] as String,
      };
      final serverEventIds = <String>{
        for (final raw
            in ((backup['events'] as Map?)?['rows'] as List?) ?? const [])
          if (raw is Map && raw['event_id'] is String)
            raw['event_id'] as String,
      };
      for (final binding in localBindings) {
        var eventId = binding.eventId;
        var movementId = binding.movementId;
        if (!serverEventIds.contains(eventId)) {
          final mappedEvent = eventMap[eventId];
          if (mappedEvent != null) {
            eventId = mappedEvent;
            movementId = _matchServerMovementId(
              workspaceId: workspaceId,
              localMovementId: binding.movementId,
              serverEventId: mappedEvent,
              backup: backup,
            );
          } else if (keepEventIds.contains(binding.eventId)) {
            remappedRows.add(binding.toSqlRow());
            continue;
          } else {
            throw const FormatException(
              'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ هویت رویداد/گردش حفظ نشد.',
            );
          }
        } else {
          // Same-id snapshot is not authoritative confirmation by itself.
          if (eventMap[binding.eventId] != binding.eventId) {
            throw const FormatException(
              'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ هویت هم‌شناسه ناسازگار است.',
            );
          }
          movementId = _matchServerMovementId(
            workspaceId: workspaceId,
            localMovementId: binding.movementId,
            serverEventId: eventId,
            backup: backup,
          );
        }
        remappedRows.add(
          ZarMeltedLotBindingRecord(
            workspaceId: binding.workspaceId,
            bindingId: 'mlb-$eventId-$movementId',
            lotId: binding.lotId,
            eventId: eventId,
            movementId: movementId,
            economicAssetKey: binding.economicAssetKey,
            cashboxId: binding.cashboxId,
            ownership: binding.ownership,
            quantityGrams: binding.quantityGrams,
            kind: binding.kind,
            actorId: binding.actorId,
            boundAt: _bindingBoundAtForEvent(
              backup: backup,
              eventId: eventId,
              fallback: binding.boundAt,
            ),
          ).toSqlRow(),
        );
      }
      backup['meltedLotBindings'] = {'rows': remappedRows};
    }
    _rewriteKeepOriginalEventIds(
      workspaceId: workspaceId,
      backup: backup,
      keep: keep,
      eventMap: eventMap,
    );
    return eventMap;
  }

  Map<String, String> _c3LocalToServerEventIds({
    required String workspaceId,
    required Map<String, Object?> backup,
  }) {
    final serverByIdem = <String, Map<String, Object?>>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final idem = (row['idempotency_key'] as String?)?.trim() ?? '';
      final eventId = (row['event_id'] as String?)?.trim() ?? '';
      if (idem.isEmpty || eventId.isEmpty) continue;
      if (serverByIdem.containsKey(idem)) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ کلید تکرار یکتا نیست.',
        );
      }
      serverByIdem[idem] = row;
    }
    final mapped = <String, String>{};
    final claimedServer = <String>{};
    for (final row in _db.select(
      '''SELECT event_id, workspace_id, idempotency_key, economic_type,
                payload_json, payload_fingerprint, effective_at, actor_id
         FROM zar_acct_events WHERE workspace_id = ?''',
      [workspaceId],
    )) {
      final localId = (row['event_id'] as String?)?.trim() ?? '';
      final idem = (row['idempotency_key'] as String?)?.trim() ?? '';
      final server = serverByIdem[idem];
      if (localId.isEmpty || server == null) continue;
      if (_sqliteEventIsC4Held(workspaceId: workspaceId, eventId: localId)) {
        continue;
      }
      final serverId = (server['event_id'] as String?)?.trim() ?? '';
      if (serverId.isEmpty) continue;
      _assertCanonicalEventIdentity(
        workspaceId: workspaceId,
        local: {for (final k in row.keys) k: row[k]},
        server: server,
        backup: backup,
      );
      if (!claimedServer.add(serverId)) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ تطبیق یکتا ممکن نشد.',
        );
      }
      mapped[localId] = serverId;
    }
    for (final entry in mapped.entries) {
      final localRows = _db.select(
        '''SELECT payload_json FROM zar_acct_events
           WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
        [workspaceId, entry.key],
      );
      if (localRows.isEmpty) continue;
      Map<String, Object?> localPayload;
      try {
        localPayload = Map<String, Object?>.from(
          jsonDecode('${localRows.first['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ بار رویداد خراب است.',
        );
      }
      final localOriginal = '${localPayload['originalEventId'] ?? localPayload['agreementEventId'] ?? ''}'.trim();
      if (localOriginal.isEmpty) continue;
      Map<String, Object?>? serverRow;
      for (final raw
          in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
        if (raw is! Map) continue;
        if ('${raw['event_id'] ?? ''}' != entry.value) continue;
        serverRow = Map<String, Object?>.from(raw);
        break;
      }
      if (serverRow == null) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ رویداد مرجع یافت نشد.',
        );
      }
      Map<String, Object?> serverPayload;
      try {
        serverPayload = Map<String, Object?>.from(
          jsonDecode('${serverRow['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ بار رویداد خراب است.',
        );
      }
      final serverOriginal =
          '${serverPayload['originalEventId'] ?? serverPayload['agreementEventId'] ?? ''}'
              .trim();
      final mappedOriginal = mapped[localOriginal] ?? localOriginal;
      if (serverOriginal.isEmpty || mappedOriginal != serverOriginal) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ تبار رویداد اصلی حفظ نشد.',
        );
      }
    }
    return mapped;
  }

  /// After identity proof, persist the proven snapshot obligation id on the
  /// remapped event payload so later same-id snapshots do not depend on the
  /// pre-remint local reference.
  void _rewriteProvenSnapshotObligationReferences({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, String> eventMap,
  }) {
    if (eventMap.isEmpty) return;
    final eventsBlock = backup['events'];
    if (eventsBlock is! Map) return;
    final rows = eventsBlock['rows'];
    if (rows is! List) return;
    final reverse = <String, String>{
      for (final entry in eventMap.entries) entry.value: entry.key,
    };
    for (var i = 0; i < rows.length; i++) {
      final raw = rows[i];
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final serverEventId = '${row['event_id'] ?? ''}'.trim();
      final localEventId = reverse[serverEventId];
      if (localEventId == null) continue;
      Map<String, Object?> serverPayload;
      try {
        serverPayload = Map<String, Object?>.from(
          jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ بار رویداد خراب است.',
        );
      }
      final serverObl = '${serverPayload['obligationId'] ?? ''}'.trim();
      if (serverObl.isEmpty) continue;
      final localRows = _db.select(
        '''SELECT payload_json FROM zar_acct_events
           WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
        [workspaceId, localEventId],
      );
      if (localRows.isEmpty) continue;
      Map<String, Object?> localPayload;
      try {
        localPayload = Map<String, Object?>.from(
          jsonDecode('${localRows.first['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ بار رویداد خراب است.',
        );
      }
      final localObl = '${localPayload['obligationId'] ?? ''}'.trim();
      if (localObl.isEmpty) continue;
      final resolvedLocal = _resolveLocalObligationId(
        workspaceId: workspaceId,
        eventId: localEventId,
        obligationId: localObl,
        eventPayload: localPayload,
      );
      final resolvedServer = _resolveSnapshotObligationId(
        workspaceId: workspaceId,
        backup: backup,
        obligationId: serverObl,
        localObligationId: resolvedLocal,
        serverEventId: serverEventId,
      );
      if (serverObl == resolvedServer) continue;
      serverPayload['obligationId'] = resolvedServer;
      final rewrittenBooking = _rewriteTx14BookingIfProvenRemap(
        booking: serverPayload['tx14Booking'],
        eventId: serverEventId,
        provenPriorObligationId: serverObl,
        nextObligationId: resolvedServer,
      );
      if (rewrittenBooking != null) {
        serverPayload['tx14Booking'] = rewrittenBooking;
      }
      row['payload_json'] = jsonEncode(serverPayload);
      final typeName = '${row['economic_type'] ?? ''}';
      final at = _parseCanonicalEffectiveAt(row['effective_at']);
      row['payload_fingerprint'] = _recomputeEventFingerprint(
        workspaceId: workspaceId,
        economicType: typeName,
        effectiveAt: at,
        payload: serverPayload,
      );
      rows[i] = row;
    }
  }

  DateTime _parseCanonicalEffectiveAt(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    final parsed = DateTime.tryParse(text);
    if (parsed == null) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ زمان مؤثر نامعتبر است.',
      );
    }
    return parsed.toUtc();
  }

  String _recomputeEventFingerprint({
    required String workspaceId,
    required String economicType,
    required DateTime effectiveAt,
    required Map<String, Object?> payload,
  }) {
    try {
      return ZarCanonicalAccountingCommand.fingerprint(
        workspaceId: workspaceId,
        economicType: ZarSettlementEconomicType.values.byName(economicType),
        effectiveAt: effectiveAt,
        payload: payload,
      );
    } on Object {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ اثرانگشت بازمحاسبه نشد.',
      );
    }
  }

  bool _canonicalPayloadsEqual(
    Map<String, Object?> left,
    Map<String, Object?> right,
  ) {
    return ZarCanonicalAccountingCommand.canonicalJson(left) ==
        ZarCanonicalAccountingCommand.canonicalJson(right);
  }

  bool _localEventExists({
    required String workspaceId,
    required String eventId,
  }) {
    final id = eventId.trim();
    if (id.isEmpty) return false;
    final rows = _db.select(
      '''SELECT 1 AS ok FROM zar_acct_events
         WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
      [workspaceId, id],
    );
    return rows.isNotEmpty;
  }

  Set<String> _snapshotEventIds(Map<String, Object?> backup) {
    final ids = <String>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final id = '${raw['event_id'] ?? ''}'.trim();
      if (id.isEmpty) continue;
      if (!ids.add(id)) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ هویت رویداد سرور مبهم است.',
        );
      }
    }
    return ids;
  }

  /// Snapshot obligation identity: exact row/alias, or a reminted row proven
  /// only when the supplied id is the already-resolved local obligation id.
  /// Unknown ids are never inferred from matching economic facts.
  String _resolveSnapshotObligationId({
    required String workspaceId,
    required Map<String, Object?> backup,
    required String obligationId,
    required String localObligationId,
    required String serverEventId,
  }) {
    final id = obligationId.trim();
    if (id.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ مرجع تعهد ناقص است.',
      );
    }
    final exact = _snapshotObligationExactMatches(backup: backup, id: id);
    if (exact.length > 1) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد سرور مبهم است.',
      );
    }
    if (exact.length == 1) return exact.single;
    final localId = localObligationId.trim();
    if (id != localId) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد سرور یافت نشد.',
      );
    }
    // Payload still carries the proven local reference after row remint.
    final reminted = _snapshotObligationRemintOfLocal(
      workspaceId: workspaceId,
      backup: backup,
      localObligationId: localId,
      serverEventId: serverEventId,
    );
    if (reminted == null) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد سرور یافت نشد.',
      );
    }
    return reminted;
  }

  List<String> _snapshotObligationExactMatches({
    required Map<String, Object?> backup,
    required String id,
  }) {
    final exact = <String>[];
    for (final raw
        in ((backup['obligations'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final rowId = '${raw['obligation_id'] ?? ''}'.trim();
      if (rowId.isEmpty) continue;
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ تعهد سرور خراب است.',
        );
      }
      final payloadId = '${payload['obligationId'] ?? ''}'.trim();
      if (payloadId.isNotEmpty && payloadId != rowId) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ هویت تعهد سرور ناسازگار است.',
        );
      }
      if (rowId == id || payloadId == id) {
        exact.add(rowId);
      }
    }
    return exact;
  }

  String? _snapshotObligationRemintOfLocal({
    required String workspaceId,
    required Map<String, Object?> backup,
    required String localObligationId,
    required String serverEventId,
  }) {
    final localKeys =
        _localObligationCorrelationMap(localObligationId) ??
        _localObligationCorrelationMap(
          localObligationId,
          allowOpeningWithoutTrade: true,
        );
    if (localKeys == null) return null;
    final localOpening = obligationOpeningEventId(localObligationId);
    if (localOpening == null || localOpening.isEmpty) return null;
    final localOpeningIdem = _localEventIdempotency(
      workspaceId: workspaceId,
      eventId: localOpening,
    );
    if (localOpeningIdem == null) return null;
    final serverOpeningIds = <String>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['idempotency_key'] ?? ''}'.trim() != localOpeningIdem) {
        continue;
      }
      final eventId = '${raw['event_id'] ?? ''}'.trim();
      if (eventId.isNotEmpty) serverOpeningIds.add(eventId);
    }
    if (serverOpeningIds.length != 1) return null;
    final serverOpening = serverOpeningIds.single;
    final fulfilmentMatches = <String>{};
    for (final raw
        in ((backup['fulfilments'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['event_id'] ?? ''}'.trim() != serverEventId.trim()) continue;
      final oid = '${raw['obligation_id'] ?? ''}'.trim();
      if (oid.isNotEmpty) fulfilmentMatches.add(oid);
    }
    final opened = <String>[];
    for (final raw
        in ((backup['obligations'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final rowId = '${raw['obligation_id'] ?? ''}'.trim();
      if (rowId.isEmpty) continue;
      if ('${raw['event_id'] ?? ''}'.trim() != serverOpening) continue;
      if (!_snapshotObligationMatchesLocalKeys(
        row: Map<String, Object?>.from(raw),
        localKeys: localKeys,
      )) {
        continue;
      }
      opened.add(rowId);
    }
    if (opened.length != 1) return null;
    final reminted = opened.single;
    if (fulfilmentMatches.isNotEmpty && !fulfilmentMatches.contains(reminted)) {
      return null;
    }
    if (fulfilmentMatches.length > 1) return null;
    return reminted;
  }

  bool _snapshotObligationMatchesLocalKeys({
    required Map<String, Object?> row,
    required Map<String, String> localKeys,
  }) {
    Map<String, Object?> payload;
    try {
      payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
      );
    } on Object {
      return false;
    }
    final linked =
        '${payload['linkedTradeId'] ?? payload['sourceDealId'] ?? ''}'.trim();
    final asset =
        '${payload['assetIdentity'] ?? payload['assetIdentityKey'] ?? row['asset_identity_key'] ?? ''}'
            .trim();
    final direction = '${payload['direction'] ?? row['direction'] ?? ''}'
        .trim();
    final kind = '${payload['economicKind'] ?? ''}'.trim();
    final qty =
        '${payload['originalQuantity'] ?? payload['openedQuantity'] ?? row['opened_quantity'] ?? ''}'
            .trim();
    final person = '${payload['personId'] ?? row['person_id'] ?? ''}'.trim();
    return linked == localKeys['linked'] &&
        asset == localKeys['asset'] &&
        direction == localKeys['direction'] &&
        kind == localKeys['kind'] &&
        person == localKeys['person'] &&
        ZarObligationScope.quantitiesEqual(qty, localKeys['qty']!);
  }

  String? _localEventIdempotency({
    required String workspaceId,
    required String eventId,
  }) {
    final rows = _db.select(
      '''SELECT idempotency_key FROM zar_acct_events
         WHERE workspace_id = ? AND event_id = ? LIMIT 1''',
      [workspaceId, eventId],
    );
    if (rows.isEmpty) return null;
    final idem = '${rows.first['idempotency_key'] ?? ''}'.trim();
    return idem.isEmpty ? null : idem;
  }

  void _assertCanonicalEventIdentity({
    required String workspaceId,
    required Map<String, Object?> local,
    required Map<String, Object?> server,
    required Map<String, Object?> backup,
  }) {
    final localType = '${local['economic_type'] ?? ''}'.trim();
    final serverType = '${server['economic_type'] ?? ''}'.trim();
    if (localType.isEmpty || localType != serverType) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ نوع اقتصادی ناسازگار است.',
      );
    }
    final localWs = '${local['workspace_id'] ?? workspaceId}'.trim();
    final serverWs = '${server['workspace_id'] ?? workspaceId}'.trim();
    if (localWs != workspaceId || serverWs != workspaceId) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ فضای کاری ناسازگار است.',
      );
    }
    final localActor = '${local['actor_id'] ?? ''}'.trim();
    final serverActor = '${server['actor_id'] ?? ''}'.trim();
    if (localActor.isEmpty || localActor != serverActor) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ هویت عامل ناسازگار است.',
      );
    }
    final localAt = _parseCanonicalEffectiveAt(local['effective_at']);
    final serverAt = _parseCanonicalEffectiveAt(server['effective_at']);
    if (localAt != serverAt) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ زمان مؤثر ناسازگار است.',
      );
    }
    Map<String, Object?> localPayload;
    Map<String, Object?> serverPayload;
    try {
      localPayload = Map<String, Object?>.from(
        jsonDecode('${local['payload_json'] ?? '{}'}') as Map,
      );
      serverPayload = Map<String, Object?>.from(
        jsonDecode('${server['payload_json'] ?? '{}'}') as Map,
      );
    } on Object {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ بار رویداد خراب است.',
      );
    }
    final localFp = _recomputeEventFingerprint(
      workspaceId: workspaceId,
      economicType: localType,
      effectiveAt: localAt,
      payload: localPayload,
    );
    final serverFp = _recomputeEventFingerprint(
      workspaceId: workspaceId,
      economicType: serverType,
      effectiveAt: serverAt,
      payload: serverPayload,
    );
    final localSupplied = '${local['payload_fingerprint'] ?? ''}'.trim();
    final serverSupplied = '${server['payload_fingerprint'] ?? ''}'.trim();
    // Supplied strings are not authoritative; each side must match the
    // digest recomputed from its canonical payload. Reminted reference IDs
    // may make the two recomputed digests differ until proven substitution.
    if (localSupplied.isEmpty ||
        serverSupplied.isEmpty ||
        localSupplied != localFp ||
        serverSupplied != serverFp) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ اثرانگشت ناسازگار است.',
      );
    }
    final localObl = '${localPayload['obligationId'] ?? ''}'.trim();
    final serverObl = '${serverPayload['obligationId'] ?? ''}'.trim();
    if (localObl.isEmpty != serverObl.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ مرجع تعهد ناقص است.',
      );
    }
    final normalizedLocal = Map<String, Object?>.from(localPayload);
    final normalizedServer = Map<String, Object?>.from(serverPayload);
    if (localObl.isNotEmpty) {
      final localEventId = '${local['event_id'] ?? ''}'.trim();
      final serverEventId = '${server['event_id'] ?? ''}'.trim();
      final resolvedLocalObl = _resolveLocalObligationId(
        workspaceId: workspaceId,
        eventId: localEventId,
        obligationId: localObl,
        eventPayload: localPayload,
      );
      final resolvedServerObl = _resolveSnapshotObligationId(
        workspaceId: workspaceId,
        backup: backup,
        obligationId: serverObl,
        localObligationId: resolvedLocalObl,
        serverEventId: serverEventId,
      );
      _assertObligationReferenceLineage(
        workspaceId: workspaceId,
        backup: backup,
        localEventId: localEventId,
        serverEventId: serverEventId,
        localObligationId: resolvedLocalObl,
        serverObligationId: resolvedServerObl,
        suppliedLocalId: localObl,
        suppliedServerId: serverObl,
      );
      if (!_obligationIdsShareCorrelation(
        workspaceId: workspaceId,
        localObligationId: resolvedLocalObl,
        serverObligationId: resolvedServerObl,
        backup: backup,
      )) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ نگاشت تعهد مجاز نیست.',
        );
      }
      // Authoritative identity substitution after exact/proven reference proof.
      normalizedLocal['obligationId'] = resolvedServerObl;
      normalizedServer['obligationId'] = resolvedServerObl;
    }
    final localOriginal = '${localPayload['originalEventId'] ?? ''}'.trim();
    final serverOriginal = '${serverPayload['originalEventId'] ?? ''}'.trim();
    if (localOriginal.isEmpty != serverOriginal.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ مرجع رویداد اصلی ناقص است.',
      );
    }
    if (localOriginal.isNotEmpty) {
      if (!_localEventExists(
        workspaceId: workspaceId,
        eventId: localOriginal,
      )) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ رویداد اصلی محلی یافت نشد.',
        );
      }
      final snapshotIds = _snapshotEventIds(backup);
      if (serverOriginal != localOriginal &&
          !snapshotIds.contains(serverOriginal)) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ رویداد اصلی سرور یافت نشد.',
        );
      }
    }
    if (localOriginal.isNotEmpty && localOriginal != serverOriginal) {
      // Lineage is verified after the full event map is known.
      normalizedLocal['originalEventId'] = serverOriginal;
    }
    final localAgreement = '${localPayload['agreementEventId'] ?? ''}'.trim();
    final serverAgreement = '${serverPayload['agreementEventId'] ?? ''}'.trim();
    if (localAgreement.isEmpty != serverAgreement.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ مرجع توافق تبدیل ناقص است.',
      );
    }
    if (localAgreement.isNotEmpty) {
      if (!_localEventExists(
        workspaceId: workspaceId,
        eventId: localAgreement,
      )) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ توافق تبدیل محلی یافت نشد.',
        );
      }
      final snapshotIds = _snapshotEventIds(backup);
      if (serverAgreement != localAgreement &&
          !snapshotIds.contains(serverAgreement)) {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ توافق تبدیل سرور یافت نشد.',
        );
      }
    }
    if (localAgreement.isNotEmpty && localAgreement != serverAgreement) {
      normalizedLocal['agreementEventId'] = serverAgreement;
    }
    if (!_canonicalPayloadsEqual(normalizedLocal, normalizedServer)) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ بار معنایی ناسازگار است.',
      );
    }
    final normalizedLocalFp = _recomputeEventFingerprint(
      workspaceId: workspaceId,
      economicType: localType,
      effectiveAt: localAt,
      payload: normalizedLocal,
    );
    final normalizedServerFp = _recomputeEventFingerprint(
      workspaceId: workspaceId,
      economicType: serverType,
      effectiveAt: serverAt,
      payload: normalizedServer,
    );
    if (normalizedLocalFp != normalizedServerFp) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ اثرانگشت ناسازگار است.',
      );
    }
  }

  /// Resolve a local obligation by exact row id, stored payload alias, or
  /// fulfilment of this event whose obligation id equals the supplied id.
  /// Quantity/person/cashbox uniqueness is not identity proof.
  String _resolveLocalObligationId({
    required String workspaceId,
    required String eventId,
    required String obligationId,
    required Map<String, Object?> eventPayload,
  }) {
    // Identity is never inferred from quantity/person/cashbox facts.
    final id = obligationId.trim();
    if (id.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ مرجع تعهد ناقص است.',
      );
    }
    final exact = _db.select(
      '''SELECT obligation_id, payload_json FROM zar_acct_obligations
         WHERE workspace_id = ? AND obligation_id = ?''',
      [workspaceId, id],
    );
    if (exact.length > 1) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد محلی مبهم است.',
      );
    }
    if (exact.length == 1) {
      return '${exact.first['obligation_id']}'.trim();
    }
    final payloadMatches = <String>[];
    for (final raw in _db.select(
      '''SELECT obligation_id, payload_json FROM zar_acct_obligations
         WHERE workspace_id = ?''',
      [workspaceId],
    )) {
      final rowId = '${raw['obligation_id'] ?? ''}'.trim();
      if (rowId.isEmpty) continue;
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException(
          'همگام‌سازی هویت رویداد ناامن است؛ تعهد محلی خراب است.',
        );
      }
      final payloadId = '${payload['obligationId'] ?? ''}'.trim();
      if (payloadId == id) payloadMatches.add(rowId);
    }
    if (payloadMatches.length > 1) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد محلی مبهم است.',
      );
    }
    if (payloadMatches.length == 1) return payloadMatches.single;
    final fulfilmentIds = <String>{};
    for (final raw in _db.select(
      '''SELECT obligation_id FROM zar_acct_obligation_fulfilments
         WHERE workspace_id = ? AND event_id = ?''',
      [workspaceId, eventId],
    )) {
      final oid = '${raw['obligation_id'] ?? ''}'.trim();
      if (oid == id) fulfilmentIds.add(oid);
    }
    if (fulfilmentIds.length > 1) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تعهد محلی مبهم است.',
      );
    }
    if (fulfilmentIds.length == 1) return fulfilmentIds.single;
    throw const FormatException(
      'همگام‌سازی هویت رویداد ناامن است؛ تعهد محلی یافت نشد.',
    );
  }

  void _assertObligationReferenceLineage({
    required String workspaceId,
    required Map<String, Object?> backup,
    required String localEventId,
    required String serverEventId,
    required String localObligationId,
    required String serverObligationId,
    required String suppliedLocalId,
    required String suppliedServerId,
  }) {
    final localOpening = obligationOpeningEventId(localObligationId);
    final serverOpening = _snapshotObligationOpeningEventId(
      backup: backup,
      obligationId: serverObligationId,
    );
    if (localOpening == null ||
        localOpening.isEmpty ||
        serverOpening == null ||
        serverOpening.isEmpty) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تبار افتتاح تعهد حفظ نشد.',
      );
    }
    final localOpeningIdem = _localEventIdempotency(
      workspaceId: workspaceId,
      eventId: localOpening,
    );
    String? serverOpeningIdem;
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['event_id'] ?? ''}'.trim() != serverOpening) continue;
      serverOpeningIdem = '${raw['idempotency_key'] ?? ''}'.trim();
      break;
    }
    if (localOpeningIdem == null ||
        serverOpeningIdem == null ||
        serverOpeningIdem.isEmpty ||
        (localOpening != serverOpening &&
            localOpeningIdem != serverOpeningIdem)) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تبار افتتاح تعهد حفظ نشد.',
      );
    }
    final localFulfilments = <String>{};
    for (final raw in _db.select(
      '''SELECT obligation_id FROM zar_acct_obligation_fulfilments
         WHERE workspace_id = ? AND event_id = ?''',
      [workspaceId, localEventId],
    )) {
      final oid = '${raw['obligation_id'] ?? ''}'.trim();
      if (oid.isNotEmpty) localFulfilments.add(oid);
    }
    if (localFulfilments.isNotEmpty &&
        !localFulfilments.contains(localObligationId) &&
        !localFulfilments.contains(suppliedLocalId)) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تبار ایفای تعهد حفظ نشد.',
      );
    }
    final serverFulfilments = <String>{};
    for (final raw
        in ((backup['fulfilments'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['event_id'] ?? ''}'.trim() != serverEventId) continue;
      final oid = '${raw['obligation_id'] ?? ''}'.trim();
      if (oid.isNotEmpty) serverFulfilments.add(oid);
    }
    if (serverFulfilments.isNotEmpty &&
        !serverFulfilments.contains(serverObligationId) &&
        !serverFulfilments.contains(suppliedServerId)) {
      throw const FormatException(
        'همگام‌سازی هویت رویداد ناامن است؛ تبار ایفای تعهد حفظ نشد.',
      );
    }
  }

  String? _snapshotObligationOpeningEventId({
    required Map<String, Object?> backup,
    required String obligationId,
  }) {
    final id = obligationId.trim();
    if (id.isEmpty) return null;
    for (final raw
        in ((backup['obligations'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final rowId = '${raw['obligation_id'] ?? ''}'.trim();
      Map<String, Object?> payload;
      try {
        payload = Map<String, Object?>.from(
          jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        return null;
      }
      final payloadId = '${payload['obligationId'] ?? ''}'.trim();
      if (rowId != id && payloadId != id) continue;
      final eventId = '${raw['event_id'] ?? payload['eventId'] ?? ''}'.trim();
      return eventId.isEmpty ? null : eventId;
    }
    return null;
  }

  Map<String, String>? _localObligationCorrelationMap(
    String obligationId, {
    bool allowOpeningWithoutTrade = false,
  }) {
    final rows = _db.select(
      '''SELECT payload_json, person_id, asset_identity_key, direction
         FROM zar_acct_obligations
         WHERE obligation_id = ? LIMIT 1''',
      [obligationId],
    );
    if (rows.isEmpty) return null;
    Map<String, Object?> payload;
    try {
      payload = Map<String, Object?>.from(
        jsonDecode('${rows.first['payload_json'] ?? '{}'}') as Map,
      );
    } on Object {
      return null;
    }
    final linked =
        '${payload['linkedTradeId'] ?? payload['sourceDealId'] ?? ''}'.trim();
    final asset =
        '${payload['assetIdentity'] ?? payload['assetIdentityKey'] ?? rows.first['asset_identity_key'] ?? ''}'
            .trim();
    final direction = '${payload['direction'] ?? rows.first['direction'] ?? ''}'
        .trim();
    final kind = '${payload['economicKind'] ?? ''}'.trim();
    final qty =
        '${payload['originalQuantity'] ?? payload['openedQuantity'] ?? ''}'
            .trim();
    final person = '${payload['personId'] ?? rows.first['person_id'] ?? ''}'
        .trim();
    final openingKind =
        kind == ZarObligationEconomicKind.recognizedReceivable.name ||
        kind == ZarObligationEconomicKind.recognizedPayable.name;
    if ((!allowOpeningWithoutTrade && linked.isEmpty) ||
        (allowOpeningWithoutTrade && linked.isEmpty && !openingKind) ||
        asset.isEmpty ||
        direction.isEmpty ||
        kind.isEmpty ||
        qty.isEmpty ||
        person.isEmpty) {
      return null;
    }
    return {
      'linked': linked,
      'asset': asset,
      'direction': direction,
      'kind': kind,
      'qty': qty,
      'person': person,
    };
  }

  bool _obligationIdsShareCorrelation({
    required String workspaceId,
    required String localObligationId,
    required String serverObligationId,
    required Map<String, Object?> backup,
  }) {
    Map<String, String>? keysOf(String id, {required bool local}) {
      Map<String, Object?>? payload;
      String person = '';
      String assetCol = '';
      String directionCol = '';
      if (local) {
        final rows = _db.select(
          '''SELECT payload_json, person_id, asset_identity_key, direction
             FROM zar_acct_obligations
             WHERE obligation_id = ? LIMIT 1''',
          [id],
        );
        if (rows.isEmpty) return null;
        try {
          payload = Map<String, Object?>.from(
            jsonDecode('${rows.first['payload_json'] ?? '{}'}') as Map,
          );
        } on Object {
          return null;
        }
        person = '${rows.first['person_id'] ?? ''}'.trim();
        assetCol = '${rows.first['asset_identity_key'] ?? ''}'.trim();
        directionCol = '${rows.first['direction'] ?? ''}'.trim();
      } else {
        for (final raw
            in ((backup['obligations'] as Map?)?['rows'] as List?) ??
                const []) {
          if (raw is! Map) continue;
          final rowId = '${raw['obligation_id'] ?? ''}'.trim();
          Map<String, Object?> decoded;
          try {
            decoded = Map<String, Object?>.from(
              jsonDecode('${raw['payload_json'] ?? '{}'}') as Map,
            );
          } on Object {
            return null;
          }
          final payloadId = '${decoded['obligationId'] ?? ''}'.trim();
          if (rowId != id && payloadId != id) continue;
          payload = decoded;
          person = '${raw['person_id'] ?? decoded['personId'] ?? ''}'.trim();
          assetCol =
              '${raw['asset_identity_key'] ?? decoded['assetIdentity'] ?? ''}'
                  .trim();
          directionCol = '${raw['direction'] ?? decoded['direction'] ?? ''}'
              .trim();
          break;
        }
      }
      if (payload == null) return null;
      final linked =
          '${payload['linkedTradeId'] ?? payload['sourceDealId'] ?? ''}'.trim();
      final asset =
          '${payload['assetIdentity'] ?? payload['assetIdentityKey'] ?? assetCol}'
              .trim();
      final direction = '${payload['direction'] ?? directionCol}'.trim();
      final kind = '${payload['economicKind'] ?? ''}'.trim();
      final qty =
          '${payload['originalQuantity'] ?? payload['openedQuantity'] ?? ''}'
              .trim();
      final personId = '${payload['personId'] ?? person}'.trim();
      if (asset.isEmpty ||
          direction.isEmpty ||
          kind.isEmpty ||
          qty.isEmpty ||
          personId.isEmpty) {
        return null;
      }
      return {
        'linked': linked,
        'asset': asset,
        'direction': direction,
        'kind': kind,
        'qty': qty,
        'person': personId,
      };
    }

    final localKeys = keysOf(localObligationId, local: true);
    final serverKeys = keysOf(serverObligationId, local: false);
    if (localKeys == null || serverKeys == null) return false;
    // Opening AR/AP has no trade link; lineage already proved the opening event.
    if ((localKeys['linked'] ?? '').isEmpty !=
        (serverKeys['linked'] ?? '').isEmpty) {
      return false;
    }
    if (localKeys['linked'] != serverKeys['linked'] ||
        localKeys['asset'] != serverKeys['asset'] ||
        localKeys['direction'] != serverKeys['direction'] ||
        localKeys['kind'] != serverKeys['kind'] ||
        localKeys['person'] != serverKeys['person']) {
      return false;
    }
    return ZarObligationScope.quantitiesEqual(
      localKeys['qty']!,
      serverKeys['qty']!,
    );
  }

  bool _sqliteEventIsC4Held({
    required String workspaceId,
    required String eventId,
  }) {
    return eventIsC4Held(workspaceId: workspaceId, eventId: eventId);
  }

  /// Server persist `createdAt` is drain wall-clock. Pending local C3 bindings
  /// still carry pre-drain `created_at`. Mixing those clocks sorts a later
  /// sale delivery before an already-acked receive and fails remaining.
  /// Keep the local identity stamp so remapped boundAt stays ordered with keep.
  void _preserveLocalCreatedAtForRemappedC3Events({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, String> eventMap,
  }) {
    if (eventMap.isEmpty) return;
    final localCreated = <String, String>{};
    for (final row in _db.select(
      'SELECT event_id, created_at FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    )) {
      final id = '${row['event_id'] ?? ''}'.trim();
      final created = '${row['created_at'] ?? ''}'.trim();
      if (id.isEmpty || created.isEmpty) continue;
      localCreated[id] = created;
    }
    final reverse = <String, String>{
      for (final entry in eventMap.entries) entry.value: entry.key,
    };
    final block = backup['events'];
    if (block is! Map) return;
    final rows = block['rows'];
    if (rows is! List) return;
    for (var i = 0; i < rows.length; i++) {
      final raw = rows[i];
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final serverId = '${row['event_id'] ?? ''}'.trim();
      final localId = reverse[serverId];
      if (localId == null) continue;
      final created = localCreated[localId];
      if (created == null || created.isEmpty) continue;
      row['created_at'] = created;
      rows[i] = row;
    }
  }

  DateTime _bindingBoundAtForEvent({
    required Map<String, Object?> backup,
    required String eventId,
    required DateTime fallback,
  }) {
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['event_id'] ?? ''}' != eventId) continue;
      final created = '${raw['created_at'] ?? ''}'.trim();
      if (created.isEmpty) break;
      return DateTime.parse(created).toUtc();
    }
    return fallback.toUtc();
  }

  String _matchServerMovementId({
    required String workspaceId,
    required String localMovementId,
    required String serverEventId,
    required Map<String, Object?> backup,
  }) {
    final localRows = _db.select(
      '''SELECT cashbox_id, asset_identity_key, quantity_delta, ownership
         FROM zar_acct_movements
         WHERE workspace_id = ? AND movement_id = ?
         LIMIT 1''',
      [workspaceId, localMovementId],
    );
    if (localRows.isEmpty) {
      throw const FormatException(
        'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ گردش محلی یافت نشد.',
      );
    }
    final local = localRows.first;
    final matches = <String>[];
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      if ('${raw['event_id'] ?? ''}' != serverEventId) continue;
      if ('${raw['cashbox_id'] ?? ''}' != '${local['cashbox_id'] ?? ''}') {
        continue;
      }
      if ('${raw['asset_identity_key'] ?? ''}' !=
          '${local['asset_identity_key'] ?? ''}') {
        continue;
      }
      if ('${raw['ownership'] ?? ''}' != '${local['ownership'] ?? ''}') {
        continue;
      }
      final serverQty = ZarExactDecimal.parseSigned(
        '${raw['quantity_delta'] ?? ''}',
      );
      final localSigned = ZarExactDecimal.parseSigned(
        '${local['quantity_delta'] ?? ''}',
      );
      if (!ZarObligationScope.quantitiesEqual(
        serverQty.toString(),
        localSigned.toString(),
      )) {
        continue;
      }
      final movementId = (raw['movement_id'] as String?)?.trim() ?? '';
      if (movementId.isEmpty) continue;
      matches.add(movementId);
    }
    if (matches.length != 1) {
      throw const FormatException(
        'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ تطبیق یکتای گردش ممکن نشد.',
      );
    }
    return matches.single;
  }

  void _rewriteKeepOriginalEventIds({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
    required Map<String, String> eventMap,
  }) {
    if (eventMap.isEmpty) return;
    final eventsBlock = keep['events'];
    if (eventsBlock is! Map) return;
    final rows = eventsBlock['rows'];
    if (rows is! List || rows.isEmpty) return;
    for (var i = 0; i < rows.length; i++) {
      final raw = rows[i];
      if (raw is! Map) continue;
      final row = Map<String, Object?>.from(raw);
      final typeNameKeep = '${row['economic_type'] ?? ''}';
      final keepEventId = '${row['event_id'] ?? ''}'.trim();
      if (ZarC4NoLossPolicy.isC4EconomicTypeName(typeNameKeep)) continue;
      if (keepEventId.isNotEmpty &&
          _sqliteEventIsC4Held(
            workspaceId: workspaceId,
            eventId: keepEventId,
          )) {
        continue;
      }
      final payload = Map<String, Object?>.from(
        jsonDecode('${row['payload_json'] ?? '{}'}') as Map,
      );
      final original = (payload['originalEventId'] as String?)?.trim() ?? '';
      if (original.isEmpty) continue;
      final mapped = eventMap[original];
      if (mapped == null || mapped == original) continue;
      payload['originalEventId'] = mapped;
      final booking = payload['tx14Booking'];
      if (booking is Map) {
        final nextBooking = Map<String, Object?>.from(booking);
        final bookedEvent = '${nextBooking['eventId'] ?? ''}'.trim();
        // Rewrite booking.eventId only when it matches the proven prior
        // originalEventId. Contradictory canonical IDs stay intact.
        if (bookedEvent.isNotEmpty && bookedEvent == original) {
          nextBooking['eventId'] = mapped;
        }
        payload['tx14Booking'] = nextBooking;
      }
      row['payload_json'] = jsonEncode(payload);
      final typeName = '${row['economic_type'] ?? ''}';
      final at = DateTime.tryParse('${row['effective_at'] ?? ''}');
      if (at != null && typeName.isNotEmpty) {
        row['payload_fingerprint'] = ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: workspaceId,
          economicType: ZarSettlementEconomicType.values.byName(typeName),
          effectiveAt: at.toUtc(),
          payload: payload,
        );
      }
      rows[i] = row;
    }
  }

  void _remapPendingOutboxOriginalEventIds({
    required String workspaceId,
    required Map<String, String> eventMap,
  }) {
    if (eventMap.isEmpty) return;
    final pending = _db.select(
      '''SELECT id, entity_id, payload_json, status FROM zar_sync_outbox_entries
         WHERE status = ?''',
      ['pending'],
    );
    for (final out in pending) {
      Map<String, Object?> envelope;
      try {
        envelope = Map<String, Object?>.from(
          jsonDecode('${out['payload_json']}') as Map,
        );
      } on Object {
        continue;
      }
      final commandRaw = envelope['command'];
      if (commandRaw is! Map) continue;
      final command = Map<String, Object?>.from(commandRaw);
      final cmdWs = '${command['workspaceId'] ?? ''}';
      if (cmdWs.isNotEmpty && cmdWs != workspaceId) continue;
      final payloadRaw = command['payload'];
      if (payloadRaw is! Map) continue;
      final cmdPayload = Map<String, Object?>.from(payloadRaw);
      final typeNamePending = '${command['economicType'] ?? ''}';
      if (ZarC4NoLossPolicy.isC4EconomicTypeName(typeNamePending)) continue;
      final pendingEventId = '${out['entity_id'] ?? ''}'.trim();
      if (pendingEventId.isNotEmpty &&
          _sqliteEventIsC4Held(
            workspaceId: workspaceId,
            eventId: pendingEventId,
          )) {
        continue;
      }
      final original = (cmdPayload['originalEventId'] as String?)?.trim() ?? '';
      if (original.isEmpty) continue;
      final mapped = eventMap[original];
      if (mapped == null || mapped == original) continue;
      cmdPayload['originalEventId'] = mapped;
      command['payload'] = cmdPayload;
      final typeName = '${command['economicType'] ?? ''}';
      final at = DateTime.tryParse('${command['effectiveAt'] ?? ''}');
      if (at != null && typeName.isNotEmpty) {
        command['payloadFingerprint'] =
            ZarCanonicalAccountingCommand.fingerprint(
              workspaceId: workspaceId,
              economicType: ZarSettlementEconomicType.values.byName(typeName),
              effectiveAt: at.toUtc(),
              payload: cmdPayload,
            );
      }
      envelope['command'] = command;
      _db.execute(
        'UPDATE zar_sync_outbox_entries SET payload_json = ? WHERE id = ?',
        [jsonEncode(envelope), out['id']],
      );
    }
  }

  /// C5: remapped binding identities must exist on snapshot or keep sets.
  /// Bindings are never discarded.
  void _assertC3BindingsSurviveSnapshot({
    required String workspaceId,
    required Map<String, Object?> backup,
    required Map<String, Object?> keep,
  }) {
    final backupBindings = [
      for (final raw
          in ((backup['meltedLotBindings'] as Map?)?['rows'] as List?) ??
              const [])
        if (raw is Map)
          ZarMeltedLotBindingRecord.fromSqlRow({
            for (final k in raw.keys) '$k': raw[k],
          }),
    ];
    if (backupBindings.isEmpty && loadMeltedLotBindings(workspaceId).isEmpty) {
      return;
    }
    if (backupBindings.isEmpty &&
        loadMeltedLotBindings(workspaceId).isNotEmpty) {
      throw const FormatException(
        'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ پیوندها حذف شدند.',
      );
    }
    final eventIds = <String>{
      for (final raw
          in ((backup['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['event_id'] is String) raw['event_id'] as String,
      for (final raw
          in ((keep['events'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['event_id'] is String) raw['event_id'] as String,
    };
    final movementIds = <String>{
      for (final raw
          in ((backup['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['movement_id'] is String)
          raw['movement_id'] as String,
      for (final raw
          in ((keep['movements'] as Map?)?['rows'] as List?) ?? const [])
        if (raw is Map && raw['movement_id'] is String)
          raw['movement_id'] as String,
    };
    for (final b in backupBindings) {
      if (!eventIds.contains(b.eventId) ||
          !movementIds.contains(b.movementId)) {
        throw const FormatException(
          'همگام‌سازی پیوند محمولهٔ C3 ناامن است؛ هویت رویداد/گردش حفظ نشد.',
        );
      }
    }
  }

  void _mergeInsertBackupRows(Map<String, Object?> backup) {
    void insertRows(String table, List<String> cols, String key) {
      final block = backup[key] as Map?;
      final rows = (block?['rows'] as List?) ?? const [];
      for (final raw in rows) {
        final row = Map<String, Object?>.from(raw as Map);
        final values = [for (final c in cols) row[c]];
        final ph = List.filled(cols.length, '?').join(',');
        _db.execute(
          'INSERT OR REPLACE INTO $table (${cols.join(',')}) VALUES ($ph)',
          values,
        );
      }
    }

    _mergeBackupEventRows(
      ((backup['events'] as Map?)?['rows'] as List?) ?? const [],
    );
    insertRows('zar_acct_journals', [
      'journal_id',
      'workspace_id',
      'event_id',
      'document_number',
      'effective_at',
      'created_at',
      'period_id',
      'status',
      'policy_version',
      'engine_version',
      'actor_id',
      'reverses_journal_id',
      'memo',
    ], 'journals');
    insertRows('zar_acct_journal_lines', [
      'line_id',
      'journal_id',
      'workspace_id',
      'account_id',
      'debit_toman',
      'credit_toman',
      'person_id',
      'cashbox_id',
      'branch_id',
      'asset_identity_key',
      'quantity_json',
      'original_currency_code',
      'valuation_rate',
      'valuation_date',
      'valuation_basis',
      'source_document_id',
      'memo',
      'position',
    ], 'lines');
    insertRows('zar_acct_movements', [
      'movement_id',
      'workspace_id',
      'event_id',
      'cashbox_id',
      'asset_identity_key',
      'quantity_delta',
      'ownership',
      'effective_at',
      'cost_basis_ref',
      'transfer_group_id',
    ], 'movements');
    insertRows('zar_acct_obligations', [
      'obligation_id',
      'workspace_id',
      'event_id',
      'person_id',
      'direction',
      'asset_identity_key',
      'opened_quantity',
      'remaining_quantity',
      'opened_at',
      'is_open',
      'payload_json',
    ], 'obligations');
    insertRows('zar_acct_obligation_fulfilments', [
      'fulfilment_id',
      'obligation_id',
      'workspace_id',
      'event_id',
      'quantity',
      'at',
      'payload_json',
    ], 'fulfilments');
    insertRows('zar_acct_receipts', [
      'receipt_id',
      'workspace_id',
      'event_id',
      'idempotency_key',
      'payload_fingerprint',
      'posted_at',
      'replayed',
      'payload_json',
    ], 'receipts');
    insertRows('zar_acct_cost_basis', [
      'basis_id',
      'workspace_id',
      'asset_identity_key',
      'quantity',
      'unit_cost_toman',
      'method',
      'payload_json',
    ], 'costBasis');
    insertRows('zar_acct_market_rates', [
      'quote_id',
      'workspace_id',
      'asset_identity_key',
      'unit_price_toman',
      'quoted_at',
      'source_kind',
      'fineness',
      'unit_label',
      'source_label',
      'actor_id',
      'direction',
    ], 'marketRates');
    insertRows('zar_acct_melted_lots', [
      'workspace_id',
      'lot_id',
      'payload_json',
      'created_at',
      'actor_id',
    ], 'meltedLots');
    insertRows('zar_acct_stocktake_observations', [
      'observation_id',
      'workspace_id',
      'cashbox_id',
      'asset_identity_key',
      'unit',
      'ownership',
      'cutoff_at',
      'book_quantity',
      'observed_quantity',
      'difference',
      'reason',
      'actor_id',
      'permission',
      'recorded_at',
      'idempotency_key',
      'payload_fingerprint',
      'lineage',
      'sync_status',
      'effect_scope',
      'capture_basis_json',
      'authority_seal',
    ], 'stocktakeObservations');
    insertRows('zar_acct_melted_assays', [
      'workspace_id',
      'assay_id',
      'lot_id',
      'payload_json',
      'recorded_at',
      'actor_id',
      'content_fingerprint',
    ], 'meltedAssays');
    insertRows('zar_acct_melted_lot_bindings', [
      'workspace_id',
      'binding_id',
      'lot_id',
      'event_id',
      'movement_id',
      'economic_asset_key',
      'cashbox_id',
      'ownership',
      'quantity_grams',
      'kind',
      'bound_at',
      'actor_id',
    ], 'meltedLotBindings');
    insertRows('zar_acct_c4_lab_authorization', [
      'workspace_id',
      'lab_workspace_id',
      'policy_id',
      'policy_version',
      'authorized_at',
      'disposable',
    ], 'c4LabPermit');
    insertRows('zar_acct_c4_policy_provenance', [
      'workspace_id',
      'event_id',
      'policy_id',
      'policy_version',
      'kind',
      'source_lot_id',
      'dest_lot_id',
      'source_asset_key',
      'dest_asset_key',
      'source_alloy_grams',
      'dest_alloy_grams',
      'allocated_carrying_toman',
      'source_qty_after',
      'source_carrying_after',
      'dest_qty_after',
      'dest_carrying_after',
      'actor_id',
      'recorded_at',
      'original_event_id',
      'reversed_by_event_id',
    ], 'c4PolicyProvenance');
  }

  Map<String, Object?>? _tx14BookingForReceipt(
    ZarPostingReceipt receipt,
    Map<String, Object?> commandPayload,
    Iterable<ZarAccount> ensureAccounts,
  ) {
    ZarTradeObligation? obligation;
    final obligationId = '${commandPayload['obligationId'] ?? ''}'.trim();
    for (final o in receipt.obligationsUpdated) {
      if (o.obligationId == obligationId) obligation = o;
    }
    if (obligation == null && obligationId.isNotEmpty) {
      final rows = _db.select(
        'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ? LIMIT 1',
        [obligationId],
      );
      if (rows.isNotEmpty) {
        obligation = ZarTradeObligation.fromMap(
          Map<String, Object?>.from(
            jsonDecode('${rows.first['payload_json']}') as Map,
          ),
        );
      }
    }
    return ZarManufacturedTx14Booking.captureFromReceipt(
      event: receipt.event,
      payload: commandPayload,
      journals: receipt.journals,
      movements: receipt.movements,
      obligationsUpdated: receipt.obligationsUpdated,
      accounts: ensureAccounts,
      obligation: obligation,
    );
  }

  /// Fail-closed TX-14 lineage check against durable SQLite rows.
  /// Used before restore/snapshot commit so a rejected pull/restore leaves
  /// prior durable identity unchanged.
  void _assertDurableTx14Lineage(String workspaceId) {
    if (!_workspaceHasTx14Lineage(workspaceId)) return;
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    hydrateInto(store);
    store.manufacturedPurchaseAuthority = _ZarTx14IntegrityAuthority(this);
    store.manufacturedAuthSession = ZarUserPermissionSnapshot.localOwner(
      userId: 'tx14-integrity',
      workspaceId: workspaceId,
    );
    ZarManufacturedTx14Reconstruct.validate(store);
  }

  bool _workspaceHasTx14Lineage(String workspaceId) {
    final events = _db.select(
      'SELECT payload_json FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in events) {
      try {
        final payload = jsonDecode('${row['payload_json'] ?? '{}'}');
        if (payload is Map && payload['tx14Booking'] is Map) return true;
      } on Object {
        // Unreadable payloads are not treated as TX-14 lineage.
      }
    }
    final obligations = _db.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in obligations) {
      try {
        final payload = jsonDecode('${row['payload_json'] ?? '{}'}');
        if (payload is Map &&
            '${payload['tx14Version'] ?? ''}'.trim().isNotEmpty) {
          return true;
        }
      } on Object {
        // Unreadable payloads are not treated as TX-14 lineage.
      }
    }
    return false;
  }

  void _validateStocktakeBackupBlocks(
    Map<String, Object?> backup, {
    required String workspaceId,
    required Object? schemaVersion,
  }) {
    final isSchema10 =
        schemaVersion == ZarAccountingDdl.schemaVersion || schemaVersion == 10;
    if (!backup.containsKey('stocktakeObservations')) {
      if (isSchema10) {
        throw const FormatException(
          'بک‌آپ schema-10 بدون بلوک انبارگردانی مشاهده‌ای ناقص است.',
        );
      }
      return;
    }
    final block = backup['stocktakeObservations'];
    if (block is! Map || block['rows'] is! List) {
      throw const FormatException(
        'بلوک انبارگردانی مشاهده‌ای باید map با rows باشد.',
      );
    }
    for (final raw in block['rows'] as List) {
      if (raw is! Map) {
        throw const FormatException('ردیف انبارگردانی مشاهده‌ای نامعتبر است.');
      }
      final row = Map<String, Object?>.from(raw);
      if ('${row['workspace_id'] ?? workspaceId}' != workspaceId) {
        throw const FormatException(
          'انبارگردانی مشاهده‌ای متعلق به فضای کاری دیگری است.',
        );
      }
      final observation = ZarStocktakeObservation.fromMap(row);
      ZarStocktakeCapture.assertInternallyConsistent(observation);
      final prior = loadStocktakeByIdempotency(
        workspaceId: workspaceId,
        idempotencyKey: observation.idempotencyKey,
      );
      if (prior != null &&
          prior.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
        if (prior.observationId != observation.observationId) {
          throw const FormatException(
            'شناسه مشاهده تأییدشده قابل جایگزینی نیست.',
          );
        }
        if (prior.lineage != observation.lineage) {
          throw const FormatException(
            'نسب ثبت مشاهده تأییدشده قابل تغییر نیست.',
          );
        }
        if (prior.recordedAt.toUtc().millisecondsSinceEpoch !=
            observation.recordedAt.toUtc().millisecondsSinceEpoch) {
          throw const FormatException(
            'زمان ثبت مرجع مشاهده تأییدشده قابل تغییر نیست.',
          );
        }
        if (prior.authoritySeal != observation.authoritySeal) {
          throw const FormatException(
            'مهر مرجع مشاهده تأییدشده قابل تغییر نیست.',
          );
        }
      }
      final expectedBook = _stocktakeBookFromBackup(
        backup,
        observation: observation,
        workspaceId: workspaceId,
      );
      if (ZarExactDecimal.parse(observation.bookQuantity).toString() !=
          ZarExactDecimal.parse(expectedBook).toString()) {
        throw const FormatException(
          'مبنای دفتری مشاهده با حرکت‌های cutoff هم‌خوان نیست.',
        );
      }
    }
  }

  String _stocktakeBookFromBackup(
    Map<String, Object?> backup, {
    required ZarStocktakeObservation observation,
    required String workspaceId,
  }) {
    final events = <String, Map<String, String>>{};
    for (final raw
        in ((backup['events'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final event = Map<String, Object?>.from(raw);
      final id = '${event['event_id'] ?? event['eventId'] ?? ''}';
      if (id.isEmpty) continue;
      events[id] = {
        'status': '${event['sync_status'] ?? event['syncStatus'] ?? ''}',
        'key': '${event['idempotency_key'] ?? event['idempotencyKey'] ?? ''}',
        'workspace': '${event['workspace_id'] ?? event['workspaceId'] ?? ''}',
      };
    }
    final sealed = observation.captureBasisPresent
        ? ZarStocktakeCapture.parseCaptureBasis(observation.captureBasis)
        : null;
    final found = <String>{};
    var sum = ZarExactDecimal.parse('0');
    for (final raw
        in ((backup['movements'] as Map?)?['rows'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final movement = Map<String, Object?>.from(raw);
      final ws = '${movement['workspace_id'] ?? movement['workspaceId'] ?? ''}';
      if (ws.isEmpty) {
        throw const FormatException('هویت فضای کاری گردش فیزیکی ناقص است.');
      }
      if (ws != workspaceId) continue;
      final movementId =
          '${movement['movement_id'] ?? movement['movementId'] ?? ''}';
      if (movementId.trim().isEmpty) {
        throw const FormatException('هویت گردش فیزیکی cutoff ناقص است.');
      }
      final cashbox =
          '${movement['cashbox_id'] ?? movement['cashboxId'] ?? ''}';
      if (cashbox != observation.cashboxId) continue;
      final identity =
          '${movement['asset_identity_key'] ?? movement['assetIdentityKey'] ?? ''}';
      if (identity != observation.assetIdentityKey) continue;
      final ownership = '${movement['ownership'] ?? 'owned'}';
      if (ownership != observation.ownership.name) continue;
      final effectiveRaw =
          '${movement['effective_at'] ?? movement['effectiveAt'] ?? ''}';
      final effective = DateTime.tryParse(effectiveRaw)?.toUtc();
      if (effective == null) {
        throw const FormatException('زمان اثر حرکت cutoff ناقص است.');
      }
      if (effective.isAfter(observation.cutoffAt.toUtc())) continue;
      final eventId = '${movement['event_id'] ?? movement['eventId'] ?? ''}';
      if (eventId.isEmpty || !events.containsKey(eventId)) {
        throw const FormatException(
          'مبنای حرکت cutoff ناقص است؛ سابقه رویداد تأییدشده موجود نیست.',
        );
      }
      final event = events[eventId]!;
      if (event['workspace']!.isNotEmpty && event['workspace'] != workspaceId) {
        throw const FormatException(
          'رویداد مبنای حرکت متعلق به فضای کاری دیگری است.',
        );
      }
      final status = event['status']!;
      if (status != ZarAccountingLedgerStore.syncAcknowledged &&
          status != ZarAccountingLedgerStore.syncProvisional &&
          status != ZarAccountingLedgerStore.syncRejected &&
          status != ZarAccountingLedgerStore.syncConflict) {
        throw const FormatException(
          'وضعیت رویداد مبنای حرکت cutoff ناقص یا نامعتبر است.',
        );
      }
      final eventKey = event['key']!.trim();
      if (eventKey.isEmpty) {
        throw const FormatException('کلید رویداد مبنای حرکت cutoff ناقص است.');
      }
      if (sealed != null) {
        if (!sealed.contains(eventKey)) continue;
      } else if (observation.effectScope ==
          ZarAccountingEffectScope.confirmed.name) {
        if (status != ZarAccountingLedgerStore.syncAcknowledged) continue;
      } else if (status != ZarAccountingLedgerStore.syncAcknowledged &&
          status != ZarAccountingLedgerStore.syncProvisional) {
        continue;
      }
      sum = sum.add(
        ZarExactDecimal.parseSigned(
          ZarStocktakeCapture.requireExplicitQuantityDelta(
            '${movement['quantity_delta'] ?? movement['quantityDelta'] ?? ''}',
          ),
        ),
      );
      found.add(eventKey);
    }
    if (sealed != null) {
      for (final key in sealed) {
        if (!found.contains(key)) {
          throw const FormatException(
            'مبنای ثبت مشاهده با تاریخچه حرکت cutoff هم‌خوان نیست.',
          );
        }
      }
    }
    if (sum.unscaled.isNegative) {
      throw const FormatException('موجودی دفتری cutoff ناسازگار است.');
    }
    final identity = ZarStocktakeCapture.requireEligibleIdentity(
      observation.assetIdentityKey,
    );
    if (identity.isJewelryPiece || identity.isManufacturedPiece) {
      return sum.unscaled > BigInt.zero ? '1' : '0';
    }
    return sum.toString();
  }

  List<ZarStocktakeObservation> listStocktakeObservations(String workspaceId) {
    final rows = _db.select(
      'SELECT * FROM zar_acct_stocktake_observations WHERE workspace_id = ? ORDER BY recorded_at, observation_id',
      [workspaceId],
    );
    return [for (final row in rows) ZarStocktakeObservation.fromMap(row)];
  }

  ZarStocktakeObservation? loadStocktakeByIdempotency({
    required String workspaceId,
    required String idempotencyKey,
  }) {
    final rows = _db.select(
      '''
SELECT * FROM zar_acct_stocktake_observations
WHERE workspace_id = ? AND idempotency_key = ?
''',
      [workspaceId, idempotencyKey],
    );
    if (rows.isEmpty) return null;
    return ZarStocktakeObservation.fromMap(rows.first);
  }

  void persistStocktakeObservation(ZarStocktakeObservation row) {
    ZarStocktakeCapture.assertInternallyConsistent(row);
    final existing = loadStocktakeByIdempotency(
      workspaceId: row.workspaceId,
      idempotencyKey: row.idempotencyKey,
    );
    if (existing != null) {
      if (existing.payloadFingerprint == row.payloadFingerprint) {
        return;
      }
      throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
    }
    _insertStocktakeObservationRow(row);
  }

  void persistStocktakeObservationAndOutbox({
    required ZarStocktakeObservation row,
    required String outboxId,
    required Map<String, Object?> payload,
  }) {
    ZarStocktakeCapture.assertInternallyConsistent(row);
    _db.execute('BEGIN IMMEDIATE');
    try {
      persistStocktakeObservation(row);
      ensureStocktakeOutbox(row: row, outboxId: outboxId, payload: payload);
      _db.execute('COMMIT');
    } catch (e) {
      try {
        _db.execute('ROLLBACK');
      } on Object {
        // ignore
      }
      rethrow;
    }
  }

  void ensureStocktakeOutbox({
    required ZarStocktakeObservation row,
    required String outboxId,
    required Map<String, Object?> payload,
  }) {
    if (local == null) return;
    final existing = _db.select(
      'SELECT id, entity_type, entity_id, payload_json FROM zar_sync_outbox_entries WHERE id = ?',
      [outboxId],
    );
    if (existing.isNotEmpty) {
      final entityType = '${existing.first['entity_type'] ?? ''}';
      if (entityType != 'stocktake_observation') {
        throw const FormatException(
          'کلید صف انبارگردانی با کار مالی دیگری برخورد کرده است.',
        );
      }
      final entityId = '${existing.first['entity_id'] ?? ''}';
      if (entityId != row.observationId) {
        throw const FormatException(
          'هویت صف انبارگردانی با مشاهده هم‌خوان نیست.',
        );
      }
      Map<String, Object?> existingPayload;
      try {
        existingPayload = Map<String, Object?>.from(
          jsonDecode('${existing.first['payload_json'] ?? '{}'}') as Map,
        );
      } on Object {
        throw const FormatException('محتوای صف انبارگردانی نامعتبر است.');
      }
      final existingObservation = Map<String, Object?>.from(
        (existingPayload['observation'] as Map?) ?? const {},
      );
      final expected = Map<String, Object?>.from(
        (payload['observation'] as Map?) ?? dumpStocktakeServerPayload(row),
      );
      for (final field in [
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
        'idempotencyKey',
        'payloadFingerprint',
        'lineage',
        'effectScope',
      ]) {
        if ('${existingObservation[field] ?? ''}' !=
            '${expected[field] ?? ''}') {
          throw const FormatException(
            'محتوای صف انبارگردانی با مشاهده هم‌خوان نیست.',
          );
        }
      }
      if (jsonEncode(
            ZarStocktakeCapture.parseCaptureBasis(
              existingObservation['captureBasis'],
            ),
          ) !=
          jsonEncode(
            ZarStocktakeCapture.parseCaptureBasis(expected['captureBasis']),
          )) {
        throw const FormatException(
          'مبنای ثبت صف انبارگردانی با مشاهده هم‌خوان نیست.',
        );
      }
      return;
    }
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    _db.execute(
      '''
INSERT INTO zar_sync_outbox_entries (
  id, entity_type, entity_id, op, payload_json, base_revision,
  attempts, status, last_error, created_at_micros, updated_at_micros
) VALUES (?, ?, ?, ?, ?, ?, 0, ?, NULL, ?, ?)
''',
      [
        outboxId,
        'stocktake_observation',
        row.observationId,
        'observe',
        jsonEncode(payload),
        0,
        'pending',
        now,
        now,
      ],
    );
  }

  void _insertStocktakeObservationRow(ZarStocktakeObservation row) {
    _db.execute(
      '''
INSERT INTO zar_acct_stocktake_observations (
  observation_id, workspace_id, cashbox_id, asset_identity_key, unit, ownership,
  cutoff_at, book_quantity, observed_quantity, difference, reason, actor_id,
  permission, recorded_at, idempotency_key, payload_fingerprint, lineage,
  sync_status, effect_scope, capture_basis_json, authority_seal
) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
''',
      [
        row.observationId,
        row.workspaceId,
        row.cashboxId,
        row.assetIdentityKey,
        row.unit,
        row.ownership.name,
        row.cutoffAt.toUtc().toIso8601String(),
        row.bookQuantity,
        row.observedQuantity,
        row.difference,
        row.reason,
        row.actorId,
        row.permission,
        row.recordedAt.toUtc().toIso8601String(),
        row.idempotencyKey,
        row.payloadFingerprint,
        row.lineage,
        row.syncStatus,
        row.effectScope,
        jsonEncode(row.captureBasis),
        row.authoritySeal,
      ],
    );
  }

  void markStocktakeAcknowledged({
    required String workspaceId,
    required String idempotencyKey,
    DateTime? recordedAt,
    List<String>? captureBasis,
    String? authoritySeal,
  }) {
    final existing = loadStocktakeByIdempotency(
      workspaceId: workspaceId,
      idempotencyKey: idempotencyKey,
    );
    if (existing == null) {
      throw const FormatException('مشاهده انبارگردانی برای تأیید موجود نیست.');
    }
    final nextRecordedAt = (recordedAt ?? existing.recordedAt).toUtc();
    final nextBasis = captureBasis ?? existing.captureBasis;
    if (existing.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
      if (existing.recordedAt.toUtc().millisecondsSinceEpoch !=
          nextRecordedAt.millisecondsSinceEpoch) {
        throw const FormatException(
          'زمان ثبت مرجع مشاهده تأییدشده قابل تغییر نیست.',
        );
      }
      if (jsonEncode(existing.captureBasis) !=
          jsonEncode(ZarStocktakeCapture.parseCaptureBasis(nextBasis))) {
        throw const FormatException(
          'مبنای ثبت مشاهده تأییدشده قابل تغییر نیست.',
        );
      }
    }
    final seal = ZarStocktakeCapture.authoritySealFor(
      observationId: existing.observationId,
      payloadFingerprint: existing.payloadFingerprint,
      recordedAt: nextRecordedAt,
    );
    if (authoritySeal != null &&
        authoritySeal.trim().isNotEmpty &&
        authoritySeal != seal) {
      throw const FormatException(
        'مهر مرجع زمان ثبت مشاهده با محتوای تأییدشده هم‌خوان نیست.',
      );
    }
    if (existing.syncStatus == ZarAccountingLedgerStore.syncAcknowledged &&
        existing.authoritySeal == seal) {
      return;
    }
    _db.execute(
      '''
UPDATE zar_acct_stocktake_observations
SET sync_status = ?, recorded_at = ?, capture_basis_json = ?, authority_seal = ?
WHERE workspace_id = ? AND idempotency_key = ?
''',
      [
        ZarAccountingLedgerStore.syncAcknowledged,
        nextRecordedAt.toIso8601String(),
        jsonEncode(ZarStocktakeCapture.parseCaptureBasis(nextBasis)),
        seal,
        workspaceId,
        idempotencyKey,
      ],
    );
    final acknowledged = loadStocktakeByIdempotency(
      workspaceId: workspaceId,
      idempotencyKey: idempotencyKey,
    );
    if (acknowledged == null) {
      throw const FormatException('مشاهده انبارگردانی پس از تأیید موجود نیست.');
    }
    ZarStocktakeCapture.assertInternallyConsistent(acknowledged);
  }

  Map<String, Object?> dumpStocktakeServerPayload(
    ZarStocktakeObservation row,
  ) => {
    'observationId': row.observationId,
    'workspaceId': row.workspaceId,
    'cashboxId': row.cashboxId,
    'assetIdentityKey': row.assetIdentityKey,
    'unit': row.unit,
    'ownership': row.ownership.name,
    'cutoffAt': row.cutoffAt.toUtc().toIso8601String(),
    'bookQuantity': row.bookQuantity,
    'observedQuantity': row.observedQuantity,
    'difference': row.difference,
    'reason': row.reason,
    'actorId': row.actorId,
    'permission': row.permission,
    'recordedAt': row.recordedAt.toUtc().toIso8601String(),
    'idempotencyKey': row.idempotencyKey,
    'payloadFingerprint': row.payloadFingerprint,
    'lineage': row.lineage,
    'effectScope': row.effectScope,
    'captureBasis': row.captureBasis,
    'syncStatus': row.syncStatus,
    if (row.authoritySeal.trim().isNotEmpty) 'authoritySeal': row.authoritySeal,
  };

  void _assertPersistedTx16Integrity({
    required String workspaceId,
    required String eventId,
    ZarSettlementEconomicType? expectedType,
  }) {
    _assertRawTx16CanonicalIdentity(workspaceId: workspaceId);
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    hydrateInto(store);
    final event = store.events[eventId];
    if (event == null) {
      throw const FormatException(
        'رویداد تبدیل ذخیره‌شده برای بازپخش موجود نیست.',
      );
    }
    if (expectedType != null && event.economicType != expectedType) {
      throw const FormatException(
        'طبقه‌بندی ذخیره‌شده تبدیل ارز با محتوای رویداد هم‌خوان نیست.',
      );
    }
    ZarTx16Conversion.requirePersistedIntegrity(store, event);
  }

  void _assertDurableTx16Lineage(String workspaceId) {
    if (!_workspaceHasTx16Lineage(workspaceId)) return;
    _assertRawTx16CanonicalIdentity(workspaceId: workspaceId);
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    hydrateInto(store);
    ZarTx16Conversion.assertSnapshotIntegrity(store);
  }

  bool _workspaceHasTx16Lineage(String workspaceId) {
    final events = _db.select(
      'SELECT economic_type, payload_json FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in events) {
      if (ZarTx16Conversion.isTypeName('${row['economic_type'] ?? ''}')) {
        return true;
      }
      final raw = row['payload_json'];
      if (raw == null || '$raw'.trim().isEmpty) continue;
      final payload = raw is Map
          ? Map<String, Object?>.from(raw)
          : Map<String, Object?>.from(jsonDecode('$raw') as Map);
      if (ZarTx16Conversion.looksLikeConversionPayload(payload)) return true;
    }
    final journals = _db.select(
      'SELECT document_number FROM zar_acct_journals WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in journals) {
      if (ZarTx16Conversion.looksLikeConversionJournal(
        '${row['document_number'] ?? ''}',
      )) {
        return true;
      }
    }
    return false;
  }

  void _assertRawTx16CanonicalIdentity({required String workspaceId}) {
    if (!_workspaceHasTx16Lineage(workspaceId)) return;
    final events = _db.select(
      'SELECT event_id, economic_type, payload_json FROM zar_acct_events WHERE workspace_id = ?',
      [workspaceId],
    );
    final tx16Ids = <String>{};
    for (final row in events) {
      final raw = row['payload_json'];
      final payload = raw == null || '$raw'.trim().isEmpty
          ? <String, Object?>{}
          : (raw is Map
                ? Map<String, Object?>.from(raw)
                : Map<String, Object?>.from(jsonDecode('$raw') as Map));
      final typeName = '${row['economic_type'] ?? ''}';
      if (!ZarTx16Conversion.isTypeName(typeName) &&
          !ZarTx16Conversion.looksLikeConversionPayload(payload)) {
        continue;
      }
      tx16Ids.add('${row['event_id']}');
      final key = '${payload['assetIdentityKey'] ?? ''}';
      if (key.isNotEmpty) {
        ZarTx16Conversion.requireCanonicalFxKey(key);
      }
    }
    if (tx16Ids.isEmpty) return;
    final moves = _db.select(
      'SELECT event_id, asset_identity_key FROM zar_acct_movements WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in moves) {
      if (!tx16Ids.contains('${row['event_id']}')) continue;
      final key = '${row['asset_identity_key'] ?? ''}';
      if (key == 'currency:TOMAN') continue;
      ZarTx16Conversion.requireCanonicalFxKey(key);
    }
    final layers = _db.select(
      'SELECT payload_json FROM zar_acct_cost_basis WHERE workspace_id = ?',
      [workspaceId],
    );
    for (final row in layers) {
      final raw = row['payload_json'];
      if (raw == null) continue;
      final payload = raw is Map
          ? Map<String, Object?>.from(raw)
          : Map<String, Object?>.from(jsonDecode('$raw') as Map);
      final key = '${payload['assetIdentityKey'] ?? ''}';
      if (key.startsWith('currency:') && key != 'currency:TOMAN') {
        ZarTx16Conversion.requireCanonicalFxKey(key);
      }
    }
  }

  void _assertTx16SnapshotIntegrity(
    Map<String, Object?> backup, {
    required String workspaceId,
  }) {
    var hasTx16 = false;
    for (final r in _backupRows(backup, 'events')) {
      final type = '${r['economic_type'] ?? r['economicType'] ?? ''}';
      final payloadRaw = r['payload_json'] ?? r['payloadJson'] ?? r['payload'];
      final payload = payloadRaw is Map
          ? Map<String, Object?>.from(payloadRaw)
          : (payloadRaw == null || '$payloadRaw'.trim().isEmpty
                ? <String, Object?>{}
                : Map<String, Object?>.from(jsonDecode('$payloadRaw') as Map));
      if (ZarTx16Conversion.isTypeName(type) ||
          ZarTx16Conversion.looksLikeConversionPayload(payload)) {
        hasTx16 = true;
        final key = '${payload['assetIdentityKey'] ?? ''}';
        if (key.isNotEmpty) {
          ZarTx16Conversion.requireCanonicalFxKey(key);
        }
      }
    }
    if (!hasTx16) {
      for (final r in _backupRows(backup, 'journals')) {
        final doc =
            '${r['document_number'] ?? r['documentNumber'] ?? ''}';
        if (ZarTx16Conversion.looksLikeConversionJournal(doc)) {
          hasTx16 = true;
          break;
        }
      }
    }
    if (!hasTx16) return;
    for (final r in _backupRows(backup, 'movements')) {
      final key =
          '${r['asset_identity_key'] ?? r['assetIdentityKey'] ?? r['assetIdentity'] ?? ''}';
      if (key.startsWith('currency:') && key != 'currency:TOMAN') {
        ZarTx16Conversion.requireCanonicalFxKey(key);
      }
    }
    for (final r in _backupRows(backup, 'costBasis')) {
      final payloadRaw = r['payload_json'] ?? r['payloadJson'] ?? r;
      final payload = payloadRaw is Map
          ? Map<String, Object?>.from(payloadRaw)
          : (payloadRaw is String
                ? Map<String, Object?>.from(jsonDecode(payloadRaw) as Map)
                : Map<String, Object?>.from(r));
      final key = '${payload['assetIdentityKey'] ?? r['asset_identity_key'] ?? ''}';
      if (key.startsWith('currency:') && key != 'currency:TOMAN') {
        ZarTx16Conversion.requireCanonicalFxKey(key);
      }
    }
    final store = ZarAccountingLedgerStore(workspaceId: workspaceId);
    _hydrateBackupMapsIntoStore(store, backup);
    ZarTx16Conversion.assertSnapshotIntegrity(store);
  }

  List<Map<String, Object?>> _backupRows(Map<String, Object?> backup, String key) {
    final block = backup[key];
    if (block is Map && block['rows'] is List) {
      return [
        for (final raw in block['rows'] as List)
          if (raw is Map) Map<String, Object?>.from(raw),
      ];
    }
    if (block is List) {
      return [
        for (final raw in block)
          if (raw is Map) Map<String, Object?>.from(raw),
      ];
    }
    return const [];
  }

  int _asIntFlag(Object? raw) {
    if (raw == true || raw == 1 || raw == '1') return 1;
    return 0;
  }

  void _hydrateBackupMapsIntoStore(
    ZarAccountingLedgerStore store,
    Map<String, Object?> backup,
  ) {
    final ws = store.workspaceId;
    for (final r in _backupRows(backup, 'accounts')) {
      final accountId = '${r['account_id'] ?? r['accountId'] ?? ''}';
      if (accountId.isEmpty) continue;
      store.accounts[accountId] = ZarAccount(
        accountId: accountId,
        workspaceId: '${r['workspace_id'] ?? r['workspaceId'] ?? ws}',
        code: '${r['code'] ?? accountId}',
        name: '${r['name'] ?? accountId}',
        accountType: ZarAccountType.values.byName(
          '${r['account_type'] ?? r['accountType'] ?? 'asset'}',
        ),
        normalBalance: ZarNormalBalance.values.byName(
          '${r['normal_balance'] ?? r['normalBalance'] ?? 'debit'}',
        ),
        parentAccountId: r['parent_account_id'] as String? ??
            r['parentAccountId'] as String?,
        controlAccount: _asIntFlag(r['control_account'] ?? r['controlAccount']) ==
            1,
        systemRole: r['system_role'] as String? ?? r['systemRole'] as String?,
        postingAllowed:
            _asIntFlag(r['posting_allowed'] ?? r['postingAllowed'] ?? 1) == 1 ||
            r['posting_allowed'] == null && r['postingAllowed'] == null,
        active: _asIntFlag(r['active'] ?? 1) == 1 || r['active'] == null,
      );
    }
    for (final r in _backupRows(backup, 'events')) {
      final eventId = '${r['event_id'] ?? r['eventId'] ?? ''}';
      if (eventId.isEmpty) continue;
      final event = ZarAccountingEvent(
        eventId: eventId,
        workspaceId: '${r['workspace_id'] ?? r['workspaceId'] ?? ws}',
        idempotencyKey: '${r['idempotency_key'] ?? r['idempotencyKey'] ?? eventId}',
        payloadFingerprint:
            '${r['payload_fingerprint'] ?? r['payloadFingerprint'] ?? ''}',
        economicType: ZarSettlementEconomicType.values.byName(
          '${r['economic_type'] ?? r['economicType'] ?? ''}',
        ),
        effectiveAt: DateTime.parse(
          '${r['effective_at'] ?? r['effectiveAt']}',
        ).toUtc(),
        createdAt: DateTime.parse(
          '${r['created_at'] ?? r['createdAt'] ?? r['effective_at'] ?? r['effectiveAt']}',
        ).toUtc(),
        actorId: '${r['actor_id'] ?? r['actorId'] ?? 'unknown'}',
      );
      store.events[event.eventId] = event;
      final payloadRaw = r['payload_json'] ?? r['payloadJson'] ?? r['payload'];
      final payload = payloadRaw is Map
          ? Map<String, Object?>.from(payloadRaw)
          : Map<String, Object?>.from(
              jsonDecode('${payloadRaw ?? '{}'}') as Map,
            );
      store.rememberEventPayloadAuthority(event.eventId, payload);
      store.eventSyncStatus[event.eventId] =
          '${r['sync_status'] ?? r['syncStatus'] ?? ZarAccountingLedgerStore.syncAcknowledged}';
    }
    final linesByJournal = <String, List<ZarJournalLine>>{};
    for (final r in _backupRows(backup, 'lines')) {
      final jid = '${r['journal_id'] ?? r['journalId'] ?? ''}';
      if (jid.isEmpty) continue;
      linesByJournal.putIfAbsent(jid, () => []).add(
        ZarJournalLine(
          lineId: '${r['line_id'] ?? r['lineId'] ?? jid}',
          accountId: '${r['account_id'] ?? r['accountId'] ?? ''}',
          debitToman: BigInt.parse('${r['debit_toman'] ?? r['debitToman'] ?? 0}'),
          creditToman: BigInt.parse(
            '${r['credit_toman'] ?? r['creditToman'] ?? 0}',
          ),
          personId: r['person_id'] as String? ?? r['personId'] as String?,
          cashboxId: r['cashbox_id'] as String? ?? r['cashboxId'] as String?,
        ),
      );
    }
    for (final r in _backupRows(backup, 'journals')) {
      final jid = '${r['journal_id'] ?? r['journalId'] ?? ''}';
      final lines = linesByJournal[jid] ?? const <ZarJournalLine>[];
      if (jid.isEmpty || lines.isEmpty) continue;
      store.journals[jid] = ZarJournalEntry(
        journalId: jid,
        workspaceId: '${r['workspace_id'] ?? r['workspaceId'] ?? ws}',
        eventId: '${r['event_id'] ?? r['eventId'] ?? ''}',
        documentNumber: '${r['document_number'] ?? r['documentNumber'] ?? jid}',
        effectiveAt: DateTime.parse(
          '${r['effective_at'] ?? r['effectiveAt']}',
        ).toUtc(),
        createdAt: DateTime.parse(
          '${r['created_at'] ?? r['createdAt'] ?? r['effective_at'] ?? r['effectiveAt']}',
        ).toUtc(),
        periodId: '${r['period_id'] ?? r['periodId'] ?? 'period-open'}',
        status: ZarJournalStatus.values.byName(
          '${r['status'] ?? 'posted'}',
        ),
        policyVersion: '${r['policy_version'] ?? r['policyVersion'] ?? '1'}',
        actorId: '${r['actor_id'] ?? r['actorId'] ?? 'unknown'}',
        lines: List<ZarJournalLine>.unmodifiable(lines),
      );
    }
    for (final r in _backupRows(backup, 'obligations')) {
      final payloadRaw = r['payload_json'] ?? r['payloadJson'] ?? r['data'];
      final payload = payloadRaw == null
          ? <String, Object?>{}
          : (payloadRaw is Map
                ? Map<String, Object?>.from(payloadRaw)
                : Map<String, Object?>.from(
                    jsonDecode('$payloadRaw') as Map,
                  ));
      final map = <String, Object?>{
        ...r,
        ...payload,
        'obligationId':
            payload['obligationId'] ?? r['obligation_id'] ?? r['obligationId'],
        'workspaceId':
            payload['workspaceId'] ?? r['workspace_id'] ?? r['workspaceId'] ?? ws,
        'eventId': payload['eventId'] ?? r['event_id'] ?? r['eventId'],
        'personId': payload['personId'] ?? r['person_id'] ?? r['personId'],
        'direction': payload['direction'] ?? r['direction'],
        'assetIdentity': payload['assetIdentity'] ??
            payload['assetIdentityKey'] ??
            r['asset_identity_key'] ??
            r['assetIdentityKey'] ??
            r['assetIdentity'],
        'originalQuantity': payload['originalQuantity'] ??
            r['original_quantity'] ??
            r['opened_quantity'] ??
            r['originalQuantity'],
        'remainingQuantity': payload['remainingQuantity'] ??
            r['remaining_quantity'] ??
            r['remainingQuantity'],
        'openedAt': payload['openedAt'] ?? r['opened_at'] ?? r['openedAt'],
        'unitLabel': payload['unitLabel'] ?? r['unit_label'] ?? r['unitLabel'] ?? 'unit',
      };
      if ('${map['obligationId'] ?? ''}'.trim().isEmpty) continue;
      final obligation = ZarTradeObligation.fromMap(map);
      store.obligations[obligation.obligationId] = obligation;
    }
    for (final r in _backupRows(backup, 'fulfilments')) {
      final payloadRaw = r['payload_json'] ?? r['payloadJson'] ?? r['data'];
      final payload = payloadRaw == null
          ? <String, Object?>{}
          : (payloadRaw is Map
                ? Map<String, Object?>.from(payloadRaw)
                : Map<String, Object?>.from(jsonDecode('$payloadRaw') as Map));
      store.obligationFulfilments.add(
        ZarObligationFulfilment(
          fulfilmentId: '${r['fulfilment_id'] ?? r['fulfilmentId'] ?? ''}',
          obligationId: '${r['obligation_id'] ?? r['obligationId'] ?? ''}',
          workspaceId: '${r['workspace_id'] ?? r['workspaceId'] ?? ws}',
          eventId: '${r['event_id'] ?? r['eventId'] ?? ''}',
          quantity: '${r['quantity'] ?? payload['quantity'] ?? ''}',
          at: DateTime.parse('${r['at'] ?? r['effectiveAt'] ?? payload['at']}').toUtc(),
          before: '${payload['before'] ?? r['before'] ?? ''}'.trim().isEmpty
              ? null
              : '${payload['before'] ?? r['before']}',
          after: '${payload['after'] ?? r['after'] ?? ''}'.trim().isEmpty
              ? null
              : '${payload['after'] ?? r['after']}',
        ),
      );
    }
    for (final r in _backupRows(backup, 'movements')) {
      final movementId = '${r['movement_id'] ?? r['movementId'] ?? ''}';
      if (movementId.isEmpty) continue;
      store.movements[movementId] = ZarPhysicalAssetMovement(
        movementId: movementId,
        workspaceId: '${r['workspace_id'] ?? r['workspaceId'] ?? ws}',
        eventId: '${r['event_id'] ?? r['eventId'] ?? ''}',
        cashboxId: '${r['cashbox_id'] ?? r['cashboxId'] ?? ''}',
        assetIdentity: ZarAssetIdentity.parse(
          '${r['asset_identity_key'] ?? r['assetIdentityKey'] ?? r['assetIdentity']}',
        ),
        quantityDelta: '${r['quantity_delta'] ?? r['quantityDelta'] ?? '0'}',
        ownership: ZarOwnershipKind.values.byName(
          '${r['ownership'] ?? 'owned'}',
        ),
        effectiveAt: DateTime.parse(
          '${r['effective_at'] ?? r['effectiveAt']}',
        ).toUtc(),
      );
    }
  }
}

/// Internal restore/pull integrity loader. Not a user-facing catalog read
/// and not an expansion of seed or production access.
class _ZarTx14IntegrityAuthority implements ZarManufacturedPurchaseAuthority {
  _ZarTx14IntegrityAuthority(this.db);

  final ZarAccountingSqlite db;

  @override
  ({
    ZarManufacturedPieceRecord catalogPiece,
    ZarManufacturedPricingSnapshot pricingSnapshot,
  })
  resolveAuthoritativeBinding({
    required String workspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
    required ZarUserPermissionSnapshot trustedPermissions,
    Map<String, Object?>? callerCatalogPiece,
    Map<String, Object?>? callerPricingSnapshot,
  }) {
    return db._resolveTx14IntegrityBinding(
      workspaceId: workspaceId,
      identityKey: identityKey,
      pricingSnapshotId: pricingSnapshotId,
    );
  }
}

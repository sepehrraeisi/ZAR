import '../data/local/zar_accounting_sqlite.dart';
import '../data/zar_domain_backup_codec.dart';
import '../data/zar_domain_repository.dart';
import 'zar_cash_journal_csv.dart';
import 'zar_deals_list_csv.dart';
import 'zar_people_balance_csv.dart';
import 'zar_people_list_csv.dart';
import 'zar_phase_a2_store.dart';
import 'zar_settlements_list_csv.dart';

class ZarBackupPreview {
  const ZarBackupPreview(this.bundle);

  final ZarDomainBackupBundle bundle;

  int get peopleCount => bundle.people.length;
  int get archivedPeopleCount =>
      bundle.people.where((person) => person.archived).length;
  int get dealCount => bundle.deals.length;
  int get settlementCount => bundle.settlements.length;
  int get currencyTypeCount => bundle.currencyTypes.length;
  int get settlementReminderCount => bundle.settlements
      .where((settlement) => !settlement.reminderPlan.isEmpty)
      .length;
  int get reminderRuleCount => bundle.settlements.fold(
    0,
    (sum, settlement) => sum + settlement.reminderPlan.rules.length,
  );
  bool get accountingComplete => bundle.accountingComplete;
  String? get compatibilityNote => bundle.compatibilityNote;
  int get pendingOutboxCount {
    final ops = bundle.accounting?['ops'];
    if (ops is! Map) return 0;
    final rows = ops['syncOutbox'];
    if (rows is! List) return 0;
    var n = 0;
    for (final raw in rows) {
      if (raw is! Map) continue;
      if ((raw['status'] as String?) == 'pending') n += 1;
    }
    return n;
  }
}

class ZarRestoreReminderException implements Exception {
  const ZarRestoreReminderException(this.cause);
  final Object cause;
}

class ZarBackupManager {
  ZarBackupManager({
    required ZarDomainRepository repository,
    required ZarPhaseA2Store store,
    required String businessId,
    required Future<void> Function() reconcileRemindersAfterRestore,
    ZarDomainBackupCodec codec = const ZarDomainBackupCodec(),
    DateTime Function()? clock,
    ZarAccountingSqlite? accountingDb,
    ZarAccountingSqlite? Function()? accountingDbProvider,
    bool requireAccountingComplete = false,
    bool requireOwnerConfirmation = false,
    Future<ZarDomainSnapshot> Function()? loadLocalSnapshotForBackup,
    Map<String, Object?> Function()? loadUiPreferences,
    void Function()? onAccountingRestored,
  }) : _repository = repository,
       _store = store,
       _businessId = businessId,
       _reconcileRemindersAfterRestore = reconcileRemindersAfterRestore,
       _codec = codec,
       _clock = clock ?? DateTime.now,
       _accountingDb = accountingDb,
       _accountingDbProvider = accountingDbProvider,
       _requireAccountingComplete = requireAccountingComplete,
       _requireOwnerConfirmation = requireOwnerConfirmation,
       _loadLocalSnapshotForBackup = loadLocalSnapshotForBackup,
       _loadUiPreferences = loadUiPreferences,
       _onAccountingRestored = onAccountingRestored;

  final ZarDomainRepository _repository;
  final ZarPhaseA2Store _store;
  final String _businessId;
  final Future<void> Function() _reconcileRemindersAfterRestore;
  final ZarDomainBackupCodec _codec;
  final DateTime Function() _clock;
  final ZarAccountingSqlite? _accountingDb;
  final ZarAccountingSqlite? Function()? _accountingDbProvider;
  final bool _requireAccountingComplete;
  /// When true, even a complete v11 accounting file cannot restore without
  /// a non-empty owner confirmation secret (UI re-auth). Format ≠ authority.
  final bool _requireOwnerConfirmation;
  final Future<ZarDomainSnapshot> Function()? _loadLocalSnapshotForBackup;
  final Map<String, Object?> Function()? _loadUiPreferences;
  final void Function()? _onAccountingRestored;

  ZarAccountingSqlite? get _liveAccountingDb =>
      _accountingDbProvider?.call() ?? _accountingDb;

  Future<String> createJson() async {
    // Prefer local mirror so pending outbox is not drained before export.
    final localLoader = _loadLocalSnapshotForBackup;
    final snapshot = localLoader != null
        ? await localLoader()
        : await _repository.loadCompleteSnapshot();

    Map<String, Object?>? accounting;
    var accountingComplete = false;
    String? compatibilityNote;
    final db = _liveAccountingDb;
    if (db != null) {
      accounting = ZarDomainBackupCodec.scrubSecrets(
        db.exportBackup(_businessId, includeUserPrefs: true),
      );
      try {
        ZarDomainBackupCodec.validateAccountingBlock(
          accounting,
          businessId: _businessId,
        );
        accountingComplete = true;
      } on FormatException catch (error) {
        compatibilityNote = error.message;
        accountingComplete = false;
      }
    } else {
      compatibilityNote =
          'Accounting SQLite unavailable; exported ops-domain fields only.';
    }

    return _codec.encodeJson(
      ZarDomainBackupBundle(
        businessId: _businessId,
        generatedAt: _clock().toUtc(),
        people: snapshot.people,
        deals: snapshot.deals,
        settlements: snapshot.settlements,
        coinTypes: snapshot.coinTypes,
        currencyTypes: snapshot.currencyTypes,
        cashboxes: snapshot.cashboxes,
        periods: snapshot.periods,
        paymentAllocations: snapshot.paymentAllocations,
        cashEntries: snapshot.cashEntries,
        accounting: accounting,
        uiPreferences: ZarDomainBackupCodec.scrubSecrets(
          Map<String, Object?>.from(_loadUiPreferences?.call() ?? const {}),
        ),
        accountingComplete: accountingComplete,
        compatibilityNote: compatibilityNote,
      ),
    );
  }

  ZarBackupPreview preview(String json) {
    final bundle = _codec.decodeJson(json);
    if (bundle.businessId != _businessId) {
      throw const FormatException('Backup belongs to a different business.');
    }
    if (_requireAccountingComplete && !bundle.accountingComplete) {
      throw FormatException(
        bundle.compatibilityNote ??
            'This backup is not a complete accounting backup.',
      );
    }
    return ZarBackupPreview(bundle);
  }

  /// Report-only UTF-8 BOM CSV of operational people balances (not a restore path).
  String createPeopleBalanceCsv() => const ZarPeopleBalanceCsv().build(
        people: _store.domainPeople,
        balanceOf: (person) => _store.balanceFor(person.id),
      );

  /// Report-only UTF-8 BOM CSV of active people (directory list).
  String createPeopleListCsv() =>
      const ZarPeopleListCsv().build(people: _store.domainPeople);

  /// Report-only UTF-8 BOM CSV of deals (long list).
  String createDealsListCsv() => const ZarDealsListCsv().build(
        deals: _store.deals,
        personName: _store.personName,
      );

  /// Report-only UTF-8 BOM CSV of settlements/commitments (long list).
  String createSettlementsListCsv() => const ZarSettlementsListCsv().build(
        settlements: _store.settlements,
        personName: _store.personName,
      );

  /// Report-only UTF-8 BOM CSV of cash journal entries (long list).
  String createCashJournalCsv() {
    final names = {
      for (final box in _store.cashboxes) box.id: box.name,
    };
    return const ZarCashJournalCsv().build(
      entries: _store.cashEntries,
      cashboxName: (id) => names[id] ?? '',
    );
  }

  Future<void> restore(
    ZarBackupPreview preview, {
    String? confirmationSecret,
  }) async {
    final bundle = preview.bundle;
    if (_requireAccountingComplete && !bundle.accountingComplete) {
      throw FormatException(
        bundle.compatibilityNote ??
            'Refusing restore: backup is not accounting-complete.',
      );
    }

    final db = _liveAccountingDb;
    final accounting = bundle.accounting;
    if (bundle.accountingComplete && db != null && accounting != null) {
      if (_requireOwnerConfirmation &&
          (confirmationSecret == null || confirmationSecret.trim().isEmpty)) {
        throw const ZarCloudRestoreException.reauthenticationRequired();
      }
      // Decode already validated; restoreBackup wraps BEGIN/COMMIT/ROLLBACK so
      // a mid-restore failure leaves the previous DB state intact.
      final fileWs = (accounting['workspaceId'] as String?)?.trim() ?? '';
      if (fileWs != _businessId) {
        throw const FormatException(
          'Backup accounting workspace does not match the active workspace.',
        );
      }
      db.restoreBackup(
        accounting,
        targetWorkspaceId: _businessId,
        restoreUserPrefs: true,
      );
      _onAccountingRestored?.call();
      await _store.refresh();
      try {
        await _reconcileRemindersAfterRestore();
      } catch (error) {
        throw ZarRestoreReminderException(error);
      }
      return;
    }

    await _repository.replaceCompleteSnapshot(
      ZarDomainSnapshot(
        people: bundle.people,
        deals: bundle.deals,
        settlements: bundle.settlements,
        coinTypes: bundle.coinTypes,
        currencyTypes: bundle.currencyTypes,
        paymentAllocations: bundle.paymentAllocations,
        cashEntries: bundle.cashEntries,
      ),
      confirmationSecret: confirmationSecret,
    );
    await _store.refresh();
    try {
      await _reconcileRemindersAfterRestore();
    } catch (error) {
      throw ZarRestoreReminderException(error);
    }
  }
}

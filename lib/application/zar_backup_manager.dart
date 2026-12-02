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
  }) : _repository = repository,
       _store = store,
       _businessId = businessId,
       _reconcileRemindersAfterRestore = reconcileRemindersAfterRestore,
       _codec = codec,
       _clock = clock ?? DateTime.now;

  final ZarDomainRepository _repository;
  final ZarPhaseA2Store _store;
  final String _businessId;
  final Future<void> Function() _reconcileRemindersAfterRestore;
  final ZarDomainBackupCodec _codec;
  final DateTime Function() _clock;

  Future<String> createJson() async {
    final snapshot = await _repository.loadCompleteSnapshot();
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
      ),
    );
  }

  ZarBackupPreview preview(String json) {
    final bundle = _codec.decodeJson(json);
    if (bundle.businessId != _businessId) {
      throw const FormatException('Backup belongs to a different business.');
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

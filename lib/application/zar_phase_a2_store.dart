import '../app_core.dart';
import 'package:flutter/foundation.dart';
import '../data/zar_domain_repository.dart';
import '../domain/zar_domain_models.dart';
import '../domain/zar_reminder_plan.dart';
import 'zar_legacy_presentation_bridge.dart';
import 'customer_position_projector.dart';
import '../domain/zar_payment_allocation.dart';
import 'customer_operational_balance_projector.dart';
import '../domain/zar_cash_entry.dart';
import '../domain/zar_cashbox.dart';
import '../features/theme/zar_brand.dart';

/// Repository-backed presentation store for the current Phase A.2 widgets.
///
/// Typed domain entities are the sole owned business state. The current widgets
/// still consume `AppPerson` / `AppRecord`, so those values are derived at the
/// presentation boundary rather than retained as a second mutable state graph.
class ZarPhaseA2Store extends ChangeNotifier {
  ZarPhaseA2Store({
    required ZarDomainRepository repository,
    required ZarLegacyPresentationBridge bridge,
    DateTime Function()? clock,
  }) : _repository = repository,
       _bridge = bridge,
       _clock = clock ?? DateTime.now;

  final ZarDomainRepository _repository;
  final ZarLegacyPresentationBridge _bridge;
  final DateTime Function() _clock;

  final Map<String, ZarPerson> _domainPeople = {};
  final Map<String, ZarSettlement> _domainSettlements = {};
  final Map<String, ZarDeal> _domainDeals = {};

  bool _loading = false;
  Object? _lastError;

  bool get loading => _loading;
  Object? get lastError => _lastError;
  /// Authenticated (or local preview) actor stamped onto new domain rows.
  String get actorId => _bridge.userId;

  ZarDeviceRef? get deviceRef => _bridge.deviceRef;
  List<ZarPerson> get domainPeople => List.unmodifiable(_domainPeople.values);
  List<ZarSettlement> get settlements =>
      List.unmodifiable(_domainSettlements.values);
  List<ZarDeal> get deals => List.unmodifiable(_domainDeals.values);
  List<ZarCoinType> _coinTypes = const [];
  List<ZarCurrencyType> _currencyTypes = const [];
  List<ZarCashbox> _cashboxes = const [];
  List<ZarPaymentAllocation> _allocations = const [];
  List<ZarCashEntry> _cashEntries = const [];
  String? _workspaceDisplayName;
  List<ZarCashEntry> get cashEntries => List.unmodifiable(_cashEntries);
  String? get workspaceDisplayName => _workspaceDisplayName;
  bool get supportsCash => _repository is ZarCashRepository;

  void setWorkspaceDisplayName(String? name) {
    final trimmed = (name ?? '').trim();
    final next = trimmed.isEmpty ? null : trimmed;
    if (_workspaceDisplayName == next) return;
    _workspaceDisplayName = next;
    zarSetActiveShopName(next);
    notifyListeners();
  }

  Future<void> appendCashEntry(ZarCashEntry entry) async {
    final repository = _repository;
    if (repository is! ZarCashRepository) throw UnsupportedError('Cash journal unavailable.');
    await (repository as ZarCashRepository).appendCashEntry(entry);
    // A successful append is committed. Do not report it as a failed write if a
    // subsequent network refresh fails (which would invite duplicate retries).
    if (!_cashEntries.any((e) => e.id == entry.id)) _cashEntries = [..._cashEntries, entry];
    notifyListeners();
  }

  Future<void> transferCashBetweenCashboxes({
    required ZarCashEntry out,
    required ZarCashEntry inEntry,
  }) async {
    final repository = _repository;
    if (repository is! ZarCashRepository) {
      throw UnsupportedError('Cash journal unavailable.');
    }
    await (repository as ZarCashRepository).transferCashBetweenCashboxes(
      out: out,
      inEntry: inEntry,
    );
    final next = [..._cashEntries];
    for (final entry in [out, inEntry]) {
      if (!next.any((e) => e.id == entry.id)) next.add(entry);
    }
    _cashEntries = next;
    notifyListeners();
  }

  Future<void> saveCashSettlement(ZarSettlement settlement) async {
    await _repository.saveSettlement(settlement, auditAction: 'cash_movement');
    _domainSettlements[settlement.id] = settlement;
    notifyListeners();
  }
  List<ZarPaymentAllocation> get paymentAllocations =>
      List.unmodifiable(_allocations);

  ZarCustomerOperationalBalance balanceFor(String personId) =>
      const ZarCustomerOperationalBalanceProjector().project(
        personId: personId,
        deals: deals,
        settlements: settlements,
        allocations: _allocations,
      );

  ZarCustomerLedgerProjection ledgerFor(String personId, {DateTime? asOf}) =>
      const ZarCustomerLedgerProjector().project(
        personId: personId,
        deals: deals,
        settlements: settlements,
        asOf: asOf,
        allocations: _allocations,
        // Same live model as person buckets (open FX/standalone TOMAN included).
        includeOpenObligations: true,
      );

  Future<void> savePaymentAllocations(
    String sourceId,
    List<ZarPaymentAllocation> rows,
  ) async {
    final repository = _repository;
    if (repository is! ZarPaymentAllocationRepository) {
      throw UnsupportedError('Explicit allocations require local storage.');
    }
    await (repository as ZarPaymentAllocationRepository).savePaymentAllocations(
      sourceId,
      rows,
    );
    await refresh();
  }

  List<ZarCoinType> get coinTypes => List.unmodifiable(_coinTypes);
  List<ZarCurrencyType> get currencyTypes => List.unmodifiable(_currencyTypes);
  List<ZarCashbox> get cashboxes => List.unmodifiable(_cashboxes);

  List<AppPerson> get people =>
      List.unmodifiable(_domainPeople.values.map(_bridge.personToUi));
  List<AppRecord> get records {
    final result = <AppRecord>[
      ..._domainSettlements.values.map(_bridge.settlementToUi),
      ..._domainDeals.values.map(_bridge.dealToUi),
    ]..sort(_compareRecordDescending);
    return List.unmodifiable(result);
  }

  List<AppPerson> get activePeople => _domainPeople.values
      .where((item) => !item.archived)
      .map(_bridge.personToUi)
      .toList(growable: false);
  List<AppPerson> get archivedPeople => _domainPeople.values
      .where((item) => item.archived)
      .map(_bridge.personToUi)
      .toList(growable: false);

  Future<void> refresh() async {
    _loading = true;
    _lastError = null;
    try {
      // Operational totals must never be truncated to the latest 500 records.
      final snapshot = await _repository.loadCompleteSnapshot();
      final settlements = snapshot.settlements;
      final deals = snapshot.deals;
      final coinTypes = snapshot.coinTypes;
      final currencyTypes = snapshot.currencyTypes;

      _domainPeople
        ..clear()
        ..addEntries(snapshot.people.map((item) => MapEntry(item.id, item)));
      _domainSettlements
        ..clear()
        ..addEntries(settlements.map((item) => MapEntry(item.id, item)));
      _domainDeals
        ..clear()
        ..addEntries(deals.map((item) => MapEntry(item.id, item)));
      _coinTypes = coinTypes;
      _currencyTypes = currencyTypes.isEmpty
          ? zarInitialCurrencyTypes()
          : currencyTypes;
      _cashboxes = snapshot.cashboxes.isEmpty
          ? zarInitialCashboxes()
          : snapshot.cashboxes;
      _allocations = snapshot.paymentAllocations;
      _cashEntries = snapshot.cashEntries;
      final display = (snapshot.workspaceDisplayName ?? '').trim();
      // Snapshot may omit displayName on older/partial hooks — keep the last
      // known edited shop name instead of falling back to «فروشگاه من».
      if (display.isNotEmpty) {
        _workspaceDisplayName = display;
        zarSetActiveShopName(display);
      } else if (_workspaceDisplayName != null) {
        zarSetActiveShopName(_workspaceDisplayName);
      } else {
        zarSetActiveShopName(null);
      }
      notifyListeners();
    } catch (error) {
      _lastError = error;
      // The store's error state changed; listeners must see it even when the
      // caller rethrows and shows its own error UI.
      notifyListeners();
      rethrow;
    } finally {
      _loading = false;
    }
  }

  String personName(String personId) {
    return _domainPeople[personId]?.displayName ?? 'نامشخص';
  }

  int openCountFor(String personId) => _domainSettlements.values
      .where(
        (item) =>
            item.personId == personId &&
            item.status == ZarSettlementStatus.open,
      )
      .length;

  ZarCustomerPosition customerPositionFor(String personId) =>
      const ZarCustomerPositionProjector().project(
        personId: personId,
        deals: _domainDeals.values,
        settlements: _domainSettlements.values,
      );

  Future<void> savePerson(AppPerson person) async {
    final domain = _bridge.personFromUi(
      person,
      existing: _domainPeople[person.id],
      now: _clock(),
    );
    await _repository.savePerson(domain);
    _domainPeople[domain.id] = domain;
    notifyListeners();
  }

  Future<void> archivePerson(AppPerson person) async {
    final existing =
        _domainPeople[person.id] ?? _bridge.personFromUi(person, now: _clock());
    await _repository.archivePerson(existing);
    final archived = _bridge.personFromUi(
      person.copyWith(archived: true),
      existing: existing,
      now: _clock(),
    );
    _domainPeople[archived.id] = archived;
    notifyListeners();
  }

  Future<void> restorePerson(AppPerson person) async {
    final existing =
        _domainPeople[person.id] ?? _bridge.personFromUi(person, now: _clock());
    await _repository.restorePerson(existing);
    final restored = _bridge.personFromUi(
      person.copyWith(archived: false),
      existing: existing,
      now: _clock(),
    );
    _domainPeople[restored.id] = restored;
    notifyListeners();
  }

  /// Memory-only adopt after a durable ops row was written inside the
  /// accounting SQLite transaction (no second persist).
  void adoptUiDeal(AppRecord record) {
    final domain = _bridge.dealFromUi(
      record,
      existing: _domainDeals[record.id],
      now: _clock(),
    );
    _domainDeals[domain.id] = domain;
    notifyListeners();
  }

  void adoptUiSettlement(
    AppRecord record, {
    ZarReminderPlan? reminderPlan,
  }) {
    final existing = _domainSettlements[record.id];
    var domain = existing?.amount is ZarCoinBundleAmount
        ? _coinSettlementFromUi(record, existing!)
        : _bridge.settlementFromUi(record, existing: existing, now: _clock());
    if (reminderPlan != null) {
      domain = _copySettlement(
        domain,
        reminderPlan: reminderPlan,
        updatedAt: _clock().toUtc(),
      );
    }
    _domainSettlements[domain.id] = domain;
    notifyListeners();
  }

  Future<void> saveRecord(
    AppRecord record, {
    String auditAction = 'edit',
    ZarReminderPlan? reminderPlan,
  }) async {
    if (record.type == RecordType.settlement) {
      final existing = _domainSettlements[record.id];
      var domain = existing?.amount is ZarCoinBundleAmount
          ? _coinSettlementFromUi(record, existing!)
          : _bridge.settlementFromUi(record, existing: existing, now: _clock());
      if (reminderPlan != null) {
        domain = _copySettlement(
          domain,
          reminderPlan: reminderPlan,
          updatedAt: _clock().toUtc(),
        );
      }
      await _repository.saveSettlement(domain, auditAction: auditAction);
      _domainSettlements[domain.id] = domain;
    } else {
      final domain = _bridge.dealFromUi(
        record,
        existing: _domainDeals[record.id],
        now: _clock(),
      );
      await _repository.saveDeal(domain, auditAction: auditAction);
      _domainDeals[domain.id] = domain;
    }
    notifyListeners();
  }

  Future<void> saveCoinDeal(ZarDeal deal) async {
    await _repository.saveDeal(deal, auditAction: 'create');
    _domainDeals[deal.id] = deal;
    notifyListeners();
  }

  /// Commercially cancels a deal. No money or goods move; the deal simply
  /// stops counting toward positions, inventory and reports.
  /// Linked open settlements (installments / scheduled legs) are cancelled
  /// in the same pass so Home/Cashbox pending and person balance stay aligned.
  Future<void> cancelDeal(String dealId) async {
    final deal = _domainDeals[dealId];
    if (deal == null || deal.status == ZarDealStatus.cancelled) return;
    if (deal.status == ZarDealStatus.completed) {
      throw StateError('Completed deals must be reversed, not cancelled.');
    }
    final now = _clock().toUtc();
    final cancelled = ZarDeal(
      id: deal.id,
      businessId: deal.businessId,
      type: deal.type,
      personId: deal.personId,
      amount: deal.amount,
      pricing: deal.pricing,
      dealAt: deal.dealAt,
      status: ZarDealStatus.cancelled,
      note: deal.note,
      createdBy: deal.createdBy,
      updatedBy: actorId,
      createdAt: deal.createdAt,
      updatedAt: now,
      createdFromDevice: deal.createdFromDevice,
      updatedFromDevice: deviceRef,
      cashboxId: deal.cashboxId,
      reversesId: deal.reversesId,
      activityLog: deal.activityLog,
    );
    await _repository.saveDeal(cancelled, auditAction: 'cancel');
    _domainDeals[cancelled.id] = cancelled;

    final linkedOpens = _domainSettlements.values
        .where((row) => row.dealId == dealId && row.isOpen)
        .toList(growable: false);
    for (final open in linkedOpens) {
      final cancelledOpen = ZarSettlement(
        id: open.id,
        businessId: open.businessId,
        dealId: open.dealId,
        personId: open.personId,
        direction: open.direction,
        amount: open.amount,
        scheduledAt: open.scheduledAt,
        hasTime: open.hasTime,
        status: ZarSettlementStatus.cancelled,
        reminderPlan: open.reminderPlan,
        coinValuation: open.coinValuation,
        note: open.note,
        createdBy: open.createdBy,
        updatedBy: actorId,
        createdAt: open.createdAt,
        updatedAt: now,
        cashboxId: open.cashboxId,
        reversesId: open.reversesId,
        createdFromDevice: open.createdFromDevice,
        updatedFromDevice: deviceRef,
        activityLog: open.activityLog,
      );
      await _repository.saveSettlement(cancelledOpen, auditAction: 'cancel');
      _domainSettlements[cancelledOpen.id] = cancelledOpen;
    }
    notifyListeners();
  }

  /// Owner void for a completed deal: opposite-type completed row + reversesId.
  Future<ZarDeal> reverseDeal(String dealId) async {
    final deal = _domainDeals[dealId];
    if (deal == null) {
      throw StateError('Deal not found.');
    }
    if (deal.status != ZarDealStatus.completed) {
      throw StateError('Only completed deals can be reversed.');
    }
    if (deal.reversesId != null) {
      throw StateError('Cannot reverse a reversal row.');
    }
    final already = _domainDeals.values.any((row) => row.reversesId == dealId);
    if (already) {
      throw StateError('This deal already has a reversal.');
    }
    final now = _clock().toUtc();
    final reversal = ZarDeal(
      id: _newDomainId('deal'),
      businessId: deal.businessId,
      type: deal.type == ZarDealType.buy ? ZarDealType.sell : ZarDealType.buy,
      personId: deal.personId,
      amount: deal.amount,
      pricing: deal.pricing,
      dealAt: now,
      status: ZarDealStatus.completed,
      note: 'برگشت معامله ${deal.id}',
      createdBy: actorId,
      updatedBy: actorId,
      createdAt: now,
      updatedAt: now,
      createdFromDevice: deviceRef,
      updatedFromDevice: deviceRef,
      cashboxId: deal.cashboxId,
      reversesId: deal.id,
    );
    await _repository.saveDeal(reversal, auditAction: 'reverse');
    _domainDeals[reversal.id] = reversal;
    notifyListeners();
    return reversal;
  }

  Future<ZarSettlement> reverseSettlement(String settlementId) async {
    final settlement = _domainSettlements[settlementId];
    if (settlement == null) {
      throw StateError('Settlement not found.');
    }
    if (settlement.status != ZarSettlementStatus.completed) {
      throw StateError('Only completed settlements can be reversed.');
    }
    if (settlement.reversesId != null) {
      throw StateError('Cannot reverse a reversal row.');
    }
    final already =
        _domainSettlements.values.any((row) => row.reversesId == settlementId);
    if (already) {
      throw StateError('This settlement already has a reversal.');
    }
    final now = _clock().toUtc();
    final reversal = ZarSettlement(
      id: _newDomainId('stl'),
      businessId: settlement.businessId,
      dealId: settlement.dealId,
      personId: settlement.personId,
      direction: settlement.direction == ZarSettlementDirection.receive
          ? ZarSettlementDirection.deliver
          : ZarSettlementDirection.receive,
      amount: settlement.amount,
      scheduledAt: now,
      hasTime: true,
      status: ZarSettlementStatus.completed,
      reminderPlan: const ZarReminderPlan(),
      coinValuation: settlement.coinValuation,
      completedAt: now,
      completedBy: actorId,
      note: 'برگشت تعهد ${settlement.id}',
      createdBy: actorId,
      updatedBy: actorId,
      createdAt: now,
      updatedAt: now,
      createdFromDevice: deviceRef,
      updatedFromDevice: deviceRef,
      cashboxId: settlement.cashboxId,
      reversesId: settlement.id,
    );
    await _repository.saveSettlement(reversal, auditAction: 'reverse');
    _domainSettlements[reversal.id] = reversal;
    notifyListeners();
    return reversal;
  }

  String _newDomainId(String prefix) {
    final random = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return '$prefix$random';
  }

  Future<void> saveCoinSettlement(ZarSettlement settlement) async {
    await _repository.saveSettlement(settlement, auditAction: 'create');
    _domainSettlements[settlement.id] = settlement;
    notifyListeners();
  }

  Future<void> saveCoinType(ZarCoinType coinType) async {
    final catalog = _repository;
    if (catalog is! ZarCoinCatalogRepository) {
      throw StateError('Coin catalog is unavailable.');
    }
    final coinCatalog = catalog as ZarCoinCatalogRepository;
    await coinCatalog.saveCoinType(coinType);
    await _refreshCoinTypes(coinCatalog);
    notifyListeners();
  }

  Future<void> archiveCoinType(ZarCoinType coinType) async {
    final catalog = _repository;
    if (catalog is! ZarCoinCatalogRepository) {
      throw StateError('Coin catalog is unavailable.');
    }
    final coinCatalog = catalog as ZarCoinCatalogRepository;
    await coinCatalog.archiveCoinType(coinType);
    await _refreshCoinTypes(coinCatalog);
    notifyListeners();
  }

  Future<void> restoreCoinType(ZarCoinType coinType) async {
    final catalog = _repository;
    if (catalog is! ZarCoinCatalogRepository) {
      throw StateError('Coin catalog is unavailable.');
    }
    final coinCatalog = catalog as ZarCoinCatalogRepository;
    await coinCatalog.restoreCoinType(coinType);
    await _refreshCoinTypes(coinCatalog);
    notifyListeners();
  }

  Future<void> saveCurrencyType(ZarCurrencyType currencyType) async {
    final catalog = _repository;
    if (catalog is! ZarCurrencyCatalogRepository) {
      throw StateError('Currency catalog is unavailable.');
    }
    final currencyCatalog = catalog as ZarCurrencyCatalogRepository;
    await currencyCatalog.saveCurrencyType(currencyType);
    await _refreshCurrencyTypes(currencyCatalog);
    notifyListeners();
  }

  Future<void> archiveCurrencyType(ZarCurrencyType currencyType) async {
    final catalog = _repository;
    if (catalog is! ZarCurrencyCatalogRepository) {
      throw StateError('Currency catalog is unavailable.');
    }
    final currencyCatalog = catalog as ZarCurrencyCatalogRepository;
    await currencyCatalog.archiveCurrencyType(currencyType);
    await _refreshCurrencyTypes(currencyCatalog);
    notifyListeners();
  }

  Future<void> restoreCurrencyType(ZarCurrencyType currencyType) async {
    final catalog = _repository;
    if (catalog is! ZarCurrencyCatalogRepository) {
      throw StateError('Currency catalog is unavailable.');
    }
    final currencyCatalog = catalog as ZarCurrencyCatalogRepository;
    await currencyCatalog.restoreCurrencyType(currencyType);
    await _refreshCurrencyTypes(currencyCatalog);
    notifyListeners();
  }

  Future<void> saveCashbox(ZarCashbox cashbox) async {
    final catalog = _repository;
    if (catalog is! ZarCashboxCatalogRepository) {
      throw StateError('Cashbox catalog is unavailable.');
    }
    final cashboxCatalog = catalog as ZarCashboxCatalogRepository;
    await cashboxCatalog.saveCashbox(cashbox);
    await _refreshCashboxes(cashboxCatalog);
    notifyListeners();
  }

  Future<void> archiveCashbox(ZarCashbox cashbox) async {
    final catalog = _repository;
    if (catalog is! ZarCashboxCatalogRepository) {
      throw StateError('Cashbox catalog is unavailable.');
    }
    final cashboxCatalog = catalog as ZarCashboxCatalogRepository;
    await cashboxCatalog.archiveCashbox(cashbox);
    await _refreshCashboxes(cashboxCatalog);
    notifyListeners();
  }

  Future<void> restoreCashbox(ZarCashbox cashbox) async {
    final catalog = _repository;
    if (catalog is! ZarCashboxCatalogRepository) {
      throw StateError('Cashbox catalog is unavailable.');
    }
    final cashboxCatalog = catalog as ZarCashboxCatalogRepository;
    await cashboxCatalog.restoreCashbox(cashbox);
    await _refreshCashboxes(cashboxCatalog);
    notifyListeners();
  }

  Future<void> _refreshCashboxes(ZarCashboxCatalogRepository catalog) async {
    final rows = await catalog.loadCashboxes(includeArchived: true);
    _cashboxes = rows.isEmpty ? zarInitialCashboxes() : rows;
  }

  Future<void> _refreshCoinTypes(ZarCoinCatalogRepository catalog) async {
    _coinTypes = await catalog.loadCoinTypes(includeArchived: true);
  }

  Future<void> _refreshCurrencyTypes(
    ZarCurrencyCatalogRepository catalog,
  ) async {
    _currencyTypes = await catalog.loadCurrencyTypes(includeArchived: true);
  }

  ZarReminderPlan reminderPlanFor(String recordId) =>
      _domainSettlements[recordId]?.reminderPlan ?? const ZarReminderPlan();

  /// Persists reminder selection as part of the settlement business record.
  /// Native notification scheduling is performed separately after this write
  /// succeeds, so a device restart or replacement never loses user intent.
  Future<void> saveReminderPlan(
    String recordId,
    ZarReminderPlan reminderPlan, {
    String auditAction = 'reminder_update',
  }) async {
    final existing = _domainSettlements[recordId];
    if (existing == null) {
      throw StateError('Settlement $recordId is not loaded.');
    }
    final updated = _copySettlement(
      existing,
      reminderPlan: reminderPlan,
      updatedAt: _clock().toUtc(),
    );
    await _repository.saveSettlement(updated, auditAction: auditAction);
    _domainSettlements[updated.id] = updated;
    notifyListeners();
  }

  Future<void> completeSettlement(AppRecord record) => saveRecord(
    record.copyWith(status: SettlementStatus.completed),
    auditAction: 'complete',
  );

  Future<void> cancelSettlement(AppRecord record) => saveRecord(
    record.copyWith(status: SettlementStatus.cancelled),
    auditAction: 'cancel',
  );

  Future<void> rescheduleSettlement(AppRecord record) =>
      saveRecord(record, auditAction: 'reschedule');

  AppPerson? personById(String id) {
    final person = _domainPeople[id];
    return person == null ? null : _bridge.personToUi(person);
  }

  AppRecord? recordById(String id) {
    final settlement = _domainSettlements[id];
    if (settlement != null) return _bridge.settlementToUi(settlement);
    final deal = _domainDeals[id];
    return deal == null ? null : _bridge.dealToUi(deal);
  }

  ZarSettlement? settlementById(String id) => _domainSettlements[id];
  BigInt? remainingSettlementToman(String id) {
    final source = _domainSettlements[id];
    if (source == null) return null;
    final total = zarWholeToman(source.amount);
    if (total == null) return null;
    final paid = _allocations
        .where(
          (row) =>
              row.targetType == ZarPaymentAllocationTarget.settlement &&
              row.targetId == id &&
              _domainSettlements[row.settlementId]?.status ==
                  ZarSettlementStatus.completed,
        )
        .fold(
          BigInt.zero,
          (sum, row) => sum + BigInt.from(row.amount.wholeTomans),
        );
    return total - paid;
  }

  ZarDeal? dealById(String id) => _domainDeals[id];

  ZarSettlement _copySettlement(
    ZarSettlement source, {
    ZarReminderPlan? reminderPlan,
    DateTime? updatedAt,
  }) => ZarSettlement(
    id: source.id,
    businessId: source.businessId,
    dealId: source.dealId,
    personId: source.personId,
    direction: source.direction,
    amount: source.amount,
    scheduledAt: source.scheduledAt,
    hasTime: source.hasTime,
    status: source.status,
    reminderPlan: reminderPlan ?? source.reminderPlan,
    coinValuation: source.coinValuation,
    completedAt: source.completedAt,
    completedBy: source.completedBy,
    note: source.note,
    createdBy: source.createdBy,
    createdAt: source.createdAt,
    updatedAt: updatedAt ?? source.updatedAt,
  );

  ZarSettlement _coinSettlementFromUi(AppRecord record, ZarSettlement source) {
    final gregorian = record.date.toGregorian();
    final scheduled = DateTime(
      gregorian.year,
      gregorian.month,
      gregorian.day,
      record.time?.hour ?? 12,
      record.time?.minute ?? 0,
    ).toUtc();
    final status = switch (record.status) {
      SettlementStatus.open => ZarSettlementStatus.open,
      SettlementStatus.completed => ZarSettlementStatus.completed,
      SettlementStatus.cancelled => ZarSettlementStatus.cancelled,
    };
    final now = _clock().toUtc();
    return ZarSettlement(
      id: source.id,
      businessId: source.businessId,
      dealId: source.dealId,
      personId: record.personId,
      direction: source.direction,
      amount: source.amount,
      scheduledAt: scheduled,
      hasTime: record.time != null,
      status: status,
      reminderPlan: source.reminderPlan,
      coinValuation: source.coinValuation,
      completedAt: status == ZarSettlementStatus.completed
          ? source.completedAt ?? now
          : null,
      completedBy: status == ZarSettlementStatus.completed
          ? source.completedBy ?? _bridge.userId
          : null,
      note: record.note,
      createdBy: source.createdBy,
      createdAt: source.createdAt,
      updatedAt: now,
    );
  }

  int _compareRecordDescending(AppRecord a, AppRecord b) {
    final dateCompare = b.date.compareTo(a.date);
    if (dateCompare != 0) return dateCompare;
    final aMinutes = (a.time?.hour ?? 0) * 60 + (a.time?.minute ?? 0);
    final bMinutes = (b.time?.hour ?? 0) * 60 + (b.time?.minute ?? 0);
    return bMinutes.compareTo(aMinutes);
  }
}

import 'dart:async';
import 'dart:convert';

import '../domain/zar_domain_models.dart';
import '../domain/zar_payment_allocation.dart';
import '../domain/zar_cash_entry.dart';
import '../domain/zar_cashbox.dart';
import '../domain/zar_period.dart';
import '../application/zar_cash_projector.dart';

class ZarDomainSnapshot {
  const ZarDomainSnapshot({
    required this.people,
    required this.deals,
    required this.settlements,
    this.coinTypes = const [],
    this.currencyTypes = const [],
    this.cashboxes = const [],
    this.periods = const [],
    this.paymentAllocations = const [],
    this.cashEntries = const [],
    this.workspaceDisplayName,
  });

  final List<ZarPerson> people;
  final List<ZarDeal> deals;
  final List<ZarSettlement> settlements;
  final List<ZarCoinType> coinTypes;
  final List<ZarCurrencyType> currencyTypes;
  final List<ZarCashbox> cashboxes;
  final List<ZarPeriod> periods;
  final List<ZarPaymentAllocation> paymentAllocations;
  final List<ZarCashEntry> cashEntries;
  /// Owner-editable shop title from the active workspace (cloud only).
  final String? workspaceDisplayName;
}

/// A cloud restore was rejected before any write was attempted.
///
/// [code] is stable for callers that need to handle a specific restore
/// safety condition, while [message] is ready to show to the operator.
class ZarCloudRestoreException implements Exception {
  const ZarCloudRestoreException({required this.code, required this.message});

  const ZarCloudRestoreException.appendOnlyCashHistory()
    : code = 'append_only_cash_history',
      message =
          'بازیابی جایگزینی انجام نشد: سابقهٔ صندوق فقط‌افزودنی است و نمی‌توان آن را حذف یا جایگزین کرد. '
          'این نسخهٔ برنامه نمی‌تواند سابقهٔ صندوق را با ایمنی کافی بازیابی کند؛ برای حفظ اطلاعات، هیچ تغییری '
          'در فضای ابری انجام نشد. فایل پشتیبان را نگه دارید و برای بازیابی کنترل‌شده با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.concurrentCloudChange()
    : code = 'concurrent_cloud_change',
      message =
          'بازیابی انجام نشد و هیچ داده‌ای تغییر نکرد، چون اطلاعات ابری پس از پیش‌نمایش روی دستگاه دیگری تغییر کرده است. '
          'فایل پشتیبان را نگه دارید، اطلاعات را دوباره بررسی کنید و سپس بازیابی را از ابتدا انجام دهید.';

  const ZarCloudRestoreException.serverRestoreUnavailable()
    : code = 'server_restore_unavailable',
      message =
          'بازیابی انجام نشد و فایل شما سالم مانده است. بخش امن بازیابی روی سرور هنوز آماده یا هم‌نسخهٔ برنامه نیست. '
          'فایل پشتیبان را نگه دارید و پیش از تلاش دوباره با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.sharedWorkspace()
    : code = 'shared_workspace_restore_denied',
      message =
          'برای جلوگیری از حذف اطلاعات اعضای دیگر، بازیابی جایگزینی در فضای کاری چندعضوی متوقف شد و هیچ داده‌ای تغییر نکرد. '
          'فایل پشتیبان را نگه دارید و برای بازیابی کنترل‌شده با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.restoreTooLarge()
    : code = 'cloud_restore_too_large',
      message =
          'حجم این بازیابی از سقف امن فعلی سرور بیشتر است؛ هیچ داده‌ای تغییر نکرد. فایل پشتیبان را نگه دارید و برای بازیابی کنترل‌شده با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.serverRejected()
    : code = 'cloud_restore_rejected',
      message =
          'سرور بازیابی را رد کرد و هیچ نتیجهٔ موفقی ثبت نشد. فایل پشتیبان را نگه دارید و پیش از تلاش دوباره با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.outcomeUnknown()
    : code = 'cloud_restore_outcome_unknown',
      message =
          'ارتباط هنگام دریافت نتیجهٔ بازیابی قطع شد. فایل پشتیبان را نگه دارید، برنامه را دوباره به اینترنت متصل کنید و قبل از تلاش دوباره اطلاعات ابری را بررسی کنید.';

  const ZarCloudRestoreException.invalidReceipt()
    : code = 'invalid_cloud_restore_receipt',
      message =
          'پاسخ نهایی سرور قابل تأیید نبود. فایل پشتیبان را نگه دارید و برای بررسی نتیجه با پشتیبانی تماس بگیرید.';

  const ZarCloudRestoreException.reauthenticationRequired()
    : code = 'cloud_restore_reauthentication_required',
      message =
          'برای این عملیات حساس، تأیید دوبارهٔ رمز عبور لازم است. هیچ داده‌ای تغییر نکرد؛ رمز را دوباره وارد کنید.';

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// A cloud upsert was rejected because the local revision is stale or the
/// idempotency key was reused with a different payload.
///
/// Callers must reload before retrying — never overwrite silently.
class ZarCloudWriteConflictException implements Exception {
  const ZarCloudWriteConflictException({
    required this.code,
    this.collection,
    this.recordId,
    this.currentRevision,
    this.message =
        'اطلاعات روی سرور از آخرین نسخهٔ این دستگاه جلوتر است. '
        'ممکن است از همین حساب روی گوشی یا نشست دیگری ثبت شده باشد. '
        'هیچ تغییری ذخیره نشد. صفحه را تازه کنید و دوباره ثبت کنید.',
  });

  const ZarCloudWriteConflictException.staleRevision({
    String? collection,
    String? recordId,
    int? currentRevision,
  }) : this(
         code: 'stale_revision',
         collection: collection,
         recordId: recordId,
         currentRevision: currentRevision,
       );

  const ZarCloudWriteConflictException.idempotencyMismatch({
    String? collection,
    String? recordId,
  }) : this(
         code: 'idempotency_payload_mismatch',
         collection: collection,
         recordId: recordId,
         message:
             'درخواست تکراری با محتوای متفاوت رد شد و هیچ تغییری ذخیره نشد. '
             'صفحه را تازه کنید و دوباره ثبت کنید.',
       );

  const ZarCloudWriteConflictException.lifecycleLocked({
    String? collection,
    String? recordId,
  }) : this(
         code: 'lifecycle_locked',
         collection: collection,
         recordId: recordId,
         message:
             'این معامله یا تسویه در وضعیت نهایی است و نمی‌توان آن را '
             'دوباره باز کرد. هیچ تغییری ذخیره نشد.',
       );

  const ZarCloudWriteConflictException.terminalFieldLocked({
    String? collection,
    String? recordId,
  }) : this(
         code: 'terminal_field_locked',
         collection: collection,
         recordId: recordId,
         message:
             'مقادیر مالی این ردیف نهایی قفل شده‌اند. فقط یادداشت قابل '
             'ویرایش است و هیچ مقدار دیگری ذخیره نشد.',
       );

  const ZarCloudWriteConflictException.periodLocked({
    String? collection,
    String? recordId,
  }) : this(
         code: 'period_locked',
         collection: collection,
         recordId: recordId,
         message:
             'این بازهٔ زمانی قفل شده است و ثبت یا تغییر سند در آن مجاز نیست. '
             'هیچ تغییری ذخیره نشد.',
       );

  final String code;
  final String? collection;
  final String? recordId;
  final int? currentRevision;
  final String message;

  /// True when the local working copy must be refreshed before another edit.
  bool get needsReload =>
      code == 'stale_revision' ||
      code == 'stale_allocation_set' ||
      code == 'lifecycle_locked' ||
      code == 'terminal_field_locked' ||
      code == 'period_locked' ||
      code == 'idempotency_payload_mismatch';

  @override
  String toString() => message;
}

abstract interface class ZarCashRepository {
  Future<void> appendCashEntry(ZarCashEntry entry);

  /// Atomically mirrors till-to-till transfer rows on the journal.
  Future<void> transferCashBetweenCashboxes({
    required ZarCashEntry out,
    required ZarCashEntry inEntry,
  });
}

/// Optional cloud capability: observe workspace mutation epoch so another
/// device's writes can trigger a snapshot reload (ZAR-DATA-002).
///
/// Local/preview repositories do not implement this; the shell no-ops.
abstract interface class ZarWorkspaceEpochSource {
  /// Epoch captured from the last successful snapshot (null before first load).
  int? get lastKnownEpoch;

  /// Cheap probe of the current server epoch without loading collections.
  Future<int?> peekRemoteEpoch();

  /// Starts optional push notifications (PocketBase SSE). Returns null when
  /// unsupported; poll remains the resilience path either way.
  Stream<void>? openRemoteChangeSignals();

  /// Stops push notifications started by [openRemoteChangeSignals].
  void closeRemoteChangeSignals();
}

abstract interface class ZarPaymentAllocationRepository {
  /// Replaces the explicit destinations for one movement atomically.
  Future<void> savePaymentAllocations(
    String settlementId,
    List<ZarPaymentAllocation> allocations,
  );
}

/// Repository boundary used by the production application layer.
///
/// UI code must depend on this contract rather than Firestore directly so the
/// same workflows can be exercised against deterministic in-memory data in
/// tests and previews.
abstract interface class ZarDomainRepository {
  Future<ZarDomainSnapshot> loadCompleteSnapshot();

  /// Atomically replaces the business dataset or fails without changing it.
  Future<void> replaceCompleteSnapshot(
    ZarDomainSnapshot snapshot, {
    String? confirmationSecret,
  });

  Future<List<ZarPerson>> loadActivePeople({int limit = 100});

  Future<List<ZarPerson>> loadArchivedPeople({int limit = 100});

  Future<List<ZarSettlement>> loadOpenSettlements({
    required DateTime from,
    required DateTime through,
    int limit = 250,
  });

  Future<List<ZarSettlement>> loadOverdueSettlements({
    required DateTime now,
    int limit = 100,
  });

  Future<List<ZarSettlement>> loadRecentSettlements({int limit = 250});

  Future<List<ZarDeal>> loadRecentDeals({int limit = 250});

  Future<List<ZarSettlement>> loadPersonSettlements({
    required String personId,
    int limit = 100,
  });

  Future<List<ZarDeal>> loadPersonDeals({
    required String personId,
    int limit = 100,
  });

  Future<void> savePerson(ZarPerson person, {String auditAction = 'edit'});

  Future<void> saveDeal(ZarDeal deal, {String auditAction = 'edit'});

  Future<void> saveSettlement(
    ZarSettlement settlement, {
    String auditAction = 'edit',
  });

  Future<void> archivePerson(ZarPerson person);

  Future<void> restorePerson(ZarPerson person);
}

abstract interface class ZarCoinCatalogRepository {
  Future<List<ZarCoinType>> loadCoinTypes({bool includeArchived = false});
  Future<void> saveCoinType(ZarCoinType coinType);
  Future<void> archiveCoinType(ZarCoinType coinType);
  Future<void> restoreCoinType(ZarCoinType coinType);
}

abstract interface class ZarCurrencyCatalogRepository {
  Future<List<ZarCurrencyType>> loadCurrencyTypes({
    bool includeArchived = false,
  });
  Future<void> saveCurrencyType(ZarCurrencyType currencyType);
  Future<void> archiveCurrencyType(ZarCurrencyType currencyType);
  Future<void> restoreCurrencyType(ZarCurrencyType currencyType);
}

abstract interface class ZarCashboxCatalogRepository {
  Future<List<ZarCashbox>> loadCashboxes({bool includeArchived = false});
  Future<void> saveCashbox(ZarCashbox cashbox);
  Future<void> archiveCashbox(ZarCashbox cashbox);
  Future<void> restoreCashbox(ZarCashbox cashbox);
}

class InMemoryZarDomainRepository
    implements
        ZarDomainRepository,
        ZarCoinCatalogRepository,
        ZarCurrencyCatalogRepository,
        ZarCashboxCatalogRepository,
        ZarPaymentAllocationRepository,
        ZarCashRepository {
  InMemoryZarDomainRepository({
    Iterable<ZarPerson> people = const [],
    Iterable<ZarDeal> deals = const [],
    Iterable<ZarSettlement> settlements = const [],
    Iterable<ZarCoinType>? coinTypes,
    Iterable<ZarCurrencyType>? currencyTypes,
  }) : _people = {for (final item in people) item.id: item},
       _deals = {for (final item in deals) item.id: item},
       _settlements = {for (final item in settlements) item.id: item},
       _coinTypes = {
         for (final item
             in coinTypes ?? zarInitialCoinTypes(now: DateTime.utc(2026)))
           item.id: item,
       },
       _currencyTypes = {
         for (final item
             in currencyTypes ??
                 zarInitialCurrencyTypes(now: DateTime.utc(2026)))
           item.id: item,
       },
       _cashboxes = {
         for (final item in zarInitialCashboxes(now: DateTime.utc(2026)))
           item.id: item,
       };

  final Map<String, ZarPerson> _people;
  final Map<String, ZarDeal> _deals;
  final Map<String, ZarSettlement> _settlements;
  final Map<String, ZarCoinType> _coinTypes;
  final Map<String, ZarCurrencyType> _currencyTypes;
  final Map<String, ZarCashbox> _cashboxes;
  final List<Map<String, Object?>> auditEvents = [];
  List<ZarPaymentAllocation> _paymentAllocations = [];
  final Map<String, ZarCashEntry> _cashEntries = {};

  @override
  Future<void> appendCashEntry(ZarCashEntry entry) async {
    final previous = _cashEntries[entry.id];
    if (previous != null) {
      if (jsonEncode(previous.toMap()) != jsonEncode(entry.toMap())) {
        throw StateError('Cash entries are immutable.');
      }
      return;
    }
    validateNewCashEntry(
      entry,
      _cashEntries.values,
      _deals.values,
      _settlements.values,
    );
    validateCashCount(
      entry,
      _cashEntries.values,
      _settlements.values,
      _paymentAllocations,
    );
    _cashEntries[entry.id] = entry;
  }

  @override
  Future<void> transferCashBetweenCashboxes({
    required ZarCashEntry out,
    required ZarCashEntry inEntry,
  }) async {
    for (final entry in [out, inEntry]) {
      final previous = _cashEntries[entry.id];
      if (previous != null) {
        if (jsonEncode(previous.toMap()) != jsonEncode(entry.toMap())) {
          throw StateError('Cash entries are immutable.');
        }
      }
    }
    if (_cashEntries.containsKey(out.id) && _cashEntries.containsKey(inEntry.id)) {
      return;
    }
    validateCashEntries(
      entries: [..._cashEntries.values, out, inEntry],
      deals: _deals.values,
      settlements: _settlements.values,
    );
    _cashEntries[out.id] = out;
    _cashEntries[inEntry.id] = inEntry;
  }

  @override
  Future<void> savePaymentAllocations(
    String settlementId,
    List<ZarPaymentAllocation> allocations,
  ) async {
    if (!_settlements.containsKey(settlementId) ||
        allocations.any((row) => row.settlementId != settlementId)) {
      throw const FormatException('Allocation source mismatch.');
    }
    final next = [
      ..._paymentAllocations.where((row) => row.settlementId != settlementId),
      ...allocations,
    ];
    validateZarPaymentAllocations(
      deals: _deals.values,
      settlements: _settlements.values,
      allocations: next,
    );
    _paymentAllocations = List.unmodifiable(next);
  }

  @override
  Future<ZarDomainSnapshot> loadCompleteSnapshot() async => ZarDomainSnapshot(
    people: List.unmodifiable(_people.values),
    deals: List.unmodifiable(_deals.values),
    settlements: List.unmodifiable(_settlements.values),
    coinTypes: List.unmodifiable(_coinTypes.values),
    currencyTypes: List.unmodifiable(_currencyTypes.values),
    cashboxes: List.unmodifiable(_cashboxes.values),
    paymentAllocations: List.unmodifiable(_paymentAllocations),
    cashEntries: List.unmodifiable(_cashEntries.values),
  );

  @override
  Future<void> replaceCompleteSnapshot(
    ZarDomainSnapshot snapshot, {
    String? confirmationSecret,
  }) async {
    validateCashEntries(
      entries: snapshot.cashEntries,
      deals: snapshot.deals,
      settlements: snapshot.settlements,
    );
    validateZarPaymentAllocations(
      deals: snapshot.deals,
      settlements: snapshot.settlements,
      allocations: snapshot.paymentAllocations,
    );
    final people = {for (final item in snapshot.people) item.id: item};
    final deals = {for (final item in snapshot.deals) item.id: item};
    final settlements = {
      for (final item in snapshot.settlements) item.id: item,
    };
    final coinTypes = {for (final item in snapshot.coinTypes) item.id: item};
    final currencyTypes = {
      for (final item in snapshot.currencyTypes) item.id: item,
    };
    final cashboxes = {for (final item in snapshot.cashboxes) item.id: item};
    _people
      ..clear()
      ..addAll(people);
    _deals
      ..clear()
      ..addAll(deals);
    _settlements
      ..clear()
      ..addAll(settlements);
    _coinTypes
      ..clear()
      ..addAll(
        coinTypes.isEmpty
            ? {
                for (final item in zarInitialCoinTypes(now: DateTime.utc(2026)))
                  item.id: item,
              }
            : coinTypes,
      );
    _currencyTypes
      ..clear()
      ..addAll(
        currencyTypes.isEmpty
            ? {
                for (final item in zarInitialCurrencyTypes(
                  now: DateTime.utc(2026),
                ))
                  item.id: item,
              }
            : currencyTypes,
      );
    _cashboxes
      ..clear()
      ..addAll(
        cashboxes.isEmpty
            ? {
                for (final item in zarInitialCashboxes(now: DateTime.utc(2026)))
                  item.id: item,
              }
            : cashboxes,
      );
    _audit('complete-backup', 'business', 'restore_replace');
    _paymentAllocations = List.unmodifiable(snapshot.paymentAllocations);
    _cashEntries
      ..clear()
      ..addEntries(snapshot.cashEntries.map((e) => MapEntry(e.id, e)));
  }

  @override
  Future<List<ZarPerson>> loadActivePeople({int limit = 100}) async => _people
      .values
      .where((item) => !item.archived)
      .take(limit)
      .toList(growable: false);

  @override
  Future<List<ZarPerson>> loadArchivedPeople({int limit = 100}) async => _people
      .values
      .where((item) => item.archived)
      .take(limit)
      .toList(growable: false);

  @override
  Future<List<ZarSettlement>> loadOpenSettlements({
    required DateTime from,
    required DateTime through,
    int limit = 250,
  }) async {
    final result =
        _settlements.values
            .where((item) => item.isOpen)
            .where((item) => !item.scheduledAt.isBefore(from))
            .where((item) => item.scheduledAt.isBefore(through))
            .toList(growable: false)
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<List<ZarSettlement>> loadOverdueSettlements({
    required DateTime now,
    int limit = 100,
  }) async {
    final result =
        _settlements.values
            .where((item) => item.isOpen && item.scheduledAt.isBefore(now))
            .toList(growable: false)
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<List<ZarSettlement>> loadRecentSettlements({int limit = 250}) async {
    final result = _settlements.values.toList(growable: false)
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<List<ZarDeal>> loadRecentDeals({int limit = 250}) async {
    final result = _deals.values.toList(growable: false)
      ..sort((a, b) => b.dealAt.compareTo(a.dealAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<List<ZarCoinType>> loadCoinTypes({
    bool includeArchived = false,
  }) async {
    final result =
        _coinTypes.values
            .where((item) => includeArchived || !item.archived)
            .toList(growable: false)
          ..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  @override
  Future<List<ZarSettlement>> loadPersonSettlements({
    required String personId,
    int limit = 100,
  }) async {
    final result =
        _settlements.values
            .where((item) => item.personId == personId)
            .toList(growable: false)
          ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<List<ZarDeal>> loadPersonDeals({
    required String personId,
    int limit = 100,
  }) async {
    final result =
        _deals.values
            .where((item) => item.personId == personId)
            .toList(growable: false)
          ..sort((a, b) => b.dealAt.compareTo(a.dealAt));
    return result.take(limit).toList(growable: false);
  }

  @override
  Future<void> savePerson(
    ZarPerson person, {
    String auditAction = 'edit',
  }) async {
    final existed = _people.containsKey(person.id);
    _people[person.id] = person;
    _audit(person.id, 'person', existed ? auditAction : 'create');
  }

  @override
  Future<void> saveDeal(ZarDeal deal, {String auditAction = 'edit'}) async {
    validateCashEntries(
      entries: _cashEntries.values,
      deals: [..._deals.values.where((d) => d.id != deal.id), deal],
      settlements: _settlements.values,
    );
    validateZarPaymentAllocations(
      deals: [..._deals.values.where((item) => item.id != deal.id), deal],
      settlements: _settlements.values,
      allocations: _paymentAllocations,
    );
    final existed = _deals.containsKey(deal.id);
    _deals[deal.id] = deal;
    _audit(deal.id, 'deal', existed ? auditAction : 'create');
  }

  @override
  Future<void> saveSettlement(
    ZarSettlement settlement, {
    String auditAction = 'edit',
  }) async {
    final existed = _settlements.containsKey(settlement.id);
    validateCashEntries(
      entries: _cashEntries.values,
      deals: _deals.values,
      settlements: [
        ..._settlements.values.where((s) => s.id != settlement.id),
        settlement,
      ],
    );
    validateZarPaymentAllocations(
      deals: _deals.values,
      settlements: [
        ..._settlements.values.where((item) => item.id != settlement.id),
        settlement,
      ],
      allocations: _paymentAllocations,
    );
    _settlements[settlement.id] = settlement;
    _audit(settlement.id, 'settlement', existed ? auditAction : 'create');
  }

  @override
  Future<void> saveCoinType(ZarCoinType coinType) async {
    _coinTypes[coinType.id] = coinType;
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
  }) async {
    final result =
        _currencyTypes.values
            .where((item) => includeArchived || !item.archived)
            .toList(growable: false)
          ..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  @override
  Future<void> saveCurrencyType(ZarCurrencyType currencyType) async {
    final duplicate = _currencyTypes.values.any(
      (item) => item.code == currencyType.code && item.id != currencyType.id,
    );
    if (duplicate) {
      throw const FormatException('Currency code already exists.');
    }
    _currencyTypes[currencyType.id] = currencyType;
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

  @override
  Future<List<ZarCashbox>> loadCashboxes({bool includeArchived = false}) async {
    final result =
        _cashboxes.values
            .where((item) => includeArchived || !item.archived)
            .toList(growable: false)
          ..sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  @override
  Future<void> saveCashbox(ZarCashbox cashbox) async {
    _cashboxes[cashbox.id] = cashbox;
  }

  @override
  Future<void> archiveCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: true, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> restoreCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: false, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> archivePerson(ZarPerson person) async {
    await savePerson(
      _copyPerson(person, archived: true),
      auditAction: 'archive',
    );
  }

  @override
  Future<void> restorePerson(ZarPerson person) async {
    await savePerson(
      _copyPerson(person, archived: false),
      auditAction: 'restore',
    );
  }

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
      );

  void _audit(String recordId, String recordType, String action) {
    auditEvents.add({
      'recordId': recordId,
      'recordType': recordType,
      'action': action,
      'createdAt': DateTime.now().toUtc(),
    });
  }
}

import 'package:drift/drift.dart';
import 'dart:convert';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_cashbox.dart';
import '../../application/zar_cash_projector.dart';

import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../../domain/zar_reminder_plan.dart';
import '../zar_domain_repository.dart';
import 'zar_local_database.dart';

class ZarLocalRepository
    implements
        ZarDomainRepository,
        ZarCoinCatalogRepository,
        ZarCurrencyCatalogRepository,
        ZarCashboxCatalogRepository,
        ZarPaymentAllocationRepository,
        ZarCashRepository {
  ZarLocalRepository(this.database);

  final ZarLocalDatabase database;

  @override
  Future<void> transferCashBetweenCashboxes({
    required ZarCashEntry out,
    required ZarCashEntry inEntry,
  }) =>
      database.transaction(() async {
        final snapshot = await loadCompleteSnapshot();
        for (final entry in [out, inEntry]) {
          for (final existing in snapshot.cashEntries) {
            if (existing.id == entry.id) {
              if (jsonEncode(existing.toMap()) != jsonEncode(entry.toMap())) {
                throw StateError('Cash entries are immutable.');
              }
            }
          }
        }
        if (snapshot.cashEntries.any((e) => e.id == out.id) &&
            snapshot.cashEntries.any((e) => e.id == inEntry.id)) {
          return;
        }
        validateCashEntries(
          entries: [...snapshot.cashEntries, out, inEntry],
          deals: snapshot.deals,
          settlements: snapshot.settlements,
        );
        for (final entry in [out, inEntry]) {
          await database.customStatement(
            'INSERT INTO zar_cash_entries (id, payload) VALUES (?, ?)',
            [entry.id, jsonEncode(entry.toMap())],
          );
        }
      });

  @override
  Future<void> appendCashEntry(ZarCashEntry entry) =>
      database.transaction(() async {
        final snapshot = await loadCompleteSnapshot();
        for (final existing in snapshot.cashEntries) {
          if (existing.id == entry.id) {
            if (jsonEncode(existing.toMap()) != jsonEncode(entry.toMap())) {
              throw StateError('Cash entries are immutable.');
            }
            return;
          }
        }
        if (entry.dealId != null &&
            snapshot.deals.any(
              (d) =>
                  d.id == entry.dealId && d.status == ZarDealStatus.cancelled,
            )) {
          throw const FormatException('نمی‌توان برای معامله لغوشده تحویل ثبت کرد.');
        }
        validateNewCashEntry(
          entry,
          snapshot.cashEntries,
          snapshot.deals,
          snapshot.settlements,
        );
        validateCashCount(
          entry,
          snapshot.cashEntries,
          snapshot.settlements,
          snapshot.paymentAllocations,
        );
        await database.customStatement(
          'INSERT INTO zar_cash_entries (id, payload) VALUES (?, ?)',
          [entry.id, jsonEncode(entry.toMap())],
        );
      });

  Future<void> ensureReady() async {
    await database.ensureReady();
    await _seedMissingCoinTypes();
    await _seedMissingCurrencyTypes();
    await _seedMissingCashboxes();
  }

  Future<void> close() => database.close();

  Future<void> _insertAllocations(Iterable<ZarPaymentAllocation> rows) async {
    for (final row in rows) {
      await database
          .into(database.zarPaymentAllocations)
          .insert(
            ZarPaymentAllocationsCompanion.insert(
              settlementId: row.settlementId,
              targetType: row.targetType.name,
              targetId: row.targetId,
              amountToman: row.amount.wholeTomans,
            ),
          );
    }
  }

  @override
  Future<void> savePaymentAllocations(
    String settlementId,
    List<ZarPaymentAllocation> allocations,
  ) => database.transaction(() async {
    if (allocations.any((row) => row.settlementId != settlementId)) {
      throw const FormatException('Allocation source mismatch.');
    }
    final snapshot = await loadCompleteSnapshot();
    if (!snapshot.settlements.any((item) => item.id == settlementId)) {
      throw const FormatException('Allocation source is missing.');
    }
    final next = [
      ...snapshot.paymentAllocations.where(
        (row) => row.settlementId != settlementId,
      ),
      ...allocations,
    ];
    validateZarPaymentAllocations(
      deals: snapshot.deals,
      settlements: snapshot.settlements,
      allocations: next,
    );
    await (database.delete(
      database.zarPaymentAllocations,
    )..where((row) => row.settlementId.equals(settlementId))).go();
    await _insertAllocations(allocations);
  });

  @override
  Future<ZarDomainSnapshot> loadCompleteSnapshot() => database.transaction(
    () async {
      final people = await database.select(database.zarPeople).get();
      final deals = await database.select(database.zarDeals).get();
      final settlements = await database.select(database.zarSettlements).get();
      final allRulesQuery = database.select(database.zarReminderRules)
        ..orderBy([
          (row) => OrderingTerm.asc(row.settlementId),
          (row) => OrderingTerm.asc(row.position),
        ]);
      final rules = await allRulesQuery.get();
      final rulesBySettlement = _groupRules(rules);
      final dealCoinLines = _groupDealCoinLines(
        await (database.select(
          database.zarDealCoinLines,
        )..orderBy([(row) => OrderingTerm.asc(row.position)])).get(),
      );
      final settlementCoinLines = _groupSettlementCoinLines(
        await (database.select(
          database.zarSettlementCoinLines,
        )..orderBy([(row) => OrderingTerm.asc(row.position)])).get(),
      );
      final coinTypes = await database.select(database.zarCoinTypes).get();
      final currencyTypes = await database
          .select(database.zarCurrencyTypes)
          .get();
      final cashboxes = await database.select(database.zarCashboxes).get();
      return ZarDomainSnapshot(
        cashEntries:
            (await database
                    .customSelect('SELECT payload FROM zar_cash_entries')
                    .get())
                .map(
                  (row) => ZarCashEntry.fromMap(
                    Map<String, Object?>.from(
                      jsonDecode(row.read<String>('payload')) as Map,
                    ),
                  ),
                )
                .toList(),
        people: people.map(_personFromRow).toList(growable: false),
        deals: deals
            .map((row) => _dealFromRow(row, dealCoinLines[row.id]))
            .toList(growable: false),
        settlements: settlements
            .map(
              (row) => _settlementFromRow(
                row,
                rulesBySettlement[row.id],
                settlementCoinLines[row.id],
              ),
            )
            .toList(growable: false),
        coinTypes: coinTypes.map(_coinTypeFromRow).toList(growable: false),
        currencyTypes: currencyTypes
            .map(_currencyTypeFromRow)
            .toList(growable: false),
        cashboxes: cashboxes.map(_cashboxFromRow).toList(growable: false),
        paymentAllocations:
            (await database.select(database.zarPaymentAllocations).get())
                .map(
                  (row) => ZarPaymentAllocation(
                    settlementId: row.settlementId,
                    targetType: ZarPaymentAllocationTarget.values.byName(
                      row.targetType,
                    ),
                    targetId: row.targetId,
                    amount: ZarTomanAmount(row.amountToman),
                  ),
                )
                .toList(),
      );
    },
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
    _validateSnapshot(snapshot);
    validateZarPaymentAllocations(
      deals: snapshot.deals,
      settlements: snapshot.settlements,
      allocations: snapshot.paymentAllocations,
    );
    await database.transaction(() async {
      await database.customStatement('DELETE FROM zar_cash_entries');
      for (final entry in snapshot.cashEntries) {
        await database.customStatement(
          'INSERT INTO zar_cash_entries (id, payload) VALUES (?, ?)',
          [entry.id, jsonEncode(entry.toMap())],
        );
      }
      await database.delete(database.zarPaymentAllocations).go();
      await database.delete(database.zarReminderRules).go();
      await database.delete(database.zarSettlementCoinLines).go();
      await database.delete(database.zarDealCoinLines).go();
      await database.delete(database.zarSettlements).go();
      await database.delete(database.zarDeals).go();
      await database.delete(database.zarPeople).go();
      await database.delete(database.zarCoinTypes).go();
      await database.delete(database.zarCurrencyTypes).go();
      await database.delete(database.zarCashboxes).go();
      for (final person in snapshot.people) {
        await database.into(database.zarPeople).insert(_personToRow(person));
      }
      for (final deal in snapshot.deals) {
        await _insertDeal(deal);
      }
      for (final settlement in snapshot.settlements) {
        await _insertSettlement(settlement);
      }
      await _insertAllocations(snapshot.paymentAllocations);
      final catalog = snapshot.coinTypes.isEmpty
          ? zarInitialCoinTypes()
          : snapshot.coinTypes;
      for (final coinType in catalog) {
        await database
            .into(database.zarCoinTypes)
            .insert(_coinTypeToRow(coinType));
      }
      final currencyCatalog = snapshot.currencyTypes.isEmpty
          ? zarInitialCurrencyTypes()
          : snapshot.currencyTypes;
      for (final currencyType in currencyCatalog) {
        await database
            .into(database.zarCurrencyTypes)
            .insert(_currencyTypeToRow(currencyType));
      }
      final cashboxCatalog = snapshot.cashboxes.isEmpty
          ? zarInitialCashboxes()
          : snapshot.cashboxes;
      for (final cashbox in cashboxCatalog) {
        await database.into(database.zarCashboxes).insert(_cashboxToRow(cashbox));
      }
    });
  }

  @override
  Future<List<ZarPerson>> loadActivePeople({int limit = 100}) async {
    final query = database.select(database.zarPeople)
      ..where((row) => row.archived.equals(false))
      ..orderBy([(row) => OrderingTerm.desc(row.updatedAtMicros)])
      ..limit(limit);
    return (await query.get()).map(_personFromRow).toList(growable: false);
  }

  @override
  Future<List<ZarPerson>> loadArchivedPeople({int limit = 100}) async {
    final query = database.select(database.zarPeople)
      ..where((row) => row.archived.equals(true))
      ..orderBy([(row) => OrderingTerm.desc(row.updatedAtMicros)])
      ..limit(limit);
    return (await query.get()).map(_personFromRow).toList(growable: false);
  }

  @override
  Future<List<ZarSettlement>> loadOpenSettlements({
    required DateTime from,
    required DateTime through,
    int limit = 250,
  }) => _loadSettlements(
    where: (row) =>
        row.status.equals(ZarSettlementStatus.open.name) &
        row.scheduledAtMicros.isBiggerOrEqualValue(_micros(from)) &
        row.scheduledAtMicros.isSmallerThanValue(_micros(through)),
    ascending: true,
    limit: limit,
  );

  @override
  Future<List<ZarSettlement>> loadOverdueSettlements({
    required DateTime now,
    int limit = 100,
  }) => _loadSettlements(
    where: (row) =>
        row.status.equals(ZarSettlementStatus.open.name) &
        row.scheduledAtMicros.isSmallerThanValue(_micros(now)),
    ascending: true,
    limit: limit,
  );

  @override
  Future<List<ZarSettlement>> loadRecentSettlements({int limit = 250}) =>
      _loadSettlements(limit: limit);

  @override
  Future<List<ZarDeal>> loadRecentDeals({int limit = 250}) async {
    final query = database.select(database.zarDeals)
      ..orderBy([(row) => OrderingTerm.desc(row.dealAtMicros)])
      ..limit(limit);
    return _hydrateDeals(await query.get());
  }

  @override
  Future<List<ZarCoinType>> loadCoinTypes({
    bool includeArchived = false,
  }) async {
    final query = database.select(database.zarCoinTypes);
    if (!includeArchived) query.where((row) => row.archived.equals(false));
    query.orderBy([(row) => OrderingTerm.asc(row.name)]);
    return (await query.get()).map(_coinTypeFromRow).toList(growable: false);
  }

  @override
  Future<List<ZarSettlement>> loadPersonSettlements({
    required String personId,
    int limit = 100,
  }) => _loadSettlements(
    where: (row) => row.personId.equals(personId),
    limit: limit,
  );

  @override
  Future<List<ZarDeal>> loadPersonDeals({
    required String personId,
    int limit = 100,
  }) async {
    final query = database.select(database.zarDeals)
      ..where((row) => row.personId.equals(personId))
      ..orderBy([(row) => OrderingTerm.desc(row.dealAtMicros)])
      ..limit(limit);
    return _hydrateDeals(await query.get());
  }

  @override
  Future<void> savePerson(ZarPerson person, {String auditAction = 'edit'}) =>
      database
          .into(database.zarPeople)
          .insertOnConflictUpdate(_personToRow(person));

  @override
  Future<void> saveDeal(ZarDeal deal, {String auditAction = 'edit'}) =>
      database.transaction(() async {
        final snapshot = await loadCompleteSnapshot();
        validateCashEntries(
          entries: snapshot.cashEntries,
          deals: [...snapshot.deals.where((item) => item.id != deal.id), deal],
          settlements: snapshot.settlements,
        );
        validateZarPaymentAllocations(
          deals: [...snapshot.deals.where((item) => item.id != deal.id), deal],
          settlements: snapshot.settlements,
          allocations: snapshot.paymentAllocations,
        );
        await _upsertDeal(deal);
      });

  @override
  Future<void> saveSettlement(
    ZarSettlement settlement, {
    String auditAction = 'edit',
  }) => database.transaction(() async {
    final snapshot = await loadCompleteSnapshot();
    validateCashEntries(
      entries: snapshot.cashEntries,
      deals: snapshot.deals,
      settlements: [
        ...snapshot.settlements.where((item) => item.id != settlement.id),
        settlement,
      ],
    );
    validateZarPaymentAllocations(
      deals: snapshot.deals,
      settlements: [
        ...snapshot.settlements.where((item) => item.id != settlement.id),
        settlement,
      ],
      allocations: snapshot.paymentAllocations,
    );
    await database
        .into(database.zarSettlements)
        .insertOnConflictUpdate(_settlementToRow(settlement));
    await (database.delete(
      database.zarReminderRules,
    )..where((row) => row.settlementId.equals(settlement.id))).go();
    await _insertReminderRules(settlement);
    await (database.delete(
      database.zarSettlementCoinLines,
    )..where((row) => row.settlementId.equals(settlement.id))).go();
    await _insertSettlementCoinLines(settlement);
  });

  @override
  Future<void> saveCoinType(ZarCoinType coinType) => database
      .into(database.zarCoinTypes)
      .insertOnConflictUpdate(_coinTypeToRow(coinType));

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
    final query = database.select(database.zarCurrencyTypes);
    if (!includeArchived) query.where((row) => row.archived.equals(false));
    query.orderBy([(row) => OrderingTerm.asc(row.name)]);
    return (await query.get())
        .map(_currencyTypeFromRow)
        .toList(growable: false);
  }

  @override
  Future<void> saveCurrencyType(ZarCurrencyType currencyType) async {
    final duplicate =
        await (database.select(database.zarCurrencyTypes)..where(
              (row) =>
                  row.code.equals(currencyType.code) &
                  row.id.isNotIn([currencyType.id]),
            ))
            .getSingleOrNull();
    if (duplicate != null) {
      throw const FormatException('Currency code already exists.');
    }
    await database
        .into(database.zarCurrencyTypes)
        .insertOnConflictUpdate(_currencyTypeToRow(currencyType));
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
    final query = database.select(database.zarCashboxes);
    if (!includeArchived) query.where((row) => row.archived.equals(false));
    query.orderBy([(row) => OrderingTerm.asc(row.name)]);
    return (await query.get()).map(_cashboxFromRow).toList(growable: false);
  }

  @override
  Future<void> saveCashbox(ZarCashbox cashbox) => database
      .into(database.zarCashboxes)
      .insertOnConflictUpdate(_cashboxToRow(cashbox));

  @override
  Future<void> archiveCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: true, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> restoreCashbox(ZarCashbox cashbox) => saveCashbox(
    cashbox.copyWith(archived: false, updatedAt: DateTime.now().toUtc()),
  );

  @override
  Future<void> archivePerson(ZarPerson person) =>
      savePerson(_copyPerson(person, archived: true), auditAction: 'archive');

  @override
  Future<void> restorePerson(ZarPerson person) =>
      savePerson(_copyPerson(person, archived: false), auditAction: 'restore');

  Future<List<ZarSettlement>> _loadSettlements({
    Expression<bool> Function(ZarSettlements row)? where,
    bool ascending = false,
    required int limit,
  }) async {
    final query = database.select(database.zarSettlements);
    if (where != null) query.where(where);
    query
      ..orderBy([
        (row) => ascending
            ? OrderingTerm.asc(row.scheduledAtMicros)
            : OrderingTerm.desc(row.scheduledAtMicros),
      ])
      ..limit(limit);
    final rows = await query.get();
    if (rows.isEmpty) return const [];
    final ids = rows.map((row) => row.id).toList(growable: false);
    final ruleQuery = database.select(database.zarReminderRules)
      ..where((row) => row.settlementId.isIn(ids))
      ..orderBy([
        (row) => OrderingTerm.asc(row.settlementId),
        (row) => OrderingTerm.asc(row.position),
      ]);
    final rules = _groupRules(await ruleQuery.get());
    final coinQuery = database.select(database.zarSettlementCoinLines)
      ..where((row) => row.settlementId.isIn(ids))
      ..orderBy([(row) => OrderingTerm.asc(row.position)]);
    final coinLines = _groupSettlementCoinLines(await coinQuery.get());
    return rows
        .map((row) => _settlementFromRow(row, rules[row.id], coinLines[row.id]))
        .toList(growable: false);
  }

  Future<void> _insertSettlement(ZarSettlement settlement) async {
    await database
        .into(database.zarSettlements)
        .insert(_settlementToRow(settlement));
    await _insertReminderRules(settlement);
    await _insertSettlementCoinLines(settlement);
  }

  Future<void> _insertDeal(ZarDeal deal) async {
    await database.into(database.zarDeals).insert(_dealToRow(deal));
    await _insertDealCoinLines(deal);
  }

  Future<void> _upsertDeal(ZarDeal deal) async {
    await database
        .into(database.zarDeals)
        .insertOnConflictUpdate(_dealToRow(deal));
    await (database.delete(
      database.zarDealCoinLines,
    )..where((row) => row.dealId.equals(deal.id))).go();
    await _insertDealCoinLines(deal);
  }

  Future<List<ZarDeal>> _hydrateDeals(List<LocalDealRow> rows) async {
    if (rows.isEmpty) return const [];
    final query = database.select(database.zarDealCoinLines)
      ..where((row) => row.dealId.isIn(rows.map((e) => e.id)))
      ..orderBy([(row) => OrderingTerm.asc(row.position)]);
    final grouped = _groupDealCoinLines(await query.get());
    return rows
        .map((row) => _dealFromRow(row, grouped[row.id]))
        .toList(growable: false);
  }

  Future<void> _insertDealCoinLines(ZarDeal deal) async {
    if (deal.amount is! ZarCoinBundleAmount ||
        deal.pricing is! ZarCoinDealPricing) {
      return;
    }
    final amount = deal.amount as ZarCoinBundleAmount;
    final pricing = {
      for (final item in (deal.pricing as ZarCoinDealPricing).lines)
        item.lineId: item,
    };
    for (final (position, line) in amount.lines.indexed) {
      final value = pricing[line.id]!;
      await database
          .into(database.zarDealCoinLines)
          .insert(
            ZarDealCoinLinesCompanion.insert(
              dealId: deal.id,
              lineId: line.id,
              position: position,
              coinTypeId: line.coinTypeId,
              coinTypeNameSnapshot: line.coinTypeNameSnapshot,
              quantity: line.quantity,
              weightPerPieceGrams: Value(line.weightPerPieceGrams),
              fineness: Value(line.fineness),
              pricingMethod: value.method.name,
              unitPriceToman: value.unitPriceToman.wholeTomans,
              priceReferenceFineness: Value(value.priceReferenceFineness),
              rowTotalToman: value.rowTotalToman.wholeTomans,
            ),
          );
    }
  }

  Future<void> _insertSettlementCoinLines(ZarSettlement settlement) async {
    if (settlement.amount is! ZarCoinBundleAmount) return;
    final amount = settlement.amount as ZarCoinBundleAmount;
    final pricing = {
      for (final item
          in settlement.coinValuation?.lines ?? const <ZarCoinLinePricing>[])
        item.lineId: item,
    };
    for (final (position, line) in amount.lines.indexed) {
      final value = pricing[line.id];
      await database
          .into(database.zarSettlementCoinLines)
          .insert(
            ZarSettlementCoinLinesCompanion.insert(
              settlementId: settlement.id,
              lineId: line.id,
              position: position,
              coinTypeId: line.coinTypeId,
              coinTypeNameSnapshot: line.coinTypeNameSnapshot,
              quantity: line.quantity,
              weightPerPieceGrams: Value(line.weightPerPieceGrams),
              fineness: Value(line.fineness),
              pricingMethod: Value(value?.method.name),
              unitPriceToman: Value(value?.unitPriceToman.wholeTomans),
              priceReferenceFineness: Value(value?.priceReferenceFineness),
              rowTotalToman: Value(value?.rowTotalToman.wholeTomans),
            ),
          );
    }
  }

  Map<String, List<LocalDealCoinLineRow>> _groupDealCoinLines(
    List<LocalDealCoinLineRow> rows,
  ) {
    final result = <String, List<LocalDealCoinLineRow>>{};
    for (final row in rows) {
      result.putIfAbsent(row.dealId, () => []).add(row);
    }
    return result;
  }

  Map<String, List<LocalSettlementCoinLineRow>> _groupSettlementCoinLines(
    List<LocalSettlementCoinLineRow> rows,
  ) {
    final result = <String, List<LocalSettlementCoinLineRow>>{};
    for (final row in rows) {
      result.putIfAbsent(row.settlementId, () => []).add(row);
    }
    return result;
  }

  ZarCoinLine _coinLineFromDealRow(LocalDealCoinLineRow row) => ZarCoinLine(
    id: row.lineId,
    coinTypeId: row.coinTypeId,
    coinTypeNameSnapshot: row.coinTypeNameSnapshot,
    quantity: row.quantity,
    weightPerPieceGrams: row.weightPerPieceGrams,
    fineness: row.fineness,
  );
  ZarCoinLine _coinLineFromSettlementRow(LocalSettlementCoinLineRow row) =>
      ZarCoinLine(
        id: row.lineId,
        coinTypeId: row.coinTypeId,
        coinTypeNameSnapshot: row.coinTypeNameSnapshot,
        quantity: row.quantity,
        weightPerPieceGrams: row.weightPerPieceGrams,
        fineness: row.fineness,
      );
  ZarCoinLinePricing _coinPricingFromDealRow(LocalDealCoinLineRow row) =>
      ZarCoinLinePricing(
        lineId: row.lineId,
        method: ZarCoinPricingMethod.values.byName(row.pricingMethod),
        unitPriceToman: ZarTomanAmount(row.unitPriceToman),
        priceReferenceFineness: row.priceReferenceFineness,
        rowTotalToman: ZarTomanAmount(row.rowTotalToman),
      );
  ZarCoinLinePricing _coinPricingFromSettlementRow(
    LocalSettlementCoinLineRow row,
  ) => ZarCoinLinePricing(
    lineId: row.lineId,
    method: ZarCoinPricingMethod.values.byName(row.pricingMethod!),
    unitPriceToman: ZarTomanAmount(row.unitPriceToman!),
    priceReferenceFineness: row.priceReferenceFineness,
    rowTotalToman: ZarTomanAmount(row.rowTotalToman!),
  );

  ZarCoinType _coinTypeFromRow(LocalCoinTypeRow row) => ZarCoinType(
    id: row.id,
    name: row.name,
    category: ZarCoinCategory.values.byName(row.category),
    defaultWeightGrams: row.defaultWeightGrams,
    defaultFineness: row.defaultFineness,
    defaultPricingMethod: ZarCoinPricingMethod.values.byName(
      row.defaultPricingMethod,
    ),
    archived: row.archived,
    createdAt: _date(row.createdAtMicros),
    updatedAt: _date(row.updatedAtMicros),
  );
  ZarCoinTypesCompanion _coinTypeToRow(ZarCoinType value) =>
      ZarCoinTypesCompanion.insert(
        id: value.id,
        name: value.name,
        category: value.category.name,
        defaultWeightGrams: Value(value.defaultWeightGrams),
        defaultFineness: Value(value.defaultFineness),
        defaultPricingMethod: value.defaultPricingMethod.name,
        archived: Value(value.archived),
        createdAtMicros: _micros(value.createdAt),
        updatedAtMicros: _micros(value.updatedAt),
      );

  ZarCurrencyType _currencyTypeFromRow(LocalCurrencyTypeRow row) =>
      ZarCurrencyType(
        id: row.id,
        name: row.name,
        code: row.code,
        archived: row.archived,
        createdAt: _date(row.createdAtMicros),
        updatedAt: _date(row.updatedAtMicros),
      );

  ZarCurrencyTypesCompanion _currencyTypeToRow(ZarCurrencyType value) =>
      ZarCurrencyTypesCompanion.insert(
        id: value.id,
        name: value.name,
        code: value.code,
        archived: Value(value.archived),
        createdAtMicros: _micros(value.createdAt),
        updatedAtMicros: _micros(value.updatedAt),
      );

  Future<void> _seedMissingCoinTypes() async {
    final existing = (await database.select(database.zarCoinTypes).get())
        .map((e) => e.id)
        .toSet();
    for (final seed in zarInitialCoinTypes()) {
      if (!existing.contains(seed.id)) {
        await database.into(database.zarCoinTypes).insert(_coinTypeToRow(seed));
      }
    }
  }

  Future<void> _seedMissingCurrencyTypes() async {
    final existing = (await database.select(database.zarCurrencyTypes).get())
        .map((e) => e.id)
        .toSet();
    for (final seed in zarInitialCurrencyTypes()) {
      if (!existing.contains(seed.id)) {
        await database
            .into(database.zarCurrencyTypes)
            .insert(_currencyTypeToRow(seed));
      }
    }
  }

  Future<void> _seedMissingCashboxes() async {
    final existing = (await database.select(database.zarCashboxes).get())
        .map((e) => e.id)
        .toSet();
    // Multi-workspace: never invent legacy `cashbox-main` beside tills that
    // already came from a cloud snapshot (global PK / switch crash).
    if (existing.isNotEmpty) return;
    for (final seed in zarInitialCashboxes()) {
      if (!existing.contains(seed.id)) {
        await database.into(database.zarCashboxes).insert(_cashboxToRow(seed));
      }
    }
  }

  ZarCashbox _cashboxFromRow(LocalCashboxRow row) => ZarCashbox(
    id: row.id,
    name: row.name,
    archived: row.archived,
    createdAt: _date(row.createdAtMicros),
    updatedAt: _date(row.updatedAtMicros),
    createdBy: row.createdBy,
  );

  ZarCashboxesCompanion _cashboxToRow(ZarCashbox value) =>
      ZarCashboxesCompanion.insert(
        id: value.id,
        name: value.name,
        archived: Value(value.archived),
        createdAtMicros: _micros(value.createdAt),
        updatedAtMicros: _micros(value.updatedAt),
        createdBy: Value(value.createdBy),
      );

  Future<void> _insertReminderRules(ZarSettlement settlement) async {
    for (final (position, rule) in settlement.reminderPlan.rules.indexed) {
      await database
          .into(database.zarReminderRules)
          .insert(
            ZarReminderRulesCompanion.insert(
              settlementId: settlement.id,
              ruleId: rule.id,
              position: position,
              type: rule.type.name,
              minutesBefore: Value(rule.minutesBefore),
              customAtMicros: Value(
                rule.customAt == null ? null : _micros(rule.customAt!),
              ),
              enabled: rule.enabled,
            ),
          );
    }
  }

  Map<String, List<LocalReminderRuleRow>> _groupRules(
    List<LocalReminderRuleRow> rows,
  ) {
    final grouped = <String, List<LocalReminderRuleRow>>{};
    for (final row in rows) {
      grouped.putIfAbsent(row.settlementId, () => []).add(row);
    }
    return grouped;
  }

  ZarPerson _personFromRow(LocalPersonRow row) => ZarPerson(
    id: row.id,
    displayName: row.displayName,
    phone: row.phone,
    note: row.note,
    archived: row.archived,
    createdAt: _date(row.createdAtMicros),
    updatedAt: _date(row.updatedAtMicros),
    createdBy: row.createdBy,
  );

  ZarDeal _dealFromRow(
    LocalDealRow row,
    List<LocalDealCoinLineRow>? coinRows,
  ) => ZarDeal(
    id: row.id,
    businessId: row.businessId,
    type: ZarDealType.values.byName(row.type),
    personId: row.personId,
    amount: row.assetType == ZarAssetType.coin.name
        ? ZarCoinBundleAmount(
            (coinRows ?? const []).map(_coinLineFromDealRow).toList(),
          )
        : _amountFromColumns(
            assetType: row.assetType,
            goldDecimal: row.goldDecimal,
            goldUnit: row.goldUnit,
            goldPurity: row.goldPurity,
            currencyCode: row.currencyCode,
            currencyMinorUnits: row.currencyMinorUnits,
            currencyMinorUnitScale: row.currencyMinorUnitScale,
          ),
    pricing: row.assetType == ZarAssetType.coin.name
        ? ZarCoinDealPricing(
            lines: (coinRows ?? const []).map(_coinPricingFromDealRow).toList(),
          )
        : _dealPricingFromColumns(
            kind: row.pricingKind,
            assetType: row.assetType,
            goldFineness: row.goldFineness,
            goldFinenessDecimal: row.goldFinenessDecimal,
            goldPriceReferenceFineness: row.goldPriceReferenceFineness,
            goldInputDecimal: row.goldInputDecimal,
            goldInputUnit: row.goldInputUnit,
            goldPriceUnit: row.goldPriceUnit,
            tomanRateDecimal: row.tomanRateDecimal,
            totalToman: row.totalToman,
          ),
    dealAt: _date(row.dealAtMicros),
    status: ZarDealStatus.values.byName(row.status),
    note: row.note,
    createdBy: row.createdBy,
    createdAt: _date(row.createdAtMicros),
    updatedAt: _date(row.updatedAtMicros),
    cashboxId: row.cashboxId,
  );

  ZarSettlement _settlementFromRow(
    LocalSettlementRow row,
    List<LocalReminderRuleRow>? rules,
    List<LocalSettlementCoinLineRow>? coinRows,
  ) {
    final reminderRules = (rules ?? const <LocalReminderRuleRow>[])
        .map(_reminderRuleFromRow)
        .toList(growable: false);
    return ZarSettlement(
      id: row.id,
      businessId: row.businessId,
      dealId: row.dealId,
      personId: row.personId,
      direction: ZarSettlementDirection.values.byName(row.direction),
      amount: row.assetType == ZarAssetType.coin.name
          ? ZarCoinBundleAmount(
              (coinRows ?? const []).map(_coinLineFromSettlementRow).toList(),
            )
          : _amountFromColumns(
              assetType: row.assetType,
              goldDecimal: row.goldDecimal,
              goldUnit: row.goldUnit,
              goldPurity: row.goldPurity,
              currencyCode: row.currencyCode,
              currencyMinorUnits: row.currencyMinorUnits,
              currencyMinorUnitScale: row.currencyMinorUnitScale,
            ),
      scheduledAt: _date(row.scheduledAtMicros),
      hasTime: row.hasTime,
      status: ZarSettlementStatus.values.byName(row.status),
      reminderPlan: ZarReminderPlan(
        rules: reminderRules,
        snoozedUntil: row.snoozedUntilMicros == null
            ? null
            : _date(row.snoozedUntilMicros!),
      ),
      coinValuation:
          (coinRows ?? const []).any((item) => item.pricingMethod != null)
          ? ZarCoinSettlementValuation(
              lines: coinRows!
                  .where((item) => item.pricingMethod != null)
                  .map(_coinPricingFromSettlementRow)
                  .toList(),
            )
          : null,
      completedAt: row.completedAtMicros == null
          ? null
          : _date(row.completedAtMicros!),
      completedBy: row.completedBy,
      note: row.note,
      createdBy: row.createdBy,
      createdAt: _date(row.createdAtMicros),
      updatedAt: _date(row.updatedAtMicros),
      cashboxId: row.cashboxId,
    );
  }

  ZarPeopleCompanion _personToRow(ZarPerson person) =>
      ZarPeopleCompanion.insert(
        id: person.id,
        displayName: person.displayName,
        phone: Value(person.phone),
        note: Value(person.note),
        archived: Value(person.archived),
        createdAtMicros: _micros(person.createdAt),
        updatedAtMicros: _micros(person.updatedAt),
        createdBy: person.createdBy,
      );

  ZarDealsCompanion _dealToRow(ZarDeal deal) {
    final pricing = deal.pricing;
    final persistedAmount = switch (pricing) {
      ZarGoldDealPricing(
        :final normalizedWeightGrams,
        :final fineness,
      ) =>
        ZarGoldAssetAmount(
          ZarGoldQuantity(
            decimal: normalizedWeightGrams,
            unit: ZarGoldUnit.gram,
            purity: fineness,
          ),
        ),
      ZarSilverDealPricing(
        :final normalizedWeightGrams,
        :final fineness,
      ) =>
        ZarSilverAssetAmount(
          ZarSilverQuantity(
            decimal: normalizedWeightGrams,
            unit: ZarGoldUnit.gram,
            purity: fineness,
          ),
        ),
      _ => deal.amount,
    };
    final amount = _amountColumns(persistedAmount);
    final metalFineness = switch (pricing) {
      ZarGoldDealPricing(:final fineness) ||
      ZarSilverDealPricing(:final fineness) => fineness,
      _ => null,
    };
    final metalPriceReference = switch (pricing) {
      ZarGoldDealPricing(:final priceReferenceFineness) ||
      ZarSilverDealPricing(:final priceReferenceFineness) =>
        priceReferenceFineness,
      _ => null,
    };
    final metalInputWeight = switch (pricing) {
      ZarGoldDealPricing(:final inputWeight) ||
      ZarSilverDealPricing(:final inputWeight) => inputWeight,
      _ => null,
    };
    final metalInputUnit = switch (pricing) {
      ZarGoldDealPricing(:final inputWeightUnit) ||
      ZarSilverDealPricing(:final inputWeightUnit) =>
        inputWeightUnit.name,
      _ => null,
    };
    final metalPriceUnit = switch (pricing) {
      ZarGoldDealPricing(:final priceUnit) ||
      ZarSilverDealPricing(:final priceUnit) => priceUnit.name,
      _ => null,
    };
    return ZarDealsCompanion.insert(
      id: deal.id,
      businessId: deal.businessId,
      type: deal.type.name,
      personId: deal.personId,
      assetType: deal.amount.assetType.name,
      goldDecimal: Value(amount.goldDecimal),
      goldUnit: Value(amount.goldUnit),
      goldPurity: Value(amount.goldPurity),
      currencyCode: Value(amount.currencyCode),
      currencyMinorUnits: Value(amount.currencyMinorUnits),
      currencyMinorUnitScale: Value(amount.currencyMinorUnitScale),
      pricingKind: Value(switch (pricing) {
        null => null,
        ZarGoldDealPricing() => 'gold',
        ZarSilverDealPricing() => 'silver',
        ZarCurrencyDealPricing() => 'currency',
        ZarCoinDealPricing() => 'coin',
      }),
      goldFineness: Value(
        metalFineness != null && !metalFineness.contains('.')
            ? int.parse(metalFineness)
            : null,
      ),
      goldFinenessDecimal: Value(metalFineness),
      goldPriceReferenceFineness: Value(metalPriceReference),
      goldInputDecimal: Value(metalInputWeight),
      goldInputUnit: Value(metalInputUnit),
      goldPriceUnit: Value(metalPriceUnit),
      tomanRateDecimal: Value(switch (pricing) {
        ZarGoldDealPricing() =>
          pricing.pricePerUnitToman.wholeTomans.toString(),
        ZarSilverDealPricing() =>
          pricing.pricePerUnitToman.wholeTomans.toString(),
        ZarCurrencyDealPricing() => pricing.tomanPerUnit,
        ZarCoinDealPricing() => null,
        null => null,
      }),
      totalToman: Value(pricing?.totalToman.wholeTomans),
      dealAtMicros: _micros(deal.dealAt),
      status: deal.status.name,
      note: Value(deal.note),
      createdBy: deal.createdBy,
      createdAtMicros: _micros(deal.createdAt),
      updatedAtMicros: _micros(deal.updatedAt),
      cashboxId: Value(deal.cashboxId),
    );
  }

  ZarDealPricing? _dealPricingFromColumns({
    required String? kind,
    required String assetType,
    required int? goldFineness,
    required String? goldFinenessDecimal,
    required String? goldPriceReferenceFineness,
    required String? goldInputDecimal,
    required String? goldInputUnit,
    required String? goldPriceUnit,
    required String? tomanRateDecimal,
    required int? totalToman,
  }) {
    if (kind == null) return null;
    if (totalToman == null) {
      throw const FormatException('Stored deal pricing is incomplete.');
    }
    // Manufactured ops may omit toman_rate_decimal (total-only); other kinds
    // still require an explicit rate.
    if (tomanRateDecimal == null && kind != 'manufacturedGold') {
      throw const FormatException('Stored deal pricing is incomplete.');
    }
    // Pre-20106 mirrors stored silver pricing as kind "coin". Repair on read.
    // Manufactured ops rows use pricingKind "manufacturedGold" with total toman;
    // decode as gold pricing for local snapshot compatibility (ledger is SoT).
    final resolvedKind =
        kind == 'coin' && assetType == ZarAssetType.silver.name
        ? 'silver'
        : (kind == 'manufacturedGold' ? 'gold' : kind);
    if (resolvedKind == 'gold' || resolvedKind == 'silver') {
      final fineness =
          goldFinenessDecimal ??
          goldFineness?.toString() ??
          (resolvedKind == 'silver'
              ? zarDefaultSilverFineness
              : (kind == 'manufacturedGold' ? '750' : null));
      if (fineness == null) {
        throw FormatException('Stored $resolvedKind fineness is missing.');
      }
      final rateRaw = tomanRateDecimal ?? totalToman.toString();
      final pricePerUnit = ZarTomanAmount(int.parse(rateRaw));
      final total = ZarTomanAmount(totalToman);
      final inputWeight = goldInputDecimal ?? '1';
      final inputUnit = ZarGoldUnit.values.byName(
        goldInputUnit ?? ZarGoldUnit.gram.name,
      );
      final priceUnit = ZarGoldUnit.values.byName(
        goldPriceUnit ?? ZarGoldUnit.gram.name,
      );
      if (resolvedKind == 'silver') {
        return ZarSilverDealPricing(
          fineness: fineness,
          priceReferenceFineness: goldPriceReferenceFineness ?? fineness,
          inputWeight: inputWeight,
          inputWeightUnit: inputUnit,
          priceUnit: priceUnit,
          pricePerUnitToman: pricePerUnit,
          totalToman: total,
        );
      }
      return ZarGoldDealPricing(
        fineness: fineness,
        priceReferenceFineness: goldPriceReferenceFineness ?? fineness,
        inputWeight: inputWeight,
        inputWeightUnit: inputUnit,
        priceUnit: priceUnit,
        pricePerUnitToman: pricePerUnit,
        totalToman: total,
      );
    }
    if (resolvedKind == 'currency') {
      return ZarCurrencyDealPricing(
        tomanPerUnit: tomanRateDecimal!,
        totalToman: ZarTomanAmount(totalToman),
      );
    }
    throw FormatException('Unsupported stored deal pricing kind: $resolvedKind');
  }

  ZarSettlementsCompanion _settlementToRow(ZarSettlement settlement) {
    final amount = _amountColumns(settlement.amount);
    return ZarSettlementsCompanion.insert(
      id: settlement.id,
      businessId: settlement.businessId,
      dealId: Value(settlement.dealId),
      personId: settlement.personId,
      direction: settlement.direction.name,
      assetType: settlement.amount.assetType.name,
      goldDecimal: Value(amount.goldDecimal),
      goldUnit: Value(amount.goldUnit),
      goldPurity: Value(amount.goldPurity),
      currencyCode: Value(amount.currencyCode),
      currencyMinorUnits: Value(amount.currencyMinorUnits),
      currencyMinorUnitScale: Value(amount.currencyMinorUnitScale),
      scheduledAtMicros: _micros(settlement.scheduledAt),
      hasTime: settlement.hasTime,
      status: settlement.status.name,
      snoozedUntilMicros: Value(
        settlement.reminderPlan.snoozedUntil == null
            ? null
            : _micros(settlement.reminderPlan.snoozedUntil!),
      ),
      completedAtMicros: Value(
        settlement.completedAt == null
            ? null
            : _micros(settlement.completedAt!),
      ),
      completedBy: Value(settlement.completedBy),
      note: Value(settlement.note),
      createdBy: settlement.createdBy,
      createdAtMicros: _micros(settlement.createdAt),
      updatedAtMicros: _micros(settlement.updatedAt),
      cashboxId: Value(settlement.cashboxId),
    );
  }

  ZarReminderRule _reminderRuleFromRow(LocalReminderRuleRow row) {
    final type = ZarReminderRuleType.values.byName(row.type);
    if (type == ZarReminderRuleType.offset) {
      final minutes = row.minutesBefore;
      if (minutes == null || minutes <= 0) {
        throw const FormatException('Invalid persisted reminder offset.');
      }
      return ZarReminderRule.offset(
        id: row.ruleId,
        minutesBefore: minutes,
        enabled: row.enabled,
      );
    }
    if (row.customAtMicros == null) {
      throw const FormatException('Invalid persisted custom reminder.');
    }
    return ZarReminderRule.custom(
      id: row.ruleId,
      customAt: _date(row.customAtMicros!),
      enabled: row.enabled,
    );
  }

  ZarAssetAmount _amountFromColumns({
    required String assetType,
    required String? goldDecimal,
    required String? goldUnit,
    required String? goldPurity,
    required String? currencyCode,
    required int? currencyMinorUnits,
    required int? currencyMinorUnitScale,
  }) {
    final type = ZarAssetType.values.byName(assetType);
    if (type == ZarAssetType.coin) {
      throw const FormatException('Coin amount requires child rows.');
    }
    if (type == ZarAssetType.gold ||
        type == ZarAssetType.manufacturedGold) {
      if (goldDecimal == null || goldUnit == null) {
        throw const FormatException('Invalid persisted gold amount.');
      }
      // Manufactured ops rows reuse gold weight columns; gold_purity often holds
      // the piece/SKU id, not assay fineness. Canonical mgold identity is in the
      // ledger — use a stable assay placeholder so ZarDeal decode can proceed.
      final purity = type == ZarAssetType.manufacturedGold
          ? '750'
          : goldPurity;
      return ZarGoldAssetAmount(
        ZarGoldQuantity(
          decimal: goldDecimal,
          unit: ZarGoldUnit.values.byName(goldUnit),
          purity: purity,
        ),
      );
    }
    if (type == ZarAssetType.jewelry) {
      if (goldPurity == null || goldPurity.trim().isEmpty) {
        throw const FormatException('Invalid persisted jewelry amount.');
      }
      final unit = (goldUnit ?? '').trim();
      final parts = unit.split('|');
      if (parts.length != 4 || parts.first != 'piece') {
        throw const FormatException(
          'ویژگی فلز و سنگ قطعه جواهر در ذخیره عملیاتی موجود نیست.',
        );
      }
      return ZarJewelryAssetAmount(
        ZarJewelryQuantity(
          pieceId: goldPurity,
          pieceCount: goldDecimal ?? '1',
          metalNetGrams: parts[1],
          stoneCarats: parts[2],
          metalFineness: parts[3],
        ),
      );
    }
    if (type == ZarAssetType.silver) {
      if (goldDecimal == null || goldUnit == null) {
        throw const FormatException('Invalid persisted silver amount.');
      }
      return ZarSilverAssetAmount(
        ZarSilverQuantity(
          decimal: goldDecimal,
          unit: ZarGoldUnit.values.byName(goldUnit),
          purity: goldPurity,
        ),
      );
    }
    if (currencyCode == null ||
        currencyMinorUnits == null ||
        currencyMinorUnitScale == null) {
      throw const FormatException('Invalid persisted currency amount.');
    }
    return ZarCurrencyAssetAmount(
      ZarCurrencyAmount(
        code: currencyCode,
        minorUnits: currencyMinorUnits,
        minorUnitScale: currencyMinorUnitScale,
      ),
    );
  }

  _AmountColumns _amountColumns(ZarAssetAmount amount) {
    return switch (amount) {
      ZarGoldAssetAmount(:final value) => _AmountColumns(
        goldDecimal: value.decimal,
        goldUnit: value.unit.name,
        goldPurity: value.purity,
      ),
      ZarSilverAssetAmount(:final value) => _AmountColumns(
        goldDecimal: value.decimal,
        goldUnit: value.unit.name,
        goldPurity: value.purity ?? zarDefaultSilverFineness,
      ),
      ZarCurrencyAssetAmount(:final value) => _AmountColumns(
        currencyCode: value.code,
        currencyMinorUnits: value.minorUnits,
        currencyMinorUnitScale: value.minorUnitScale,
      ),
      ZarCoinBundleAmount() => const _AmountColumns(),
      ZarJewelryAssetAmount(:final value) => _AmountColumns(
        goldDecimal: value.pieceCount,
        goldUnit:
            'piece|${value.metalNetGrams}|${value.stoneCarats}|${value.metalFineness}',
        goldPurity: value.pieceId,
      ),
    };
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

  void _validateSnapshot(ZarDomainSnapshot snapshot) {
    final people = snapshot.people.map((item) => item.id).toSet();
    final deals = snapshot.deals.map((item) => item.id).toSet();
    final settlements = snapshot.settlements.map((item) => item.id).toSet();
    final coinTypes = snapshot.coinTypes.map((item) => item.id).toSet();
    final currencyTypes = snapshot.currencyTypes.map((item) => item.id).toSet();
    final currencyCodes = snapshot.currencyTypes
        .map((item) => item.code)
        .toSet();
    if (people.length != snapshot.people.length ||
        deals.length != snapshot.deals.length ||
        settlements.length != snapshot.settlements.length ||
        coinTypes.length != snapshot.coinTypes.length ||
        currencyTypes.length != snapshot.currencyTypes.length ||
        currencyCodes.length != snapshot.currencyTypes.length) {
      throw const FormatException('Snapshot contains duplicate identifiers.');
    }
    for (final deal in snapshot.deals) {
      if (!people.contains(deal.personId)) {
        throw FormatException('Deal ${deal.id} references an unknown person.');
      }
      if (deal.amount is ZarCoinBundleAmount) {
        for (final line in (deal.amount as ZarCoinBundleAmount).lines) {
          if (snapshot.coinTypes.isNotEmpty &&
              !coinTypes.contains(line.coinTypeId)) {
            throw FormatException(
              'Deal ${deal.id} references an unknown coin type.',
            );
          }
        }
      }
    }
    for (final settlement in snapshot.settlements) {
      if (!people.contains(settlement.personId)) {
        throw FormatException(
          'Settlement ${settlement.id} references an unknown person.',
        );
      }
      if (settlement.amount is ZarCoinBundleAmount) {
        for (final line in (settlement.amount as ZarCoinBundleAmount).lines) {
          if (snapshot.coinTypes.isNotEmpty &&
              !coinTypes.contains(line.coinTypeId)) {
            throw FormatException(
              'Settlement ${settlement.id} references an unknown coin type.',
            );
          }
        }
      }
      if (settlement.dealId != null && !deals.contains(settlement.dealId)) {
        throw FormatException(
          'Settlement ${settlement.id} references an unknown deal.',
        );
      }
    }
  }

  int _micros(DateTime value) => value.toUtc().microsecondsSinceEpoch;
  DateTime _date(int micros) =>
      DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
}

class _AmountColumns {
  const _AmountColumns({
    this.goldDecimal,
    this.goldUnit,
    this.goldPurity,
    this.currencyCode,
    this.currencyMinorUnits,
    this.currencyMinorUnitScale,
  });

  final String? goldDecimal;
  final String? goldUnit;
  final String? goldPurity;
  final String? currencyCode;
  final int? currencyMinorUnits;
  final int? currencyMinorUnitScale;
}

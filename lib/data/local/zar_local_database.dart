import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/zar_domain_models.dart';
import 'zar_accounting_ddl.dart';
import 'zar_local_db_encryption.dart';
import 'zar_local_db_key_store.dart';

part 'zar_local_database.g.dart';

@DataClassName('LocalPersonRow')
class ZarPeople extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get note => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();
  TextColumn get createdBy => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalDealRow')
class ZarDeals extends Table {
  TextColumn get id => text()();
  TextColumn get businessId => text()();
  TextColumn get type => text()();
  TextColumn get personId => text().references(ZarPeople, #id)();
  TextColumn get assetType => text()();
  TextColumn get goldDecimal => text().nullable()();
  TextColumn get goldUnit => text().nullable()();
  TextColumn get goldPurity => text().nullable()();
  TextColumn get currencyCode => text().nullable()();
  IntColumn get currencyMinorUnits => integer().nullable()();
  IntColumn get currencyMinorUnitScale => integer().nullable()();
  TextColumn get pricingKind => text().nullable()();
  IntColumn get goldFineness => integer().nullable()();
  TextColumn get goldFinenessDecimal => text().nullable()();
  TextColumn get goldPriceReferenceFineness => text().nullable()();
  TextColumn get goldInputDecimal => text().nullable()();
  TextColumn get goldInputUnit => text().nullable()();
  TextColumn get goldPriceUnit => text().nullable()();
  TextColumn get tomanRateDecimal => text().nullable()();
  IntColumn get totalToman => integer().nullable()();
  IntColumn get dealAtMicros => integer()();
  TextColumn get status => text()();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text()();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();
  TextColumn get cashboxId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalSettlementRow')
class ZarSettlements extends Table {
  TextColumn get id => text()();
  TextColumn get businessId => text()();
  TextColumn get dealId => text().nullable().references(
    ZarDeals,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get personId => text().references(ZarPeople, #id)();
  TextColumn get direction => text()();
  TextColumn get assetType => text()();
  TextColumn get goldDecimal => text().nullable()();
  TextColumn get goldUnit => text().nullable()();
  TextColumn get goldPurity => text().nullable()();
  TextColumn get currencyCode => text().nullable()();
  IntColumn get currencyMinorUnits => integer().nullable()();
  IntColumn get currencyMinorUnitScale => integer().nullable()();
  IntColumn get scheduledAtMicros => integer()();
  BoolColumn get hasTime => boolean()();
  TextColumn get status => text()();
  IntColumn get snoozedUntilMicros => integer().nullable()();
  IntColumn get completedAtMicros => integer().nullable()();
  TextColumn get completedBy => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text()();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();
  TextColumn get cashboxId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalReminderRuleRow')
class ZarReminderRules extends Table {
  TextColumn get settlementId =>
      text().references(ZarSettlements, #id, onDelete: KeyAction.cascade)();
  TextColumn get ruleId => text()();
  IntColumn get position => integer()();
  TextColumn get type => text()();
  IntColumn get minutesBefore => integer().nullable()();
  IntColumn get customAtMicros => integer().nullable()();
  BoolColumn get enabled => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {settlementId, ruleId};
}

@DataClassName('LocalCoinTypeRow')
class ZarCoinTypes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get category => text()();
  TextColumn get defaultWeightGrams => text().nullable()();
  TextColumn get defaultFineness => text().nullable()();
  TextColumn get defaultPricingMethod => text()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalCashboxRow')
class ZarCashboxes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalCurrencyTypeRow')
class ZarCurrencyTypes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get code => text()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LocalDealCoinLineRow')
class ZarDealCoinLines extends Table {
  TextColumn get dealId =>
      text().references(ZarDeals, #id, onDelete: KeyAction.cascade)();
  TextColumn get lineId => text()();
  IntColumn get position => integer()();
  TextColumn get coinTypeId => text()();
  TextColumn get coinTypeNameSnapshot => text()();
  IntColumn get quantity => integer()();
  TextColumn get weightPerPieceGrams => text().nullable()();
  TextColumn get fineness => text().nullable()();
  TextColumn get pricingMethod => text()();
  IntColumn get unitPriceToman => integer()();
  TextColumn get priceReferenceFineness => text().nullable()();
  IntColumn get rowTotalToman => integer()();
  @override
  Set<Column<Object>> get primaryKey => {dealId, lineId};
}

@DataClassName('LocalSettlementCoinLineRow')
class ZarSettlementCoinLines extends Table {
  TextColumn get settlementId =>
      text().references(ZarSettlements, #id, onDelete: KeyAction.cascade)();
  TextColumn get lineId => text()();
  IntColumn get position => integer()();
  TextColumn get coinTypeId => text()();
  TextColumn get coinTypeNameSnapshot => text()();
  IntColumn get quantity => integer()();
  TextColumn get weightPerPieceGrams => text().nullable()();
  TextColumn get fineness => text().nullable()();
  TextColumn get pricingMethod => text().nullable()();
  IntColumn get unitPriceToman => integer().nullable()();
  TextColumn get priceReferenceFineness => text().nullable()();
  IntColumn get rowTotalToman => integer().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {settlementId, lineId};
}

@DataClassName('LocalMetadataRow')
class ZarLocalMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DataClassName('LocalPaymentAllocationRow')
class ZarPaymentAllocations extends Table {
  TextColumn get settlementId => text().references(ZarSettlements, #id)();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  IntColumn get amountToman => integer()();

  @override
  Set<Column<Object>> get primaryKey => {settlementId, targetType, targetId};
}

@DataClassName('ZarSyncOutboxEntryRow')
class ZarSyncOutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get op => text()();
  TextColumn get payloadJson => text()();
  IntColumn get baseRevision => integer()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get lastError => text().nullable()();
  IntColumn get createdAtMicros => integer()();
  IntColumn get updatedAtMicros => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    ZarPeople,
    ZarDeals,
    ZarSettlements,
    ZarReminderRules,
    ZarLocalMetadata,
    ZarCoinTypes,
    ZarDealCoinLines,
    ZarSettlementCoinLines,
    ZarPaymentAllocations,
    ZarCurrencyTypes,
    ZarCashboxes,
    ZarSyncOutboxEntries,
  ],
)
class ZarLocalDatabase extends _$ZarLocalDatabase {
  ZarLocalDatabase(super.executor);

  /// Plaintext local DB (tests, debug, non-Android). Prefer [openForDevice]
  /// for production Android release builds.
  ZarLocalDatabase.defaults() : super(driftDatabase(name: 'zar_plus_local'));

  /// Device opener: encrypted on Android release (ADR Option A), else plaintext.
  static Future<ZarLocalDatabase> openForDevice({
    ZarLocalDbKeyStore? keyStore,
    bool forcePlaintext = false,
  }) async {
    final executor = await openZarLocalQueryExecutor(
      keyStore: keyStore,
      forcePlaintext: forcePlaintext,
    );
    final db = ZarLocalDatabase(executor);
    // First touch creates the on-disk file; then optional QA diag can probe it.
    await db.customSelect('SELECT 1').get();
    await zarMaybeWriteEncryptionDiagForDevice(forcePlaintext: forcePlaintext);
    return db;
  }

  static const currentSchemaVersion = 12;

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createCashJournal();
      await _createAccountingTables();
      await into(zarLocalMetadata).insert(
        ZarLocalMetadataCompanion.insert(
          key: 'domain_schema_version',
          value: '12',
        ),
      );
      await _seedDefaultCashboxes();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(zarDeals, zarDeals.pricingKind);
        await migrator.addColumn(zarDeals, zarDeals.goldFineness);
        await migrator.addColumn(zarDeals, zarDeals.tomanRateDecimal);
        await migrator.addColumn(zarDeals, zarDeals.totalToman);
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('2')));
      }
      if (from < 3) {
        await migrator.addColumn(zarDeals, zarDeals.goldInputDecimal);
        await migrator.addColumn(zarDeals, zarDeals.goldInputUnit);
        await migrator.addColumn(zarDeals, zarDeals.goldPriceUnit);
        final oldGoldDeals = await (select(
          zarDeals,
        )..where((row) => row.assetType.equals(ZarAssetType.gold.name))).get();
        for (final row in oldGoldDeals) {
          final originalDecimal = row.goldDecimal;
          final originalUnitName = row.goldUnit;
          if (originalDecimal == null || originalUnitName == null) continue;
          final originalUnit = ZarGoldUnit.values.byName(originalUnitName);
          if (originalUnit != ZarGoldUnit.gram &&
              originalUnit != ZarGoldUnit.mesghal) {
            continue;
          }
          await (update(
            zarDeals,
          )..where((deal) => deal.id.equals(row.id))).write(
            ZarDealsCompanion(
              goldDecimal: Value(
                zarGoldWeightInGrams(originalDecimal, originalUnit),
              ),
              goldUnit: Value(ZarGoldUnit.gram.name),
              goldInputDecimal: Value(originalDecimal),
              goldInputUnit: Value(originalUnit.name),
              goldPriceUnit: row.pricingKind == 'gold'
                  ? Value(ZarGoldUnit.gram.name)
                  : const Value.absent(),
            ),
          );
        }
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('3')));
      }
      if (from < 4) {
        await migrator.addColumn(zarDeals, zarDeals.goldFinenessDecimal);
        await customStatement(
          'UPDATE zar_deals SET gold_fineness_decimal = '
          'CAST(gold_fineness AS TEXT) WHERE gold_fineness IS NOT NULL',
        );
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('4')));
      }
      if (from < 5) {
        await migrator.addColumn(zarDeals, zarDeals.goldPriceReferenceFineness);
        await customStatement(
          'UPDATE zar_deals SET gold_price_reference_fineness = '
          'gold_fineness_decimal WHERE pricing_kind = \'gold\'',
        );
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('5')));
      }
      if (from < 6) {
        await _createTableIfMissing(migrator, zarCoinTypes);
        await _createTableIfMissing(migrator, zarDealCoinLines);
        await _createTableIfMissing(migrator, zarSettlementCoinLines);
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('6')));
      }
      if (from < 7) {
        await _createTableIfMissing(migrator, zarPaymentAllocations);
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('7')));
      }
      if (from < 8) {
        await _createTableIfMissing(migrator, zarCurrencyTypes);
        await (update(zarLocalMetadata)
              ..where((row) => row.key.equals('domain_schema_version')))
            .write(const ZarLocalMetadataCompanion(value: Value('8')));
      }
      if (from < 9) {
        await _createCashJournal();
        await customStatement("UPDATE zar_local_metadata SET value = '9' WHERE key = 'domain_schema_version'");
      }
      if (from < 10) {
        await _createTableIfMissing(migrator, zarSyncOutboxEntries);
        await customStatement(
          "UPDATE zar_local_metadata SET value = '10' WHERE key = 'domain_schema_version'",
        );
      }
      if (from < 11) {
        final tables = await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get();
        final tableNames = tables.map((row) => row.read<String>('name')).toSet();
        if (!tableNames.contains('zar_cashboxes')) {
          await migrator.createTable(zarCashboxes);
        }
        if (tableNames.contains('zar_deals')) {
          final dealCols = await customSelect('PRAGMA table_info(zar_deals)').get();
          final dealNames = dealCols.map((row) => row.read<String>('name')).toSet();
          if (!dealNames.contains('cashbox_id')) {
            await migrator.addColumn(zarDeals, zarDeals.cashboxId);
          }
        }
        if (tableNames.contains('zar_settlements')) {
          final settlementCols =
              await customSelect('PRAGMA table_info(zar_settlements)').get();
          final settlementNames =
              settlementCols.map((row) => row.read<String>('name')).toSet();
          if (!settlementNames.contains('cashbox_id')) {
            await migrator.addColumn(zarSettlements, zarSettlements.cashboxId);
          }
        }
        if (tableNames.contains('zar_cash_entries')) {
          await _backfillCashEntryCashboxIds();
        }
        await _seedDefaultCashboxes();
        await customStatement(
          "UPDATE zar_local_metadata SET value = '11' WHERE key = 'domain_schema_version'",
        );
      }
      if (from < 12) {
        await _createAccountingTables();
        await customStatement(
          "UPDATE zar_local_metadata SET value = '12' WHERE key = 'domain_schema_version'",
        );
      }
      if (to > currentSchemaVersion) {
        throw StateError(
          'Unsupported ZAR+ local database migration from $from to $to.',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.versionNow > currentSchemaVersion) {
        throw StateError('This ZAR+ database was created by a newer app.');
      }
    },
  );

  Future<void> ensureReady() async {
    await (select(zarLocalMetadata)..limit(1)).get();
  }

  // Explicit SQL journal avoids changing Flutter-generated table APIs. Payload
  // is the exact versioned domain JSON, never a formatted balance.
  Future<void> _createCashJournal() => customStatement('''
    CREATE TABLE IF NOT EXISTS zar_cash_entries (
      id TEXT NOT NULL PRIMARY KEY,
      payload TEXT NOT NULL
    )
  ''');

  Future<void> _createTableIfMissing(Migrator migrator, TableInfo table) async {
    final tables = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table.actualTableName)],
    ).get();
    if (tables.isEmpty) {
      await migrator.createTable(table);
    }
  }

  /// Accounting tables share this SQLite file (P2.2 unified boundary).
  Future<void> _createAccountingTables() async {
    for (final sql in ZarAccountingDdl.statements) {
      await customStatement(sql);
    }
  }

  Future<void> _seedDefaultCashboxes() async {
    const id = 'cashbox-main';
    const name = 'صندوق اصلی';
    final existing = await (select(zarCashboxes)..where((row) => row.id.equals(id))).get();
    if (existing.isNotEmpty) return;
    final stamp = DateTime.utc(2026, 1, 1).microsecondsSinceEpoch;
    await into(zarCashboxes).insert(
      ZarCashboxesCompanion.insert(
        id: id,
        name: name,
        archived: const Value(false),
        createdAtMicros: stamp,
        updatedAtMicros: stamp,
        createdBy: const Value('system'),
      ),
    );
  }

  Future<void> _backfillCashEntryCashboxIds() async {
    final rows = await customSelect('SELECT id, payload FROM zar_cash_entries').get();
    for (final row in rows) {
      final decoded = jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
      if (decoded['cashboxId'] != null) continue;
      decoded['cashboxId'] = 'cashbox-main';
      await customStatement(
        'UPDATE zar_cash_entries SET payload = ? WHERE id = ?',
        [jsonEncode(decoded), row.read<String>('id')],
      );
    }
  }
}

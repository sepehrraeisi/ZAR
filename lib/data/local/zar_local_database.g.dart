// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'zar_local_database.dart';

// ignore_for_file: type=lint
class $ZarPeopleTable extends ZarPeople
    with TableInfo<$ZarPeopleTable, LocalPersonRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarPeopleTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    displayName,
    phone,
    note,
    archived,
    createdAtMicros,
    updatedAtMicros,
    createdBy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_people';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPersonRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    } else if (isInserting) {
      context.missing(_createdByMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPersonRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPersonRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      )!,
    );
  }

  @override
  $ZarPeopleTable createAlias(String alias) {
    return $ZarPeopleTable(attachedDatabase, alias);
  }
}

class LocalPersonRow extends DataClass implements Insertable<LocalPersonRow> {
  final String id;
  final String displayName;
  final String? phone;
  final String? note;
  final bool archived;
  final int createdAtMicros;
  final int updatedAtMicros;
  final String createdBy;
  const LocalPersonRow({
    required this.id,
    required this.displayName,
    this.phone,
    this.note,
    required this.archived,
    required this.createdAtMicros,
    required this.updatedAtMicros,
    required this.createdBy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['display_name'] = Variable<String>(displayName);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['archived'] = Variable<bool>(archived);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    map['created_by'] = Variable<String>(createdBy);
    return map;
  }

  ZarPeopleCompanion toCompanion(bool nullToAbsent) {
    return ZarPeopleCompanion(
      id: Value(id),
      displayName: Value(displayName),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      archived: Value(archived),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
      createdBy: Value(createdBy),
    );
  }

  factory LocalPersonRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPersonRow(
      id: serializer.fromJson<String>(json['id']),
      displayName: serializer.fromJson<String>(json['displayName']),
      phone: serializer.fromJson<String?>(json['phone']),
      note: serializer.fromJson<String?>(json['note']),
      archived: serializer.fromJson<bool>(json['archived']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
      createdBy: serializer.fromJson<String>(json['createdBy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'displayName': serializer.toJson<String>(displayName),
      'phone': serializer.toJson<String?>(phone),
      'note': serializer.toJson<String?>(note),
      'archived': serializer.toJson<bool>(archived),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
      'createdBy': serializer.toJson<String>(createdBy),
    };
  }

  LocalPersonRow copyWith({
    String? id,
    String? displayName,
    Value<String?> phone = const Value.absent(),
    Value<String?> note = const Value.absent(),
    bool? archived,
    int? createdAtMicros,
    int? updatedAtMicros,
    String? createdBy,
  }) => LocalPersonRow(
    id: id ?? this.id,
    displayName: displayName ?? this.displayName,
    phone: phone.present ? phone.value : this.phone,
    note: note.present ? note.value : this.note,
    archived: archived ?? this.archived,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
    createdBy: createdBy ?? this.createdBy,
  );
  LocalPersonRow copyWithCompanion(ZarPeopleCompanion data) {
    return LocalPersonRow(
      id: data.id.present ? data.id.value : this.id,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      phone: data.phone.present ? data.phone.value : this.phone,
      note: data.note.present ? data.note.value : this.note,
      archived: data.archived.present ? data.archived.value : this.archived,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPersonRow(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('phone: $phone, ')
          ..write('note: $note, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('createdBy: $createdBy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    displayName,
    phone,
    note,
    archived,
    createdAtMicros,
    updatedAtMicros,
    createdBy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPersonRow &&
          other.id == this.id &&
          other.displayName == this.displayName &&
          other.phone == this.phone &&
          other.note == this.note &&
          other.archived == this.archived &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros &&
          other.createdBy == this.createdBy);
}

class ZarPeopleCompanion extends UpdateCompanion<LocalPersonRow> {
  final Value<String> id;
  final Value<String> displayName;
  final Value<String?> phone;
  final Value<String?> note;
  final Value<bool> archived;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<String> createdBy;
  final Value<int> rowid;
  const ZarPeopleCompanion({
    this.id = const Value.absent(),
    this.displayName = const Value.absent(),
    this.phone = const Value.absent(),
    this.note = const Value.absent(),
    this.archived = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarPeopleCompanion.insert({
    required String id,
    required String displayName,
    this.phone = const Value.absent(),
    this.note = const Value.absent(),
    this.archived = const Value.absent(),
    required int createdAtMicros,
    required int updatedAtMicros,
    required String createdBy,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       displayName = Value(displayName),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros),
       createdBy = Value(createdBy);
  static Insertable<LocalPersonRow> custom({
    Expression<String>? id,
    Expression<String>? displayName,
    Expression<String>? phone,
    Expression<String>? note,
    Expression<bool>? archived,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<String>? createdBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayName != null) 'display_name': displayName,
      if (phone != null) 'phone': phone,
      if (note != null) 'note': note,
      if (archived != null) 'archived': archived,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (createdBy != null) 'created_by': createdBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarPeopleCompanion copyWith({
    Value<String>? id,
    Value<String>? displayName,
    Value<String?>? phone,
    Value<String?>? note,
    Value<bool>? archived,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<String>? createdBy,
    Value<int>? rowid,
  }) {
    return ZarPeopleCompanion(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      note: note ?? this.note,
      archived: archived ?? this.archived,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      createdBy: createdBy ?? this.createdBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarPeopleCompanion(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('phone: $phone, ')
          ..write('note: $note, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('createdBy: $createdBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarDealsTable extends ZarDeals
    with TableInfo<$ZarDealsTable, LocalDealRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarDealsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _businessIdMeta = const VerificationMeta(
    'businessId',
  );
  @override
  late final GeneratedColumn<String> businessId = GeneratedColumn<String>(
    'business_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta(
    'personId',
  );
  @override
  late final GeneratedColumn<String> personId = GeneratedColumn<String>(
    'person_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_people (id)',
    ),
  );
  static const VerificationMeta _assetTypeMeta = const VerificationMeta(
    'assetType',
  );
  @override
  late final GeneratedColumn<String> assetType = GeneratedColumn<String>(
    'asset_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goldDecimalMeta = const VerificationMeta(
    'goldDecimal',
  );
  @override
  late final GeneratedColumn<String> goldDecimal = GeneratedColumn<String>(
    'gold_decimal',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldUnitMeta = const VerificationMeta(
    'goldUnit',
  );
  @override
  late final GeneratedColumn<String> goldUnit = GeneratedColumn<String>(
    'gold_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldPurityMeta = const VerificationMeta(
    'goldPurity',
  );
  @override
  late final GeneratedColumn<String> goldPurity = GeneratedColumn<String>(
    'gold_purity',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMinorUnitsMeta =
      const VerificationMeta('currencyMinorUnits');
  @override
  late final GeneratedColumn<int> currencyMinorUnits = GeneratedColumn<int>(
    'currency_minor_units',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMinorUnitScaleMeta =
      const VerificationMeta('currencyMinorUnitScale');
  @override
  late final GeneratedColumn<int> currencyMinorUnitScale = GeneratedColumn<int>(
    'currency_minor_unit_scale',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pricingKindMeta = const VerificationMeta(
    'pricingKind',
  );
  @override
  late final GeneratedColumn<String> pricingKind = GeneratedColumn<String>(
    'pricing_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldFinenessMeta = const VerificationMeta(
    'goldFineness',
  );
  @override
  late final GeneratedColumn<int> goldFineness = GeneratedColumn<int>(
    'gold_fineness',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldFinenessDecimalMeta =
      const VerificationMeta('goldFinenessDecimal');
  @override
  late final GeneratedColumn<String> goldFinenessDecimal =
      GeneratedColumn<String>(
        'gold_fineness_decimal',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _goldPriceReferenceFinenessMeta =
      const VerificationMeta('goldPriceReferenceFineness');
  @override
  late final GeneratedColumn<String> goldPriceReferenceFineness =
      GeneratedColumn<String>(
        'gold_price_reference_fineness',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _goldInputDecimalMeta = const VerificationMeta(
    'goldInputDecimal',
  );
  @override
  late final GeneratedColumn<String> goldInputDecimal = GeneratedColumn<String>(
    'gold_input_decimal',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldInputUnitMeta = const VerificationMeta(
    'goldInputUnit',
  );
  @override
  late final GeneratedColumn<String> goldInputUnit = GeneratedColumn<String>(
    'gold_input_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldPriceUnitMeta = const VerificationMeta(
    'goldPriceUnit',
  );
  @override
  late final GeneratedColumn<String> goldPriceUnit = GeneratedColumn<String>(
    'gold_price_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tomanRateDecimalMeta = const VerificationMeta(
    'tomanRateDecimal',
  );
  @override
  late final GeneratedColumn<String> tomanRateDecimal = GeneratedColumn<String>(
    'toman_rate_decimal',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalTomanMeta = const VerificationMeta(
    'totalToman',
  );
  @override
  late final GeneratedColumn<int> totalToman = GeneratedColumn<int>(
    'total_toman',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dealAtMicrosMeta = const VerificationMeta(
    'dealAtMicros',
  );
  @override
  late final GeneratedColumn<int> dealAtMicros = GeneratedColumn<int>(
    'deal_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cashboxIdMeta = const VerificationMeta(
    'cashboxId',
  );
  @override
  late final GeneratedColumn<String> cashboxId = GeneratedColumn<String>(
    'cashbox_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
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
    goldFineness,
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
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_deals';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDealRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('business_id')) {
      context.handle(
        _businessIdMeta,
        businessId.isAcceptableOrUnknown(data['business_id']!, _businessIdMeta),
      );
    } else if (isInserting) {
      context.missing(_businessIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personIdMeta);
    }
    if (data.containsKey('asset_type')) {
      context.handle(
        _assetTypeMeta,
        assetType.isAcceptableOrUnknown(data['asset_type']!, _assetTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_assetTypeMeta);
    }
    if (data.containsKey('gold_decimal')) {
      context.handle(
        _goldDecimalMeta,
        goldDecimal.isAcceptableOrUnknown(
          data['gold_decimal']!,
          _goldDecimalMeta,
        ),
      );
    }
    if (data.containsKey('gold_unit')) {
      context.handle(
        _goldUnitMeta,
        goldUnit.isAcceptableOrUnknown(data['gold_unit']!, _goldUnitMeta),
      );
    }
    if (data.containsKey('gold_purity')) {
      context.handle(
        _goldPurityMeta,
        goldPurity.isAcceptableOrUnknown(data['gold_purity']!, _goldPurityMeta),
      );
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    }
    if (data.containsKey('currency_minor_units')) {
      context.handle(
        _currencyMinorUnitsMeta,
        currencyMinorUnits.isAcceptableOrUnknown(
          data['currency_minor_units']!,
          _currencyMinorUnitsMeta,
        ),
      );
    }
    if (data.containsKey('currency_minor_unit_scale')) {
      context.handle(
        _currencyMinorUnitScaleMeta,
        currencyMinorUnitScale.isAcceptableOrUnknown(
          data['currency_minor_unit_scale']!,
          _currencyMinorUnitScaleMeta,
        ),
      );
    }
    if (data.containsKey('pricing_kind')) {
      context.handle(
        _pricingKindMeta,
        pricingKind.isAcceptableOrUnknown(
          data['pricing_kind']!,
          _pricingKindMeta,
        ),
      );
    }
    if (data.containsKey('gold_fineness')) {
      context.handle(
        _goldFinenessMeta,
        goldFineness.isAcceptableOrUnknown(
          data['gold_fineness']!,
          _goldFinenessMeta,
        ),
      );
    }
    if (data.containsKey('gold_fineness_decimal')) {
      context.handle(
        _goldFinenessDecimalMeta,
        goldFinenessDecimal.isAcceptableOrUnknown(
          data['gold_fineness_decimal']!,
          _goldFinenessDecimalMeta,
        ),
      );
    }
    if (data.containsKey('gold_price_reference_fineness')) {
      context.handle(
        _goldPriceReferenceFinenessMeta,
        goldPriceReferenceFineness.isAcceptableOrUnknown(
          data['gold_price_reference_fineness']!,
          _goldPriceReferenceFinenessMeta,
        ),
      );
    }
    if (data.containsKey('gold_input_decimal')) {
      context.handle(
        _goldInputDecimalMeta,
        goldInputDecimal.isAcceptableOrUnknown(
          data['gold_input_decimal']!,
          _goldInputDecimalMeta,
        ),
      );
    }
    if (data.containsKey('gold_input_unit')) {
      context.handle(
        _goldInputUnitMeta,
        goldInputUnit.isAcceptableOrUnknown(
          data['gold_input_unit']!,
          _goldInputUnitMeta,
        ),
      );
    }
    if (data.containsKey('gold_price_unit')) {
      context.handle(
        _goldPriceUnitMeta,
        goldPriceUnit.isAcceptableOrUnknown(
          data['gold_price_unit']!,
          _goldPriceUnitMeta,
        ),
      );
    }
    if (data.containsKey('toman_rate_decimal')) {
      context.handle(
        _tomanRateDecimalMeta,
        tomanRateDecimal.isAcceptableOrUnknown(
          data['toman_rate_decimal']!,
          _tomanRateDecimalMeta,
        ),
      );
    }
    if (data.containsKey('total_toman')) {
      context.handle(
        _totalTomanMeta,
        totalToman.isAcceptableOrUnknown(data['total_toman']!, _totalTomanMeta),
      );
    }
    if (data.containsKey('deal_at_micros')) {
      context.handle(
        _dealAtMicrosMeta,
        dealAtMicros.isAcceptableOrUnknown(
          data['deal_at_micros']!,
          _dealAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dealAtMicrosMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    } else if (isInserting) {
      context.missing(_createdByMeta);
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    if (data.containsKey('cashbox_id')) {
      context.handle(
        _cashboxIdMeta,
        cashboxId.isAcceptableOrUnknown(data['cashbox_id']!, _cashboxIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalDealRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDealRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      businessId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person_id'],
      )!,
      assetType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_type'],
      )!,
      goldDecimal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_decimal'],
      ),
      goldUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_unit'],
      ),
      goldPurity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_purity'],
      ),
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      ),
      currencyMinorUnits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}currency_minor_units'],
      ),
      currencyMinorUnitScale: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}currency_minor_unit_scale'],
      ),
      pricingKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pricing_kind'],
      ),
      goldFineness: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}gold_fineness'],
      ),
      goldFinenessDecimal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_fineness_decimal'],
      ),
      goldPriceReferenceFineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_price_reference_fineness'],
      ),
      goldInputDecimal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_input_decimal'],
      ),
      goldInputUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_input_unit'],
      ),
      goldPriceUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_price_unit'],
      ),
      tomanRateDecimal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}toman_rate_decimal'],
      ),
      totalToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_toman'],
      ),
      dealAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deal_at_micros'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
      cashboxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cashbox_id'],
      ),
    );
  }

  @override
  $ZarDealsTable createAlias(String alias) {
    return $ZarDealsTable(attachedDatabase, alias);
  }
}

class LocalDealRow extends DataClass implements Insertable<LocalDealRow> {
  final String id;
  final String businessId;
  final String type;
  final String personId;
  final String assetType;
  final String? goldDecimal;
  final String? goldUnit;
  final String? goldPurity;
  final String? currencyCode;
  final int? currencyMinorUnits;
  final int? currencyMinorUnitScale;
  final String? pricingKind;
  final int? goldFineness;
  final String? goldFinenessDecimal;
  final String? goldPriceReferenceFineness;
  final String? goldInputDecimal;
  final String? goldInputUnit;
  final String? goldPriceUnit;
  final String? tomanRateDecimal;
  final int? totalToman;
  final int dealAtMicros;
  final String status;
  final String? note;
  final String createdBy;
  final int createdAtMicros;
  final int updatedAtMicros;
  final String? cashboxId;
  const LocalDealRow({
    required this.id,
    required this.businessId,
    required this.type,
    required this.personId,
    required this.assetType,
    this.goldDecimal,
    this.goldUnit,
    this.goldPurity,
    this.currencyCode,
    this.currencyMinorUnits,
    this.currencyMinorUnitScale,
    this.pricingKind,
    this.goldFineness,
    this.goldFinenessDecimal,
    this.goldPriceReferenceFineness,
    this.goldInputDecimal,
    this.goldInputUnit,
    this.goldPriceUnit,
    this.tomanRateDecimal,
    this.totalToman,
    required this.dealAtMicros,
    required this.status,
    this.note,
    required this.createdBy,
    required this.createdAtMicros,
    required this.updatedAtMicros,
    this.cashboxId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['business_id'] = Variable<String>(businessId);
    map['type'] = Variable<String>(type);
    map['person_id'] = Variable<String>(personId);
    map['asset_type'] = Variable<String>(assetType);
    if (!nullToAbsent || goldDecimal != null) {
      map['gold_decimal'] = Variable<String>(goldDecimal);
    }
    if (!nullToAbsent || goldUnit != null) {
      map['gold_unit'] = Variable<String>(goldUnit);
    }
    if (!nullToAbsent || goldPurity != null) {
      map['gold_purity'] = Variable<String>(goldPurity);
    }
    if (!nullToAbsent || currencyCode != null) {
      map['currency_code'] = Variable<String>(currencyCode);
    }
    if (!nullToAbsent || currencyMinorUnits != null) {
      map['currency_minor_units'] = Variable<int>(currencyMinorUnits);
    }
    if (!nullToAbsent || currencyMinorUnitScale != null) {
      map['currency_minor_unit_scale'] = Variable<int>(currencyMinorUnitScale);
    }
    if (!nullToAbsent || pricingKind != null) {
      map['pricing_kind'] = Variable<String>(pricingKind);
    }
    if (!nullToAbsent || goldFineness != null) {
      map['gold_fineness'] = Variable<int>(goldFineness);
    }
    if (!nullToAbsent || goldFinenessDecimal != null) {
      map['gold_fineness_decimal'] = Variable<String>(goldFinenessDecimal);
    }
    if (!nullToAbsent || goldPriceReferenceFineness != null) {
      map['gold_price_reference_fineness'] = Variable<String>(
        goldPriceReferenceFineness,
      );
    }
    if (!nullToAbsent || goldInputDecimal != null) {
      map['gold_input_decimal'] = Variable<String>(goldInputDecimal);
    }
    if (!nullToAbsent || goldInputUnit != null) {
      map['gold_input_unit'] = Variable<String>(goldInputUnit);
    }
    if (!nullToAbsent || goldPriceUnit != null) {
      map['gold_price_unit'] = Variable<String>(goldPriceUnit);
    }
    if (!nullToAbsent || tomanRateDecimal != null) {
      map['toman_rate_decimal'] = Variable<String>(tomanRateDecimal);
    }
    if (!nullToAbsent || totalToman != null) {
      map['total_toman'] = Variable<int>(totalToman);
    }
    map['deal_at_micros'] = Variable<int>(dealAtMicros);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_by'] = Variable<String>(createdBy);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    if (!nullToAbsent || cashboxId != null) {
      map['cashbox_id'] = Variable<String>(cashboxId);
    }
    return map;
  }

  ZarDealsCompanion toCompanion(bool nullToAbsent) {
    return ZarDealsCompanion(
      id: Value(id),
      businessId: Value(businessId),
      type: Value(type),
      personId: Value(personId),
      assetType: Value(assetType),
      goldDecimal: goldDecimal == null && nullToAbsent
          ? const Value.absent()
          : Value(goldDecimal),
      goldUnit: goldUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(goldUnit),
      goldPurity: goldPurity == null && nullToAbsent
          ? const Value.absent()
          : Value(goldPurity),
      currencyCode: currencyCode == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyCode),
      currencyMinorUnits: currencyMinorUnits == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyMinorUnits),
      currencyMinorUnitScale: currencyMinorUnitScale == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyMinorUnitScale),
      pricingKind: pricingKind == null && nullToAbsent
          ? const Value.absent()
          : Value(pricingKind),
      goldFineness: goldFineness == null && nullToAbsent
          ? const Value.absent()
          : Value(goldFineness),
      goldFinenessDecimal: goldFinenessDecimal == null && nullToAbsent
          ? const Value.absent()
          : Value(goldFinenessDecimal),
      goldPriceReferenceFineness:
          goldPriceReferenceFineness == null && nullToAbsent
          ? const Value.absent()
          : Value(goldPriceReferenceFineness),
      goldInputDecimal: goldInputDecimal == null && nullToAbsent
          ? const Value.absent()
          : Value(goldInputDecimal),
      goldInputUnit: goldInputUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(goldInputUnit),
      goldPriceUnit: goldPriceUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(goldPriceUnit),
      tomanRateDecimal: tomanRateDecimal == null && nullToAbsent
          ? const Value.absent()
          : Value(tomanRateDecimal),
      totalToman: totalToman == null && nullToAbsent
          ? const Value.absent()
          : Value(totalToman),
      dealAtMicros: Value(dealAtMicros),
      status: Value(status),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdBy: Value(createdBy),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
      cashboxId: cashboxId == null && nullToAbsent
          ? const Value.absent()
          : Value(cashboxId),
    );
  }

  factory LocalDealRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDealRow(
      id: serializer.fromJson<String>(json['id']),
      businessId: serializer.fromJson<String>(json['businessId']),
      type: serializer.fromJson<String>(json['type']),
      personId: serializer.fromJson<String>(json['personId']),
      assetType: serializer.fromJson<String>(json['assetType']),
      goldDecimal: serializer.fromJson<String?>(json['goldDecimal']),
      goldUnit: serializer.fromJson<String?>(json['goldUnit']),
      goldPurity: serializer.fromJson<String?>(json['goldPurity']),
      currencyCode: serializer.fromJson<String?>(json['currencyCode']),
      currencyMinorUnits: serializer.fromJson<int?>(json['currencyMinorUnits']),
      currencyMinorUnitScale: serializer.fromJson<int?>(
        json['currencyMinorUnitScale'],
      ),
      pricingKind: serializer.fromJson<String?>(json['pricingKind']),
      goldFineness: serializer.fromJson<int?>(json['goldFineness']),
      goldFinenessDecimal: serializer.fromJson<String?>(
        json['goldFinenessDecimal'],
      ),
      goldPriceReferenceFineness: serializer.fromJson<String?>(
        json['goldPriceReferenceFineness'],
      ),
      goldInputDecimal: serializer.fromJson<String?>(json['goldInputDecimal']),
      goldInputUnit: serializer.fromJson<String?>(json['goldInputUnit']),
      goldPriceUnit: serializer.fromJson<String?>(json['goldPriceUnit']),
      tomanRateDecimal: serializer.fromJson<String?>(json['tomanRateDecimal']),
      totalToman: serializer.fromJson<int?>(json['totalToman']),
      dealAtMicros: serializer.fromJson<int>(json['dealAtMicros']),
      status: serializer.fromJson<String>(json['status']),
      note: serializer.fromJson<String?>(json['note']),
      createdBy: serializer.fromJson<String>(json['createdBy']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
      cashboxId: serializer.fromJson<String?>(json['cashboxId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'businessId': serializer.toJson<String>(businessId),
      'type': serializer.toJson<String>(type),
      'personId': serializer.toJson<String>(personId),
      'assetType': serializer.toJson<String>(assetType),
      'goldDecimal': serializer.toJson<String?>(goldDecimal),
      'goldUnit': serializer.toJson<String?>(goldUnit),
      'goldPurity': serializer.toJson<String?>(goldPurity),
      'currencyCode': serializer.toJson<String?>(currencyCode),
      'currencyMinorUnits': serializer.toJson<int?>(currencyMinorUnits),
      'currencyMinorUnitScale': serializer.toJson<int?>(currencyMinorUnitScale),
      'pricingKind': serializer.toJson<String?>(pricingKind),
      'goldFineness': serializer.toJson<int?>(goldFineness),
      'goldFinenessDecimal': serializer.toJson<String?>(goldFinenessDecimal),
      'goldPriceReferenceFineness': serializer.toJson<String?>(
        goldPriceReferenceFineness,
      ),
      'goldInputDecimal': serializer.toJson<String?>(goldInputDecimal),
      'goldInputUnit': serializer.toJson<String?>(goldInputUnit),
      'goldPriceUnit': serializer.toJson<String?>(goldPriceUnit),
      'tomanRateDecimal': serializer.toJson<String?>(tomanRateDecimal),
      'totalToman': serializer.toJson<int?>(totalToman),
      'dealAtMicros': serializer.toJson<int>(dealAtMicros),
      'status': serializer.toJson<String>(status),
      'note': serializer.toJson<String?>(note),
      'createdBy': serializer.toJson<String>(createdBy),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
      'cashboxId': serializer.toJson<String?>(cashboxId),
    };
  }

  LocalDealRow copyWith({
    String? id,
    String? businessId,
    String? type,
    String? personId,
    String? assetType,
    Value<String?> goldDecimal = const Value.absent(),
    Value<String?> goldUnit = const Value.absent(),
    Value<String?> goldPurity = const Value.absent(),
    Value<String?> currencyCode = const Value.absent(),
    Value<int?> currencyMinorUnits = const Value.absent(),
    Value<int?> currencyMinorUnitScale = const Value.absent(),
    Value<String?> pricingKind = const Value.absent(),
    Value<int?> goldFineness = const Value.absent(),
    Value<String?> goldFinenessDecimal = const Value.absent(),
    Value<String?> goldPriceReferenceFineness = const Value.absent(),
    Value<String?> goldInputDecimal = const Value.absent(),
    Value<String?> goldInputUnit = const Value.absent(),
    Value<String?> goldPriceUnit = const Value.absent(),
    Value<String?> tomanRateDecimal = const Value.absent(),
    Value<int?> totalToman = const Value.absent(),
    int? dealAtMicros,
    String? status,
    Value<String?> note = const Value.absent(),
    String? createdBy,
    int? createdAtMicros,
    int? updatedAtMicros,
    Value<String?> cashboxId = const Value.absent(),
  }) => LocalDealRow(
    id: id ?? this.id,
    businessId: businessId ?? this.businessId,
    type: type ?? this.type,
    personId: personId ?? this.personId,
    assetType: assetType ?? this.assetType,
    goldDecimal: goldDecimal.present ? goldDecimal.value : this.goldDecimal,
    goldUnit: goldUnit.present ? goldUnit.value : this.goldUnit,
    goldPurity: goldPurity.present ? goldPurity.value : this.goldPurity,
    currencyCode: currencyCode.present ? currencyCode.value : this.currencyCode,
    currencyMinorUnits: currencyMinorUnits.present
        ? currencyMinorUnits.value
        : this.currencyMinorUnits,
    currencyMinorUnitScale: currencyMinorUnitScale.present
        ? currencyMinorUnitScale.value
        : this.currencyMinorUnitScale,
    pricingKind: pricingKind.present ? pricingKind.value : this.pricingKind,
    goldFineness: goldFineness.present ? goldFineness.value : this.goldFineness,
    goldFinenessDecimal: goldFinenessDecimal.present
        ? goldFinenessDecimal.value
        : this.goldFinenessDecimal,
    goldPriceReferenceFineness: goldPriceReferenceFineness.present
        ? goldPriceReferenceFineness.value
        : this.goldPriceReferenceFineness,
    goldInputDecimal: goldInputDecimal.present
        ? goldInputDecimal.value
        : this.goldInputDecimal,
    goldInputUnit: goldInputUnit.present
        ? goldInputUnit.value
        : this.goldInputUnit,
    goldPriceUnit: goldPriceUnit.present
        ? goldPriceUnit.value
        : this.goldPriceUnit,
    tomanRateDecimal: tomanRateDecimal.present
        ? tomanRateDecimal.value
        : this.tomanRateDecimal,
    totalToman: totalToman.present ? totalToman.value : this.totalToman,
    dealAtMicros: dealAtMicros ?? this.dealAtMicros,
    status: status ?? this.status,
    note: note.present ? note.value : this.note,
    createdBy: createdBy ?? this.createdBy,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
    cashboxId: cashboxId.present ? cashboxId.value : this.cashboxId,
  );
  LocalDealRow copyWithCompanion(ZarDealsCompanion data) {
    return LocalDealRow(
      id: data.id.present ? data.id.value : this.id,
      businessId: data.businessId.present
          ? data.businessId.value
          : this.businessId,
      type: data.type.present ? data.type.value : this.type,
      personId: data.personId.present ? data.personId.value : this.personId,
      assetType: data.assetType.present ? data.assetType.value : this.assetType,
      goldDecimal: data.goldDecimal.present
          ? data.goldDecimal.value
          : this.goldDecimal,
      goldUnit: data.goldUnit.present ? data.goldUnit.value : this.goldUnit,
      goldPurity: data.goldPurity.present
          ? data.goldPurity.value
          : this.goldPurity,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      currencyMinorUnits: data.currencyMinorUnits.present
          ? data.currencyMinorUnits.value
          : this.currencyMinorUnits,
      currencyMinorUnitScale: data.currencyMinorUnitScale.present
          ? data.currencyMinorUnitScale.value
          : this.currencyMinorUnitScale,
      pricingKind: data.pricingKind.present
          ? data.pricingKind.value
          : this.pricingKind,
      goldFineness: data.goldFineness.present
          ? data.goldFineness.value
          : this.goldFineness,
      goldFinenessDecimal: data.goldFinenessDecimal.present
          ? data.goldFinenessDecimal.value
          : this.goldFinenessDecimal,
      goldPriceReferenceFineness: data.goldPriceReferenceFineness.present
          ? data.goldPriceReferenceFineness.value
          : this.goldPriceReferenceFineness,
      goldInputDecimal: data.goldInputDecimal.present
          ? data.goldInputDecimal.value
          : this.goldInputDecimal,
      goldInputUnit: data.goldInputUnit.present
          ? data.goldInputUnit.value
          : this.goldInputUnit,
      goldPriceUnit: data.goldPriceUnit.present
          ? data.goldPriceUnit.value
          : this.goldPriceUnit,
      tomanRateDecimal: data.tomanRateDecimal.present
          ? data.tomanRateDecimal.value
          : this.tomanRateDecimal,
      totalToman: data.totalToman.present
          ? data.totalToman.value
          : this.totalToman,
      dealAtMicros: data.dealAtMicros.present
          ? data.dealAtMicros.value
          : this.dealAtMicros,
      status: data.status.present ? data.status.value : this.status,
      note: data.note.present ? data.note.value : this.note,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
      cashboxId: data.cashboxId.present ? data.cashboxId.value : this.cashboxId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDealRow(')
          ..write('id: $id, ')
          ..write('businessId: $businessId, ')
          ..write('type: $type, ')
          ..write('personId: $personId, ')
          ..write('assetType: $assetType, ')
          ..write('goldDecimal: $goldDecimal, ')
          ..write('goldUnit: $goldUnit, ')
          ..write('goldPurity: $goldPurity, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('currencyMinorUnits: $currencyMinorUnits, ')
          ..write('currencyMinorUnitScale: $currencyMinorUnitScale, ')
          ..write('pricingKind: $pricingKind, ')
          ..write('goldFineness: $goldFineness, ')
          ..write('goldFinenessDecimal: $goldFinenessDecimal, ')
          ..write('goldPriceReferenceFineness: $goldPriceReferenceFineness, ')
          ..write('goldInputDecimal: $goldInputDecimal, ')
          ..write('goldInputUnit: $goldInputUnit, ')
          ..write('goldPriceUnit: $goldPriceUnit, ')
          ..write('tomanRateDecimal: $tomanRateDecimal, ')
          ..write('totalToman: $totalToman, ')
          ..write('dealAtMicros: $dealAtMicros, ')
          ..write('status: $status, ')
          ..write('note: $note, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('cashboxId: $cashboxId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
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
    goldFineness,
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
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDealRow &&
          other.id == this.id &&
          other.businessId == this.businessId &&
          other.type == this.type &&
          other.personId == this.personId &&
          other.assetType == this.assetType &&
          other.goldDecimal == this.goldDecimal &&
          other.goldUnit == this.goldUnit &&
          other.goldPurity == this.goldPurity &&
          other.currencyCode == this.currencyCode &&
          other.currencyMinorUnits == this.currencyMinorUnits &&
          other.currencyMinorUnitScale == this.currencyMinorUnitScale &&
          other.pricingKind == this.pricingKind &&
          other.goldFineness == this.goldFineness &&
          other.goldFinenessDecimal == this.goldFinenessDecimal &&
          other.goldPriceReferenceFineness == this.goldPriceReferenceFineness &&
          other.goldInputDecimal == this.goldInputDecimal &&
          other.goldInputUnit == this.goldInputUnit &&
          other.goldPriceUnit == this.goldPriceUnit &&
          other.tomanRateDecimal == this.tomanRateDecimal &&
          other.totalToman == this.totalToman &&
          other.dealAtMicros == this.dealAtMicros &&
          other.status == this.status &&
          other.note == this.note &&
          other.createdBy == this.createdBy &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros &&
          other.cashboxId == this.cashboxId);
}

class ZarDealsCompanion extends UpdateCompanion<LocalDealRow> {
  final Value<String> id;
  final Value<String> businessId;
  final Value<String> type;
  final Value<String> personId;
  final Value<String> assetType;
  final Value<String?> goldDecimal;
  final Value<String?> goldUnit;
  final Value<String?> goldPurity;
  final Value<String?> currencyCode;
  final Value<int?> currencyMinorUnits;
  final Value<int?> currencyMinorUnitScale;
  final Value<String?> pricingKind;
  final Value<int?> goldFineness;
  final Value<String?> goldFinenessDecimal;
  final Value<String?> goldPriceReferenceFineness;
  final Value<String?> goldInputDecimal;
  final Value<String?> goldInputUnit;
  final Value<String?> goldPriceUnit;
  final Value<String?> tomanRateDecimal;
  final Value<int?> totalToman;
  final Value<int> dealAtMicros;
  final Value<String> status;
  final Value<String?> note;
  final Value<String> createdBy;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<String?> cashboxId;
  final Value<int> rowid;
  const ZarDealsCompanion({
    this.id = const Value.absent(),
    this.businessId = const Value.absent(),
    this.type = const Value.absent(),
    this.personId = const Value.absent(),
    this.assetType = const Value.absent(),
    this.goldDecimal = const Value.absent(),
    this.goldUnit = const Value.absent(),
    this.goldPurity = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.currencyMinorUnits = const Value.absent(),
    this.currencyMinorUnitScale = const Value.absent(),
    this.pricingKind = const Value.absent(),
    this.goldFineness = const Value.absent(),
    this.goldFinenessDecimal = const Value.absent(),
    this.goldPriceReferenceFineness = const Value.absent(),
    this.goldInputDecimal = const Value.absent(),
    this.goldInputUnit = const Value.absent(),
    this.goldPriceUnit = const Value.absent(),
    this.tomanRateDecimal = const Value.absent(),
    this.totalToman = const Value.absent(),
    this.dealAtMicros = const Value.absent(),
    this.status = const Value.absent(),
    this.note = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.cashboxId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarDealsCompanion.insert({
    required String id,
    required String businessId,
    required String type,
    required String personId,
    required String assetType,
    this.goldDecimal = const Value.absent(),
    this.goldUnit = const Value.absent(),
    this.goldPurity = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.currencyMinorUnits = const Value.absent(),
    this.currencyMinorUnitScale = const Value.absent(),
    this.pricingKind = const Value.absent(),
    this.goldFineness = const Value.absent(),
    this.goldFinenessDecimal = const Value.absent(),
    this.goldPriceReferenceFineness = const Value.absent(),
    this.goldInputDecimal = const Value.absent(),
    this.goldInputUnit = const Value.absent(),
    this.goldPriceUnit = const Value.absent(),
    this.tomanRateDecimal = const Value.absent(),
    this.totalToman = const Value.absent(),
    required int dealAtMicros,
    required String status,
    this.note = const Value.absent(),
    required String createdBy,
    required int createdAtMicros,
    required int updatedAtMicros,
    this.cashboxId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       businessId = Value(businessId),
       type = Value(type),
       personId = Value(personId),
       assetType = Value(assetType),
       dealAtMicros = Value(dealAtMicros),
       status = Value(status),
       createdBy = Value(createdBy),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<LocalDealRow> custom({
    Expression<String>? id,
    Expression<String>? businessId,
    Expression<String>? type,
    Expression<String>? personId,
    Expression<String>? assetType,
    Expression<String>? goldDecimal,
    Expression<String>? goldUnit,
    Expression<String>? goldPurity,
    Expression<String>? currencyCode,
    Expression<int>? currencyMinorUnits,
    Expression<int>? currencyMinorUnitScale,
    Expression<String>? pricingKind,
    Expression<int>? goldFineness,
    Expression<String>? goldFinenessDecimal,
    Expression<String>? goldPriceReferenceFineness,
    Expression<String>? goldInputDecimal,
    Expression<String>? goldInputUnit,
    Expression<String>? goldPriceUnit,
    Expression<String>? tomanRateDecimal,
    Expression<int>? totalToman,
    Expression<int>? dealAtMicros,
    Expression<String>? status,
    Expression<String>? note,
    Expression<String>? createdBy,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<String>? cashboxId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (businessId != null) 'business_id': businessId,
      if (type != null) 'type': type,
      if (personId != null) 'person_id': personId,
      if (assetType != null) 'asset_type': assetType,
      if (goldDecimal != null) 'gold_decimal': goldDecimal,
      if (goldUnit != null) 'gold_unit': goldUnit,
      if (goldPurity != null) 'gold_purity': goldPurity,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (currencyMinorUnits != null)
        'currency_minor_units': currencyMinorUnits,
      if (currencyMinorUnitScale != null)
        'currency_minor_unit_scale': currencyMinorUnitScale,
      if (pricingKind != null) 'pricing_kind': pricingKind,
      if (goldFineness != null) 'gold_fineness': goldFineness,
      if (goldFinenessDecimal != null)
        'gold_fineness_decimal': goldFinenessDecimal,
      if (goldPriceReferenceFineness != null)
        'gold_price_reference_fineness': goldPriceReferenceFineness,
      if (goldInputDecimal != null) 'gold_input_decimal': goldInputDecimal,
      if (goldInputUnit != null) 'gold_input_unit': goldInputUnit,
      if (goldPriceUnit != null) 'gold_price_unit': goldPriceUnit,
      if (tomanRateDecimal != null) 'toman_rate_decimal': tomanRateDecimal,
      if (totalToman != null) 'total_toman': totalToman,
      if (dealAtMicros != null) 'deal_at_micros': dealAtMicros,
      if (status != null) 'status': status,
      if (note != null) 'note': note,
      if (createdBy != null) 'created_by': createdBy,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (cashboxId != null) 'cashbox_id': cashboxId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarDealsCompanion copyWith({
    Value<String>? id,
    Value<String>? businessId,
    Value<String>? type,
    Value<String>? personId,
    Value<String>? assetType,
    Value<String?>? goldDecimal,
    Value<String?>? goldUnit,
    Value<String?>? goldPurity,
    Value<String?>? currencyCode,
    Value<int?>? currencyMinorUnits,
    Value<int?>? currencyMinorUnitScale,
    Value<String?>? pricingKind,
    Value<int?>? goldFineness,
    Value<String?>? goldFinenessDecimal,
    Value<String?>? goldPriceReferenceFineness,
    Value<String?>? goldInputDecimal,
    Value<String?>? goldInputUnit,
    Value<String?>? goldPriceUnit,
    Value<String?>? tomanRateDecimal,
    Value<int?>? totalToman,
    Value<int>? dealAtMicros,
    Value<String>? status,
    Value<String?>? note,
    Value<String>? createdBy,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<String?>? cashboxId,
    Value<int>? rowid,
  }) {
    return ZarDealsCompanion(
      id: id ?? this.id,
      businessId: businessId ?? this.businessId,
      type: type ?? this.type,
      personId: personId ?? this.personId,
      assetType: assetType ?? this.assetType,
      goldDecimal: goldDecimal ?? this.goldDecimal,
      goldUnit: goldUnit ?? this.goldUnit,
      goldPurity: goldPurity ?? this.goldPurity,
      currencyCode: currencyCode ?? this.currencyCode,
      currencyMinorUnits: currencyMinorUnits ?? this.currencyMinorUnits,
      currencyMinorUnitScale:
          currencyMinorUnitScale ?? this.currencyMinorUnitScale,
      pricingKind: pricingKind ?? this.pricingKind,
      goldFineness: goldFineness ?? this.goldFineness,
      goldFinenessDecimal: goldFinenessDecimal ?? this.goldFinenessDecimal,
      goldPriceReferenceFineness:
          goldPriceReferenceFineness ?? this.goldPriceReferenceFineness,
      goldInputDecimal: goldInputDecimal ?? this.goldInputDecimal,
      goldInputUnit: goldInputUnit ?? this.goldInputUnit,
      goldPriceUnit: goldPriceUnit ?? this.goldPriceUnit,
      tomanRateDecimal: tomanRateDecimal ?? this.tomanRateDecimal,
      totalToman: totalToman ?? this.totalToman,
      dealAtMicros: dealAtMicros ?? this.dealAtMicros,
      status: status ?? this.status,
      note: note ?? this.note,
      createdBy: createdBy ?? this.createdBy,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      cashboxId: cashboxId ?? this.cashboxId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (businessId.present) {
      map['business_id'] = Variable<String>(businessId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<String>(personId.value);
    }
    if (assetType.present) {
      map['asset_type'] = Variable<String>(assetType.value);
    }
    if (goldDecimal.present) {
      map['gold_decimal'] = Variable<String>(goldDecimal.value);
    }
    if (goldUnit.present) {
      map['gold_unit'] = Variable<String>(goldUnit.value);
    }
    if (goldPurity.present) {
      map['gold_purity'] = Variable<String>(goldPurity.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (currencyMinorUnits.present) {
      map['currency_minor_units'] = Variable<int>(currencyMinorUnits.value);
    }
    if (currencyMinorUnitScale.present) {
      map['currency_minor_unit_scale'] = Variable<int>(
        currencyMinorUnitScale.value,
      );
    }
    if (pricingKind.present) {
      map['pricing_kind'] = Variable<String>(pricingKind.value);
    }
    if (goldFineness.present) {
      map['gold_fineness'] = Variable<int>(goldFineness.value);
    }
    if (goldFinenessDecimal.present) {
      map['gold_fineness_decimal'] = Variable<String>(
        goldFinenessDecimal.value,
      );
    }
    if (goldPriceReferenceFineness.present) {
      map['gold_price_reference_fineness'] = Variable<String>(
        goldPriceReferenceFineness.value,
      );
    }
    if (goldInputDecimal.present) {
      map['gold_input_decimal'] = Variable<String>(goldInputDecimal.value);
    }
    if (goldInputUnit.present) {
      map['gold_input_unit'] = Variable<String>(goldInputUnit.value);
    }
    if (goldPriceUnit.present) {
      map['gold_price_unit'] = Variable<String>(goldPriceUnit.value);
    }
    if (tomanRateDecimal.present) {
      map['toman_rate_decimal'] = Variable<String>(tomanRateDecimal.value);
    }
    if (totalToman.present) {
      map['total_toman'] = Variable<int>(totalToman.value);
    }
    if (dealAtMicros.present) {
      map['deal_at_micros'] = Variable<int>(dealAtMicros.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (cashboxId.present) {
      map['cashbox_id'] = Variable<String>(cashboxId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarDealsCompanion(')
          ..write('id: $id, ')
          ..write('businessId: $businessId, ')
          ..write('type: $type, ')
          ..write('personId: $personId, ')
          ..write('assetType: $assetType, ')
          ..write('goldDecimal: $goldDecimal, ')
          ..write('goldUnit: $goldUnit, ')
          ..write('goldPurity: $goldPurity, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('currencyMinorUnits: $currencyMinorUnits, ')
          ..write('currencyMinorUnitScale: $currencyMinorUnitScale, ')
          ..write('pricingKind: $pricingKind, ')
          ..write('goldFineness: $goldFineness, ')
          ..write('goldFinenessDecimal: $goldFinenessDecimal, ')
          ..write('goldPriceReferenceFineness: $goldPriceReferenceFineness, ')
          ..write('goldInputDecimal: $goldInputDecimal, ')
          ..write('goldInputUnit: $goldInputUnit, ')
          ..write('goldPriceUnit: $goldPriceUnit, ')
          ..write('tomanRateDecimal: $tomanRateDecimal, ')
          ..write('totalToman: $totalToman, ')
          ..write('dealAtMicros: $dealAtMicros, ')
          ..write('status: $status, ')
          ..write('note: $note, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('cashboxId: $cashboxId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarSettlementsTable extends ZarSettlements
    with TableInfo<$ZarSettlementsTable, LocalSettlementRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarSettlementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _businessIdMeta = const VerificationMeta(
    'businessId',
  );
  @override
  late final GeneratedColumn<String> businessId = GeneratedColumn<String>(
    'business_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_deals (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta(
    'personId',
  );
  @override
  late final GeneratedColumn<String> personId = GeneratedColumn<String>(
    'person_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_people (id)',
    ),
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assetTypeMeta = const VerificationMeta(
    'assetType',
  );
  @override
  late final GeneratedColumn<String> assetType = GeneratedColumn<String>(
    'asset_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goldDecimalMeta = const VerificationMeta(
    'goldDecimal',
  );
  @override
  late final GeneratedColumn<String> goldDecimal = GeneratedColumn<String>(
    'gold_decimal',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldUnitMeta = const VerificationMeta(
    'goldUnit',
  );
  @override
  late final GeneratedColumn<String> goldUnit = GeneratedColumn<String>(
    'gold_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goldPurityMeta = const VerificationMeta(
    'goldPurity',
  );
  @override
  late final GeneratedColumn<String> goldPurity = GeneratedColumn<String>(
    'gold_purity',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyCodeMeta = const VerificationMeta(
    'currencyCode',
  );
  @override
  late final GeneratedColumn<String> currencyCode = GeneratedColumn<String>(
    'currency_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMinorUnitsMeta =
      const VerificationMeta('currencyMinorUnits');
  @override
  late final GeneratedColumn<int> currencyMinorUnits = GeneratedColumn<int>(
    'currency_minor_units',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currencyMinorUnitScaleMeta =
      const VerificationMeta('currencyMinorUnitScale');
  @override
  late final GeneratedColumn<int> currencyMinorUnitScale = GeneratedColumn<int>(
    'currency_minor_unit_scale',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scheduledAtMicrosMeta = const VerificationMeta(
    'scheduledAtMicros',
  );
  @override
  late final GeneratedColumn<int> scheduledAtMicros = GeneratedColumn<int>(
    'scheduled_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hasTimeMeta = const VerificationMeta(
    'hasTime',
  );
  @override
  late final GeneratedColumn<bool> hasTime = GeneratedColumn<bool>(
    'has_time',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("has_time" IN (0, 1))',
    ),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _snoozedUntilMicrosMeta =
      const VerificationMeta('snoozedUntilMicros');
  @override
  late final GeneratedColumn<int> snoozedUntilMicros = GeneratedColumn<int>(
    'snoozed_until_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMicrosMeta = const VerificationMeta(
    'completedAtMicros',
  );
  @override
  late final GeneratedColumn<int> completedAtMicros = GeneratedColumn<int>(
    'completed_at_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedByMeta = const VerificationMeta(
    'completedBy',
  );
  @override
  late final GeneratedColumn<String> completedBy = GeneratedColumn<String>(
    'completed_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cashboxIdMeta = const VerificationMeta(
    'cashboxId',
  );
  @override
  late final GeneratedColumn<String> cashboxId = GeneratedColumn<String>(
    'cashbox_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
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
    hasTime,
    status,
    snoozedUntilMicros,
    completedAtMicros,
    completedBy,
    note,
    createdBy,
    createdAtMicros,
    updatedAtMicros,
    cashboxId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_settlements';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalSettlementRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('business_id')) {
      context.handle(
        _businessIdMeta,
        businessId.isAcceptableOrUnknown(data['business_id']!, _businessIdMeta),
      );
    } else if (isInserting) {
      context.missing(_businessIdMeta);
    }
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personIdMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('asset_type')) {
      context.handle(
        _assetTypeMeta,
        assetType.isAcceptableOrUnknown(data['asset_type']!, _assetTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_assetTypeMeta);
    }
    if (data.containsKey('gold_decimal')) {
      context.handle(
        _goldDecimalMeta,
        goldDecimal.isAcceptableOrUnknown(
          data['gold_decimal']!,
          _goldDecimalMeta,
        ),
      );
    }
    if (data.containsKey('gold_unit')) {
      context.handle(
        _goldUnitMeta,
        goldUnit.isAcceptableOrUnknown(data['gold_unit']!, _goldUnitMeta),
      );
    }
    if (data.containsKey('gold_purity')) {
      context.handle(
        _goldPurityMeta,
        goldPurity.isAcceptableOrUnknown(data['gold_purity']!, _goldPurityMeta),
      );
    }
    if (data.containsKey('currency_code')) {
      context.handle(
        _currencyCodeMeta,
        currencyCode.isAcceptableOrUnknown(
          data['currency_code']!,
          _currencyCodeMeta,
        ),
      );
    }
    if (data.containsKey('currency_minor_units')) {
      context.handle(
        _currencyMinorUnitsMeta,
        currencyMinorUnits.isAcceptableOrUnknown(
          data['currency_minor_units']!,
          _currencyMinorUnitsMeta,
        ),
      );
    }
    if (data.containsKey('currency_minor_unit_scale')) {
      context.handle(
        _currencyMinorUnitScaleMeta,
        currencyMinorUnitScale.isAcceptableOrUnknown(
          data['currency_minor_unit_scale']!,
          _currencyMinorUnitScaleMeta,
        ),
      );
    }
    if (data.containsKey('scheduled_at_micros')) {
      context.handle(
        _scheduledAtMicrosMeta,
        scheduledAtMicros.isAcceptableOrUnknown(
          data['scheduled_at_micros']!,
          _scheduledAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledAtMicrosMeta);
    }
    if (data.containsKey('has_time')) {
      context.handle(
        _hasTimeMeta,
        hasTime.isAcceptableOrUnknown(data['has_time']!, _hasTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_hasTimeMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('snoozed_until_micros')) {
      context.handle(
        _snoozedUntilMicrosMeta,
        snoozedUntilMicros.isAcceptableOrUnknown(
          data['snoozed_until_micros']!,
          _snoozedUntilMicrosMeta,
        ),
      );
    }
    if (data.containsKey('completed_at_micros')) {
      context.handle(
        _completedAtMicrosMeta,
        completedAtMicros.isAcceptableOrUnknown(
          data['completed_at_micros']!,
          _completedAtMicrosMeta,
        ),
      );
    }
    if (data.containsKey('completed_by')) {
      context.handle(
        _completedByMeta,
        completedBy.isAcceptableOrUnknown(
          data['completed_by']!,
          _completedByMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    } else if (isInserting) {
      context.missing(_createdByMeta);
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    if (data.containsKey('cashbox_id')) {
      context.handle(
        _cashboxIdMeta,
        cashboxId.isAcceptableOrUnknown(data['cashbox_id']!, _cashboxIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalSettlementRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalSettlementRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      businessId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_id'],
      )!,
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      ),
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person_id'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      assetType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_type'],
      )!,
      goldDecimal: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_decimal'],
      ),
      goldUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_unit'],
      ),
      goldPurity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gold_purity'],
      ),
      currencyCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency_code'],
      ),
      currencyMinorUnits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}currency_minor_units'],
      ),
      currencyMinorUnitScale: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}currency_minor_unit_scale'],
      ),
      scheduledAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scheduled_at_micros'],
      )!,
      hasTime: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_time'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      snoozedUntilMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}snoozed_until_micros'],
      ),
      completedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at_micros'],
      ),
      completedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}completed_by'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
      cashboxId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cashbox_id'],
      ),
    );
  }

  @override
  $ZarSettlementsTable createAlias(String alias) {
    return $ZarSettlementsTable(attachedDatabase, alias);
  }
}

class LocalSettlementRow extends DataClass
    implements Insertable<LocalSettlementRow> {
  final String id;
  final String businessId;
  final String? dealId;
  final String personId;
  final String direction;
  final String assetType;
  final String? goldDecimal;
  final String? goldUnit;
  final String? goldPurity;
  final String? currencyCode;
  final int? currencyMinorUnits;
  final int? currencyMinorUnitScale;
  final int scheduledAtMicros;
  final bool hasTime;
  final String status;
  final int? snoozedUntilMicros;
  final int? completedAtMicros;
  final String? completedBy;
  final String? note;
  final String createdBy;
  final int createdAtMicros;
  final int updatedAtMicros;
  final String? cashboxId;
  const LocalSettlementRow({
    required this.id,
    required this.businessId,
    this.dealId,
    required this.personId,
    required this.direction,
    required this.assetType,
    this.goldDecimal,
    this.goldUnit,
    this.goldPurity,
    this.currencyCode,
    this.currencyMinorUnits,
    this.currencyMinorUnitScale,
    required this.scheduledAtMicros,
    required this.hasTime,
    required this.status,
    this.snoozedUntilMicros,
    this.completedAtMicros,
    this.completedBy,
    this.note,
    required this.createdBy,
    required this.createdAtMicros,
    required this.updatedAtMicros,
    this.cashboxId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['business_id'] = Variable<String>(businessId);
    if (!nullToAbsent || dealId != null) {
      map['deal_id'] = Variable<String>(dealId);
    }
    map['person_id'] = Variable<String>(personId);
    map['direction'] = Variable<String>(direction);
    map['asset_type'] = Variable<String>(assetType);
    if (!nullToAbsent || goldDecimal != null) {
      map['gold_decimal'] = Variable<String>(goldDecimal);
    }
    if (!nullToAbsent || goldUnit != null) {
      map['gold_unit'] = Variable<String>(goldUnit);
    }
    if (!nullToAbsent || goldPurity != null) {
      map['gold_purity'] = Variable<String>(goldPurity);
    }
    if (!nullToAbsent || currencyCode != null) {
      map['currency_code'] = Variable<String>(currencyCode);
    }
    if (!nullToAbsent || currencyMinorUnits != null) {
      map['currency_minor_units'] = Variable<int>(currencyMinorUnits);
    }
    if (!nullToAbsent || currencyMinorUnitScale != null) {
      map['currency_minor_unit_scale'] = Variable<int>(currencyMinorUnitScale);
    }
    map['scheduled_at_micros'] = Variable<int>(scheduledAtMicros);
    map['has_time'] = Variable<bool>(hasTime);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || snoozedUntilMicros != null) {
      map['snoozed_until_micros'] = Variable<int>(snoozedUntilMicros);
    }
    if (!nullToAbsent || completedAtMicros != null) {
      map['completed_at_micros'] = Variable<int>(completedAtMicros);
    }
    if (!nullToAbsent || completedBy != null) {
      map['completed_by'] = Variable<String>(completedBy);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_by'] = Variable<String>(createdBy);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    if (!nullToAbsent || cashboxId != null) {
      map['cashbox_id'] = Variable<String>(cashboxId);
    }
    return map;
  }

  ZarSettlementsCompanion toCompanion(bool nullToAbsent) {
    return ZarSettlementsCompanion(
      id: Value(id),
      businessId: Value(businessId),
      dealId: dealId == null && nullToAbsent
          ? const Value.absent()
          : Value(dealId),
      personId: Value(personId),
      direction: Value(direction),
      assetType: Value(assetType),
      goldDecimal: goldDecimal == null && nullToAbsent
          ? const Value.absent()
          : Value(goldDecimal),
      goldUnit: goldUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(goldUnit),
      goldPurity: goldPurity == null && nullToAbsent
          ? const Value.absent()
          : Value(goldPurity),
      currencyCode: currencyCode == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyCode),
      currencyMinorUnits: currencyMinorUnits == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyMinorUnits),
      currencyMinorUnitScale: currencyMinorUnitScale == null && nullToAbsent
          ? const Value.absent()
          : Value(currencyMinorUnitScale),
      scheduledAtMicros: Value(scheduledAtMicros),
      hasTime: Value(hasTime),
      status: Value(status),
      snoozedUntilMicros: snoozedUntilMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(snoozedUntilMicros),
      completedAtMicros: completedAtMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAtMicros),
      completedBy: completedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(completedBy),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdBy: Value(createdBy),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
      cashboxId: cashboxId == null && nullToAbsent
          ? const Value.absent()
          : Value(cashboxId),
    );
  }

  factory LocalSettlementRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalSettlementRow(
      id: serializer.fromJson<String>(json['id']),
      businessId: serializer.fromJson<String>(json['businessId']),
      dealId: serializer.fromJson<String?>(json['dealId']),
      personId: serializer.fromJson<String>(json['personId']),
      direction: serializer.fromJson<String>(json['direction']),
      assetType: serializer.fromJson<String>(json['assetType']),
      goldDecimal: serializer.fromJson<String?>(json['goldDecimal']),
      goldUnit: serializer.fromJson<String?>(json['goldUnit']),
      goldPurity: serializer.fromJson<String?>(json['goldPurity']),
      currencyCode: serializer.fromJson<String?>(json['currencyCode']),
      currencyMinorUnits: serializer.fromJson<int?>(json['currencyMinorUnits']),
      currencyMinorUnitScale: serializer.fromJson<int?>(
        json['currencyMinorUnitScale'],
      ),
      scheduledAtMicros: serializer.fromJson<int>(json['scheduledAtMicros']),
      hasTime: serializer.fromJson<bool>(json['hasTime']),
      status: serializer.fromJson<String>(json['status']),
      snoozedUntilMicros: serializer.fromJson<int?>(json['snoozedUntilMicros']),
      completedAtMicros: serializer.fromJson<int?>(json['completedAtMicros']),
      completedBy: serializer.fromJson<String?>(json['completedBy']),
      note: serializer.fromJson<String?>(json['note']),
      createdBy: serializer.fromJson<String>(json['createdBy']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
      cashboxId: serializer.fromJson<String?>(json['cashboxId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'businessId': serializer.toJson<String>(businessId),
      'dealId': serializer.toJson<String?>(dealId),
      'personId': serializer.toJson<String>(personId),
      'direction': serializer.toJson<String>(direction),
      'assetType': serializer.toJson<String>(assetType),
      'goldDecimal': serializer.toJson<String?>(goldDecimal),
      'goldUnit': serializer.toJson<String?>(goldUnit),
      'goldPurity': serializer.toJson<String?>(goldPurity),
      'currencyCode': serializer.toJson<String?>(currencyCode),
      'currencyMinorUnits': serializer.toJson<int?>(currencyMinorUnits),
      'currencyMinorUnitScale': serializer.toJson<int?>(currencyMinorUnitScale),
      'scheduledAtMicros': serializer.toJson<int>(scheduledAtMicros),
      'hasTime': serializer.toJson<bool>(hasTime),
      'status': serializer.toJson<String>(status),
      'snoozedUntilMicros': serializer.toJson<int?>(snoozedUntilMicros),
      'completedAtMicros': serializer.toJson<int?>(completedAtMicros),
      'completedBy': serializer.toJson<String?>(completedBy),
      'note': serializer.toJson<String?>(note),
      'createdBy': serializer.toJson<String>(createdBy),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
      'cashboxId': serializer.toJson<String?>(cashboxId),
    };
  }

  LocalSettlementRow copyWith({
    String? id,
    String? businessId,
    Value<String?> dealId = const Value.absent(),
    String? personId,
    String? direction,
    String? assetType,
    Value<String?> goldDecimal = const Value.absent(),
    Value<String?> goldUnit = const Value.absent(),
    Value<String?> goldPurity = const Value.absent(),
    Value<String?> currencyCode = const Value.absent(),
    Value<int?> currencyMinorUnits = const Value.absent(),
    Value<int?> currencyMinorUnitScale = const Value.absent(),
    int? scheduledAtMicros,
    bool? hasTime,
    String? status,
    Value<int?> snoozedUntilMicros = const Value.absent(),
    Value<int?> completedAtMicros = const Value.absent(),
    Value<String?> completedBy = const Value.absent(),
    Value<String?> note = const Value.absent(),
    String? createdBy,
    int? createdAtMicros,
    int? updatedAtMicros,
    Value<String?> cashboxId = const Value.absent(),
  }) => LocalSettlementRow(
    id: id ?? this.id,
    businessId: businessId ?? this.businessId,
    dealId: dealId.present ? dealId.value : this.dealId,
    personId: personId ?? this.personId,
    direction: direction ?? this.direction,
    assetType: assetType ?? this.assetType,
    goldDecimal: goldDecimal.present ? goldDecimal.value : this.goldDecimal,
    goldUnit: goldUnit.present ? goldUnit.value : this.goldUnit,
    goldPurity: goldPurity.present ? goldPurity.value : this.goldPurity,
    currencyCode: currencyCode.present ? currencyCode.value : this.currencyCode,
    currencyMinorUnits: currencyMinorUnits.present
        ? currencyMinorUnits.value
        : this.currencyMinorUnits,
    currencyMinorUnitScale: currencyMinorUnitScale.present
        ? currencyMinorUnitScale.value
        : this.currencyMinorUnitScale,
    scheduledAtMicros: scheduledAtMicros ?? this.scheduledAtMicros,
    hasTime: hasTime ?? this.hasTime,
    status: status ?? this.status,
    snoozedUntilMicros: snoozedUntilMicros.present
        ? snoozedUntilMicros.value
        : this.snoozedUntilMicros,
    completedAtMicros: completedAtMicros.present
        ? completedAtMicros.value
        : this.completedAtMicros,
    completedBy: completedBy.present ? completedBy.value : this.completedBy,
    note: note.present ? note.value : this.note,
    createdBy: createdBy ?? this.createdBy,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
    cashboxId: cashboxId.present ? cashboxId.value : this.cashboxId,
  );
  LocalSettlementRow copyWithCompanion(ZarSettlementsCompanion data) {
    return LocalSettlementRow(
      id: data.id.present ? data.id.value : this.id,
      businessId: data.businessId.present
          ? data.businessId.value
          : this.businessId,
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      personId: data.personId.present ? data.personId.value : this.personId,
      direction: data.direction.present ? data.direction.value : this.direction,
      assetType: data.assetType.present ? data.assetType.value : this.assetType,
      goldDecimal: data.goldDecimal.present
          ? data.goldDecimal.value
          : this.goldDecimal,
      goldUnit: data.goldUnit.present ? data.goldUnit.value : this.goldUnit,
      goldPurity: data.goldPurity.present
          ? data.goldPurity.value
          : this.goldPurity,
      currencyCode: data.currencyCode.present
          ? data.currencyCode.value
          : this.currencyCode,
      currencyMinorUnits: data.currencyMinorUnits.present
          ? data.currencyMinorUnits.value
          : this.currencyMinorUnits,
      currencyMinorUnitScale: data.currencyMinorUnitScale.present
          ? data.currencyMinorUnitScale.value
          : this.currencyMinorUnitScale,
      scheduledAtMicros: data.scheduledAtMicros.present
          ? data.scheduledAtMicros.value
          : this.scheduledAtMicros,
      hasTime: data.hasTime.present ? data.hasTime.value : this.hasTime,
      status: data.status.present ? data.status.value : this.status,
      snoozedUntilMicros: data.snoozedUntilMicros.present
          ? data.snoozedUntilMicros.value
          : this.snoozedUntilMicros,
      completedAtMicros: data.completedAtMicros.present
          ? data.completedAtMicros.value
          : this.completedAtMicros,
      completedBy: data.completedBy.present
          ? data.completedBy.value
          : this.completedBy,
      note: data.note.present ? data.note.value : this.note,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
      cashboxId: data.cashboxId.present ? data.cashboxId.value : this.cashboxId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalSettlementRow(')
          ..write('id: $id, ')
          ..write('businessId: $businessId, ')
          ..write('dealId: $dealId, ')
          ..write('personId: $personId, ')
          ..write('direction: $direction, ')
          ..write('assetType: $assetType, ')
          ..write('goldDecimal: $goldDecimal, ')
          ..write('goldUnit: $goldUnit, ')
          ..write('goldPurity: $goldPurity, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('currencyMinorUnits: $currencyMinorUnits, ')
          ..write('currencyMinorUnitScale: $currencyMinorUnitScale, ')
          ..write('scheduledAtMicros: $scheduledAtMicros, ')
          ..write('hasTime: $hasTime, ')
          ..write('status: $status, ')
          ..write('snoozedUntilMicros: $snoozedUntilMicros, ')
          ..write('completedAtMicros: $completedAtMicros, ')
          ..write('completedBy: $completedBy, ')
          ..write('note: $note, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('cashboxId: $cashboxId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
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
    hasTime,
    status,
    snoozedUntilMicros,
    completedAtMicros,
    completedBy,
    note,
    createdBy,
    createdAtMicros,
    updatedAtMicros,
    cashboxId,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalSettlementRow &&
          other.id == this.id &&
          other.businessId == this.businessId &&
          other.dealId == this.dealId &&
          other.personId == this.personId &&
          other.direction == this.direction &&
          other.assetType == this.assetType &&
          other.goldDecimal == this.goldDecimal &&
          other.goldUnit == this.goldUnit &&
          other.goldPurity == this.goldPurity &&
          other.currencyCode == this.currencyCode &&
          other.currencyMinorUnits == this.currencyMinorUnits &&
          other.currencyMinorUnitScale == this.currencyMinorUnitScale &&
          other.scheduledAtMicros == this.scheduledAtMicros &&
          other.hasTime == this.hasTime &&
          other.status == this.status &&
          other.snoozedUntilMicros == this.snoozedUntilMicros &&
          other.completedAtMicros == this.completedAtMicros &&
          other.completedBy == this.completedBy &&
          other.note == this.note &&
          other.createdBy == this.createdBy &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros &&
          other.cashboxId == this.cashboxId);
}

class ZarSettlementsCompanion extends UpdateCompanion<LocalSettlementRow> {
  final Value<String> id;
  final Value<String> businessId;
  final Value<String?> dealId;
  final Value<String> personId;
  final Value<String> direction;
  final Value<String> assetType;
  final Value<String?> goldDecimal;
  final Value<String?> goldUnit;
  final Value<String?> goldPurity;
  final Value<String?> currencyCode;
  final Value<int?> currencyMinorUnits;
  final Value<int?> currencyMinorUnitScale;
  final Value<int> scheduledAtMicros;
  final Value<bool> hasTime;
  final Value<String> status;
  final Value<int?> snoozedUntilMicros;
  final Value<int?> completedAtMicros;
  final Value<String?> completedBy;
  final Value<String?> note;
  final Value<String> createdBy;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<String?> cashboxId;
  final Value<int> rowid;
  const ZarSettlementsCompanion({
    this.id = const Value.absent(),
    this.businessId = const Value.absent(),
    this.dealId = const Value.absent(),
    this.personId = const Value.absent(),
    this.direction = const Value.absent(),
    this.assetType = const Value.absent(),
    this.goldDecimal = const Value.absent(),
    this.goldUnit = const Value.absent(),
    this.goldPurity = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.currencyMinorUnits = const Value.absent(),
    this.currencyMinorUnitScale = const Value.absent(),
    this.scheduledAtMicros = const Value.absent(),
    this.hasTime = const Value.absent(),
    this.status = const Value.absent(),
    this.snoozedUntilMicros = const Value.absent(),
    this.completedAtMicros = const Value.absent(),
    this.completedBy = const Value.absent(),
    this.note = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.cashboxId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarSettlementsCompanion.insert({
    required String id,
    required String businessId,
    this.dealId = const Value.absent(),
    required String personId,
    required String direction,
    required String assetType,
    this.goldDecimal = const Value.absent(),
    this.goldUnit = const Value.absent(),
    this.goldPurity = const Value.absent(),
    this.currencyCode = const Value.absent(),
    this.currencyMinorUnits = const Value.absent(),
    this.currencyMinorUnitScale = const Value.absent(),
    required int scheduledAtMicros,
    required bool hasTime,
    required String status,
    this.snoozedUntilMicros = const Value.absent(),
    this.completedAtMicros = const Value.absent(),
    this.completedBy = const Value.absent(),
    this.note = const Value.absent(),
    required String createdBy,
    required int createdAtMicros,
    required int updatedAtMicros,
    this.cashboxId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       businessId = Value(businessId),
       personId = Value(personId),
       direction = Value(direction),
       assetType = Value(assetType),
       scheduledAtMicros = Value(scheduledAtMicros),
       hasTime = Value(hasTime),
       status = Value(status),
       createdBy = Value(createdBy),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<LocalSettlementRow> custom({
    Expression<String>? id,
    Expression<String>? businessId,
    Expression<String>? dealId,
    Expression<String>? personId,
    Expression<String>? direction,
    Expression<String>? assetType,
    Expression<String>? goldDecimal,
    Expression<String>? goldUnit,
    Expression<String>? goldPurity,
    Expression<String>? currencyCode,
    Expression<int>? currencyMinorUnits,
    Expression<int>? currencyMinorUnitScale,
    Expression<int>? scheduledAtMicros,
    Expression<bool>? hasTime,
    Expression<String>? status,
    Expression<int>? snoozedUntilMicros,
    Expression<int>? completedAtMicros,
    Expression<String>? completedBy,
    Expression<String>? note,
    Expression<String>? createdBy,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<String>? cashboxId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (businessId != null) 'business_id': businessId,
      if (dealId != null) 'deal_id': dealId,
      if (personId != null) 'person_id': personId,
      if (direction != null) 'direction': direction,
      if (assetType != null) 'asset_type': assetType,
      if (goldDecimal != null) 'gold_decimal': goldDecimal,
      if (goldUnit != null) 'gold_unit': goldUnit,
      if (goldPurity != null) 'gold_purity': goldPurity,
      if (currencyCode != null) 'currency_code': currencyCode,
      if (currencyMinorUnits != null)
        'currency_minor_units': currencyMinorUnits,
      if (currencyMinorUnitScale != null)
        'currency_minor_unit_scale': currencyMinorUnitScale,
      if (scheduledAtMicros != null) 'scheduled_at_micros': scheduledAtMicros,
      if (hasTime != null) 'has_time': hasTime,
      if (status != null) 'status': status,
      if (snoozedUntilMicros != null)
        'snoozed_until_micros': snoozedUntilMicros,
      if (completedAtMicros != null) 'completed_at_micros': completedAtMicros,
      if (completedBy != null) 'completed_by': completedBy,
      if (note != null) 'note': note,
      if (createdBy != null) 'created_by': createdBy,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (cashboxId != null) 'cashbox_id': cashboxId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarSettlementsCompanion copyWith({
    Value<String>? id,
    Value<String>? businessId,
    Value<String?>? dealId,
    Value<String>? personId,
    Value<String>? direction,
    Value<String>? assetType,
    Value<String?>? goldDecimal,
    Value<String?>? goldUnit,
    Value<String?>? goldPurity,
    Value<String?>? currencyCode,
    Value<int?>? currencyMinorUnits,
    Value<int?>? currencyMinorUnitScale,
    Value<int>? scheduledAtMicros,
    Value<bool>? hasTime,
    Value<String>? status,
    Value<int?>? snoozedUntilMicros,
    Value<int?>? completedAtMicros,
    Value<String?>? completedBy,
    Value<String?>? note,
    Value<String>? createdBy,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<String?>? cashboxId,
    Value<int>? rowid,
  }) {
    return ZarSettlementsCompanion(
      id: id ?? this.id,
      businessId: businessId ?? this.businessId,
      dealId: dealId ?? this.dealId,
      personId: personId ?? this.personId,
      direction: direction ?? this.direction,
      assetType: assetType ?? this.assetType,
      goldDecimal: goldDecimal ?? this.goldDecimal,
      goldUnit: goldUnit ?? this.goldUnit,
      goldPurity: goldPurity ?? this.goldPurity,
      currencyCode: currencyCode ?? this.currencyCode,
      currencyMinorUnits: currencyMinorUnits ?? this.currencyMinorUnits,
      currencyMinorUnitScale:
          currencyMinorUnitScale ?? this.currencyMinorUnitScale,
      scheduledAtMicros: scheduledAtMicros ?? this.scheduledAtMicros,
      hasTime: hasTime ?? this.hasTime,
      status: status ?? this.status,
      snoozedUntilMicros: snoozedUntilMicros ?? this.snoozedUntilMicros,
      completedAtMicros: completedAtMicros ?? this.completedAtMicros,
      completedBy: completedBy ?? this.completedBy,
      note: note ?? this.note,
      createdBy: createdBy ?? this.createdBy,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      cashboxId: cashboxId ?? this.cashboxId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (businessId.present) {
      map['business_id'] = Variable<String>(businessId.value);
    }
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<String>(personId.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (assetType.present) {
      map['asset_type'] = Variable<String>(assetType.value);
    }
    if (goldDecimal.present) {
      map['gold_decimal'] = Variable<String>(goldDecimal.value);
    }
    if (goldUnit.present) {
      map['gold_unit'] = Variable<String>(goldUnit.value);
    }
    if (goldPurity.present) {
      map['gold_purity'] = Variable<String>(goldPurity.value);
    }
    if (currencyCode.present) {
      map['currency_code'] = Variable<String>(currencyCode.value);
    }
    if (currencyMinorUnits.present) {
      map['currency_minor_units'] = Variable<int>(currencyMinorUnits.value);
    }
    if (currencyMinorUnitScale.present) {
      map['currency_minor_unit_scale'] = Variable<int>(
        currencyMinorUnitScale.value,
      );
    }
    if (scheduledAtMicros.present) {
      map['scheduled_at_micros'] = Variable<int>(scheduledAtMicros.value);
    }
    if (hasTime.present) {
      map['has_time'] = Variable<bool>(hasTime.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (snoozedUntilMicros.present) {
      map['snoozed_until_micros'] = Variable<int>(snoozedUntilMicros.value);
    }
    if (completedAtMicros.present) {
      map['completed_at_micros'] = Variable<int>(completedAtMicros.value);
    }
    if (completedBy.present) {
      map['completed_by'] = Variable<String>(completedBy.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (cashboxId.present) {
      map['cashbox_id'] = Variable<String>(cashboxId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarSettlementsCompanion(')
          ..write('id: $id, ')
          ..write('businessId: $businessId, ')
          ..write('dealId: $dealId, ')
          ..write('personId: $personId, ')
          ..write('direction: $direction, ')
          ..write('assetType: $assetType, ')
          ..write('goldDecimal: $goldDecimal, ')
          ..write('goldUnit: $goldUnit, ')
          ..write('goldPurity: $goldPurity, ')
          ..write('currencyCode: $currencyCode, ')
          ..write('currencyMinorUnits: $currencyMinorUnits, ')
          ..write('currencyMinorUnitScale: $currencyMinorUnitScale, ')
          ..write('scheduledAtMicros: $scheduledAtMicros, ')
          ..write('hasTime: $hasTime, ')
          ..write('status: $status, ')
          ..write('snoozedUntilMicros: $snoozedUntilMicros, ')
          ..write('completedAtMicros: $completedAtMicros, ')
          ..write('completedBy: $completedBy, ')
          ..write('note: $note, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('cashboxId: $cashboxId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarReminderRulesTable extends ZarReminderRules
    with TableInfo<$ZarReminderRulesTable, LocalReminderRuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarReminderRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _settlementIdMeta = const VerificationMeta(
    'settlementId',
  );
  @override
  late final GeneratedColumn<String> settlementId = GeneratedColumn<String>(
    'settlement_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_settlements (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _ruleIdMeta = const VerificationMeta('ruleId');
  @override
  late final GeneratedColumn<String> ruleId = GeneratedColumn<String>(
    'rule_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minutesBeforeMeta = const VerificationMeta(
    'minutesBefore',
  );
  @override
  late final GeneratedColumn<int> minutesBefore = GeneratedColumn<int>(
    'minutes_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customAtMicrosMeta = const VerificationMeta(
    'customAtMicros',
  );
  @override
  late final GeneratedColumn<int> customAtMicros = GeneratedColumn<int>(
    'custom_at_micros',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    settlementId,
    ruleId,
    position,
    type,
    minutesBefore,
    customAtMicros,
    enabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_reminder_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalReminderRuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('settlement_id')) {
      context.handle(
        _settlementIdMeta,
        settlementId.isAcceptableOrUnknown(
          data['settlement_id']!,
          _settlementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_settlementIdMeta);
    }
    if (data.containsKey('rule_id')) {
      context.handle(
        _ruleIdMeta,
        ruleId.isAcceptableOrUnknown(data['rule_id']!, _ruleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('minutes_before')) {
      context.handle(
        _minutesBeforeMeta,
        minutesBefore.isAcceptableOrUnknown(
          data['minutes_before']!,
          _minutesBeforeMeta,
        ),
      );
    }
    if (data.containsKey('custom_at_micros')) {
      context.handle(
        _customAtMicrosMeta,
        customAtMicros.isAcceptableOrUnknown(
          data['custom_at_micros']!,
          _customAtMicrosMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    } else if (isInserting) {
      context.missing(_enabledMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {settlementId, ruleId};
  @override
  LocalReminderRuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalReminderRuleRow(
      settlementId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settlement_id'],
      )!,
      ruleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      minutesBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minutes_before'],
      ),
      customAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_at_micros'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $ZarReminderRulesTable createAlias(String alias) {
    return $ZarReminderRulesTable(attachedDatabase, alias);
  }
}

class LocalReminderRuleRow extends DataClass
    implements Insertable<LocalReminderRuleRow> {
  final String settlementId;
  final String ruleId;
  final int position;
  final String type;
  final int? minutesBefore;
  final int? customAtMicros;
  final bool enabled;
  const LocalReminderRuleRow({
    required this.settlementId,
    required this.ruleId,
    required this.position,
    required this.type,
    this.minutesBefore,
    this.customAtMicros,
    required this.enabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['settlement_id'] = Variable<String>(settlementId);
    map['rule_id'] = Variable<String>(ruleId);
    map['position'] = Variable<int>(position);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || minutesBefore != null) {
      map['minutes_before'] = Variable<int>(minutesBefore);
    }
    if (!nullToAbsent || customAtMicros != null) {
      map['custom_at_micros'] = Variable<int>(customAtMicros);
    }
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  ZarReminderRulesCompanion toCompanion(bool nullToAbsent) {
    return ZarReminderRulesCompanion(
      settlementId: Value(settlementId),
      ruleId: Value(ruleId),
      position: Value(position),
      type: Value(type),
      minutesBefore: minutesBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(minutesBefore),
      customAtMicros: customAtMicros == null && nullToAbsent
          ? const Value.absent()
          : Value(customAtMicros),
      enabled: Value(enabled),
    );
  }

  factory LocalReminderRuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalReminderRuleRow(
      settlementId: serializer.fromJson<String>(json['settlementId']),
      ruleId: serializer.fromJson<String>(json['ruleId']),
      position: serializer.fromJson<int>(json['position']),
      type: serializer.fromJson<String>(json['type']),
      minutesBefore: serializer.fromJson<int?>(json['minutesBefore']),
      customAtMicros: serializer.fromJson<int?>(json['customAtMicros']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'settlementId': serializer.toJson<String>(settlementId),
      'ruleId': serializer.toJson<String>(ruleId),
      'position': serializer.toJson<int>(position),
      'type': serializer.toJson<String>(type),
      'minutesBefore': serializer.toJson<int?>(minutesBefore),
      'customAtMicros': serializer.toJson<int?>(customAtMicros),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  LocalReminderRuleRow copyWith({
    String? settlementId,
    String? ruleId,
    int? position,
    String? type,
    Value<int?> minutesBefore = const Value.absent(),
    Value<int?> customAtMicros = const Value.absent(),
    bool? enabled,
  }) => LocalReminderRuleRow(
    settlementId: settlementId ?? this.settlementId,
    ruleId: ruleId ?? this.ruleId,
    position: position ?? this.position,
    type: type ?? this.type,
    minutesBefore: minutesBefore.present
        ? minutesBefore.value
        : this.minutesBefore,
    customAtMicros: customAtMicros.present
        ? customAtMicros.value
        : this.customAtMicros,
    enabled: enabled ?? this.enabled,
  );
  LocalReminderRuleRow copyWithCompanion(ZarReminderRulesCompanion data) {
    return LocalReminderRuleRow(
      settlementId: data.settlementId.present
          ? data.settlementId.value
          : this.settlementId,
      ruleId: data.ruleId.present ? data.ruleId.value : this.ruleId,
      position: data.position.present ? data.position.value : this.position,
      type: data.type.present ? data.type.value : this.type,
      minutesBefore: data.minutesBefore.present
          ? data.minutesBefore.value
          : this.minutesBefore,
      customAtMicros: data.customAtMicros.present
          ? data.customAtMicros.value
          : this.customAtMicros,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalReminderRuleRow(')
          ..write('settlementId: $settlementId, ')
          ..write('ruleId: $ruleId, ')
          ..write('position: $position, ')
          ..write('type: $type, ')
          ..write('minutesBefore: $minutesBefore, ')
          ..write('customAtMicros: $customAtMicros, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    settlementId,
    ruleId,
    position,
    type,
    minutesBefore,
    customAtMicros,
    enabled,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalReminderRuleRow &&
          other.settlementId == this.settlementId &&
          other.ruleId == this.ruleId &&
          other.position == this.position &&
          other.type == this.type &&
          other.minutesBefore == this.minutesBefore &&
          other.customAtMicros == this.customAtMicros &&
          other.enabled == this.enabled);
}

class ZarReminderRulesCompanion extends UpdateCompanion<LocalReminderRuleRow> {
  final Value<String> settlementId;
  final Value<String> ruleId;
  final Value<int> position;
  final Value<String> type;
  final Value<int?> minutesBefore;
  final Value<int?> customAtMicros;
  final Value<bool> enabled;
  final Value<int> rowid;
  const ZarReminderRulesCompanion({
    this.settlementId = const Value.absent(),
    this.ruleId = const Value.absent(),
    this.position = const Value.absent(),
    this.type = const Value.absent(),
    this.minutesBefore = const Value.absent(),
    this.customAtMicros = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarReminderRulesCompanion.insert({
    required String settlementId,
    required String ruleId,
    required int position,
    required String type,
    this.minutesBefore = const Value.absent(),
    this.customAtMicros = const Value.absent(),
    required bool enabled,
    this.rowid = const Value.absent(),
  }) : settlementId = Value(settlementId),
       ruleId = Value(ruleId),
       position = Value(position),
       type = Value(type),
       enabled = Value(enabled);
  static Insertable<LocalReminderRuleRow> custom({
    Expression<String>? settlementId,
    Expression<String>? ruleId,
    Expression<int>? position,
    Expression<String>? type,
    Expression<int>? minutesBefore,
    Expression<int>? customAtMicros,
    Expression<bool>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (settlementId != null) 'settlement_id': settlementId,
      if (ruleId != null) 'rule_id': ruleId,
      if (position != null) 'position': position,
      if (type != null) 'type': type,
      if (minutesBefore != null) 'minutes_before': minutesBefore,
      if (customAtMicros != null) 'custom_at_micros': customAtMicros,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarReminderRulesCompanion copyWith({
    Value<String>? settlementId,
    Value<String>? ruleId,
    Value<int>? position,
    Value<String>? type,
    Value<int?>? minutesBefore,
    Value<int?>? customAtMicros,
    Value<bool>? enabled,
    Value<int>? rowid,
  }) {
    return ZarReminderRulesCompanion(
      settlementId: settlementId ?? this.settlementId,
      ruleId: ruleId ?? this.ruleId,
      position: position ?? this.position,
      type: type ?? this.type,
      minutesBefore: minutesBefore ?? this.minutesBefore,
      customAtMicros: customAtMicros ?? this.customAtMicros,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (settlementId.present) {
      map['settlement_id'] = Variable<String>(settlementId.value);
    }
    if (ruleId.present) {
      map['rule_id'] = Variable<String>(ruleId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (minutesBefore.present) {
      map['minutes_before'] = Variable<int>(minutesBefore.value);
    }
    if (customAtMicros.present) {
      map['custom_at_micros'] = Variable<int>(customAtMicros.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarReminderRulesCompanion(')
          ..write('settlementId: $settlementId, ')
          ..write('ruleId: $ruleId, ')
          ..write('position: $position, ')
          ..write('type: $type, ')
          ..write('minutesBefore: $minutesBefore, ')
          ..write('customAtMicros: $customAtMicros, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarLocalMetadataTable extends ZarLocalMetadata
    with TableInfo<$ZarLocalMetadataTable, LocalMetadataRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarLocalMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_local_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMetadataRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  LocalMetadataRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMetadataRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $ZarLocalMetadataTable createAlias(String alias) {
    return $ZarLocalMetadataTable(attachedDatabase, alias);
  }
}

class LocalMetadataRow extends DataClass
    implements Insertable<LocalMetadataRow> {
  final String key;
  final String value;
  const LocalMetadataRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  ZarLocalMetadataCompanion toCompanion(bool nullToAbsent) {
    return ZarLocalMetadataCompanion(key: Value(key), value: Value(value));
  }

  factory LocalMetadataRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMetadataRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  LocalMetadataRow copyWith({String? key, String? value}) =>
      LocalMetadataRow(key: key ?? this.key, value: value ?? this.value);
  LocalMetadataRow copyWithCompanion(ZarLocalMetadataCompanion data) {
    return LocalMetadataRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMetadataRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMetadataRow &&
          other.key == this.key &&
          other.value == this.value);
}

class ZarLocalMetadataCompanion extends UpdateCompanion<LocalMetadataRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const ZarLocalMetadataCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarLocalMetadataCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<LocalMetadataRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarLocalMetadataCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return ZarLocalMetadataCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarLocalMetadataCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarCoinTypesTable extends ZarCoinTypes
    with TableInfo<$ZarCoinTypesTable, LocalCoinTypeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarCoinTypesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultWeightGramsMeta =
      const VerificationMeta('defaultWeightGrams');
  @override
  late final GeneratedColumn<String> defaultWeightGrams =
      GeneratedColumn<String>(
        'default_weight_grams',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _defaultFinenessMeta = const VerificationMeta(
    'defaultFineness',
  );
  @override
  late final GeneratedColumn<String> defaultFineness = GeneratedColumn<String>(
    'default_fineness',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _defaultPricingMethodMeta =
      const VerificationMeta('defaultPricingMethod');
  @override
  late final GeneratedColumn<String> defaultPricingMethod =
      GeneratedColumn<String>(
        'default_pricing_method',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    category,
    defaultWeightGrams,
    defaultFineness,
    defaultPricingMethod,
    archived,
    createdAtMicros,
    updatedAtMicros,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_coin_types';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCoinTypeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('default_weight_grams')) {
      context.handle(
        _defaultWeightGramsMeta,
        defaultWeightGrams.isAcceptableOrUnknown(
          data['default_weight_grams']!,
          _defaultWeightGramsMeta,
        ),
      );
    }
    if (data.containsKey('default_fineness')) {
      context.handle(
        _defaultFinenessMeta,
        defaultFineness.isAcceptableOrUnknown(
          data['default_fineness']!,
          _defaultFinenessMeta,
        ),
      );
    }
    if (data.containsKey('default_pricing_method')) {
      context.handle(
        _defaultPricingMethodMeta,
        defaultPricingMethod.isAcceptableOrUnknown(
          data['default_pricing_method']!,
          _defaultPricingMethodMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_defaultPricingMethodMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCoinTypeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCoinTypeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      defaultWeightGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_weight_grams'],
      ),
      defaultFineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_fineness'],
      ),
      defaultPricingMethod: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_pricing_method'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
    );
  }

  @override
  $ZarCoinTypesTable createAlias(String alias) {
    return $ZarCoinTypesTable(attachedDatabase, alias);
  }
}

class LocalCoinTypeRow extends DataClass
    implements Insertable<LocalCoinTypeRow> {
  final String id;
  final String name;
  final String category;
  final String? defaultWeightGrams;
  final String? defaultFineness;
  final String defaultPricingMethod;
  final bool archived;
  final int createdAtMicros;
  final int updatedAtMicros;
  const LocalCoinTypeRow({
    required this.id,
    required this.name,
    required this.category,
    this.defaultWeightGrams,
    this.defaultFineness,
    required this.defaultPricingMethod,
    required this.archived,
    required this.createdAtMicros,
    required this.updatedAtMicros,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || defaultWeightGrams != null) {
      map['default_weight_grams'] = Variable<String>(defaultWeightGrams);
    }
    if (!nullToAbsent || defaultFineness != null) {
      map['default_fineness'] = Variable<String>(defaultFineness);
    }
    map['default_pricing_method'] = Variable<String>(defaultPricingMethod);
    map['archived'] = Variable<bool>(archived);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    return map;
  }

  ZarCoinTypesCompanion toCompanion(bool nullToAbsent) {
    return ZarCoinTypesCompanion(
      id: Value(id),
      name: Value(name),
      category: Value(category),
      defaultWeightGrams: defaultWeightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(defaultWeightGrams),
      defaultFineness: defaultFineness == null && nullToAbsent
          ? const Value.absent()
          : Value(defaultFineness),
      defaultPricingMethod: Value(defaultPricingMethod),
      archived: Value(archived),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
    );
  }

  factory LocalCoinTypeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCoinTypeRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String>(json['category']),
      defaultWeightGrams: serializer.fromJson<String?>(
        json['defaultWeightGrams'],
      ),
      defaultFineness: serializer.fromJson<String?>(json['defaultFineness']),
      defaultPricingMethod: serializer.fromJson<String>(
        json['defaultPricingMethod'],
      ),
      archived: serializer.fromJson<bool>(json['archived']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String>(category),
      'defaultWeightGrams': serializer.toJson<String?>(defaultWeightGrams),
      'defaultFineness': serializer.toJson<String?>(defaultFineness),
      'defaultPricingMethod': serializer.toJson<String>(defaultPricingMethod),
      'archived': serializer.toJson<bool>(archived),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
    };
  }

  LocalCoinTypeRow copyWith({
    String? id,
    String? name,
    String? category,
    Value<String?> defaultWeightGrams = const Value.absent(),
    Value<String?> defaultFineness = const Value.absent(),
    String? defaultPricingMethod,
    bool? archived,
    int? createdAtMicros,
    int? updatedAtMicros,
  }) => LocalCoinTypeRow(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    defaultWeightGrams: defaultWeightGrams.present
        ? defaultWeightGrams.value
        : this.defaultWeightGrams,
    defaultFineness: defaultFineness.present
        ? defaultFineness.value
        : this.defaultFineness,
    defaultPricingMethod: defaultPricingMethod ?? this.defaultPricingMethod,
    archived: archived ?? this.archived,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
  );
  LocalCoinTypeRow copyWithCompanion(ZarCoinTypesCompanion data) {
    return LocalCoinTypeRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      defaultWeightGrams: data.defaultWeightGrams.present
          ? data.defaultWeightGrams.value
          : this.defaultWeightGrams,
      defaultFineness: data.defaultFineness.present
          ? data.defaultFineness.value
          : this.defaultFineness,
      defaultPricingMethod: data.defaultPricingMethod.present
          ? data.defaultPricingMethod.value
          : this.defaultPricingMethod,
      archived: data.archived.present ? data.archived.value : this.archived,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCoinTypeRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('defaultWeightGrams: $defaultWeightGrams, ')
          ..write('defaultFineness: $defaultFineness, ')
          ..write('defaultPricingMethod: $defaultPricingMethod, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    category,
    defaultWeightGrams,
    defaultFineness,
    defaultPricingMethod,
    archived,
    createdAtMicros,
    updatedAtMicros,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCoinTypeRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.category == this.category &&
          other.defaultWeightGrams == this.defaultWeightGrams &&
          other.defaultFineness == this.defaultFineness &&
          other.defaultPricingMethod == this.defaultPricingMethod &&
          other.archived == this.archived &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros);
}

class ZarCoinTypesCompanion extends UpdateCompanion<LocalCoinTypeRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> category;
  final Value<String?> defaultWeightGrams;
  final Value<String?> defaultFineness;
  final Value<String> defaultPricingMethod;
  final Value<bool> archived;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<int> rowid;
  const ZarCoinTypesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.defaultWeightGrams = const Value.absent(),
    this.defaultFineness = const Value.absent(),
    this.defaultPricingMethod = const Value.absent(),
    this.archived = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarCoinTypesCompanion.insert({
    required String id,
    required String name,
    required String category,
    this.defaultWeightGrams = const Value.absent(),
    this.defaultFineness = const Value.absent(),
    required String defaultPricingMethod,
    this.archived = const Value.absent(),
    required int createdAtMicros,
    required int updatedAtMicros,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       category = Value(category),
       defaultPricingMethod = Value(defaultPricingMethod),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<LocalCoinTypeRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? category,
    Expression<String>? defaultWeightGrams,
    Expression<String>? defaultFineness,
    Expression<String>? defaultPricingMethod,
    Expression<bool>? archived,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (defaultWeightGrams != null)
        'default_weight_grams': defaultWeightGrams,
      if (defaultFineness != null) 'default_fineness': defaultFineness,
      if (defaultPricingMethod != null)
        'default_pricing_method': defaultPricingMethod,
      if (archived != null) 'archived': archived,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarCoinTypesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? category,
    Value<String?>? defaultWeightGrams,
    Value<String?>? defaultFineness,
    Value<String>? defaultPricingMethod,
    Value<bool>? archived,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<int>? rowid,
  }) {
    return ZarCoinTypesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      defaultWeightGrams: defaultWeightGrams ?? this.defaultWeightGrams,
      defaultFineness: defaultFineness ?? this.defaultFineness,
      defaultPricingMethod: defaultPricingMethod ?? this.defaultPricingMethod,
      archived: archived ?? this.archived,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (defaultWeightGrams.present) {
      map['default_weight_grams'] = Variable<String>(defaultWeightGrams.value);
    }
    if (defaultFineness.present) {
      map['default_fineness'] = Variable<String>(defaultFineness.value);
    }
    if (defaultPricingMethod.present) {
      map['default_pricing_method'] = Variable<String>(
        defaultPricingMethod.value,
      );
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarCoinTypesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('defaultWeightGrams: $defaultWeightGrams, ')
          ..write('defaultFineness: $defaultFineness, ')
          ..write('defaultPricingMethod: $defaultPricingMethod, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarDealCoinLinesTable extends ZarDealCoinLines
    with TableInfo<$ZarDealCoinLinesTable, LocalDealCoinLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarDealCoinLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dealIdMeta = const VerificationMeta('dealId');
  @override
  late final GeneratedColumn<String> dealId = GeneratedColumn<String>(
    'deal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_deals (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _lineIdMeta = const VerificationMeta('lineId');
  @override
  late final GeneratedColumn<String> lineId = GeneratedColumn<String>(
    'line_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coinTypeIdMeta = const VerificationMeta(
    'coinTypeId',
  );
  @override
  late final GeneratedColumn<String> coinTypeId = GeneratedColumn<String>(
    'coin_type_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coinTypeNameSnapshotMeta =
      const VerificationMeta('coinTypeNameSnapshot');
  @override
  late final GeneratedColumn<String> coinTypeNameSnapshot =
      GeneratedColumn<String>(
        'coin_type_name_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightPerPieceGramsMeta =
      const VerificationMeta('weightPerPieceGrams');
  @override
  late final GeneratedColumn<String> weightPerPieceGrams =
      GeneratedColumn<String>(
        'weight_per_piece_grams',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _finenessMeta = const VerificationMeta(
    'fineness',
  );
  @override
  late final GeneratedColumn<String> fineness = GeneratedColumn<String>(
    'fineness',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pricingMethodMeta = const VerificationMeta(
    'pricingMethod',
  );
  @override
  late final GeneratedColumn<String> pricingMethod = GeneratedColumn<String>(
    'pricing_method',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitPriceTomanMeta = const VerificationMeta(
    'unitPriceToman',
  );
  @override
  late final GeneratedColumn<int> unitPriceToman = GeneratedColumn<int>(
    'unit_price_toman',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priceReferenceFinenessMeta =
      const VerificationMeta('priceReferenceFineness');
  @override
  late final GeneratedColumn<String> priceReferenceFineness =
      GeneratedColumn<String>(
        'price_reference_fineness',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _rowTotalTomanMeta = const VerificationMeta(
    'rowTotalToman',
  );
  @override
  late final GeneratedColumn<int> rowTotalToman = GeneratedColumn<int>(
    'row_total_toman',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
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
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_deal_coin_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDealCoinLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('deal_id')) {
      context.handle(
        _dealIdMeta,
        dealId.isAcceptableOrUnknown(data['deal_id']!, _dealIdMeta),
      );
    } else if (isInserting) {
      context.missing(_dealIdMeta);
    }
    if (data.containsKey('line_id')) {
      context.handle(
        _lineIdMeta,
        lineId.isAcceptableOrUnknown(data['line_id']!, _lineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_lineIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('coin_type_id')) {
      context.handle(
        _coinTypeIdMeta,
        coinTypeId.isAcceptableOrUnknown(
          data['coin_type_id']!,
          _coinTypeIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_coinTypeIdMeta);
    }
    if (data.containsKey('coin_type_name_snapshot')) {
      context.handle(
        _coinTypeNameSnapshotMeta,
        coinTypeNameSnapshot.isAcceptableOrUnknown(
          data['coin_type_name_snapshot']!,
          _coinTypeNameSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_coinTypeNameSnapshotMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('weight_per_piece_grams')) {
      context.handle(
        _weightPerPieceGramsMeta,
        weightPerPieceGrams.isAcceptableOrUnknown(
          data['weight_per_piece_grams']!,
          _weightPerPieceGramsMeta,
        ),
      );
    }
    if (data.containsKey('fineness')) {
      context.handle(
        _finenessMeta,
        fineness.isAcceptableOrUnknown(data['fineness']!, _finenessMeta),
      );
    }
    if (data.containsKey('pricing_method')) {
      context.handle(
        _pricingMethodMeta,
        pricingMethod.isAcceptableOrUnknown(
          data['pricing_method']!,
          _pricingMethodMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pricingMethodMeta);
    }
    if (data.containsKey('unit_price_toman')) {
      context.handle(
        _unitPriceTomanMeta,
        unitPriceToman.isAcceptableOrUnknown(
          data['unit_price_toman']!,
          _unitPriceTomanMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_unitPriceTomanMeta);
    }
    if (data.containsKey('price_reference_fineness')) {
      context.handle(
        _priceReferenceFinenessMeta,
        priceReferenceFineness.isAcceptableOrUnknown(
          data['price_reference_fineness']!,
          _priceReferenceFinenessMeta,
        ),
      );
    }
    if (data.containsKey('row_total_toman')) {
      context.handle(
        _rowTotalTomanMeta,
        rowTotalToman.isAcceptableOrUnknown(
          data['row_total_toman']!,
          _rowTotalTomanMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_rowTotalTomanMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {dealId, lineId};
  @override
  LocalDealCoinLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDealCoinLineRow(
      dealId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deal_id'],
      )!,
      lineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}line_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      coinTypeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coin_type_id'],
      )!,
      coinTypeNameSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coin_type_name_snapshot'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      )!,
      weightPerPieceGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weight_per_piece_grams'],
      ),
      fineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fineness'],
      ),
      pricingMethod: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pricing_method'],
      )!,
      unitPriceToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unit_price_toman'],
      )!,
      priceReferenceFineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}price_reference_fineness'],
      ),
      rowTotalToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row_total_toman'],
      )!,
    );
  }

  @override
  $ZarDealCoinLinesTable createAlias(String alias) {
    return $ZarDealCoinLinesTable(attachedDatabase, alias);
  }
}

class LocalDealCoinLineRow extends DataClass
    implements Insertable<LocalDealCoinLineRow> {
  final String dealId;
  final String lineId;
  final int position;
  final String coinTypeId;
  final String coinTypeNameSnapshot;
  final int quantity;
  final String? weightPerPieceGrams;
  final String? fineness;
  final String pricingMethod;
  final int unitPriceToman;
  final String? priceReferenceFineness;
  final int rowTotalToman;
  const LocalDealCoinLineRow({
    required this.dealId,
    required this.lineId,
    required this.position,
    required this.coinTypeId,
    required this.coinTypeNameSnapshot,
    required this.quantity,
    this.weightPerPieceGrams,
    this.fineness,
    required this.pricingMethod,
    required this.unitPriceToman,
    this.priceReferenceFineness,
    required this.rowTotalToman,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['deal_id'] = Variable<String>(dealId);
    map['line_id'] = Variable<String>(lineId);
    map['position'] = Variable<int>(position);
    map['coin_type_id'] = Variable<String>(coinTypeId);
    map['coin_type_name_snapshot'] = Variable<String>(coinTypeNameSnapshot);
    map['quantity'] = Variable<int>(quantity);
    if (!nullToAbsent || weightPerPieceGrams != null) {
      map['weight_per_piece_grams'] = Variable<String>(weightPerPieceGrams);
    }
    if (!nullToAbsent || fineness != null) {
      map['fineness'] = Variable<String>(fineness);
    }
    map['pricing_method'] = Variable<String>(pricingMethod);
    map['unit_price_toman'] = Variable<int>(unitPriceToman);
    if (!nullToAbsent || priceReferenceFineness != null) {
      map['price_reference_fineness'] = Variable<String>(
        priceReferenceFineness,
      );
    }
    map['row_total_toman'] = Variable<int>(rowTotalToman);
    return map;
  }

  ZarDealCoinLinesCompanion toCompanion(bool nullToAbsent) {
    return ZarDealCoinLinesCompanion(
      dealId: Value(dealId),
      lineId: Value(lineId),
      position: Value(position),
      coinTypeId: Value(coinTypeId),
      coinTypeNameSnapshot: Value(coinTypeNameSnapshot),
      quantity: Value(quantity),
      weightPerPieceGrams: weightPerPieceGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(weightPerPieceGrams),
      fineness: fineness == null && nullToAbsent
          ? const Value.absent()
          : Value(fineness),
      pricingMethod: Value(pricingMethod),
      unitPriceToman: Value(unitPriceToman),
      priceReferenceFineness: priceReferenceFineness == null && nullToAbsent
          ? const Value.absent()
          : Value(priceReferenceFineness),
      rowTotalToman: Value(rowTotalToman),
    );
  }

  factory LocalDealCoinLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDealCoinLineRow(
      dealId: serializer.fromJson<String>(json['dealId']),
      lineId: serializer.fromJson<String>(json['lineId']),
      position: serializer.fromJson<int>(json['position']),
      coinTypeId: serializer.fromJson<String>(json['coinTypeId']),
      coinTypeNameSnapshot: serializer.fromJson<String>(
        json['coinTypeNameSnapshot'],
      ),
      quantity: serializer.fromJson<int>(json['quantity']),
      weightPerPieceGrams: serializer.fromJson<String?>(
        json['weightPerPieceGrams'],
      ),
      fineness: serializer.fromJson<String?>(json['fineness']),
      pricingMethod: serializer.fromJson<String>(json['pricingMethod']),
      unitPriceToman: serializer.fromJson<int>(json['unitPriceToman']),
      priceReferenceFineness: serializer.fromJson<String?>(
        json['priceReferenceFineness'],
      ),
      rowTotalToman: serializer.fromJson<int>(json['rowTotalToman']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'dealId': serializer.toJson<String>(dealId),
      'lineId': serializer.toJson<String>(lineId),
      'position': serializer.toJson<int>(position),
      'coinTypeId': serializer.toJson<String>(coinTypeId),
      'coinTypeNameSnapshot': serializer.toJson<String>(coinTypeNameSnapshot),
      'quantity': serializer.toJson<int>(quantity),
      'weightPerPieceGrams': serializer.toJson<String?>(weightPerPieceGrams),
      'fineness': serializer.toJson<String?>(fineness),
      'pricingMethod': serializer.toJson<String>(pricingMethod),
      'unitPriceToman': serializer.toJson<int>(unitPriceToman),
      'priceReferenceFineness': serializer.toJson<String?>(
        priceReferenceFineness,
      ),
      'rowTotalToman': serializer.toJson<int>(rowTotalToman),
    };
  }

  LocalDealCoinLineRow copyWith({
    String? dealId,
    String? lineId,
    int? position,
    String? coinTypeId,
    String? coinTypeNameSnapshot,
    int? quantity,
    Value<String?> weightPerPieceGrams = const Value.absent(),
    Value<String?> fineness = const Value.absent(),
    String? pricingMethod,
    int? unitPriceToman,
    Value<String?> priceReferenceFineness = const Value.absent(),
    int? rowTotalToman,
  }) => LocalDealCoinLineRow(
    dealId: dealId ?? this.dealId,
    lineId: lineId ?? this.lineId,
    position: position ?? this.position,
    coinTypeId: coinTypeId ?? this.coinTypeId,
    coinTypeNameSnapshot: coinTypeNameSnapshot ?? this.coinTypeNameSnapshot,
    quantity: quantity ?? this.quantity,
    weightPerPieceGrams: weightPerPieceGrams.present
        ? weightPerPieceGrams.value
        : this.weightPerPieceGrams,
    fineness: fineness.present ? fineness.value : this.fineness,
    pricingMethod: pricingMethod ?? this.pricingMethod,
    unitPriceToman: unitPriceToman ?? this.unitPriceToman,
    priceReferenceFineness: priceReferenceFineness.present
        ? priceReferenceFineness.value
        : this.priceReferenceFineness,
    rowTotalToman: rowTotalToman ?? this.rowTotalToman,
  );
  LocalDealCoinLineRow copyWithCompanion(ZarDealCoinLinesCompanion data) {
    return LocalDealCoinLineRow(
      dealId: data.dealId.present ? data.dealId.value : this.dealId,
      lineId: data.lineId.present ? data.lineId.value : this.lineId,
      position: data.position.present ? data.position.value : this.position,
      coinTypeId: data.coinTypeId.present
          ? data.coinTypeId.value
          : this.coinTypeId,
      coinTypeNameSnapshot: data.coinTypeNameSnapshot.present
          ? data.coinTypeNameSnapshot.value
          : this.coinTypeNameSnapshot,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      weightPerPieceGrams: data.weightPerPieceGrams.present
          ? data.weightPerPieceGrams.value
          : this.weightPerPieceGrams,
      fineness: data.fineness.present ? data.fineness.value : this.fineness,
      pricingMethod: data.pricingMethod.present
          ? data.pricingMethod.value
          : this.pricingMethod,
      unitPriceToman: data.unitPriceToman.present
          ? data.unitPriceToman.value
          : this.unitPriceToman,
      priceReferenceFineness: data.priceReferenceFineness.present
          ? data.priceReferenceFineness.value
          : this.priceReferenceFineness,
      rowTotalToman: data.rowTotalToman.present
          ? data.rowTotalToman.value
          : this.rowTotalToman,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDealCoinLineRow(')
          ..write('dealId: $dealId, ')
          ..write('lineId: $lineId, ')
          ..write('position: $position, ')
          ..write('coinTypeId: $coinTypeId, ')
          ..write('coinTypeNameSnapshot: $coinTypeNameSnapshot, ')
          ..write('quantity: $quantity, ')
          ..write('weightPerPieceGrams: $weightPerPieceGrams, ')
          ..write('fineness: $fineness, ')
          ..write('pricingMethod: $pricingMethod, ')
          ..write('unitPriceToman: $unitPriceToman, ')
          ..write('priceReferenceFineness: $priceReferenceFineness, ')
          ..write('rowTotalToman: $rowTotalToman')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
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
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDealCoinLineRow &&
          other.dealId == this.dealId &&
          other.lineId == this.lineId &&
          other.position == this.position &&
          other.coinTypeId == this.coinTypeId &&
          other.coinTypeNameSnapshot == this.coinTypeNameSnapshot &&
          other.quantity == this.quantity &&
          other.weightPerPieceGrams == this.weightPerPieceGrams &&
          other.fineness == this.fineness &&
          other.pricingMethod == this.pricingMethod &&
          other.unitPriceToman == this.unitPriceToman &&
          other.priceReferenceFineness == this.priceReferenceFineness &&
          other.rowTotalToman == this.rowTotalToman);
}

class ZarDealCoinLinesCompanion extends UpdateCompanion<LocalDealCoinLineRow> {
  final Value<String> dealId;
  final Value<String> lineId;
  final Value<int> position;
  final Value<String> coinTypeId;
  final Value<String> coinTypeNameSnapshot;
  final Value<int> quantity;
  final Value<String?> weightPerPieceGrams;
  final Value<String?> fineness;
  final Value<String> pricingMethod;
  final Value<int> unitPriceToman;
  final Value<String?> priceReferenceFineness;
  final Value<int> rowTotalToman;
  final Value<int> rowid;
  const ZarDealCoinLinesCompanion({
    this.dealId = const Value.absent(),
    this.lineId = const Value.absent(),
    this.position = const Value.absent(),
    this.coinTypeId = const Value.absent(),
    this.coinTypeNameSnapshot = const Value.absent(),
    this.quantity = const Value.absent(),
    this.weightPerPieceGrams = const Value.absent(),
    this.fineness = const Value.absent(),
    this.pricingMethod = const Value.absent(),
    this.unitPriceToman = const Value.absent(),
    this.priceReferenceFineness = const Value.absent(),
    this.rowTotalToman = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarDealCoinLinesCompanion.insert({
    required String dealId,
    required String lineId,
    required int position,
    required String coinTypeId,
    required String coinTypeNameSnapshot,
    required int quantity,
    this.weightPerPieceGrams = const Value.absent(),
    this.fineness = const Value.absent(),
    required String pricingMethod,
    required int unitPriceToman,
    this.priceReferenceFineness = const Value.absent(),
    required int rowTotalToman,
    this.rowid = const Value.absent(),
  }) : dealId = Value(dealId),
       lineId = Value(lineId),
       position = Value(position),
       coinTypeId = Value(coinTypeId),
       coinTypeNameSnapshot = Value(coinTypeNameSnapshot),
       quantity = Value(quantity),
       pricingMethod = Value(pricingMethod),
       unitPriceToman = Value(unitPriceToman),
       rowTotalToman = Value(rowTotalToman);
  static Insertable<LocalDealCoinLineRow> custom({
    Expression<String>? dealId,
    Expression<String>? lineId,
    Expression<int>? position,
    Expression<String>? coinTypeId,
    Expression<String>? coinTypeNameSnapshot,
    Expression<int>? quantity,
    Expression<String>? weightPerPieceGrams,
    Expression<String>? fineness,
    Expression<String>? pricingMethod,
    Expression<int>? unitPriceToman,
    Expression<String>? priceReferenceFineness,
    Expression<int>? rowTotalToman,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (dealId != null) 'deal_id': dealId,
      if (lineId != null) 'line_id': lineId,
      if (position != null) 'position': position,
      if (coinTypeId != null) 'coin_type_id': coinTypeId,
      if (coinTypeNameSnapshot != null)
        'coin_type_name_snapshot': coinTypeNameSnapshot,
      if (quantity != null) 'quantity': quantity,
      if (weightPerPieceGrams != null)
        'weight_per_piece_grams': weightPerPieceGrams,
      if (fineness != null) 'fineness': fineness,
      if (pricingMethod != null) 'pricing_method': pricingMethod,
      if (unitPriceToman != null) 'unit_price_toman': unitPriceToman,
      if (priceReferenceFineness != null)
        'price_reference_fineness': priceReferenceFineness,
      if (rowTotalToman != null) 'row_total_toman': rowTotalToman,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarDealCoinLinesCompanion copyWith({
    Value<String>? dealId,
    Value<String>? lineId,
    Value<int>? position,
    Value<String>? coinTypeId,
    Value<String>? coinTypeNameSnapshot,
    Value<int>? quantity,
    Value<String?>? weightPerPieceGrams,
    Value<String?>? fineness,
    Value<String>? pricingMethod,
    Value<int>? unitPriceToman,
    Value<String?>? priceReferenceFineness,
    Value<int>? rowTotalToman,
    Value<int>? rowid,
  }) {
    return ZarDealCoinLinesCompanion(
      dealId: dealId ?? this.dealId,
      lineId: lineId ?? this.lineId,
      position: position ?? this.position,
      coinTypeId: coinTypeId ?? this.coinTypeId,
      coinTypeNameSnapshot: coinTypeNameSnapshot ?? this.coinTypeNameSnapshot,
      quantity: quantity ?? this.quantity,
      weightPerPieceGrams: weightPerPieceGrams ?? this.weightPerPieceGrams,
      fineness: fineness ?? this.fineness,
      pricingMethod: pricingMethod ?? this.pricingMethod,
      unitPriceToman: unitPriceToman ?? this.unitPriceToman,
      priceReferenceFineness:
          priceReferenceFineness ?? this.priceReferenceFineness,
      rowTotalToman: rowTotalToman ?? this.rowTotalToman,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (dealId.present) {
      map['deal_id'] = Variable<String>(dealId.value);
    }
    if (lineId.present) {
      map['line_id'] = Variable<String>(lineId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (coinTypeId.present) {
      map['coin_type_id'] = Variable<String>(coinTypeId.value);
    }
    if (coinTypeNameSnapshot.present) {
      map['coin_type_name_snapshot'] = Variable<String>(
        coinTypeNameSnapshot.value,
      );
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (weightPerPieceGrams.present) {
      map['weight_per_piece_grams'] = Variable<String>(
        weightPerPieceGrams.value,
      );
    }
    if (fineness.present) {
      map['fineness'] = Variable<String>(fineness.value);
    }
    if (pricingMethod.present) {
      map['pricing_method'] = Variable<String>(pricingMethod.value);
    }
    if (unitPriceToman.present) {
      map['unit_price_toman'] = Variable<int>(unitPriceToman.value);
    }
    if (priceReferenceFineness.present) {
      map['price_reference_fineness'] = Variable<String>(
        priceReferenceFineness.value,
      );
    }
    if (rowTotalToman.present) {
      map['row_total_toman'] = Variable<int>(rowTotalToman.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarDealCoinLinesCompanion(')
          ..write('dealId: $dealId, ')
          ..write('lineId: $lineId, ')
          ..write('position: $position, ')
          ..write('coinTypeId: $coinTypeId, ')
          ..write('coinTypeNameSnapshot: $coinTypeNameSnapshot, ')
          ..write('quantity: $quantity, ')
          ..write('weightPerPieceGrams: $weightPerPieceGrams, ')
          ..write('fineness: $fineness, ')
          ..write('pricingMethod: $pricingMethod, ')
          ..write('unitPriceToman: $unitPriceToman, ')
          ..write('priceReferenceFineness: $priceReferenceFineness, ')
          ..write('rowTotalToman: $rowTotalToman, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarSettlementCoinLinesTable extends ZarSettlementCoinLines
    with TableInfo<$ZarSettlementCoinLinesTable, LocalSettlementCoinLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarSettlementCoinLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _settlementIdMeta = const VerificationMeta(
    'settlementId',
  );
  @override
  late final GeneratedColumn<String> settlementId = GeneratedColumn<String>(
    'settlement_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_settlements (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _lineIdMeta = const VerificationMeta('lineId');
  @override
  late final GeneratedColumn<String> lineId = GeneratedColumn<String>(
    'line_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coinTypeIdMeta = const VerificationMeta(
    'coinTypeId',
  );
  @override
  late final GeneratedColumn<String> coinTypeId = GeneratedColumn<String>(
    'coin_type_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coinTypeNameSnapshotMeta =
      const VerificationMeta('coinTypeNameSnapshot');
  @override
  late final GeneratedColumn<String> coinTypeNameSnapshot =
      GeneratedColumn<String>(
        'coin_type_name_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weightPerPieceGramsMeta =
      const VerificationMeta('weightPerPieceGrams');
  @override
  late final GeneratedColumn<String> weightPerPieceGrams =
      GeneratedColumn<String>(
        'weight_per_piece_grams',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _finenessMeta = const VerificationMeta(
    'fineness',
  );
  @override
  late final GeneratedColumn<String> fineness = GeneratedColumn<String>(
    'fineness',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pricingMethodMeta = const VerificationMeta(
    'pricingMethod',
  );
  @override
  late final GeneratedColumn<String> pricingMethod = GeneratedColumn<String>(
    'pricing_method',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitPriceTomanMeta = const VerificationMeta(
    'unitPriceToman',
  );
  @override
  late final GeneratedColumn<int> unitPriceToman = GeneratedColumn<int>(
    'unit_price_toman',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priceReferenceFinenessMeta =
      const VerificationMeta('priceReferenceFineness');
  @override
  late final GeneratedColumn<String> priceReferenceFineness =
      GeneratedColumn<String>(
        'price_reference_fineness',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _rowTotalTomanMeta = const VerificationMeta(
    'rowTotalToman',
  );
  @override
  late final GeneratedColumn<int> rowTotalToman = GeneratedColumn<int>(
    'row_total_toman',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    settlementId,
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
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_settlement_coin_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalSettlementCoinLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('settlement_id')) {
      context.handle(
        _settlementIdMeta,
        settlementId.isAcceptableOrUnknown(
          data['settlement_id']!,
          _settlementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_settlementIdMeta);
    }
    if (data.containsKey('line_id')) {
      context.handle(
        _lineIdMeta,
        lineId.isAcceptableOrUnknown(data['line_id']!, _lineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_lineIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('coin_type_id')) {
      context.handle(
        _coinTypeIdMeta,
        coinTypeId.isAcceptableOrUnknown(
          data['coin_type_id']!,
          _coinTypeIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_coinTypeIdMeta);
    }
    if (data.containsKey('coin_type_name_snapshot')) {
      context.handle(
        _coinTypeNameSnapshotMeta,
        coinTypeNameSnapshot.isAcceptableOrUnknown(
          data['coin_type_name_snapshot']!,
          _coinTypeNameSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_coinTypeNameSnapshotMeta);
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('weight_per_piece_grams')) {
      context.handle(
        _weightPerPieceGramsMeta,
        weightPerPieceGrams.isAcceptableOrUnknown(
          data['weight_per_piece_grams']!,
          _weightPerPieceGramsMeta,
        ),
      );
    }
    if (data.containsKey('fineness')) {
      context.handle(
        _finenessMeta,
        fineness.isAcceptableOrUnknown(data['fineness']!, _finenessMeta),
      );
    }
    if (data.containsKey('pricing_method')) {
      context.handle(
        _pricingMethodMeta,
        pricingMethod.isAcceptableOrUnknown(
          data['pricing_method']!,
          _pricingMethodMeta,
        ),
      );
    }
    if (data.containsKey('unit_price_toman')) {
      context.handle(
        _unitPriceTomanMeta,
        unitPriceToman.isAcceptableOrUnknown(
          data['unit_price_toman']!,
          _unitPriceTomanMeta,
        ),
      );
    }
    if (data.containsKey('price_reference_fineness')) {
      context.handle(
        _priceReferenceFinenessMeta,
        priceReferenceFineness.isAcceptableOrUnknown(
          data['price_reference_fineness']!,
          _priceReferenceFinenessMeta,
        ),
      );
    }
    if (data.containsKey('row_total_toman')) {
      context.handle(
        _rowTotalTomanMeta,
        rowTotalToman.isAcceptableOrUnknown(
          data['row_total_toman']!,
          _rowTotalTomanMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {settlementId, lineId};
  @override
  LocalSettlementCoinLineRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalSettlementCoinLineRow(
      settlementId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settlement_id'],
      )!,
      lineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}line_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      coinTypeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coin_type_id'],
      )!,
      coinTypeNameSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coin_type_name_snapshot'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      )!,
      weightPerPieceGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weight_per_piece_grams'],
      ),
      fineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fineness'],
      ),
      pricingMethod: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pricing_method'],
      ),
      unitPriceToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unit_price_toman'],
      ),
      priceReferenceFineness: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}price_reference_fineness'],
      ),
      rowTotalToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}row_total_toman'],
      ),
    );
  }

  @override
  $ZarSettlementCoinLinesTable createAlias(String alias) {
    return $ZarSettlementCoinLinesTable(attachedDatabase, alias);
  }
}

class LocalSettlementCoinLineRow extends DataClass
    implements Insertable<LocalSettlementCoinLineRow> {
  final String settlementId;
  final String lineId;
  final int position;
  final String coinTypeId;
  final String coinTypeNameSnapshot;
  final int quantity;
  final String? weightPerPieceGrams;
  final String? fineness;
  final String? pricingMethod;
  final int? unitPriceToman;
  final String? priceReferenceFineness;
  final int? rowTotalToman;
  const LocalSettlementCoinLineRow({
    required this.settlementId,
    required this.lineId,
    required this.position,
    required this.coinTypeId,
    required this.coinTypeNameSnapshot,
    required this.quantity,
    this.weightPerPieceGrams,
    this.fineness,
    this.pricingMethod,
    this.unitPriceToman,
    this.priceReferenceFineness,
    this.rowTotalToman,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['settlement_id'] = Variable<String>(settlementId);
    map['line_id'] = Variable<String>(lineId);
    map['position'] = Variable<int>(position);
    map['coin_type_id'] = Variable<String>(coinTypeId);
    map['coin_type_name_snapshot'] = Variable<String>(coinTypeNameSnapshot);
    map['quantity'] = Variable<int>(quantity);
    if (!nullToAbsent || weightPerPieceGrams != null) {
      map['weight_per_piece_grams'] = Variable<String>(weightPerPieceGrams);
    }
    if (!nullToAbsent || fineness != null) {
      map['fineness'] = Variable<String>(fineness);
    }
    if (!nullToAbsent || pricingMethod != null) {
      map['pricing_method'] = Variable<String>(pricingMethod);
    }
    if (!nullToAbsent || unitPriceToman != null) {
      map['unit_price_toman'] = Variable<int>(unitPriceToman);
    }
    if (!nullToAbsent || priceReferenceFineness != null) {
      map['price_reference_fineness'] = Variable<String>(
        priceReferenceFineness,
      );
    }
    if (!nullToAbsent || rowTotalToman != null) {
      map['row_total_toman'] = Variable<int>(rowTotalToman);
    }
    return map;
  }

  ZarSettlementCoinLinesCompanion toCompanion(bool nullToAbsent) {
    return ZarSettlementCoinLinesCompanion(
      settlementId: Value(settlementId),
      lineId: Value(lineId),
      position: Value(position),
      coinTypeId: Value(coinTypeId),
      coinTypeNameSnapshot: Value(coinTypeNameSnapshot),
      quantity: Value(quantity),
      weightPerPieceGrams: weightPerPieceGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(weightPerPieceGrams),
      fineness: fineness == null && nullToAbsent
          ? const Value.absent()
          : Value(fineness),
      pricingMethod: pricingMethod == null && nullToAbsent
          ? const Value.absent()
          : Value(pricingMethod),
      unitPriceToman: unitPriceToman == null && nullToAbsent
          ? const Value.absent()
          : Value(unitPriceToman),
      priceReferenceFineness: priceReferenceFineness == null && nullToAbsent
          ? const Value.absent()
          : Value(priceReferenceFineness),
      rowTotalToman: rowTotalToman == null && nullToAbsent
          ? const Value.absent()
          : Value(rowTotalToman),
    );
  }

  factory LocalSettlementCoinLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalSettlementCoinLineRow(
      settlementId: serializer.fromJson<String>(json['settlementId']),
      lineId: serializer.fromJson<String>(json['lineId']),
      position: serializer.fromJson<int>(json['position']),
      coinTypeId: serializer.fromJson<String>(json['coinTypeId']),
      coinTypeNameSnapshot: serializer.fromJson<String>(
        json['coinTypeNameSnapshot'],
      ),
      quantity: serializer.fromJson<int>(json['quantity']),
      weightPerPieceGrams: serializer.fromJson<String?>(
        json['weightPerPieceGrams'],
      ),
      fineness: serializer.fromJson<String?>(json['fineness']),
      pricingMethod: serializer.fromJson<String?>(json['pricingMethod']),
      unitPriceToman: serializer.fromJson<int?>(json['unitPriceToman']),
      priceReferenceFineness: serializer.fromJson<String?>(
        json['priceReferenceFineness'],
      ),
      rowTotalToman: serializer.fromJson<int?>(json['rowTotalToman']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'settlementId': serializer.toJson<String>(settlementId),
      'lineId': serializer.toJson<String>(lineId),
      'position': serializer.toJson<int>(position),
      'coinTypeId': serializer.toJson<String>(coinTypeId),
      'coinTypeNameSnapshot': serializer.toJson<String>(coinTypeNameSnapshot),
      'quantity': serializer.toJson<int>(quantity),
      'weightPerPieceGrams': serializer.toJson<String?>(weightPerPieceGrams),
      'fineness': serializer.toJson<String?>(fineness),
      'pricingMethod': serializer.toJson<String?>(pricingMethod),
      'unitPriceToman': serializer.toJson<int?>(unitPriceToman),
      'priceReferenceFineness': serializer.toJson<String?>(
        priceReferenceFineness,
      ),
      'rowTotalToman': serializer.toJson<int?>(rowTotalToman),
    };
  }

  LocalSettlementCoinLineRow copyWith({
    String? settlementId,
    String? lineId,
    int? position,
    String? coinTypeId,
    String? coinTypeNameSnapshot,
    int? quantity,
    Value<String?> weightPerPieceGrams = const Value.absent(),
    Value<String?> fineness = const Value.absent(),
    Value<String?> pricingMethod = const Value.absent(),
    Value<int?> unitPriceToman = const Value.absent(),
    Value<String?> priceReferenceFineness = const Value.absent(),
    Value<int?> rowTotalToman = const Value.absent(),
  }) => LocalSettlementCoinLineRow(
    settlementId: settlementId ?? this.settlementId,
    lineId: lineId ?? this.lineId,
    position: position ?? this.position,
    coinTypeId: coinTypeId ?? this.coinTypeId,
    coinTypeNameSnapshot: coinTypeNameSnapshot ?? this.coinTypeNameSnapshot,
    quantity: quantity ?? this.quantity,
    weightPerPieceGrams: weightPerPieceGrams.present
        ? weightPerPieceGrams.value
        : this.weightPerPieceGrams,
    fineness: fineness.present ? fineness.value : this.fineness,
    pricingMethod: pricingMethod.present
        ? pricingMethod.value
        : this.pricingMethod,
    unitPriceToman: unitPriceToman.present
        ? unitPriceToman.value
        : this.unitPriceToman,
    priceReferenceFineness: priceReferenceFineness.present
        ? priceReferenceFineness.value
        : this.priceReferenceFineness,
    rowTotalToman: rowTotalToman.present
        ? rowTotalToman.value
        : this.rowTotalToman,
  );
  LocalSettlementCoinLineRow copyWithCompanion(
    ZarSettlementCoinLinesCompanion data,
  ) {
    return LocalSettlementCoinLineRow(
      settlementId: data.settlementId.present
          ? data.settlementId.value
          : this.settlementId,
      lineId: data.lineId.present ? data.lineId.value : this.lineId,
      position: data.position.present ? data.position.value : this.position,
      coinTypeId: data.coinTypeId.present
          ? data.coinTypeId.value
          : this.coinTypeId,
      coinTypeNameSnapshot: data.coinTypeNameSnapshot.present
          ? data.coinTypeNameSnapshot.value
          : this.coinTypeNameSnapshot,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      weightPerPieceGrams: data.weightPerPieceGrams.present
          ? data.weightPerPieceGrams.value
          : this.weightPerPieceGrams,
      fineness: data.fineness.present ? data.fineness.value : this.fineness,
      pricingMethod: data.pricingMethod.present
          ? data.pricingMethod.value
          : this.pricingMethod,
      unitPriceToman: data.unitPriceToman.present
          ? data.unitPriceToman.value
          : this.unitPriceToman,
      priceReferenceFineness: data.priceReferenceFineness.present
          ? data.priceReferenceFineness.value
          : this.priceReferenceFineness,
      rowTotalToman: data.rowTotalToman.present
          ? data.rowTotalToman.value
          : this.rowTotalToman,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalSettlementCoinLineRow(')
          ..write('settlementId: $settlementId, ')
          ..write('lineId: $lineId, ')
          ..write('position: $position, ')
          ..write('coinTypeId: $coinTypeId, ')
          ..write('coinTypeNameSnapshot: $coinTypeNameSnapshot, ')
          ..write('quantity: $quantity, ')
          ..write('weightPerPieceGrams: $weightPerPieceGrams, ')
          ..write('fineness: $fineness, ')
          ..write('pricingMethod: $pricingMethod, ')
          ..write('unitPriceToman: $unitPriceToman, ')
          ..write('priceReferenceFineness: $priceReferenceFineness, ')
          ..write('rowTotalToman: $rowTotalToman')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    settlementId,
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
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalSettlementCoinLineRow &&
          other.settlementId == this.settlementId &&
          other.lineId == this.lineId &&
          other.position == this.position &&
          other.coinTypeId == this.coinTypeId &&
          other.coinTypeNameSnapshot == this.coinTypeNameSnapshot &&
          other.quantity == this.quantity &&
          other.weightPerPieceGrams == this.weightPerPieceGrams &&
          other.fineness == this.fineness &&
          other.pricingMethod == this.pricingMethod &&
          other.unitPriceToman == this.unitPriceToman &&
          other.priceReferenceFineness == this.priceReferenceFineness &&
          other.rowTotalToman == this.rowTotalToman);
}

class ZarSettlementCoinLinesCompanion
    extends UpdateCompanion<LocalSettlementCoinLineRow> {
  final Value<String> settlementId;
  final Value<String> lineId;
  final Value<int> position;
  final Value<String> coinTypeId;
  final Value<String> coinTypeNameSnapshot;
  final Value<int> quantity;
  final Value<String?> weightPerPieceGrams;
  final Value<String?> fineness;
  final Value<String?> pricingMethod;
  final Value<int?> unitPriceToman;
  final Value<String?> priceReferenceFineness;
  final Value<int?> rowTotalToman;
  final Value<int> rowid;
  const ZarSettlementCoinLinesCompanion({
    this.settlementId = const Value.absent(),
    this.lineId = const Value.absent(),
    this.position = const Value.absent(),
    this.coinTypeId = const Value.absent(),
    this.coinTypeNameSnapshot = const Value.absent(),
    this.quantity = const Value.absent(),
    this.weightPerPieceGrams = const Value.absent(),
    this.fineness = const Value.absent(),
    this.pricingMethod = const Value.absent(),
    this.unitPriceToman = const Value.absent(),
    this.priceReferenceFineness = const Value.absent(),
    this.rowTotalToman = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarSettlementCoinLinesCompanion.insert({
    required String settlementId,
    required String lineId,
    required int position,
    required String coinTypeId,
    required String coinTypeNameSnapshot,
    required int quantity,
    this.weightPerPieceGrams = const Value.absent(),
    this.fineness = const Value.absent(),
    this.pricingMethod = const Value.absent(),
    this.unitPriceToman = const Value.absent(),
    this.priceReferenceFineness = const Value.absent(),
    this.rowTotalToman = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : settlementId = Value(settlementId),
       lineId = Value(lineId),
       position = Value(position),
       coinTypeId = Value(coinTypeId),
       coinTypeNameSnapshot = Value(coinTypeNameSnapshot),
       quantity = Value(quantity);
  static Insertable<LocalSettlementCoinLineRow> custom({
    Expression<String>? settlementId,
    Expression<String>? lineId,
    Expression<int>? position,
    Expression<String>? coinTypeId,
    Expression<String>? coinTypeNameSnapshot,
    Expression<int>? quantity,
    Expression<String>? weightPerPieceGrams,
    Expression<String>? fineness,
    Expression<String>? pricingMethod,
    Expression<int>? unitPriceToman,
    Expression<String>? priceReferenceFineness,
    Expression<int>? rowTotalToman,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (settlementId != null) 'settlement_id': settlementId,
      if (lineId != null) 'line_id': lineId,
      if (position != null) 'position': position,
      if (coinTypeId != null) 'coin_type_id': coinTypeId,
      if (coinTypeNameSnapshot != null)
        'coin_type_name_snapshot': coinTypeNameSnapshot,
      if (quantity != null) 'quantity': quantity,
      if (weightPerPieceGrams != null)
        'weight_per_piece_grams': weightPerPieceGrams,
      if (fineness != null) 'fineness': fineness,
      if (pricingMethod != null) 'pricing_method': pricingMethod,
      if (unitPriceToman != null) 'unit_price_toman': unitPriceToman,
      if (priceReferenceFineness != null)
        'price_reference_fineness': priceReferenceFineness,
      if (rowTotalToman != null) 'row_total_toman': rowTotalToman,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarSettlementCoinLinesCompanion copyWith({
    Value<String>? settlementId,
    Value<String>? lineId,
    Value<int>? position,
    Value<String>? coinTypeId,
    Value<String>? coinTypeNameSnapshot,
    Value<int>? quantity,
    Value<String?>? weightPerPieceGrams,
    Value<String?>? fineness,
    Value<String?>? pricingMethod,
    Value<int?>? unitPriceToman,
    Value<String?>? priceReferenceFineness,
    Value<int?>? rowTotalToman,
    Value<int>? rowid,
  }) {
    return ZarSettlementCoinLinesCompanion(
      settlementId: settlementId ?? this.settlementId,
      lineId: lineId ?? this.lineId,
      position: position ?? this.position,
      coinTypeId: coinTypeId ?? this.coinTypeId,
      coinTypeNameSnapshot: coinTypeNameSnapshot ?? this.coinTypeNameSnapshot,
      quantity: quantity ?? this.quantity,
      weightPerPieceGrams: weightPerPieceGrams ?? this.weightPerPieceGrams,
      fineness: fineness ?? this.fineness,
      pricingMethod: pricingMethod ?? this.pricingMethod,
      unitPriceToman: unitPriceToman ?? this.unitPriceToman,
      priceReferenceFineness:
          priceReferenceFineness ?? this.priceReferenceFineness,
      rowTotalToman: rowTotalToman ?? this.rowTotalToman,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (settlementId.present) {
      map['settlement_id'] = Variable<String>(settlementId.value);
    }
    if (lineId.present) {
      map['line_id'] = Variable<String>(lineId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (coinTypeId.present) {
      map['coin_type_id'] = Variable<String>(coinTypeId.value);
    }
    if (coinTypeNameSnapshot.present) {
      map['coin_type_name_snapshot'] = Variable<String>(
        coinTypeNameSnapshot.value,
      );
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (weightPerPieceGrams.present) {
      map['weight_per_piece_grams'] = Variable<String>(
        weightPerPieceGrams.value,
      );
    }
    if (fineness.present) {
      map['fineness'] = Variable<String>(fineness.value);
    }
    if (pricingMethod.present) {
      map['pricing_method'] = Variable<String>(pricingMethod.value);
    }
    if (unitPriceToman.present) {
      map['unit_price_toman'] = Variable<int>(unitPriceToman.value);
    }
    if (priceReferenceFineness.present) {
      map['price_reference_fineness'] = Variable<String>(
        priceReferenceFineness.value,
      );
    }
    if (rowTotalToman.present) {
      map['row_total_toman'] = Variable<int>(rowTotalToman.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarSettlementCoinLinesCompanion(')
          ..write('settlementId: $settlementId, ')
          ..write('lineId: $lineId, ')
          ..write('position: $position, ')
          ..write('coinTypeId: $coinTypeId, ')
          ..write('coinTypeNameSnapshot: $coinTypeNameSnapshot, ')
          ..write('quantity: $quantity, ')
          ..write('weightPerPieceGrams: $weightPerPieceGrams, ')
          ..write('fineness: $fineness, ')
          ..write('pricingMethod: $pricingMethod, ')
          ..write('unitPriceToman: $unitPriceToman, ')
          ..write('priceReferenceFineness: $priceReferenceFineness, ')
          ..write('rowTotalToman: $rowTotalToman, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarPaymentAllocationsTable extends ZarPaymentAllocations
    with TableInfo<$ZarPaymentAllocationsTable, LocalPaymentAllocationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarPaymentAllocationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _settlementIdMeta = const VerificationMeta(
    'settlementId',
  );
  @override
  late final GeneratedColumn<String> settlementId = GeneratedColumn<String>(
    'settlement_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES zar_settlements (id)',
    ),
  );
  static const VerificationMeta _targetTypeMeta = const VerificationMeta(
    'targetType',
  );
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
    'target_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountTomanMeta = const VerificationMeta(
    'amountToman',
  );
  @override
  late final GeneratedColumn<int> amountToman = GeneratedColumn<int>(
    'amount_toman',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    settlementId,
    targetType,
    targetId,
    amountToman,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_payment_allocations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPaymentAllocationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('settlement_id')) {
      context.handle(
        _settlementIdMeta,
        settlementId.isAcceptableOrUnknown(
          data['settlement_id']!,
          _settlementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_settlementIdMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
        _targetTypeMeta,
        targetType.isAcceptableOrUnknown(data['target_type']!, _targetTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('amount_toman')) {
      context.handle(
        _amountTomanMeta,
        amountToman.isAcceptableOrUnknown(
          data['amount_toman']!,
          _amountTomanMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountTomanMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {settlementId, targetType, targetId};
  @override
  LocalPaymentAllocationRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPaymentAllocationRow(
      settlementId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settlement_id'],
      )!,
      targetType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_type'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      amountToman: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_toman'],
      )!,
    );
  }

  @override
  $ZarPaymentAllocationsTable createAlias(String alias) {
    return $ZarPaymentAllocationsTable(attachedDatabase, alias);
  }
}

class LocalPaymentAllocationRow extends DataClass
    implements Insertable<LocalPaymentAllocationRow> {
  final String settlementId;
  final String targetType;
  final String targetId;
  final int amountToman;
  const LocalPaymentAllocationRow({
    required this.settlementId,
    required this.targetType,
    required this.targetId,
    required this.amountToman,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['settlement_id'] = Variable<String>(settlementId);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['amount_toman'] = Variable<int>(amountToman);
    return map;
  }

  ZarPaymentAllocationsCompanion toCompanion(bool nullToAbsent) {
    return ZarPaymentAllocationsCompanion(
      settlementId: Value(settlementId),
      targetType: Value(targetType),
      targetId: Value(targetId),
      amountToman: Value(amountToman),
    );
  }

  factory LocalPaymentAllocationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPaymentAllocationRow(
      settlementId: serializer.fromJson<String>(json['settlementId']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      amountToman: serializer.fromJson<int>(json['amountToman']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'settlementId': serializer.toJson<String>(settlementId),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'amountToman': serializer.toJson<int>(amountToman),
    };
  }

  LocalPaymentAllocationRow copyWith({
    String? settlementId,
    String? targetType,
    String? targetId,
    int? amountToman,
  }) => LocalPaymentAllocationRow(
    settlementId: settlementId ?? this.settlementId,
    targetType: targetType ?? this.targetType,
    targetId: targetId ?? this.targetId,
    amountToman: amountToman ?? this.amountToman,
  );
  LocalPaymentAllocationRow copyWithCompanion(
    ZarPaymentAllocationsCompanion data,
  ) {
    return LocalPaymentAllocationRow(
      settlementId: data.settlementId.present
          ? data.settlementId.value
          : this.settlementId,
      targetType: data.targetType.present
          ? data.targetType.value
          : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      amountToman: data.amountToman.present
          ? data.amountToman.value
          : this.amountToman,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPaymentAllocationRow(')
          ..write('settlementId: $settlementId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('amountToman: $amountToman')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(settlementId, targetType, targetId, amountToman);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPaymentAllocationRow &&
          other.settlementId == this.settlementId &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.amountToman == this.amountToman);
}

class ZarPaymentAllocationsCompanion
    extends UpdateCompanion<LocalPaymentAllocationRow> {
  final Value<String> settlementId;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<int> amountToman;
  final Value<int> rowid;
  const ZarPaymentAllocationsCompanion({
    this.settlementId = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.amountToman = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarPaymentAllocationsCompanion.insert({
    required String settlementId,
    required String targetType,
    required String targetId,
    required int amountToman,
    this.rowid = const Value.absent(),
  }) : settlementId = Value(settlementId),
       targetType = Value(targetType),
       targetId = Value(targetId),
       amountToman = Value(amountToman);
  static Insertable<LocalPaymentAllocationRow> custom({
    Expression<String>? settlementId,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<int>? amountToman,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (settlementId != null) 'settlement_id': settlementId,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (amountToman != null) 'amount_toman': amountToman,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarPaymentAllocationsCompanion copyWith({
    Value<String>? settlementId,
    Value<String>? targetType,
    Value<String>? targetId,
    Value<int>? amountToman,
    Value<int>? rowid,
  }) {
    return ZarPaymentAllocationsCompanion(
      settlementId: settlementId ?? this.settlementId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      amountToman: amountToman ?? this.amountToman,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (settlementId.present) {
      map['settlement_id'] = Variable<String>(settlementId.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (amountToman.present) {
      map['amount_toman'] = Variable<int>(amountToman.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarPaymentAllocationsCompanion(')
          ..write('settlementId: $settlementId, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('amountToman: $amountToman, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarCurrencyTypesTable extends ZarCurrencyTypes
    with TableInfo<$ZarCurrencyTypesTable, LocalCurrencyTypeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarCurrencyTypesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    code,
    archived,
    createdAtMicros,
    updatedAtMicros,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_currency_types';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCurrencyTypeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCurrencyTypeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCurrencyTypeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
    );
  }

  @override
  $ZarCurrencyTypesTable createAlias(String alias) {
    return $ZarCurrencyTypesTable(attachedDatabase, alias);
  }
}

class LocalCurrencyTypeRow extends DataClass
    implements Insertable<LocalCurrencyTypeRow> {
  final String id;
  final String name;
  final String code;
  final bool archived;
  final int createdAtMicros;
  final int updatedAtMicros;
  const LocalCurrencyTypeRow({
    required this.id,
    required this.name,
    required this.code,
    required this.archived,
    required this.createdAtMicros,
    required this.updatedAtMicros,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['code'] = Variable<String>(code);
    map['archived'] = Variable<bool>(archived);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    return map;
  }

  ZarCurrencyTypesCompanion toCompanion(bool nullToAbsent) {
    return ZarCurrencyTypesCompanion(
      id: Value(id),
      name: Value(name),
      code: Value(code),
      archived: Value(archived),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
    );
  }

  factory LocalCurrencyTypeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCurrencyTypeRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      code: serializer.fromJson<String>(json['code']),
      archived: serializer.fromJson<bool>(json['archived']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'code': serializer.toJson<String>(code),
      'archived': serializer.toJson<bool>(archived),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
    };
  }

  LocalCurrencyTypeRow copyWith({
    String? id,
    String? name,
    String? code,
    bool? archived,
    int? createdAtMicros,
    int? updatedAtMicros,
  }) => LocalCurrencyTypeRow(
    id: id ?? this.id,
    name: name ?? this.name,
    code: code ?? this.code,
    archived: archived ?? this.archived,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
  );
  LocalCurrencyTypeRow copyWithCompanion(ZarCurrencyTypesCompanion data) {
    return LocalCurrencyTypeRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      code: data.code.present ? data.code.value : this.code,
      archived: data.archived.present ? data.archived.value : this.archived,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCurrencyTypeRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, code, archived, createdAtMicros, updatedAtMicros);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCurrencyTypeRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.code == this.code &&
          other.archived == this.archived &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros);
}

class ZarCurrencyTypesCompanion extends UpdateCompanion<LocalCurrencyTypeRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> code;
  final Value<bool> archived;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<int> rowid;
  const ZarCurrencyTypesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.code = const Value.absent(),
    this.archived = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarCurrencyTypesCompanion.insert({
    required String id,
    required String name,
    required String code,
    this.archived = const Value.absent(),
    required int createdAtMicros,
    required int updatedAtMicros,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       code = Value(code),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<LocalCurrencyTypeRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? code,
    Expression<bool>? archived,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (archived != null) 'archived': archived,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarCurrencyTypesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? code,
    Value<bool>? archived,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<int>? rowid,
  }) {
    return ZarCurrencyTypesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      archived: archived ?? this.archived,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarCurrencyTypesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarCashboxesTable extends ZarCashboxes
    with TableInfo<$ZarCashboxesTable, LocalCashboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarCashboxesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    archived,
    createdAtMicros,
    updatedAtMicros,
    createdBy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_cashboxes';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalCashboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalCashboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalCashboxRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
    );
  }

  @override
  $ZarCashboxesTable createAlias(String alias) {
    return $ZarCashboxesTable(attachedDatabase, alias);
  }
}

class LocalCashboxRow extends DataClass implements Insertable<LocalCashboxRow> {
  final String id;
  final String name;
  final bool archived;
  final int createdAtMicros;
  final int updatedAtMicros;
  final String? createdBy;
  const LocalCashboxRow({
    required this.id,
    required this.name,
    required this.archived,
    required this.createdAtMicros,
    required this.updatedAtMicros,
    this.createdBy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['archived'] = Variable<bool>(archived);
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    return map;
  }

  ZarCashboxesCompanion toCompanion(bool nullToAbsent) {
    return ZarCashboxesCompanion(
      id: Value(id),
      name: Value(name),
      archived: Value(archived),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
    );
  }

  factory LocalCashboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalCashboxRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      archived: serializer.fromJson<bool>(json['archived']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'archived': serializer.toJson<bool>(archived),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
      'createdBy': serializer.toJson<String?>(createdBy),
    };
  }

  LocalCashboxRow copyWith({
    String? id,
    String? name,
    bool? archived,
    int? createdAtMicros,
    int? updatedAtMicros,
    Value<String?> createdBy = const Value.absent(),
  }) => LocalCashboxRow(
    id: id ?? this.id,
    name: name ?? this.name,
    archived: archived ?? this.archived,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
  );
  LocalCashboxRow copyWithCompanion(ZarCashboxesCompanion data) {
    return LocalCashboxRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      archived: data.archived.present ? data.archived.value : this.archived,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalCashboxRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('createdBy: $createdBy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    archived,
    createdAtMicros,
    updatedAtMicros,
    createdBy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalCashboxRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.archived == this.archived &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros &&
          other.createdBy == this.createdBy);
}

class ZarCashboxesCompanion extends UpdateCompanion<LocalCashboxRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> archived;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<String?> createdBy;
  final Value<int> rowid;
  const ZarCashboxesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.archived = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarCashboxesCompanion.insert({
    required String id,
    required String name,
    this.archived = const Value.absent(),
    required int createdAtMicros,
    required int updatedAtMicros,
    this.createdBy = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<LocalCashboxRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? archived,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<String>? createdBy,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (archived != null) 'archived': archived,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (createdBy != null) 'created_by': createdBy,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarCashboxesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? archived,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<String?>? createdBy,
    Value<int>? rowid,
  }) {
    return ZarCashboxesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      archived: archived ?? this.archived,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      createdBy: createdBy ?? this.createdBy,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarCashboxesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('archived: $archived, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('createdBy: $createdBy, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ZarSyncOutboxEntriesTable extends ZarSyncOutboxEntries
    with TableInfo<$ZarSyncOutboxEntriesTable, ZarSyncOutboxEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ZarSyncOutboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseRevisionMeta = const VerificationMeta(
    'baseRevision',
  );
  @override
  late final GeneratedColumn<int> baseRevision = GeneratedColumn<int>(
    'base_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMicrosMeta = const VerificationMeta(
    'createdAtMicros',
  );
  @override
  late final GeneratedColumn<int> createdAtMicros = GeneratedColumn<int>(
    'created_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMicrosMeta = const VerificationMeta(
    'updatedAtMicros',
  );
  @override
  late final GeneratedColumn<int> updatedAtMicros = GeneratedColumn<int>(
    'updated_at_micros',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entityType,
    entityId,
    op,
    payloadJson,
    baseRevision,
    attempts,
    status,
    lastError,
    createdAtMicros,
    updatedAtMicros,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'zar_sync_outbox_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ZarSyncOutboxEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('base_revision')) {
      context.handle(
        _baseRevisionMeta,
        baseRevision.isAcceptableOrUnknown(
          data['base_revision']!,
          _baseRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseRevisionMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('created_at_micros')) {
      context.handle(
        _createdAtMicrosMeta,
        createdAtMicros.isAcceptableOrUnknown(
          data['created_at_micros']!,
          _createdAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMicrosMeta);
    }
    if (data.containsKey('updated_at_micros')) {
      context.handle(
        _updatedAtMicrosMeta,
        updatedAtMicros.isAcceptableOrUnknown(
          data['updated_at_micros']!,
          _updatedAtMicrosMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMicrosMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ZarSyncOutboxEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ZarSyncOutboxEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      baseRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_revision'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_micros'],
      )!,
      updatedAtMicros: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_micros'],
      )!,
    );
  }

  @override
  $ZarSyncOutboxEntriesTable createAlias(String alias) {
    return $ZarSyncOutboxEntriesTable(attachedDatabase, alias);
  }
}

class ZarSyncOutboxEntryRow extends DataClass
    implements Insertable<ZarSyncOutboxEntryRow> {
  final String id;
  final String entityType;
  final String entityId;
  final String op;
  final String payloadJson;
  final int baseRevision;
  final int attempts;
  final String status;
  final String? lastError;
  final int createdAtMicros;
  final int updatedAtMicros;
  const ZarSyncOutboxEntryRow({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.op,
    required this.payloadJson,
    required this.baseRevision,
    required this.attempts,
    required this.status,
    this.lastError,
    required this.createdAtMicros,
    required this.updatedAtMicros,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['op'] = Variable<String>(op);
    map['payload_json'] = Variable<String>(payloadJson);
    map['base_revision'] = Variable<int>(baseRevision);
    map['attempts'] = Variable<int>(attempts);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at_micros'] = Variable<int>(createdAtMicros);
    map['updated_at_micros'] = Variable<int>(updatedAtMicros);
    return map;
  }

  ZarSyncOutboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return ZarSyncOutboxEntriesCompanion(
      id: Value(id),
      entityType: Value(entityType),
      entityId: Value(entityId),
      op: Value(op),
      payloadJson: Value(payloadJson),
      baseRevision: Value(baseRevision),
      attempts: Value(attempts),
      status: Value(status),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAtMicros: Value(createdAtMicros),
      updatedAtMicros: Value(updatedAtMicros),
    );
  }

  factory ZarSyncOutboxEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ZarSyncOutboxEntryRow(
      id: serializer.fromJson<String>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      op: serializer.fromJson<String>(json['op']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      baseRevision: serializer.fromJson<int>(json['baseRevision']),
      attempts: serializer.fromJson<int>(json['attempts']),
      status: serializer.fromJson<String>(json['status']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAtMicros: serializer.fromJson<int>(json['createdAtMicros']),
      updatedAtMicros: serializer.fromJson<int>(json['updatedAtMicros']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'op': serializer.toJson<String>(op),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'baseRevision': serializer.toJson<int>(baseRevision),
      'attempts': serializer.toJson<int>(attempts),
      'status': serializer.toJson<String>(status),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAtMicros': serializer.toJson<int>(createdAtMicros),
      'updatedAtMicros': serializer.toJson<int>(updatedAtMicros),
    };
  }

  ZarSyncOutboxEntryRow copyWith({
    String? id,
    String? entityType,
    String? entityId,
    String? op,
    String? payloadJson,
    int? baseRevision,
    int? attempts,
    String? status,
    Value<String?> lastError = const Value.absent(),
    int? createdAtMicros,
    int? updatedAtMicros,
  }) => ZarSyncOutboxEntryRow(
    id: id ?? this.id,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    op: op ?? this.op,
    payloadJson: payloadJson ?? this.payloadJson,
    baseRevision: baseRevision ?? this.baseRevision,
    attempts: attempts ?? this.attempts,
    status: status ?? this.status,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAtMicros: createdAtMicros ?? this.createdAtMicros,
    updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
  );
  ZarSyncOutboxEntryRow copyWithCompanion(ZarSyncOutboxEntriesCompanion data) {
    return ZarSyncOutboxEntryRow(
      id: data.id.present ? data.id.value : this.id,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      op: data.op.present ? data.op.value : this.op,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      baseRevision: data.baseRevision.present
          ? data.baseRevision.value
          : this.baseRevision,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      status: data.status.present ? data.status.value : this.status,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAtMicros: data.createdAtMicros.present
          ? data.createdAtMicros.value
          : this.createdAtMicros,
      updatedAtMicros: data.updatedAtMicros.present
          ? data.updatedAtMicros.value
          : this.updatedAtMicros,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ZarSyncOutboxEntryRow(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('op: $op, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('baseRevision: $baseRevision, ')
          ..write('attempts: $attempts, ')
          ..write('status: $status, ')
          ..write('lastError: $lastError, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entityType,
    entityId,
    op,
    payloadJson,
    baseRevision,
    attempts,
    status,
    lastError,
    createdAtMicros,
    updatedAtMicros,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ZarSyncOutboxEntryRow &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.op == this.op &&
          other.payloadJson == this.payloadJson &&
          other.baseRevision == this.baseRevision &&
          other.attempts == this.attempts &&
          other.status == this.status &&
          other.lastError == this.lastError &&
          other.createdAtMicros == this.createdAtMicros &&
          other.updatedAtMicros == this.updatedAtMicros);
}

class ZarSyncOutboxEntriesCompanion
    extends UpdateCompanion<ZarSyncOutboxEntryRow> {
  final Value<String> id;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> op;
  final Value<String> payloadJson;
  final Value<int> baseRevision;
  final Value<int> attempts;
  final Value<String> status;
  final Value<String?> lastError;
  final Value<int> createdAtMicros;
  final Value<int> updatedAtMicros;
  final Value<int> rowid;
  const ZarSyncOutboxEntriesCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.op = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.baseRevision = const Value.absent(),
    this.attempts = const Value.absent(),
    this.status = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAtMicros = const Value.absent(),
    this.updatedAtMicros = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ZarSyncOutboxEntriesCompanion.insert({
    required String id,
    required String entityType,
    required String entityId,
    required String op,
    required String payloadJson,
    required int baseRevision,
    this.attempts = const Value.absent(),
    this.status = const Value.absent(),
    this.lastError = const Value.absent(),
    required int createdAtMicros,
    required int updatedAtMicros,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entityType = Value(entityType),
       entityId = Value(entityId),
       op = Value(op),
       payloadJson = Value(payloadJson),
       baseRevision = Value(baseRevision),
       createdAtMicros = Value(createdAtMicros),
       updatedAtMicros = Value(updatedAtMicros);
  static Insertable<ZarSyncOutboxEntryRow> custom({
    Expression<String>? id,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? op,
    Expression<String>? payloadJson,
    Expression<int>? baseRevision,
    Expression<int>? attempts,
    Expression<String>? status,
    Expression<String>? lastError,
    Expression<int>? createdAtMicros,
    Expression<int>? updatedAtMicros,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (op != null) 'op': op,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (baseRevision != null) 'base_revision': baseRevision,
      if (attempts != null) 'attempts': attempts,
      if (status != null) 'status': status,
      if (lastError != null) 'last_error': lastError,
      if (createdAtMicros != null) 'created_at_micros': createdAtMicros,
      if (updatedAtMicros != null) 'updated_at_micros': updatedAtMicros,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ZarSyncOutboxEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? op,
    Value<String>? payloadJson,
    Value<int>? baseRevision,
    Value<int>? attempts,
    Value<String>? status,
    Value<String?>? lastError,
    Value<int>? createdAtMicros,
    Value<int>? updatedAtMicros,
    Value<int>? rowid,
  }) {
    return ZarSyncOutboxEntriesCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      op: op ?? this.op,
      payloadJson: payloadJson ?? this.payloadJson,
      baseRevision: baseRevision ?? this.baseRevision,
      attempts: attempts ?? this.attempts,
      status: status ?? this.status,
      lastError: lastError ?? this.lastError,
      createdAtMicros: createdAtMicros ?? this.createdAtMicros,
      updatedAtMicros: updatedAtMicros ?? this.updatedAtMicros,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (baseRevision.present) {
      map['base_revision'] = Variable<int>(baseRevision.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAtMicros.present) {
      map['created_at_micros'] = Variable<int>(createdAtMicros.value);
    }
    if (updatedAtMicros.present) {
      map['updated_at_micros'] = Variable<int>(updatedAtMicros.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ZarSyncOutboxEntriesCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('op: $op, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('baseRevision: $baseRevision, ')
          ..write('attempts: $attempts, ')
          ..write('status: $status, ')
          ..write('lastError: $lastError, ')
          ..write('createdAtMicros: $createdAtMicros, ')
          ..write('updatedAtMicros: $updatedAtMicros, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ZarLocalDatabase extends GeneratedDatabase {
  _$ZarLocalDatabase(QueryExecutor e) : super(e);
  $ZarLocalDatabaseManager get managers => $ZarLocalDatabaseManager(this);
  late final $ZarPeopleTable zarPeople = $ZarPeopleTable(this);
  late final $ZarDealsTable zarDeals = $ZarDealsTable(this);
  late final $ZarSettlementsTable zarSettlements = $ZarSettlementsTable(this);
  late final $ZarReminderRulesTable zarReminderRules = $ZarReminderRulesTable(
    this,
  );
  late final $ZarLocalMetadataTable zarLocalMetadata = $ZarLocalMetadataTable(
    this,
  );
  late final $ZarCoinTypesTable zarCoinTypes = $ZarCoinTypesTable(this);
  late final $ZarDealCoinLinesTable zarDealCoinLines = $ZarDealCoinLinesTable(
    this,
  );
  late final $ZarSettlementCoinLinesTable zarSettlementCoinLines =
      $ZarSettlementCoinLinesTable(this);
  late final $ZarPaymentAllocationsTable zarPaymentAllocations =
      $ZarPaymentAllocationsTable(this);
  late final $ZarCurrencyTypesTable zarCurrencyTypes = $ZarCurrencyTypesTable(
    this,
  );
  late final $ZarCashboxesTable zarCashboxes = $ZarCashboxesTable(this);
  late final $ZarSyncOutboxEntriesTable zarSyncOutboxEntries =
      $ZarSyncOutboxEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    zarPeople,
    zarDeals,
    zarSettlements,
    zarReminderRules,
    zarLocalMetadata,
    zarCoinTypes,
    zarDealCoinLines,
    zarSettlementCoinLines,
    zarPaymentAllocations,
    zarCurrencyTypes,
    zarCashboxes,
    zarSyncOutboxEntries,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'zar_settlements',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('zar_reminder_rules', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'zar_deals',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('zar_deal_coin_lines', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'zar_settlements',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('zar_settlement_coin_lines', kind: UpdateKind.delete),
      ],
    ),
  ]);
}

typedef $$ZarPeopleTableCreateCompanionBuilder =
    ZarPeopleCompanion Function({
      required String id,
      required String displayName,
      Value<String?> phone,
      Value<String?> note,
      Value<bool> archived,
      required int createdAtMicros,
      required int updatedAtMicros,
      required String createdBy,
      Value<int> rowid,
    });
typedef $$ZarPeopleTableUpdateCompanionBuilder =
    ZarPeopleCompanion Function({
      Value<String> id,
      Value<String> displayName,
      Value<String?> phone,
      Value<String?> note,
      Value<bool> archived,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<String> createdBy,
      Value<int> rowid,
    });

final class $$ZarPeopleTableReferences
    extends
        BaseReferences<_$ZarLocalDatabase, $ZarPeopleTable, LocalPersonRow> {
  $$ZarPeopleTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ZarDealsTable, List<LocalDealRow>>
  _zarDealsRefsTable(_$ZarLocalDatabase db) => MultiTypedResultKey.fromTable(
    db.zarDeals,
    aliasName: 'zar_people__id__zar_deals__person_id',
  );

  $$ZarDealsTableProcessedTableManager get zarDealsRefs {
    final manager = $$ZarDealsTableTableManager(
      $_db,
      $_db.zarDeals,
    ).filter((f) => f.personId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_zarDealsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ZarSettlementsTable, List<LocalSettlementRow>>
  _zarSettlementsRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarSettlements,
        aliasName: 'zar_people__id__zar_settlements__person_id',
      );

  $$ZarSettlementsTableProcessedTableManager get zarSettlementsRefs {
    final manager = $$ZarSettlementsTableTableManager(
      $_db,
      $_db.zarSettlements,
    ).filter((f) => f.personId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_zarSettlementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ZarPeopleTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarPeopleTable> {
  $$ZarPeopleTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> zarDealsRefs(
    Expression<bool> Function($$ZarDealsTableFilterComposer f) f,
  ) {
    final $$ZarDealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.personId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableFilterComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> zarSettlementsRefs(
    Expression<bool> Function($$ZarSettlementsTableFilterComposer f) f,
  ) {
    final $$ZarSettlementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.personId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableFilterComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ZarPeopleTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarPeopleTable> {
  $$ZarPeopleTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarPeopleTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarPeopleTable> {
  $$ZarPeopleTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  Expression<T> zarDealsRefs<T extends Object>(
    Expression<T> Function($$ZarDealsTableAnnotationComposer a) f,
  ) {
    final $$ZarDealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.personId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> zarSettlementsRefs<T extends Object>(
    Expression<T> Function($$ZarSettlementsTableAnnotationComposer a) f,
  ) {
    final $$ZarSettlementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.personId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ZarPeopleTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarPeopleTable,
          LocalPersonRow,
          $$ZarPeopleTableFilterComposer,
          $$ZarPeopleTableOrderingComposer,
          $$ZarPeopleTableAnnotationComposer,
          $$ZarPeopleTableCreateCompanionBuilder,
          $$ZarPeopleTableUpdateCompanionBuilder,
          (LocalPersonRow, $$ZarPeopleTableReferences),
          LocalPersonRow,
          PrefetchHooks Function({bool zarDealsRefs, bool zarSettlementsRefs})
        > {
  $$ZarPeopleTableTableManager(_$ZarLocalDatabase db, $ZarPeopleTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarPeopleTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarPeopleTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarPeopleTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<String> createdBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarPeopleCompanion(
                id: id,
                displayName: displayName,
                phone: phone,
                note: note,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                createdBy: createdBy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String displayName,
                Value<String?> phone = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                required int createdAtMicros,
                required int updatedAtMicros,
                required String createdBy,
                Value<int> rowid = const Value.absent(),
              }) => ZarPeopleCompanion.insert(
                id: id,
                displayName: displayName,
                phone: phone,
                note: note,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                createdBy: createdBy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarPeopleTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({zarDealsRefs = false, zarSettlementsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (zarDealsRefs) db.zarDeals,
                    if (zarSettlementsRefs) db.zarSettlements,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (zarDealsRefs)
                        await $_getPrefetchedData<
                          LocalPersonRow,
                          $ZarPeopleTable,
                          LocalDealRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarPeopleTableReferences
                              ._zarDealsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarPeopleTableReferences(
                                db,
                                table,
                                p0,
                              ).zarDealsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.personId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (zarSettlementsRefs)
                        await $_getPrefetchedData<
                          LocalPersonRow,
                          $ZarPeopleTable,
                          LocalSettlementRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarPeopleTableReferences
                              ._zarSettlementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarPeopleTableReferences(
                                db,
                                table,
                                p0,
                              ).zarSettlementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.personId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ZarPeopleTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarPeopleTable,
      LocalPersonRow,
      $$ZarPeopleTableFilterComposer,
      $$ZarPeopleTableOrderingComposer,
      $$ZarPeopleTableAnnotationComposer,
      $$ZarPeopleTableCreateCompanionBuilder,
      $$ZarPeopleTableUpdateCompanionBuilder,
      (LocalPersonRow, $$ZarPeopleTableReferences),
      LocalPersonRow,
      PrefetchHooks Function({bool zarDealsRefs, bool zarSettlementsRefs})
    >;
typedef $$ZarDealsTableCreateCompanionBuilder =
    ZarDealsCompanion Function({
      required String id,
      required String businessId,
      required String type,
      required String personId,
      required String assetType,
      Value<String?> goldDecimal,
      Value<String?> goldUnit,
      Value<String?> goldPurity,
      Value<String?> currencyCode,
      Value<int?> currencyMinorUnits,
      Value<int?> currencyMinorUnitScale,
      Value<String?> pricingKind,
      Value<int?> goldFineness,
      Value<String?> goldFinenessDecimal,
      Value<String?> goldPriceReferenceFineness,
      Value<String?> goldInputDecimal,
      Value<String?> goldInputUnit,
      Value<String?> goldPriceUnit,
      Value<String?> tomanRateDecimal,
      Value<int?> totalToman,
      required int dealAtMicros,
      required String status,
      Value<String?> note,
      required String createdBy,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<String?> cashboxId,
      Value<int> rowid,
    });
typedef $$ZarDealsTableUpdateCompanionBuilder =
    ZarDealsCompanion Function({
      Value<String> id,
      Value<String> businessId,
      Value<String> type,
      Value<String> personId,
      Value<String> assetType,
      Value<String?> goldDecimal,
      Value<String?> goldUnit,
      Value<String?> goldPurity,
      Value<String?> currencyCode,
      Value<int?> currencyMinorUnits,
      Value<int?> currencyMinorUnitScale,
      Value<String?> pricingKind,
      Value<int?> goldFineness,
      Value<String?> goldFinenessDecimal,
      Value<String?> goldPriceReferenceFineness,
      Value<String?> goldInputDecimal,
      Value<String?> goldInputUnit,
      Value<String?> goldPriceUnit,
      Value<String?> tomanRateDecimal,
      Value<int?> totalToman,
      Value<int> dealAtMicros,
      Value<String> status,
      Value<String?> note,
      Value<String> createdBy,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<String?> cashboxId,
      Value<int> rowid,
    });

final class $$ZarDealsTableReferences
    extends BaseReferences<_$ZarLocalDatabase, $ZarDealsTable, LocalDealRow> {
  $$ZarDealsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ZarPeopleTable _personIdTable(_$ZarLocalDatabase db) =>
      db.zarPeople.createAlias('zar_deals__person_id__zar_people__id');

  $$ZarPeopleTableProcessedTableManager get personId {
    final $_column = $_itemColumn<String>('person_id')!;

    final manager = $$ZarPeopleTableTableManager(
      $_db,
      $_db.zarPeople,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_personIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ZarSettlementsTable, List<LocalSettlementRow>>
  _zarSettlementsRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarSettlements,
        aliasName: 'zar_deals__id__zar_settlements__deal_id',
      );

  $$ZarSettlementsTableProcessedTableManager get zarSettlementsRefs {
    final manager = $$ZarSettlementsTableTableManager(
      $_db,
      $_db.zarSettlements,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_zarSettlementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ZarDealCoinLinesTable, List<LocalDealCoinLineRow>>
  _zarDealCoinLinesRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarDealCoinLines,
        aliasName: 'zar_deals__id__zar_deal_coin_lines__deal_id',
      );

  $$ZarDealCoinLinesTableProcessedTableManager get zarDealCoinLinesRefs {
    final manager = $$ZarDealCoinLinesTableTableManager(
      $_db,
      $_db.zarDealCoinLines,
    ).filter((f) => f.dealId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _zarDealCoinLinesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ZarDealsTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealsTable> {
  $$ZarDealsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assetType => $composableBuilder(
    column: $table.assetType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldUnit => $composableBuilder(
    column: $table.goldUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pricingKind => $composableBuilder(
    column: $table.pricingKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goldFineness => $composableBuilder(
    column: $table.goldFineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldFinenessDecimal => $composableBuilder(
    column: $table.goldFinenessDecimal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldPriceReferenceFineness => $composableBuilder(
    column: $table.goldPriceReferenceFineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldInputDecimal => $composableBuilder(
    column: $table.goldInputDecimal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldInputUnit => $composableBuilder(
    column: $table.goldInputUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldPriceUnit => $composableBuilder(
    column: $table.goldPriceUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tomanRateDecimal => $composableBuilder(
    column: $table.tomanRateDecimal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalToman => $composableBuilder(
    column: $table.totalToman,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dealAtMicros => $composableBuilder(
    column: $table.dealAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cashboxId => $composableBuilder(
    column: $table.cashboxId,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarPeopleTableFilterComposer get personId {
    final $$ZarPeopleTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableFilterComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> zarSettlementsRefs(
    Expression<bool> Function($$ZarSettlementsTableFilterComposer f) f,
  ) {
    final $$ZarSettlementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableFilterComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> zarDealCoinLinesRefs(
    Expression<bool> Function($$ZarDealCoinLinesTableFilterComposer f) f,
  ) {
    final $$ZarDealCoinLinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarDealCoinLines,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealCoinLinesTableFilterComposer(
            $db: $db,
            $table: $db.zarDealCoinLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ZarDealsTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealsTable> {
  $$ZarDealsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assetType => $composableBuilder(
    column: $table.assetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldUnit => $composableBuilder(
    column: $table.goldUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pricingKind => $composableBuilder(
    column: $table.pricingKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goldFineness => $composableBuilder(
    column: $table.goldFineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldFinenessDecimal => $composableBuilder(
    column: $table.goldFinenessDecimal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldPriceReferenceFineness => $composableBuilder(
    column: $table.goldPriceReferenceFineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldInputDecimal => $composableBuilder(
    column: $table.goldInputDecimal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldInputUnit => $composableBuilder(
    column: $table.goldInputUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldPriceUnit => $composableBuilder(
    column: $table.goldPriceUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tomanRateDecimal => $composableBuilder(
    column: $table.tomanRateDecimal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalToman => $composableBuilder(
    column: $table.totalToman,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dealAtMicros => $composableBuilder(
    column: $table.dealAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cashboxId => $composableBuilder(
    column: $table.cashboxId,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarPeopleTableOrderingComposer get personId {
    final $$ZarPeopleTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableOrderingComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarDealsTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealsTable> {
  $$ZarDealsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get assetType =>
      $composableBuilder(column: $table.assetType, builder: (column) => column);

  GeneratedColumn<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldUnit =>
      $composableBuilder(column: $table.goldUnit, builder: (column) => column);

  GeneratedColumn<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pricingKind => $composableBuilder(
    column: $table.pricingKind,
    builder: (column) => column,
  );

  GeneratedColumn<int> get goldFineness => $composableBuilder(
    column: $table.goldFineness,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldFinenessDecimal => $composableBuilder(
    column: $table.goldFinenessDecimal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldPriceReferenceFineness => $composableBuilder(
    column: $table.goldPriceReferenceFineness,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldInputDecimal => $composableBuilder(
    column: $table.goldInputDecimal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldInputUnit => $composableBuilder(
    column: $table.goldInputUnit,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldPriceUnit => $composableBuilder(
    column: $table.goldPriceUnit,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tomanRateDecimal => $composableBuilder(
    column: $table.tomanRateDecimal,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalToman => $composableBuilder(
    column: $table.totalToman,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dealAtMicros => $composableBuilder(
    column: $table.dealAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cashboxId =>
      $composableBuilder(column: $table.cashboxId, builder: (column) => column);

  $$ZarPeopleTableAnnotationComposer get personId {
    final $$ZarPeopleTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableAnnotationComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> zarSettlementsRefs<T extends Object>(
    Expression<T> Function($$ZarSettlementsTableAnnotationComposer a) f,
  ) {
    final $$ZarSettlementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> zarDealCoinLinesRefs<T extends Object>(
    Expression<T> Function($$ZarDealCoinLinesTableAnnotationComposer a) f,
  ) {
    final $$ZarDealCoinLinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarDealCoinLines,
      getReferencedColumn: (t) => t.dealId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealCoinLinesTableAnnotationComposer(
            $db: $db,
            $table: $db.zarDealCoinLines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ZarDealsTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarDealsTable,
          LocalDealRow,
          $$ZarDealsTableFilterComposer,
          $$ZarDealsTableOrderingComposer,
          $$ZarDealsTableAnnotationComposer,
          $$ZarDealsTableCreateCompanionBuilder,
          $$ZarDealsTableUpdateCompanionBuilder,
          (LocalDealRow, $$ZarDealsTableReferences),
          LocalDealRow,
          PrefetchHooks Function({
            bool personId,
            bool zarSettlementsRefs,
            bool zarDealCoinLinesRefs,
          })
        > {
  $$ZarDealsTableTableManager(_$ZarLocalDatabase db, $ZarDealsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarDealsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarDealsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarDealsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> businessId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> personId = const Value.absent(),
                Value<String> assetType = const Value.absent(),
                Value<String?> goldDecimal = const Value.absent(),
                Value<String?> goldUnit = const Value.absent(),
                Value<String?> goldPurity = const Value.absent(),
                Value<String?> currencyCode = const Value.absent(),
                Value<int?> currencyMinorUnits = const Value.absent(),
                Value<int?> currencyMinorUnitScale = const Value.absent(),
                Value<String?> pricingKind = const Value.absent(),
                Value<int?> goldFineness = const Value.absent(),
                Value<String?> goldFinenessDecimal = const Value.absent(),
                Value<String?> goldPriceReferenceFineness =
                    const Value.absent(),
                Value<String?> goldInputDecimal = const Value.absent(),
                Value<String?> goldInputUnit = const Value.absent(),
                Value<String?> goldPriceUnit = const Value.absent(),
                Value<String?> tomanRateDecimal = const Value.absent(),
                Value<int?> totalToman = const Value.absent(),
                Value<int> dealAtMicros = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> createdBy = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<String?> cashboxId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarDealsCompanion(
                id: id,
                businessId: businessId,
                type: type,
                personId: personId,
                assetType: assetType,
                goldDecimal: goldDecimal,
                goldUnit: goldUnit,
                goldPurity: goldPurity,
                currencyCode: currencyCode,
                currencyMinorUnits: currencyMinorUnits,
                currencyMinorUnitScale: currencyMinorUnitScale,
                pricingKind: pricingKind,
                goldFineness: goldFineness,
                goldFinenessDecimal: goldFinenessDecimal,
                goldPriceReferenceFineness: goldPriceReferenceFineness,
                goldInputDecimal: goldInputDecimal,
                goldInputUnit: goldInputUnit,
                goldPriceUnit: goldPriceUnit,
                tomanRateDecimal: tomanRateDecimal,
                totalToman: totalToman,
                dealAtMicros: dealAtMicros,
                status: status,
                note: note,
                createdBy: createdBy,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                cashboxId: cashboxId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String businessId,
                required String type,
                required String personId,
                required String assetType,
                Value<String?> goldDecimal = const Value.absent(),
                Value<String?> goldUnit = const Value.absent(),
                Value<String?> goldPurity = const Value.absent(),
                Value<String?> currencyCode = const Value.absent(),
                Value<int?> currencyMinorUnits = const Value.absent(),
                Value<int?> currencyMinorUnitScale = const Value.absent(),
                Value<String?> pricingKind = const Value.absent(),
                Value<int?> goldFineness = const Value.absent(),
                Value<String?> goldFinenessDecimal = const Value.absent(),
                Value<String?> goldPriceReferenceFineness =
                    const Value.absent(),
                Value<String?> goldInputDecimal = const Value.absent(),
                Value<String?> goldInputUnit = const Value.absent(),
                Value<String?> goldPriceUnit = const Value.absent(),
                Value<String?> tomanRateDecimal = const Value.absent(),
                Value<int?> totalToman = const Value.absent(),
                required int dealAtMicros,
                required String status,
                Value<String?> note = const Value.absent(),
                required String createdBy,
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<String?> cashboxId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarDealsCompanion.insert(
                id: id,
                businessId: businessId,
                type: type,
                personId: personId,
                assetType: assetType,
                goldDecimal: goldDecimal,
                goldUnit: goldUnit,
                goldPurity: goldPurity,
                currencyCode: currencyCode,
                currencyMinorUnits: currencyMinorUnits,
                currencyMinorUnitScale: currencyMinorUnitScale,
                pricingKind: pricingKind,
                goldFineness: goldFineness,
                goldFinenessDecimal: goldFinenessDecimal,
                goldPriceReferenceFineness: goldPriceReferenceFineness,
                goldInputDecimal: goldInputDecimal,
                goldInputUnit: goldInputUnit,
                goldPriceUnit: goldPriceUnit,
                tomanRateDecimal: tomanRateDecimal,
                totalToman: totalToman,
                dealAtMicros: dealAtMicros,
                status: status,
                note: note,
                createdBy: createdBy,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                cashboxId: cashboxId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarDealsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                personId = false,
                zarSettlementsRefs = false,
                zarDealCoinLinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (zarSettlementsRefs) db.zarSettlements,
                    if (zarDealCoinLinesRefs) db.zarDealCoinLines,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (personId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.personId,
                                    referencedTable: $$ZarDealsTableReferences
                                        ._personIdTable(db),
                                    referencedColumn: $$ZarDealsTableReferences
                                        ._personIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (zarSettlementsRefs)
                        await $_getPrefetchedData<
                          LocalDealRow,
                          $ZarDealsTable,
                          LocalSettlementRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarDealsTableReferences
                              ._zarSettlementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarDealsTableReferences(
                                db,
                                table,
                                p0,
                              ).zarSettlementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.dealId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (zarDealCoinLinesRefs)
                        await $_getPrefetchedData<
                          LocalDealRow,
                          $ZarDealsTable,
                          LocalDealCoinLineRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarDealsTableReferences
                              ._zarDealCoinLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarDealsTableReferences(
                                db,
                                table,
                                p0,
                              ).zarDealCoinLinesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.dealId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ZarDealsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarDealsTable,
      LocalDealRow,
      $$ZarDealsTableFilterComposer,
      $$ZarDealsTableOrderingComposer,
      $$ZarDealsTableAnnotationComposer,
      $$ZarDealsTableCreateCompanionBuilder,
      $$ZarDealsTableUpdateCompanionBuilder,
      (LocalDealRow, $$ZarDealsTableReferences),
      LocalDealRow,
      PrefetchHooks Function({
        bool personId,
        bool zarSettlementsRefs,
        bool zarDealCoinLinesRefs,
      })
    >;
typedef $$ZarSettlementsTableCreateCompanionBuilder =
    ZarSettlementsCompanion Function({
      required String id,
      required String businessId,
      Value<String?> dealId,
      required String personId,
      required String direction,
      required String assetType,
      Value<String?> goldDecimal,
      Value<String?> goldUnit,
      Value<String?> goldPurity,
      Value<String?> currencyCode,
      Value<int?> currencyMinorUnits,
      Value<int?> currencyMinorUnitScale,
      required int scheduledAtMicros,
      required bool hasTime,
      required String status,
      Value<int?> snoozedUntilMicros,
      Value<int?> completedAtMicros,
      Value<String?> completedBy,
      Value<String?> note,
      required String createdBy,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<String?> cashboxId,
      Value<int> rowid,
    });
typedef $$ZarSettlementsTableUpdateCompanionBuilder =
    ZarSettlementsCompanion Function({
      Value<String> id,
      Value<String> businessId,
      Value<String?> dealId,
      Value<String> personId,
      Value<String> direction,
      Value<String> assetType,
      Value<String?> goldDecimal,
      Value<String?> goldUnit,
      Value<String?> goldPurity,
      Value<String?> currencyCode,
      Value<int?> currencyMinorUnits,
      Value<int?> currencyMinorUnitScale,
      Value<int> scheduledAtMicros,
      Value<bool> hasTime,
      Value<String> status,
      Value<int?> snoozedUntilMicros,
      Value<int?> completedAtMicros,
      Value<String?> completedBy,
      Value<String?> note,
      Value<String> createdBy,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<String?> cashboxId,
      Value<int> rowid,
    });

final class $$ZarSettlementsTableReferences
    extends
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarSettlementsTable,
          LocalSettlementRow
        > {
  $$ZarSettlementsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ZarDealsTable _dealIdTable(_$ZarLocalDatabase db) =>
      db.zarDeals.createAlias('zar_settlements__deal_id__zar_deals__id');

  $$ZarDealsTableProcessedTableManager? get dealId {
    final $_column = $_itemColumn<String>('deal_id');
    if ($_column == null) return null;
    final manager = $$ZarDealsTableTableManager(
      $_db,
      $_db.zarDeals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ZarPeopleTable _personIdTable(_$ZarLocalDatabase db) =>
      db.zarPeople.createAlias('zar_settlements__person_id__zar_people__id');

  $$ZarPeopleTableProcessedTableManager get personId {
    final $_column = $_itemColumn<String>('person_id')!;

    final manager = $$ZarPeopleTableTableManager(
      $_db,
      $_db.zarPeople,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_personIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ZarReminderRulesTable, List<LocalReminderRuleRow>>
  _zarReminderRulesRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarReminderRules,
        aliasName: 'zar_settlements__id__zar_reminder_rules__settlement_id',
      );

  $$ZarReminderRulesTableProcessedTableManager get zarReminderRulesRefs {
    final manager = $$ZarReminderRulesTableTableManager(
      $_db,
      $_db.zarReminderRules,
    ).filter((f) => f.settlementId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _zarReminderRulesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $ZarSettlementCoinLinesTable,
    List<LocalSettlementCoinLineRow>
  >
  _zarSettlementCoinLinesRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarSettlementCoinLines,
        aliasName:
            'zar_settlements__id__zar_settlement_coin_lines__settlement_id',
      );

  $$ZarSettlementCoinLinesTableProcessedTableManager
  get zarSettlementCoinLinesRefs {
    final manager = $$ZarSettlementCoinLinesTableTableManager(
      $_db,
      $_db.zarSettlementCoinLines,
    ).filter((f) => f.settlementId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _zarSettlementCoinLinesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $ZarPaymentAllocationsTable,
    List<LocalPaymentAllocationRow>
  >
  _zarPaymentAllocationsRefsTable(_$ZarLocalDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.zarPaymentAllocations,
        aliasName:
            'zar_settlements__id__zar_payment_allocations__settlement_id',
      );

  $$ZarPaymentAllocationsTableProcessedTableManager
  get zarPaymentAllocationsRefs {
    final manager = $$ZarPaymentAllocationsTableTableManager(
      $_db,
      $_db.zarPaymentAllocations,
    ).filter((f) => f.settlementId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _zarPaymentAllocationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ZarSettlementsTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementsTable> {
  $$ZarSettlementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assetType => $composableBuilder(
    column: $table.assetType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldUnit => $composableBuilder(
    column: $table.goldUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduledAtMicros => $composableBuilder(
    column: $table.scheduledAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasTime => $composableBuilder(
    column: $table.hasTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get snoozedUntilMicros => $composableBuilder(
    column: $table.snoozedUntilMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAtMicros => $composableBuilder(
    column: $table.completedAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get completedBy => $composableBuilder(
    column: $table.completedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cashboxId => $composableBuilder(
    column: $table.cashboxId,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarDealsTableFilterComposer get dealId {
    final $$ZarDealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableFilterComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ZarPeopleTableFilterComposer get personId {
    final $$ZarPeopleTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableFilterComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> zarReminderRulesRefs(
    Expression<bool> Function($$ZarReminderRulesTableFilterComposer f) f,
  ) {
    final $$ZarReminderRulesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarReminderRules,
      getReferencedColumn: (t) => t.settlementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarReminderRulesTableFilterComposer(
            $db: $db,
            $table: $db.zarReminderRules,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> zarSettlementCoinLinesRefs(
    Expression<bool> Function($$ZarSettlementCoinLinesTableFilterComposer f) f,
  ) {
    final $$ZarSettlementCoinLinesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.zarSettlementCoinLines,
          getReferencedColumn: (t) => t.settlementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ZarSettlementCoinLinesTableFilterComposer(
                $db: $db,
                $table: $db.zarSettlementCoinLines,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> zarPaymentAllocationsRefs(
    Expression<bool> Function($$ZarPaymentAllocationsTableFilterComposer f) f,
  ) {
    final $$ZarPaymentAllocationsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.zarPaymentAllocations,
          getReferencedColumn: (t) => t.settlementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ZarPaymentAllocationsTableFilterComposer(
                $db: $db,
                $table: $db.zarPaymentAllocations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ZarSettlementsTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementsTable> {
  $$ZarSettlementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assetType => $composableBuilder(
    column: $table.assetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldUnit => $composableBuilder(
    column: $table.goldUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduledAtMicros => $composableBuilder(
    column: $table.scheduledAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasTime => $composableBuilder(
    column: $table.hasTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get snoozedUntilMicros => $composableBuilder(
    column: $table.snoozedUntilMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAtMicros => $composableBuilder(
    column: $table.completedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get completedBy => $composableBuilder(
    column: $table.completedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cashboxId => $composableBuilder(
    column: $table.cashboxId,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarDealsTableOrderingComposer get dealId {
    final $$ZarDealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableOrderingComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ZarPeopleTableOrderingComposer get personId {
    final $$ZarPeopleTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableOrderingComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarSettlementsTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementsTable> {
  $$ZarSettlementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get businessId => $composableBuilder(
    column: $table.businessId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get assetType =>
      $composableBuilder(column: $table.assetType, builder: (column) => column);

  GeneratedColumn<String> get goldDecimal => $composableBuilder(
    column: $table.goldDecimal,
    builder: (column) => column,
  );

  GeneratedColumn<String> get goldUnit =>
      $composableBuilder(column: $table.goldUnit, builder: (column) => column);

  GeneratedColumn<String> get goldPurity => $composableBuilder(
    column: $table.goldPurity,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currencyCode => $composableBuilder(
    column: $table.currencyCode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currencyMinorUnits => $composableBuilder(
    column: $table.currencyMinorUnits,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currencyMinorUnitScale => $composableBuilder(
    column: $table.currencyMinorUnitScale,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scheduledAtMicros => $composableBuilder(
    column: $table.scheduledAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hasTime =>
      $composableBuilder(column: $table.hasTime, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get snoozedUntilMicros => $composableBuilder(
    column: $table.snoozedUntilMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedAtMicros => $composableBuilder(
    column: $table.completedAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get completedBy => $composableBuilder(
    column: $table.completedBy,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cashboxId =>
      $composableBuilder(column: $table.cashboxId, builder: (column) => column);

  $$ZarDealsTableAnnotationComposer get dealId {
    final $$ZarDealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ZarPeopleTableAnnotationComposer get personId {
    final $$ZarPeopleTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personId,
      referencedTable: $db.zarPeople,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarPeopleTableAnnotationComposer(
            $db: $db,
            $table: $db.zarPeople,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> zarReminderRulesRefs<T extends Object>(
    Expression<T> Function($$ZarReminderRulesTableAnnotationComposer a) f,
  ) {
    final $$ZarReminderRulesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.zarReminderRules,
      getReferencedColumn: (t) => t.settlementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarReminderRulesTableAnnotationComposer(
            $db: $db,
            $table: $db.zarReminderRules,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> zarSettlementCoinLinesRefs<T extends Object>(
    Expression<T> Function($$ZarSettlementCoinLinesTableAnnotationComposer a) f,
  ) {
    final $$ZarSettlementCoinLinesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.zarSettlementCoinLines,
          getReferencedColumn: (t) => t.settlementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ZarSettlementCoinLinesTableAnnotationComposer(
                $db: $db,
                $table: $db.zarSettlementCoinLines,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> zarPaymentAllocationsRefs<T extends Object>(
    Expression<T> Function($$ZarPaymentAllocationsTableAnnotationComposer a) f,
  ) {
    final $$ZarPaymentAllocationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.zarPaymentAllocations,
          getReferencedColumn: (t) => t.settlementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ZarPaymentAllocationsTableAnnotationComposer(
                $db: $db,
                $table: $db.zarPaymentAllocations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ZarSettlementsTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarSettlementsTable,
          LocalSettlementRow,
          $$ZarSettlementsTableFilterComposer,
          $$ZarSettlementsTableOrderingComposer,
          $$ZarSettlementsTableAnnotationComposer,
          $$ZarSettlementsTableCreateCompanionBuilder,
          $$ZarSettlementsTableUpdateCompanionBuilder,
          (LocalSettlementRow, $$ZarSettlementsTableReferences),
          LocalSettlementRow,
          PrefetchHooks Function({
            bool dealId,
            bool personId,
            bool zarReminderRulesRefs,
            bool zarSettlementCoinLinesRefs,
            bool zarPaymentAllocationsRefs,
          })
        > {
  $$ZarSettlementsTableTableManager(
    _$ZarLocalDatabase db,
    $ZarSettlementsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarSettlementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarSettlementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarSettlementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> businessId = const Value.absent(),
                Value<String?> dealId = const Value.absent(),
                Value<String> personId = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<String> assetType = const Value.absent(),
                Value<String?> goldDecimal = const Value.absent(),
                Value<String?> goldUnit = const Value.absent(),
                Value<String?> goldPurity = const Value.absent(),
                Value<String?> currencyCode = const Value.absent(),
                Value<int?> currencyMinorUnits = const Value.absent(),
                Value<int?> currencyMinorUnitScale = const Value.absent(),
                Value<int> scheduledAtMicros = const Value.absent(),
                Value<bool> hasTime = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> snoozedUntilMicros = const Value.absent(),
                Value<int?> completedAtMicros = const Value.absent(),
                Value<String?> completedBy = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> createdBy = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<String?> cashboxId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarSettlementsCompanion(
                id: id,
                businessId: businessId,
                dealId: dealId,
                personId: personId,
                direction: direction,
                assetType: assetType,
                goldDecimal: goldDecimal,
                goldUnit: goldUnit,
                goldPurity: goldPurity,
                currencyCode: currencyCode,
                currencyMinorUnits: currencyMinorUnits,
                currencyMinorUnitScale: currencyMinorUnitScale,
                scheduledAtMicros: scheduledAtMicros,
                hasTime: hasTime,
                status: status,
                snoozedUntilMicros: snoozedUntilMicros,
                completedAtMicros: completedAtMicros,
                completedBy: completedBy,
                note: note,
                createdBy: createdBy,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                cashboxId: cashboxId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String businessId,
                Value<String?> dealId = const Value.absent(),
                required String personId,
                required String direction,
                required String assetType,
                Value<String?> goldDecimal = const Value.absent(),
                Value<String?> goldUnit = const Value.absent(),
                Value<String?> goldPurity = const Value.absent(),
                Value<String?> currencyCode = const Value.absent(),
                Value<int?> currencyMinorUnits = const Value.absent(),
                Value<int?> currencyMinorUnitScale = const Value.absent(),
                required int scheduledAtMicros,
                required bool hasTime,
                required String status,
                Value<int?> snoozedUntilMicros = const Value.absent(),
                Value<int?> completedAtMicros = const Value.absent(),
                Value<String?> completedBy = const Value.absent(),
                Value<String?> note = const Value.absent(),
                required String createdBy,
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<String?> cashboxId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarSettlementsCompanion.insert(
                id: id,
                businessId: businessId,
                dealId: dealId,
                personId: personId,
                direction: direction,
                assetType: assetType,
                goldDecimal: goldDecimal,
                goldUnit: goldUnit,
                goldPurity: goldPurity,
                currencyCode: currencyCode,
                currencyMinorUnits: currencyMinorUnits,
                currencyMinorUnitScale: currencyMinorUnitScale,
                scheduledAtMicros: scheduledAtMicros,
                hasTime: hasTime,
                status: status,
                snoozedUntilMicros: snoozedUntilMicros,
                completedAtMicros: completedAtMicros,
                completedBy: completedBy,
                note: note,
                createdBy: createdBy,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                cashboxId: cashboxId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarSettlementsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                dealId = false,
                personId = false,
                zarReminderRulesRefs = false,
                zarSettlementCoinLinesRefs = false,
                zarPaymentAllocationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (zarReminderRulesRefs) db.zarReminderRules,
                    if (zarSettlementCoinLinesRefs) db.zarSettlementCoinLines,
                    if (zarPaymentAllocationsRefs) db.zarPaymentAllocations,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (dealId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.dealId,
                                    referencedTable:
                                        $$ZarSettlementsTableReferences
                                            ._dealIdTable(db),
                                    referencedColumn:
                                        $$ZarSettlementsTableReferences
                                            ._dealIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (personId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.personId,
                                    referencedTable:
                                        $$ZarSettlementsTableReferences
                                            ._personIdTable(db),
                                    referencedColumn:
                                        $$ZarSettlementsTableReferences
                                            ._personIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (zarReminderRulesRefs)
                        await $_getPrefetchedData<
                          LocalSettlementRow,
                          $ZarSettlementsTable,
                          LocalReminderRuleRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarSettlementsTableReferences
                              ._zarReminderRulesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarSettlementsTableReferences(
                                db,
                                table,
                                p0,
                              ).zarReminderRulesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.settlementId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (zarSettlementCoinLinesRefs)
                        await $_getPrefetchedData<
                          LocalSettlementRow,
                          $ZarSettlementsTable,
                          LocalSettlementCoinLineRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarSettlementsTableReferences
                              ._zarSettlementCoinLinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarSettlementsTableReferences(
                                db,
                                table,
                                p0,
                              ).zarSettlementCoinLinesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.settlementId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (zarPaymentAllocationsRefs)
                        await $_getPrefetchedData<
                          LocalSettlementRow,
                          $ZarSettlementsTable,
                          LocalPaymentAllocationRow
                        >(
                          currentTable: table,
                          referencedTable: $$ZarSettlementsTableReferences
                              ._zarPaymentAllocationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ZarSettlementsTableReferences(
                                db,
                                table,
                                p0,
                              ).zarPaymentAllocationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.settlementId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ZarSettlementsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarSettlementsTable,
      LocalSettlementRow,
      $$ZarSettlementsTableFilterComposer,
      $$ZarSettlementsTableOrderingComposer,
      $$ZarSettlementsTableAnnotationComposer,
      $$ZarSettlementsTableCreateCompanionBuilder,
      $$ZarSettlementsTableUpdateCompanionBuilder,
      (LocalSettlementRow, $$ZarSettlementsTableReferences),
      LocalSettlementRow,
      PrefetchHooks Function({
        bool dealId,
        bool personId,
        bool zarReminderRulesRefs,
        bool zarSettlementCoinLinesRefs,
        bool zarPaymentAllocationsRefs,
      })
    >;
typedef $$ZarReminderRulesTableCreateCompanionBuilder =
    ZarReminderRulesCompanion Function({
      required String settlementId,
      required String ruleId,
      required int position,
      required String type,
      Value<int?> minutesBefore,
      Value<int?> customAtMicros,
      required bool enabled,
      Value<int> rowid,
    });
typedef $$ZarReminderRulesTableUpdateCompanionBuilder =
    ZarReminderRulesCompanion Function({
      Value<String> settlementId,
      Value<String> ruleId,
      Value<int> position,
      Value<String> type,
      Value<int?> minutesBefore,
      Value<int?> customAtMicros,
      Value<bool> enabled,
      Value<int> rowid,
    });

final class $$ZarReminderRulesTableReferences
    extends
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarReminderRulesTable,
          LocalReminderRuleRow
        > {
  $$ZarReminderRulesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ZarSettlementsTable _settlementIdTable(_$ZarLocalDatabase db) => db
      .zarSettlements
      .createAlias('zar_reminder_rules__settlement_id__zar_settlements__id');

  $$ZarSettlementsTableProcessedTableManager get settlementId {
    final $_column = $_itemColumn<String>('settlement_id')!;

    final manager = $$ZarSettlementsTableTableManager(
      $_db,
      $_db.zarSettlements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_settlementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ZarReminderRulesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarReminderRulesTable> {
  $$ZarReminderRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ruleId => $composableBuilder(
    column: $table.ruleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minutesBefore => $composableBuilder(
    column: $table.minutesBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customAtMicros => $composableBuilder(
    column: $table.customAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarSettlementsTableFilterComposer get settlementId {
    final $$ZarSettlementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableFilterComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarReminderRulesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarReminderRulesTable> {
  $$ZarReminderRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ruleId => $composableBuilder(
    column: $table.ruleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minutesBefore => $composableBuilder(
    column: $table.minutesBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customAtMicros => $composableBuilder(
    column: $table.customAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarSettlementsTableOrderingComposer get settlementId {
    final $$ZarSettlementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableOrderingComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarReminderRulesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarReminderRulesTable> {
  $$ZarReminderRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ruleId =>
      $composableBuilder(column: $table.ruleId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get minutesBefore => $composableBuilder(
    column: $table.minutesBefore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customAtMicros => $composableBuilder(
    column: $table.customAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  $$ZarSettlementsTableAnnotationComposer get settlementId {
    final $$ZarSettlementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarReminderRulesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarReminderRulesTable,
          LocalReminderRuleRow,
          $$ZarReminderRulesTableFilterComposer,
          $$ZarReminderRulesTableOrderingComposer,
          $$ZarReminderRulesTableAnnotationComposer,
          $$ZarReminderRulesTableCreateCompanionBuilder,
          $$ZarReminderRulesTableUpdateCompanionBuilder,
          (LocalReminderRuleRow, $$ZarReminderRulesTableReferences),
          LocalReminderRuleRow,
          PrefetchHooks Function({bool settlementId})
        > {
  $$ZarReminderRulesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarReminderRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarReminderRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarReminderRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarReminderRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> settlementId = const Value.absent(),
                Value<String> ruleId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int?> minutesBefore = const Value.absent(),
                Value<int?> customAtMicros = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarReminderRulesCompanion(
                settlementId: settlementId,
                ruleId: ruleId,
                position: position,
                type: type,
                minutesBefore: minutesBefore,
                customAtMicros: customAtMicros,
                enabled: enabled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String settlementId,
                required String ruleId,
                required int position,
                required String type,
                Value<int?> minutesBefore = const Value.absent(),
                Value<int?> customAtMicros = const Value.absent(),
                required bool enabled,
                Value<int> rowid = const Value.absent(),
              }) => ZarReminderRulesCompanion.insert(
                settlementId: settlementId,
                ruleId: ruleId,
                position: position,
                type: type,
                minutesBefore: minutesBefore,
                customAtMicros: customAtMicros,
                enabled: enabled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarReminderRulesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({settlementId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (settlementId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.settlementId,
                                referencedTable:
                                    $$ZarReminderRulesTableReferences
                                        ._settlementIdTable(db),
                                referencedColumn:
                                    $$ZarReminderRulesTableReferences
                                        ._settlementIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ZarReminderRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarReminderRulesTable,
      LocalReminderRuleRow,
      $$ZarReminderRulesTableFilterComposer,
      $$ZarReminderRulesTableOrderingComposer,
      $$ZarReminderRulesTableAnnotationComposer,
      $$ZarReminderRulesTableCreateCompanionBuilder,
      $$ZarReminderRulesTableUpdateCompanionBuilder,
      (LocalReminderRuleRow, $$ZarReminderRulesTableReferences),
      LocalReminderRuleRow,
      PrefetchHooks Function({bool settlementId})
    >;
typedef $$ZarLocalMetadataTableCreateCompanionBuilder =
    ZarLocalMetadataCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$ZarLocalMetadataTableUpdateCompanionBuilder =
    ZarLocalMetadataCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$ZarLocalMetadataTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarLocalMetadataTable> {
  $$ZarLocalMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ZarLocalMetadataTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarLocalMetadataTable> {
  $$ZarLocalMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarLocalMetadataTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarLocalMetadataTable> {
  $$ZarLocalMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$ZarLocalMetadataTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarLocalMetadataTable,
          LocalMetadataRow,
          $$ZarLocalMetadataTableFilterComposer,
          $$ZarLocalMetadataTableOrderingComposer,
          $$ZarLocalMetadataTableAnnotationComposer,
          $$ZarLocalMetadataTableCreateCompanionBuilder,
          $$ZarLocalMetadataTableUpdateCompanionBuilder,
          (
            LocalMetadataRow,
            BaseReferences<
              _$ZarLocalDatabase,
              $ZarLocalMetadataTable,
              LocalMetadataRow
            >,
          ),
          LocalMetadataRow,
          PrefetchHooks Function()
        > {
  $$ZarLocalMetadataTableTableManager(
    _$ZarLocalDatabase db,
    $ZarLocalMetadataTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarLocalMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarLocalMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarLocalMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarLocalMetadataCompanion(
                key: key,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => ZarLocalMetadataCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ZarLocalMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarLocalMetadataTable,
      LocalMetadataRow,
      $$ZarLocalMetadataTableFilterComposer,
      $$ZarLocalMetadataTableOrderingComposer,
      $$ZarLocalMetadataTableAnnotationComposer,
      $$ZarLocalMetadataTableCreateCompanionBuilder,
      $$ZarLocalMetadataTableUpdateCompanionBuilder,
      (
        LocalMetadataRow,
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarLocalMetadataTable,
          LocalMetadataRow
        >,
      ),
      LocalMetadataRow,
      PrefetchHooks Function()
    >;
typedef $$ZarCoinTypesTableCreateCompanionBuilder =
    ZarCoinTypesCompanion Function({
      required String id,
      required String name,
      required String category,
      Value<String?> defaultWeightGrams,
      Value<String?> defaultFineness,
      required String defaultPricingMethod,
      Value<bool> archived,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<int> rowid,
    });
typedef $$ZarCoinTypesTableUpdateCompanionBuilder =
    ZarCoinTypesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> category,
      Value<String?> defaultWeightGrams,
      Value<String?> defaultFineness,
      Value<String> defaultPricingMethod,
      Value<bool> archived,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<int> rowid,
    });

class $$ZarCoinTypesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarCoinTypesTable> {
  $$ZarCoinTypesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultWeightGrams => $composableBuilder(
    column: $table.defaultWeightGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultFineness => $composableBuilder(
    column: $table.defaultFineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultPricingMethod => $composableBuilder(
    column: $table.defaultPricingMethod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ZarCoinTypesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarCoinTypesTable> {
  $$ZarCoinTypesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultWeightGrams => $composableBuilder(
    column: $table.defaultWeightGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultFineness => $composableBuilder(
    column: $table.defaultFineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultPricingMethod => $composableBuilder(
    column: $table.defaultPricingMethod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarCoinTypesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarCoinTypesTable> {
  $$ZarCoinTypesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get defaultWeightGrams => $composableBuilder(
    column: $table.defaultWeightGrams,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultFineness => $composableBuilder(
    column: $table.defaultFineness,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultPricingMethod => $composableBuilder(
    column: $table.defaultPricingMethod,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );
}

class $$ZarCoinTypesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarCoinTypesTable,
          LocalCoinTypeRow,
          $$ZarCoinTypesTableFilterComposer,
          $$ZarCoinTypesTableOrderingComposer,
          $$ZarCoinTypesTableAnnotationComposer,
          $$ZarCoinTypesTableCreateCompanionBuilder,
          $$ZarCoinTypesTableUpdateCompanionBuilder,
          (
            LocalCoinTypeRow,
            BaseReferences<
              _$ZarLocalDatabase,
              $ZarCoinTypesTable,
              LocalCoinTypeRow
            >,
          ),
          LocalCoinTypeRow,
          PrefetchHooks Function()
        > {
  $$ZarCoinTypesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarCoinTypesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarCoinTypesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarCoinTypesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarCoinTypesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String?> defaultWeightGrams = const Value.absent(),
                Value<String?> defaultFineness = const Value.absent(),
                Value<String> defaultPricingMethod = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarCoinTypesCompanion(
                id: id,
                name: name,
                category: category,
                defaultWeightGrams: defaultWeightGrams,
                defaultFineness: defaultFineness,
                defaultPricingMethod: defaultPricingMethod,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String category,
                Value<String?> defaultWeightGrams = const Value.absent(),
                Value<String?> defaultFineness = const Value.absent(),
                required String defaultPricingMethod,
                Value<bool> archived = const Value.absent(),
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<int> rowid = const Value.absent(),
              }) => ZarCoinTypesCompanion.insert(
                id: id,
                name: name,
                category: category,
                defaultWeightGrams: defaultWeightGrams,
                defaultFineness: defaultFineness,
                defaultPricingMethod: defaultPricingMethod,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ZarCoinTypesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarCoinTypesTable,
      LocalCoinTypeRow,
      $$ZarCoinTypesTableFilterComposer,
      $$ZarCoinTypesTableOrderingComposer,
      $$ZarCoinTypesTableAnnotationComposer,
      $$ZarCoinTypesTableCreateCompanionBuilder,
      $$ZarCoinTypesTableUpdateCompanionBuilder,
      (
        LocalCoinTypeRow,
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarCoinTypesTable,
          LocalCoinTypeRow
        >,
      ),
      LocalCoinTypeRow,
      PrefetchHooks Function()
    >;
typedef $$ZarDealCoinLinesTableCreateCompanionBuilder =
    ZarDealCoinLinesCompanion Function({
      required String dealId,
      required String lineId,
      required int position,
      required String coinTypeId,
      required String coinTypeNameSnapshot,
      required int quantity,
      Value<String?> weightPerPieceGrams,
      Value<String?> fineness,
      required String pricingMethod,
      required int unitPriceToman,
      Value<String?> priceReferenceFineness,
      required int rowTotalToman,
      Value<int> rowid,
    });
typedef $$ZarDealCoinLinesTableUpdateCompanionBuilder =
    ZarDealCoinLinesCompanion Function({
      Value<String> dealId,
      Value<String> lineId,
      Value<int> position,
      Value<String> coinTypeId,
      Value<String> coinTypeNameSnapshot,
      Value<int> quantity,
      Value<String?> weightPerPieceGrams,
      Value<String?> fineness,
      Value<String> pricingMethod,
      Value<int> unitPriceToman,
      Value<String?> priceReferenceFineness,
      Value<int> rowTotalToman,
      Value<int> rowid,
    });

final class $$ZarDealCoinLinesTableReferences
    extends
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarDealCoinLinesTable,
          LocalDealCoinLineRow
        > {
  $$ZarDealCoinLinesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ZarDealsTable _dealIdTable(_$ZarLocalDatabase db) =>
      db.zarDeals.createAlias('zar_deal_coin_lines__deal_id__zar_deals__id');

  $$ZarDealsTableProcessedTableManager get dealId {
    final $_column = $_itemColumn<String>('deal_id')!;

    final manager = $$ZarDealsTableTableManager(
      $_db,
      $_db.zarDeals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dealIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ZarDealCoinLinesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealCoinLinesTable> {
  $$ZarDealCoinLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fineness => $composableBuilder(
    column: $table.fineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarDealsTableFilterComposer get dealId {
    final $$ZarDealsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableFilterComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarDealCoinLinesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealCoinLinesTable> {
  $$ZarDealCoinLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fineness => $composableBuilder(
    column: $table.fineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarDealsTableOrderingComposer get dealId {
    final $$ZarDealsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableOrderingComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarDealCoinLinesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarDealCoinLinesTable> {
  $$ZarDealCoinLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get lineId =>
      $composableBuilder(column: $table.lineId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fineness =>
      $composableBuilder(column: $table.fineness, builder: (column) => column);

  GeneratedColumn<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => column,
  );

  GeneratedColumn<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => column,
  );

  $$ZarDealsTableAnnotationComposer get dealId {
    final $$ZarDealsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dealId,
      referencedTable: $db.zarDeals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarDealsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarDeals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarDealCoinLinesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarDealCoinLinesTable,
          LocalDealCoinLineRow,
          $$ZarDealCoinLinesTableFilterComposer,
          $$ZarDealCoinLinesTableOrderingComposer,
          $$ZarDealCoinLinesTableAnnotationComposer,
          $$ZarDealCoinLinesTableCreateCompanionBuilder,
          $$ZarDealCoinLinesTableUpdateCompanionBuilder,
          (LocalDealCoinLineRow, $$ZarDealCoinLinesTableReferences),
          LocalDealCoinLineRow,
          PrefetchHooks Function({bool dealId})
        > {
  $$ZarDealCoinLinesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarDealCoinLinesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarDealCoinLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarDealCoinLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarDealCoinLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> dealId = const Value.absent(),
                Value<String> lineId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> coinTypeId = const Value.absent(),
                Value<String> coinTypeNameSnapshot = const Value.absent(),
                Value<int> quantity = const Value.absent(),
                Value<String?> weightPerPieceGrams = const Value.absent(),
                Value<String?> fineness = const Value.absent(),
                Value<String> pricingMethod = const Value.absent(),
                Value<int> unitPriceToman = const Value.absent(),
                Value<String?> priceReferenceFineness = const Value.absent(),
                Value<int> rowTotalToman = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarDealCoinLinesCompanion(
                dealId: dealId,
                lineId: lineId,
                position: position,
                coinTypeId: coinTypeId,
                coinTypeNameSnapshot: coinTypeNameSnapshot,
                quantity: quantity,
                weightPerPieceGrams: weightPerPieceGrams,
                fineness: fineness,
                pricingMethod: pricingMethod,
                unitPriceToman: unitPriceToman,
                priceReferenceFineness: priceReferenceFineness,
                rowTotalToman: rowTotalToman,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String dealId,
                required String lineId,
                required int position,
                required String coinTypeId,
                required String coinTypeNameSnapshot,
                required int quantity,
                Value<String?> weightPerPieceGrams = const Value.absent(),
                Value<String?> fineness = const Value.absent(),
                required String pricingMethod,
                required int unitPriceToman,
                Value<String?> priceReferenceFineness = const Value.absent(),
                required int rowTotalToman,
                Value<int> rowid = const Value.absent(),
              }) => ZarDealCoinLinesCompanion.insert(
                dealId: dealId,
                lineId: lineId,
                position: position,
                coinTypeId: coinTypeId,
                coinTypeNameSnapshot: coinTypeNameSnapshot,
                quantity: quantity,
                weightPerPieceGrams: weightPerPieceGrams,
                fineness: fineness,
                pricingMethod: pricingMethod,
                unitPriceToman: unitPriceToman,
                priceReferenceFineness: priceReferenceFineness,
                rowTotalToman: rowTotalToman,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarDealCoinLinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dealId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (dealId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.dealId,
                                referencedTable:
                                    $$ZarDealCoinLinesTableReferences
                                        ._dealIdTable(db),
                                referencedColumn:
                                    $$ZarDealCoinLinesTableReferences
                                        ._dealIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ZarDealCoinLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarDealCoinLinesTable,
      LocalDealCoinLineRow,
      $$ZarDealCoinLinesTableFilterComposer,
      $$ZarDealCoinLinesTableOrderingComposer,
      $$ZarDealCoinLinesTableAnnotationComposer,
      $$ZarDealCoinLinesTableCreateCompanionBuilder,
      $$ZarDealCoinLinesTableUpdateCompanionBuilder,
      (LocalDealCoinLineRow, $$ZarDealCoinLinesTableReferences),
      LocalDealCoinLineRow,
      PrefetchHooks Function({bool dealId})
    >;
typedef $$ZarSettlementCoinLinesTableCreateCompanionBuilder =
    ZarSettlementCoinLinesCompanion Function({
      required String settlementId,
      required String lineId,
      required int position,
      required String coinTypeId,
      required String coinTypeNameSnapshot,
      required int quantity,
      Value<String?> weightPerPieceGrams,
      Value<String?> fineness,
      Value<String?> pricingMethod,
      Value<int?> unitPriceToman,
      Value<String?> priceReferenceFineness,
      Value<int?> rowTotalToman,
      Value<int> rowid,
    });
typedef $$ZarSettlementCoinLinesTableUpdateCompanionBuilder =
    ZarSettlementCoinLinesCompanion Function({
      Value<String> settlementId,
      Value<String> lineId,
      Value<int> position,
      Value<String> coinTypeId,
      Value<String> coinTypeNameSnapshot,
      Value<int> quantity,
      Value<String?> weightPerPieceGrams,
      Value<String?> fineness,
      Value<String?> pricingMethod,
      Value<int?> unitPriceToman,
      Value<String?> priceReferenceFineness,
      Value<int?> rowTotalToman,
      Value<int> rowid,
    });

final class $$ZarSettlementCoinLinesTableReferences
    extends
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarSettlementCoinLinesTable,
          LocalSettlementCoinLineRow
        > {
  $$ZarSettlementCoinLinesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ZarSettlementsTable _settlementIdTable(_$ZarLocalDatabase db) =>
      db.zarSettlements.createAlias(
        'zar_settlement_coin_lines__settlement_id__zar_settlements__id',
      );

  $$ZarSettlementsTableProcessedTableManager get settlementId {
    final $_column = $_itemColumn<String>('settlement_id')!;

    final manager = $$ZarSettlementsTableTableManager(
      $_db,
      $_db.zarSettlements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_settlementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ZarSettlementCoinLinesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementCoinLinesTable> {
  $$ZarSettlementCoinLinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fineness => $composableBuilder(
    column: $table.fineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarSettlementsTableFilterComposer get settlementId {
    final $$ZarSettlementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableFilterComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarSettlementCoinLinesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementCoinLinesTable> {
  $$ZarSettlementCoinLinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fineness => $composableBuilder(
    column: $table.fineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarSettlementsTableOrderingComposer get settlementId {
    final $$ZarSettlementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableOrderingComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarSettlementCoinLinesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarSettlementCoinLinesTable> {
  $$ZarSettlementCoinLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get lineId =>
      $composableBuilder(column: $table.lineId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get coinTypeId => $composableBuilder(
    column: $table.coinTypeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coinTypeNameSnapshot => $composableBuilder(
    column: $table.coinTypeNameSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get weightPerPieceGrams => $composableBuilder(
    column: $table.weightPerPieceGrams,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fineness =>
      $composableBuilder(column: $table.fineness, builder: (column) => column);

  GeneratedColumn<String> get pricingMethod => $composableBuilder(
    column: $table.pricingMethod,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unitPriceToman => $composableBuilder(
    column: $table.unitPriceToman,
    builder: (column) => column,
  );

  GeneratedColumn<String> get priceReferenceFineness => $composableBuilder(
    column: $table.priceReferenceFineness,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rowTotalToman => $composableBuilder(
    column: $table.rowTotalToman,
    builder: (column) => column,
  );

  $$ZarSettlementsTableAnnotationComposer get settlementId {
    final $$ZarSettlementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarSettlementCoinLinesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarSettlementCoinLinesTable,
          LocalSettlementCoinLineRow,
          $$ZarSettlementCoinLinesTableFilterComposer,
          $$ZarSettlementCoinLinesTableOrderingComposer,
          $$ZarSettlementCoinLinesTableAnnotationComposer,
          $$ZarSettlementCoinLinesTableCreateCompanionBuilder,
          $$ZarSettlementCoinLinesTableUpdateCompanionBuilder,
          (LocalSettlementCoinLineRow, $$ZarSettlementCoinLinesTableReferences),
          LocalSettlementCoinLineRow,
          PrefetchHooks Function({bool settlementId})
        > {
  $$ZarSettlementCoinLinesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarSettlementCoinLinesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarSettlementCoinLinesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ZarSettlementCoinLinesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ZarSettlementCoinLinesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> settlementId = const Value.absent(),
                Value<String> lineId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> coinTypeId = const Value.absent(),
                Value<String> coinTypeNameSnapshot = const Value.absent(),
                Value<int> quantity = const Value.absent(),
                Value<String?> weightPerPieceGrams = const Value.absent(),
                Value<String?> fineness = const Value.absent(),
                Value<String?> pricingMethod = const Value.absent(),
                Value<int?> unitPriceToman = const Value.absent(),
                Value<String?> priceReferenceFineness = const Value.absent(),
                Value<int?> rowTotalToman = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarSettlementCoinLinesCompanion(
                settlementId: settlementId,
                lineId: lineId,
                position: position,
                coinTypeId: coinTypeId,
                coinTypeNameSnapshot: coinTypeNameSnapshot,
                quantity: quantity,
                weightPerPieceGrams: weightPerPieceGrams,
                fineness: fineness,
                pricingMethod: pricingMethod,
                unitPriceToman: unitPriceToman,
                priceReferenceFineness: priceReferenceFineness,
                rowTotalToman: rowTotalToman,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String settlementId,
                required String lineId,
                required int position,
                required String coinTypeId,
                required String coinTypeNameSnapshot,
                required int quantity,
                Value<String?> weightPerPieceGrams = const Value.absent(),
                Value<String?> fineness = const Value.absent(),
                Value<String?> pricingMethod = const Value.absent(),
                Value<int?> unitPriceToman = const Value.absent(),
                Value<String?> priceReferenceFineness = const Value.absent(),
                Value<int?> rowTotalToman = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarSettlementCoinLinesCompanion.insert(
                settlementId: settlementId,
                lineId: lineId,
                position: position,
                coinTypeId: coinTypeId,
                coinTypeNameSnapshot: coinTypeNameSnapshot,
                quantity: quantity,
                weightPerPieceGrams: weightPerPieceGrams,
                fineness: fineness,
                pricingMethod: pricingMethod,
                unitPriceToman: unitPriceToman,
                priceReferenceFineness: priceReferenceFineness,
                rowTotalToman: rowTotalToman,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarSettlementCoinLinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({settlementId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (settlementId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.settlementId,
                                referencedTable:
                                    $$ZarSettlementCoinLinesTableReferences
                                        ._settlementIdTable(db),
                                referencedColumn:
                                    $$ZarSettlementCoinLinesTableReferences
                                        ._settlementIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ZarSettlementCoinLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarSettlementCoinLinesTable,
      LocalSettlementCoinLineRow,
      $$ZarSettlementCoinLinesTableFilterComposer,
      $$ZarSettlementCoinLinesTableOrderingComposer,
      $$ZarSettlementCoinLinesTableAnnotationComposer,
      $$ZarSettlementCoinLinesTableCreateCompanionBuilder,
      $$ZarSettlementCoinLinesTableUpdateCompanionBuilder,
      (LocalSettlementCoinLineRow, $$ZarSettlementCoinLinesTableReferences),
      LocalSettlementCoinLineRow,
      PrefetchHooks Function({bool settlementId})
    >;
typedef $$ZarPaymentAllocationsTableCreateCompanionBuilder =
    ZarPaymentAllocationsCompanion Function({
      required String settlementId,
      required String targetType,
      required String targetId,
      required int amountToman,
      Value<int> rowid,
    });
typedef $$ZarPaymentAllocationsTableUpdateCompanionBuilder =
    ZarPaymentAllocationsCompanion Function({
      Value<String> settlementId,
      Value<String> targetType,
      Value<String> targetId,
      Value<int> amountToman,
      Value<int> rowid,
    });

final class $$ZarPaymentAllocationsTableReferences
    extends
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarPaymentAllocationsTable,
          LocalPaymentAllocationRow
        > {
  $$ZarPaymentAllocationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ZarSettlementsTable _settlementIdTable(_$ZarLocalDatabase db) =>
      db.zarSettlements.createAlias(
        'zar_payment_allocations__settlement_id__zar_settlements__id',
      );

  $$ZarSettlementsTableProcessedTableManager get settlementId {
    final $_column = $_itemColumn<String>('settlement_id')!;

    final manager = $$ZarSettlementsTableTableManager(
      $_db,
      $_db.zarSettlements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_settlementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ZarPaymentAllocationsTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarPaymentAllocationsTable> {
  $$ZarPaymentAllocationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountToman => $composableBuilder(
    column: $table.amountToman,
    builder: (column) => ColumnFilters(column),
  );

  $$ZarSettlementsTableFilterComposer get settlementId {
    final $$ZarSettlementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableFilterComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarPaymentAllocationsTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarPaymentAllocationsTable> {
  $$ZarPaymentAllocationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountToman => $composableBuilder(
    column: $table.amountToman,
    builder: (column) => ColumnOrderings(column),
  );

  $$ZarSettlementsTableOrderingComposer get settlementId {
    final $$ZarSettlementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableOrderingComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarPaymentAllocationsTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarPaymentAllocationsTable> {
  $$ZarPaymentAllocationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get targetType => $composableBuilder(
    column: $table.targetType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<int> get amountToman => $composableBuilder(
    column: $table.amountToman,
    builder: (column) => column,
  );

  $$ZarSettlementsTableAnnotationComposer get settlementId {
    final $$ZarSettlementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.settlementId,
      referencedTable: $db.zarSettlements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ZarSettlementsTableAnnotationComposer(
            $db: $db,
            $table: $db.zarSettlements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ZarPaymentAllocationsTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarPaymentAllocationsTable,
          LocalPaymentAllocationRow,
          $$ZarPaymentAllocationsTableFilterComposer,
          $$ZarPaymentAllocationsTableOrderingComposer,
          $$ZarPaymentAllocationsTableAnnotationComposer,
          $$ZarPaymentAllocationsTableCreateCompanionBuilder,
          $$ZarPaymentAllocationsTableUpdateCompanionBuilder,
          (LocalPaymentAllocationRow, $$ZarPaymentAllocationsTableReferences),
          LocalPaymentAllocationRow,
          PrefetchHooks Function({bool settlementId})
        > {
  $$ZarPaymentAllocationsTableTableManager(
    _$ZarLocalDatabase db,
    $ZarPaymentAllocationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarPaymentAllocationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ZarPaymentAllocationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ZarPaymentAllocationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> settlementId = const Value.absent(),
                Value<String> targetType = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<int> amountToman = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarPaymentAllocationsCompanion(
                settlementId: settlementId,
                targetType: targetType,
                targetId: targetId,
                amountToman: amountToman,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String settlementId,
                required String targetType,
                required String targetId,
                required int amountToman,
                Value<int> rowid = const Value.absent(),
              }) => ZarPaymentAllocationsCompanion.insert(
                settlementId: settlementId,
                targetType: targetType,
                targetId: targetId,
                amountToman: amountToman,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ZarPaymentAllocationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({settlementId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (settlementId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.settlementId,
                                referencedTable:
                                    $$ZarPaymentAllocationsTableReferences
                                        ._settlementIdTable(db),
                                referencedColumn:
                                    $$ZarPaymentAllocationsTableReferences
                                        ._settlementIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ZarPaymentAllocationsTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarPaymentAllocationsTable,
      LocalPaymentAllocationRow,
      $$ZarPaymentAllocationsTableFilterComposer,
      $$ZarPaymentAllocationsTableOrderingComposer,
      $$ZarPaymentAllocationsTableAnnotationComposer,
      $$ZarPaymentAllocationsTableCreateCompanionBuilder,
      $$ZarPaymentAllocationsTableUpdateCompanionBuilder,
      (LocalPaymentAllocationRow, $$ZarPaymentAllocationsTableReferences),
      LocalPaymentAllocationRow,
      PrefetchHooks Function({bool settlementId})
    >;
typedef $$ZarCurrencyTypesTableCreateCompanionBuilder =
    ZarCurrencyTypesCompanion Function({
      required String id,
      required String name,
      required String code,
      Value<bool> archived,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<int> rowid,
    });
typedef $$ZarCurrencyTypesTableUpdateCompanionBuilder =
    ZarCurrencyTypesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> code,
      Value<bool> archived,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<int> rowid,
    });

class $$ZarCurrencyTypesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarCurrencyTypesTable> {
  $$ZarCurrencyTypesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ZarCurrencyTypesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarCurrencyTypesTable> {
  $$ZarCurrencyTypesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarCurrencyTypesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarCurrencyTypesTable> {
  $$ZarCurrencyTypesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );
}

class $$ZarCurrencyTypesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarCurrencyTypesTable,
          LocalCurrencyTypeRow,
          $$ZarCurrencyTypesTableFilterComposer,
          $$ZarCurrencyTypesTableOrderingComposer,
          $$ZarCurrencyTypesTableAnnotationComposer,
          $$ZarCurrencyTypesTableCreateCompanionBuilder,
          $$ZarCurrencyTypesTableUpdateCompanionBuilder,
          (
            LocalCurrencyTypeRow,
            BaseReferences<
              _$ZarLocalDatabase,
              $ZarCurrencyTypesTable,
              LocalCurrencyTypeRow
            >,
          ),
          LocalCurrencyTypeRow,
          PrefetchHooks Function()
        > {
  $$ZarCurrencyTypesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarCurrencyTypesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarCurrencyTypesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarCurrencyTypesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarCurrencyTypesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarCurrencyTypesCompanion(
                id: id,
                name: name,
                code: code,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String code,
                Value<bool> archived = const Value.absent(),
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<int> rowid = const Value.absent(),
              }) => ZarCurrencyTypesCompanion.insert(
                id: id,
                name: name,
                code: code,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ZarCurrencyTypesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarCurrencyTypesTable,
      LocalCurrencyTypeRow,
      $$ZarCurrencyTypesTableFilterComposer,
      $$ZarCurrencyTypesTableOrderingComposer,
      $$ZarCurrencyTypesTableAnnotationComposer,
      $$ZarCurrencyTypesTableCreateCompanionBuilder,
      $$ZarCurrencyTypesTableUpdateCompanionBuilder,
      (
        LocalCurrencyTypeRow,
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarCurrencyTypesTable,
          LocalCurrencyTypeRow
        >,
      ),
      LocalCurrencyTypeRow,
      PrefetchHooks Function()
    >;
typedef $$ZarCashboxesTableCreateCompanionBuilder =
    ZarCashboxesCompanion Function({
      required String id,
      required String name,
      Value<bool> archived,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<String?> createdBy,
      Value<int> rowid,
    });
typedef $$ZarCashboxesTableUpdateCompanionBuilder =
    ZarCashboxesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<bool> archived,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<String?> createdBy,
      Value<int> rowid,
    });

class $$ZarCashboxesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarCashboxesTable> {
  $$ZarCashboxesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ZarCashboxesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarCashboxesTable> {
  $$ZarCashboxesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarCashboxesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarCashboxesTable> {
  $$ZarCashboxesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);
}

class $$ZarCashboxesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarCashboxesTable,
          LocalCashboxRow,
          $$ZarCashboxesTableFilterComposer,
          $$ZarCashboxesTableOrderingComposer,
          $$ZarCashboxesTableAnnotationComposer,
          $$ZarCashboxesTableCreateCompanionBuilder,
          $$ZarCashboxesTableUpdateCompanionBuilder,
          (
            LocalCashboxRow,
            BaseReferences<
              _$ZarLocalDatabase,
              $ZarCashboxesTable,
              LocalCashboxRow
            >,
          ),
          LocalCashboxRow,
          PrefetchHooks Function()
        > {
  $$ZarCashboxesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarCashboxesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarCashboxesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarCashboxesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ZarCashboxesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarCashboxesCompanion(
                id: id,
                name: name,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                createdBy: createdBy,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<bool> archived = const Value.absent(),
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<String?> createdBy = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarCashboxesCompanion.insert(
                id: id,
                name: name,
                archived: archived,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                createdBy: createdBy,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ZarCashboxesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarCashboxesTable,
      LocalCashboxRow,
      $$ZarCashboxesTableFilterComposer,
      $$ZarCashboxesTableOrderingComposer,
      $$ZarCashboxesTableAnnotationComposer,
      $$ZarCashboxesTableCreateCompanionBuilder,
      $$ZarCashboxesTableUpdateCompanionBuilder,
      (
        LocalCashboxRow,
        BaseReferences<_$ZarLocalDatabase, $ZarCashboxesTable, LocalCashboxRow>,
      ),
      LocalCashboxRow,
      PrefetchHooks Function()
    >;
typedef $$ZarSyncOutboxEntriesTableCreateCompanionBuilder =
    ZarSyncOutboxEntriesCompanion Function({
      required String id,
      required String entityType,
      required String entityId,
      required String op,
      required String payloadJson,
      required int baseRevision,
      Value<int> attempts,
      Value<String> status,
      Value<String?> lastError,
      required int createdAtMicros,
      required int updatedAtMicros,
      Value<int> rowid,
    });
typedef $$ZarSyncOutboxEntriesTableUpdateCompanionBuilder =
    ZarSyncOutboxEntriesCompanion Function({
      Value<String> id,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> op,
      Value<String> payloadJson,
      Value<int> baseRevision,
      Value<int> attempts,
      Value<String> status,
      Value<String?> lastError,
      Value<int> createdAtMicros,
      Value<int> updatedAtMicros,
      Value<int> rowid,
    });

class $$ZarSyncOutboxEntriesTableFilterComposer
    extends Composer<_$ZarLocalDatabase, $ZarSyncOutboxEntriesTable> {
  $$ZarSyncOutboxEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get baseRevision => $composableBuilder(
    column: $table.baseRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ZarSyncOutboxEntriesTableOrderingComposer
    extends Composer<_$ZarLocalDatabase, $ZarSyncOutboxEntriesTable> {
  $$ZarSyncOutboxEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get baseRevision => $composableBuilder(
    column: $table.baseRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ZarSyncOutboxEntriesTableAnnotationComposer
    extends Composer<_$ZarLocalDatabase, $ZarSyncOutboxEntriesTable> {
  $$ZarSyncOutboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get baseRevision => $composableBuilder(
    column: $table.baseRevision,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<int> get createdAtMicros => $composableBuilder(
    column: $table.createdAtMicros,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMicros => $composableBuilder(
    column: $table.updatedAtMicros,
    builder: (column) => column,
  );
}

class $$ZarSyncOutboxEntriesTableTableManager
    extends
        RootTableManager<
          _$ZarLocalDatabase,
          $ZarSyncOutboxEntriesTable,
          ZarSyncOutboxEntryRow,
          $$ZarSyncOutboxEntriesTableFilterComposer,
          $$ZarSyncOutboxEntriesTableOrderingComposer,
          $$ZarSyncOutboxEntriesTableAnnotationComposer,
          $$ZarSyncOutboxEntriesTableCreateCompanionBuilder,
          $$ZarSyncOutboxEntriesTableUpdateCompanionBuilder,
          (
            ZarSyncOutboxEntryRow,
            BaseReferences<
              _$ZarLocalDatabase,
              $ZarSyncOutboxEntriesTable,
              ZarSyncOutboxEntryRow
            >,
          ),
          ZarSyncOutboxEntryRow,
          PrefetchHooks Function()
        > {
  $$ZarSyncOutboxEntriesTableTableManager(
    _$ZarLocalDatabase db,
    $ZarSyncOutboxEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ZarSyncOutboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ZarSyncOutboxEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ZarSyncOutboxEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> baseRevision = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int> createdAtMicros = const Value.absent(),
                Value<int> updatedAtMicros = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ZarSyncOutboxEntriesCompanion(
                id: id,
                entityType: entityType,
                entityId: entityId,
                op: op,
                payloadJson: payloadJson,
                baseRevision: baseRevision,
                attempts: attempts,
                status: status,
                lastError: lastError,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String entityType,
                required String entityId,
                required String op,
                required String payloadJson,
                required int baseRevision,
                Value<int> attempts = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required int createdAtMicros,
                required int updatedAtMicros,
                Value<int> rowid = const Value.absent(),
              }) => ZarSyncOutboxEntriesCompanion.insert(
                id: id,
                entityType: entityType,
                entityId: entityId,
                op: op,
                payloadJson: payloadJson,
                baseRevision: baseRevision,
                attempts: attempts,
                status: status,
                lastError: lastError,
                createdAtMicros: createdAtMicros,
                updatedAtMicros: updatedAtMicros,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ZarSyncOutboxEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$ZarLocalDatabase,
      $ZarSyncOutboxEntriesTable,
      ZarSyncOutboxEntryRow,
      $$ZarSyncOutboxEntriesTableFilterComposer,
      $$ZarSyncOutboxEntriesTableOrderingComposer,
      $$ZarSyncOutboxEntriesTableAnnotationComposer,
      $$ZarSyncOutboxEntriesTableCreateCompanionBuilder,
      $$ZarSyncOutboxEntriesTableUpdateCompanionBuilder,
      (
        ZarSyncOutboxEntryRow,
        BaseReferences<
          _$ZarLocalDatabase,
          $ZarSyncOutboxEntriesTable,
          ZarSyncOutboxEntryRow
        >,
      ),
      ZarSyncOutboxEntryRow,
      PrefetchHooks Function()
    >;

class $ZarLocalDatabaseManager {
  final _$ZarLocalDatabase _db;
  $ZarLocalDatabaseManager(this._db);
  $$ZarPeopleTableTableManager get zarPeople =>
      $$ZarPeopleTableTableManager(_db, _db.zarPeople);
  $$ZarDealsTableTableManager get zarDeals =>
      $$ZarDealsTableTableManager(_db, _db.zarDeals);
  $$ZarSettlementsTableTableManager get zarSettlements =>
      $$ZarSettlementsTableTableManager(_db, _db.zarSettlements);
  $$ZarReminderRulesTableTableManager get zarReminderRules =>
      $$ZarReminderRulesTableTableManager(_db, _db.zarReminderRules);
  $$ZarLocalMetadataTableTableManager get zarLocalMetadata =>
      $$ZarLocalMetadataTableTableManager(_db, _db.zarLocalMetadata);
  $$ZarCoinTypesTableTableManager get zarCoinTypes =>
      $$ZarCoinTypesTableTableManager(_db, _db.zarCoinTypes);
  $$ZarDealCoinLinesTableTableManager get zarDealCoinLines =>
      $$ZarDealCoinLinesTableTableManager(_db, _db.zarDealCoinLines);
  $$ZarSettlementCoinLinesTableTableManager get zarSettlementCoinLines =>
      $$ZarSettlementCoinLinesTableTableManager(
        _db,
        _db.zarSettlementCoinLines,
      );
  $$ZarPaymentAllocationsTableTableManager get zarPaymentAllocations =>
      $$ZarPaymentAllocationsTableTableManager(_db, _db.zarPaymentAllocations);
  $$ZarCurrencyTypesTableTableManager get zarCurrencyTypes =>
      $$ZarCurrencyTypesTableTableManager(_db, _db.zarCurrencyTypes);
  $$ZarCashboxesTableTableManager get zarCashboxes =>
      $$ZarCashboxesTableTableManager(_db, _db.zarCashboxes);
  $$ZarSyncOutboxEntriesTableTableManager get zarSyncOutboxEntries =>
      $$ZarSyncOutboxEntriesTableTableManager(_db, _db.zarSyncOutboxEntries);
}

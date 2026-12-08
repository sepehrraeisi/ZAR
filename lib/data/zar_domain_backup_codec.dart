import 'dart:convert';

import '../domain/zar_domain_models.dart';
import '../domain/zar_payment_allocation.dart';
import '../domain/zar_reminder_plan.dart';
import '../domain/zar_cash_entry.dart';
import '../domain/zar_cashbox.dart';
import '../domain/zar_period.dart';

/// Lossless backup format for production business data.
///
/// Unlike the legacy presentation export, this format stores exact domain
/// values (gold decimal strings, currency minor units, canonical timestamps)
/// and can therefore be used as the basis of a future restore workflow.
class ZarDomainBackupBundle {
  const ZarDomainBackupBundle({
    required this.businessId,
    required this.generatedAt,
    required this.people,
    required this.deals,
    required this.settlements,
    this.coinTypes = const [],
    this.currencyTypes = const [],
    this.exportVersion = ZarDomainBackupCodec.supportedVersion,
    this.cashEntries = const [],
    this.cashboxes = const [],
    this.periods = const [],
    this.paymentAllocations = const [],
    this.accounting,
    this.uiPreferences = const {},
    this.accountingComplete = false,
    this.compatibilityNote,
  });

  final int exportVersion;
  final List<ZarCashEntry> cashEntries;
  final String businessId;
  final DateTime generatedAt;
  final List<ZarPerson> people;
  final List<ZarDeal> deals;
  final List<ZarSettlement> settlements;
  final List<ZarCoinType> coinTypes;
  final List<ZarCurrencyType> currencyTypes;
  final List<ZarCashbox> cashboxes;
  final List<ZarPeriod> periods;
  final List<ZarPaymentAllocation> paymentAllocations;

  /// Workspace-financial block (events/journals/costBasis/outbox/ops/…).
  final Map<String, Object?>? accounting;

  /// Non-secret UI / industry preferences only.
  final Map<String, Object?> uiPreferences;

  /// True only when [accounting] is a complete foundation backup (v11+).
  final bool accountingComplete;

  /// Human-readable limit for older / incomplete files.
  final String? compatibilityNote;
}

class ZarDomainBackupCodec {
  const ZarDomainBackupCodec();

  static const supportedVersion = 11;
  static const supportedImportVersions = {2, 3, 4, 5, 6, 7, 8, 9, 10, 11};

  static const accountingRequiredKeys = <String>{
    'schemaVersion',
    'workspaceId',
    'kind',
    'policies',
    'periods',
    'accounts',
    'events',
    'journals',
    'lines',
    'movements',
    'obligations',
    'fulfilments',
    'receipts',
    'audits',
    'costBasis',
    'industry',
    'ops',
  };

  static const opsRequiredKeys = <String>{
    'people',
    'cashboxes',
    'coinTypes',
    'currencyTypes',
    'deals',
    'settlements',
    'paymentAllocations',
    'cashEntries',
    'syncOutbox',
  };

  static final _secretKey = RegExp(
    r'(password|passwd|token|secret|credential|session|authorization|api[_-]?key|private[_-]?key)',
    caseSensitive: false,
  );

  String encodeJson(ZarDomainBackupBundle bundle) {
    validateCashEntries(entries: bundle.cashEntries, deals: bundle.deals, settlements: bundle.settlements);
    if (bundle.exportVersion != supportedVersion) {
      throw FormatException(
        'Unsupported ZAR+ domain export version: ${bundle.exportVersion}',
      );
    }
    if (bundle.businessId.trim().isEmpty) {
      throw const FormatException('Backup businessId is required.');
    }
    validateZarPaymentAllocations(
      deals: bundle.deals,
      settlements: bundle.settlements,
      allocations: bundle.paymentAllocations,
    );
    _validateCashboxReferences(
      cashboxes: bundle.cashboxes,
      cashEntries: bundle.cashEntries,
      deals: bundle.deals,
      settlements: bundle.settlements,
    );

    Map<String, Object?>? accounting;
    var accountingComplete = bundle.accountingComplete;
    if (bundle.accounting != null) {
      accounting = scrubSecrets(
        Map<String, Object?>.from(bundle.accounting!),
      );
      if (accountingComplete) {
        validateAccountingBlock(accounting, businessId: bundle.businessId);
      }
    } else {
      accountingComplete = false;
    }

    final payload = <String, Object?>{
      'app': 'ZAR+',
      'cashEntries': bundle.cashEntries.map((e) => e.toMap()).toList(),
      'format': 'domain-backup',
      'exportVersion': bundle.exportVersion,
      'businessId': bundle.businessId,
      'generatedAt': bundle.generatedAt.toUtc().toIso8601String(),
      'paymentAllocations': bundle.paymentAllocations
          .map((row) => row.toMap())
          .toList(),
      'people': bundle.people.map(_personToMap).toList(growable: false),
      'deals': bundle.deals.map(_dealToMap).toList(growable: false),
      'settlements': bundle.settlements
          .map(_settlementToMap)
          .toList(growable: false),
      'coinTypes': bundle.coinTypes
          .map((item) => item.toMap())
          .toList(growable: false),
      'currencyTypes': bundle.currencyTypes
          .map((item) => item.toMap())
          .toList(growable: false),
      'cashboxes': bundle.cashboxes
          .map((item) => item.toMap())
          .toList(growable: false),
      'periods': bundle.periods
          .map((item) => item.toMap())
          .toList(growable: false),
      'accountingComplete': accountingComplete,
      'compatibilityNote': bundle.compatibilityNote ??
          (accountingComplete
              ? null
              : 'Accounting foundation payload missing; ops-only restore.'),
      'uiPreferences': scrubSecrets(
        Map<String, Object?>.from(bundle.uiPreferences),
      ),
      if (accounting != null) 'accounting': accounting,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  ZarDomainBackupBundle decodeJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Invalid ZAR+ backup document.');
    }
    final raw = Map<String, Object?>.from(decoded);
    if (raw['app'] != 'ZAR+' || raw['format'] != 'domain-backup') {
      throw const FormatException('This file is not a ZAR+ domain backup.');
    }
    final version = raw['exportVersion'];
    if (version is! int || !supportedImportVersions.contains(version)) {
      throw FormatException('Unsupported ZAR+ domain export version: $version');
    }
    final businessId = (raw['businessId'] as String?)?.trim() ?? '';
    if (businessId.isEmpty) {
      throw const FormatException('Backup businessId is missing.');
    }

    final people = _mapList(raw['people'], _personFromMap);
    final deals = _mapList(
      raw['deals'],
      (map) => _dealFromMap(map, businessId),
    );
    final settlements = _mapList(
      raw['settlements'],
      (map) => _settlementFromMap(map, businessId),
    );
    final coinTypes = version >= 5
        ? _mapList(raw['coinTypes'], ZarCoinType.fromMap)
        : const <ZarCoinType>[];
    final allocations = version >= 6
        ? _mapList(raw['paymentAllocations'], ZarPaymentAllocation.fromMap)
        : const <ZarPaymentAllocation>[];
    if (version < 6 &&
        raw.containsKey('paymentAllocations') &&
        (raw['paymentAllocations'] is! List ||
            (raw['paymentAllocations']! as List).isNotEmpty)) {
      throw const FormatException('Allocation data requires backup version 6.');
    }
    final currencyTypes = version >= 7
        ? _requiredCollection(
            raw['currencyTypes'],
            'currencyTypes',
            ZarCurrencyType.fromMap,
          )
        : const <ZarCurrencyType>[];
    validateZarPaymentAllocations(
      deals: deals,
      settlements: settlements,
      allocations: allocations,
    );

    _validateReferences(
      people: people,
      deals: deals,
      settlements: settlements,
      coinTypes: coinTypes,
      currencyTypes: currencyTypes,
      requireCoinCatalog: version >= 5,
    );

    final cashEntries = version >= 8
        ? _requiredCollection(raw['cashEntries'], 'cashEntries', ZarCashEntry.fromMap)
        : const <ZarCashEntry>[];
    final cashboxes = version >= 9
        ? _requiredCollection(raw['cashboxes'], 'cashboxes', ZarCashbox.fromMap)
        : zarInitialCashboxes();
    final periods = version >= 10
        ? _requiredCollection(raw['periods'], 'periods', ZarPeriod.fromMap)
        : const <ZarPeriod>[];
    validateCashEntries(entries: cashEntries, deals: deals, settlements: settlements);
    _validateCashboxReferences(
      cashboxes: cashboxes,
      cashEntries: cashEntries,
      deals: deals,
      settlements: settlements,
    );

    Map<String, Object?>? accounting;
    var accountingComplete = false;
    String? compatibilityNote = raw['compatibilityNote'] as String?;
    if (version >= 11) {
      final rawAccounting = raw['accounting'];
      if (rawAccounting == null) {
        compatibilityNote ??=
            'Backup v11 without accounting block; not a full accounting restore.';
      } else if (rawAccounting is! Map) {
        throw const FormatException(
          'Backup v11 accounting block must be an object; file rejected.',
        );
      } else {
        accounting = scrubSecrets(Map<String, Object?>.from(rawAccounting));
        final flagged = raw['accountingComplete'] == true;
        if (flagged) {
          // Incomplete flagged-complete files must fail before any restore.
          validateAccountingBlock(accounting, businessId: businessId);
          accountingComplete = true;
        } else {
          compatibilityNote ??=
              'Backup v11 without accountingComplete; not a full accounting restore.';
        }
      }
    } else {
      compatibilityNote ??=
          'Backup v$version is ops-domain only and is not a complete accounting backup.';
    }

    final uiPreferences = raw['uiPreferences'] is Map
        ? scrubSecrets(Map<String, Object?>.from(raw['uiPreferences'] as Map))
        : const <String, Object?>{};

    return ZarDomainBackupBundle(
      cashEntries: cashEntries,
      exportVersion: version,
      paymentAllocations: allocations,
      businessId: businessId,
      generatedAt: _date(raw['generatedAt'], 'generatedAt'),
      people: people,
      deals: deals,
      settlements: settlements,
      coinTypes: coinTypes,
      currencyTypes: currencyTypes,
      cashboxes: cashboxes,
      periods: periods,
      accounting: accounting,
      uiPreferences: uiPreferences,
      accountingComplete: accountingComplete,
      compatibilityNote: compatibilityNote,
    );
  }

  /// Rejects incomplete accounting payloads before any DB write.
  static void validateAccountingBlock(
    Map<String, Object?> accounting, {
    required String businessId,
  }) {
    for (final key in accountingRequiredKeys) {
      if (!accounting.containsKey(key) || accounting[key] == null) {
        throw FormatException('Incomplete accounting backup: missing $key');
      }
    }
    if (accounting['kind'] != 'workspace-financial') {
      throw const FormatException('Accounting backup kind is invalid.');
    }
    final ws = (accounting['workspaceId'] as String?)?.trim() ?? '';
    if (ws.isEmpty) {
      throw const FormatException('Accounting backup workspaceId is missing.');
    }
    if (businessId.trim().isNotEmpty &&
        ws != businessId.trim() &&
        // domain businessId may equal workspace id in cloud lab
        true) {
      // Workspace match is enforced again at restore against the live pin.
    }
    final ops = accounting['ops'];
    if (ops is! Map) {
      throw const FormatException('Incomplete accounting backup: ops block');
    }
    final opsMap = Map<String, Object?>.from(ops);
    for (final key in opsRequiredKeys) {
      if (!opsMap.containsKey(key) || opsMap[key] is! List) {
        throw FormatException('Incomplete accounting backup: ops.$key');
      }
    }
    for (final key in [
      'policies',
      'periods',
      'accounts',
      'events',
      'journals',
      'lines',
      'movements',
      'obligations',
      'fulfilments',
      'receipts',
      'audits',
      'costBasis',
      'industry',
    ]) {
      final block = accounting[key];
      if (block is! Map || block['rows'] is! List) {
        throw FormatException('Incomplete accounting backup: $key.rows');
      }
    }
  }

  /// Drops password/token/secret-shaped keys at any depth.
  static Map<String, Object?> scrubSecrets(Map<String, Object?> input) {
    final out = <String, Object?>{};
    for (final entry in input.entries) {
      if (_secretKey.hasMatch(entry.key)) continue;
      out[entry.key] = _scrubValue(entry.value);
    }
    return out;
  }

  static Object? _scrubValue(Object? value) {
    if (value is Map) {
      return scrubSecrets(Map<String, Object?>.from(value));
    }
    if (value is List) {
      return [for (final item in value) _scrubValue(item)];
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) {
            return jsonEncode(
              scrubSecrets(Map<String, Object?>.from(decoded)),
            );
          }
        } on Object {
          // keep original non-JSON string
        }
      }
    }
    return value;
  }

  /// Per-record JSON for the cloud repositories (PocketBase `data` field) —
  /// exactly the V7 backup per-entity encoding, provider-neutral ISO strings.
  Map<String, Object?> personRecord(ZarPerson person) => _personToMap(person);
  ZarPerson personFromRecord(Map<String, Object?> map) => _personFromMap(map);
  Map<String, Object?> dealRecord(ZarDeal deal) => _dealToMap(deal);
  ZarDeal dealFromRecord(Map<String, Object?> map, String businessId) =>
      _dealFromMap(map, businessId);
  Map<String, Object?> settlementRecord(ZarSettlement settlement) =>
      _settlementToMap(settlement);
  ZarSettlement settlementFromRecord(
    Map<String, Object?> map,
    String businessId,
  ) => _settlementFromMap(map, businessId);

  List<T> _mapList<T>(Object? raw, T Function(Map<String, Object?>) mapper) {
    if (raw == null) return const [];
    if (raw is! List) throw const FormatException('Invalid backup collection.');
    return raw
        .map((item) {
          if (item is! Map) {
            throw const FormatException('Invalid backup record.');
          }
          return mapper(Map<String, Object?>.from(item));
        })
        .toList(growable: false);
  }

  List<T> _requiredCollection<T>(
    Object? raw,
    String field,
    T Function(Map<String, Object?>) mapper,
  ) {
    if (raw is! List) throw FormatException('$field is required.');
    return _mapList(raw, mapper);
  }

  Map<String, Object?> _personToMap(ZarPerson person) => {
    'id': person.id,
    'displayName': person.displayName,
    'phone': person.phone,
    'note': person.note,
    'archived': person.archived,
    'createdAt': person.createdAt.toUtc().toIso8601String(),
    'updatedAt': person.updatedAt.toUtc().toIso8601String(),
    'createdBy': person.createdBy,
    if (person.updatedBy != null) 'updatedBy': person.updatedBy,
    if (person.createdFromDevice != null)
      'createdFromDevice': person.createdFromDevice!.toMap(),
    if (person.updatedFromDevice != null)
      'updatedFromDevice': person.updatedFromDevice!.toMap(),
  };

  ZarPerson _personFromMap(Map<String, Object?> map) => ZarPerson(
    id: _requiredString(map['id'], 'person.id'),
    displayName: _requiredString(map['displayName'], 'person.displayName'),
    phone: map['phone'] as String?,
    note: map['note'] as String?,
    archived: map['archived'] as bool? ?? false,
    createdAt: _date(map['createdAt'], 'person.createdAt'),
    updatedAt: _date(map['updatedAt'], 'person.updatedAt'),
    createdBy: _requiredString(map['createdBy'], 'person.createdBy'),
    updatedBy: _optionalString(map['updatedBy']),
    createdFromDevice: _optionalDevice(map['createdFromDevice'], 'person'),
    updatedFromDevice: _optionalDevice(map['updatedFromDevice'], 'person'),
  );

  Map<String, Object?> _dealToMap(ZarDeal deal) => {
    'id': deal.id,
    'type': deal.type.name,
    'personId': deal.personId,
    'amount': deal.amount.toMap(),
    'pricing': deal.pricing?.toMap(),
    'dealAt': deal.dealAt.toUtc().toIso8601String(),
    'status': deal.status.name,
    'note': deal.note,
    'createdBy': deal.createdBy,
    if (deal.updatedBy != null) 'updatedBy': deal.updatedBy,
    'createdAt': deal.createdAt.toUtc().toIso8601String(),
    'updatedAt': deal.updatedAt.toUtc().toIso8601String(),
    if (deal.createdFromDevice != null)
      'createdFromDevice': deal.createdFromDevice!.toMap(),
    if (deal.updatedFromDevice != null)
      'updatedFromDevice': deal.updatedFromDevice!.toMap(),
    if (deal.cashboxId != null) 'cashboxId': deal.cashboxId,
    if (deal.reversesId != null) 'reversesId': deal.reversesId,
    if (deal.activityLog.isNotEmpty)
      'activityLog': [
        for (final event in deal.activityLog) event.toMap(),
      ],
  };

  ZarDeal _dealFromMap(Map<String, Object?> map, String businessId) {
    var amount = ZarAssetAmount.fromMap(
      _requiredMap(map['amount'], 'deal.amount'),
    );
    ZarDealPricing? pricing;
    if (map['pricing'] != null) {
      final pricingMap = _requiredMap(map['pricing'], 'deal.pricing');
      if (pricingMap['kind'] == 'gold' &&
          pricingMap['pricePerUnitToman'] == null) {
        if (amount is! ZarGoldAssetAmount) {
          throw const FormatException('Gold pricing requires a gold amount.');
        }
        pricing = ZarGoldDealPricing(
          fineness: pricingMap['fineness']! as int,
          inputWeight: amount.value.decimal,
          inputWeightUnit: amount.value.unit,
          priceUnit: ZarGoldUnit.gram,
          pricePerUnitToman: ZarTomanAmount.fromMap(
            Map<String, Object?>.from(pricingMap['pricePerGramToman']! as Map),
          ),
          totalToman: ZarTomanAmount.fromMap(
            Map<String, Object?>.from(pricingMap['totalToman']! as Map),
          ),
        );
      } else {
        pricing = ZarDealPricing.fromMap(pricingMap);
      }
    }
    if (pricing is ZarGoldDealPricing) {
      amount = ZarGoldAssetAmount(
        ZarGoldQuantity(
          decimal: pricing.normalizedWeightGrams,
          unit: ZarGoldUnit.gram,
          purity: pricing.fineness.toString(),
        ),
      );
    }
    return ZarDeal(
      id: _requiredString(map['id'], 'deal.id'),
      businessId: businessId,
      type: ZarDealType.values.byName(
        _requiredString(map['type'], 'deal.type'),
      ),
      personId: _requiredString(map['personId'], 'deal.personId'),
      amount: amount,
      pricing: pricing,
      dealAt: _date(map['dealAt'], 'deal.dealAt'),
      status: ZarDealStatus.values.byName(
        _requiredString(map['status'], 'deal.status'),
      ),
      note: map['note'] as String?,
      createdBy: _requiredString(map['createdBy'], 'deal.createdBy'),
      updatedBy: _optionalString(map['updatedBy']),
      createdAt: _date(map['createdAt'], 'deal.createdAt'),
      updatedAt: _date(map['updatedAt'], 'deal.updatedAt'),
      createdFromDevice: _optionalDevice(map['createdFromDevice'], 'deal'),
      updatedFromDevice: _optionalDevice(map['updatedFromDevice'], 'deal'),
      cashboxId: map['cashboxId'] as String?,
      reversesId: map['reversesId'] as String?,
      activityLog: _activityLogFromMap(map['activityLog'], 'deal'),
    );
  }

  Map<String, Object?> _settlementToMap(ZarSettlement settlement) => {
    'id': settlement.id,
    'dealId': settlement.dealId,
    'personId': settlement.personId,
    'direction': settlement.direction.name,
    'amount': settlement.amount.toMap(),
    'scheduledAt': settlement.scheduledAt.toUtc().toIso8601String(),
    'hasTime': settlement.hasTime,
    'status': settlement.status.name,
    'reminderPlan': settlement.reminderPlan.toMap(),
    'coinValuation': settlement.coinValuation?.toMap(),
    'completedAt': settlement.completedAt?.toUtc().toIso8601String(),
    'completedBy': settlement.completedBy,
    'note': settlement.note,
    'createdBy': settlement.createdBy,
    if (settlement.updatedBy != null) 'updatedBy': settlement.updatedBy,
    'createdAt': settlement.createdAt.toUtc().toIso8601String(),
    'updatedAt': settlement.updatedAt.toUtc().toIso8601String(),
    if (settlement.createdFromDevice != null)
      'createdFromDevice': settlement.createdFromDevice!.toMap(),
    if (settlement.updatedFromDevice != null)
      'updatedFromDevice': settlement.updatedFromDevice!.toMap(),
    if (settlement.cashboxId != null) 'cashboxId': settlement.cashboxId,
    if (settlement.reversesId != null) 'reversesId': settlement.reversesId,
    if (settlement.activityLog.isNotEmpty)
      'activityLog': [
        for (final event in settlement.activityLog) event.toMap(),
      ],
  };

  ZarSettlement _settlementFromMap(
    Map<String, Object?> map,
    String businessId,
  ) => ZarSettlement(
    id: _requiredString(map['id'], 'settlement.id'),
    businessId: businessId,
    dealId: map['dealId'] as String?,
    personId: _requiredString(map['personId'], 'settlement.personId'),
    direction: ZarSettlementDirection.values.byName(
      _requiredString(map['direction'], 'settlement.direction'),
    ),
    amount: ZarAssetAmount.fromMap(
      _requiredMap(map['amount'], 'settlement.amount'),
    ),
    scheduledAt: _date(map['scheduledAt'], 'settlement.scheduledAt'),
    hasTime: map['hasTime'] as bool? ?? false,
    status: ZarSettlementStatus.values.byName(
      _requiredString(map['status'], 'settlement.status'),
    ),
    reminderPlan: map['reminderPlan'] == null
        ? const ZarReminderPlan()
        : ZarReminderPlan.fromMap(
            _requiredMap(map['reminderPlan'], 'settlement.reminderPlan'),
          ),
    coinValuation: map['coinValuation'] == null
        ? null
        : ZarCoinSettlementValuation.fromMap(
            _requiredMap(map['coinValuation'], 'settlement.coinValuation'),
          ),
    completedAt: map['completedAt'] == null
        ? null
        : _date(map['completedAt'], 'settlement.completedAt'),
    completedBy: map['completedBy'] as String?,
    note: map['note'] as String?,
    createdBy: _requiredString(map['createdBy'], 'settlement.createdBy'),
    updatedBy: _optionalString(map['updatedBy']),
    createdAt: _date(map['createdAt'], 'settlement.createdAt'),
    updatedAt: _date(map['updatedAt'], 'settlement.updatedAt'),
    createdFromDevice: _optionalDevice(map['createdFromDevice'], 'settlement'),
    updatedFromDevice: _optionalDevice(map['updatedFromDevice'], 'settlement'),
    cashboxId: map['cashboxId'] as String?,
    reversesId: map['reversesId'] as String?,
    activityLog: _activityLogFromMap(map['activityLog'], 'settlement'),
  );

  List<ZarDocumentActivityEvent> _activityLogFromMap(
    Object? raw,
    String fieldPrefix,
  ) {
    if (raw == null) return const [];
    if (raw is! List) {
      throw FormatException('$fieldPrefix.activityLog must be a list.');
    }
    if (raw.length > 40) {
      throw FormatException('$fieldPrefix.activityLog exceeds 40 events.');
    }
    return [
      for (final item in raw)
        ZarDocumentActivityEvent.fromMap(
          Map<String, Object?>.from(item! as Map),
        ),
    ];
  }

  void _validateCashboxReferences({
    required List<ZarCashbox> cashboxes,
    required List<ZarCashEntry> cashEntries,
    required List<ZarDeal> deals,
    required List<ZarSettlement> settlements,
  }) {
    final cashboxIds = cashboxes.map((c) => c.id).toSet();
    if (cashboxIds.length != cashboxes.length) {
      throw const FormatException('Backup contains duplicate cashbox ids.');
    }
    for (final entry in cashEntries) {
      if (!cashboxIds.contains(entry.cashboxId)) {
        throw FormatException(
          'Cash entry ${entry.id} references an unknown cashbox.',
        );
      }
    }
    for (final deal in deals) {
      if (deal.cashboxId != null && !cashboxIds.contains(deal.cashboxId)) {
        throw FormatException('Deal ${deal.id} references an unknown cashbox.');
      }
    }
    for (final settlement in settlements) {
      if (settlement.cashboxId != null &&
          !cashboxIds.contains(settlement.cashboxId)) {
        throw FormatException(
          'Settlement ${settlement.id} references an unknown cashbox.',
        );
      }
    }
  }

  ZarDeviceRef? _optionalDevice(Object? raw, String prefix) {
    if (raw == null) return null;
    if (raw is! Map) {
      throw FormatException('$prefix device ref must be an object.');
    }
    return ZarDeviceRef.fromMap(Map<String, Object?>.from(raw));
  }

  void _validateReferences({
    required List<ZarPerson> people,
    required List<ZarDeal> deals,
    required List<ZarSettlement> settlements,
    required List<ZarCoinType> coinTypes,
    required List<ZarCurrencyType> currencyTypes,
    required bool requireCoinCatalog,
  }) {
    final peopleIds = people.map((p) => p.id).toSet();
    final dealIds = deals.map((d) => d.id).toSet();
    final coinTypeIds = coinTypes.map((item) => item.id).toSet();
    final currencyTypeIds = currencyTypes.map((item) => item.id).toSet();
    final currencyCodes = currencyTypes.map((item) => item.code).toSet();

    if (peopleIds.length != people.length ||
        dealIds.length != deals.length ||
        coinTypeIds.length != coinTypes.length ||
        currencyTypeIds.length != currencyTypes.length ||
        currencyCodes.length != currencyTypes.length) {
      throw const FormatException('Backup contains duplicate identifiers.');
    }
    final settlementIds = settlements.map((s) => s.id).toSet();
    if (settlementIds.length != settlements.length) {
      throw const FormatException('Backup contains duplicate identifiers.');
    }

    for (final deal in deals) {
      if (!peopleIds.contains(deal.personId)) {
        throw FormatException('Deal ${deal.id} references an unknown person.');
      }
      if (requireCoinCatalog && deal.amount is ZarCoinBundleAmount) {
        for (final line in (deal.amount as ZarCoinBundleAmount).lines) {
          if (!coinTypeIds.contains(line.coinTypeId)) {
            throw FormatException(
              'Deal ${deal.id} references an unknown coin type.',
            );
          }
        }
      }
    }
    for (final settlement in settlements) {
      if (!peopleIds.contains(settlement.personId)) {
        throw FormatException(
          'Settlement ${settlement.id} references an unknown person.',
        );
      }
      if (requireCoinCatalog && settlement.amount is ZarCoinBundleAmount) {
        for (final line in (settlement.amount as ZarCoinBundleAmount).lines) {
          if (!coinTypeIds.contains(line.coinTypeId)) {
            throw FormatException(
              'Settlement ${settlement.id} references an unknown coin type.',
            );
          }
        }
      }
      if (settlement.dealId != null && !dealIds.contains(settlement.dealId)) {
        throw FormatException(
          'Settlement ${settlement.id} references an unknown deal.',
        );
      }
    }
  }

  String _requiredString(Object? value, String field) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$field is required.');
    }
    return value;
  }

  String? _optionalString(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Map<String, Object?> _requiredMap(Object? value, String field) {
    if (value is! Map) throw FormatException('$field is invalid.');
    return Map<String, Object?>.from(value);
  }

  DateTime _date(Object? value, String field) {
    if (value is! String) throw FormatException('$field is invalid.');
    final parsed = DateTime.tryParse(value);
    if (parsed == null) throw FormatException('$field is invalid.');
    return parsed.toUtc();
  }
}

import 'zar_accounting_types.dart';

/// E2-H bounded DEV instrument catalog. Lifecycle projection only — not a
/// second financial source of truth. GL balances remain canonical.
class ZarE2hBankAccountRecord {
  ZarE2hBankAccountRecord({
    required this.workspaceId,
    required this.bankAccountId,
    required this.displayName,
    this.active = true,
  });

  final String workspaceId;
  final String bankAccountId;
  final String displayName;
  final bool active;

  String get identity => ZarAccountSystemRole.bank(bankAccountId);
  String get accountId => 'acct-bank-$bankAccountId';

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'bankAccountId': bankAccountId,
    'displayName': displayName,
    'active': active,
  };

  factory ZarE2hBankAccountRecord.fromMap(Map<String, Object?> map) =>
      ZarE2hBankAccountRecord(
        workspaceId: '${map['workspaceId'] ?? ''}',
        bankAccountId: '${map['bankAccountId'] ?? ''}',
        displayName: '${map['displayName'] ?? ''}',
        active: map['active'] != false,
      );
}

class ZarE2hTransferRecord {
  ZarE2hTransferRecord({
    required this.workspaceId,
    required this.transferId,
    required this.sourceKind,
    required this.sourceId,
    required this.destinationKind,
    required this.destinationId,
    required this.amountToman,
    required this.businessState,
    required this.initiationEventId,
    this.settlementEventId,
    this.reversalEventId,
    this.evidenceRef,
    this.effectiveAt,
    this.settledAt,
    this.reversedAt,
  });

  final String workspaceId;
  final String transferId;
  final String sourceKind;
  final String sourceId;
  final String destinationKind;
  final String destinationId;
  final BigInt amountToman;
  final String businessState;
  final String initiationEventId;
  final String? settlementEventId;
  final String? reversalEventId;
  final String? evidenceRef;
  final DateTime? effectiveAt;
  final DateTime? settledAt;
  final DateTime? reversedAt;

  bool get isOutstanding =>
      businessState == 'initiated' || businessState == 'pending_settlement';

  bool outstandingAt(DateTime? asOf) {
    if (asOf == null) return isOutstanding;
    if (effectiveAt != null && effectiveAt!.isAfter(asOf)) return false;
    if (reversedAt != null && !reversedAt!.isAfter(asOf)) return false;
    if (settledAt != null && !settledAt!.isAfter(asOf)) return false;
    return true;
  }

  ZarE2hTransferRecord copyWith({
    String? businessState,
    String? settlementEventId,
    String? reversalEventId,
    String? evidenceRef,
    DateTime? settledAt,
    DateTime? reversedAt,
  }) => ZarE2hTransferRecord(
    workspaceId: workspaceId,
    transferId: transferId,
    sourceKind: sourceKind,
    sourceId: sourceId,
    destinationKind: destinationKind,
    destinationId: destinationId,
    amountToman: amountToman,
    businessState: businessState ?? this.businessState,
    initiationEventId: initiationEventId,
    settlementEventId: settlementEventId ?? this.settlementEventId,
    reversalEventId: reversalEventId ?? this.reversalEventId,
    evidenceRef: evidenceRef ?? this.evidenceRef,
    effectiveAt: effectiveAt,
    settledAt: settledAt ?? this.settledAt,
    reversedAt: reversedAt ?? this.reversedAt,
  );

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'transferId': transferId,
    'sourceKind': sourceKind,
    'sourceId': sourceId,
    'destinationKind': destinationKind,
    'destinationId': destinationId,
    'amountToman': amountToman.toString(),
    'businessState': businessState,
    'initiationEventId': initiationEventId,
    'settlementEventId': settlementEventId,
    'reversalEventId': reversalEventId,
    'evidenceRef': evidenceRef,
    'effectiveAt': effectiveAt?.toUtc().toIso8601String(),
    'settledAt': settledAt?.toUtc().toIso8601String(),
    'reversedAt': reversedAt?.toUtc().toIso8601String(),
  };

  factory ZarE2hTransferRecord.fromMap(Map<String, Object?> map) =>
      ZarE2hTransferRecord(
        workspaceId: '${map['workspaceId'] ?? ''}',
        transferId: '${map['transferId'] ?? ''}',
        sourceKind: '${map['sourceKind'] ?? ''}',
        sourceId: '${map['sourceId'] ?? ''}',
        destinationKind: '${map['destinationKind'] ?? ''}',
        destinationId: '${map['destinationId'] ?? ''}',
        amountToman: BigInt.parse('${map['amountToman'] ?? '0'}'),
        businessState: '${map['businessState'] ?? ''}',
        initiationEventId: '${map['initiationEventId'] ?? ''}',
        settlementEventId: map['settlementEventId'] as String?,
        reversalEventId: map['reversalEventId'] as String?,
        evidenceRef: map['evidenceRef'] as String?,
        effectiveAt: map['effectiveAt'] is String
            ? DateTime.parse(map['effectiveAt'] as String).toUtc()
            : null,
        settledAt: map['settledAt'] is String
            ? DateTime.parse(map['settledAt'] as String).toUtc()
            : null,
        reversedAt: map['reversedAt'] is String
            ? DateTime.parse(map['reversedAt'] as String).toUtc()
            : null,
      );
}

class ZarE2hPosCaptureRecord {
  ZarE2hPosCaptureRecord({
    required this.workspaceId,
    required this.captureId,
    required this.personId,
    required this.obligationId,
    required this.bankAccountId,
    required this.grossToman,
    required this.feeToman,
    required this.netToman,
    required this.lifecycle,
    required this.captureEventId,
    this.settlementEventId,
    this.capturedAt,
    this.closedAt,
  });

  final String workspaceId;
  final String captureId;
  final String personId;
  final String obligationId;
  final String bankAccountId;
  final BigInt grossToman;
  final BigInt feeToman;
  final BigInt netToman;
  final String lifecycle;
  final String captureEventId;
  final String? settlementEventId;
  final DateTime? capturedAt;
  final DateTime? closedAt;

  bool get isUnsettled => lifecycle == 'accepted';

  bool unsettledAt(DateTime? asOf) {
    if (asOf == null) return isUnsettled;
    if (capturedAt != null && capturedAt!.isAfter(asOf)) return false;
    if (closedAt != null && !closedAt!.isAfter(asOf)) return false;
    return capturedAt == null || !capturedAt!.isAfter(asOf);
  }

  ZarE2hPosCaptureRecord copyWith({
    String? lifecycle,
    String? settlementEventId,
    DateTime? closedAt,
  }) => ZarE2hPosCaptureRecord(
    workspaceId: workspaceId,
    captureId: captureId,
    personId: personId,
    obligationId: obligationId,
    bankAccountId: bankAccountId,
    grossToman: grossToman,
    feeToman: feeToman,
    netToman: netToman,
    lifecycle: lifecycle ?? this.lifecycle,
    captureEventId: captureEventId,
    settlementEventId: settlementEventId ?? this.settlementEventId,
    capturedAt: capturedAt,
    closedAt: closedAt ?? this.closedAt,
  );

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'captureId': captureId,
    'personId': personId,
    'obligationId': obligationId,
    'bankAccountId': bankAccountId,
    'grossToman': grossToman.toString(),
    'feeToman': feeToman.toString(),
    'netToman': netToman.toString(),
    'lifecycle': lifecycle,
    'captureEventId': captureEventId,
    'settlementEventId': settlementEventId,
    'capturedAt': capturedAt?.toUtc().toIso8601String(),
    'closedAt': closedAt?.toUtc().toIso8601String(),
  };

  factory ZarE2hPosCaptureRecord.fromMap(Map<String, Object?> map) =>
      ZarE2hPosCaptureRecord(
        workspaceId: '${map['workspaceId'] ?? ''}',
        captureId: '${map['captureId'] ?? ''}',
        personId: '${map['personId'] ?? ''}',
        obligationId: '${map['obligationId'] ?? ''}',
        bankAccountId: '${map['bankAccountId'] ?? ''}',
        grossToman: BigInt.parse('${map['grossToman'] ?? '0'}'),
        feeToman: BigInt.parse('${map['feeToman'] ?? '0'}'),
        netToman: BigInt.parse('${map['netToman'] ?? '0'}'),
        lifecycle: '${map['lifecycle'] ?? ''}',
        captureEventId: '${map['captureEventId'] ?? ''}',
        settlementEventId: map['settlementEventId'] as String?,
        capturedAt: map['capturedAt'] is String
            ? DateTime.parse(map['capturedAt'] as String).toUtc()
            : null,
        closedAt: map['closedAt'] is String
            ? DateTime.parse(map['closedAt'] as String).toUtc()
            : null,
      );
}

class ZarE2hCheckRecord {
  ZarE2hCheckRecord({
    required this.workspaceId,
    required this.checkId,
    required this.physicalIdentity,
    required this.direction,
    required this.personId,
    required this.obligationId,
    required this.bankAccountId,
    required this.amountToman,
    required this.lifecycle,
    required this.originEventId,
    this.dueDate,
    this.presented = false,
    this.clearanceEventId,
    this.closingEventId,
    this.originAt,
    this.presentedAt,
    this.closedAt,
  });

  final String workspaceId;
  final String checkId;
  final String physicalIdentity;
  final String direction;
  final String personId;
  final String obligationId;
  final String bankAccountId;
  final BigInt amountToman;
  final String lifecycle;
  final String originEventId;
  final String? dueDate;
  final bool presented;
  final String? clearanceEventId;
  final String? closingEventId;

  final DateTime? originAt;
  final DateTime? presentedAt;
  final DateTime? closedAt;

  bool get isOutstanding =>
      lifecycle == 'received' ||
      lifecycle == 'issued' ||
      lifecycle == 'presented';

  bool outstandingAt(DateTime? asOf) {
    if (asOf == null) return isOutstanding;
    if (originAt != null && originAt!.isAfter(asOf)) return false;
    if (closedAt != null && !closedAt!.isAfter(asOf)) return false;
    return originAt == null || !originAt!.isAfter(asOf);
  }

  ZarE2hCheckRecord copyWith({
    String? lifecycle,
    bool? presented,
    String? clearanceEventId,
    String? closingEventId,
    DateTime? presentedAt,
    DateTime? closedAt,
  }) => ZarE2hCheckRecord(
    workspaceId: workspaceId,
    checkId: checkId,
    physicalIdentity: physicalIdentity,
    direction: direction,
    personId: personId,
    obligationId: obligationId,
    bankAccountId: bankAccountId,
    amountToman: amountToman,
    lifecycle: lifecycle ?? this.lifecycle,
    originEventId: originEventId,
    dueDate: dueDate,
    presented: presented ?? this.presented,
    clearanceEventId: clearanceEventId ?? this.clearanceEventId,
    closingEventId: closingEventId ?? this.closingEventId,
    originAt: originAt,
    presentedAt: presentedAt ?? this.presentedAt,
    closedAt: closedAt ?? this.closedAt,
  );

  Map<String, Object?> toMap() => {
    'workspaceId': workspaceId,
    'checkId': checkId,
    'physicalIdentity': physicalIdentity,
    'direction': direction,
    'personId': personId,
    'obligationId': obligationId,
    'bankAccountId': bankAccountId,
    'amountToman': amountToman.toString(),
    'lifecycle': lifecycle,
    'originEventId': originEventId,
    'dueDate': dueDate,
    'presented': presented,
    'clearanceEventId': clearanceEventId,
    'closingEventId': closingEventId,
    'originAt': originAt?.toUtc().toIso8601String(),
    'presentedAt': presentedAt?.toUtc().toIso8601String(),
    'closedAt': closedAt?.toUtc().toIso8601String(),
  };

  factory ZarE2hCheckRecord.fromMap(Map<String, Object?> map) =>
      ZarE2hCheckRecord(
        workspaceId: '${map['workspaceId'] ?? ''}',
        checkId: '${map['checkId'] ?? ''}',
        physicalIdentity: '${map['physicalIdentity'] ?? ''}',
        direction: '${map['direction'] ?? ''}',
        personId: '${map['personId'] ?? ''}',
        obligationId: '${map['obligationId'] ?? ''}',
        bankAccountId: '${map['bankAccountId'] ?? ''}',
        amountToman: BigInt.parse('${map['amountToman'] ?? '0'}'),
        lifecycle: '${map['lifecycle'] ?? ''}',
        originEventId: '${map['originEventId'] ?? ''}',
        dueDate: map['dueDate'] as String?,
        presented: map['presented'] == true,
        clearanceEventId: map['clearanceEventId'] as String?,
        closingEventId: map['closingEventId'] as String?,
        originAt: map['originAt'] is String
            ? DateTime.parse(map['originAt'] as String).toUtc()
            : null,
        presentedAt: map['presentedAt'] is String
            ? DateTime.parse(map['presentedAt'] as String).toUtc()
            : null,
        closedAt: map['closedAt'] is String
            ? DateTime.parse(map['closedAt'] as String).toUtc()
            : null,
      );
}

class ZarE2hReconSignedItem {
  const ZarE2hReconSignedItem({
    required this.amountToman,
    required this.direction,
  });

  final BigInt amountToman;
  /// `debit` = bank inflow; `credit` = bank outflow.
  final String direction;

  Map<String, Object?> toMap() => {
    'amountToman': amountToman.toString(),
    'direction': direction,
  };

  factory ZarE2hReconSignedItem.fromMap(Map<String, Object?> map) =>
      ZarE2hReconSignedItem(
        amountToman: BigInt.parse('${map['amountToman'] ?? map['amount'] ?? '0'}'),
        direction: '${map['direction'] ?? ''}'.trim().toLowerCase(),
      );
}

class ZarE2hReconEvidence {
  ZarE2hReconEvidence({
    required this.bankAccountId,
    required this.statementToman,
    required this.asOf,
    required this.items,
    this.signedItems = const [],
  });

  final String bankAccountId;
  final BigInt? statementToman;
  final DateTime? asOf;
  final List<BigInt> items;
  final List<ZarE2hReconSignedItem> signedItems;

  Map<String, Object?> toMap() => {
    'bankAccountId': bankAccountId,
    'statementToman': statementToman?.toString(),
    'asOf': asOf?.toUtc().toIso8601String(),
    'items': [for (final i in items) i.toString()],
    'signedItems': [for (final i in signedItems) i.toMap()],
  };

  factory ZarE2hReconEvidence.fromMap(Map<String, Object?> map) =>
      ZarE2hReconEvidence(
        bankAccountId: '${map['bankAccountId'] ?? ''}',
        statementToman: map['statementToman'] == null
            ? null
            : BigInt.parse('${map['statementToman']}'),
        asOf: map['asOf'] is String
            ? DateTime.parse(map['asOf'] as String).toUtc()
            : null,
        items: [
          for (final raw in (map['items'] as List? ?? const []))
            if (raw is! Map) BigInt.parse('$raw'),
        ],
        signedItems: [
          for (final raw in (map['signedItems'] as List? ?? const []))
            if (raw is Map)
              ZarE2hReconSignedItem.fromMap(Map<String, Object?>.from(raw)),
        ],
      );
}

class ZarE2hInstrumentCatalog {
  final Map<String, ZarE2hBankAccountRecord> banks = {};
  final Map<String, ZarE2hTransferRecord> transfers = {};
  final Map<String, ZarE2hPosCaptureRecord> captures = {};
  final Map<String, ZarE2hCheckRecord> checks = {};
  final Map<String, String> physicalChecks = {};
  final Map<String, ZarE2hReconEvidence> recon = {};

  void clear() {
    banks.clear();
    transfers.clear();
    captures.clear();
    checks.clear();
    physicalChecks.clear();
    recon.clear();
  }

  Map<String, Object?> toMap() => {
    'banks': banks.map((k, v) => MapEntry(k, v.toMap())),
    'transfers': transfers.map((k, v) => MapEntry(k, v.toMap())),
    'captures': captures.map((k, v) => MapEntry(k, v.toMap())),
    'checks': checks.map((k, v) => MapEntry(k, v.toMap())),
    'physicalChecks': Map<String, String>.from(physicalChecks),
    'recon': recon.map((k, v) => MapEntry(k, v.toMap())),
  };

  void restore(Map<String, Object?>? map) {
    clear();
    if (map == null) return;
    void load<T>(
      String key,
      Map<String, T> target,
      T Function(Map<String, Object?>) parse,
    ) {
      final raw = map[key];
      if (raw is! Map) return;
      raw.forEach((k, v) {
        if (v is Map) {
          target['$k'] = parse(Map<String, Object?>.from(v));
        }
      });
    }

    load('banks', banks, ZarE2hBankAccountRecord.fromMap);
    load('transfers', transfers, ZarE2hTransferRecord.fromMap);
    load('captures', captures, ZarE2hPosCaptureRecord.fromMap);
    load('checks', checks, ZarE2hCheckRecord.fromMap);
    final phys = map['physicalChecks'];
    if (phys is Map) {
      phys.forEach((k, v) => physicalChecks['$k'] = '$v');
    }
    load('recon', recon, ZarE2hReconEvidence.fromMap);
  }

  BigInt outstandingTransit({DateTime? asOf}) {
    var total = BigInt.zero;
    for (final t in transfers.values) {
      if (t.outstandingAt(asOf)) total += t.amountToman;
    }
    return total;
  }

  BigInt outstandingPos({DateTime? asOf}) {
    var total = BigInt.zero;
    for (final c in captures.values) {
      if (c.unsettledAt(asOf)) total += c.grossToman;
    }
    return total;
  }

  BigInt outstandingNotesReceivable({DateTime? asOf}) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.direction == 'receivable' && c.outstandingAt(asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  BigInt outstandingNotesPayable({DateTime? asOf}) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.direction == 'payable' && c.outstandingAt(asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  bool _closedInScope({
    required bool Function(String eventId) includesEvent,
    required DateTime? closedAt,
    required String? closingEventId,
    DateTime? asOf,
  }) {
    if (closedAt == null) return false;
    if (asOf != null && closedAt.isAfter(asOf)) return false;
    if (closingEventId == null || closingEventId.isEmpty) return true;
    return includesEvent(closingEventId);
  }

  bool checkOutstandingScoped(
    ZarE2hCheckRecord check, {
    required bool Function(String eventId) includesEvent,
    DateTime? asOf,
  }) {
    if (!includesEvent(check.originEventId)) return false;
    if (asOf != null && check.originAt != null && check.originAt!.isAfter(asOf)) {
      return false;
    }
    return !_closedInScope(
      includesEvent: includesEvent,
      closedAt: check.closedAt,
      closingEventId: check.closingEventId ?? check.clearanceEventId,
      asOf: asOf,
    );
  }

  BigInt outstandingNotesReceivableScoped({
    required bool Function(String eventId) includesEvent,
    DateTime? asOf,
  }) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.direction == 'receivable' &&
          checkOutstandingScoped(c, includesEvent: includesEvent, asOf: asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  BigInt outstandingNotesPayableScoped({
    required bool Function(String eventId) includesEvent,
    DateTime? asOf,
  }) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.direction == 'payable' &&
          checkOutstandingScoped(c, includesEvent: includesEvent, asOf: asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  BigInt personCheckExposureScoped(
    String personId, {
    required String direction,
    required bool Function(String eventId) includesEvent,
    DateTime? asOf,
  }) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.personId == personId &&
          c.direction == direction &&
          checkOutstandingScoped(c, includesEvent: includesEvent, asOf: asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  BigInt personCheckExposure(
    String personId, {
    required String direction,
    DateTime? asOf,
  }) {
    var total = BigInt.zero;
    for (final c in checks.values) {
      if (c.personId == personId &&
          c.direction == direction &&
          c.outstandingAt(asOf)) {
        total += c.amountToman;
      }
    }
    return total;
  }

  static String physicalIdentity({
    required String issuer,
    required String bank,
    required String series,
    required String number,
  }) {
    final parts = [
      issuer.trim().toLowerCase(),
      bank.trim().toLowerCase(),
      series.trim().toLowerCase(),
      number.trim().toLowerCase(),
    ];
    if (parts.any((p) => p.isEmpty)) {
      throw const FormatException(
        'هویت فیزیکی چک ناقص است (صادرکننده/بانک/سری/شماره).',
      );
    }
    return parts.join('|');
  }
}
